-- Guia de missoes. O servidor (datapack lib/core/guia_missoes.lua, opcode estendido 131 v1, docs/protocolo.md do mmo-jjk) manda
-- as missoes que o jogador pode pegar, fazer ou entregar. Aqui: icone sobre a cabeca do NPC e no minimapa (losango dourado =
-- principal, circulo azul = secundaria; "!" disponivel, "?" para entregar, apagado em andamento), areas e pontos da missao
-- seguida no minimapa e no mapa da Enciclopedia, seta na tela do jogo e o painel. Ctrl+Shift+G mostra ou esconde o painel.
-- Na ilha o painel mostra tambem o ato da historia (dados.ato = { n, total, nome, linha }; 0 = Prologo, total + 1 = Epilogo):
-- quantos atos faltam para deixar a ilha.
-- Imagens: data/images/guia (tools/assets/gerar_icones_guia.py no mmo-jjk).
local OPCODE = 131
local IMG = '/images/guia/'
local CHAVE_POS, CHAVE_VER, CHAVE_FECHADO = 'guiaMissoesPos', 'guiaMissoesVer', 'guiaMissoesFechado'
local PRIORIDADE = { entregar = 1, disponivel = 2, andamento = 3 }
local RAIO_SETA = 120        -- distancia da seta ao personagem, em pixels
local CHEGOU = 3             -- a esta distancia de um ponto, a seta some
local REFAZER_MS = 4000      -- de quanto em quanto tempo o caminho da seta e refeito
local MAX_LINHAS = 4

local dados = { missoes = {}, saidas = {} }
local seguida, escolhida = nil, nil      -- id da missao seguida; escolhida = o jogador clicou nela
local painel, botao, seta = nil, nil, nil
local concluida, fimConcluida = nil, nil   -- quadro "Missao concluida" e o evento que o esconde
local DURA_CONCLUIDA = 9000
local relogio = nil
local mapas = {}                         -- [minimapa] = { widgets }
local EFEITO = 9100                       -- ids dos efeitos presos aos NPCs (9100 a 9105)
local DESTAQUE = 9106                     -- quadrado vermelho pulsando em volta do NPC (m.destaque)
local idEfeito = {}                      -- [imagem] = id
local iconesNpc = {}                     -- [id da criatura] = { efeito, destaque }
local caminho = nil                      -- { alvo, pontos, hora, pos }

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

-- ordem de importancia: principal antes da secundaria; entregar, disponivel e em andamento
local function antes(a, b)
    if a.tipo ~= b.tipo then
        return a.tipo == 'principal'
    end
    return PRIORIDADE[a.estado] < PRIORIDADE[b.estado]
end

-- ------------------------------------------------------------------ destino da missao seguida

-- Para onde ir: o NPC (pegar e entregar) ou os destinos da missao. NPC dentro de caverna (o servidor manda npc.entrada): antes,
-- a entrada dela; sem ela, quem estava fora ficava sem seta e o "Ir ate la" nao fazia nada (Jardineiro Oco, 04/12/2026).
local function destinos(m)
    if not m then
        return {}
    end
    if m.estado ~= 'andamento' then
        local npc = { t = 'npc', nome = m.npc.nome, x = m.npc.x, y = m.npc.y, z = m.npc.z }
        local e = m.npc.entrada
        if type(e) == 'table' then
            return { { t = 'entrada', nome = e.nome, x = e.x, y = e.y, z = e.z }, npc }
        end
        return { npc }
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

-- A caverna (entrada de dados.saidas) em que o ponto esta, ou nil. As cavernas dividem o andar 8 e nao se ligam.
local function cavernaDe(p)
    for _, s in ipairs(dados.saidas) do
        if s.z == p.z and math.abs(p.x - s.cx) <= s.rx + 8 and math.abs(p.y - s.cy) <= s.ry + 8 then
            return s
        end
    end
end

