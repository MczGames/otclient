-- Quest Log. O rastreador do Tibia (Quest Tracker, pacote 0xD0) saiu em 28/12/2026 (pedido do Robson): quem rastreia as missoes e o
-- Guia de missoes (game_guiamissoes). A caixa "Mostrar no guia de missoes" marca a missao aberta nele.
questLogController = Controller:new()

-- @  windows
local questLogButton = nil

-- @widgets
local UICheckBox = {
    showComplete = nil,
    showShidden = nil,
    noGuia = nil
}

local UIlabel = {
    numberQuestComplete = nil,
    numberQuestHidden = nil
}

local UITextList = {
    questLogList = nil,
    questLogLine = nil,
    questLogInfo = nil
}

local UITextEdit = {
    search = nil
}

-- variable
local questAberta, missaoAberta = nil, nil -- nome da quest e linha da missao abertas no lado direito
local pendente = nil -- { quest, missao }: abrirEm escolhe a quest e a missao quando a lista chega do servidor
local questLogCache = {
    items = {},
    completed = 0,
    hidden = 0,
    visible = 0
}

-- const
local COLORS = {
    BASE_1 = "#484848",
    BASE_2 = "#414141",
    SELECTED = "#585858"
}

--[[=================================================
=               Local Functions                     =
=================================================== ]] --

local sortFunctions = {
    ["Alphabetically (A-Z)"] = function(a, b)
        return a:getText() < b:getText()
    end,
    ["Alphabetically (Z-A)"] = function(a, b)
        return a:getText() > b:getText()
    end,
    ["Completed on Top"] = function(a, b)
        local aCompleted = a.isComplete or false
        local bCompleted = b.isComplete or false

        if aCompleted and not bCompleted then
            return true
        elseif not aCompleted and bCompleted then
            return false
        else
            return a:getText() < b:getText()
        end
    end,
    ["Completed on Bottom"] = function(a, b)
        local aCompleted = a.isComplete or false
        local bCompleted = b.isComplete or false

        if aCompleted and not bCompleted then
            return false
        elseif not aCompleted and bCompleted then
            return true
        else
            return a:getText() < b:getText()
        end
    end
}

local function resetItemCategorySelection(list)
    for _, child in pairs(list:getChildren()) do
        child:setChecked(false)
        child:setBackgroundColor(child.BaseColor)
        if child.iconShow then
            child.iconShow:setVisible(child.isHiddenQuestLog)
        end
        if child.iconPin then
            child.iconPin:setVisible(child.isPinned)
        end
    end
end

local function createQuestItem(parent, id, text, color, icon)
    local item = g_ui.createWidget("QuestLogLabel", parent)
    item:setId(id)
    item:setText(text)
    item:setBackgroundColor(color)
    item:setPhantom(false)
    item:setFocusable(true)
    item.BaseColor = color
    item.isPinned = false
    item.isComplete = false
    if icon then
        item:setIcon(icon)
    end
    if parent == UITextList.questLogList then
        table.insert(questLogCache.items, item)
        if icon ~= "" then
            item.isComplete = true
            questLogCache.completed = questLogCache.completed + 1
        end
    end
    return item
end

local function updateQuestCounter()
    UIlabel.numberQuestComplete:setText(questLogCache.completed)
    UIlabel.numberQuestHidden:setText(questLogCache.hidden)
end

local function recolorVisibleItems()
    local categoryColor = COLORS.BASE_1
    local visibleIndex = 0

    for _, item in pairs(questLogCache.items) do
        if item:isVisible() then
            visibleIndex = visibleIndex + 1
            item:setBackgroundColor(visibleIndex % 2 == 1 and COLORS.BASE_1 or COLORS.BASE_2)
            item.BaseColor = item:getBackgroundColor()
        end
    end
end

