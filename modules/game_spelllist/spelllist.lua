local SpelllistProfile = 'Default'

spelllistWindow = nil
spelllistButton = nil
spellList = nil
nameValueLabel = nil
formulaValueLabel = nil
vocationValueLabel = nil
groupValueLabel = nil
typeValueLabel = nil
cooldownValueLabel = nil
levelValueLabel = nil
manaValueLabel = nil
premiumValueLabel = nil
descriptionValueLabel = nil

vocationBoxAny = nil
vocationBoxSorcerer = nil
vocationBoxDruid = nil
vocationBoxPaladin = nil
vocationBoxKnight = nil
vocationBoxMonk = nil
vocationBoxExtra = nil

-- Fusion Legacy: cada caixa de classe aponta para a vocacao do projeto (ids de vocations.xml; a 5, suporte_legado, nao aparece).
-- Ordem: Lutador, Mestre das Armas, Mestre das Tecnicas, Controlador, Suporte, Restringido.
local CAIXA_VOCACAO = {
    vocationBoxSorcerer = 1, vocationBoxDruid = 2, vocationBoxPaladin = 6,
    vocationBoxKnight = 3, vocationBoxMonk = 4, vocationBoxExtra = 7,
}
local GRUPO_PT = { Attack = 'Ataque', Healing = 'Cura', Support = 'Suporte' }
local TIPO_PT = { Instant = 'Instantânea', Rune = 'Runa', Conjure = 'Conjuração' }

groupBoxAny = nil
groupBoxAttack = nil
groupBoxHealing = nil
groupBoxSupport = nil

premiumBoxAny = nil
premiumBoxNo = nil
premiumBoxYes = nil

vocationRadioGroup = nil
groupRadioGroup = nil
premiumRadioGroup = nil

-- consts
FILTER_PREMIUM_ANY = 0
FILTER_PREMIUM_NO = 1
FILTER_PREMIUM_YES = 2

FILTER_VOCATION_ANY = 0
FILTER_VOCATION_SORCERER = 1
FILTER_VOCATION_DRUID = 2
FILTER_VOCATION_PALADIN = 3
FILTER_VOCATION_KNIGHT = 4
FILTER_VOCATION_MONK = 5

FILTER_GROUP_ANY = 0
FILTER_GROUP_ATTACK = 1
FILTER_GROUP_HEALING = 2
FILTER_GROUP_SUPPORT = 3

-- Filter Settings
local filters = {
    level = false,
    vocation = false,

    vocationId = FILTER_VOCATION_ANY,
    premium = FILTER_PREMIUM_ANY,
    groupId = FILTER_GROUP_ANY
}

-- Fusion Legacy: caixa "Evolucao da tecnica". O servidor (datapack lib/core/tecnicas_ativas.lua) manda o estado das tecnicas da classe
-- pelo opcode estendido 125 (JSON): pontos livres, nivel de cada tecnica, o efeito atual, o ganho do proximo nivel e as variacoes.
-- "Aumentar nivel" manda "subir N" e "Escolher A/B" manda "variacao N a|b"; o servidor responde com o estado novo. docs/protocolo.md.
local OPCODE_TECNICAS = 125
local dadosTecnicas = nil -- ultimo estado recebido
local infoSelecionada = nil -- SpellInfo da tecnica selecionada

local function pedirTecnicas(texto)
    local protocolo = g_game.getProtocolGame()
    if protocolo and g_game.isOnline() then
        protocolo:sendExtendedOpcode(OPCODE_TECNICAS, texto or 'pedir')
    end
end

local function caixa(id)
    return spelllistWindow:recursiveGetChildById(id)
end

-- A tecnica do estado que corresponde a tecnica selecionada (mesma palavra tN e mesma classe ou mesmo nome).
local function tecnicaSelecionada()
    if not dadosTecnicas or not infoSelecionada or not dadosTecnicas.tecnicas then
        return nil
    end
    local jogador = g_game.getLocalPlayer()
    for _, t in ipairs(dadosTecnicas.tecnicas) do
        if t.palavra == infoSelecionada.words then
            local mesmaClasse = jogador and table.find(infoSelecionada.vocations, jogador:getVocation()) ~= nil
            if mesmaClasse or t.nome == infoSelecionada.nome then
                return t
            end
        end
    end
    return nil
