-- FusionTsu: clique no mapa leva o personagem ANDANDO ate qualquer lugar (pedido do Adriano em 29/11/2026: "nao e para
-- teletransportar, e para ir andando"). Vale no minimapa, no mapa grande e no mapa da Cyclopedia (pontos, nomes, monstros e marcas).
--
-- Perto (ate PERTO sqm), usa o caminho automatico normal do cliente. Longe, acha a rota nos pontos de passagem de
-- /data/mundo_rotas.txt (gerado por tools/mundo/gerar_minimapa.py no repositorio do jogo: cada pedaco andavel de uma celula de
-- 32 sqm vira um ponto, ligado aos pontos das celulas vizinhas que encostam nele) e vai de ponto em ponto com o mesmo caminho
-- automatico, mirando PASSO pontos a frente. Para quando o jogador anda pelo teclado, clica em outro lugar, muda de andar,
-- e levado para longe (barco, escada) ou sai do jogo.

IrAndando = {}

local ARQUIVO = '/data/mundo_rotas.txt'
local PERTO = 90            -- ate essa distancia vai direto com o caminho automatico do cliente
local PASSO = 3             -- quantos pontos de passagem a frente o personagem mira (cada ponto fica a ~32 sqm do outro)
local CHEGOU = 2            -- a esta distancia o alvo conta como alcancado
local CONFERE_MS = 350      -- de quanto em quanto tempo a caminhada e conferida
local TENTATIVAS = 6        -- paradas seguidas sem chegar antes de desistir

-- A busca de caminho do motor (g_map.findPath) roda no meio do quadro e trava a tela enquanto procura. Quando nao ha caminho,
-- ela olha todos os tiles alcancaveis ate o teto: uns 60 ms numa cidade. Em Valdorne cada casa e um pedaco fechado do mapa, e
-- o calculo antigo testava os 30 pedacos em volta do personagem: 2 s de tela parada a cada clique no mapa e a cada vez que a
-- seta do guia refazia o caminho (Adriano, 04/12/2026). Agora o calculo testa so os pedacos que chegam perto do destino, do
-- maior (a terra firme) para o menor, e para nos tetos abaixo.
local COMPLEXIDADE = 40000  -- teto de tiles de uma busca do motor
local MAX_FALHAS = 4        -- buscas sem caminho num calculo de rota
local MAX_MS = 250          -- tempo de um calculo de rota; passou disso, para de testar e usa o que ja achou
local ATALHO = 70            -- ate essa distancia a rota testa ir direto ao 2o ou 3o ponto (ver encurtar)
local MAX_LIVRE = 6         -- tiles em volta de um destino ocupado testados

local rotas = nil           -- {c, nos = {{x, y, z}}, viz = {[i] = {j...}}, celula = {[chave] = {i...}}}; false = sem arquivo
local rota = nil            -- caminhada longa em andamento
local evento = nil
local proprio = false       -- true enquanto o proprio IrAndando chama o autoWalk

local function registro(fmt, ...) -- so aparece no log com o nivel de depuracao ligado
    g_logger.debug('[ir andando] ' .. string.format(fmt, ...))
end

local function aviso(texto)
    if modules.game_textmessage then
        modules.game_textmessage.displayFailureMessage(texto)
    end
end

local function status(texto)
    if modules.game_textmessage then
        modules.game_textmessage.displayStatusMessage(texto)
    end
end

local function chave(cx, cy, z)
    return cx .. ':' .. cy .. ':' .. z
end

local function carregar()
    if rotas ~= nil then
        return rotas
    end
    rotas = false
    if not g_resources.fileExists(ARQUIVO) then
        g_logger.warning('[ir andando] sem ' .. ARQUIVO .. ': o clique longe no mapa nao acha caminho')
        return rotas
    end
    local texto = g_resources.readFileContents(ARQUIVO)
    local r = { c = tonumber(texto:match('\nc (%d+)')) or 32, nos = {}, viz = {}, celula = {} }
    for x, y, z in texto:gmatch('\nn (%d+) (%d+) (%d+)') do
        local no = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
        local i = #r.nos + 1
        r.nos[i], r.viz[i] = no, {}
        local k = chave(math.floor(no.x / r.c), math.floor(no.y / r.c), no.z)
        local lista = r.celula[k]
        if not lista then
            lista = {}
            r.celula[k] = lista
        end
        lista[#lista + 1] = i
    end
    for sa, sb in texto:gmatch('\ne (%d+) (%d+)') do
        local a, b = tonumber(sa) + 1, tonumber(sb) + 1
        local va, vb = r.viz[a], r.viz[b]
        va[#va + 1] = b
        vb[#vb + 1] = a
    end
    -- pedacos do mapa ligados entre si (cada ilha, cada caverna...): a chegada tem de estar no mesmo pedaco da saida.
    -- tamanho = quantos pontos o pedaco tem (o maior de cada lugar e a terra firme, onde o personagem quase sempre esta)
    r.comp, r.tamanho = {}, {}
    local n = 0
    for i = 1, #r.nos do
        if not r.comp[i] then
            n = n + 1
            local fila, k = { i }, 1
            r.comp[i] = n
            while k <= #fila do
                for _, v in ipairs(r.viz[fila[k]]) do
                    if not r.comp[v] then
                        r.comp[v] = n
                        fila[#fila + 1] = v
                    end
                end
                k = k + 1
            end
            r.tamanho[n] = #fila
        end
    end
    rotas = r
    return rotas
end

local function dist(a, b)
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

-- pontos de passagem da celula de pos e das celulas em volta (ate `aneis` celulas), do mais perto para o mais longe
local function pontos_perto(pos, aneis)
    local r, lista = rotas, {}
    local cx, cy = math.floor(pos.x / r.c), math.floor(pos.y / r.c)
    aneis = aneis or 1
    for dy = -aneis, aneis do
        for dx = -aneis, aneis do
            for _, i in ipairs(r.celula[chave(cx + dx, cy + dy, pos.z)] or {}) do
                lista[#lista + 1] = { i = i, d = dist(r.nos[i], pos) }
            end
        end
    end
    table.sort(lista, function(a, b) return a.d < b.d end)
    return lista
end

-- Teto da busca pela distancia: perto, um caminho de verdade (mesmo dando a volta num muro) olha poucos tiles, e a busca que
-- falha custa pouco. Longe (60 sqm ou mais), o teto cheio.
local function teto(de, ate)
    local d = dist(de, ate)
    return math.min(COMPLEXIDADE, 4000 + 10 * d * d)
end

local function alcanca(de, ate, maximo)
    if de.x == ate.x and de.y == ate.y and de.z == ate.z then
        return true
    end
    local _, resultado = g_map.findPath(de, ate, maximo or teto(de, ate), PathFindFlags.AllowCreatures)
    return resultado == PathFindResults.Ok
end

-- Destino ocupado (NPC, criatura, balcao...): o tile livre e alcancavel mais perto dele. Sem isto o motor diz que nao ha caminho
-- ate um NPC, e o personagem ia pelos pontos de passagem, dando uma volta grande.
local RAIO_LIVRE = 2
local function destino_livre(pos, destino)
    local tile = pos.z == destino.z and g_map.getTile(destino)
    if not tile or tile:isWalkable(false) or dist(pos, destino) <= 1 then
        return destino
    end
    local lista = {}
    for dy = -RAIO_LIVRE, RAIO_LIVRE do
        for dx = -RAIO_LIVRE, RAIO_LIVRE do
            local p = { x = destino.x + dx, y = destino.y + dy, z = destino.z }
            local t = g_map.getTile(p)
            if t and (t:isWalkable(false) or dist(p, pos) == 0) then
                lista[#lista + 1] = { p = p, anel = dist(p, destino), d = math.abs(p.x - pos.x) + math.abs(p.y - pos.y) }
            end
        end
    end
    table.sort(lista, function(a, b)
        if a.anel ~= b.anel then
            return a.anel < b.anel
        end
        return a.d < b.d
    end)
    for k, c in ipairs(lista) do
        if k > MAX_LIVRE then
            break
        end
        if alcanca(pos, c.p) then
            return c.p
        end
    end
    return destino
end

-- A* nos pontos de passagem (custo = distancia em linha reta entre os pontos)
local function achar_rota(ini, fim)
    local nos, viz = rotas.nos, rotas.viz
    local alvo = nos[fim]
    local function h(i)
        local p = nos[i]
        return math.sqrt((p.x - alvo.x) ^ 2 + (p.y - alvo.y) ^ 2)
    end
    local heap, custo, veio, fechado = {}, { [ini] = 0 }, {}, {}
    local function empurra(i, f)
        heap[#heap + 1] = { i, f }
        local k = #heap
        while k > 1 do
            local pai = math.floor(k / 2)
            if heap[pai][2] <= heap[k][2] then
                break
            end
            heap[pai], heap[k] = heap[k], heap[pai]
            k = pai
        end
    end
    local function tira()
        local topo = heap[1]
        local ultimo = table.remove(heap)
        if #heap > 0 then
            heap[1] = ultimo
            local k = 1
            while true do
                local e, d, menor = k * 2, k * 2 + 1, k
                if e <= #heap and heap[e][2] < heap[menor][2] then
                    menor = e
                end
                if d <= #heap and heap[d][2] < heap[menor][2] then
                    menor = d
                end
                if menor == k then
                    break
                end
                heap[menor], heap[k] = heap[k], heap[menor]
                k = menor
            end
        end
        return topo[1]
    end
    empurra(ini, h(ini))
    while #heap > 0 do
        local atual = tira()
        if atual == fim then
            local lista = { fim }
            while veio[lista[1]] do
                table.insert(lista, 1, veio[lista[1]])
            end
            return lista
        end
        if not fechado[atual] then
            fechado[atual] = true
            local pa = nos[atual]
            for _, v in ipairs(viz[atual]) do
                local pv = nos[v]
                local novo = custo[atual] + math.sqrt((pa.x - pv.x) ^ 2 + (pa.y - pv.y) ^ 2)
                if not custo[v] or novo < custo[v] then
                    custo[v], veio[v] = novo, atual
                    empurra(v, novo + h(v))
                end
            end
        end
    end
    return nil
end

-- Rota da saida ini (um ponto que o personagem alcanca) ate o destino. A chegada e um ponto do mesmo pedaco do mapa que alcanca o
-- destino ou, sem nenhum (destino na agua, numa parede ou num pedaco fechado), o ponto do pedaco mais perto dele.
local function montar(ini, perto_destino, destino, conta)
    local comp, mesmo = rotas.comp[ini], {}
    for _, c in ipairs(perto_destino) do
        if rotas.comp[c.i] == comp then
            mesmo[#mesmo + 1] = c
        end
    end
    if #mesmo == 0 then
        return nil
    end
    local fim, final = nil, destino
    for k = 1, math.min(#mesmo, 8) do
        if mesmo[k].d > 64 or conta.esgotou() then          -- a lista vem do mais perto para o mais longe
            break
        end
        if conta.testa(rotas.nos[mesmo[k].i], destino) then
            fim = mesmo[k].i
            break
        end
    end
    if not fim then
        fim = mesmo[1].i
        final = rotas.nos[fim]
    end
    local lista = achar_rota(ini, fim)
    if not lista then
        return nil
    end
    local pontos = {}
    for _, i in ipairs(lista) do
        pontos[#pontos + 1] = rotas.nos[i]
    end
    if final ~= pontos[#pontos] then
        pontos[#pontos + 1] = final
    end
    return pontos
end

-- O ponto de passagem mais perto do personagem pode estar atras dele: a rota mandava voltar ate la e passar de novo pelo mesmo lugar
-- (29/12/2026). Se ele alcanca o terceiro ou o segundo ponto direto, a rota comeca dali.
local function encurtar(pos, pontos, conta)
    for k = math.min(3, #pontos), 2, -1 do
        if not conta.esgotou() and dist(pos, pontos[k]) <= ATALHO and conta.testa(pos, pontos[k]) then
            local out = {}
            for i = k, #pontos do
                out[#out + 1] = pontos[i]
            end
            return out
        end
    end
    return pontos
end

-- lista de pontos do personagem ate o destino (o ultimo e o destino, ou o ponto andavel mais perto dele); nil sem caminho.
-- So servem de saida os pedacos do mapa com ponto de passagem perto do destino (perto de casas, barracas e arvores ha pedacinhos
-- fechados que nao levam a lugar nenhum). Deles, os dois pontos mais perto do personagem, do pedaco maior para o menor: o
-- primeiro que o personagem alcanca da a rota.
local function planejar(pos, destino)
    if not carregar() then
        return nil
    end
    local inicio, falhas = g_clock.realMillis(), 0
    local conta = {}
    function conta.esgotou()
        return falhas >= MAX_FALHAS or g_clock.realMillis() - inicio > MAX_MS
    end
    function conta.testa(de, ate, maximo)
        if alcanca(de, ate, maximo) then
            return true
        end
        falhas = falhas + 1
        return false
    end
    local perto_destino, util = pontos_perto(destino, 4), {}
    for _, c in ipairs(perto_destino) do
        util[rotas.comp[c.i]] = true
    end
    local saidas, quantos = {}, {}
    for _, c in ipairs(pontos_perto(pos, 1)) do
        local comp = rotas.comp[c.i]
        if util[comp] and (quantos[comp] or 0) < 2 then
            quantos[comp] = (quantos[comp] or 0) + 1
            saidas[#saidas + 1] = c
        end
    end
    table.sort(saidas, function(a, b)
        local ta, tb = rotas.tamanho[rotas.comp[a.i]], rotas.tamanho[rotas.comp[b.i]]
        if ta ~= tb then
            return ta > tb
        end
        return a.d < b.d
    end)
    local feito = {}
    for _, s in ipairs(saidas) do
        local comp = rotas.comp[s.i]
        if not feito[comp] then
            if conta.esgotou() then
                registro('rota: parou de testar depois de %d buscas sem caminho (%d ms)', falhas, g_clock.realMillis() - inicio)
                break
            end
            -- a saida usa o teto cheio: o ponto mais perto pode estar do outro lado de um rio, com a ponte longe
            if conta.testa(pos, rotas.nos[s.i], COMPLEXIDADE) then
                feito[comp] = true
                local pontos = montar(s.i, perto_destino, destino, conta)
                if pontos then
                    return encurtar(pos, pontos, conta)
                end
            end
        end
    end
    return nil
end

-- Pontos de passagem de pos ate destino (para a seta do guia de missoes), ou nil sem caminho a pe.
function IrAndando.planejar(pos, destino)
    return planejar(pos, destino)
end

local function andar_ate(alvo)
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    proprio = true
    player:autoWalk({ x = alvo.x, y = alvo.y, z = alvo.z })
    proprio = false
end

local function mirar()
    local salto = rota.falhas >= 2 and 1 or PASSO
    rota.alvo = math.min(rota.feito + salto, #rota.pontos)
    local p = rota.pontos[rota.alvo]
    local jogador = g_game.getLocalPlayer()
    if jogador and rota.alvo == #rota.pontos then
        p = destino_livre(jogador:getPosition(), p)
    end
    registro('ponto %d de %d: %d, %d (falhas %d)', rota.alvo, #rota.pontos, p.x, p.y, rota.falhas)
    andar_ate(p)
end

local function conferir()
    evento = nil
    if not rota then
        return
    end
    local player = g_game.getLocalPlayer()
    local pos = player and player:getPosition()
    if not pos or not g_game.isOnline() then
        IrAndando.parar()
        return
    end
    -- mudou de andar ou foi levado para longe (barco, teleporte: o g_game.onTeleport la embaixo ja para; aqui so por garantia,
    -- com folga, porque com o jogo minimizado a conferencia atrasa e o personagem anda bastante entre uma e outra)
    if pos.z ~= rota.z or dist(pos, rota.ultima) > 80 then
        registro('parou: mudou de andar ou foi levado para longe (%d, %d, %d)', pos.x, pos.y, pos.z)
        IrAndando.parar()
        return
    end
    rota.ultima = pos
    -- o ponto mais adiante ja alcancado
    for k = #rota.pontos, rota.feito + 1, -1 do
        if dist(rota.pontos[k], pos) <= CHEGOU then
            rota.feito, rota.falhas = k, 0
            break
        end
    end
    if rota.feito >= #rota.pontos then
        registro('chegou em %d, %d', pos.x, pos.y)
        IrAndando.parar()
        return
    end
    if not player:isAutoWalking() and not player:isWalking() then
        if rota.alvo and rota.alvo > rota.feito and dist(rota.pontos[rota.alvo], pos) > CHEGOU then
            rota.falhas = rota.falhas + 1                              -- parou antes do alvo (bicho no caminho, porta...)
        end
        if rota.falhas > TENTATIVAS then
            registro('desistiu em %d, %d depois de %d falhas', pos.x, pos.y, rota.falhas)
            aviso('O caminho travou aqui: clique de novo para continuar.')
            IrAndando.parar()
            return
        end
        mirar()
    end
    evento = scheduleEvent(conferir, CONFERE_MS)
end

function IrAndando.parar()
    rota = nil
    if evento then
        removeEvent(evento)
        evento = nil
    end
end

function IrAndando.andando()
    return rota ~= nil
end

-- Vai andando ate destino {x, y, z}. Devolve true se tratou o clique.
function IrAndando.ir(destino)
    local player = g_game.getLocalPlayer()
    if not player or not destino or not g_game.isOnline() then
        return false
    end
    IrAndando.parar()
    local pos = player:getPosition()
    if not pos then
        return false
    end
    destino = { x = destino.x, y = destino.y, z = destino.z }
    registro('clique: de %d, %d, %d para %d, %d, %d', pos.x, pos.y, pos.z, destino.x, destino.y, destino.z)
    if pos.z ~= destino.z then
        aviso('Esse lugar fica em outro andar: va ate a escada ou a entrada e clique de novo.')
        return true
    end
    destino = destino_livre(pos, destino)
    if dist(pos, destino) <= PERTO and alcanca(pos, destino) then
        andar_ate(destino)
        return true
    end
    local pontos = planejar(pos, destino)
    if not pontos then
        registro('sem caminho a pe')
        aviso('Nao ha caminho a pe ate la (outra ilha? use o barco).')
        return true
    end
    registro('rota com %d pontos', #pontos)
    rota = { pontos = pontos, feito = 0, falhas = 0, z = pos.z, ultima = pos }
    status(string.format('Indo andando ate la (%d sqm em linha reta).', dist(pos, pontos[#pontos])))
    mirar()
    evento = scheduleEvent(conferir, CONFERE_MS)
    return true
end

-- Clique de verdade num widget do mapa (marca, nome de lugar, monstros): o botao esquerdo foi apertado E solto em cima dele.
-- Soltar o mouse em cima vindo de outro lugar, ou apertar nele e soltar fora, nao conta. Chame prepararClique ao criar o
-- widget e cliqueValido no onMouseRelease.
function IrAndando.prepararClique(widget)
    widget.onMousePress = function(w, mousePos, button)
        w.apertado = button == MouseLeftButton
        return w.apertado
    end
end

function IrAndando.cliqueValido(widget, mousePos, button)
    local ok = button == MouseLeftButton and widget.apertado == true and widget:containsPoint(mousePos)
    if button == MouseLeftButton and not ok then
        registro('clique no mapa ignorado (apertado: %s, dentro: %s)', tostring(widget.apertado), tostring(widget:containsPoint(mousePos)))
    end
    widget.apertado = false
    return ok
end

-- quem mais pedir caminho automatico (clique na tela do jogo, outro clique no mapa) ou andar pelo teclado cancela a caminhada
local autoWalkOriginal = LocalPlayer.autoWalk
function LocalPlayer:autoWalk(...)
    if rota and not proprio then
        IrAndando.parar()
    end
    return autoWalkOriginal(self, ...)
end

connect(g_game, {
    onWalk = function()
        IrAndando.parar()
    end,
    onTeleport = function()
        if rota then
            registro('parou: teleporte ou troca de andar')
        end
        IrAndando.parar()
    end,
    onGameEnd = function()
        IrAndando.parar()
    end
})