local function sortQuestList(questList, sortOrder)
    questLogController.currentSortOrder = sortOrder
    local pinnedItems = {}
    local regularItems = {}
    for _, child in pairs(questLogCache.items) do
        if child.isPinned then
            table.insert(pinnedItems, child)
        else
            table.insert(regularItems, child)
        end
    end
    local sortFunc = sortFunctions[sortOrder]
    if sortFunc then
        table.sort(regularItems, sortFunc)
    end
    questLogCache.items = {}
    local index = 1
    for _, item in ipairs(pinnedItems) do
        questList:moveChildToIndex(item, index)
        table.insert(questLogCache.items, item)
        index = index + 1
    end
    for _, item in ipairs(regularItems) do
        questList:moveChildToIndex(item, index)
        table.insert(questLogCache.items, item)
        index = index + 1
    end
    recolorVisibleItems()
    updateQuestCounter()
end

-- O servidor poe " (completed)" no fim do nome da missao concluida (Player.getMissionName).
local function missaoConcluida(nome)
    return nome:find(" (completed)", 1, true) ~= nil
end

-- A caixa "Mostrar no guia de missoes" conforme a missao aberta. O guia chama quando uma marca sai por ele.
function atualizarMarca()
    local guia, caixa = modules.game_guiamissoes, UICheckBox.noGuia
    if not caixa then
        return
    end
    if missaoAberta and missaoAberta:isDestroyed() then
        missaoAberta = nil
    end
    local nome = missaoAberta and missaoAberta:getText()
    local pode = nome ~= nil and questAberta ~= nil and guia ~= nil and not missaoConcluida(nome)
    caixa:setEnabled(pode)
    caixa:setChecked(pode and guia.estaMarcada(questAberta, nome))
end

local function setupQuestItemClickHandler(item, isQuestList)
    function item:onClick()
        local list = isQuestList and UITextList.questLogList or UITextList.questLogLine
        resetItemCategorySelection(list)
        self:setChecked(true)
        self:setBackgroundColor(COLORS.SELECTED)
        if isQuestList then
            g_game.requestQuestLine(self:getId())
            self.iconShow:setVisible(true)
            self.iconPin:setVisible(true)
            questLogController.ui.panelQuestLineSelected:setText(self:getText())
        else
            UITextList.questLogInfo:setText(self.description)
            missaoAberta = self
            atualizarMarca()
        end
    end

    if isQuestList then
        function item.iconPin:onClick(mousePos)
            local parent = self:getParent()
            parent.isPinned = not parent.isPinned
            if parent.isPinned then
                self:setImageColor("#00ff00")
                local list = UITextList.questLogList
                list:removeChild(parent)
                list:insertChild(1, parent)

                table.removevalue(questLogCache.items, parent)
                table.insert(questLogCache.items, 1, parent)
                recolorVisibleItems()
            else
                self:setImageColor("#ffffff")
                self:setVisible(false)
                sortQuestList(UITextList.questLogList, questLogController.currentSortOrder or "Alphabetically (A-Z)")
            end
            return true
        end

        function item.iconShow:onClick(mousePos, mouseButton)
            local parent = self:getParent()
            parent.isHiddenQuestLog = not parent.isHiddenQuestLog
            if parent.isHiddenQuestLog then
                questLogCache.hidden = questLogCache.hidden + 1
                self:setImageColor("#ff0000")
                if not UICheckBox.showShidden:isChecked() then
                    parent:setVisible(false)
                    questLogCache.visible = questLogCache.visible - 1
                end
            else
                questLogCache.hidden = questLogCache.hidden - 1
                self:setImageColor("#ffffff")
                if UICheckBox.showShidden:isChecked() then
                    parent:setVisible(false)
                    questLogCache.visible = questLogCache.visible - 1
                else
                    local isCompleted = parent.isComplete
                    local shouldBeVisible = UICheckBox.showComplete:isChecked() or not isCompleted
                    parent:setVisible(shouldBeVisible)
                    if shouldBeVisible then
                        questLogCache.visible = questLogCache.visible + 1
                    end
                end
            end

            if parent.iconShow then
                parent.iconShow:setVisible(parent.isHiddenQuestLog)
            end
            if parent.iconPin then
                parent.iconPin:setVisible(parent.isPinned)
            end

            updateQuestCounter()
            recolorVisibleItems()
            return true
        end
    end
end

--[[=================================================
=                        Windows                     =
=================================================== ]] --
local function hide()
    if not questLogController.ui then
        return
    end
    questLogController.ui:hide()
    if questLogButton then
        questLogButton:setOn(false)
    end
end