end

local function mostrarVariacoes(t, visivel)
    for _, id in ipairs({ 'tituloVariacao', 'botaoVariacaoA', 'textoVariacaoA', 'botaoVariacaoB', 'textoVariacaoB' }) do
        caixa(id):setVisible(visivel)
    end
    if not visivel then
        return
    end
    local noMaximo = t.nivel >= (dadosTecnicas.nivel_max or 5)
    for _, v in ipairs({ 'a', 'b' }) do
        local V = v:upper()
        local botao = caixa('botaoVariacao' .. V)
        local escolhida = t.variacao == v
        botao:setText(escolhida and (V .. ' (atual)') or ('Escolher ' .. V))
        botao:setEnabled(noMaximo and not escolhida)
        local texto = caixa('textoVariacao' .. V)
        texto:setText((t.variacoes and t.variacoes[v]) or '-')
        texto:setColor(escolhida and '#ffd27a' or '#dddddd')
    end
    caixa('tituloVariacao'):setText(noMaximo and 'Varia\231\227o:' or ('Varia\231\227o (libera no n\237vel ' .. (dadosTecnicas.nivel_max or 5) .. ' da t\233cnica):'))
end

function atualizarCaixaTecnica()
    if not spelllistWindow then
        return
    end
    local d = dadosTecnicas
    local pontos = caixa('pontosTecnica')
    if d and d.classe and d.classe ~= 'nenhuma' then
        local texto = 'Pontos: ' .. (d.pontos_livres or 0) .. ' livres de ' .. (d.pontos_totais or 0)
        if d.proximo_ponto then
            texto = texto .. '  (pr\243ximo no n\237vel ' .. d.proximo_ponto .. ')'
        end
        pontos:setText(texto)
    else
        pontos:setText('')
    end

    local t = tecnicaSelecionada()
    local aviso = caixa('avisoTecnica')
    local botaoSubir = caixa('botaoSubir')
    local pips = caixa('pipsTecnica')
    local mensagem = d and d.mensagem

    local function vazio(texto)
        caixa('nivelTecnica'):setText('')
        pips:destroyChildren()
        botaoSubir:setVisible(false)
        caixa('atualTecnica'):setText(texto)
        caixa('proximoTecnica'):setText('')
        mostrarVariacoes(nil, false)
    end

    if not d then
        vazio('Abra a lista conectado ao jogo para ver as suas t\233cnicas.')
    elseif d.classe == 'nenhuma' then
        vazio('Voc\234 ainda n\227o despertou: fale com o diretor no Col\233gio para escolher a classe.')
    elseif not infoSelecionada or not infoSelecionada.words:match('^t%d$') then
        vazio('Selecione uma t\233cnica da sua classe na lista.')
    elseif not t then
        vazio('Esta t\233cnica \233 de outra classe.')
    else
        local max = d.nivel_max or 5
        caixa('nivelTecnica'):setText(t.liberada and ('N\237vel ' .. t.nivel .. ' de ' .. max) or 'Bloqueada')
        pips:destroyChildren()
        for i = 1, max do
            local pip = g_ui.createWidget('NivelPip', pips)
            pip:setOn(i <= t.nivel)
        end
        botaoSubir:setVisible(true)
        botaoSubir:setEnabled(t.pode_subir == true)
        if not t.liberada then
            botaoSubir:setTooltip('Libera no n\237vel ' .. t.libera_no_nivel .. ' do personagem.')
        elseif t.nivel >= max then
            botaoSubir:setTooltip('A t\233cnica j\225 est\225 no n\237vel m\225ximo.')
        elseif (d.pontos_livres or 0) < 1 then
            botaoSubir:setTooltip('Sem pontos livres: voc\234 ganha 1 ponto a cada 2 n\237veis.')
        else
            botaoSubir:setTooltip('Gasta 1 ponto de t\233cnica.')
        end
        if t.liberada then
            caixa('atualTecnica'):setText('Agora: ' .. (t.atual or '-'))
            caixa('proximoTecnica'):setText((t.proximo and t.proximo ~= '') and ('Pr\243ximo n\237vel: ' .. t.proximo) or 'N\237vel m\225ximo alcan\231ado.')
        else
            caixa('atualTecnica'):setText('Libera no n\237vel ' .. t.libera_no_nivel .. ' do personagem. No n\237vel 1: ' .. (t.atual or '-'))
            caixa('proximoTecnica'):setText('')
        end
        mostrarVariacoes(t, t.liberada)
    end

    if mensagem and mensagem ~= '' then
        aviso:setText(mensagem)
        aviso:setColor(d.ok == false and '#ff7a7a' or '#7fe39b')
    else
        aviso:setText('')
    end
