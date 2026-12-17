local iconTopMenu = nil
-- @ Minimap
local otmm = true
-- Minimapa que o jogador vai explorando, salvo na pasta dele. Desde 04/12/2026 o nome e outro: o /minimap.otmm antigo guarda a
-- ilha antiga (Cisma dos Clas), que saiu do mapa, e ela voltaria ao minimapa. O mapa do mundo vem de /data/minimap.otmm.
MINIMAPA_JOGADOR = '/minimap-eryndor.otmm'
local oldPos = nil
local fullscreenWidget
local virtualFloor = 7
local QUADROS_DIA, LARGURA_DIA, ALTURA_DIA = 48, 48, 44 -- images/dia: um quadro a cada meia hora do jogo
local ANDAR_TERREO = 7
local currentDayTime = {
    h = 12,
    m = 0
}

-- Nome do lugar mais perto (data/mundo_lugares.json), no cabecalho.
local ALCANCE_LUGAR = { caca = 45, caverna = 12, bairro = 30, cidade = 70, estacao = 8, regiao = 260, zona_verde = 260, zona_amarela = 260,
    zona_vermelha = 260, zona_preta = 260 }
local lugares = nil

local function lerLugares()
    lugares = {}
    if not g_resources.fileExists('/data/mundo_lugares.json') then
        return
    end
    local ok, dados = pcall(function()
        return json.decode(g_resources.readFileContents('/data/mundo_lugares.json'))
    end)
    for _, l in ipairs(ok and type(dados) == 'table' and dados.lugares or {}) do
        if l.nome and ALCANCE_LUGAR[l.tipo] then
            table.insert(lugares, l)
        end
    end
end

