-- Guia de missoes. O servidor (datapack lib/core/guia_missoes.lua, opcode estendido 131 v1, docs/protocolo.md do mmo-jjk) manda
-- as missoes que o jogador pode pegar, fazer ou entregar. Aqui: icone sobre a cabeca do NPC e no minimapa (losango dourado =
-- principal, circulo azul = secundaria; "!" disponivel, "?" para entregar, apagado em andamento), areas e pontos da missao
-- seguida no minimapa e no mapa da Enciclopedia, seta na tela do jogo e o painel. Ctrl+Shift+G mostra ou esconde o painel.
-- Na ilha o painel mostra tambem o ato da historia (dados.ato = { n, total, nome, linha }; 0 = Prologo, total + 1 = Epilogo):
-- quantos atos faltam para deixar a ilha.
-- Imagens: data/images/guia (tools/assets/gerar_icones_guia.py no mmo-jjk).
-- Desde 11/12/2026 (pedido do Adriano: "o Destino bem desenhado no caminho ate a missao") o caminho ate o destino da missao
-- seguida aparece no chao do mapa, uma setinha por quadrado, e o destino ganha anel no chao, marcador e nome (secao "caminho e
-- destino desenhados no chao"). Desde 12/12/2026 (pedido do Adriano: "que a seta acompanhe o boneco ate a missao ou a task da
-- quantidade de monstro matados, e tambem que mostre o final dela como nos mapas") a seta fica no chao, colada no boneco, ate a
-- chegada (secao "seta nos pes do boneco"; antes era uma seta grande em volta dele), a rota inteira aparece no minimapa com um anel
-- no fim (secao "rota no minimapa") e as Cacadas do dia entram no guia (missao sem NPC, tarefa = true; o cliente pede "2 pedir" ou mais).
-- Desde 28/12/2026 (pedido do Robson) o guia e o rastreador de missoes do jogo, no lugar do Quest Tracker do Tibia: a missao marcada
-- no Quest Log ("Mostrar no guia de missoes") fica no alto do painel, com um x para tirar, e a seta vai para ela. As marcas ficam
-- por personagem em /settings/guia_missoes.json. O servidor manda tambem as missoes do Quest Log que o guia nao conhece (livro = true:
-- as da Ruptura e do Nucleo, por exemplo; sem lugar no mapa): essas so aparecem marcadas (o cliente pede "3 pedir").
local OPCODE = 131
local IMG = '/images/guia/'
local CHAVE_POS, CHAVE_VER, CHAVE_FECHADO = 'guiaMissoesPos', 'guiaMissoesVer', 'guiaMissoesFechado'
local PRIORIDADE = { entregar = 1, disponivel = 2, andamento = 3 }
local CHEGOU = 3             -- a esta distancia de um ponto, a seta some
local REFAZER_MS = 4000      -- de quanto em quanto tempo os pontos de passagem da rota (longe) sao refeitos
local MAX_LINHAS = 4                     -- com a lista aberta; fechada, so a missao seguida (01/01/2027: painel menor)
local CHAVE_LISTA = 'guiaMissoesLista'   -- a lista das outras missoes esta aberta
local CHAVE_ACEITAS, MAX_ACEITAS = 'guiaMissoesAceitas', 8
local MAX_MARCADAS = 6       -- missoes marcadas no Quest Log que cabem no painel
local ARQUIVO_MARCAS = '/settings/guia_missoes.json'
-- caminho e destino no chao: efeitos presos aos tiles do mapa (ids do registro do cliente, g_attachedEffects; 9100 a 9106 sao os
-- icones dos NPCs)
local RASTRO = 9110          -- 9110 a 9125: setinha do caminho (principal 9110-9117, secundaria 9118-9125; + 0 norte ... 7 noroeste)
local DESTINO_CHAO = 9126    -- 9126 e 9127: anel no chao do destino (principal, secundaria)
local DESTINO_PINO = 9128    -- 9128 e 9129: marcador em cima do destino
local BORDA = 9130           -- 9130 e 9131: pontinhos da borda da area de caca
local MAX_RASTRO = 40        -- quadrados do caminho desenhados (passa da beirada da tela)
local OPACIDADE_RASTRO = { 35, 12 } -- % de opacidade das setinhas do caminho: minimo e quanto pulsa acima dele (era 75 a 100)
local CHAO_MS = 240          -- de quanto em quanto tempo o desenho do chao e conferido
local REFAZ_CHAO_MS = 1500   -- andando pelo caminho, ele e refeito nesse intervalo (o mapa visto muda)
local TETO_CHAO = 4000       -- teto de tiles da busca do caminho do chao (ate ~40 sqm; o motor procura no meio do quadro)
local TETO_VIZINHO = 600     -- teto das buscas de reserva (vizinhos do destino, pontos dentro da area)
local BORDA_RAIO = 13        -- pontinhos da borda da area so ate essa distancia do jogador
local LADO = 64              -- lado do quadrado do mapa em pixels (sprite-size do cliente, lido no init)
-- seta nos pes do boneco: efeito preso ao jogador, 9132 a 9147 (principal 9132-9139, secundaria 9140-9147; + 0 norte ... 7 noroeste)
local SETA_PE = 9132
local PE_RETO, PE_DIAGONAL = 0.86, 0.7 -- quanto o meio da seta fica do meio do boneco, em quadrados (na diagonal, em cada eixo)
local PE_MIRA = 3            -- a seta aponta o passo do caminho a essa distancia (passo a passo ela tremeria nas curvas)
local OPACIDADE_PE = { 45, 15 } -- % de opacidade da seta nos pes: minimo e quanto pulsa acima dele (era 62 a 100)
-- rota no minimapa
local ROTA_PERTO = 60        -- ate essa distancia a rota sai de uma busca so; mais longe, de ponto de passagem em ponto de passagem
local TETO_ROTA = 12000      -- teto de tiles da busca ate o destino
local TETO_TRECHO = 3000     -- teto de cada trecho entre dois pontos de passagem (~32 sqm um do outro)
local ROTA_MS = 400          -- de quanto em quanto tempo a rota (e a distancia no painel) e conferida
local ROTA_FORA_MS = 1500    -- fora da rota por esse tempo (e ROTA_REFAZ_MS depois do calculo anterior), ela e refeita
local ROTA_REFAZ_MS = 3000
local ROTA_FALHA_MS = 8000   -- sem rota, tenta de novo nesse intervalo
local LINHA_DESVIO = 0.6     -- a linha da rota no minimapa corta caminho ate esse tanto de quadrado (trechos retos, sem zigue-zague)
local LINHA_PONTA = 4        -- pixels da ponta redonda das imagens linha_*.png (32 x 8, gerar_icones_guia.py)
local FOLGA_PONTO = 12       -- a rota vira para o ponto de passagem seguinte esse tanto antes de chegar em cada um
local ROTA_VOLTA = 8         -- fora da rota, o caminho do chao volta para ela esse tanto a frente do ponto dela mais perto
-- passo de cada quadro de 45 graus (0 norte, girando no sentido do relogio)
local RUMO = { [0] = { 0, -1 }, [1] = { 1, -1 }, [2] = { 1, 0 }, [3] = { 1, 1 }, [4] = { 0, 1 }, [5] = { -1, 1 }, [6] = { -1, 0 }, [7] = { -1, -1 } }

local dados = { missoes = {}, saidas = {} }
local seguida, escolhida = nil, nil      -- id da missao seguida; escolhida = o jogador clicou nela
local aceitas = {}                        -- ids das missoes que o personagem aceitou, a ultima primeiro (CHAVE_ACEITAS)
local marcas = {}                         -- missoes marcadas do personagem: lista de "quest|missao"
local painel, botao = nil, nil
local concluida, fimConcluida = nil, nil   -- quadro "Missao concluida" e o evento que o esconde
local DURA_CONCLUIDA = 9000
local relogio = nil
local mapas = {}                         -- [numero do mapa] = { mapa = widget, marcas = { widgets } } (idMapa)
local contaMapas = 0                     -- ultimo numero de mapa dado (o init comeca na hora: recarregado, nao repete)
local EFEITO = 9100                       -- ids dos efeitos presos aos NPCs (9100 a 9105)
local DESTAQUE = 9106                     -- quadrado vermelho pulsando em volta do NPC (m.destaque)
local idEfeito = {}                      -- [imagem] = id
local iconesNpc = {}                     -- [id da criatura] = { efeito, destaque }
local caminho = nil                      -- { alvo, pontos, hora, pos }
local marcadas = {}                      -- [chave] = { x, y, z, id }: efeitos presos aos tiles (caminho, destino, borda)
local rastro = nil                       -- caminho do chao: { chave, de, passos = { { x, y, z, d } }, hora }
local proximoChao = 0                    -- hora da proxima conferencia do chao
local rotulo, rotuloAlvo = nil, nil      -- nome do destino em cima do marcador: o widget e { x, y, z, nome, tipo }
local setaPe = nil                       -- id do efeito da seta presa ao jogador agora, ou nil
local cena = nil                         -- rumo da cena em curso (game_abertura): { x, y, z, perto, hora, passo }
local cacando = nil                      -- dentro da area: { hora, chave, alvo } = a criatura que conta mais perto, ou o centro
local CACANDO_MS = 300
local rotaMapa = nil                     -- rota do minimapa: { chave, alvo, tipo, pontos = { { x, y, z } }, feito, hora, fora, linha }
local rotaNoMapa = {}                    -- [numero do mapa] = { pontos = { { w } } (trechos da linha), fim = widget }
local proximaRota = 0                    -- hora da proxima conferencia da rota
local linhaSeguida = nil                 -- linha do painel da missao seguida (mostra o destino atual e a distancia)

-- A seta, o caminho no chao e a rota aparecem com o guia ligado e, nos atos da Ilha Inicial, sempre: o botao (Ctrl+Shift+G) so
-- esconde o painel (31/12/2026: desligado uma vez, ele tirava a seta para sempre, e o jogador novo ficava sem guia).
local function guiando()
    local ato = type(dados.ato) == 'table' and dados.ato or nil
    if ato and (tonumber(ato.n) or 0) <= (tonumber(ato.total) or 0) then
        return true
    end
    return botao ~= nil and botao:isOn()
end

-- Os atos da Ilha Inicial ainda em andamento ({ n, total, nome, linha }), ou nil (game_fusionhelper: o aviso do auto ataque).
function atoDaHistoria()
    local ato = type(dados.ato) == 'table' and dados.ato or nil
    return ato and (tonumber(ato.n) or 0) <= (tonumber(ato.total) or 0) and ato or nil
end

local function dist(a, b)
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

local function posJogador()
    local p = g_game.getLocalPlayer()
    return p and p:getPosition() or nil
end

local function missao(id)
    for _, m in ipairs(dados.missoes) do
        if m.id == id then
            return m
        end
    end
end

-- ------------------------------------------------------------------ missoes marcadas no Quest Log

-- A missao marcada e guardada pelos nomes da quest e da missao, os do Quest Log (o numero dela se repete de uma quest para outra).
local function chaveMarca(quest, titulo)
    return quest .. '|' .. titulo
end

local function posicaoDaMarca(chave)
    for i, c in ipairs(marcas) do
        if c == chave then
            return i
        end
    end
end

local function marcada(m)
    return type(m.quest) == 'string' and m.quest ~= '' and posicaoDaMarca(chaveMarca(m.quest, m.titulo)) ~= nil
end

local function visivel(m)
    return not m.livro or marcada(m)
end

local function lerMarcas()
    if not g_resources.fileExists(ARQUIVO_MARCAS) then
        return {}
    end
    local ok, d = pcall(function()
        return json.decode(g_resources.readFileContents(ARQUIVO_MARCAS))
    end)
    return ok and type(d) == 'table' and d or {}
end

local function carregarMarcas()
    local minhas = lerMarcas()[g_game.getCharacterName()]
    marcas = type(minhas) == 'table' and minhas or {}
end

local function salvarMarcas()
    local todas = lerMarcas()
    todas[g_game.getCharacterName()] = #marcas > 0 and marcas or nil
    if not g_resources.directoryExists('/settings/') then
        g_resources.makeDir('/settings/')
    end
    g_resources.writeFileContents(ARQUIVO_MARCAS, json.encode(todas))
end

-- ordem de importancia: principal antes da secundaria; entregar, disponivel e em andamento
local function antes(a, b)
    if a.tipo ~= b.tipo then
        return a.tipo == 'principal'
    end
    return PRIORIDADE[a.estado] < PRIORIDADE[b.estado]
end

-- ------------------------------------------------------------------ destino da missao seguida

-- Para onde ir: o NPC (pegar e entregar) ou os destinos da missao. NPC dentro de caverna (o servidor manda npc.entrada): antes,
-- a entrada dela; sem ela, quem estava fora ficava sem seta e o "Ir ate la" nao fazia nada (Jardineiro Oco, 04/12/2026). Desde
-- 12/12/2026 vem tambem npc.entradas, a fila inteira da boca ate o andar do NPC, na ordem (o Sitio do Dorvan fica no andar 4 da
-- Montanha do Trigal: so com a boca, nos andares 6 e 5 a seta mostrava a saida da caverna); servidor antigo, so npc.entrada.
local function destinos(m)
    if not m then
        return {}
    end
    if m.estado ~= 'andamento' and m.npc then
        local fila = m.npc.entradas
        if type(fila) ~= 'table' or #fila == 0 then
            fila = { m.npc.entrada }
        end
        local out = {}
        for _, e in ipairs(fila) do
            if type(e) == 'table' then
                out[#out + 1] = { t = 'entrada', nome = e.nome, x = e.x, y = e.y, z = e.z }
            end
        end
        out[#out + 1] = { t = 'npc', nome = m.npc.nome, x = m.npc.x, y = m.npc.y, z = m.npc.z }
        return out
    end
    return m.destinos or {}
end

local function dentro(d, pos)
    if d.z ~= pos.z then
        return false
    end
    if d.t == 'area' then
        local dx, dy = (pos.x - d.x) / d.rx, (pos.y - d.y) / d.ry
        return dx * dx + dy * dy <= 1
    end
    return dist(d, pos) <= CHEGOU
end

-- A caverna (entrada de dados.saidas) em que o ponto esta, ou nil. As cavernas dividem o andar 8 e nao se ligam. Primeiro a caixa
-- de cada uma; fora de todas, a caixa com 8 tiles de folga (beiradas e corredores). Desde 11/12/2026 a caixa vem antes da folga e
-- o servidor manda tambem as passagens (passagem = true: o andar 8 da Fossa Velha, entre o buraco e a escada para o 9, ficava na
-- folga da caverna da Trilha e a seta apontava a saida dela, a 36 quadrados).
-- Desde 29/12/2026 a passagem traz os tiles dela (faixas = { y, x0, x1, ... }) e vem antes das caixas, que se cruzam: o andar 8 da Fossa
-- Velha e o do Porto Afundado ficam dentro da caixa da Toca, e a seta apontava a saida da Toca, sem caminho.
local function naPassagem(s, p)
    if s.z ~= p.z or type(s.faixas) ~= 'table' then
        return false
    end
    for i = 1, #s.faixas - 2, 3 do
        if s.faixas[i] == p.y and p.x >= s.faixas[i + 1] and p.x <= s.faixas[i + 2] then
            return true
        end
    end
    return false
end

local function cavernaDe(p)
    for _, s in ipairs(dados.saidas) do
        if naPassagem(s, p) then
            return s
        end
    end
    for folga = 0, 8, 8 do
        for _, s in ipairs(dados.saidas) do
            if s.z == p.z and math.abs(p.x - s.cx) <= s.rx + folga and math.abs(p.y - s.cy) <= s.ry + folga then
                return s
            end
        end
    end
end

-- Bocas no mesmo andar da entrada seguinte (12/12/2026; o portao do Forte e a boca da Montanha Oca do Trigal, andar 7): o servidor
-- manda em dados.bocas o lado de dentro de cada uma, a primeira linha (y0) e as faixas de x de cada linha dali em diante ({ x0, x1,
-- x0, x1, ... }; GuiaMissoes.bocas). Antes a boca e a escada de dentro disputavam pela distancia: quem entrava e ia a escada tinha a
-- seta apontando a boca, para tras, ate a metade do caminho, e quem estava do outro lado do morro ia a escada atraves da rocha.
local function dentroDa(b, p)
    local f, i = b.faixas or {}, (p.y - b.y0) * 2
    return p.z == b.z and f[i + 1] ~= nil and p.x >= f[i + 1] and p.x <= f[i + 2]
end

-- As bocas do andar do jogador que estao na lista com uma entrada do lado de dentro, e se ele ja passou de cada uma: esta do lado de
-- dentro ou na porta (a 1 quadrado da boca, de qualquer lado; dali a rota passa por ela). Sem entrada de dentro na lista (cadeia
-- incompleta) a boca fica como antes.
local function bocasDaVez(lista, pos)
    local out = {}
    for _, b in ipairs(dados.bocas or {}) do
        local temBoca, temDentro = false, false
        for _, e in ipairs(lista) do
            if e.t == 'entrada' and e.z == b.z then
                temBoca = temBoca or e.x == b.x and e.y == b.y
                temDentro = temDentro or dentroDa(b, e)
            end
        end
        if b.z == pos.z and temBoca and temDentro then
            out[#out + 1] = { b = b, passou = dist(b, pos) <= 1 or dentroDa(b, pos) }
        end
    end
    return out
end

-- A entrada d esta fora da vez: e uma boca por onde o jogador ja passou, ou fica do lado de dentro de uma por onde ele nao passou.
-- Vale para qualquer lista (cadeias de varias cavernas misturadas, entradas repetidas, em qualquer ordem).
local function foraDaVez(d, bocas)
    if d.t ~= 'entrada' then
        return false
    end
    for _, v in ipairs(bocas) do
        local b = v.b
        if v.passou and d.x == b.x and d.y == b.y and d.z == b.z or not v.passou and dentroDa(b, d) then
            return true
        end
    end
    return false
end

-- Destino mais perto do jogador no andar (e na caverna) dele. Nas cavernas sem destino, a escada de saida. Devolve o destino e se ja chegou.
-- Entre uma boca e as entradas do lado de dentro dela, so a da vez (foraDaVez): de fora, a boca; passou dela, a de dentro.
local function alvoAtual(m, pos)
    local melhor, menor
    local aqui = cavernaDe(pos)
    local lista = destinos(m)
    local bocas = bocasDaVez(lista, pos)
    for _, d in ipairs(lista) do
        if d.z == pos.z and cavernaDe(d) == aqui and not foraDaVez(d, bocas) then
            if d.t ~= 'entrada' and dentro(d, pos) then
                return d, true
            end
            -- a entrada de caverna so ganha de uma area ao ar livre se estiver bem mais perto
            local k = dist(d, pos) + (d.t == 'entrada' and #destinos(m) > 2 and 25 or 0)
            if not menor or k < menor then
                melhor, menor = d, k
            end
        end
    end
    if melhor then
        return melhor, melhor.t ~= 'entrada' and dentro(melhor, pos)
    end
    if #destinos(m) == 0 then
        return nil
    end
    if aqui then
        return { t = 'saida', nome = 'Sa\237da da caverna', x = aqui.x, y = aqui.y, z = aqui.z }, false
    end
    return nil, false
end

-- As missoes aceitas ficam guardadas por personagem: ao entrar de novo, a seta volta para a mesma.
local function lerAceitas()
    local todas = g_settings.getNode(CHAVE_ACEITAS) or {}
    aceitas = {}
    for id in tostring(todas[g_game.getCharacterName()] or ''):gmatch('[^,]+') do
        aceitas[#aceitas + 1] = id
    end
end

local function guardarAceita(id)
    local nova = { id }
    for _, outra in ipairs(aceitas) do
        if outra ~= id and #nova < MAX_ACEITAS then
            nova[#nova + 1] = outra
        end
    end
    aceitas = nova
    local todas = g_settings.getNode(CHAVE_ACEITAS) or {}
    todas[g_game.getCharacterName()] = table.concat(nova, ',')
    g_settings.setNode(CHAVE_ACEITAS, todas)
end

-- Missao que estava disponivel no estado de antes e agora esta em andamento (ou ja pronta): o jogador acabou de aceitar. Quem entrega
-- uma e aceita a seguinte na mesma conversa pula o "disponivel" (o estado vem de segundo em segundo): vale tambem a que passou a
-- andamento de um estado para o outro. Nao valem o primeiro estado depois de entrar nem as cacadas, que comecam sozinhas.
local function verAceitas(antigas)
    local era = {}
    for _, m in ipairs(antigas) do
        era[m.id] = m.estado
    end
    for _, m in ipairs(dados.missoes) do
        local nova = #antigas > 0 and m.id ~= 'cacadas' and m.estado == 'andamento' and era[m.id] ~= 'andamento'
        if nova or (era[m.id] == 'disponivel' and m.estado ~= 'disponivel') then
            guardarAceita(m.id)
            -- a aceita passa na frente da que ele tinha clicado ou marcado antes; as que se abrem sozinhas (chefes opcionais), nao
            if era[m.id] == 'disponivel' or m.tipo == 'principal' then
                escolhida = m.id
            end
        end
    end
end

-- A seguida: a que o jogador clicou; as marcadas; a ultima que ele aceitou e ainda nao entregou; sem nenhuma, a mais importante. Antes
-- de 29/12/2026 a aceita perdia para qualquer missao nova disponivel, e a seta pulava para outra logo depois do "aceito".
local function escolherSeguida()
    local atual = escolhida and missao(escolhida)
    if atual and visivel(atual) then
        local lugar = #destinos(atual) > 0
        for _, m in ipairs(dados.missoes) do
            lugar = lugar or (m.id ~= atual.id and visivel(m) and #destinos(m) > 0 and 'outra')
        end
        if lugar ~= 'outra' then
            seguida = escolhida
            return
        end
        -- ela nao leva a lugar nenhum agora: a seta vai para outra e volta para ela quando houver para onde ir
    else
        escolhida = nil
    end
    seguida = nil
    local melhor
    local function vence(m, o)
        if marcada(m) ~= marcada(o) then
            return marcada(m)
        end
        local a, b = #destinos(m) > 0, #destinos(o) > 0 -- a que nao leva a lugar nenhum so sem outra
        if a ~= b then
            return a
        end
        return antes(m, o)
    end
    for _, m in ipairs(dados.missoes) do
        -- as marcadas pelo jogador vem antes
        if visivel(m) and (not melhor or vence(m, melhor)) then
            melhor = m
        end
    end
    if not (melhor and marcada(melhor)) then
        for _, id in ipairs(aceitas) do
            local m = missao(id)
            if m and visivel(m) and m.estado ~= 'disponivel' and (#destinos(m) > 0 or not melhor or #destinos(melhor) == 0) then
                melhor = m
                break
            end
        end
    end
    seguida = melhor and melhor.id
end

-- ------------------------------------------------------------------ icones nos NPCs

-- Para cada NPC, a missao mais importante dele.
local function missaoDoNpc()
    local por = {}
    for _, m in ipairs(dados.missoes) do
        local k = m.npc and (m.npc.nome .. ':' .. m.npc.x .. ':' .. m.npc.y) -- as Cacadas nao tem NPC
        local o = k and por[k]
        -- entregar vem antes de tudo; depois disponivel; em cada um, a principal primeiro
        if k and (not o or PRIORIDADE[m.estado] < PRIORIDADE[o.estado] or (m.estado == o.estado and m.tipo == 'principal')) then
            por[k] = m
        end
    end
    return por
end

local function imagem(m)
    return IMG .. m.tipo .. '_' .. m.estado
end

-- Um efeito preso ao NPC por imagem. (attachWidget derrubava o cliente: o widget entra no layout do mapa ja no desenho.)
local function registrarEfeitos()
    local k = 0
    for _, tipo in ipairs({ 'principal', 'secundaria' }) do
        for _, estado in ipairs({ 'disponivel', 'entregar', 'andamento' }) do
            -- registerByImage devolve nil se o id ja existe (modulo recarregado): fica o registro de antes
            local e = g_attachedEffects.registerByImage(EFEITO + k, 'Guia - ' .. tipo .. ' ' .. estado, IMG .. tipo .. '_' .. estado, true)
            if e then
                e:setSize({ width = 32, height = 32 })
                e:setOffset(22, 70)
                e:setOnTop(true)
                e:setCanDrawOnUI(false)
                e:setBounce(0, 4, 1600)
                e:setDisableWalkAnimation(true)
            end
            idEfeito[IMG .. tipo .. '_' .. estado] = EFEITO + k
            k = k + 1
        end
    end
    local q = g_attachedEffects.registerByImage(DESTAQUE, 'Guia - destaque', IMG .. 'destaque', true)
    if q then
        q:setSize({ width = 104, height = 104 })
        q:setOffset(40, 36)
        q:setOnTop(true)
        q:setCanDrawOnUI(false)
        q:setFade(45, 55, 900)
        q:setDisableWalkAnimation(true)
    end
    -- caminho e destino no chao (presos aos tiles: o desenho comeca no canto de cima do quadrado; imagens do tamanho do quadrado,
    -- 64 px)
    LADO = g_gameConfig and g_gameConfig.getSpriteSize and g_gameConfig.getSpriteSize() or 64
    local L = LADO
    local function noChao(id, nome, arquivo, largura, altura, x, y)
        local e = g_attachedEffects.registerByImage(id, nome, IMG .. arquivo, true)
        if e then
            e:setSize({ width = largura, height = altura })
            e:setOffset(x, y)
            e:setCanDrawOnUI(false)
        end
        return e
    end
    for t, tipo in ipairs({ 'principal', 'secundaria' }) do
        for dir = 0, 7 do
            local r = noChao(RASTRO + (t - 1) * 8 + dir, 'Guia - caminho ' .. tipo .. ' ' .. dir, 'rastro_' .. tipo .. '_' .. dir, L, L, 0, 0)
            if r then
                -- apagada e transparente, so para guiar (pedido de 12/12/2026); setFade(minimo, variacao, ms) em % de opacidade
                r:setFade(OPACIDADE_RASTRO[1], OPACIDADE_RASTRO[2], 2000)
            end
        end
        local anel = noChao(DESTINO_CHAO + t - 1, 'Guia - destino ' .. tipo, 'destino_chao_' .. tipo, 2 * L, 2 * L, L / 2, L / 2)
        if anel then
            anel:setFade(50, 50, 1200)
        end
        -- a ponta do marcador fica um pouco acima do meio do quadrado
        local pino = noChao(DESTINO_PINO + t - 1, 'Guia - marcador ' .. tipo, 'destino_pino_' .. tipo, L, math.floor(L * 1.375), 0, math.floor(L * 0.94))
        if pino then
            pino:setOnTop(true) -- por cima de criaturas e objetos do quadrado
        end
        noChao(BORDA + t - 1, 'Guia - borda ' .. tipo, 'borda_' .. tipo, L, L, 0, 0)
        -- seta nos pes: presa ao jogador (o desenho comeca no canto de cima do quadrado dele), puxada para o lado do quadro
        for dir = 0, 7 do
            local k = dir % 2 == 1 and PE_DIAGONAL or PE_RETO
            local s = noChao(SETA_PE + (t - 1) * 8 + dir, 'Guia - seta no pe ' .. tipo .. ' ' .. dir, 'pe_' .. tipo .. '_' .. dir, L, L,
                -math.floor(RUMO[dir][1] * k * L + 0.5), -math.floor(RUMO[dir][2] * k * L + 0.5))
            if s then
                s:setFade(OPACIDADE_PE[1], OPACIDADE_PE[2], 1300)
            end
        end
    end
end

local function tirarIcone(id)
    local i = iconesNpc[id]
    iconesNpc[id] = nil
    local c = i and g_map.getCreatureById(id)
    if c then
        c:detachEffectById(i.efeito)
        if i.destaque then
            c:detachEffectById(DESTAQUE)
        end
    end
end

local function limparIconesNpc()
    for id in pairs(iconesNpc) do
        tirarIcone(id)
    end
end

local function atualizarIconesNpc()
    local pos = posJogador()
    if not pos then
        return
    end
    local vistos = {}
    for _, m in pairs(missaoDoNpc()) do
        if m.npc.z == pos.z and dist(m.npc, pos) <= 24 then
            for _, c in ipairs(g_map.getSpectators(pos, false) or {}) do
                local p = c:isNpc() and c:getName():lower() == m.npc.nome:lower() and c:getPosition()
                if p and dist(p, m.npc) <= 8 then
                    local id, efeito = c:getId(), idEfeito[imagem(m)]
                    vistos[id] = true
                    if iconesNpc[id] and (iconesNpc[id].efeito ~= efeito or iconesNpc[id].destaque ~= m.destaque) then
                        tirarIcone(id)
                    end
                    if not c:getAttachedEffectById(efeito) then -- tambem quando o NPC saiu da tela e voltou
                        c:attachEffect(g_attachedEffects.getById(efeito))
                    end
                    if m.destaque and not c:getAttachedEffectById(DESTAQUE) then
                        c:attachEffect(g_attachedEffects.getById(DESTAQUE))
                    end
                    iconesNpc[id] = { efeito = efeito, destaque = m.destaque }
                end
            end
        end
    end
    for id in pairs(iconesNpc) do
        if not vistos[id] then
            tirarIcone(id)
        end
    end
end

-- ------------------------------------------------------------------ minimapa e mapa da Enciclopedia

-- O motor entrega o widget ao Lua num userdata novo a cada vez (o self do onZoomChange nao e o mesmo do camada): com o widget como
-- chave, cada zoom abria uma entrada nova (pontinhos da rota dobrados) e o filtro de andar nao achava as marcas. As tabelas por
-- mapa usam um numero guardado no proprio widget (12/12/2026).
local function idMapa(minimap)
    local id = minimap.guiaMapa
    if not id then
        contaMapas = contaMapas + 1
        id = contaMapas
        minimap.guiaMapa = id
    end
    return id
end

local function filtrarAndar(minimap)
    local cam = minimap:getCameraPosition()
    local function ver(w)
        if not w:isDestroyed() then
            w:setVisible(cam ~= nil and cam.z == w.andar)
        end
    end
    local id = idMapa(minimap)
    for _, w in ipairs(mapas[id] and mapas[id].marcas or {}) do
        ver(w)
    end
    local rm = rotaNoMapa[id]
    for _, par in ipairs(rm and rm.pontos or {}) do
        ver(par.w)
    end
    if rm and rm.fim then
        ver(rm.fim)
    end
end

-- Cada widget criado, preso ou destruido no mapa refaz a posicao de TODOS os outros (UIMapAnchorLayout): desenhar a rota custava
-- uns 130 ms parados por vez, com o FPS em 60 (ele conta a linha de desenho, nao a do jogo; medido em 18/12/2026). Em lote, as
-- posicoes sao refeitas uma vez so, no fim. Um lote dentro do outro vale como um.
local emLoteAgora = {}

local function emLote(minimap, fazer)
    local id = idMapa(minimap)
    local layout = not emLoteAgora[id] and minimap:getLayout()
    if not layout then
        return fazer()
    end
    emLoteAgora[id] = true
    layout:disableUpdates()
    local ok, erro = pcall(fazer)
    emLoteAgora[id] = nil
    layout:enableUpdates()
    layout:update()
    if not ok then
        error(erro, 0)
    end
end

local function limparMapa(minimap)
    local id = idMapa(minimap)
    for _, w in ipairs(mapas[id] and mapas[id].marcas or {}) do
        if not w:isDestroyed() then
            w:destroy()
        end
    end
    mapas[id] = { mapa = minimap, marcas = {} }
end

-- pixels por quadrado no zoom atual (o mapa da Enciclopedia nao usa a mesma escala do minimapa para o mesmo zoom)
local function pixelsPorQuadrado(minimap)
    local cam = minimap:getCameraPosition()
    local a = cam and minimap:getTileRect(cam)
    local b = cam and minimap:getTileRect({ x = cam.x + 64, y = cam.y, z = cam.z })
    if a and b and a.x ~= b.x then
        return math.abs(b.x - a.x) / 64
    end
    return 2 ^ minimap:getZoom()
end

local function limparRotaDoId(id)
    local rm = rotaNoMapa[id]
    rotaNoMapa[id] = nil
    if not rm then
        return
    end
    local function tirar()
        for _, par in ipairs(rm.pontos) do
            if not par.w:isDestroyed() then
                par.w:destroy()
            end
        end
        if rm.fim and not rm.fim:isDestroyed() then
            rm.fim:destroy()
        end
    end
    local mapa = mapas[id] and mapas[id].mapa
    if mapa and not mapa:isDestroyed() then
        emLote(mapa, tirar)
    else
        tirar()
    end
end

local function limparRotaDoMapa(minimap)
    limparRotaDoId(idMapa(minimap))
end

-- Grossura da linha da rota, em pixels, pela escala do mapa.
local function grossuraLinha(px)
    return math.max(5, math.min(12, math.floor(px * 0.9 + 4)))
end

-- Trechos retos da rota, guardados nela (r.linha): listas de indices de r.pontos. Corta onde muda o andar ou o caminho salta
-- (escada, buraco) e tira os pontos que quase nao mudam o desenho (Douglas-Peucker, LINHA_DESVIO): o zigue-zague da busca vira
-- uma reta. Feito uma vez por rota, para a linha nao tremer enquanto o jogador anda.
local function linhaDaRota(r)
    if r.linha then
        return r.linha
    end
    local pontos, trechos, atual = r.pontos, {}, {}
    local function simplificar(i0, i1, manter)
        local a, b = pontos[atual[i0]], pontos[atual[i1]]
        local dx, dy = b.x - a.x, b.y - a.y
        local comp = math.sqrt(dx * dx + dy * dy)
        local maior, k = 0, nil
        for j = i0 + 1, i1 - 1 do
            local p = pontos[atual[j]]
            local d = comp > 0 and math.abs(dy * (p.x - a.x) - dx * (p.y - a.y)) / comp
                or math.sqrt((p.x - a.x) ^ 2 + (p.y - a.y) ^ 2)
            if d > maior then
                maior, k = d, j
            end
        end
        if k and maior > LINHA_DESVIO then
            simplificar(i0, k, manter)
            simplificar(k, i1, manter)
        else
            manter[#manter + 1] = atual[i1]
        end
    end
    local function fechar()
        if #atual >= 2 then
            local manter = { atual[1] }
            simplificar(1, #atual, manter)
            trechos[#trechos + 1] = manter
        end
        atual = {}
    end
    for i, p in ipairs(pontos) do
        local q = pontos[atual[#atual]]
        if q and (q.z ~= p.z or math.abs(q.x - p.x) > 1 or math.abs(q.y - p.y) > 1) then
            fechar()
        end
        atual[#atual + 1] = i
    end
    fechar()
    r.linha = trechos
    return trechos
end

local atan2 = math.atan2 or math.atan

-- A rota (rotaMapa, secao "rota no minimapa") desenhada num mapa como uma linha, de onde o jogador esta ate o anel do fim (12/12/2026,
-- pedido do Adriano com a foto de outro jogo: "Mostre no minimapa tambem o guia"; antes eram pontinhos espacados). Cada trecho reto
-- e um widget esticado e girado (setRotation gira em volta do centro), preso ao mapa pelo meio do trecho: o centro de um quadrado ou
-- a divisa entre dois. A borda de todos os trechos vem antes do miolo de todos, para as emendas nao aparecerem. Por cima das areas da
-- missao e por baixo dos icones.
local function desenharRotaAgora(minimap)
    limparRotaDoMapa(minimap)
    local r = rotaMapa
    if not r or #r.pontos == 0 or minimap:isDestroyed() then
        return
    end
    local cam, px = minimap:getCameraPosition(), pixelsPorQuadrado(minimap)
    local grosso, meio = grossuraLinha(px), math.floor(px / 2 + 0.5)
    local indice = 1 + (minimap.guiaAreas or 0)
    local rm = { pontos = {} }
    rotaNoMapa[idMapa(minimap)] = rm
    local function por(estilo, imagemWidget, andar)
        local w = g_ui.createWidget(estilo)
        minimap:insertChild(math.min(indice, minimap:getChildCount() + 1), w)
        indice = indice + 1
        w:setImageSource(imagemWidget)
        w.andar = andar
        w:setVisible(cam ~= nil and cam.z == andar)
        return w
    end
    -- so o que falta andar: cada trecho comeca no ponto em que o jogador esta (r.feito), se ele ja passou do comeco
    local feito, vivos = r.feito, {}
    for _, t in ipairs(linhaDaRota(r)) do
        if t[#t] > feito then
            local v = { r.pontos[math.max(t[1], feito)] }
            for _, i in ipairs(t) do
                if i > feito and i > t[1] then
                    v[#v + 1] = r.pontos[i]
                end
            end
            if #v >= 2 then
                vivos[#vivos + 1] = v
            end
        end
    end
    for _, camada in ipairs({ 'borda', 'miolo' }) do
        for _, v in ipairs(vivos) do
            for j = 1, #v - 1 do
                local a, b = v[j], v[j + 1]
                local dx, dy = b.x - a.x, b.y - a.y
                local largura = math.floor(math.sqrt(dx * dx + dy * dy) * px + grosso + 0.5)
                local w = por('GuiaRotaLinha', IMG .. 'linha_' .. camada .. '_' .. r.tipo, a.z)
                local ponta = math.min(LINHA_PONTA, math.floor(largura / 2))
                w:setImageBorderLeft(ponta)
                w:setImageBorderRight(ponta)
                w:setSize({ width = largura, height = grosso })
                w:setRotation(math.deg(atan2(dy, dx)))
                -- so o centro do quadrado serve: o motor faz o retangulo do quadrado com o tamanho do sprite (64) vezes a escala,
                -- entao as bordas dele (AnchorRight, AnchorBottom) caem longe. Na divisa, meio quadrado de margem.
                local sx, sy = a.x + b.x, a.y + b.y
                w:setMarginLeft(sx % 2 == 1 and meio or 0)
                w:setMarginTop(sy % 2 == 1 and meio or 0)
                minimap:anchorPosition(w, AnchorHorizontalCenter, { x = math.floor(sx / 2), y = a.y, z = a.z }, AnchorHorizontalCenter)
                minimap:anchorPosition(w, AnchorVerticalCenter, { x = a.x, y = math.floor(sy / 2), z = a.z }, AnchorVerticalCenter)
                rm.pontos[#rm.pontos + 1] = { w = w }
            end
        end
    end
    local fim = r.pontos[#r.pontos]
    rm.fim = por('GuiaRotaFim', IMG .. 'rota_fim_' .. r.tipo, fim.z)
    minimap:centerInPosition(rm.fim, { x = fim.x, y = fim.y, z = fim.z })
end

local function desenharRota(minimap)
    if minimap:isDestroyed() then
        return limparRotaDoMapa(minimap)
    end
    emLote(minimap, function()
        desenharRotaAgora(minimap)
    end)
end

-- Andando pela rota: a linha passa a sair de onde o jogador esta.
local function apararRota()
    for id, d in pairs(mapas) do
        if d.mapa:isDestroyed() then
            mapas[id], rotaNoMapa[id] = nil, nil
        elseif rotaNoMapa[id] then
            desenharRota(d.mapa)
        end
    end
end

local function marca(minimap, imagemMarca, p, dica, lado)
    local w = g_ui.createWidget('GuiaMarca')
    -- por cima dos icones de servico (game_minimap, camadaServicos): o "!" de um NPC que tambem vende nao some
    local acima = 1 + (minimap.guiaAreas or 0)
    for _, s in ipairs(minimap.servicos or {}) do
        acima = math.max(acima, minimap:getChildIndex(s) + 1)
    end
    minimap:insertChild(math.min(minimap:getChildCount() + 1, acima), w)
    w:setSize({ width = lado, height = lado })
    w:setImageSource(imagemMarca)
    w:setTooltip(dica)
    w.andar = p.z
    w.pos = { x = p.x, y = p.y, z = p.z }
    IrAndando.prepararClique(w)
    w.onMouseRelease = function(widget, mousePos, b)
        if IrAndando.cliqueValido(widget, mousePos, b) then
            IrAndando.ir(widget.pos)
        end
        return b == MouseLeftButton
    end
    minimap:centerInPosition(w, w.pos)
    table.insert(mapas[idMapa(minimap)].marcas, w)
end

local function desenharMapaAgora(minimap)
    limparMapa(minimap)
    minimap.guiaAreas = 0
    local m = missao(seguida)
    for _, d in ipairs(m and destinos(m) or {}) do
        if d.t == 'area' then
            local w = g_ui.createWidget('GuiaArea')
            minimap:insertChild(1, w)
            minimap.guiaAreas = minimap.guiaAreas + 1
            w:setImageSource(IMG .. 'area_' .. m.tipo)
            w.andar = d.z
            local de = { x = d.x - d.rx, y = d.y - d.ry, z = d.z }
            local ate = { x = d.x + d.rx + 1, y = d.y + d.ry + 1, z = d.z }
            minimap:anchorPosition(w, AnchorLeft, de, AnchorHorizontalCenter)
            minimap:anchorPosition(w, AnchorTop, de, AnchorVerticalCenter)
            minimap:anchorPosition(w, AnchorRight, ate, AnchorHorizontalCenter)
            minimap:anchorPosition(w, AnchorBottom, ate, AnchorVerticalCenter)
            table.insert(mapas[idMapa(minimap)].marcas, w)
        end
    end
    for _, d in ipairs(m and destinos(m) or {}) do
        if d.t == 'ponto' or d.t == 'entrada' then
            marca(minimap, IMG .. d.t .. '_' .. m.tipo, d, d.nome .. '\n' .. m.titulo, 16)
        end
    end
    for _, o in pairs(missaoDoNpc()) do
        marca(minimap, imagem(o), o.npc, o.npc.nome .. '\n' .. o.titulo, 20)
    end
    desenharRota(minimap)
    filtrarAndar(minimap)
end

local function desenharMapa(minimap)
    if minimap:isDestroyed() then
        mapas[idMapa(minimap)], rotaNoMapa[idMapa(minimap)] = nil, nil
        return
    end
    emLote(minimap, function()
        desenharMapaAgora(minimap)
    end)
end

-- Chamada pelo game_minimap e pela Enciclopedia quando o mapa deles existe.
function camada(minimap)
    if not minimap then
        return
    end
    if not mapas[idMapa(minimap)] then
        mapas[idMapa(minimap)] = { mapa = minimap, marcas = {} }
        minimap:setClipping(true)
        local original = minimap.onCameraPositionChange
        minimap.onCameraPositionChange = function(self, ...)
            if original then
                original(self, ...)
            end
            filtrarAndar(self)
        end
        -- a grossura e o comprimento dos trechos da linha da rota sao em pixels: mudam com o zoom
        local zoomOriginal = minimap.onZoomChange
        minimap.onZoomChange = function(self, ...)
            if zoomOriginal then
                zoomOriginal(self, ...)
            end
            desenharRota(self)
            filtrarAndar(self)
        end
    end
    desenharMapa(minimap)
end

local function desenharMapas()
    for id, d in pairs(mapas) do
        if d.mapa:isDestroyed() then -- o widget destruido perde os campos (o numero): a entrada sai pela chave
            mapas[id], rotaNoMapa[id] = nil, nil
        else
            desenharMapa(d.mapa)
        end
    end
end

-- ------------------------------------------------------------------ rumo

local function painelDoMapa()
    return modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
end

-- O quadrado p esta na parte do mapa que o jogador ve, a pelo menos folga quadrados da beirada?
local function naTela(p, pos, folga)
    local area = painelDoMapa()
    if not area or not p or not pos or p.z ~= pos.z then
        return false
    end
    local vista = area:getVisibleDimension()
    return math.abs(p.x - pos.x) <= math.floor(vista.width / 2) - folga and math.abs(p.y - pos.y) <= math.floor(vista.height / 2) - folga
end

local function chavePos(p)
    return p.x .. ':' .. p.y .. ':' .. p.z
end

-- Em que ponto da rota o jogador esta (o mais perto dele, a frente do ultimo, ate 60 quadrados) e a distancia ate ele.
local function andamentoDaRota(r, pos)
    local melhor, menor = nil, nil
    for i = math.max(1, r.feito), math.min(#r.pontos, r.feito + 60) do
        local p = r.pontos[i]
        if p.z == pos.z then
            local d = dist(p, pos)
            if not menor or d < menor then
                melhor, menor = i, d
            end
        end
    end
    return melhor, menor
end

-- A rota do minimapa (secao "rota no minimapa"), se ela e para este alvo. A seta nos pes, o caminho do chao e o minimapa seguem
-- todos ela (12/12/2026: a 25 quadrados da Fossa Velha o minimapa mostrava a rota para o sul e o chao e a seta iam para o norte,
-- pela mira das estradas, que valia acima de 20 quadrados; a rota so usa as estradas acima de ROTA_PERTO).
local function rotaDoAlvo(alvo)
    local r = rotaMapa
    if r and #r.pontos > 0 and r.alvo == alvo.t .. ':' .. chavePos(alvo) then
        return r
    end
end

-- Pontos de passagem de pos ate o alvo pelas estradas e pontes (IrAndando.planejar), guardados: refeitos quando o alvo muda ou,
-- a cada REFAZER_MS, se o jogador andou mais de 16 quadrados. nil sem rota.
local function pontosDaRota(alvo, pos)
    if not IrAndando.planejar then
        return nil
    end
    local agora = g_clock.millis()
    if not caminho or caminho.alvo.x ~= alvo.x or caminho.alvo.y ~= alvo.y or caminho.alvo.z ~= alvo.z
        or (agora - caminho.hora > REFAZER_MS and dist(caminho.pos, pos) > 16) then
        caminho = { alvo = alvo, hora = agora, pos = { x = pos.x, y = pos.y, z = pos.z }, pontos = IrAndando.planejar(pos, alvo) }
    end
    local pontos = caminho.pontos
    return pontos and #pontos > 0 and pontos or nil
end

-- Indice do ponto de passagem a mirar: o mais perto do jogador e, enquanto ele estiver perto (12), o seguinte.
local function proximoPonto(pontos, pos)
    local k, menor = 1, nil
    for i, p in ipairs(pontos) do
        local d = dist(p, pos)
        if not menor or d <= menor then
            k, menor = i, d
        end
    end
    -- ja passou dele (esta mais perto do seguinte do que ele): mirar nele seria voltar
    if k < #pontos and dist(pos, pontos[k + 1]) < dist(pontos[k], pontos[k + 1]) then
        k = k + 1
    end
    while k < #pontos and dist(pontos[k], pos) < 12 do
        k = k + 1
    end
    return k
end

-- Proximo ponto a mirar: com a rota do minimapa deste alvo, o ponto dela ROTA_VOLTA a frente do jogador (fora dela, o caminho do
-- chao volta para ela); sem a rota, segue as estradas e pontes quando o alvo esta longe.
local function mira(alvo, pos)
    local r = rotaDoAlvo(alvo)
    local i = r and andamentoDaRota(r, pos)
    if i then
        return r.pontos[math.min(#r.pontos, i + ROTA_VOLTA)]
    end
    if dist(alvo, pos) <= 20 then
        return alvo
    end
    local pontos = pontosDaRota(alvo, pos)
    return pontos and pontos[proximoPonto(pontos, pos)] or alvo
end

-- ------------------------------------------------------------------ caminho e destino desenhados no chao

-- Alem da seta, o caminho ate o destino da missao seguida aparece no chao: uma setinha por quadrado, na direcao do passo seguinte.
-- O destino ganha um anel no chao, um marcador em cima e o nome (NPC: so o anel; o icone e o nome dele ja estao na tela). Area de
-- caca: o caminho termina onde entra nela, e a borda aparece em pontinhos em volta do jogador. Sao efeitos presos aos tiles,
-- desenhados pelo motor junto com o chao: andam com o mapa sem tremer. Somem com o guia desligado (Ctrl+Shift+G).

-- Directions do gamelib: 0 norte, 1 leste, 2 sul, 3 oeste, 4 nordeste, 5 sudeste, 6 sudoeste, 7 noroeste
local PASSO = { [0] = { 0, -1 }, [1] = { 1, 0 }, [2] = { 0, 1 }, [3] = { -1, 0 }, [4] = { 1, -1 }, [5] = { 1, 1 }, [6] = { -1, 1 }, [7] = { -1, -1 } }
-- quadro da setinha (0 norte, girando no sentido do relogio) pelo sentido do passo
local QUADRO = { ['0:-1'] = 0, ['1:-1'] = 1, ['1:0'] = 2, ['1:1'] = 3, ['0:1'] = 4, ['-1:1'] = 5, ['-1:0'] = 6, ['-1:-1'] = 7 }

local function quadroPara(de, para)
    local sx = para.x > de.x and 1 or (para.x < de.x and -1 or 0)
    local sy = para.y > de.y and 1 or (para.y < de.y and -1 or 0)
    return QUADRO[sx .. ':' .. sy]
end

-- Poe e tira os efeitos presos aos tiles. lista = { { x, y, z, id } }. Tile que o mapa recriou (o jogador se afastou e voltou)
-- ganha o efeito de novo; tile que ainda nao chegou ao cliente fica para a proxima conferencia.
local function aplicarMarcas(lista)
    local novas = {}
    for _, m in ipairs(lista) do
        novas[chavePos(m) .. ':' .. m.id] = m
    end
    for k, m in pairs(marcadas) do
        if not novas[k] then
            local tile = g_map.getTile({ x = m.x, y = m.y, z = m.z })
            if tile then
                tile:detachEffectById(m.id)
            end
        end
    end
    for _, m in pairs(novas) do
        local tile = g_map.getTile({ x = m.x, y = m.y, z = m.z })
        if tile and not tile:getAttachedEffectById(m.id) then
            local e = g_attachedEffects.getById(m.id)
            if e then
                tile:attachEffect(e)
            end
        end
    end
    marcadas = novas
end

local function limparChao()
    aplicarMarcas({})
    rastro, rotuloAlvo = nil, nil
    if rotulo then
        rotulo:setVisible(false)
    end
end

-- Passos de pos ate destino, no andar de pos: { { x, y, z, d } } (d = direcao do passo), ou nil. A busca passa por criaturas e
-- por tiles que o cliente ainda nao viu (fora da tela); o teto baixo deixa a busca barata. Guarda ate limite passos (MAX_RASTRO).
local function passosAte(pos, destino, teto, limite)
    if destino.z ~= pos.z or (destino.x == pos.x and destino.y == pos.y) then
        return nil
    end
    local dirs, res = g_map.findPath(pos, { x = destino.x, y = destino.y, z = destino.z }, teto,
        PathFindFlags.AllowNullTiles + PathFindFlags.AllowCreatures)
    if res ~= PathFindResults.Ok or type(dirs) ~= 'table' or #dirs == 0 then
        return nil
    end
    local out, x, y = {}, pos.x, pos.y
    for _, d in ipairs(dirs) do
        local s = PASSO[d]
        if not s or #out > (limite or MAX_RASTRO) then
            break
        end
        x, y = x + s[1], y + s[2]
        out[#out + 1] = { x = x, y = y, z = pos.z, d = d }
    end
    return out
end

-- Para onde o caminho pode ir, na ordem: o destino e, se nao ha passagem ate ele (NPC atras do balcao, ponto em cima de uma mesa),
-- os quadrados em volta. Area: dois pontos dentro dela, na reta do jogador ao centro, e o centro.
local function metasPerto(alvo, destino, pos)
    local lista = {}
    if alvo.t == 'area' then
        local dx, dy = pos.x - alvo.x, pos.y - alvo.y
        local k = math.sqrt((dx / alvo.rx) ^ 2 + (dy / alvo.ry) ^ 2)
        if k > 0 then
            for _, f in ipairs({ 0.8, 0.5 }) do
                lista[#lista + 1] = { x = math.floor(alvo.x + dx / k * f + 0.5), y = math.floor(alvo.y + dy / k * f + 0.5), z = alvo.z }
            end
        end
        lista[#lista + 1] = alvo
        return lista
    end
    lista[1] = destino
    local viz = {}
    for vx = -1, 1 do
        for vy = -1, 1 do
            if vx ~= 0 or vy ~= 0 then
                viz[#viz + 1] = { x = destino.x + vx, y = destino.y + vy, z = destino.z }
            end
        end
    end
    table.sort(viz, function(a, b)
        return dist(a, pos) < dist(b, pos)
    end)
    for _, v in ipairs(viz) do
        lista[#lista + 1] = v
    end
    return lista
end

-- O caminho do chao fora da rota do minimapa: ate o ponto que a mira escolhe (o da rota por onde voltar a ela ou, sem rota e longe,
-- o das estradas); perto e sem rota, as metas.
local function metas(alvo, destino, pos)
    local meta = mira(alvo, pos)
    if meta ~= alvo then
        return { meta }
    end
    return metasPerto(alvo, destino, pos)
end

-- O caminho do chao, guardado: andando por ele so corta os passos dados; refaz a cada REFAZ_CHAO_MS, logo que o jogador sai dele
-- (no maximo a cada meio segundo) ou, sem passagem, so de tempos em tempos (busca sem caminho e a cara: vai ate o teto).
local function caminhoDoChao(alvo, destino, pos)
    -- na rota do minimapa deste alvo: o pedaco dela a frente do jogador, sem busca (NPC na tela, nao: ele anda pela vila e o
    -- caminho vai ate onde ele esta agora)
    local r = destino == alvo and rotaDoAlvo(alvo)
    local i, d = nil, nil
    if r then
        i, d = andamentoDaRota(r, pos)
    end
    if i and d <= 1 then
        rastro = nil
        local out = {}
        for k = d == 0 and i + 1 or i, math.min(#r.pontos, i + MAX_RASTRO) do
            out[#out + 1] = r.pontos[k]
        end
        return out
    end
    local agora, chave = g_clock.millis(), alvo.t .. ':' .. chavePos(destino)
    local r = rastro
    if r and r.chave == chave then
        local aqui = r.de.x == pos.x and r.de.y == pos.y and r.de.z == pos.z
        if not aqui and r.passos then
            for i, p in ipairs(r.passos) do
                if p.x == pos.x and p.y == pos.y and p.z == pos.z then
                    r.passos = { unpack(r.passos, i + 1) }
                    r.de, aqui = { x = pos.x, y = pos.y, z = pos.z }, true
                    break
                end
            end
        end
        local espera = r.passos and (aqui and REFAZ_CHAO_MS or 500) or (aqui and 4000 or 1500)
        if agora - r.hora < espera then
            return r.passos
        end
    end
    local passos
    for i, meta in ipairs(metas(alvo, destino, pos)) do
        passos = passosAte(pos, meta, i == 1 and TETO_CHAO or TETO_VIZINHO)
        if passos then
            break
        end
    end
    rastro = { chave = chave, de = { x = pos.x, y = pos.y, z = pos.z }, passos = passos, hora = agora }
    return passos
end

-- O NPC da missao na tela (ele anda pela vila): a posicao dele agora, ou nil.
local function npcNaTela(alvo, pos)
    if alvo.z ~= pos.z or dist(alvo, pos) > 24 then
        return nil
    end
    for _, c in ipairs(g_map.getSpectators(pos, false) or {}) do
        local p = c:isNpc() and c:getName():lower() == alvo.nome:lower() and c:getPosition()
        if p and dist(p, alvo) <= 8 then
            return { x = p.x, y = p.y, z = p.z }
        end
    end
end

-- Borda da area de caca: um pontinho a cada ~2 quadrados da elipse, so os perto do jogador e so no chao em que se anda (a area e uma
-- elipse; a caverna nao: na rocha o pontinho ficava solto). Tile que o cliente ainda nao viu entra quando aparecer.
local function bordaDaArea(a, pos)
    local out, vistos = {}, {}
    local n = math.max(24, math.floor(math.pi * math.sqrt((a.rx * a.rx + a.ry * a.ry) / 2)))
    for i = 0, n - 1 do
        local ang = 2 * math.pi * i / n
        local p = { x = math.floor(a.x + a.rx * math.cos(ang) + 0.5), y = math.floor(a.y + a.ry * math.sin(ang) + 0.5), z = a.z }
        local k = chavePos(p)
        if not vistos[k] and dist(p, pos) <= BORDA_RAIO then
            vistos[k] = true
            local tile = g_map.getTile(p)
            if tile and tile:isWalkable(true) then
                out[#out + 1] = p
            end
        end
    end
    return out
end

local function desenharChao()
    local pos, m = posJogador(), missao(seguida)
    if not pos or not m or cena or not guiando() then
        return limparChao()
    end
    local t = m.tipo == 'principal' and 0 or 1
    local alvo, chegou = alvoAtual(m, pos)
    local lista, destino = {}, nil
    if alvo and not chegou and (not rotaMapa or rotaMapa.alvo ~= alvo.t .. ':' .. chavePos(alvo)) then
        proximaRota = 0 -- alvo novo: a rota sai no proximo tique e o chao passa a segui-la
    end
    if alvo then
        destino = alvo.t == 'npc' and npcNaTela(alvo, pos) or alvo
        if alvo.t == 'area' then
            for _, b in ipairs(bordaDaArea(alvo, pos)) do
                lista[#lista + 1] = { x = b.x, y = b.y, z = b.z, id = BORDA + t }
            end
        end
        local entrada = nil -- area: o quadrado onde o caminho entra nela
        if not chegou then
            local passos = caminhoDoChao(alvo, destino, pos) or {}
            for i, p in ipairs(passos) do
                if i > MAX_RASTRO then
                    break
                end
                if alvo.t == 'area' and dentro(alvo, p) then
                    entrada = p
                    break
                elseif alvo.t ~= 'area' and p.x == destino.x and p.y == destino.y then
                    break
                end
                -- o primeiro passo fica para a seta nos pes do boneco
                local q = i > 1 and quadroPara(p, passos[i + 1] or destino)
                if q then
                    lista[#lista + 1] = { x = p.x, y = p.y, z = p.z, id = RASTRO + t * 8 + q }
                end
            end
        end
        if alvo.t == 'area' then
            destino = entrada
        end
        if destino then
            lista[#lista + 1] = { x = destino.x, y = destino.y, z = destino.z, id = DESTINO_CHAO + t }
            if alvo.t ~= 'npc' then
                lista[#lista + 1] = { x = destino.x, y = destino.y, z = destino.z, id = DESTINO_PINO + t }
            end
        end
    end
    aplicarMarcas(lista)
    rotuloAlvo = destino and alvo.t ~= 'npc' and { x = destino.x, y = destino.y, z = destino.z, nome = alvo.nome, tipo = m.tipo } or nil
end

-- O nome do destino em cima do marcador, quando ele esta na tela. A cada tique: a tela anda com o jogador.
local function posicionarRotulo()
    if not rotulo then
        return
    end
    local area, r = painelDoMapa(), rotuloAlvo
    local ponto = area and r and naTela(r, posJogador(), 0) and area:getTilePoint({ x = r.x, y = r.y, z = r.z })
    if not ponto or (ponto.x == 0 and ponto.y == 0) then
        rotulo:setVisible(false)
        return
    end
    if rotulo.nome ~= r.nome then
        rotulo.nome = r.nome
        rotulo:setText(r.nome)
        local s = rotulo:getTextSize()
        rotulo:setSize({ width = s.width + 14, height = s.height + 6 })
    end
    rotulo:setColor(r.tipo == 'principal' and '#ffe08a' or '#a8d6ff')
    local vista = area:getVisibleDimension()
    local tile = math.max(1, area:getWidth() / math.max(1, vista.width))
    local y = math.floor(ponto.y - tile - rotulo:getHeight()) -- logo acima do marcador (o topo dele fica 0,94 quadrado acima)
    rotulo:setPosition({ x = math.floor(ponto.x + tile / 2 - rotulo:getWidth() / 2), y = math.max(area:getY() + 2, y) })
    rotulo:setVisible(true)
end

-- ------------------------------------------------------------------ rota no minimapa

-- A rota inteira ate o destino da missao seguida, no minimapa e no mapa da Enciclopedia (desenharRota): pontinhos de quadrado em
-- quadrado e um anel no fim. Perto (ate ROTA_PERTO), sai de uma busca so; longe, vai de ponto de passagem em ponto de passagem (os
-- mesmos da mira: estradas e pontes), um trecho por busca, e o trecho sem passagem conhecida vai em reta. Area de caca: acaba onde
-- entra nela. Andando pela rota, os pontinhos de tras somem; fora dela por um tempo, ela e refeita.

-- Reta de a ate b, um quadrado por passo.
local function reta(a, b)
    local out, n = {}, dist(a, b)
    for i = 1, n do
        out[#out + 1] = { x = math.floor(a.x + (b.x - a.x) * i / n + 0.5), y = math.floor(a.y + (b.y - a.y) * i / n + 0.5), z = a.z }
    end
    return out
end

local function rotaAte(alvo, destino, pos)
    local out, de = {}, { x = pos.x, y = pos.y, z = pos.z }
    local function juntar(lista)
        for _, p in ipairs(lista) do
            out[#out + 1] = p
        end
        de = out[#out] or de
    end
    -- Os pontos de passagem ficam no meio de cada pedaco do mapa, muitas vezes fora da estrada: a rota que encostava em cada um ia ate
    -- ele e voltava (29/12/2026). Ela deixa os ultimos passos de cada trecho (resto) para tras e vira para o ponto seguinte; se dali a
    -- busca nao acha caminho, anda o resto e procura de novo.
    local resto = nil
    local function trecho(b, teto)
        local passos = passosAte(de, b, teto, math.huge)
        if not passos and resto then
            juntar(resto)
            passos = passosAte(de, b, teto, math.huge)
        end
        resto = nil
        return passos
    end
    -- longe, primeiro uma busca so ate o destino, com o mesmo teto (uns 10 ms): e o caminho mais curto. Os pontos de passagem ficam para
    -- quando ela nao acha
    local longe = dist(alvo, pos) > ROTA_PERTO
    local direto = longe and passosAte(de, metasPerto(alvo, destino, de)[1] or destino, TETO_ROTA, math.huge)
    if direto then
        juntar(direto)
    end
    local pontos = longe and not direto and pontosDaRota(alvo, pos)
    if pontos then
        -- o ultimo ponto (o destino ou o ponto andavel mais perto dele) fica para o fim, com as metas
        for i = proximoPonto(pontos, pos), #pontos - 1 do
            local b = pontos[i]
            if b.z == de.z and (b.x ~= de.x or b.y ~= de.y) then
                local passos = trecho(b, TETO_TRECHO)
                if passos then
                    local corte = #passos - math.min(FOLGA_PONTO, math.floor(#passos / 2))
                    local ida, volta = {}, {}
                    for j, p in ipairs(passos) do
                        local l = j <= corte and ida or volta
                        l[#l + 1] = p
                    end
                    juntar(ida)
                    resto = volta
                else
                    juntar(reta(de, b))
                end
            end
        end
    end
    local feito = direto and true or false
    for i, meta in ipairs(feito and {} or metasPerto(alvo, destino, de)) do
        if meta.z == de.z and meta.x == de.x and meta.y == de.y then
            feito = true
        else
            local passos = trecho(meta, i == 1 and TETO_ROTA or TETO_VIZINHO)
            if passos then
                juntar(passos)
                feito = true
            end
        end
        if feito then
            break
        end
    end
    if not feito and destino.z == de.z then
        juntar(reta(de, destino))
    end
    if alvo.t == 'area' then -- acaba no primeiro quadrado dentro da area
        for i, p in ipairs(out) do
            if dentro(alvo, p) then
                local corte = {}
                for j = 1, i do
                    corte[j] = out[j]
                end
                return corte
            end
        end
    end
    return out
end

local function limparRota()
    rotaMapa = nil
    for id in pairs(rotaNoMapa) do
        limparRotaDoId(id)
    end
end

local function atualizarRota()
    local pos, m = posJogador(), missao(seguida)
    local alvo, chegou = nil, false
    if pos and m and not cena and guiando() then
        alvo, chegou = alvoAtual(m, pos)
    end
    if not alvo or chegou or (alvo.x == pos.x and alvo.y == pos.y and alvo.z == pos.z) then
        if rotaMapa then
            limparRota()
        end
        return
    end
    local agora, chave = g_clock.millis(), m.id .. ':' .. alvo.t .. ':' .. chavePos(alvo)
    local r = rotaMapa
    if r and r.chave == chave then
        local i, d = andamentoDaRota(r, pos)
        if i and d <= 2 then
            r.fora = nil
            if i > r.feito then
                r.feito = i
                apararRota()
            end
            return
        end
        -- fora da rota (desviando de um monstro, por exemplo): espera um pouco antes de refazer
        r.fora = r.fora or agora
        if agora - r.fora < ROTA_FORA_MS or agora - r.hora < (#r.pontos == 0 and ROTA_FALHA_MS or ROTA_REFAZ_MS) then
            return
        end
    end
    local destino = alvo.t == 'npc' and npcNaTela(alvo, pos) or alvo
    rotaMapa = { chave = chave, alvo = alvo.t .. ':' .. chavePos(alvo), tipo = m.tipo, pontos = rotaAte(alvo, destino, pos), feito = 0,
        hora = agora }
    for id, d in pairs(mapas) do
        if d.mapa:isDestroyed() then
            mapas[id], rotaNoMapa[id] = nil, nil
        else
            desenharRota(d.mapa)
        end
    end
end

-- ------------------------------------------------------------------ seta nos pes do boneco

-- A seta fica no chao, colada no boneco, do lado para onde ele deve andar, ate a chegada (antes, uma seta grande rodava em volta
-- dele e sumia quando o destino aparecia na tela). E um efeito preso ao jogador: anda junto com ele, sem tremer. Aponta o passo
-- PE_MIRA a frente no caminho do chao (que e a rota do minimapa quando o jogador esta nela); sem ele, na rota; sem os dois, a mira.

local function tirarSetaPe()
    local jogador = g_game.getLocalPlayer()
    if setaPe and jogador then
        jogador:detachEffectById(setaPe)
    end
    setaPe = nil
end

local function rumoDaSeta(alvo, pos)
    local passos = rastro and rastro.passos
    if passos and #passos > 0 then
        -- o caminho e cortado a cada conferencia do chao: o jogador esta no comeco dele ou do lado do primeiro passo
        local feito = 0
        for i = 1, math.min(#passos, PE_MIRA + 2) do
            local p = passos[i]
            if p.x == pos.x and p.y == pos.y and p.z == pos.z then
                feito = i
                break
            end
        end
        if feito > 0 or (passos[1].z == pos.z and dist(passos[1], pos) <= 1) then
            return passos[math.min(#passos, feito + PE_MIRA)]
        end
    end
    local r = rotaDoAlvo(alvo)
    local i, d = nil, nil
    if r then
        i, d = andamentoDaRota(r, pos)
    end
    if i and d <= 1 then
        return r.pontos[math.min(#r.pontos, i + PE_MIRA)]
    end
    return mira(alvo, pos)
end

-- Nome de criatura para comparar: sem o nivel do fim (" Lv 14", posto pelo servidor) e em minusculas, com os acentos do Latin-1.
local function nomeSimples(nome)
    return (nome:gsub(' Lv %d+$', ''):lower():gsub('[\192-\222]', function(c)
        return string.char(c:byte() + 32)
    end))
end

-- Dentro da area de caca: a criatura da missao mais perto que se ve; sem nenhuma, o centro da area, se houver caminho.
local function alvoNaArea(alvo, pos)
    local agora, chave = g_clock.millis(), alvo.t .. ':' .. chavePos(alvo)
    if cacando and cacando.chave == chave and agora - cacando.hora < CACANDO_MS then
        return cacando.alvo
    end
    local conta, melhor, menor = {}, nil, nil
    for _, nome in ipairs(type(alvo.alvos) == 'table' and alvo.alvos or {}) do
        conta[nomeSimples(nome)] = true
    end
    if next(conta) then
        for _, c in ipairs(g_map.getSpectators(pos, false)) do
            if c:isMonster() and not c:isDead() and conta[nomeSimples(c:getName())] then
                local em = c:getPosition()
                local d = em and em.z == pos.z and dist(em, pos)
                if d and (not menor or d < menor) then
                    melhor, menor = { x = em.x, y = em.y, z = em.z, perto = 1 }, d
                end
            end
        end
        if not melhor and dist(alvo, pos) > 4 then
            local passos = passosAte(pos, alvo, TETO_VIZINHO, PE_MIRA)
            local p = passos and passos[math.min(#passos, PE_MIRA)]
            melhor = p and { x = p.x, y = p.y, z = p.z, perto = 0 } or nil
        end
    end
    cacando = { hora = agora, chave = chave, alvo = melhor }
    return melhor
end

-- O passo para o rumo da cena: pelo caminho, desviando dos objetos do cais; sem caminho, a reta.
local function passoDaCena(pos)
    local agora, aqui = g_clock.millis(), chavePos(pos)
    if not cena.passo or cena.de ~= aqui or agora - cena.hora > 1000 then
        local passos = passosAte(pos, cena, TETO_VIZINHO, PE_MIRA)
        cena.passo = passos and passos[math.min(#passos, 2)] or cena
        cena.de, cena.hora = aqui, agora
    end
    return cena.passo
end

local porNosPes

local function atualizarSetaPe()
    local jogador, pos, m = g_game.getLocalPlayer(), posJogador(), missao(seguida)
    local alvo, chegou = nil, false
    if cena and jogador and pos then
        if cena.z ~= pos.z or dist(cena, pos) <= cena.perto then
            return tirarSetaPe()
        end
        return porNosPes(jogador, pos, passoDaCena(pos), cena, 0)
    end
    if jogador and pos and m and guiando() then
        alvo, chegou = alvoAtual(m, pos)
    end
    if alvo and chegou and alvo.t == 'area' then
        local c = alvoNaArea(alvo, pos)
        if c and dist(c, pos) > c.perto then
            return porNosPes(jogador, pos, c, c, m.tipo == 'principal' and 0 or 8)
        end
    end
    if not alvo or chegou or (alvo.x == pos.x and alvo.y == pos.y and alvo.z == pos.z) then
        return tirarSetaPe()
    end
    porNosPes(jogador, pos, rumoDaSeta(alvo, pos), alvo, m.tipo == 'principal' and 0 or 8)
end

-- Prende a seta ao jogador, virada para p (ou para o alvo, se p e o proprio quadrado). cor: 0 principal, 8 secundaria.
porNosPes = function(jogador, pos, p, alvo, cor)
    local dx, dy = p.x - pos.x, p.y - pos.y
    if dx == 0 and dy == 0 then
        dx, dy = alvo.x - pos.x, alvo.y - pos.y
    end
    local quadro = math.floor(math.atan2(dx, -dy) / (2 * math.pi) * 8 + 0.5) % 8 -- 0 norte, sentido do relogio
    local id = SETA_PE + cor + quadro
    if setaPe ~= id then
        tirarSetaPe()
    end
    -- volta tambem quando outro modulo limpa os efeitos do jogador
    if not jogador:getAttachedEffectById(id) then
        local e = g_attachedEffects.getById(id)
        if e then
            jogador:attachEffect(e)
        end
    end
    setaPe = id
end

-- ------------------------------------------------------------------ painel

local function irAte(m)
    local pos = posJogador()
    local alvo, chegou = pos and alvoAtual(m, pos)
    if alvo and not chegou then
        IrAndando.ir(alvo)
    elseif chegou then
        modules.game_textmessage.displayStatusMessage('Voc\234 j\225 chegou: ' .. alvo.nome .. '.')
    end
end

local function seguir(id)
    escolhida = id
    caminho, rastro, rotaMapa, proximaRota = nil, nil, nil, 0
    escolherSeguida()
    desenharMapas()
    atualizarPainel()
end

-- A janela do NPC (game_dialogonpc): o jogador clicou numa missao que ja tem ou que vai entregar; a seta passa para ela. rotulo: o
-- texto da opcao, que e o nome da missao ou o da quest.
function seguirPeloNome(rotulo)
    local achada
    for _, m in ipairs(dados.missoes) do
        if m.titulo == rotulo or m.titulo:gsub(' %(n\237vel %d+%)$', '') == rotulo then
            achada = m
            break
        elseif m.quest == rotulo and m.quest ~= '' and (not achada or antes(m, achada)) then
            achada = m
        end
    end
    if achada then
        seguir(achada.id)
    end
    return achada ~= nil
end

-- As cenas (game_abertura): para onde a seta nos pes aponta agora; d sem x, nenhum lugar; nil, a cena acabou.
function rumoDaCena(d)
    if not d then
        cena = nil
    elseif d.x then
        cena = { x = d.x, y = d.y, z = d.z, perto = tonumber(d.perto) or 0 }
    else
        cena = { x = 0, y = 0, z = -1, perto = 0 }
    end
end

-- Para o Quest Log: a missao (nomes da quest e da missao) esta marcada?
function estaMarcada(quest, titulo)
    return posicaoDaMarca(chaveMarca(quest, titulo)) ~= nil
end

-- Marca (sim) ou desmarca a missao. Marcada, ela vira a seguida e o painel aparece. Devolve false quando nao cabe ou nao da.
function marcarMissao(quest, titulo, sim)
    local chave = chaveMarca(quest, titulo)
    local i = posicaoDaMarca(chave)
    if not sim then
        if i then
            table.remove(marcas, i)
            salvarMarcas()
        end
        local m = missao(escolhida)
        if m and m.quest == quest and m.titulo == titulo then
            escolhida = nil
        end
        seguir(escolhida)
        return true
    end
    if i then
        return true
    end
    local alvo, quantas = nil, 0
    for _, m in ipairs(dados.missoes) do
        if m.quest == quest and m.titulo == titulo then
            alvo = m
        elseif marcada(m) then
            quantas = quantas + 1
        end
    end
    if not alvo then
        modules.game_textmessage.displayFailureMessage('Essa miss\227o n\227o est\225 no guia agora.')
        return false
    end
    if quantas >= MAX_MARCADAS then
        modules.game_textmessage.displayFailureMessage(string.format('O guia mostra at\233 %d miss\245es marcadas. Tire uma antes.', MAX_MARCADAS))
        return false
    end
    marcas[#marcas + 1] = chave
    salvarMarcas()
    g_settings.set(CHAVE_FECHADO, false)
    if not botao:isOn() then
        alternar()
    end
    seguir(alvo.id)
    return true
end

-- Nome do lugar ao lado do botao: os destinos da missao; as entradas de caverna so quando nao ha outro (a seta passa por elas).
local function lugarDe(m)
    local nomes, vistos = {}, {}
    for _, entrada in ipairs({ false, true }) do
        for _, d in ipairs(destinos(m)) do
            if (d.t == 'entrada') == entrada and not vistos[d.nome] then
                vistos[d.nome] = true
                nomes[#nomes + 1] = d.nome
            end
        end
        if #nomes > 0 then
            break
        end
    end
    return (nomes[1] or '') .. (#nomes > 1 and string.format(' (+%d)', #nomes - 1) or '')
end

-- Ao lado do botao da missao seguida: o destino de agora e quanto falta andar ate ele (era o texto embaixo da seta grande).
local function atualizarDistancia()
    local l, m, pos = linhaSeguida, missao(seguida), posJogador()
    if not l or l:isDestroyed() or not m then
        return
    end
    local alvo, chegou = nil, false
    if pos then
        alvo, chegou = alvoAtual(m, pos)
    end
    -- quanto falta andar: pela rota do minimapa (area de caca: ate a beirada dela); sem rota, em linha reta
    local falta = nil
    if alvo and not chegou then
        local r = rotaDoAlvo(alvo)
        local i, d = nil, nil
        if r then
            i, d = andamentoDaRota(r, pos)
        end
        falta = i and (#r.pontos - i + d) or dist(alvo, pos)
    end
    local texto = falta and string.format('%s (%d)', alvo.nome, falta) or lugarDe(m)
    local lugar = l:getChildById('lugar')
    if lugar:getText() ~= texto then
        lugar:setText(texto)
    end
end

-- Ato: nome e uma parte por ato (dourada = feito, clara = atual, apagada = por vir); na dica, quantos faltam para deixar a ilha.
local function mostrarAto(w, a)
    local n, total = tonumber(a.n) or 0, math.max(1, tonumber(a.total) or 5)
    w:getChildById('nome'):setText(a.nome or '')
    w:getChildById('numero'):setText((n >= 1 and n <= total) and string.format('%d de %d', n, total) or '')
    w:setTooltip(a.linha or '')
    local barra = w:getChildById('barra')
    barra:destroyChildren()
    local largura = math.floor((painel:getWidth() - 22 - 3 * (total - 1)) / total)
    for i = 1, total do
        local parte = g_ui.createWidget('GuiaAtoParte', barra)
        parte:setWidth(largura)
        if i < n or n > total then
            parte:setBackgroundColor('#c9962a')
        elseif i == n then
            parte:setBackgroundColor('#ffd257')
            parte:setBorderWidth(1)
            parte:setBorderColor('#fff3c4')
        else
            parte:setBackgroundColor('#ffffff1c')
        end
    end
end

local function ajustarAltura()
    if not painel or painel:isDestroyed() then
        return
    end
    local topo, ato = 26, painel:getChildById('ato')
    if ato:isVisible() then
        topo = topo + ato:getHeight() + 3
    end
    local lista, total = painel:getChildById('lista'), 0
    lista:setMarginTop(topo)
    for _, l in ipairs(lista:getChildren()) do
        local h = 24 -- fechada: so o nome
        if l:isOn() then
            h = h + l:getChildById('texto'):getHeight() + (l:getChildById('ir'):isExplicitlyVisible() and 27 or 6)
        end
        l:setHeight(h)
        total = total + h + 3
    end
    lista:setHeight(total)
    local pe = painel:getChildById('outras'):isExplicitlyVisible() and 20 or 0
    painel:setHeight(lista:isExplicitlyVisible() and total > 0 and topo + total + pe + 3 or topo)
end

function atualizarPainel()
    if not painel then
        return
    end
    local fechado = g_settings.getBoolean(CHAVE_FECHADO, false)
    local ordem, limite = {}, 0
    for _, m in ipairs(dados.missoes) do
        if visivel(m) then
            ordem[#ordem + 1] = m
            limite = limite + ((marcada(m) or m.id == seguida) and 1 or 0)
        end
    end
    -- fechada (o padrao): a missao seguida e as marcadas; aberta: ate MAX_LINHAS
    local aberta, curta = g_settings.getBoolean(CHAVE_LISTA, false), math.max(1, limite)
    limite = aberta and math.max(MAX_LINHAS, limite) or curta
    local outras, resto = painel:getChildById('outras'), #ordem - curta
    outras:setVisible(not fechado and resto > 0)
    outras:setText(aberta and 'Mostrar menos' or string.format(resto == 1 and '+ %d miss\227o' or '+ %d miss\245es', resto))
    painel:getChildById('cabecalho'):setText('Guia')
    painel:getChildById('recolher'):setText(fechado and '+' or '-')
    -- o ato fica a vista mesmo com o painel recolhido
    local ato, infoAto = painel:getChildById('ato'), type(dados.ato) == 'table' and dados.ato or nil
    ato:setVisible(infoAto ~= nil)
    if infoAto then
        mostrarAto(ato, infoAto)
    end
    local lista = painel:getChildById('lista')
    lista:destroyChildren()
    linhaSeguida = nil
    lista:setVisible(not fechado)
    table.sort(ordem, function(a, b)
        if (a.id == seguida) ~= (b.id == seguida) then
            return a.id == seguida
        end
        if marcada(a) ~= marcada(b) then
            return marcada(a)
        end
        if antes(a, b) ~= antes(b, a) then
            return antes(a, b)
        end
        return a.id < b.id
    end)
    for i, m in ipairs(ordem) do
        if i > limite or fechado then
            break
        end
        local l = g_ui.createWidget('GuiaLinha', lista)
        l:setOn(m.id == seguida or not seguida and i == 1)
        if m.id == seguida then
            linhaSeguida = l
        end
        l:getChildById('icone'):setImageSource(imagem(m))
        local titulo = l:getChildById('titulo')
        titulo:setText(m.titulo)
        titulo:setColor(m.tipo == 'principal' and '#ffe08a' or '#a8d6ff')
        -- clicar no nome da missao abre o Quest Log nela (pedido de 08/12/2026; m.quest = nome da quest no Quest Log)
        titulo:setPhantom(false)
        -- as Cacadas (12/12/2026) abrem a janela delas
        titulo:setTooltip(m.tarefa and tr('Abrir as Ca\231adas') or tr('Abrir no Quest Log'))
        titulo.onClick = function()
            seguir(m.id)
            local ql, cacadas = modules.game_questlog, modules.game_cacadas
            if m.tarefa then
                if cacadas and cacadas.abrir then
                    cacadas.abrir()
                end
            elseif ql and ql.abrirEm then
                ql.abrirEm(m.quest, m.titulo)
            end
        end
        if marcada(m) then
            titulo:setMarginRight(24)
            local tirar = l:getChildById('tirar')
            tirar:setVisible(true)
            tirar:setTooltip('Tirar do guia')
            tirar.onClick = function()
                marcarMissao(m.quest, m.titulo, false)
                if modules.game_questlog and modules.game_questlog.atualizarMarca then
                    modules.game_questlog.atualizarMarca()
                end
            end
        end
        l:getChildById('texto'):setText(m.texto)
        l:getChildById('texto'):setVisible(l:isOn())
        l:getChildById('lugar'):setText(lugarDe(m))
        l:getChildById('ir'):setText('Ir at\233 l\225')
        l:getChildById('ir'):setVisible(l:isOn() and #destinos(m) > 0)
        l:getChildById('lugar'):setVisible(l:isOn())
        l:getChildById('ir').onClick = function()
            seguir(m.id)
            irAte(m)
        end
        l.onClick = function()
            seguir(m.id)
        end
    end
    painel:setVisible(g_game.isOnline() and (#ordem > 0 or infoAto ~= nil) and botao ~= nil and botao:isOn())
    atualizarDistancia()
    scheduleEvent(ajustarAltura, 1)
    ajustarAltura()
end

local function colocarPainel()
    local salvo = g_settings.getNode(CHAVE_POS)
    local tela = rootWidget:getSize()
    local x, y = tonumber(salvo and salvo.x) or (g_platform.isMobile() and 184 or 12), tonumber(salvo and salvo.y) or (g_platform.isMobile() and 28 or 110)
    painel:setPosition({ x = math.max(0, math.min(x, tela.width - painel:getWidth())), y = math.max(0, math.min(y, tela.height - 40)) })
end

function alternar()
    local ver = not botao:isOn()
    botao:setOn(ver)
    g_settings.set(CHAVE_VER, ver)
    atualizarPainel()
    if not guiando() then
        tirarSetaPe()
        limparChao()
        limparRota()
    end
end

-- ------------------------------------------------------------------ protocolo e ciclo

-- Quadro "Missao concluida": o nome da missao e a recompensa, no alto da tela, por alguns segundos (clique fecha).
local function esconderConcluida()
    if fimConcluida then
        removeEvent(fimConcluida)
        fimConcluida = nil
    end
    if concluida then
        concluida:hide()
    end
end

local function mostrarConcluida(d)
    if not concluida then
        local raiz = modules.game_interface.getRootPanel()
        concluida = g_ui.createWidget('GuiaConcluida', raiz)
        concluida:addAnchor(AnchorTop, 'parent', AnchorTop)
        concluida:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        concluida:setMarginTop(g_platform.isMobile() and 60 or 112) -- embaixo do cartao de nivel (game_notifications)
        concluida.onClick = esconderConcluida
    end
    local lista = type(d.recompensas) == 'table' and d.recompensas or {}
    concluida:getChildById('cabecalho'):setText('Miss\227o conclu\237da!')
    concluida:getChildById('titulo'):setText(tostring(d.titulo or ''))
    local r = concluida:getChildById('recompensas')
    r:setText(#lista > 0 and ('Recompensa: ' .. table.concat(lista, ', ')) or '')
    r:setVisible(#lista > 0)
    concluida:show()
    concluida:raise()
    -- a altura depois que os textos quebram as linhas
    scheduleEvent(function()
        if concluida and concluida:isVisible() then
            local fim = r:isVisible() and r or concluida:getChildById('titulo')
            concluida:setHeight(fim:getY() + fim:getHeight() - concluida:getY() + 10)
        end
    end, 1)
    if fimConcluida then
        removeEvent(fimConcluida)
    end
    fimConcluida = scheduleEvent(esconderConcluida, DURA_CONCLUIDA)
end

-- Ate onde o quadro "Missao concluida" desce na tela, ou 0 com ele fechado: o titulo do ato (game_abertura) aparece embaixo.
function fimDoQuadro()
    return concluida and concluida:isVisible() and concluida:getY() + concluida:getHeight() or 0
end

local function aoReceber(protocolo, opcode, d)
    if type(d) == 'table' and d.acao == 'concluida' then
        mostrarConcluida(d)
        return
    end
    if type(d) ~= 'table' or d.acao ~= 'estado' or type(d.missoes) ~= 'table' then
        return
    end
    d.saidas = type(d.saidas) == 'table' and d.saidas or {}
    d.bocas = type(d.bocas) == 'table' and d.bocas or {}
    local antigas = dados.missoes
    dados = d
    verAceitas(antigas)
    caminho, rastro = nil, nil
    escolherSeguida()
    desenharMapas()
    atualizarPainel()
end

local function aoTique()
    if not g_game.isOnline() then
        return
    end
    atualizarIconesNpc()
    local agora = g_clock.millis()
    if agora >= proximaRota then -- antes do chao: ele segue a rota
        proximaRota = agora + ROTA_MS
        atualizarRota()
        atualizarDistancia()
    end
    if agora >= proximoChao then
        proximoChao = agora + CHAO_MS
        desenharChao()
    end
    atualizarSetaPe()
    posicionarRotulo()
end

local function aoEntrar()
    local area = painelDoMapa()
    if not rotulo and area then
        rotulo = g_ui.createWidget('GuiaDestino', area)
    end
    carregarMarcas()
    lerAceitas()
    colocarPainel()
    atualizarPainel()
    relogio = relogio or cycleEvent(aoTique, 80)
    -- ao reconectar com o personagem ainda online o servidor nao manda o estado sozinho. "2": entende missao sem NPC (as Cacadas);
    -- "3": e as do Quest Log (livro)
    scheduleEvent(function()
        local protocolo = g_game.getProtocolGame()
        if g_game.isOnline() and protocolo then
            protocolo:sendExtendedOpcode(OPCODE, '3 pedir')
        end
    end, 1500)
end

local function aoSair()
    dados = { missoes = {}, saidas = {} }
    seguida, escolhida, caminho, cena, cacando = nil, nil, nil, nil, nil
    marcas, aceitas = {}, {}
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
    limparIconesNpc()
    tirarSetaPe()
    limparChao()
    limparRota()
    esconderConcluida()
    desenharMapas()
    if painel then
        painel:hide()
    end
end

function init()
    contaMapas = math.max(contaMapas, g_clock.millis())
    g_ui.importStyle('guiamissoes')
    registrarEfeitos()
    painel = g_ui.createWidget('GuiaPainel', rootWidget)
    -- no celular o painel aberto cobre boa parte do mapa: comeca recolhido
    if g_platform.isMobile() and not g_settings.exists(CHAVE_FECHADO) then
        g_settings.set(CHAVE_FECHADO, true)
    end
    painel:getChildById('recolher').onClick = function()
        g_settings.set(CHAVE_FECHADO, not g_settings.getBoolean(CHAVE_FECHADO, false))
        atualizarPainel()
    end
    painel:getChildById('outras').onClick = function()
        g_settings.set(CHAVE_LISTA, not g_settings.getBoolean(CHAVE_LISTA, false))
        atualizarPainel()
    end
    painel.onDragEnter = function(w, mousePos)
        w.arraste = { x = mousePos.x - w:getX(), y = mousePos.y - w:getY() }
        return true
    end
    painel.onDragMove = function(w, mousePos)
        w:setPosition({ x = mousePos.x - w.arraste.x, y = mousePos.y - w.arraste.y })
        return true
    end
    painel.onDragLeave = function(w)
        g_settings.setNode(CHAVE_POS, { x = w:getX(), y = w:getY() })
        colocarPainel()
        return true
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    botao = modules.client_topmenu.addRightGameToggleButton('guiaMissoesButton', 'Guia de miss\245es (Ctrl+Shift+G)',
        '/images/options/button_questlog_tracker', alternar)
    botao:setOn(g_settings.getBoolean(CHAVE_VER, true))
    g_keyboard.bindKeyDown('Ctrl+Shift+G', alternar)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    g_keyboard.unbindKeyDown('Ctrl+Shift+G')
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    aoSair()
    for _, d in pairs(mapas) do
        if not d.mapa:isDestroyed() then
            limparMapa(d.mapa)
            limparRotaDoMapa(d.mapa)
        end
    end
    mapas, rotaNoMapa = {}, {}
    for _, w in ipairs({ painel, botao, concluida, rotulo }) do
        if w and not w:isDestroyed() then
            w:destroy()
        end
    end
    painel, botao, concluida, rotulo = nil, nil, nil, nil
end