end

function subirTecnica()
    local t = tecnicaSelecionada()
    if t and t.pode_subir then
        pedirTecnicas('subir ' .. t.slot)
    end
end

function escolherVariacao(v)
    local t = tecnicaSelecionada()
    if t and t.liberada then
        pedirTecnicas('variacao ' .. t.slot .. ' ' .. v)
    end
end

local function aoReceberTecnicas(protocolo, opcode, d)
    if type(d) ~= 'table' or d.acao ~= 'tecnicas' then
        return
    end
    dadosTecnicas = d
    atualizarCaixaTecnica()
    dadosTecnicas.mensagem = nil -- a mensagem aparece uma vez; a proxima atualizacao limpa
end

function getSpelllistProfile()
    return SpelllistProfile
end

function setSpelllistProfile(name)
    if SpelllistProfile == name then
        return
    end

    if SpelllistSettings[name] and SpellInfo[name] then
        local oldProfile = SpelllistProfile
        SpelllistProfile = name
        changeSpelllistProfile(oldProfile)
    else
        perror('Spelllist profile \'' .. name .. '\' could not be set.')
    end
end

function online()
    if g_game.getFeature(GameSpellList) and not spelllistButton then
        spelllistButton = modules.game_mainpanel.addToggleButton('spelllistButton', tr('Spell List'),
        '/images/options/button_spells', toggle, false, 4)
        spelllistButton:setOn(false)
    end

    -- Vocation is only send in newer clients
    if g_game.getClientVersion() >= 950 then
        spelllistWindow:getChildById('buttonFilterVocation'):setVisible(true)
    else
        spelllistWindow:getChildById('buttonFilterVocation'):setVisible(false)
    end
end

function offline()
    dadosTecnicas = nil
    infoSelecionada = nil
    resetWindow()
end

