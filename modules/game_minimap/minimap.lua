local iconTopMenu = nil
-- @ Minimap
local otmm = true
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
        minimapFile = minimapFile .. '.otmm'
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
        g_minimap.saveOtmm('/minimap.otmm')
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
