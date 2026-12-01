-- Tela de jogo no celular. No PC este modulo nao faz nada.
--
--   * escala da interface pela altura da tela, e janela grande (feita para PC) encolhe so enquanto esta aberta;
--   * no lugar da barra de icones do topo: uma fileira de botoes grandes e um menu em grade com todo o resto;
--   * equipamentos, amigos e batalha fechados na primeira vez (abrem pelos botoes).

local ICONES = '/modules/game_hud/images/icones/'
local ALTURA_ALVO = 540        -- altura da interface, em pixels logicos, na escala normal
local FOLGA_JANELA = 8
local VERSAO_PADROES = 2

-- Fileira de botoes: id do botao original no topo, icone e nome
local FILEIRA = {
    { id = 'inventarioButton',  icone = 'inventario',   nome = 'Mochila' },
    { id = 'inventory',         icone = 'equipamentos', nome = 'Equipar' },
    { id = 'battleButton',      icone = 'batalha',      nome = 'Batalha' },
    { id = 'livroMagiasButton', icone = 'tecnicas',     nome = 'Magias' },
    { id = 'guiaMissoesButton', icone = 'missoes',      nome = 'Miss\245es' },
    { id = 'skillsButton',      icone = 'habilidades',  nome = 'Per\237cias' },
}

-- Nomes e icones do menu; o que nao esta aqui usa o proprio icone e a dica do botao
local MENU = {
    inventarioButton = { 'inventario', 'Mochila' },
    itensMissaoButton = { 'itens_missao', 'Itens de miss\227o' },
    inventory = { 'equipamentos', 'Equipamentos' },
    battleButton = { 'batalha', 'Batalha' },
    livroMagiasButton = { 'tecnicas', 'Magias' },
    guiaMissoesButton = { 'rastreador', 'Guia de miss\245es' },
    questLogButton = { 'missoes', 'Miss\245es' },
    QuestLogTracker = { 'rastreador', 'Rastreador' },
    skillsButton = { 'habilidades', 'Per\237cias' },
    passivasButton = { 'passivas', 'Passivas' },
    cacadasButton = { 'missoes', 'Ca\231adas do dia' },
    profissoesButton = { 'profissoes', 'Profiss\245es' },
    vipListButton = { 'amigos', 'Amigos' },
    fusionLiveButton = { 'live', 'Fusion Live' },
    analyzerButton = { 'analisador', 'Analisador' },
    highscore = { 'ranking', 'Ranking' },
    CyclopediaButton = { 'enciclopedia', 'Enciclop\233dia' },
    miniMap = { 'minimapa', 'Minimapa' },
    healthMana = { 'vida', 'Vida e mana' },
    hotkeysWindowButton = { 'atalhos', 'Atalhos' },
    optionsButton = { 'opcoes', 'Op\231\245es' },
    audioButton = { 'som', 'Som' },
    logoutButton = { 'sair', 'Sair' },
}

-- Ferramentas de desenvolvimento e telas que o jogo nao usa (mesma lista do HUD do PC, por exclusao)
local ORDEM_MENU = {
    'inventarioButton', 'itensMissaoButton', 'inventory', 'battleButton', 'livroMagiasButton', 'skillsButton',
    'passivasButton', 'guiaMissoesButton', 'questLogButton', 'cacadasButton', 'profissoesButton', 'vipListButton', 'fusionLiveButton', 'CyclopediaButton',
    'analyzerButton', 'highscore', 'miniMap', 'healthMana', 'optionsButton', 'audioButton', 'logoutButton',
}

local barra, menu
local eventoEscala, eventoLayout
local escalaBase = nil

-- ------------------------------------------------------------------ escala

local function escalaPadrao()
    local passo = math.floor(g_window.getHeight() / ALTURA_ALVO * 2 + 0.5)   -- em meios
    return math.max(2, math.min(6, passo))
end

-- O maior tamanho pedido pelas janelas abertas que nao cabem na escala normal
local function janelaQueNaoCabe(larguraTela, alturaTela)
    local atual = rootWidget:getSize()
    local largura, altura = 0, 0
    for _, w in ipairs(rootWidget:getChildren()) do
        if w:isVisible() and not w:isPhantom() then
            local l, a = w:getWidth(), w:getHeight()
            -- quem preenche a tela acompanha a escala; nao conta
            if l ~= atual.width and l > larguraTela then largura = math.max(largura, l) end
            if a ~= atual.height and a > alturaTela then altura = math.max(altura, a) end
        end
    end
    return largura, altura
end

local function ajustarEscala()
    eventoEscala = scheduleEvent(ajustarEscala, 250)
    if not escalaBase then
        return
    end
    local lw, lh = g_window.getWidth(), g_window.getHeight()
    if lw < lh or lw == 0 then
        return
    end
    local base = math.max(1, (modules.client_options.getOption('hudScale') or 2) / 2 + 0.5)
    local largura, altura = janelaQueNaoCabe(lw / base, lh / base)
    local alvo = base
    if largura > 0 then alvo = math.min(alvo, lw / (largura + FOLGA_JANELA)) end
    if altura > 0 then alvo = math.min(alvo, lh / (altura + FOLGA_JANELA)) end
    alvo = math.max(1, math.floor(alvo * 20) / 20)
    if math.abs(g_window.getDisplayDensity() - alvo) > 0.01 then
        g_app.setHUDScale(alvo)
    end