function init()
    connect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })

    spelllistWindow = g_ui.displayUI('spelllist', modules.game_interface.getRightPanel())
    spelllistWindow:hide()

    nameValueLabel = spelllistWindow:getChildById('labelNameValue')
    formulaValueLabel = spelllistWindow:getChildById('labelFormulaValue')
    vocationValueLabel = spelllistWindow:getChildById('labelVocationValue')
    groupValueLabel = spelllistWindow:getChildById('labelGroupValue')
    typeValueLabel = spelllistWindow:getChildById('labelTypeValue')
    cooldownValueLabel = spelllistWindow:getChildById('labelCooldownValue')
    levelValueLabel = spelllistWindow:getChildById('labelLevelValue')
    manaValueLabel = spelllistWindow:getChildById('labelManaValue')
    premiumValueLabel = spelllistWindow:getChildById('labelPremiumValue')
    descriptionValueLabel = spelllistWindow:getChildById('labelDescriptionValue')

    vocationBoxAny = spelllistWindow:getChildById('vocationBoxAny')
    vocationBoxSorcerer = spelllistWindow:getChildById('vocationBoxSorcerer')
    vocationBoxDruid = spelllistWindow:getChildById('vocationBoxDruid')
    vocationBoxPaladin = spelllistWindow:getChildById('vocationBoxPaladin')
    vocationBoxKnight = spelllistWindow:getChildById('vocationBoxKnight')
    vocationBoxMonk = spelllistWindow:getChildById('vocationBoxMonk')
    vocationBoxExtra = spelllistWindow:getChildById('vocationBoxExtra')
    -- As seis caixas mostram as classes do projeto (nomes da pele, gerados em spells.lua).
    for id, voc in pairs(CAIXA_VOCACAO) do
        spelllistWindow:getChildById(id):setText(VocationNames[voc] or '')
    end

    groupBoxAny = spelllistWindow:getChildById('groupBoxAny')
    groupBoxAttack = spelllistWindow:getChildById('groupBoxAttack')
    groupBoxHealing = spelllistWindow:getChildById('groupBoxHealing')
    groupBoxSupport = spelllistWindow:getChildById('groupBoxSupport')

    premiumBoxAny = spelllistWindow:getChildById('premiumBoxAny')
    premiumBoxYes = spelllistWindow:getChildById('premiumBoxYes')
    premiumBoxNo = spelllistWindow:getChildById('premiumBoxNo')

    vocationRadioGroup = UIRadioGroup.create()
    vocationRadioGroup:addWidget(vocationBoxAny)
    vocationRadioGroup:addWidget(vocationBoxSorcerer)
    vocationRadioGroup:addWidget(vocationBoxDruid)
    vocationRadioGroup:addWidget(vocationBoxPaladin)
    vocationRadioGroup:addWidget(vocationBoxKnight)
    vocationRadioGroup:addWidget(vocationBoxMonk)
    vocationRadioGroup:addWidget(vocationBoxExtra)

    groupRadioGroup = UIRadioGroup.create()
    groupRadioGroup:addWidget(groupBoxAny)
    groupRadioGroup:addWidget(groupBoxAttack)
    groupRadioGroup:addWidget(groupBoxHealing)
    groupRadioGroup:addWidget(groupBoxSupport)

    premiumRadioGroup = UIRadioGroup.create()
    premiumRadioGroup:addWidget(premiumBoxAny)
    premiumRadioGroup:addWidget(premiumBoxYes)
    premiumRadioGroup:addWidget(premiumBoxNo)

    premiumRadioGroup:selectWidget(premiumBoxAny)
    vocationRadioGroup:selectWidget(vocationBoxAny)
    groupRadioGroup:selectWidget(groupBoxAny)

    vocationRadioGroup.onSelectionChange = toggleFilter
    groupRadioGroup.onSelectionChange = toggleFilter
    premiumRadioGroup.onSelectionChange = toggleFilter

    spellList = spelllistWindow:getChildById('spellList')
    -- FUSIONTSU: o opcode 125 agora e do livro de magias (game_livromagias); a caixa de tecnicas antiga saiu de uso.

    g_keyboard.bindKeyPress('Down', function()
        spellList:focusNextChild(KeyboardFocusReason)
    end, spelllistWindow)
    g_keyboard.bindKeyPress('Up', function()
        spellList:focusPreviousChild(KeyboardFocusReason)
    end, spelllistWindow)

    initializeSpelllist()
    resizeWindow()

    if g_game.isOnline() then
        online()
    end
    Keybind.new("Windows", "Show/hide spell list", "Alt+L", "")
    Keybind.bind("Windows", "Show/hide spell list", {
      {
        type = KEY_DOWN,
        callback = toggle,
      }
    })
end

function terminate()
    disconnect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })

    spelllistWindow:destroy()
    if spelllistButton then
        spelllistButton:destroy()
        spelllistButton = nil
    end
    vocationRadioGroup:destroy()
    groupRadioGroup:destroy()
    premiumRadioGroup:destroy()
    Keybind.delete("Windows", "Show/hide spell list")
end

