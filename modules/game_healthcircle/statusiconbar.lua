-- Status Icon Bar Module
-- Barra de status: icones de condicao em linha, no mapa, logo abaixo das magias equipadas (game_livromagias).
ConditionsHUD = {}
StatusIconBar = {}

local statusIconPanel = nil
local activeIcons = {} -- conditionId -> widget
local conditionLookup = {}
local visibleConditions = {}
local hudRetryEvents = {}

local config = {
    maxIcons = 8,
    iconSize = 20,
    folga = 4,      -- entre as magias e a barra
    margemPadrao = 60 -- sem a barra de magias
}

local SETTINGS_FILE = '/settings_conditions_hud.json'
local DECORATIVE_CHILD_COUNT = 0
local sobrepeso = false
-- Comida: o servidor manda os segundos que faltam (regeneracao "padrao" do motor, ver actions/comidas.lua); aqui o tempo
-- corre sozinho entre um pacote e outro. nil = o cliente nao sabe o tempo de comida (usa o estado Hungry do motor).
local fimComida = nil
local eventoComida = nil
local SELECTED_COLOR = '#585858'
local ROW_COLOR_ODD = '#484848'
local ROW_COLOR_EVEN = '#414141'

local function safeCall(obj, method, ...)
    if obj and type(obj[method]) == 'function' then
        return obj[method](obj, ...)
    end
    return nil
end

local function removeHudRetryEvent(event)
    if not event then
        return
    end
    table.removevalue(hudRetryEvents, event)
end

local function cancelHudRetryEvents()
    for _, event in pairs(hudRetryEvents) do
        removeEvent(event)
    end
    table.clear(hudRetryEvents)
end

local function buildConditionCache()
    conditionLookup = {}
    visibleConditions = {}

    for _, condition in ipairs(ConditionIcons or {}) do
        if condition and condition.id then
            conditionLookup[condition.id] = condition
            if not condition.hidden then
                table.insert(visibleConditions, condition)
            end
        end
    end
end

local function defaultSettings()
    return {
        ordered = {},
        visibleHud = {},
        visibleBar = {},
        showInHud = true,
        showInBar = true
    }
end

local function normalizeSettings(settings)
    settings = settings or {}

    if type(settings.ordered) ~= 'table' then
        settings.ordered = {}
    end
    if type(settings.visibleHud) ~= 'table' then
        settings.visibleHud = {}
    end
    if type(settings.visibleBar) ~= 'table' then
        settings.visibleBar = {}
    end
    if type(settings.showInHud) ~= 'boolean' then
        settings.showInHud = true
    end
    if type(settings.showInBar) ~= 'boolean' then
        settings.showInBar = true
    end

    return settings
end

function ConditionsHUD.syncMissingOrderEntries()
    local order = {}
    local seen = {}

    for _, conditionId in ipairs(ConditionsHUD.settings.ordered) do
        local condition = conditionLookup[conditionId]
        if condition and not condition.hidden and not seen[conditionId] then
            table.insert(order, conditionId)
            seen[conditionId] = true
        end
    end

    for _, condition in ipairs(visibleConditions) do
        if not seen[condition.id] then
            table.insert(order, condition.id)
        end
    end

    ConditionsHUD.settings.ordered = order
end

function ConditionsHUD.loadSettings()
    ConditionsHUD.settings = defaultSettings()

    if g_resources.fileExists(SETTINGS_FILE) then
        local status, decoded = pcall(function()
            return json.decode(g_resources.readFileContents(SETTINGS_FILE))
        end)

        if status and type(decoded) == 'table' then
            ConditionsHUD.settings = normalizeSettings(decoded)
        else
            ConditionsHUD.settings = defaultSettings()
        end
    end

    ConditionsHUD.syncMissingOrderEntries()
end

function ConditionsHUD.saveSettings()
    local status, encoded = pcall(function()
        return json.encode(ConditionsHUD.settings, 2)
    end)
    if status and encoded then
        g_resources.writeFileContents(SETTINGS_FILE, encoded)
    end
end

function ConditionsHUD.getOrderedConditions()
    ConditionsHUD.syncMissingOrderEntries()

    local ordered = {}
    for _, conditionId in ipairs(ConditionsHUD.settings.ordered) do
        local condition = conditionLookup[conditionId]
        if condition and not condition.hidden then
            table.insert(ordered, condition)
        end
    end

    return ordered
end

local function getConditionDefaultVisibility(condition, panel)
    if panel == 'hud' then
        return condition.visibleHud ~= false
    end
    return condition.visibleBar ~= false