function show()
    if not questLogController.ui then
        return
    end
    -- a janela fica na lateral direita, onde mora o inventario: com ele aberto, ele fecha (pedido de 08/12/2026)
    local inv = modules.game_inventario
    if inv and inv.painelAberto and inv.painelAberto() then
        inv.fecharPainel()
    end
    g_game.requestQuestLog()
    questLogController.ui:show()
    questLogController.ui:raise()
    questLogController.ui:focus()
    if questLogButton then
        questLogButton:setOn(true)
    end
end

-- Abre o Quest Log ja na quest e na missao pedidas (pelo nome que o servidor manda; guia de missoes, pedido de 08/12/2026).
-- Sem a quest na lista (missao ainda nao aceita), abre na lista.
function abrirEm(quest, missao)
    if not questLogController.ui then
        return
    end
    pendente = (quest and quest ~= '') and { quest = quest, missao = missao } or nil
    show()
end

-- Fecha o Quest Log (o inventario chama ao abrir, para os dois nao ficarem um em cima do outro).
function fechar()
    if questLogController.ui and questLogController.ui:isVisible() then
        hide()
    end
end

local function toggle()
    if not questLogController.ui then
        return
    end
    if questLogController.ui:isVisible() then
        return hide()
    end
    show()
end

--[[=================================================
=                      onParse                      =
=================================================== ]] --
local function onQuestLog(questList)
    UITextList.questLogList:destroyChildren()

    questLogCache = {
        items = {},
        completed = 0,
        hidden = 0,
        visible = #questList
    }

    local categoryColor = COLORS.BASE_1
    for _, data in pairs(questList) do
        local id, questName, questCompleted = unpack(data)
        local icon = questCompleted and "/game_cyclopedia/images/checkmark-icon" or ""
        local itemCat = createQuestItem(UITextList.questLogList, id, questName, categoryColor, icon)
        setupQuestItemClickHandler(itemCat, true)
        categoryColor = categoryColor == COLORS.BASE_1 and COLORS.BASE_2 or COLORS.BASE_1
    end
    sortQuestList(UITextList.questLogList, "Alphabetically (A-Z)")
    updateQuestCounter()
    if pendente then
        local achou = false
        for _, item in ipairs(questLogCache.items) do
            if item:getText() == pendente.quest then
                item:onClick()
                if UITextList.questLogList.ensureChildVisible then
                    UITextList.questLogList:ensureChildVisible(item)
                end
                achou = true
                break
            end
        end
        if not achou then
            pendente = nil
        end
    end
end

local function onQuestLine(questId, questMissions)
    local quest = UITextList.questLogList:getChildById(tostring(questId))
    questAberta, missaoAberta = quest and quest:getText() or nil, nil
    UITextList.questLogLine:destroyChildren()

    local categoryColor = COLORS.BASE_1
    for _, data in pairs(questMissions) do
        local missionName, missionDescription, missionId = unpack(data)
        local itemCat = createQuestItem(UITextList.questLogLine, missionId, missionName, categoryColor)
        itemCat.description = missionDescription
        setupQuestItemClickHandler(itemCat, false)
        categoryColor = categoryColor == COLORS.BASE_1 and COLORS.BASE_2 or COLORS.BASE_1
    end

    local escolhida = UITextList.questLogLine:getChildByIndex(1)
    if pendente then
        for _, item in ipairs(UITextList.questLogLine:getChildren()) do
            if pendente.missao and item:getText() == pendente.missao then
                escolhida = item
                break
            end
        end
        pendente = nil
    end
    if escolhida then
        escolhida:onClick()
        if UITextList.questLogLine.ensureChildVisible then
            UITextList.questLogLine:ensureChildVisible(escolhida)
        end
    else
        atualizarMarca()
    end
end