function initializeSpelllist()
    local spells = {}
    for spellName, info in pairs(SpellInfo[SpelllistProfile]) do
        table.insert(spells, spellName)
    end
    table.sort(spells)
    for _, spellName in ipairs(spells) do
        local info = SpellInfo[SpelllistProfile][spellName]
        if info then
            local tmpLabel = g_ui.createWidget('SpellListLabel', spellList)
            tmpLabel:setId(spellName)
            tmpLabel:setText(spellName .. '\n\'' .. info.words .. '\'')
            tmpLabel:setPhantom(false)

            local iconId = tonumber(info.clientId)
            if not iconId then
                perror('Spell icon \'' .. info.icon .. '\' not found.')
            end

            tmpLabel:setHeight(SpelllistSettings[SpelllistProfile].iconSize.height + 4)
            tmpLabel:setTextOffset(topoint((SpelllistSettings[SpelllistProfile].iconSize.width + 10) .. ' ' ..
                                               (SpelllistSettings[SpelllistProfile].iconSize.height - 32) / 2 + 3))
            tmpLabel:setImageSource(SpelllistSettings[SpelllistProfile].iconFile)
            tmpLabel:setImageClip(Spells.getImageClip(iconId, SpelllistProfile))
            tmpLabel:setImageSize(tosize(SpelllistSettings[SpelllistProfile].iconSize.width .. ' ' ..
                                             SpelllistSettings[SpelllistProfile].iconSize.height))
            tmpLabel.onClick = updateSpellInformation
        end
    end

    connect(spellList, {
        onChildFocusChange = function(self, focusedChild)
            if focusedChild == nil then
                return
            end
            updateSpellInformation(focusedChild)
        end
    })
end

function changeSpelllistProfile(oldProfile)
    -- Delete old labels
    for spellName, info in pairs(SpellInfo[oldProfile]) do
        local tmpLabel = spellList:getChildById(spellName)

        tmpLabel:destroy()
    end

    -- Create new spelllist and ajust window
    initializeSpelllist()
    resizeWindow()
    resetWindow()
end

local function vocationMatches(vocations, filterId)
    if filterId == FILTER_VOCATION_ANY then
        return true
    end
    -- Projeto: 5 classes com ids 1..5 (Lutador, Ferramentas, Invocador, Barreira, Curandeiro); sem promocoes.
    return table.find(vocations, filterId) ~= nil
end

function updateSpelllist()
    for spellName, info in pairs(SpellInfo[SpelllistProfile]) do
        local tmpLabel = spellList:getChildById(spellName)
        local localPlayer = g_game.getLocalPlayer()
        if (not (filters.level) or info.level <= localPlayer:getLevel()) and
            (not (filters.vocation) or table.find(info.vocations, localPlayer:getVocation())) and
            (filters.vocationId == FILTER_VOCATION_ANY or vocationMatches(info.vocations, filters.vocationId)) and
            (filters.groupId == FILTER_GROUP_ANY or info.group[filters.groupId]) and
            (filters.premium == FILTER_PREMIUM_ANY or (info.premium and filters.premium == FILTER_PREMIUM_YES) or
                (not (info.premium) and filters.premium == FILTER_PREMIUM_NO)) then
            tmpLabel:setVisible(true)
        else
            tmpLabel:setVisible(false)
        end
    end
end

function updateSpellInformation(widget)
    local spell = widget:getId()

    local name = ''
    local formula = ''
    local vocation = ''
    local group = ''
    local type = ''
    local cooldown = ''
    local level = ''
    local mana = ''
    local premium = ''
    local description = ''

    if SpellInfo[SpelllistProfile][spell] then
        local info = SpellInfo[SpelllistProfile][spell]

        name = spell
        formula = info.words

        for i = 1, #info.vocations do
            local vocationId = info.vocations[i]
            vocation = vocation .. (vocation:len() == 0 and '' or ', ') .. VocationNames[vocationId]
        end

        cooldown = (info.exhaustion / 1000) .. 's'
        for groupId, groupName in ipairs(SpellGroups) do
            if info.group[groupId] then
                group = group .. (group:len() == 0 and '' or ' / ') .. (GRUPO_PT[groupName] or groupName)
                cooldown = cooldown .. ' / ' .. (info.group[groupId] / 1000) .. 's'
            end
        end

        type = TIPO_PT[info.type] or info.type
        level = info.level
        mana = (info.custo and info.custo ~= '') and info.custo or tostring(info.mana)
        premium = (info.premium and 'sim' or 'não')
        description = info.description or '-'
    end

    nameValueLabel:setText(name)
    formulaValueLabel:setText(formula)
    vocationValueLabel:setText(vocation)
    groupValueLabel:setText(group)
    typeValueLabel:setText(type)
    cooldownValueLabel:setText(cooldown)
    levelValueLabel:setText(level)
    manaValueLabel:setText(mana)
    premiumValueLabel:setText(premium)
    descriptionValueLabel:setText(description)

    infoSelecionada = SpellInfo[SpelllistProfile][spell]
    if infoSelecionada then
        infoSelecionada.nome = spell
    end
    atualizarCaixaTecnica()