local function atualizarLugar(pos)
    if not lugares then
        lerLugares()
    end
    local nome, melhor = nil, 1
    for _, l in ipairs(lugares) do
        -- proporcional ao alcance: um lugar pequeno e perto ganha da regiao inteira
        local d = math.max(math.abs(l.x - pos.x), math.abs(l.y - pos.y)) / ALCANCE_LUGAR[l.tipo]
        if d < melhor and (l.z == pos.z or pos.z <= ANDAR_TERREO) then
            nome, melhor = l.nome, d
        end
    end
    if not nome then
        nome = pos.z > ANDAR_TERREO and tr('Subsolo') or 'Eryndor'
    end
    nome = nome:gsub('%s*%(%d+%-%d+%)$', '')
    local rotulo = mapController.ui.lugar
    rotulo:setTooltip(nome)
    local maximo = math.max(8, math.floor((mapController.ui:getWidth() - 70) / 7))
    rotulo:setText(#nome > maximo and (nome:sub(1, maximo - 2) .. '..') or nome)
end

local function refreshVirtualFloors()
    local diferenca = ANDAR_TERREO - virtualFloor
    mapController.ui.andar:setText(diferenca == 0 and tr('Térreo') or string.format('%+d', diferenca))
end

local function onPositionChange()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    local pos = player:getPosition()
    if not pos then
        return
    end

    local minimapWidget = mapController.ui.minimapBorder.minimap
    if not (minimapWidget) or minimapWidget:isDragging() then
        return
    end

    if not minimapWidget.fullMapView then
        minimapWidget:setCameraPosition(pos)
    end

    minimapWidget:setCrossPosition(pos)
    virtualFloor = pos.z
    refreshVirtualFloors()
    mapController.ui.coordenada:setText(string.format('%d, %d', pos.x, pos.y))
    atualizarLugar(pos)
end

mapController = Controller:new()
mapController:setUI('minimap', modules.game_interface.getMainRightPanel())

function onChangeWorldTime(hour, minute)
--[[ 

check 
tfs c++ (old) : void ProtocolGame::sendWorldTime()
tfs lua (new) : function Player.sendWorldTime(self, time)
Canary: void ProtocolGame::sendTibiaTime(int32_t time)
 ]]

    currentDayTime = {
        h = hour % 24,
        m = minute
    }

    mapController:scheduleEvent(function()
        local nextH = currentDayTime.h
        local nextM = currentDayTime.m + 12
        if nextM >= 60 then
            nextH = nextH + 1
            nextM = nextM - 60
        end

        onChangeWorldTime(nextH, nextM)
    end, 30000, 'dayTime')

    local quadro = math.floor((currentDayTime.h * 60 + currentDayTime.m) / (24 * 60 / QUADROS_DIA)) % QUADROS_DIA
    mapController.ui.dia:setImageClip(string.format('%d 0 %d %d', quadro * LARGURA_DIA, LARGURA_DIA, ALTURA_DIA))
    mapController.ui.dia:setTooltip(string.format('%02d:%02d', currentDayTime.h, currentDayTime.m))
end

function mapController:onInit()
    self.ui.minimapBorder.minimap:getChildById('floorUpButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('floorDownButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('zoomInButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('zoomOutButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('resetButton'):hide()
    -- M com o chat desligado abre o mapa do mundo (aba Mapa da Enciclopedia; pedido de 02/12/2026)
    Keybind.new('Windows', 'Mapa do mundo', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'M' }, '')
    Keybind.bind('Windows', 'Mapa do mundo', { { type = KEY_DOWN, callback = openCyclopediaMap } })
end

-- FusionTsu: pontinho amarelo, sem nome, onde tem boss (tipo "boss" em /data/mundo_lugares.json, gerado por
-- tools/mundo/gerar_minimapa.py). So aparece no andar do boss. O mapa da Cyclopedia faz o mesmo (game_cyclopedia/tab/map).
function criarPontoBoss()
    local ponto = g_ui.createWidget('UIWidget')
    ponto:resize(6, 6)
    ponto:setBackgroundColor('#ffd800')
    ponto:setBorderWidth(1)
    ponto:setBorderColor('#3a2a00')
    ponto:setPhantom(true)
    return ponto
end

function pontosDeBoss(minimap)
    if minimap.pontosBoss or not g_resources.fileExists('/data/mundo_lugares.json') then
        return
    end
    local ok, dados = pcall(function()
        return json.decode(g_resources.readFileContents('/data/mundo_lugares.json'))
    end)
    if not ok or type(dados) ~= 'table' or type(dados.lugares) ~= 'table' then
        return
    end
    minimap.pontosBoss = {}
    for _, lugar in ipairs(dados.lugares) do
        if lugar.tipo == 'boss' then
            local ponto = criarPontoBoss()
            ponto.andar = lugar.z
            minimap:addAlternativeWidget(ponto, { x = lugar.x, y = lugar.y, z = lugar.z }, -10)
            table.insert(minimap.pontosBoss, ponto)
        end
    end
    local function filtrar(self)
        local cam = self:getCameraPosition()
        for _, ponto in ipairs(self.pontosBoss or {}) do
            ponto:setVisible(cam ~= nil and cam.z == ponto.andar)
        end
    end
    local zoomOriginal = minimap.onZoomChange
    minimap.onZoomChange = function(self, ...)
        zoomOriginal(self, ...)
        filtrar(self)
    end
    local cameraOriginal = minimap.onCameraPositionChange
    minimap.onCameraPositionChange = function(self, ...)
        if cameraOriginal then
            cameraOriginal(self, ...)
        end
        filtrar(self)
    end
    minimap:setAlternativeWidgetsVisible(true)
    filtrar(minimap)
end

-- FusionTsu (pedido do Adriano em 04/12/2026): marcas fixas do mapa, de /data/mundo_marcas.json (gerado por
-- tools/mundo/gerar_marcas_mapa.py no repositorio do jogo). Servem ao minimapa e ao mapa da Enciclopedia (game_cyclopedia).
--   camadaServicos: o icone da funcao de cada NPC que presta servico (loja, cura, barco...) e dos baus da cidade, com o nome
--     e a funcao na dica; o clique leva andando ate la. Icones em /images/servicos (tools/assets/gerar_icones_servicos.py).
--     De longe, os icones que ficariam um em cima do outro viram um so (o da funcao mais importante), com todos na dica.
--   camadaPz: o contorno verde das zonas de protecao (PZ), por dentro da borda.
-- As marcas do guia de missoes (game_guiamissoes) ficam por cima dos icones: o "!" de um NPC que tambem vende nao some.
local MARCAS_ARQ = '/data/mundo_marcas.json'
local GROSSURA_PZ, COR_PZ, BORDA_PZ = 3, '#4fe36a', '#0b2e12'
local marcas = nil

-- O arquivo e UTF-8 e o texto do cliente e Latin-1: cada acento (2 bytes) vira 1 byte.
local function latin1(s)
    return (tostring(s or ''):gsub('[\194\195][\128-\191]', function(c)
        local a, b = c:byte(1, 2)
        return string.char((a - 194) * 64 + b)
    end))
end

local function lerMarcas()
    if marcas then
        return marcas
    end
    marcas = { funcoes = {}, ordem = {}, servicos = {}, pz = {} }
    if not g_resources.fileExists(MARCAS_ARQ) then
        return marcas
    end
    local ok, dados = pcall(function()
        return json.decode(g_resources.readFileContents(MARCAS_ARQ))
    end)
    if not ok or type(dados) ~= 'table' then
        g_logger.warning('[minimap] nao foi possivel ler ' .. MARCAS_ARQ)
        return marcas
    end
    for i, f in ipairs(dados.funcoes or {}) do
        marcas.funcoes[f.id] = latin1(f.nome)
        marcas.ordem[f.id] = i
    end
    for _, s in ipairs(dados.servicos or {}) do
        if marcas.funcoes[s.funcao] then
            table.insert(marcas.servicos, { nome = latin1(s.nome), funcao = s.funcao, x = s.x, y = s.y, z = s.z })
        end
    end
    -- a funcao mais importante primeiro (ela fica com o icone quando varios se juntam), depois de cima para baixo
    table.sort(marcas.servicos, function(a, b)
        if a.funcao ~= b.funcao then
            return marcas.ordem[a.funcao] < marcas.ordem[b.funcao]
        end
        return a.y < b.y or (a.y == b.y and a.x < b.x)
    end)
    marcas.pz = type(dados.pz) == 'table' and dados.pz or {}
    return marcas
end

-- indice logo acima dos widgets das listas dadas (as camadas de baixo do mapa)
local function acimaDe(minimap, ...)
    local indice = 1
    for _, lista in ipairs({ ... }) do
        for _, w in ipairs(lista or {}) do
            indice = math.max(indice, minimap:getChildIndex(w) + 1)
        end
    end
    return indice
end

-- pixels por tile no zoom atual (o mapa da Enciclopedia nao usa a mesma escala do minimapa para o mesmo zoom)
local function pixelsPorTile(minimap, cam)
    local a = minimap:getTileRect(cam)
    local b = minimap:getTileRect({ x = cam.x + 64, y = cam.y, z = cam.z })
    if a and b and a.x ~= b.x then
        return math.abs(b.x - a.x) / 64
    end
    return 2 ^ minimap:getZoom()
end

local function tamanhoServico(escala)
    if escala >= 2 then
        return 18
    elseif escala >= 1 then
        return 16
    end
    return 14
end

local function dicaServicos(grupo)
    local porFuncao, ordem = {}, {}
    for _, s in ipairs(grupo) do
        local f = porFuncao[s.funcao]
        if not f then
            f = { nomes = {}, conta = {} }
            porFuncao[s.funcao] = f
            table.insert(ordem, s.funcao)
        end
        if not f.conta[s.nome] then
            table.insert(f.nomes, s.nome)
        end
        f.conta[s.nome] = (f.conta[s.nome] or 0) + 1
    end
    local function nomes(f)
        local lista = {}
        for _, nome in ipairs(f.nomes) do
            table.insert(lista, f.conta[nome] > 1 and string.format('%s (%d)', nome, f.conta[nome]) or nome)
        end
        return table.concat(lista, ', ')
    end
    local linhas = {}
    if #ordem == 1 then
        linhas = { nomes(porFuncao[ordem[1]]), marcas.funcoes[ordem[1]] }
    else
        for _, id in ipairs(ordem) do
            table.insert(linhas, marcas.funcoes[id] .. ': ' .. nomes(porFuncao[id]))
        end
    end
    if #grupo > 1 then
        table.insert(linhas, '(aproxime o mapa para separar)')
    end
    table.insert(linhas, '(clique para ir andando)')
    return table.concat(linhas, '\n')
end

-- Mostra so os icones do andar da camera; de longe, junta os que ficariam um em cima do outro.
local function arrumarServicos(minimap)
    local cam = minimap:getCameraPosition()
    local zoom = minimap:getZoom()
    local chave = cam and (zoom .. ':' .. cam.z) or ''
    if minimap.servicosChave == chave then
        return
    end
    minimap.servicosChave = chave
    local escala = cam and pixelsPorTile(minimap, cam) or 1
    local lado, aceitos = tamanhoServico(escala), {}
    for _, w in ipairs(minimap.servicos) do
        local s = w.servico
        if cam and cam.z == s.z then
            local junto = nil
            for _, a in ipairs(aceitos) do
                if math.max(math.abs(a.servico.x - s.x), math.abs(a.servico.y - s.y)) * escala < lado * 0.9 then
                    junto = a
                    break
                end
            end
            if junto then
                table.insert(junto.grupo, s)
            else
                w.grupo = { s }
                table.insert(aceitos, w)
            end
        end
        w:setVisible(false)
    end
    for _, w in ipairs(aceitos) do
        w:setSize({ width = lado, height = lado })
        w:setTooltip(dicaServicos(w.grupo))
        w:setVisible(true)
    end
end

function camadaServicos(minimap)
    if not minimap or minimap.servicos then
        return
    end
    local dados = lerMarcas()
    minimap.servicos = {}
    if #dados.servicos == 0 then
        return
    end
    minimap:setClipping(true)
    local indice = acimaDe(minimap, minimap.camadaZonas, minimap.linhasPz) -- por cima da cor das zonas e da linha da PZ
    for _, s in ipairs(dados.servicos) do
        local w = g_ui.createWidget('UIWidget')
        w:setFocusable(false)
        w:setImageSource('/images/servicos/' .. s.funcao)
        w:setImageSmooth(true)
        w:resize(18, 18)
        w.servico = s
        w.pos = { x = s.x, y = s.y, z = s.z }
        IrAndando.prepararClique(w)
        w.onMouseRelease = function(widget, mousePos, botao)
            if IrAndando.cliqueValido(widget, mousePos, botao) then
                IrAndando.ir(widget.pos)
            end
            return botao == MouseLeftButton
        end
        minimap:insertChild(math.min(indice, minimap:getChildCount() + 1), w)
        indice = indice + 1
        minimap:centerInPosition(w, w.pos)
        table.insert(minimap.servicos, w)
    end
    local zoomOriginal = minimap.onZoomChange
    minimap.onZoomChange = function(self, ...)
        zoomOriginal(self, ...)
        arrumarServicos(self)
    end
    local cameraOriginal = minimap.onCameraPositionChange
    minimap.onCameraPositionChange = function(self, ...)
        if cameraOriginal then
            cameraOriginal(self, ...)
        end
        arrumarServicos(self)
    end
    arrumarServicos(minimap)
end

local function filtrarPz(minimap)
    local cam = minimap:getCameraPosition()
    local z = cam and cam.z or -1
    if minimap.pzAndar == z then
        return
    end
    minimap.pzAndar = z
    for _, w in ipairs(minimap.linhasPz) do
        w:setVisible(w.andar == z)
    end
end

-- O motor (Minimap::getTileRect) devolve o retangulo do tile com o lado do sprite (64 px no HD) vezes a escala, e nao com o
-- lado do tile no mapa: as bordas dele ficam longe do tile (no zoom 2 do mapa grande, uns 30 tiles para fora de cada lado),
-- mas o centro vem certo. Por isso as linhas da PZ se prendem no centro dos tiles das pontas, e estas margens (meio tile para
-- fora) as levam ate a borda de verdade. Mudam com o zoom.
local function margensPz(minimap)
    local cam = minimap:getCameraPosition()
    local escala = cam and pixelsPorTile(minimap, cam) or 1
    local antes, depois = math.floor(escala / 2), math.max(0, math.ceil(escala / 2) - 1)
    -- So refaz quando a escala muda: cada setMargin refaz o layout do mapa inteiro (com 252 linhas, uns 90 ms), e o mapa da
    -- Enciclopedia chama isto a cada passo da camera ao arrastar.
    local chave = antes .. ':' .. depois .. ':' .. #(minimap.linhasPz or {})
    if minimap.pzMargens == chave then
        return
    end
    minimap.pzMargens = chave
    for _, w in ipairs(minimap.linhasPz or {}) do
        w:setMarginLeft(-antes)
        w:setMarginTop(-antes)
        w:setMarginRight(-depois)
        w:setMarginBottom(-depois)
    end
end

function camadaPz(minimap)
    if not minimap or minimap.linhasPz then
        return
    end
    local dados = lerMarcas()
    minimap.linhasPz = {}
    minimap:setClipping(true)
    local indice = acimaDe(minimap, minimap.camadaZonas) -- por cima da cor das zonas de risco (game_zonas)
    for andar, trechos in pairs(dados.pz) do
        local z = tonumber(andar)
        for _, t in ipairs(z and type(trechos) == 'table' and trechos or {}) do
            local w = g_ui.createWidget('UIWidget')
            w:setPhantom(true)
            w:setFocusable(false)
            w:setBackgroundColor(COR_PZ)
            w:setBorderWidth(1)
            w:setBorderColor(BORDA_PZ)
            w.andar = z
            minimap:insertChild(math.min(indice, minimap:getChildCount() + 1), w)
            indice = indice + 1
            -- presa no centro dos tiles das pontas; as margens de margensPz levam a linha ate a borda de verdade dos tiles
            local de, ate = { x = t[1], y = t[2], z = z }, { x = t[3], y = t[4], z = z }
            if t[5] == 'n' or t[5] == 's' then -- trecho deitado, na borda de cima ou de baixo dos tiles
                minimap:anchorPosition(w, AnchorLeft, de, AnchorHorizontalCenter)
                minimap:anchorPosition(w, AnchorRight, ate, AnchorHorizontalCenter)
                minimap:anchorPosition(w, t[5] == 'n' and AnchorTop or AnchorBottom, de, AnchorVerticalCenter)
                w:setHeight(GROSSURA_PZ)
            else -- em pe, na borda da esquerda ou da direita
                minimap:anchorPosition(w, AnchorTop, de, AnchorVerticalCenter)
                minimap:anchorPosition(w, AnchorBottom, ate, AnchorVerticalCenter)
                minimap:anchorPosition(w, t[5] == 'o' and AnchorLeft or AnchorRight, de, AnchorHorizontalCenter)
                w:setWidth(GROSSURA_PZ)
            end
            table.insert(minimap.linhasPz, w)
        end
    end
    local zoomOriginal = minimap.onZoomChange
    minimap.onZoomChange = function(self, ...)
        if zoomOriginal then
            zoomOriginal(self, ...)
        end
        margensPz(self)
    end
    local cameraOriginal = minimap.onCameraPositionChange
    minimap.onCameraPositionChange = function(self, ...)
        if cameraOriginal then
            cameraOriginal(self, ...)
        end
        filtrarPz(self)
    end
    margensPz(minimap)
    filtrarPz(minimap)
end

-- Mapa em HD: o mundo desenhado com a arte do jogo (mmo-jjk tools/mundo/gerar_mapa_hd.py). Sem os arquivos, ou num andar sem
-- eles, o motor desenha as cores de sempre.
local ZOOM_HD, CHAVE_ZOOM_HD = 2, 'minimapaZoomHd'
function ligarMapaHd(minimap)
    g_satelliteMap.loadFloors(string.format('/data/things/%d', g_game.getClientVersion()), 0, 15)
    minimap:setSatelliteMode(true)
    minimap:setFloorSeparatorOpacity(1.0)
    if not g_settings.getBoolean(CHAVE_ZOOM_HD, false) then -- primeira vez: perto o bastante para ver a arte
        g_settings.set(CHAVE_ZOOM_HD, true)
        minimap:setZoom(ZOOM_HD)
    end
end

function mapController:onGameStart()
    mapController:registerEvents(g_game, {
        onChangeWorldTime = onChangeWorldTime
    })

    mapController:registerEvents(LocalPlayer, {
        onPositionChange = onPositionChange
    }):execute()

    -- Load Map
    g_minimap.clean()

    local minimapFile = '/minimap'
    local loadFnc = nil

    if otmm then
        minimapFile = MINIMAPA_JOGADOR
        loadFnc = g_minimap.loadOtmm
    else
        minimapFile = minimapFile .. '_' .. g_game.getClientVersion() .. '.otcm'
        loadFnc = g_map.loadOtcm
    end

    if g_resources.fileExists(minimapFile) then
        loadFnc(minimapFile)
    end

    -- Mapa do mundo inteiro (data/minimap.otmm, gerado por tools/mundo/gerar_minimapa.py no repositorio do jogo):
    -- carregado por cima do arquivo do jogador, para cidades, estradas e costa aparecerem desde o primeiro login.
    if otmm and g_resources.fileExists('/data/minimap.otmm') then
        g_minimap.loadOtmm('/data/minimap.otmm')
    end

    self.ui.minimapBorder.minimap:load()
    -- 03/12/2026: o preenchimento voltou a ser uma cor por tile (o Robson pediu); molduras e botoes seguem em HD.
    -- O mapa HD (ligarMapaHd) continua na Enciclopedia; para voltar a usa-lo aqui, troque esta linha por ligarMapaHd(...).
    self.ui.minimapBorder.minimap:setSatelliteMode(false)
    pontosDeBoss(self.ui.minimapBorder.minimap)
    if modules.game_zonas and modules.game_zonas.camadaZonas then
        modules.game_zonas.camadaZonas(self.ui.minimapBorder.minimap)
    end
    camadaPz(self.ui.minimapBorder.minimap)       -- contorno verde da PZ
    camadaServicos(self.ui.minimapBorder.minimap) -- icones de loja, cura, barco, bau...
    if modules.game_guiamissoes and modules.game_guiamissoes.camada then
        modules.game_guiamissoes.camada(self.ui.minimapBorder.minimap)
    end
    if modules.game_coleta and modules.game_coleta.camadaMarcas then -- onde coletar o recurso marcado na Enciclopedia
        modules.game_coleta.camadaMarcas(self.ui.minimapBorder.minimap)
    end
    atualizarBotaoZonas()
end

function mapController:onGameEnd()
    -- Save Map
    if otmm then
        g_minimap.saveOtmm(MINIMAPA_JOGADOR)
    else
        g_map.saveOtcm('/minimap_' .. g_game.getClientVersion() .. '.otcm')
    end

    self.ui.minimapBorder.minimap:save()
end

function mapController:onTerminate()
    Keybind.delete('Windows', 'Mapa do mundo')
    if iconTopMenu then
        iconTopMenu:destroy()
        iconTopMenu = nil
    end
end

-- FusionTsu: botao que mostra ou esconde as zonas de risco no minimapa (game_zonas)
function atualizarBotaoZonas()
    local botao = mapController.ui.zonas
    local tem = modules.game_zonas and modules.game_zonas.zonasNoMinimapa
    botao:setVisible(tem ~= nil)
    if tem then
        local ver = modules.game_zonas.zonasNoMinimapa()
        botao:setOn(ver)
        botao:setTooltip(ver and 'Esconder as zonas de risco' or 'Mostrar as zonas de risco')
    end
end

function alternarZonas()
    if modules.game_zonas and modules.game_zonas.alternarZonas then
        modules.game_zonas.alternarZonas(mapController.ui.minimapBorder.minimap)
        atualizarBotaoZonas()
    end
end

function zoomIn()
    mapController.ui.minimapBorder.minimap:zoomIn()
end

function zoomOut()
    mapController.ui.minimapBorder.minimap:zoomOut()
end

function openCyclopediaMap()
    if g_game.getClientVersion() >= 1310 then
        modules.game_cyclopedia.toggle('map')
    else
        return fullscreen()
    end
end

-- Mapa tatico (zonas de risco em cor forte, com legenda): a aba do mapa da Enciclopedia.
function abrirMapaTatico()
    if modules.game_cyclopedia and modules.game_cyclopedia.abrirMapaTatico then
        modules.game_cyclopedia.abrirMapaTatico()
    end
end

function fullscreen()
    local minimapWidget = mapController.ui.minimapBorder.minimap
    if not minimapWidget then
        minimapWidget = fullscreenWidget
    end
    local zoom;

    if not minimapWidget then
        return
    end

    if minimapWidget.fullMapView then
        fullscreenWidget = nil
        minimapWidget:setParent(mapController.ui.minimapBorder)
        minimapWidget:fill('parent')
        mapController.ui:show()
        zoom = minimapWidget.zoomMinimap
        g_keyboard.unbindKeyDown('Escape')
        minimapWidget.fullMapView = false
    else
        fullscreenWidget = minimapWidget
        mapController.ui:hide(true)
        minimapWidget:setParent(modules.game_interface.getRootPanel())
        minimapWidget:fill('parent')
        zoom = minimapWidget.zoomFullmap
        g_keyboard.bindKeyDown('Escape', fullscreen)
        minimapWidget.fullMapView = true
    end

    local pos = oldPos or minimapWidget:getCameraPosition()
    oldPos = minimapWidget:getCameraPosition()
    minimapWidget:setZoom(zoom)
    minimapWidget:setCameraPosition(pos)
end

function upLayer()
    if virtualFloor == 0 then
        return
    end

    mapController.ui.minimapBorder.minimap:floorUp(1)
    virtualFloor = virtualFloor - 1
    refreshVirtualFloors()
end

function downLayer()
    if virtualFloor == 15 then
        return
    end

    mapController.ui.minimapBorder.minimap:floorDown(1)
    virtualFloor = virtualFloor + 1
    refreshVirtualFloors()
end

function resetMap()
    mapController.ui.minimapBorder.minimap:reset()
    local player = g_game.getLocalPlayer()
    if player then
        virtualFloor = player:getPosition().z
        refreshVirtualFloors()
    end
end

function getMiniMapUi()
    return mapController.ui.minimapBorder.minimap
end

function extendedView(extendedView)
    if extendedView then
        if not iconTopMenu then
            iconTopMenu = modules.client_topmenu.addTopRightToggleButton('miniMap', tr('Show miniMap'),
                '/images/topbuttons/minimap', toggle)
            iconTopMenu:setOn(mapController.ui:isVisible())
        end
    else
        if iconTopMenu then
            iconTopMenu:destroy()
            iconTopMenu = nil
        end
        local mainRightPanel = modules.game_interface.getMainRightPanel()
        if not mainRightPanel:hasChild(mapController.ui) then
            -- Projeto: o HUD (game_hud) leva o minimapa para o canto da tela; tira de la antes de voltar
            local pai = mapController.ui:getParent()
            if pai then
                pai:removeChild(mapController.ui)
            end
            mainRightPanel:insertChild(1, mapController.ui)
        end
        mapController.ui:show()

    end
    mapController.ui.moveOnlyToMain = not extendedView
end

function toggle()
    if iconTopMenu:isOn() then
        mapController.ui:hide()
        iconTopMenu:setOn(false)
    else
        mapController.ui:show()
        iconTopMenu:setOn(true)
    end
end
