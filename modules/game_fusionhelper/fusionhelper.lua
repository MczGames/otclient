-- Fusion Helper (pedido do Adriano em 12/12/2026): ajuda de combate so do cliente, com Auto Attack, magias de ataque e Auto
-- Speed em 6 slots e a Cura (magia de cura e pocoes pela % de vida ou de mana) em 4 slots.
--   A aba "Helper" a direita da engrenagem da barra de magias e o botao da mira na barra do topo (entre Batalha e Fusion Live)
--   abrem a gaveta com as abas Ataque, Cura e Configuracoes. O botao ON / OFF da gaveta liga e desliga, e cada personagem
--   pode escolher uma tecla para isso na aba Configuracoes (comeca sem tecla). O Helper nunca liga sozinho. A gaveta pode ser
--   arrastada pelo titulo para qualquer lugar da tela (painel.lua).
-- Nada muda no servidor: o Helper manda os mesmos pedidos que o jogador manda na mao (selecionar o alvo, "conjurar <id>" no
-- opcode 125 da barra de magias e usar a pocao em si mesmo), e o servidor confere tudo.
-- Arquivos: livro.lua (le o livro de magias e as esperas das pocoes), config.lua (o que o jogador escolheu, por personagem),
-- motor.lua (decide a acao), painel.lua (a gaveta e o editor do slot), aviso.lua (a seta que apresenta o auto ataque a quem esta
-- comecando) e fusionhelper.otui.

helper = {
    config = nil,     -- config.lua do personagem que esta jogando
    nova = false,     -- ainda sem nada gravado: as magias da barra entram no Ataque como sugestao
    curaNova = false, -- a Cura ainda nao foi montada: recebe o padrao da classe
}

local ACAO_LIGAR = 'Ligar/desligar o Fusion Helper'
local ACAO_PAINEL = 'Abrir o painel do Fusion Helper'

local hud = nil
local barraLigada = nil
local procurarHud = nil
local reabrir = false -- ao entrar: a gaveta volta aberta assim que a barra de magias aparecer

-- Botao do menu do topo (game_hud, lista BOTOES: o HUD o poe entre Batalha e Fusion Live e troca o estilo e o icone).
local BOTAO_TOPO = 'fusionHelperButton'
local ICONE_TOPO = '/modules/game_hud/images/icones/helper'
local botaoTopo = nil

-- ------------------------------------------------------------------ Tecla de ligar

-- O Helper comeca sem tecla (pedido do Adriano em 13/12/2026: "a opcao que o player quiser ... e nao especifico F10"). Cada
-- personagem escolhe a sua na aba Configuracoes (ou em Opcoes > Controles > Combate), e ela fica gravada no personagem.
-- F1 a F12 e as teclas com Ctrl ou Alt valem com o chat ligado e desligado. As outras (letra, numero, Shift+letra...)
-- escrevem no chat, entao so valem com o chat desligado.