end

-- ------------------------------------------------------------------ botoes

local function botoesOriginais()
    local lista = {}
    for _, b in ipairs(modules.client_topmenu.getTopMenu():recursiveGetChildren()) do
        local id = b:getId()
        if id and not lista[id] and (b.onClick or b.onMouseRelease) then
            lista[id] = b
        end
    end
    return lista
end

local function acionar(botao)
    if botao.onMouseRelease then
        local r = botao:getRect()
        botao.onMouseRelease(botao, { x = r.x + math.floor(r.width / 2), y = r.y + math.floor(r.height / 2) }, MouseLeftButton)
    elseif botao.onClick then
        botao.onClick(botao)
    end
end

local function fecharMenu()
    menu:hide()
end

local function preencherMenu()
    local grade = menu:getChildById('grade')
    grade:destroyChildren()
    local originais = botoesOriginais()
    for _, id in ipairs(ORDEM_MENU) do
        local b, info = originais[id], MENU[id]
        if id == 'profissoesButton' and not modules.game_profissoes.disponivel() then
            b = nil
        end
        if b and info then
            local item = g_ui.createWidget('MovelItemMenu', grade)
            item:getChildById('icone'):setImageSource(ICONES .. info[1])
            item:getChildById('texto'):setText(info[2])
            item:setOn(b:isOn())
            item.onClick = function()
                fecharMenu()
                acionar(b)
            end
        end
    end
end

local function abrirMenu()
    preencherMenu()
    menu:show()
    menu:raise()
end

local function criarBotao(pai, icone, nome, acao)
    local b = g_ui.createWidget('MovelBotao', pai)
    b:getChildById('icone'):setImageSource(ICONES .. icone)
    b:getChildById('texto'):setText(nome)
    b.onClick = acao
    return b
end

local function criarTela()
    local raiz = modules.game_interface.getRootPanel()
    barra = g_ui.createWidget('MovelBarra', raiz)
    barra:addAnchor(AnchorTop, 'parent', AnchorTop)
    barra:addAnchor(AnchorRight, 'gameMainRightPanel', AnchorLeft)
    barra:setMarginTop(26)
    barra:setMarginRight(8)
    barra:setWidth((#FILEIRA + 1) * 59)
    for _, f in ipairs(FILEIRA) do
        criarBotao(barra, f.icone, f.nome, function()
            local b = botoesOriginais()[f.id]
            if b then acionar(b) end
        end)
    end
    criarBotao(barra, 'opcoes', 'Menu', abrirMenu)

    menu = g_ui.createWidget('MovelMenu', rootWidget)
    menu:getChildById('titulo'):setText('Menu')
    local fechar = menu:getChildById('fechar')
    fechar:getChildById('icone'):hide()
    fechar:setText('Fechar')
    fechar.onClick = fecharMenu
    menu:hide()
end

-- ------------------------------------------------------------------ entrada no jogo

-- Uma vez por instalacao: escala, e so o essencial aberto
local function aplicarPadroes()
    if g_settings.getNumber('movel-padroes', 0) >= VERSAO_PADROES then
        return
    end
    g_settings.set('movel-padroes', VERSAO_PADROES)
    modules.client_options.setOption('hudScale', escalaPadrao() - 1)
end

local function fecharPaineis()
    local equip = botoesOriginais().inventory
    if equip and equip:isOn() then
        acionar(equip)
    end
    if g_settings.getNumber('movel-paineis', 0) >= VERSAO_PADROES then
        return
    end
    g_settings.set('movel-paineis', VERSAO_PADROES)
    local originais = botoesOriginais()
    for _, id in ipairs({ 'vipListButton', 'battleButton', 'itensMissaoButton' }) do
        local b = originais[id]
        if b and b:isOn() then
            acionar(b)
        end
    end
end

local function montarTela()
    eventoLayout = nil
    if not g_game.isOnline() then
        return
    end
    modules.client_topmenu.hide()
    fecharPaineis()
    barra:show()
    barra:raise()
end

local function aoEntrar()
    if not barra then
        criarTela()
    end
    removeEvent(eventoLayout)
    -- depois que a interface e os botoes do topo estao no lugar (game_shortcuts faz o rodape em 1200 ms)
    eventoLayout = scheduleEvent(montarTela, 1500)
end

local function aoSair()
    removeEvent(eventoLayout)
    eventoLayout = nil
    if menu then
        menu:hide()
    end
end

function init()
    if not g_platform.isMobile() then
        return
    end
    g_ui.importStyle('movel')
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    -- depois que as opcoes salvas foram aplicadas
    eventoEscala = scheduleEvent(function()
        aplicarPadroes()
        escalaBase = true
        ajustarEscala()
    end, 600)
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    if not g_platform.isMobile() then
        return
    end
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    removeEvent(eventoEscala)
    removeEvent(eventoLayout)
    for _, w in ipairs({ barra, menu }) do
        if w then
            w:destroy()
        end
    end
    barra, menu = nil, nil
end