end

function ConditionsHUD.isConditionVisible(conditionId, panel)
    local condition = conditionLookup[conditionId]
    if not condition then
        return false
    end

    if panel == 'hud' then
        if not ConditionsHUD.settings.showInHud then
            return false
        end
        local value = ConditionsHUD.settings.visibleHud[conditionId]
        if value == nil then
            return getConditionDefaultVisibility(condition, panel)
        end
        return value
    elseif panel == 'bar' then
        if not ConditionsHUD.settings.showInBar then
            return false
        end
        local value = ConditionsHUD.settings.visibleBar[conditionId]
        if value == nil then
            return getConditionDefaultVisibility(condition, panel)
        end
        return value
    end

    return false
end

function ConditionsHUD.changeVisibilityInHud(conditionId, checked)
    ConditionsHUD.settings.visibleHud[conditionId] = checked
    ConditionsHUD.saveSettings()
    StatusIconBar.refreshIcons()
end

function ConditionsHUD.changeVisibilityInBar(conditionId, checked)
    ConditionsHUD.settings.visibleBar[conditionId] = checked
    ConditionsHUD.saveSettings()
end

function ConditionsHUD.refreshRowStyles()
    if not ConditionsHUD.listWidget then
        return
    end

    local selected = ConditionsHUD.selectedWidget
    local childCount = ConditionsHUD.listWidget:getChildCount()
    for i = 1, childCount do
        local child = ConditionsHUD.listWidget:getChildByIndex(i)
        if child then
            if child == selected then
                child:setBackgroundColor(SELECTED_COLOR)
            else
                child:setBackgroundColor((i % 2 == 0) and ROW_COLOR_EVEN or ROW_COLOR_ODD)
            end
        end
    end
end

function ConditionsHUD.updateMoveButtons()
    if not ConditionsHUD.listWidget or not ConditionsHUD.upButton or not ConditionsHUD.downButton then
        return
    end

    local focused = ConditionsHUD.listWidget:getFocusedChild() or ConditionsHUD.selectedWidget
    if not focused or not ConditionsHUD.listWidget:hasChild(focused) then
        ConditionsHUD.upButton:setEnabled(false)
        ConditionsHUD.downButton:setEnabled(false)
        return
    end

    local index = ConditionsHUD.listWidget:getChildIndex(focused)
    local total = ConditionsHUD.listWidget:getChildCount()
    ConditionsHUD.upButton:setEnabled(index > 1)
    ConditionsHUD.downButton:setEnabled(index < total)
end

function ConditionsHUD.onFocusChanged(widget, focused)
    if not ConditionsHUD.listWidget then
        return
    end

    if focused and widget and ConditionsHUD.listWidget:hasChild(widget) then
        ConditionsHUD.selectedWidget = widget
    elseif ConditionsHUD.selectedWidget == widget then
        ConditionsHUD.selectedWidget = nil
    end

    ConditionsHUD.refreshRowStyles()
    ConditionsHUD.updateMoveButtons()
end

function ConditionsHUD.syncOrderFromList()
    if not ConditionsHUD.listWidget then
        return
    end

    local order = {}
    local childCount = ConditionsHUD.listWidget:getChildCount()
    for i = 1, childCount do
        local child = ConditionsHUD.listWidget:getChildByIndex(i)
        if child then
            local conditionId = child:getId()
            if conditionLookup[conditionId] then
                table.insert(order, conditionId)
            end
        end
    end

    ConditionsHUD.settings.ordered = order
    ConditionsHUD.syncMissingOrderEntries()
end

function ConditionsHUD.moveSelected(delta)
    if not ConditionsHUD.listWidget then
        return
    end

    local focused = ConditionsHUD.listWidget:getFocusedChild() or ConditionsHUD.selectedWidget
    if not focused or not ConditionsHUD.listWidget:hasChild(focused) then
        return
    end

    local currentIndex = ConditionsHUD.listWidget:getChildIndex(focused)
    local targetIndex = currentIndex + delta
    if targetIndex < 1 or targetIndex > ConditionsHUD.listWidget:getChildCount() then
        return
    end

    ConditionsHUD.listWidget:moveChildToIndex(focused, targetIndex)
    ConditionsHUD.listWidget:focusChild(focused, KeyboardFocusReason)
    ConditionsHUD.selectedWidget = focused

    ConditionsHUD.syncOrderFromList()
    ConditionsHUD.saveSettings()
    ConditionsHUD.refreshRowStyles()
    ConditionsHUD.updateMoveButtons()

    StatusIconBar.refreshIcons()