end

function selectDefaultVocation()
    local player = g_game.getLocalPlayer()
    if not player then 
        return
    end
    local vocation = player:getVocation()
    local widget = vocationBoxAny
    for id, voc in pairs(CAIXA_VOCACAO) do
        if voc == vocation then
            widget = spelllistWindow:getChildById(id)
        end
    end
    vocationRadioGroup:selectWidget(widget)
end

function toggle()
    if spelllistButton:isOn() then
        spelllistButton:setOn(false)
        spelllistWindow:hide()
    else
        spelllistButton:setOn(true)
        selectDefaultVocation()
        -- (tecnicas antigas aposentadas: nada a pedir ao servidor)
        atualizarCaixaTecnica()
        spelllistWindow:show()
        spelllistWindow:raise()
        spelllistWindow:focus()
    end
end

function toggleFilter(widget, selectedWidget)
    if widget == vocationRadioGroup then
        local boxId = selectedWidget:getId()
        filters.vocationId = CAIXA_VOCACAO[boxId] or FILTER_VOCATION_ANY
    elseif widget == groupRadioGroup then
        local boxId = selectedWidget:getId()
        if boxId == 'groupBoxAny' then
            filters.groupId = FILTER_GROUP_ANY
        elseif boxId == 'groupBoxAttack' then
            filters.groupId = FILTER_GROUP_ATTACK
        elseif boxId == 'groupBoxHealing' then
            filters.groupId = FILTER_GROUP_HEALING
        elseif boxId == 'groupBoxSupport' then
            filters.groupId = FILTER_GROUP_SUPPORT
        end
    elseif widget == premiumRadioGroup then
        local boxId = selectedWidget:getId()
        if boxId == 'premiumBoxAny' then
            filters.premium = FILTER_PREMIUM_ANY
        elseif boxId == 'premiumBoxNo' then
            filters.premium = FILTER_PREMIUM_NO
        elseif boxId == 'premiumBoxYes' then
            filters.premium = FILTER_PREMIUM_YES
        end
    else
        local id = widget:getId()
        if id == 'buttonFilterLevel' then
            filters.level = not (filters.level)
            widget:setOn(filters.level)
        elseif id == 'buttonFilterVocation' then
            filters.vocation = not (filters.vocation)
            widget:setOn(filters.vocation)
        end
    end

    updateSpelllist()
end

function resizeWindow()
    -- Fusion Legacy: a descricao tem 300 px de largura (varias linhas); a janela precisa de no minimo 670 px
    spelllistWindow:setWidth(math.max(670, SpelllistSettings['Default'].spellWindowWidth +
                                 SpelllistSettings[SpelllistProfile].iconSize.width - 32))
    spellList:setWidth(
        SpelllistSettings['Default'].spellListWidth + SpelllistSettings[SpelllistProfile].iconSize.width - 32)
end

function resetWindow()
    spelllistWindow:hide()
    if spelllistButton then
        spelllistButton:setOn(false)
    end

    -- Resetting filters
    filters.level = false
    filters.vocation = false

    local buttonFilterLevel = spelllistWindow:getChildById('buttonFilterLevel')
    buttonFilterLevel:setOn(filters.level)

    local buttonFilterVocation = spelllistWindow:getChildById('buttonFilterVocation')
    buttonFilterVocation:setOn(filters.vocation)

    vocationRadioGroup:selectWidget(vocationBoxAny)
    groupRadioGroup:selectWidget(groupBoxAny)
    premiumRadioGroup:selectWidget(premiumBoxAny)

    updateSpelllist()
end