-- Destino mais perto do jogador no andar (e na caverna) dele. Nas cavernas sem destino, a escada de saida. Devolve o destino e se ja chegou.
local function alvoAtual(m, pos)
    local melhor, menor
    local aqui = cavernaDe(pos)
    for _, d in ipairs(destinos(m)) do
        if d.z == pos.z and cavernaDe(d) == aqui then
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

local function escolherSeguida()
    if escolhida and missao(escolhida) then
        seguida = escolhida
        return
    end
    escolhida, seguida = nil, nil
    local melhor
    for _, m in ipairs(dados.missoes) do
        if not melhor or antes(m, melhor) then
            melhor = m
        end
    end
    seguida = melhor and melhor.id
end

-- ------------------------------------------------------------------ icones nos NPCs

-- Para cada NPC, a missao mais importante dele.
local function missaoDoNpc()
    local por = {}
    for _, m in ipairs(dados.missoes) do
        local k = m.npc.nome .. ':' .. m.npc.x .. ':' .. m.npc.y
        local o = por[k]
        -- entregar vem antes de tudo; depois disponivel; em cada um, a principal primeiro
        if not o or PRIORIDADE[m.estado] < PRIORIDADE[o.estado] or (m.estado == o.estado and m.tipo == 'principal') then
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
            local e = g_attachedEffects.registerByImage(EFEITO + k, 'Guia - ' .. tipo .. ' ' .. estado, IMG .. tipo .. '_' .. estado, true)
            e:setSize({ width = 32, height = 32 })
            e:setOffset(22, 70)
            e:setOnTop(true)
            e:setCanDrawOnUI(false)
            e:setBounce(0, 4, 1600)
            e:setDisableWalkAnimation(true)
            idEfeito[IMG .. tipo .. '_' .. estado] = EFEITO + k
            k = k + 1
        end
    end
    local q = g_attachedEffects.registerByImage(DESTAQUE, 'Guia - destaque', IMG .. 'destaque', true)
    q:setSize({ width = 104, height = 104 })
    q:setOffset(40, 36)
    q:setOnTop(true)
    q:setCanDrawOnUI(false)
    q:setFade(45, 55, 900)
    q:setDisableWalkAnimation(true)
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

local function filtrarAndar(minimap)
    local cam = minimap:getCameraPosition()
    for _, w in ipairs(mapas[minimap] or {}) do
        if not w:isDestroyed() then
            w:setVisible(cam ~= nil and cam.z == w.andar)
        end
    end
end

local function limparMapa(minimap)
    for _, w in ipairs(mapas[minimap] or {}) do
        if not w:isDestroyed() then
            w:destroy()
        end
    end
    mapas[minimap] = {}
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
    table.insert(mapas[minimap], w)
end

local function desenharMapa(minimap)
    if minimap:isDestroyed() then
        mapas[minimap] = nil
        return
    end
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
            table.insert(mapas[minimap], w)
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
    filtrarAndar(minimap)
end

-- Chamada pelo game_minimap e pela Enciclopedia quando o mapa deles existe.
function camada(minimap)
    if not minimap then
        return
    end
    if not mapas[minimap] then
        mapas[minimap] = {}
        minimap:setClipping(true)
        local original = minimap.onCameraPositionChange
        minimap.onCameraPositionChange = function(self, ...)
            if original then
                original(self, ...)
            end
            filtrarAndar(self)
        end
    end
    desenharMapa(minimap)
end

local function desenharMapas()
    for minimap in pairs(mapas) do
        desenharMapa(minimap)
    end
end

-- ------------------------------------------------------------------ seta

local function painelDoMapa()
    return modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
end

-- Proximo ponto a mirar: segue as estradas e pontes (IrAndando.planejar) quando o alvo esta longe.
local function mira(alvo, pos)
    if dist(alvo, pos) <= 20 or not IrAndando.planejar then
        return alvo
    end
    local agora = g_clock.millis()
    if not caminho or caminho.alvo.x ~= alvo.x or caminho.alvo.y ~= alvo.y or caminho.alvo.z ~= alvo.z
        or (agora - caminho.hora > REFAZER_MS and dist(caminho.pos, pos) > 16) then
        caminho = { alvo = alvo, hora = agora, pos = { x = pos.x, y = pos.y, z = pos.z }, pontos = IrAndando.planejar(pos, alvo) }
    end
    local pontos = caminho.pontos
    if not pontos or #pontos == 0 then
        return alvo
    end
    local k, menor = 1, nil
    for i, p in ipairs(pontos) do
        local d = dist(p, pos)
        if not menor or d <= menor then
            k, menor = i, d
        end
    end
    while k < #pontos and dist(pontos[k], pos) < 12 do
        k = k + 1
    end
    return pontos[k]