end

function ConditionsHUD.updateRowCheckboxesState()
    if not ConditionsHUD.listWidget then
        return
    end

    local childCount = ConditionsHUD.listWidget:getChildCount()
    for i = 1, childCount do
        local child = ConditionsHUD.listWidget:getChildByIndex(i)
        if child then
            local hudCheck = child:getChildById('showInHudCheckBox')
            if hudCheck then
                hudCheck:setEnabled(ConditionsHUD.settings.showInHud)
                hudCheck:setOpacity(ConditionsHUD.settings.showInHud and 1.0 or 0.3)
            end

            local barCheck = child:getChildById('showInBarCheckBox')
            if barCheck then
                barCheck:setEnabled(ConditionsHUD.settings.showInBar)
                barCheck:setOpacity(ConditionsHUD.settings.showInBar and 1.0 or 0.3)
            end
        end
    end
end

local function setupMasterCheckboxes(hudWindow)
    local hudMasterCheckBox = hudWindow:recursiveGetChildById('hudMasterCheckBox')
    if hudMasterCheckBox then
        hudMasterCheckBox:setChecked(ConditionsHUD.settings.showInHud)
        hudMasterCheckBox.onCheckChange = function(_, checked)
            ConditionsHUD.settings.showInHud = checked
            ConditionsHUD.saveSettings()
            ConditionsHUD.updateRowCheckboxesState()
            StatusIconBar.refreshIcons()
        end
    end

    local barMasterCheckBox = hudWindow:recursiveGetChildById('barMasterCheckBox')
    if barMasterCheckBox then
        barMasterCheckBox:setChecked(ConditionsHUD.settings.showInBar)
        barMasterCheckBox.onCheckChange = function(_, checked)
            ConditionsHUD.settings.showInBar = checked
            ConditionsHUD.saveSettings()
            ConditionsHUD.updateRowCheckboxesState()
        end
    end
end

local function applyRowIcon(widget, condition)
    if condition.path then
        widget.icon:setImageSource(condition.path)
    else
        widget.icon:setImageSource('/images/game/states/player-state-flags')
        local clipIndex = condition.clip or 1
        local clipX = (clipIndex - 1) * 9
        widget.icon:setImageClip(clipX .. ' 0 9 9')
    end
end

local function createConditionRow(condition, parent)
    local widget = g_ui.createWidget('SpecialConditionLabelSettings', parent)
    widget:setId(condition.id)
    widget:setFocusable(true)
    widget.label:setText(condition.name or condition.id)
    widget:setTooltip(condition.tooltip or '')
    applyRowIcon(widget, condition)

    widget.showInHudCheckBox:setChecked(ConditionsHUD.isConditionVisible(condition.id, 'hud'))
    widget.showInBarCheckBox:setChecked(ConditionsHUD.isConditionVisible(condition.id, 'bar'))

    widget.showInHudCheckBox.onCheckChange = function(_, checked)
        ConditionsHUD.changeVisibilityInHud(condition.id, checked)
    end
    widget.showInBarCheckBox.onCheckChange = function(_, checked)
        ConditionsHUD.changeVisibilityInBar(condition.id, checked)
    end

    widget.onClick = function(self)
        if ConditionsHUD.listWidget then
            ConditionsHUD.listWidget:focusChild(self, MouseFocusReason)
        end
    end

    widget.onFocusChange = function(self, focused)
        ConditionsHUD.onFocusChanged(self, focused)
    end

    return widget
end

function ConditionsHUD.setupHudList()
    local hudWindow = modules.client_options and modules.client_options.panels and
                          modules.client_options.panels.interfaceHUD
    if not hudWindow then
        return false
    end

    local listWidget = hudWindow:recursiveGetChildById('conditionsList')
    if not listWidget then
        return false
    end

    ConditionsHUD.listWidget = listWidget
    ConditionsHUD.upButton = hudWindow:recursiveGetChildById('upButton')
    ConditionsHUD.downButton = hudWindow:recursiveGetChildById('downButton')
    ConditionsHUD.selectedWidget = nil

    listWidget:destroyChildren()

    local orderedConditions = ConditionsHUD.getOrderedConditions()
    for _, condition in ipairs(orderedConditions) do
        createConditionRow(condition, listWidget)
    end

    listWidget.onChildFocusChange = function(self, focusedChild, oldFocused, reason)
        if oldFocused then
            ConditionsHUD.onFocusChanged(oldFocused, false)
        end
        if focusedChild then
            ConditionsHUD.onFocusChanged(focusedChild, true)
        end
    end

    if ConditionsHUD.upButton then
        ConditionsHUD.upButton.onClick = function()
            ConditionsHUD.moveSelected(-1)
        end
    end

    if ConditionsHUD.downButton then
        ConditionsHUD.downButton.onClick = function()
            ConditionsHUD.moveSelected(1)
        end
    end

    setupMasterCheckboxes(hudWindow)
    ConditionsHUD.refreshRowStyles()

    local firstChild = listWidget:getChildByIndex(1)
    if firstChild then
        listWidget:focusChild(firstChild, ActiveFocusReason)
        ConditionsHUD.selectedWidget = firstChild
        ConditionsHUD.refreshRowStyles()
    end

    ConditionsHUD.updateRowCheckboxesState()
    ConditionsHUD.updateMoveButtons()
    return true