--[[=================================================
=               onCall otui / html                  =
=================================================== ]] --
function filterQuestList(searchText)
    local showComplete = UICheckBox.showComplete:isChecked()
    local showHidden = UICheckBox.showShidden:isChecked()
    local searchPattern = searchText and string.lower(searchText) or nil
    questLogCache.visible = 0
    for _, child in pairs(questLogCache.items) do
        local isCompleted = child.isComplete
        local isHidden = child.isHiddenQuestLog
        local text = child:getText()
        local visible = true
        if searchPattern and text then
            visible = string.find(string.lower(text), searchPattern) ~= nil
        end
        if not showComplete and isCompleted then
            visible = false
        end
        if showHidden then
            visible = visible and isHidden
        else
            visible = visible and not isHidden
        end
        child:setVisible(visible)
        if visible then
            questLogCache.visible = questLogCache.visible + 1
        end
        if child.iconShow then
            child.iconShow:setVisible(child.isHiddenQuestLog)
        end
    end
    recolorVisibleItems()
end

function questLogController:onMarcarNoGuia(event)
    local guia = modules.game_guiamissoes
    if not guia or not questAberta or not missaoAberta or missaoAberta:isDestroyed() then
        return
    end
    local nome = missaoAberta:getText()
    -- a caixa tambem muda quando outra missao e aberta: so vale o que difere do guia
    if missaoConcluida(nome) or event.checked == guia.estaMarcada(questAberta, nome) then
        return
    end
    guia.marcarMissao(questAberta, nome, event.checked)
    atualizarMarca() -- o guia pode recusar (cheio): a caixa volta
end

function questLogController:alternarGuia()
    if modules.game_guiamissoes then
        modules.game_guiamissoes.alternar()
    end
end

function questLogController:onFilterQuestLog(event)
    if sortFunctions[event.text] then
        sortQuestList(UITextList.questLogList, event.text)
    end
end

function questLogController:close()
    hide()
end

function questLogController:filterQuestListShowComplete()
    filterQuestList()
end

function questLogController:filterQuestListShowHidden()
    filterQuestList()
end

function onSearchTextChange(text)
    if text and text:len() > 0 then
        filterQuestList(text)
    else
        filterQuestList()
    end
end

--[[=================================================
=               Controller                     =
=================================================== ]] --
function questLogController:onInit()
    g_ui.importStyle("styles/game_questlog.otui")
    questLogController:loadHtml('game_questlog.html')
    hide()

    UITextList.questLogList = questLogController.ui.panelQuestLog.areaPanelQuestList.questList
    UITextList.questLogLine = questLogController.ui.panelQuestLineSelected.ScrollAreaQuestList.questList
    UITextList.questLogInfo = questLogController.ui.panelQuestLineSelected.panelQuestInfo.questList
    UITextList.questLogInfo:setBackgroundColor('#363636')

    UITextEdit.search = questLogController.ui.panelQuestLog.textEditSearchQuest
    UIlabel.numberQuestComplete = questLogController:findWidget("#lblCompleteNumber")
    UIlabel.numberQuestHidden = questLogController:findWidget("#lblHiddenNumber")
    UICheckBox.showComplete = questLogController:findWidget("#checkboxShowComplete")
    UICheckBox.showShidden = questLogController:findWidget("#checkboxShowHidden")
    UICheckBox.noGuia = questLogController.ui.panelQuestLineSelected.checkboxNoGuia
    atualizarMarca()

    questLogController:registerEvents(g_game, {
        onQuestLog = onQuestLog,
        onQuestLine = onQuestLine
    })

    questLogButton = modules.game_mainpanel.addToggleButton('questLogButton', tr('Quest Log'),
        '/images/options/button_questlog', function()
            toggle()
        end, false, 1000)
    -- J com o chat desligado abre e fecha as missoes (pedido de 02/12/2026)
    Keybind.new("Windows", "Show/hide quest Log", { [CHAT_MODE.ON] = "", [CHAT_MODE.OFF] = "J" }, "")
    Keybind.bind("Windows", "Show/hide quest Log", {{
        type = KEY_DOWN,
        callback = function()
            toggle()
        end
    }})
end

function questLogController:onTerminate()
    if questLogButton and not questLogButton:isDestroyed() then
        questLogButton:destroy()
    end
    questLogButton = nil
    Keybind.delete("Windows", "Show/hide quest Log")
end

function questLogController:onGameEnd()
    hide()
    UITextList.questLogList:destroyChildren()
    UITextList.questLogLine:destroyChildren()
    UITextList.questLogInfo:setText('')
    questLogCache.items = {}
    questAberta, missaoAberta, pendente = nil, nil, nil
    atualizarMarca()
end