-- Teclas padrao da barra de magias (game_livromagias/barra.lua guarda as trocadas no g_settings 'barraTeclas', t1 a t8).
local TECLAS_BARRA = { 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8' }
-- Teclas que o jogo usa sem passar pelas Opcoes, com ou sem Ctrl, Alt e Shift: andar e virar (game_walk: setas e teclado
-- numerico), fechar janelas e o chat.
local RECUSADAS = {
    Escape = true, Enter = true, Return = true, Tab = true, Backspace = true, Delete = true,
    Up = true, Down = true, Left = true, Right = true,
    Numpad1 = true, Numpad2 = true, Numpad3 = true, Numpad4 = true, Numpad6 = true, Numpad7 = true, Numpad8 = true,
    Numpad9 = true,
}

local function teclaNoModo(modo)
    local ok, teclas = pcall(Keybind.getKeybindKeys, 'Combate', ACAO_LIGAR, modo)
    if ok and type(teclas) == 'table' then
        local primaria = tostring(teclas.primary or '')
        return primaria ~= '' and primaria or tostring(teclas.secondary or '')
    end
    return ''
end

-- A tecla que liga e desliga agora, no modo do chat de agora ('' = nenhuma).
function helperTecla()
    return teclaNoModo(Keybind.chatMode)
end

-- A tecla escolhida e se ela so vale com o chat desligado.
function helperTeclaEscolhida()
    local ligado, desligado = teclaNoModo(CHAT_MODE.ON), teclaNoModo(CHAT_MODE.OFF)
    if ligado ~= '' then
        return ligado, false
    end
    return desligado, desligado ~= ''
end

-- Onde a tecla vale: 'sempre' (F1 a F12, ou com Ctrl ou Alt), 'chat' (so com o chat desligado) ou nil (o jogo ja usa).
local function teclaServe(tecla)
    local base = tecla:match('([^+]+)$') or '+'
    if RECUSADAS[base] then
        return nil
    end
    if base:match('^F%d+$') then
        return 'sempre'
    end
    local mods = tecla:sub(1, #tecla - #base)
    if mods:find('Ctrl', 1, true) or mods:find('Alt', 1, true) then
        return 'sempre'
    end
    return 'chat'
end

-- O espaco da barra de magias que usa a tecla (1 a 8), ou nil.
local function espacoDaBarra(tecla)
    local salvas = g_settings.getNode('barraTeclas')
    salvas = type(salvas) == 'table' and salvas or {}
    for i, padrao in ipairs(TECLAS_BARRA) do
        local t = salvas['t' .. i]
        t = type(t) == 'string' and t or padrao
        if t ~= '' and t:lower() == tecla:lower() then
            return i
        end
    end
    return nil
end

-- Outro atalho das Opcoes > Controles (acoes e hotkeys) usa a tecla nesse modo do chat? A do proprio Helper nao conta.
local function outroAtalho(tecla, modo)
    local t = tecla:lower()
    local ok, usada = pcall(function()
        for _, kb in pairs(Keybind.defaultKeybinds) do
            if not (kb.category == 'Combate' and kb.action == ACAO_LIGAR) then
                local k = Keybind.getKeybindKeys(kb.category, kb.action, modo, Keybind.currentPreset)
                if tostring(k.primary or ''):lower() == t or tostring(k.secondary or ''):lower() == t then
                    return true
                end
            end
        end
        local lista = Keybind.hotkeys[modo] and Keybind.hotkeys[modo][Keybind.currentPreset] or {}
        for _, h in ipairs(lista) do
            if tostring(h.primary or ''):lower() == t or tostring(h.secondary or ''):lower() == t then
                return true
            end
        end
        return false
    end)
    return not ok or usada
end

-- Hotkey da janela Hotkeys (game_hotkeys) com texto, item ou acao nessa tecla. As vazias nao contam.
local function hotkeyAntiga(tecla)
    local m = modules.game_hotkeys
    local lista = m and m.hotkeyList
    if type(lista) ~= 'table' then
        return false
    end
    for combo, h in pairs(lista) do
        if type(combo) == 'string' and combo:lower() == tecla:lower() and type(h) == 'table'
            and (h.itemId or h.action or (type(h.value) == 'string' and h.value ~= '')) then
            return true
        end
    end
    return false
end

-- Por que a tecla nao serve (texto curto da aba Configuracoes); se serve, nil e onde ela vale.
local function teclaRecusada(tecla)
    local onde = teclaServe(tecla)
    if not onde then
        return tr('%s não serve: o jogo já usa essa tecla.', tecla)
    end
    local espaco = espacoDaBarra(tecla)
    if espaco then
        return tr('%s já é da barra de magias (espaço %d).', tecla, espaco)
    end
    local modos = onde == 'sempre' and { CHAT_MODE.ON, CHAT_MODE.OFF } or { CHAT_MODE.OFF }
    for _, modo in ipairs(modos) do
        if outroAtalho(tecla, modo) then
            return tr('%s já é de outro atalho (Opções > Controles).', tecla)
        end
    end
    if hotkeyAntiga(tecla) then
        return tr('%s já é de uma hotkey sua (janela Hotkeys).', tecla)
    end
    return nil, onde
end

-- Poe a tecla nos modos do chat em que ela vale ('' tira dos dois) e grava as teclas do cliente.
local function aplicarTecla(tecla, onde)
    return pcall(function()
        Keybind.setPrimaryActionKey('Combate', ACAO_LIGAR, Keybind.currentPreset, onde == 'sempre' and tecla or '',
            CHAT_MODE.ON)
        Keybind.setPrimaryActionKey('Combate', ACAO_LIGAR, Keybind.currentPreset, tecla, CHAT_MODE.OFF)
        Keybind.configs.keybinds[Keybind.currentPreset]:save()
    end)
end

local function gravarTecla(tecla)
    if helper.config then
        helper.config.tecla = tecla
        configGravar(helper.config)
    end
    helperPintarAba()
end

-- Troca a tecla de ligar e desligar e grava no personagem. Devolve se deu certo e o aviso da aba Configuracoes.
function helperTrocarTecla(tecla)
    local ok, traduzida = pcall(retranslateKeyComboDesc, tecla)
    if ok and type(traduzida) == 'string' and traduzida ~= '' then
        tecla = traduzida
    end
    if tecla:lower() == (helperTeclaEscolhida()):lower() then
        return true, tr('%s já é a tecla do Fusion Helper.', tecla)
    end
    local motivo, onde = teclaRecusada(tecla)
    if motivo then
        return false, motivo
    end
    if not aplicarTecla(tecla, onde) then
        return false, tr('Não deu para usar %s.', tecla)
    end
    gravarTecla(tecla)
    if onde == 'chat' then
        return true, tr('Pronto: %s liga e desliga com o chat desligado.', tecla)
    end
    return true, tr('Pronto: %s liga e desliga o Fusion Helper.', tecla)
end

-- Tira a tecla: o Helper so liga pelo botao da gaveta.
function helperTirarTecla()
    if helperTeclaEscolhida() == '' then
        return true, tr('O Fusion Helper já está sem tecla.')
    end
    if not aplicarTecla('', nil) then
        return false, tr('Não deu para tirar a tecla.')
    end
    gravarTecla('')
    return true, tr('Sem tecla: ligue pelo botão OFF.')
end

-- Ao entrar: poe a tecla do personagem, ou nenhuma. Se outra coisa passou a usar a tecla dele, ele fica sem.
local function teclaDoPersonagem()
    local c = helper.config
    if not c then
        return
    end
    local tecla, onde = c.tecla or '', nil
    if tecla ~= '' then
        local motivo
        motivo, onde = teclaRecusada(tecla)
        if motivo then
            tecla, onde = '', nil
        end
    end
    local querLigado = onde == 'sempre' and tecla or ''
    if teclaNoModo(CHAT_MODE.ON):lower() ~= querLigado:lower() or teclaNoModo(CHAT_MODE.OFF):lower() ~= tecla:lower() then
        aplicarTecla(tecla, onde)
    end
    if tecla ~= c.tecla then
        c.tecla = tecla
        configGravar(c)
    end
end

-- ------------------------------------------------------------------ Aba

function helperAba()
    return hud
end

-- O botao da mira na barra do alto (aviso.lua), ou nil.
function helperBotaoDoTopo()
    return botaoTopo and not botaoTopo:isDestroyed() and botaoTopo:isVisible() and botaoTopo or nil
end

function helperPintarAba()
    local tecla = helperTecla()
    local liga = tecla ~= '' and ('\n' .. tr('%s liga e desliga.', tecla)) or ''
    if botaoTopo and not botaoTopo:isDestroyed() then
        botaoTopo:setOn(painelAberto())
        botaoTopo:setTooltip(tr('Fusion Helper %s: clique para abrir o painel.', motor.ligado and 'ON' or 'OFF') .. liga)
    end
    if not hud then
        return
    end
    hud:setOn(motor.ligado)
    hud:setChecked(painelAberto())
    hud:setText(motor.ligado and tr('Helper ON') or tr('Helper OFF'))
    hud:setTooltip(tr('Fusion Helper: clique para abrir o painel.') .. liga)
end

-- O botao do topo abre a mesma gaveta da aba, que fica presa na barra de magias: com a barra escondida, so avisa.
local function cliqueDoTopo()
    if hud and not hud:isExplicitlyVisible() and not painelAberto() then
        modules.game_textmessage.displayStatusMessage(tr('Mostre a barra de magias para abrir o Fusion Helper.'))
        return
    end
    painelAlternar()
end

local function criarBotaoTopo()
    if botaoTopo or g_platform.isMobile() then
        return
    end
    local topo = modules.client_topmenu
    if topo and topo.addRightGameToggleButton then
        botaoTopo = topo.addRightGameToggleButton(BOTAO_TOPO, tr('Fusion Helper'), ICONE_TOPO, cliqueDoTopo)
    end
    helperPintarAba()
end

local function tirarBotaoTopo()
    if botaoTopo then
        if not botaoTopo:isDestroyed() then
            botaoTopo:destroy()
        end
        botaoTopo = nil
    end
end

local function aoMudarBarra(_, visivel)
    if hud then
        hud:setVisible(visivel)
        if not visivel then
            painelFechar()
        elseif reabrir then
            reabrir = false
            painelAbrir(false)
        end
    end
end

local function tirarHud()
    if procurarHud then
        removeEvent(procurarHud)
        procurarHud = nil
    end
    if barraLigada then
        disconnect(barraLigada, { onVisibilityChange = aoMudarBarra })
        barraLigada = nil
    end
    painelDestruir() -- a gaveta fica presa na aba
    if hud then
        hud:destroy()
        hud = nil
    end
end

-- A barra de magias (game_livromagias/barra.lua) fica no painel do mapa; a aba vai a direita da engrenagem dela e some junto
-- com ela. No celular nao ha aba (so o atalho). Se o jogador saiu com a gaveta aberta, ela volta aberta (o Helper nao).
local function montarHud(tentativa)
    procurarHud = nil
    if hud or g_platform.isMobile() or not g_game.isOnline() then
        return
    end
    local mapa = modules.game_interface.getMapPanel()
    local barra = mapa and mapa:getChildById('barraMagiasHud')
    if not barra then
        if (tentativa or 1) < 20 then
            procurarHud = scheduleEvent(function()
                montarHud((tentativa or 1) + 1)
            end, 500)
        end
        return
    end
    hud = g_ui.createWidget('HelperHud', barra:getParent())
    hud:addAnchor(AnchorLeft, barra:getId(), AnchorRight)
    hud:addAnchor(AnchorVerticalCenter, barra:getId(), AnchorVerticalCenter)
    hud.onMousePress = function()
        return true
    end
    hud.onMouseRelease = function()
        return true
    end
    hud.onClick = function()
        painelAlternar()
    end
    barraLigada = barra
    connect(barra, { onVisibilityChange = aoMudarBarra })
    hud:setVisible(barra:isVisible())
    helperPintarAba()
    if barra:isVisible() and reabrir then
        reabrir = false
        painelAbrir(false)
    end
end

-- ------------------------------------------------------------------ Ligar e desligar

function helperLigar(sim)
    if sim and (not g_game.isOnline() or not helper.config) then
        return
    end
    motorLigar(sim)
    if sim then
        modules.game_textmessage.displayStatusMessage(tr('Fusion Helper: ON'))
    else
        modules.game_textmessage.displayStatusMessage(tr('Fusion Helper: OFF'))
    end
    helperPintarAba()
    painelAtualizar()
end

function helperAlternar()
    if not g_game.isOnline() or not helper.config then
        return
    end
    helperLigar(not motor.ligado)
end

-- ------------------------------------------------------------------ Sugestoes da primeira vez

-- Ataque: depois do Auto Attack (slot 1), os slots vazios recebem as magias de ataque prontas da barra, na ordem dela, e por
-- ultimo a de velocidade (Auto Speed). As Supremas ficam de fora (o jogador escolhe se quer).
local function sugerirAtaque(c)
    local ataque, velocidade = {}, nil
    for _, id in ipairs(livroBarra()) do
        local m = livroMagia(id)
        if m and not m.suprema and not motorPorQueIndisponivel(m) then
            if motorMagiaDeAtaque(m) then
                ataque[#ataque + 1] = id
            elseif motorEhVelocidade(m) and not velocidade then
                velocidade = id
            end
        end
    end
    -- sem magia pronta na barra ainda (ou sem classe): tenta de novo no proximo estado do livro
    if #ataque == 0 and not velocidade then
        return false
    end
    local vazios = {}
    for i, s in ipairs(c.slots) do
        if s.acao == '' then
            vazios[#vazios + 1] = i
        end
    end
    if velocidade then
        while #ataque > 0 and #ataque + 1 > #vazios do
            table.remove(ataque)
        end
        ataque[#ataque + 1] = velocidade
    end
    for n, id in ipairs(ataque) do
        if vazios[n] then
            configEscolher(c, vazios[n], 'magia', id)
        end
    end
    helper.nova = false
    return true
end

-- Cura: a magia de cura liberada da classe (so o Clerigo tem; a Suprema fica de fora) abaixo de 70% de vida, a pocao de vida
-- da barra abaixo de 45% e a de mana abaixo de 30%.
local function sugerirCura(c)
    local livres = {}
    for i, s in ipairs(c.curas) do
        if s.acao == '' then
            livres[#livres + 1] = i
        end
    end
    local n = 0
    local function por(acao, valor)
        n = n + 1
        if livres[n] then
            configEscolherCura(c, livres[n], acao, valor)
        end
    end
    for _, m in ipairs(livroMagias()) do
        if motorEhCura(m) and not m.suprema and m.liberada then
            por('magia', m.id)
            break
        end
    end
    local vida, mana = configPocoesDaBarra()
    por('pocao', vida)
    por('pocao', mana)
    helper.curaNova = false
    return true
end

-- A cada estado do livro (livro.lua): na primeira vez do personagem, sugere o Ataque e a Cura.
function helperAoEstado()
    local c = helper.config
    if not c or not livro.dados or (not helper.nova and not helper.curaNova) then
        return
    end
    local mudou = false
    if helper.nova and sugerirAtaque(c) then
        mudou = true
    end
    if helper.curaNova and sugerirCura(c) then
        mudou = true
    end
    if mudou then
        configGravar(c)
        painelAtualizar()
    end
end

-- Troca a configuracao inteira (predefinicao carregada ou padrao restaurado). A tecla do personagem fica a mesma.
function helperTrocarConfig(c, nova, curaNova)
    if not c or not helper.config then
        return
    end
    c.tecla = helper.config.tecla
    helper.config, helper.nova, helper.curaNova = c, nova == true, curaNova == true
    motorEsquecerTudo()
    helperAoEstado()
    configGravar(helper.config)
    painelAtualizar()
end

-- ------------------------------------------------------------------ Entrar e sair

local function aoEntrar()
    motorLimpar()
    helper.config, helper.nova, helper.curaNova = configLer()
    reabrir = configPreferencia('aberto')
    teclaDoPersonagem()
    helperAoEstado()
    tirarHud()
    procurarHud = scheduleEvent(function()
        montarHud(1)
    end, 300)
    avisoIniciar()
end

local function aoSair()
    if helper.config then
        helper.config.tecla = (helperTeclaEscolhida()) -- a tecla dele (tambem se trocou em Opcoes > Controles)
        configGravar(helper.config)
    end
    reabrir = false
    avisoLimpar()
    painelFechar()
    motorLimpar() -- desliga: ao entrar de novo, o Helper comeca desligado
    tirarHud()
    livroLimpar()
    helper.config = nil
    helper.nova = false
    helper.curaNova = false
    g_settings.save()
end

local function aoAndar(criatura)
    if criatura:isLocalPlayer() then
        livroAndou()
        motorAndou()
    end
end

function init()
    g_ui.importStyle('fusionhelper')
    livroIniciar()
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    connect(LocalPlayer, { onPositionChange = aoAndar })
    local raiz = modules.game_interface.getRootPanel()
    Keybind.new('Combate', ACAO_LIGAR, '', '')
    Keybind.bind('Combate', ACAO_LIGAR, { { type = KEY_DOWN, callback = helperAlternar } }, raiz)
    Keybind.new('Combate', ACAO_PAINEL, '', '')
    Keybind.bind('Combate', ACAO_PAINEL, { { type = KEY_DOWN, callback = painelAlternar } }, raiz)
    criarBotaoTopo()
    if g_game.isOnline() then
        aoEntrar()
        livroEnviar('pedir') -- recarregado com o jogo aberto: pede o livro de novo
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    disconnect(LocalPlayer, { onPositionChange = aoAndar })
    Keybind.delete('Combate', ACAO_LIGAR)
    Keybind.delete('Combate', ACAO_PAINEL)
    avisoLimpar()
    motorLimpar()
    painelDestruir()
    tirarHud()
    tirarBotaoTopo()
    livroTerminar()
    livroLimpar()
    helper.config = nil
end