end

local function hasAnyGoshnarState(states)
    return Player.isStateActive(states, PlayerStates.GoshnarTaint1) or
               Player.isStateActive(states, PlayerStates.GoshnarTaint2) or
               Player.isStateActive(states, PlayerStates.GoshnarTaint3) or
               Player.isStateActive(states, PlayerStates.GoshnarTaint4) or
               Player.isStateActive(states, PlayerStates.GoshnarTaint5)
end

-- Carga em 100% ou mais: pct da carga e velocidade em %. nil tira o icone.
function StatusIconBar.setSobrepeso(pct, velocidade)
    sobrepeso = pct ~= nil
    local condition = conditionLookup['condition_sobrepeso']
    if condition and sobrepeso then
        condition.tooltip = string.format('Sobrepeso: carga em %d%%. Velocidade: %d%%.\nAcima de 100%%, o peso deixa o personagem mais lento.', pct, velocidade)
    end
    StatusIconBar.refreshIcons()
end

function StatusIconBar.isConditionActive(player, condition, states)
    if condition.id == 'condition_sobrepeso' then
        return sobrepeso
    end

    if condition.skull then
        return player:getSkull() == condition.skull
    end

    if condition.id == 'emblem' then
        local emblem = player:getEmblem()
        if emblem == nil then
            return false
        end
        if EmblemGreen ~= nil then
            return emblem == EmblemGreen
        end
        return emblem ~= 0
    end

    if condition.id == 'condition_alimentado' then
        return fimComida ~= nil and fimComida > g_clock.millis()
    end

    if condition.id == 'condition_hungry' and fimComida ~= nil then
        return fimComida <= g_clock.millis()
    end

    if condition.id == 'condition_restingarea' then
        local resting = safeCall(player, 'getRestingAreaProtection')
        if resting ~= nil then
            return resting
        end
    end

    if condition.id == 'condition_taints' then
        local burden = safeCall(player, 'getBurden')
        if burden ~= nil then
            return burden ~= 0
        end
    end

    if condition.id == 'condition_curse' then
        return hasAnyGoshnarState(states)
    end

    if condition.state then
        return Player.isStateActive(states, condition.state)
    end

    return false
end

local function applyIconWidgetStyle(container, condition)
    local icon = container:getChildById('icon')
    if not icon then
        return
    end

    if condition.path then
        icon:setImageSource(condition.path)
    else
        icon:setImageSource('/images/game/states/player-state-flags')
        local clipIndex = condition.clip or 1
        local clipX = (clipIndex - 1) * 9
        icon:setImageClip(clipX .. ' 0 9 9')
    end
end

local function removeIconWidget(widget)
    if not widget or not statusIconPanel or not statusIconPanel:hasChild(widget) then
        return
    end

    if widget.conditionId then
        activeIcons[widget.conditionId] = nil
    end

    statusIconPanel:removeChild(widget)
    widget:destroy()

    if statusIconPanel:getChildCount() <= DECORATIVE_CHILD_COUNT then
        statusIconPanel:setVisible(false)
    end

    StatusIconBar.updatePosition()
end

function StatusIconBar.clearAll()
    for _, container in pairs(activeIcons) do
        if statusIconPanel and statusIconPanel:hasChild(container) then
            container:destroy()
        end
    end
    activeIcons = {}

    if statusIconPanel then
        statusIconPanel:setVisible(false)
    end
end

-- Barra de status na mesma linha da barra de recargas (acima das hotkeys), encostada na ponta direita dela.
local aoLadoDasRecargas = false