end

local function esconderSeta()
    if seta then
        seta:setVisible(false)
    end
end

local function atualizarSeta()
    local area, pos, m = painelDoMapa(), posJogador(), missao(seguida)
    if not seta or not area or not pos or not m or not botao or not botao:isOn() then
        return esconderSeta()
    end
    local alvo, chegou = alvoAtual(m, pos)
    if not alvo or chegou or (alvo.x == pos.x and alvo.y == pos.y) then
        return esconderSeta()
    end
    local p = mira(alvo, pos)
    local dx, dy = p.x - pos.x, p.y - pos.y
    if dx == 0 and dy == 0 then
        dx, dy = alvo.x - pos.x, alvo.y - pos.y
    end
    local ang = math.atan2(dx, -dy)                       -- 0 = para cima, sentido do relogio
    local quadro = math.floor(ang / (2 * math.pi) * 16 + 0.5) % 16
    seta:setImageSource(IMG .. 'seta_' .. m.tipo)
    seta:setImageClip({ x = quadro * 64, y = 0, width = 64, height = 64 })
    local centro = area:getTilePoint(pos)
    if not centro or (centro.x == 0 and centro.y == 0) then
        return esconderSeta()
    end
    local vista = area:getVisibleDimension()
    local tile = math.max(1, area:getWidth() / math.max(1, vista.width))
    local cx, cy = centro.x + tile / 2, centro.y + tile / 2
    seta:setPosition({ x = math.floor(cx + math.sin(ang) * RAIO_SETA - 32), y = math.floor(cy - math.cos(ang) * RAIO_SETA - 32) })
    seta:getChildById('distancia'):setText(string.format('%s (%d)', alvo.nome, dist(alvo, pos)))
    seta:setVisible(true)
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
    caminho = nil
    escolherSeguida()
    desenharMapas()
    atualizarPainel()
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

-- Bloco do ato: nome, uma parte por ato (dourada = feito, clara = atual, apagada = por vir) e quantos faltam para deixar a ilha.
local function mostrarAto(w, a)
    local n, total = tonumber(a.n) or 0, math.max(1, tonumber(a.total) or 5)
    w:getChildById('nome'):setText(a.nome or '')
    w:getChildById('numero'):setText((n >= 1 and n <= total) and string.format('%d de %d', n, total) or '')
    w:getChildById('linha'):setText(a.linha or '')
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
        local h = 4 + ato:getChildById('nome'):getHeight() + 4 + 6 + 4 + ato:getChildById('linha'):getHeight() + 5
        ato:setHeight(h)
        topo = topo + h + 4
    end
    local lista, total = painel:getChildById('lista'), 0
    lista:setMarginTop(topo)
    for _, l in ipairs(lista:getChildren()) do
        local h = 24 + l:getChildById('texto'):getHeight() + 28
        l:setHeight(h)
        total = total + h + 4
    end
    lista:setHeight(total)
    painel:setHeight(lista:isVisible() and total > 0 and topo + total + 4 or topo)
end