-- Altura ocupada entre as magias e a mensagem de status (game_textmessage); 0 com a barra vazia ou ao lado das recargas.
function StatusIconBar.altura()
    if aoLadoDasRecargas or not statusIconPanel or not statusIconPanel:isExplicitlyVisible() then
        return 0
    end
    return statusIconPanel:getHeight() + config.folga
end

-- A barra de recargas (game_cooldown) aparece acima das hotkeys, no painel raiz do HUD?
local function barraDeRecargas()
    local recarga = modules.game_cooldown and modules.game_cooldown.cooldownWindow
    local raiz = modules.game_interface.getRootPanel()
    if recarga and not recarga:isDestroyed() and recarga:isVisible() and recarga:getHeight() > 0
        and recarga:getParent() == raiz then
        return recarga, raiz
    end
end

-- Volta a barra para o mapa, centralizada (sem o HUD ou sem a barra de recargas).
local function voltarAoMapa()
    if not aoLadoDasRecargas then
        return
    end
    aoLadoDasRecargas = false
    statusIconPanel:setParent(mapPanel)
    statusIconPanel:breakAnchors()
    statusIconPanel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    statusIconPanel:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    statusIconPanel:setMarginRight(0)
end

function StatusIconBar.updatePosition()
    if not statusIconPanel then
        return
    end
    -- HUD do PC: ao lado da barra de recargas, ou acima do rodape (barra de magias, vida e mana) se ela nao aparece
    local hud = modules.game_hud
    local topo = hud and hud.topoDoRodape and hud.topoDoRodape()
    if topo then
        local recarga, raiz = barraDeRecargas()
        if recarga then
            if not aoLadoDasRecargas then
                aoLadoDasRecargas = true
                statusIconPanel:setParent(raiz)
                statusIconPanel:breakAnchors()
                statusIconPanel:addAnchor(AnchorVerticalCenter, recarga:getId(), AnchorVerticalCenter)
                statusIconPanel:addAnchor(AnchorRight, recarga:getId(), AnchorRight)
                statusIconPanel:setMarginBottom(0)
                statusIconPanel:setMarginRight(2)
            end
            statusIconPanel:raise()
            return
        end
        voltarAoMapa()
        statusIconPanel:setMarginBottom(topo + config.folga)
        return
    end
    voltarAoMapa()
    local livro = modules.game_livromagias
    local margem = livro and livro.margemHud and livro.margemHud()
    margem = margem and (margem - config.folga - statusIconPanel:getHeight()) or config.margemPadrao
    statusIconPanel:setMarginBottom(math.max(0, margem))
end

function StatusIconBar.refreshIcons()
    if not statusIconPanel then
        return
    end

    if not g_game.isOnline() then
        StatusIconBar.clearAll()
        return
    end

    local player = g_game.getLocalPlayer()
    if not player then
        StatusIconBar.clearAll()
        return
    end

    local states = player:getStates() or 0
    local activeConditions = {}

    for _, condition in ipairs(ConditionsHUD.getOrderedConditions()) do
        if ConditionsHUD.isConditionVisible(condition.id, 'hud') and
            StatusIconBar.isConditionActive(player, condition, states) then
            table.insert(activeConditions, condition)
            if #activeConditions >= config.maxIcons then
                break
            end
        end
    end

    local activeById = {}
    for _, condition in ipairs(activeConditions) do
        activeById[condition.id] = condition
    end

    for conditionId, container in pairs(activeIcons) do
        if not activeById[conditionId] then
            removeIconWidget(container)
        end
    end

    for _, condition in ipairs(activeConditions) do
        local container = activeIcons[condition.id]
        if not container then
            container = g_ui.createWidget('StatusIconContainer', statusIconPanel)
            container:setId('stateicon_' .. condition.id)
            container.conditionId = condition.id
            activeIcons[condition.id] = container
        end

        container:setTooltip(condition.tooltip or '')
        applyIconWidgetStyle(container, condition)
    end
    StatusIconBar.atualizarComida()

    for index, condition in ipairs(activeConditions) do
        local container = activeIcons[condition.id]
        if container then
            statusIconPanel:moveChildToIndex(container, index)
        end
    end

    statusIconPanel:setVisible(statusIconPanel:getChildCount() > DECORATIVE_CHILD_COUNT)
    StatusIconBar.updatePosition()
end

local function ensureHudSetup(retries)
    retries = retries or 0
    if ConditionsHUD.setupHudList() then
        return
    end

    if retries > 0 then
        local event
        event = scheduleEvent(function()
            removeHudRetryEvent(event)
            ensureHudSetup(retries - 1)
        end, 200)
        table.insert(hudRetryEvents, event)
    end
end

function StatusIconBar.onStatesChange()
    StatusIconBar.refreshIcons()
end

function StatusIconBar.onSkullChange()
    StatusIconBar.refreshIcons()
end

function StatusIconBar.onEmblemChange()
    StatusIconBar.refreshIcons()
end

-- Le do personagem os segundos de comida que faltam (o motor manda a cada pacote de atributos).
local function lerComida()
    local player = g_game.getLocalPlayer()
    local segundos = player and safeCall(player, 'getRegenerationTime')
    fimComida = segundos ~= nil and (g_clock.millis() + segundos * 1000) or nil
end

local function textoTempo(ms)
    local s = math.ceil(ms / 1000)
    if s >= 60 then
        return math.floor(s / 60) .. 'm'
    end
    return s .. 's'
end

-- Icone de alimentado (bonus de comida de 30 min): o tempo que falta embaixo dele e na dica; ao acabar, a barra troca para o
-- de fome (sem bonus; a regeneracao natural da classe continua).
function StatusIconBar.atualizarComida()
    if eventoComida then
        removeEvent(eventoComida)
        eventoComida = nil
    end
    local container = activeIcons['condition_alimentado']
    if not container or not fimComida then
        return
    end
    local restante = fimComida - g_clock.millis()
    if restante <= 0 then
        return StatusIconBar.refreshIcons()
    end
    local tempo = container:getChildById('tempo') or g_ui.createWidget('StatusIconTempo', container)
    tempo:setText(textoTempo(restante))
    local s = math.ceil(restante / 1000)
    container:setTooltip(string.format('B\244nus de comida ativo.\nFaltam %d:%02d. Comer outra comida troca o b\244nus.',
        math.floor(s / 60), s % 60))
    -- acorda na virada do proximo segundo
    eventoComida = scheduleEvent(StatusIconBar.atualizarComida, (restante % 1000) + 20)
end

function StatusIconBar.onRegenerationChange()
    lerComida()
    StatusIconBar.refreshIcons()
end

function StatusIconBar.onGameStart()
    lerComida()
    StatusIconBar.refreshIcons()
    StatusIconBar.updatePosition()
end

local function pararComida()
    if eventoComida then
        removeEvent(eventoComida)
        eventoComida = nil
    end
    fimComida = nil
end

function StatusIconBar.onGameEnd()
    sobrepeso = false
    pararComida()
    StatusIconBar.clearAll()
end

function StatusIconBar.init()
    g_ui.importStyle('statusiconbar')
    buildConditionCache()
    ConditionsHUD.loadSettings()

    if not statusIconPanel then
        statusIconPanel = g_ui.createWidget('StatusIconPanel', mapPanel)
        statusIconPanel:setVisible(false)
        StatusIconBar.updatePosition()
    end

    connect(LocalPlayer, {
        onStatesChange = StatusIconBar.onStatesChange,
        onSkullChange = StatusIconBar.onSkullChange,
        onEmblemChange = StatusIconBar.onEmblemChange,
        onRegenerationChange = StatusIconBar.onRegenerationChange
    })

    connect(g_game, {
        onGameStart = StatusIconBar.onGameStart,
        onGameEnd = StatusIconBar.onGameEnd
    })

    ensureHudSetup(15)

    if g_game.isOnline() then
        StatusIconBar.onGameStart()
    end
end

function StatusIconBar.terminate()
    disconnect(LocalPlayer, {
        onStatesChange = StatusIconBar.onStatesChange,
        onSkullChange = StatusIconBar.onSkullChange,
        onEmblemChange = StatusIconBar.onEmblemChange,
        onRegenerationChange = StatusIconBar.onRegenerationChange
    })

    disconnect(g_game, {
        onGameStart = StatusIconBar.onGameStart,
        onGameEnd = StatusIconBar.onGameEnd
    })

    cancelHudRetryEvents()
    pararComida()
    StatusIconBar.clearAll()

    if statusIconPanel then
        statusIconPanel:destroy()
        statusIconPanel = nil
        aoLadoDasRecargas = false
    end

    ConditionsHUD.listWidget = nil
    ConditionsHUD.upButton = nil
    ConditionsHUD.downButton = nil
    ConditionsHUD.selectedWidget = nil
end

function StatusIconBar.getPanel()
    return statusIconPanel
end

function StatusIconBar.isVisible()
    return statusIconPanel and statusIconPanel:isVisible()
end