function atualizarPainel()
    if not painel then
        return
    end
    local fechado = g_settings.getBoolean(CHAVE_FECHADO, false)
    painel:getChildById('cabecalho'):setText(string.format('Guia de miss\245es (%d)', #dados.missoes))
    painel:getChildById('recolher'):setText(fechado and '+' or '-')
    -- o ato fica a vista mesmo com o painel recolhido
    local ato, infoAto = painel:getChildById('ato'), type(dados.ato) == 'table' and dados.ato or nil
    ato:setVisible(infoAto ~= nil)
    if infoAto then
        mostrarAto(ato, infoAto)
    end
    local lista = painel:getChildById('lista')
    lista:destroyChildren()
    lista:setVisible(not fechado)
    local ordem = {}
    for _, m in ipairs(dados.missoes) do
        ordem[#ordem + 1] = m
    end
    table.sort(ordem, function(a, b)
        if (a.id == seguida) ~= (b.id == seguida) then
            return a.id == seguida
        end
        if antes(a, b) ~= antes(b, a) then
            return antes(a, b)
        end
        return a.id < b.id
    end)
    for i, m in ipairs(ordem) do
        if i > MAX_LINHAS or fechado then
            break
        end
        local l = g_ui.createWidget('GuiaLinha', lista)
        l:setOn(m.id == seguida)
        l:getChildById('icone'):setImageSource(imagem(m))
        local titulo = l:getChildById('titulo')
        titulo:setText(m.titulo)
        titulo:setColor(m.tipo == 'principal' and '#ffe08a' or '#a8d6ff')
        -- clicar no nome da missao abre o Quest Log nela (pedido de 08/12/2026; m.quest = nome da quest no Quest Log)
        titulo:setPhantom(false)
        titulo:setTooltip(tr('Abrir no Quest Log'))
        titulo.onClick = function()
            seguir(m.id)
            local ql = modules.game_questlog
            if ql and ql.abrirEm then
                ql.abrirEm(m.quest, m.titulo)
            end
        end
        l:getChildById('texto'):setText(m.texto)
        l:getChildById('lugar'):setText(lugarDe(m))
        l:getChildById('ir'):setText('Ir at\233 l\225')
        l:getChildById('ir'):setVisible(#destinos(m) > 0)
        l:getChildById('ir').onClick = function()
            seguir(m.id)
            irAte(m)
        end
        l.onClick = function()
            seguir(m.id)
        end
    end
    painel:setVisible(g_game.isOnline() and (#dados.missoes > 0 or infoAto ~= nil) and botao ~= nil and botao:isOn())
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
    if not ver then
        esconderSeta()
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
        concluida:setMarginTop(g_platform.isMobile() and 60 or 96)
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

local function aoReceber(protocolo, opcode, d)
    if type(d) == 'table' and d.acao == 'concluida' then
        mostrarConcluida(d)
        return
    end
    if type(d) ~= 'table' or d.acao ~= 'estado' or type(d.missoes) ~= 'table' then
        return
    end
    d.saidas = type(d.saidas) == 'table' and d.saidas or {}
    dados = d
    caminho = nil
    escolherSeguida()
    desenharMapas()
    atualizarPainel()
end

local function aoTique()
    if not g_game.isOnline() then
        return
    end
    atualizarIconesNpc()
    atualizarSeta()
end

local function aoEntrar()
    local area = painelDoMapa()
    if not seta and area then
        seta = g_ui.createWidget('GuiaSeta', area)
    end
    colocarPainel()
    atualizarPainel()
    relogio = relogio or cycleEvent(aoTique, 80)
    -- ao reconectar com o personagem ainda online o servidor nao manda o estado sozinho
    scheduleEvent(function()
        local protocolo = g_game.getProtocolGame()
        if g_game.isOnline() and protocolo then
            protocolo:sendExtendedOpcode(OPCODE, '1 pedir')
        end
    end, 1500)
end

local function aoSair()
    dados = { missoes = {}, saidas = {} }
    seguida, escolhida, caminho = nil, nil, nil
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
    limparIconesNpc()
    esconderSeta()
    esconderConcluida()
    desenharMapas()
    if painel then
        painel:hide()
    end
end

function init()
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
    for minimap in pairs(mapas) do
        if not minimap:isDestroyed() then
            limparMapa(minimap)
        end
    end
    mapas = {}
    for _, w in ipairs({ painel, botao, seta, concluida }) do
        if w and not w:isDestroyed() then
            w:destroy()
        end
    end
    painel, botao, seta, concluida = nil, nil, nil, nil
end
