-- HUD em tela cheia do projeto (visao estendida do game_interface, modo 2).
--
-- O game_interface ja poe o mapa ocupando a janela inteira no modo 2; este modulo
-- arruma o resto da tela no estilo do jogo:
--   * menu do topo: so os botoes do jogo, icones proprios, numa barra no canto superior direito (como as janelas, que abrem
--     logo abaixo dela); o icone Personagem abre um submenu com Atributos, Livro de magias, Cacadas e outros, e o icone Mais
--     abre Enciclopedia, Ranking, Lista VIP e Sair (pedido do Robson em 02/12/2026);
--   * o minimapa tem um botao de minimizar (vira um botao no canto); o som fica nas Opcoes;
--   * barra de magias (game_livromagias) no rodape, 20% menor, com a XP fina embaixo dela e as recargas acima; vida e mana no
--     canto superior esquerdo (pedido de 02/12/2026);
--   * painel do inventario (game_inventario/painel.lua, tecla I): equipamentos e mochila numa coluna a direita;
--   * Loja de Diamantes no menu (a loja abre numa etapa futura; por enquanto o botao avisa);
--   * chat no canto inferior esquerdo, com fundo transparente.
-- Fora do modo 2 (Ctrl+. troca o modo) tudo volta ao layout original do OTClient.
-- Arte gerada por tools/assets/gerar_hud_cliente.py (repositorio mmo-jjk).

local IMG = '/modules/game_hud/images/'

-- Botoes do menu do topo que o jogo usa, na ordem em que aparecem, com o icone novo.
-- Qualquer outro botao (recursos do Tibia: prey, forja, roda, imbuements...) fica
-- escondido na barra do topo enquanto o HUD esta ativo.
-- Mochila, itens de missao e equipamentos viraram um botao so (painel do inventario, tecla I).
-- Sairam do topo em 02/12/2026: Sons (fica nas Opcoes), Atalhos, Mostrar minimapa (botao no proprio minimapa) e Rastreador de
-- missoes; Enciclopedia, Ranking, Lista VIP e Sair foram para o menu Mais.
local BOTOES = {
    { id = 'hudPersonagem',       icone = 'personagem' },
    { id = 'inventarioButton',    icone = 'inventario' },
    { id = 'battleButton',        icone = 'batalha' },
    { id = 'fusionHelperButton',  icone = 'helper' },     -- Fusion Helper (game_fusionhelper): abre os slots do auto ataque
    { id = 'fusionLiveButton',    icone = 'live' },
    { id = 'questLogButton',      icone = 'missoes' },
    { id = 'analyzerButton',      icone = 'analisador' },
    { id = 'hudLoja',             icone = 'loja' },
    { id = 'optionsButton',       icone = 'opcoes' },
    { id = 'hudMais',             icone = 'mais' },
}
local ICONE_POR_ID = {}
for _, b in ipairs(BOTOES) do
    ICONE_POR_ID[b.id] = b.icone
end

-- Botoes que saem do topo e vao para o submenu do icone Personagem. 'abrir' chama a
-- mesma funcao do botao original (que fica escondido no topo).
local SUB_PERSONAGEM = {
    { id = 'atributosButton', icone = 'atributos', dica = 'Atributos e perícias (P)',
      abrir = function() modules.game_atributos.alternar() end },
    { id = 'livroMagiasButton', icone = 'tecnicas',  dica = 'Livro de magias (K)',
      abrir = function() modules.game_livromagias.alternar() end },
    { id = 'cacadasButton', icone = 'cacadas', dica = 'Caçadas do dia (Ctrl+Shift+J)',
      abrir = function() modules.game_cacadas.alternar() end },
    { id = 'profissoesButton', icone = 'profissoes', dica = 'Profissões (Ctrl+Shift+O)',
      abrir = function() modules.game_profissoes.alternar() end,
      visivel = function() return modules.game_profissoes.disponivel() end },
    { id = 'guiaMissoesButton', icone = 'rastreador', dica = 'Guia de missões (Ctrl+Shift+G)',
      abrir = function() modules.game_guiamissoes.alternar() end },
    -- Habilidades (Alt+S) saiu do menu: a janela de Atributos ja mostra as pericias; a tecla continua valendo.
}

-- Itens do menu Mais: chamam a mesma funcao do botao original (escondido no topo; o clique dele vem pelo onMouseRelease).
local SUB_MAIS = {
    { id = 'CyclopediaButton', icone = 'enciclopedia', dica = 'Enciclopédia',
      abrir = function() modules.game_cyclopedia.toggle('items') end },
    { id = 'highscore',        icone = 'ranking',      dica = 'Ranking',
      abrir = function() modules.game_highscore.toggle() end },
    { id = 'vipListButton',    icone = 'amigos',       dica = 'Lista VIP (Ctrl+P)',
      abrir = function() modules.game_viplist.toggle() end },
    { id = 'logoutButton',     icone = 'sair',         dica = 'Sair',
      abrir = function() modules.game_interface.tryLogout() end },
}

-- Menus do topo que abrem uma fileira de botoes logo abaixo.
local MENUS = {
    hudPersonagem = { lista = SUB_PERSONAGEM, dica = 'Personagem', icone = 'personagem' },
    hudMais = { lista = SUB_MAIS, dica = 'Mais', icone = 'mais' },
}
local ICONE_SUB = {}
for _, m in pairs(MENUS) do
    for _, b in ipairs(m.lista) do
        ICONE_SUB[b.id] = b.icone
    end
end
local submenus = {} -- [id do botao do topo] = fileira aberta

local BOTAO = 38                -- lado do botao do menu do topo (game_hud.otui, HudBotaoTopo)
local ALTURA_TOPO = BOTAO + 10  -- barra do menu do topo (botao + padding)
local LARGURA_HUD = 460         -- largura da barra de magias no PC (8 espacos de 54)
local ALTURA_BARRA = 54         -- barra de magias (game_livromagias), que fica no rodape
local ALTURA_XP = 8             -- barra de experiencia, embaixo da barra de magias
local MARGEM_BARRA_FORA = 130   -- margem da barra fora do HUD (a de antes)
local LARGURA_CHAT = 440
local ALTURA_CHAT = 200
local MARGEM = 6

local hud = nil
local xp = nil -- barra de experiencia (fica no mesmo painel da barra de magias, presa a ela)
local ativo = false
local eventoIcones = nil

-- ------------------------------------------------------------------ barras

local function ajustarBarra(barra, valor, maximo, imagem, texto)
    local fill = barra:getChildById('preenchimento')
    fill:setImageSource(IMG .. imagem)
    local largura = barra:getWidth()
    local w = 0
    if maximo and maximo > 0 then
        w = math.floor(largura * math.max(0, math.min(1, valor / maximo)))
    end
    local minimo = barra:getHeight() < 12 and 6 or 12 -- abaixo disso o 9-slice deforma (borda 6; 3 na XP fina)
    if w > 0 and w < minimo then
        w = minimo
    end
    fill:setWidth(w)
    fill:setVisible(w > 0)
    barra:getChildById('texto'):setText(texto or '')
end

local function barraDeMagias()
    return modules.game_interface.getRootPanel():recursiveGetChildById('barraMagiasHud')
end

-- A XP mora no pai da barra de magias (o painel do mapa) para poder se prender a ela, onde quer que o jogador a ponha.
local function garantirXp()
    local barra = barraDeMagias()
    if not barra then
        return nil
    end
    if xp and (xp:isDestroyed() or xp:getParent() ~= barra:getParent()) then
        if not xp:isDestroyed() then
            xp:destroy()
        end
        xp = nil
    end
    if not xp then
        xp = g_ui.createWidget('HudXp', barra:getParent())
        xp:setId('hudXp')
        xp:addAnchor(AnchorTop, 'barraMagiasHud', AnchorBottom)
        xp:addAnchor(AnchorLeft, 'barraMagiasHud', AnchorLeft)
        xp:addAnchor(AnchorRight, 'barraMagiasHud', AnchorRight)
        xp:setMarginTop(3)
    end
    xp:setVisible(ativo and barra:isVisible())
    return xp
end

local function atualizarBarras()
    if not hud then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    local vida, vidaMax = player:getHealth(), player:getMaxHealth()
    local ea, eaMax = player:getMana(), player:getMaxMana()
    local nivel, pct = player:getLevel(), player:getLevelPercent()
    ajustarBarra(hud:getChildById('vida'), vida, vidaMax, 'barra_vida', string.format('Vida  %d / %d', vida, vidaMax))
    ajustarBarra(hud:getChildById('energia'), ea, eaMax, 'barra_energia', string.format('Mana  %d / %d', ea, eaMax))
    hud:getChildById('nivel'):setText(string.format('Nível %d   %d%%', nivel, pct))
    local barraXp = garantirXp()
    if barraXp then
        barraXp:getChildById('preenchimento'):setImageBorder(3)
        ajustarBarra(barraXp, pct, 100, 'barra_xp_fina', nil)
        barraXp:setTooltip(string.format('Nível %d: %d%% para o próximo', nivel, pct))
    end
end

-- ------------------------------------------------------------------ ping e coordenadas

-- O painel de ping do menu do topo (client_topmenu, pingFps.otui) fica preso no canto do mapa, por cima do
-- nivel. Com o HUD, o ping vai para a linha de baixo do nivel e as coordenadas do personagem para a seguinte
-- (pedido do Robson em 11/12/2026: com as coordenadas na captura, da para saber onde fica o problema).
local function pingDoMapa()
    local mapa = modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
    return mapa and mapa:recursiveGetChildById('ping')
end

local function atualizarPing(ms)
    if not (hud and ativo) then
        return
    end
    local doMapa = pingDoMapa()
    if doMapa and doMapa:isVisible() then
        doMapa:setVisible(false)
    end
    local rotulo = hud:getChildById('ping')
    local opcoes = modules.client_options
    local mostrar = opcoes and opcoes.getOption and opcoes.getOption('showPing') and true or false
    rotulo:setVisible(mostrar)
    rotulo:setHeight(mostrar and 14 or 0)
    if not mostrar then
        return
    end
    ms = ms or g_game.getPing()
    if not ms or ms < 0 then
        rotulo:setText('Ping: ??')
        rotulo:setColor('#f2e14e')
        return
    end
    rotulo:setText(string.format('Ping: %d ms', ms))
    rotulo:setColor(ms >= 500 and '#ff6b6b' or (ms >= 250 and '#f2e14e' or '#7ee07e'))
end

local function atualizarCoordenadas()
    if not hud then
        return
    end
    local player = g_game.getLocalPlayer()
    local pos = player and player:getPosition()
    if not pos then
        return
    end
    hud:getChildById('coordenadas'):setText(string.format('Posi\231\227o: %d, %d, %d', pos.x, pos.y, pos.z))
end

-- ------------------------------------------------------------------ menu do topo

local function botoesDoTopo()
    return modules.client_topmenu.getRightGameButtonsPanel()
end

-- ------------------------------------------------------------------ menu Personagem

-- botao original (escondido) de um item do submenu, para copiar o estado ligado
local function botaoOriginal(id)
    local painel = botoesDoTopo()
    if not painel then
        return nil
    end
    for _, botao in ipairs(painel:getChildren()) do
        if botao:getId() == id then
            return botao
        end
    end
    return nil
end

local function atualizarSubmenu(idMenu)
    local submenu = submenus[idMenu]
    if not submenu then
        return
    end
    for _, b in ipairs(MENUS[idMenu].lista) do
        local w = submenu:getChildById('sub_' .. b.id)
        local orig = botaoOriginal(b.id)
        if w then
            w:setVisible(orig ~= nil and (not b.visivel or b.visivel()))
            w:setOn(orig ~= nil and orig:isOn())
        end
    end
end

-- Fecha a fileira de um menu (ou de todos, sem id).
local function fecharSubmenu(idMenu)
    for id in pairs(MENUS) do
        if not idMenu or id == idMenu then
            if submenus[id] then
                submenus[id]:hide()
            end
            local painel = botoesDoTopo()
            local botao = painel and painel:getChildById(id)
            if botao then
                botao:setOn(false)
            end
        end
    end
end

local function abrirSubmenu(botao)
    local idMenu = botao:getId()
    fecharSubmenu()
    local submenu = submenus[idMenu]
    if not submenu then
        submenu = g_ui.createWidget('HudSubmenu', rootWidget)
        submenu:setId('hudSub_' .. idMenu)
        submenus[idMenu] = submenu
        for _, b in ipairs(MENUS[idMenu].lista) do
            local w = g_ui.createWidget('HudBotaoTopo', submenu)
            w:setId('sub_' .. b.id)
            w:setIcon(IMG .. 'icones/' .. b.icone)
            w:setTooltip(b.dica)
            w.onClick = function()
                b.abrir()
                if idMenu == 'hudMais' then
                    fecharSubmenu(idMenu) -- Enciclopedia, Ranking e Sair abrem janelas grandes: o menu sai da frente
                end
                -- o modulo liga/desliga o botao original no mesmo quadro ou no proximo
                addEvent(function()
                    atualizarSubmenu(idMenu)
                end)
            end
        end
    end
    atualizarSubmenu(idMenu)
    local n = 0
    for _, w in ipairs(submenu:getChildren()) do
        if w:isExplicitlyVisible() then
            n = n + 1
        end
    end
    local largura = n * BOTAO + math.max(0, n - 1) * 4 + 10
    submenu:setWidth(largura)
    local topMenu = modules.client_topmenu.getTopMenu()
    local x = botao:getX() + math.floor(botao:getWidth() / 2) - math.floor(largura / 2)
    x = math.max(4, math.min(x, rootWidget:getWidth() - largura - 4))
    submenu:setPosition({ x = x, y = topMenu:getY() + topMenu:getHeight() + 2 })
    submenu:show()
    submenu:raise()
    botao:setOn(true)
end

local function alternarSubmenu(botao)
    local submenu = submenus[botao:getId()]
    if submenu and submenu:isVisible() then
        fecharSubmenu(botao:getId())
    else
        abrirSubmenu(botao)
    end
end

local function garantirBotoesDeMenu(painel)
    for id, m in pairs(MENUS) do
        if not painel:getChildById(id) then
            local botao = g_ui.createWidget('HudBotaoTopo', painel)
            botao:setId(id)
            botao:setTooltip(m.dica)
            botao:setIcon(IMG .. 'icones/' .. m.icone)
            botao.onClick = alternarSubmenu
        end
    end
end

-- ------------------------------------------------------------------ Loja de Diamantes

local janelaLoja = nil

local function fecharLoja()
    if janelaLoja then
        janelaLoja:destroy()
        janelaLoja = nil
    end
    local painel = botoesDoTopo()
    local botao = painel and painel:getChildById('hudLoja')
    if botao then
        botao:setOn(false)
    end
end

-- A loja (cristais/diamantes, Etapa 3C do roteiro) ainda nao existe no servidor: o botao ja fica no lugar e avisa.
local function abrirLoja(botao)
    if janelaLoja then
        fecharLoja()
        return
    end
    janelaLoja = g_ui.createWidget('HudLojaJanela', rootWidget)
    janelaLoja:getChildById('titulo'):setText(tr('Loja de Diamantes'))
    janelaLoja:getChildById('texto'):setText(tr('A Loja de Diamantes abre em breve.\n\nA primeira oferta será a Bolsa de Saque, que manda o saque direto para o inventário.'))
    janelaLoja:getChildById('fechar').onClick = fecharLoja
    janelaLoja.onEscape = fecharLoja
    janelaLoja:addAnchor(AnchorTop, 'parent', AnchorTop)
    janelaLoja:addAnchor(AnchorRight, 'parent', AnchorRight)
    local topMenu = modules.client_topmenu.getTopMenu()
    janelaLoja:setMarginTop(topMenu:getY() + topMenu:getHeight() + MARGEM)
    janelaLoja:setMarginRight(MARGEM)
    janelaLoja:show()
    janelaLoja:raise()
    janelaLoja:focus()
    if botao then
        botao:setOn(true)
    end
end

local function garantirBotaoLoja(painel)
    if painel:getChildById('hudLoja') then
        return
    end
    local botao = g_ui.createWidget('HudBotaoTopo', painel)
    botao:setId('hudLoja')
    botao:setTooltip(tr('Loja de Diamantes'))
    botao:setIcon(IMG .. 'icones/loja')
    botao.onClick = abrirLoja
end

local function removerPersonagem()
    for id, submenu in pairs(submenus) do
        submenu:destroy()
        submenus[id] = nil
    end
    fecharLoja()
    local painel = botoesDoTopo()
    for _, id in ipairs({ 'hudPersonagem', 'hudMais', 'hudLoja' }) do
        local botao = painel and painel:getChildById(id)
        if botao then
            botao:destroy()
        end
    end
end

local function aplicarIcones()
    local painel = botoesDoTopo()
    if not painel then
        return
    end
    if ativo then
        garantirBotoesDeMenu(painel)
        garantirBotaoLoja(painel)
    end
    local vistos = {}
    for _, botao in ipairs(painel:getChildren()) do
        local id = botao:getId()
        local icone = ICONE_POR_ID[id] or ICONE_SUB[id]
        if icone then
            botao:setIcon(IMG .. 'icones/' .. icone)
        end
        if ativo then
            if not botao.hudEstiloOriginal then
                botao.hudEstiloOriginal = botao:getStyleName()
            end
            -- o botao de sair aparece duas vezes (topo e painel principal): mostra um so
            local mostrar = ICONE_POR_ID[id] ~= nil and not vistos[id]
            vistos[id] = true
            if botao.hudVisivelOriginal == nil then
                botao.hudVisivelOriginal = botao:isVisible()
            end
            botao:setVisible(mostrar)
            if mostrar then
                botao:setStyle('HudBotaoTopo')
                botao:setIcon(IMG .. 'icones/' .. icone)
            end
        end
    end
end

-- Poe os botoes na ordem de BOTOES. Nao usa moveChildToIndex: no motor ele indexa
-- m_children com o indice em cache do filho, que fica desatualizado nos botoes que
-- o game_mainpanel move de painel, e corrompe a memoria (o cliente fecha).
local function ordenarBotoes()
    local painel = botoesDoTopo()
    if not (ativo and painel) then
        return
    end
    local porId = {}
    for _, botao in ipairs(painel:getChildren()) do
        if botao:isExplicitlyVisible() and not porId[botao:getId()] then
            porId[botao:getId()] = botao
        end
    end
    for _, b in ipairs(BOTOES) do
        local botao = porId[b.id]
        if botao then
            painel:removeChild(botao)
            painel:addChild(botao)
        end
    end
end

local function restaurarBotoes()
    local painel = botoesDoTopo()
    if not painel then
        return
    end
    removerPersonagem()
    for _, botao in ipairs(painel:getChildren()) do
        if botao.hudEstiloOriginal then
            botao:setStyle(botao.hudEstiloOriginal)
            botao.hudEstiloOriginal = nil
        end
        local icone = ICONE_POR_ID[botao:getId()] or ICONE_SUB[botao:getId()]
        if icone then
            botao:setIcon(IMG .. 'icones/' .. icone)
        end
        if botao.hudVisivelOriginal ~= nil then
            botao:setVisible(botao.hudVisivelOriginal)
            botao.hudVisivelOriginal = nil
        end
    end
end

local OUTROS_DO_TOPO = { 'topLeftButtonsPanel', 'leftButtonsPanel', 'rightButtonsPanel', 'rightGameButtonsPanel',
    'fpsLabel', 'pingLabel', 'topLeftOnlinePlayers', 'topLeftDiscord', 'topLeftYoutube' }

-- largura calculada aqui (sem onGeometryChange: redimensionar o pai dentro do
-- layout do filho derruba o cliente)
local function esconderOutrosDoTopo()
    local topMenu = modules.client_topmenu.getTopMenu()
    if not (ativo and topMenu) then
        return
    end
    for _, id in ipairs(OUTROS_DO_TOPO) do
        local w = topMenu:getChildById(id)
        if w then
            w:setVisible(false)
        end
    end
end

local function ajustarLarguraTopo()
    local topMenu = modules.client_topmenu.getTopMenu()
    local painel = botoesDoTopo()
    if not (ativo and topMenu and painel) then
        return
    end
    local n = 0
    for _, botao in ipairs(painel:getChildren()) do
        if botao:isExplicitlyVisible() then
            n = n + 1
        end
    end
    local largura = n * BOTAO + math.max(0, n - 1) * 4 + 8
    topMenu:setWidth(largura + 12)
end

local function layoutTopo(estendido)
    local topMenu = modules.client_topmenu.getTopMenu()
    local painel = botoesDoTopo()
    if not topMenu or not painel then
        return
    end
    local root = modules.game_interface.getRootPanel()
    if estendido then
        topMenu:breakAnchors()
        topMenu:addAnchor(AnchorTop, 'parent', AnchorTop)
        topMenu:addAnchor(AnchorRight, 'parent', AnchorRight)
        topMenu:setMarginTop(4)
        topMenu:setMarginRight(MARGEM)
        topMenu:setHeight(ALTURA_TOPO)
        topMenu:setImageSource(IMG .. 'barra_topo')
        topMenu:setImageRepeated(false)
        topMenu:setImageBorder(14)
        for _, id in ipairs(OUTROS_DO_TOPO) do
            local w = topMenu:getChildById(id)
            if w then
                w:setVisible(false)
            end
        end
        painel:breakAnchors()
        painel:addAnchor(AnchorTop, 'parent', AnchorTop)
        painel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        painel:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        painel:setPadding(5)
        painel:setPaddingLeft(4)
        painel:setPaddingRight(4)
        -- o mapa passa por baixo do menu: nada de faixa no topo
        root:addAnchor(AnchorTop, 'parent', AnchorTop)
        ajustarLarguraTopo()
        local direito = modules.game_interface.getRightPanel()
        if direito then
            direito:setMarginTop(4 + ALTURA_TOPO + MARGEM)
        end
    else
        topMenu:setMarginTop(0)
        topMenu:setMarginRight(0)
        local direito = modules.game_interface.getRightPanel()
        if direito then
            direito:setMarginTop(0)
        end
        topMenu:setHeight(36)
        topMenu:setImageSource('/images/ui/panel_top')
        topMenu:setImageRepeated(true)
        topMenu:setImageBorder(0)
        painel:breakAnchors()
        painel:addAnchor(AnchorTop, 'parent', AnchorTop)
        painel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        painel:addAnchor(AnchorRight, 'parent', AnchorRight)
        painel:setPadding(4)
        painel:setPaddingTop(6)
        painel:setPaddingBottom(6)
        for _, id in ipairs({ 'topLeftButtonsPanel', 'leftButtonsPanel', 'rightButtonsPanel', 'rightGameButtonsPanel' }) do
            local w = topMenu:getChildById(id)
            if w then
                w:setVisible(true)
            end
        end
    end
end

-- ------------------------------------------------------------------ rodape

-- Barra de magias no lugar de sempre (o jogador nao a moveu): vida e mana ficam logo acima dela.
local function barraNoRodape()
    local livro = modules.game_livromagias
    return livro and livro.barraNoLugar and livro.barraNoLugar()
end

-- Margem da barra de magias ate o rodape: a XP fica embaixo dela.
local MARGEM_BARRA = MARGEM + ALTURA_XP + 3

-- Altura do rodape do HUD (da borda de baixo ao topo das recargas): avisos e icones de estado ficam acima dela.
function topoDoRodape()
    if not (ativo and hud and hud:isVisible()) then
        return nil
    end
    local gi = modules.game_interface
    local raiz = gi.getRootPanel()
    local barra = barraDeMagias()
    local topo = raiz:getY() + raiz:getHeight() - MARGEM_BARRA
    if barra and barraNoRodape() and barra:isVisible() then
        topo = barra:getY()
    end
    local acoes = gi.getBottomActionPanel()
    if acoes and acoes:isVisible() and acoes:getHeight() > 0 then
        topo = math.min(topo, acoes:getY())
    end
    local recarga = modules.game_cooldown and modules.game_cooldown.cooldownWindow
    if recarga and not recarga:isDestroyed() and recarga:isVisible() and recarga:getHeight() > 0 and recarga:getParent() == raiz then
        topo = math.min(topo, recarga:getY())
    end
    return math.max(0, raiz:getY() + raiz:getHeight() - topo)
end

-- Ate onde o rodape vai para a direita (com a engrenagem da barra) e a altura dele, para as janelas da direita (painel do
-- inventario, atributos) pararem acima quando ficariam por cima. nil fora do HUD.
function rodapeOcupa()
    local altura = topoDoRodape()
    if not altura then
        return nil
    end
    local barra = barraDeMagias()
    if not (barra and barraNoRodape()) then
        return { direita = 0, altura = altura }
    end
    return { direita = barra:getX() + barra:getWidth() + 40, altura = altura }
end

local function reposicionarAvisos()
    local barra = modules.game_healthcircle and modules.game_healthcircle.StatusIconBar
    if barra and barra.updatePosition then
        barra.updatePosition()
    end
    local mensagens = modules.game_textmessage
    if mensagens and mensagens.posicionarStatus then
        mensagens.posicionarStatus()
    end
end

-- A barra de magias mudou de lugar (game_livromagias): vida e mana acompanham.
function aoMoverBarra()
    if not (ativo and hud) then
        return
    end
    garantirXp()
    addEvent(reposicionarAvisos)
    addEvent(reposicionarJanelasDaDireita)
end

function reposicionarJanelasDaDireita()
    local inv = modules.game_inventario
    if inv and inv.posicionarPainel then
        inv.posicionarPainel()
    end
    local atr = modules.game_atributos
    if atr and atr.reposicionar then
        atr.reposicionar()
    end
end

local function layoutRodape(estendido)
    local livro = modules.game_livromagias
    if livro and livro.definirMargemHud then
        livro.definirMargemHud(estendido and MARGEM_BARRA or MARGEM_BARRA_FORA)
    end
    local barraXp = garantirXp()
    if barraXp and not estendido then
        barraXp:hide()
    end
    addEvent(reposicionarAvisos)
    addEvent(reposicionarJanelasDaDireita)
end

-- ------------------------------------------------------------------ recargas acima do HUD

local function layoutAcoes(estendido)
    local gi = modules.game_interface
    local acoes = gi.getBottomActionPanel()
    local root = gi.getRootPanel()
    local cooldown = root:getChildById('gameBottomCooldownPanel')
    if not acoes or not cooldown then
        return
    end
    acoes:breakAnchors()
    cooldown:breakAnchors()
    if estendido then
        -- acima da barra de magias (que fica no painel do mapa: a ancora vai na borda de baixo, com a altura dela)
        acoes:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        acoes:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        acoes:setMarginBottom(MARGEM_BARRA + ALTURA_BARRA + 4)
        acoes:setMarginRight(0)
        acoes:setWidth(LARGURA_HUD)
        cooldown:addAnchor(AnchorBottom, 'gameBottomActionPanel', AnchorTop)
        cooldown:addAnchor(AnchorLeft, 'gameBottomActionPanel', AnchorLeft)
        cooldown:addAnchor(AnchorRight, 'gameBottomActionPanel', AnchorRight)
    else
        acoes:addAnchor(AnchorLeft, 'bottomSplitter', AnchorLeft)
        acoes:addAnchor(AnchorRight, 'bottomSplitter', AnchorRight)
        acoes:addAnchor(AnchorTop, 'gameBottomStatsBarPanel', AnchorBottom)
        acoes:setMarginBottom(0)
        acoes:setMarginRight(0)
        cooldown:addAnchor(AnchorLeft, 'bottomSplitter', AnchorLeft)
        cooldown:addAnchor(AnchorRight, 'bottomSplitter', AnchorRight)
        cooldown:addAnchor(AnchorTop, 'gameBottomActionPanel', AnchorBottom)
    end
end

-- ------------------------------------------------------------------ chat

local function barraDeAbas()
    local bottom = modules.game_interface.getBottomPanel()
    local console = bottom and bottom:getChildById('consolePanel')
    return console and console:getChildById('consoleTabBar')
end

local function abasDoChat(fn)
    local tabBar = barraDeAbas()
    if not tabBar then
        return
    end
    for _, aba in ipairs(tabBar.tabs or {}) do
        local buffer = aba.tabPanel and aba.tabPanel:getChildById('consoleBuffer')
        if buffer then
            fn(buffer)
        end
    end
end

local function fundoDoChat(buffer)
    if ativo then
        buffer:setImageSource(IMG .. 'chat_fundo')
        buffer:setImageBorder(8)
    else
        buffer:setImageSource('/images/ui/3pixel_frame_borderimage')
        buffer:setImageBorder(4)
    end
end

local function layoutChat(estendido)
    local gi = modules.game_interface
    local bottom = gi.getBottomPanel()
    local console = bottom and bottom:getChildById('consolePanel')
    if not console then
        return
    end
    -- primeiro filho do console.otui: UIWidget sem id com a moldura do console
    local moldura = console:getChildByIndex(1)
    if moldura and moldura:getId() == 'consoleContentPanel' then
        moldura = nil
    end
    local arrastar = console:getChildById('extendedViewDraggable')
    local somenteLeitura = console:getChildById('readOnlyButton')
    local recarga = modules.game_cooldown and modules.game_cooldown.cooldownWindow
    local esquerdo = gi.getLeftPanel()
    if estendido then
        bottom:breakAnchors()
        bottom:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        bottom:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        bottom:setMarginLeft(MARGEM)
        bottom:setMarginBottom(MARGEM)
        -- a borda de redimensionamento guarda a largura antiga como maximo
        local bordaDireita = bottom:getChildById('rightResizeBorder')
        if bordaDireita then
            bordaDireita:setMaximum(900)
        end
        bottom:setSize({ width = LARGURA_CHAT, height = ALTURA_CHAT })
        bottom:setImageSource('')
        if moldura then
            moldura:setVisible(false)
        end
        if arrastar then
            arrastar:hide()
        end
        -- sem o botao de somente leitura (96 px) cabem as abas do chat
        if somenteLeitura then
            somenteLeitura:hide()
            local exiva = console:getChildById('exivaOption')
            if exiva then
                exiva:addAnchor(AnchorRight, 'parent', AnchorRight)
            end
        end
        -- icones de recarga dos grupos de tecnica: saem do chat e vao para cima da barra
        if recarga and not recarga:isDestroyed() then
            recarga:setParent(gi.getRootPanel())
            recarga:breakAnchors()
            recarga:addAnchor(AnchorBottom, 'gameBottomActionPanel', AnchorTop)
            recarga:addAnchor(AnchorLeft, 'gameBottomActionPanel', AnchorLeft)
            recarga:addAnchor(AnchorRight, 'gameBottomActionPanel', AnchorRight)
            recarga:setMarginBottom(2)
        end
        -- as janelas do painel esquerdo terminam acima do chat
        esquerdo:setMarginBottom(ALTURA_CHAT + MARGEM * 2)
    else
        bottom:setImageSource('/images/ui/background_dark')
        bottom:setMarginLeft(0)
        bottom:setMarginBottom(0)
        if moldura then
            moldura:setVisible(true)
        end
        if somenteLeitura then
            somenteLeitura:show()
            local exiva = console:getChildById('exivaOption')
            if exiva then
                exiva:addAnchor(AnchorRight, 'readOnlyButton', AnchorLeft)
            end
        end
        if recarga and not recarga:isDestroyed() then
            recarga:setParent(bottom)
            recarga:breakAnchors()
            recarga:addAnchor(AnchorTop, 'parent', AnchorTop)
            recarga:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            recarga:addAnchor(AnchorRight, 'parent', AnchorRight)
            recarga:setMarginBottom(0)
        end
        esquerdo:setMarginBottom(0)
    end
    abasDoChat(fundoDoChat)
end

-- ------------------------------------------------------------------ minimapa

-- No HUD o minimapa sai do painel da direita e fica no canto inferior direito da tela, maior.
local MINIMAPA_PADRAO = { width = 300, height = 280 }
local minimapaOriginal = nil -- tamanhos e pai de antes de mover, para restaurar

local function janelaDoMinimapa()
    local mm = modules.game_minimap
    local mini = mm and mm.getMiniMapUi and mm.getMiniMapUi()
    local borda = mini and mini:getParent()
    -- em tela cheia o minimapa sai da moldura: nao mexe
    if not borda or borda:getId() ~= 'minimapBorder' then
        return nil
    end
    local janela = borda:getParent()
    if not janela or janela:isDestroyed() then
        return nil
    end
    return janela, borda
end

-- Tamanho ajustavel: alca no canto superior esquerdo (a janela fica presa no canto inferior
-- direito, entao arrastar para cima/esquerda aumenta). O tamanho fica salvo em g_settings.
local MINIMAPA_MIN = { width = 200, height = 220 }
local CHAVE_TAMANHO = 'hudMinimapaTamanho2' -- 2: o minimapa novo tem outra proporcao

local function limitarTamanhoMinimapa(tamanho)
    local raiz = modules.game_interface.getRootPanel()
    local maxL = math.max(MINIMAPA_MIN.width, math.floor(raiz:getWidth() * 0.6))
    local maxA = math.max(MINIMAPA_MIN.height, math.floor(raiz:getHeight() * 0.7))
    return {
        width = math.max(MINIMAPA_MIN.width, math.min(maxL, math.floor(tamanho.width))),
        height = math.max(MINIMAPA_MIN.height, math.min(maxA, math.floor(tamanho.height)))
    }
end

local function tamanhoSalvoDoMinimapa()
    local s = g_settings.get(CHAVE_TAMANHO)
    local t = (type(s) == 'string' and s ~= '') and tosize(s) or nil
    if t and t.width and t.width > 0 and t.height > 0 then
        return limitarTamanhoMinimapa(t)
    end
    return nil
end

local function ajustarPainelDireito(janela)
    local direito = modules.game_interface.getRightPanel()
    if direito then
        direito:setMarginBottom(janela:getHeight() + MARGEM * 2)
    end
    local inv = modules.game_inventario
    if inv and inv.posicionarPainel then
        addEvent(inv.posicionarPainel)
    end
end

local function criarAlcaDoMinimapa(janela)
    local alca = janela:getChildById('hudAlcaMinimapa')
    if alca then
        alca:show()
        alca:raise()
        return
    end
    alca = g_ui.createWidget('UIWidget', janela)
    alca:setId('hudAlcaMinimapa')
    alca:setSize({ width = 14, height = 14 })
    alca:addAnchor(AnchorTop, 'parent', AnchorTop)
    alca:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    alca:setMarginTop(4)
    alca:setMarginLeft(4)
    alca:setImageSource('/modules/game_minimap/images/alca')
    alca:setTooltip('Arraste para mudar o tamanho do mapa')
    alca:setPhantom(false)
    alca.onMousePress = function(w, pos, botao)
        if botao ~= MouseLeftButton then
            return false
        end
        w.inicio = { x = pos.x, y = pos.y, tamanho = janela:getSize() }
        return true
    end
    alca.onMouseMove = function(w, pos)
        if not w.inicio then
            return false
        end
        local t = limitarTamanhoMinimapa({
            width = w.inicio.tamanho.width + (w.inicio.x - pos.x),
            height = w.inicio.tamanho.height + (w.inicio.y - pos.y)
        })
        janela:setSize(t)
        ajustarPainelDireito(janela)
        return true
    end
    alca.onMouseRelease = function(w)
        if not w.inicio then
            return false
        end
        w.inicio = nil
        g_settings.set(CHAVE_TAMANHO, sizetostring(janela:getSize()))
        return true
    end
    alca:raise()
end

-- Minimizar o minimapa (pedido de 02/12/2026, no lugar do botao Mostrar minimapa do topo): o botao "-" no canto do minimapa o
-- esconde e deixa um botao redondo no canto inferior direito para mostrar de novo. A escolha fica salva.
local CHAVE_MINIMIZADO = 'hudMinimapaMinimizado'
local botaoMostrarMinimapa = nil
local aplicarMinimizado

function minimapaMinimizado()
    return ativo and g_settings.getBoolean(CHAVE_MINIMIZADO, false)
end

-- Quanto o minimapa (ou o botao dele, minimizado) ocupa da borda de baixo da tela: o inventario compacto para acima.
function alturaDoMinimapa()
    if not ativo then
        return 0
    end
    if minimapaMinimizado() then
        return BOTAO + MARGEM * 2
    end
    local janela = janelaDoMinimapa()
    return (janela and janela:isVisible()) and (janela:getHeight() + MARGEM * 2) or 0
end

local function mudarMinimizado(sim)
    g_settings.set(CHAVE_MINIMIZADO, sim)
    local janela = janelaDoMinimapa()
    if janela then
        aplicarMinimizado(janela)
    end
end

aplicarMinimizado = function(janela)
    local mini = minimapaMinimizado()
    local botao = janela:getChildById('hudMinimizarMinimapa')
    if not botao then
        botao = g_ui.createWidget('HudBotaoMini', janela)
        botao:setId('hudMinimizarMinimapa')
        -- na barra do titulo, a esquerda (a direita fica o relogio do dia; no canto, a alca de tamanho)
        botao:addAnchor(AnchorTop, 'parent', AnchorTop)
        botao:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        botao:setMarginTop(6)
        botao:setMarginLeft(24)
        botao:setIcon(IMG .. 'icones/minimizar')
        botao:setTooltip(tr('Minimizar o minimapa'))
        botao.onClick = function()
            mudarMinimizado(true)
        end
    end
    botao:show()
    botao:raise()
    if mini then
        if not botaoMostrarMinimapa then
            botaoMostrarMinimapa = g_ui.createWidget('HudBotaoTopo', modules.game_interface.getRootPanel())
            botaoMostrarMinimapa:setId('hudMostrarMinimapa')
            botaoMostrarMinimapa:addAnchor(AnchorRight, 'parent', AnchorRight)
            botaoMostrarMinimapa:addAnchor(AnchorBottom, 'parent', AnchorBottom)
            botaoMostrarMinimapa:setMarginRight(MARGEM)
            botaoMostrarMinimapa:setMarginBottom(MARGEM)
            botaoMostrarMinimapa:setIcon(IMG .. 'icones/minimapa')
            botaoMostrarMinimapa:setTooltip(tr('Mostrar o minimapa'))
            botaoMostrarMinimapa.onClick = function()
                mudarMinimizado(false)
            end
        end
        botaoMostrarMinimapa:show()
        botaoMostrarMinimapa:raise()
        janela:hide()
    else
        if botaoMostrarMinimapa then
            botaoMostrarMinimapa:hide()
        end
        janela:show()
    end
    local direito = modules.game_interface.getRightPanel()
    if direito then
        direito:setMarginBottom(alturaDoMinimapa())
    end
    local inv = modules.game_inventario
    if inv and inv.posicionarPainel then
        addEvent(inv.posicionarPainel)
    end
end

local function layoutMinimapa(estendido)
    local janela = janelaDoMinimapa()
    if not janela then
        return
    end
    local gi = modules.game_interface
    local raiz = gi.getRootPanel()
    local direito = gi.getRightPanel()
    if estendido then
        if not minimapaOriginal then
            local largura = janela:getWidth()
            minimapaOriginal = {
                pai = janela:getParent(),
                largura = largura > 0 and largura or 176,
                altura = janela:getHeight(),
                arrastavel = janela:isDraggable()
            }
        end
        if janela:getParent() ~= raiz then
            local pai = janela:getParent()
            if pai then
                pai:removeChild(janela)
            end
            raiz:addChild(janela)
        end
        janela:breakAnchors()
        janela:addAnchor(AnchorRight, 'parent', AnchorRight)
        janela:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        janela:setMarginRight(MARGEM)
        janela:setMarginBottom(MARGEM)
        janela:setSize(tamanhoSalvoDoMinimapa() or limitarTamanhoMinimapa(MINIMAPA_PADRAO))
        criarAlcaDoMinimapa(janela)
        janela:setDraggable(false)
        janela:show()
        janela:raise()
        -- as janelas do painel direito terminam acima do minimapa (ou do botao dele, minimizado)
        aplicarMinimizado(janela)
    elseif minimapaOriginal then
        local o = minimapaOriginal
        minimapaOriginal = nil
        janela:breakAnchors()
        janela:setMarginRight(0)
        janela:setMarginBottom(0)
        janela:setSize({ width = o.largura, height = o.altura })
        janela:setDraggable(o.arrastavel)
        local alca = janela:getChildById('hudAlcaMinimapa')
        if alca then
            alca:hide()
        end
        local minimizar = janela:getChildById('hudMinimizarMinimapa')
        if minimizar then
            minimizar:hide()
        end
        if botaoMostrarMinimapa then
            botaoMostrarMinimapa:hide()
        end
        janela:show()
        -- o game_minimap.extendedView(false) ja devolve ao painel; se nao devolveu, devolve aqui
        if janela:getParent() == raiz and o.pai and not o.pai:isDestroyed() then
            raiz:removeChild(janela)
            o.pai:insertChild(1, janela)
        end
        if direito then
            direito:setMarginBottom(0)
        end
    end
end

-- painel de vida e energia da direita: o HUD ja tem as barras embaixo da barra de habilidades
local function esconderPainelDeVida(estendido)
    local hi = modules.game_healthinfo
    if estendido and hi and hi.esconder then
        hi.esconder()
    end
end

-- ------------------------------------------------------------------ equipamentos antigos

-- No HUD os equipamentos ficam no painel do inventario: a janela antiga (game_inventory) se esconde e volta ao sair do HUD.
local equipamentosVisiveis = nil

function esconderEquipamentosAntigos(estendido)
    local inv = modules.game_inventory
    local janela = inv and inv.inventoryController and inv.inventoryController.ui
    if not janela or janela:isDestroyed() then
        return
    end
    if estendido then
        if equipamentosVisiveis == nil then
            equipamentosVisiveis = janela:isVisible()
        end
        janela:hide()
    elseif equipamentosVisiveis ~= nil then
        janela:setVisible(equipamentosVisiveis)
        equipamentosVisiveis = nil
    end
end

-- ------------------------------------------------------------------ geral

local function esconderBarrasOriginais(estendido)
    local gi = modules.game_interface
    local topo = gi.getGameTopStatsBar()
    local baixo = gi.getGameBottomStatsBar()
    local divisor = gi.getBottomSplitter()
    for _, w in ipairs({ topo, baixo, divisor }) do
        if w then
            w:setVisible(not estendido)
        end
    end
end

-- ------------------------------------------------------------------ janelas

-- Janelas no HUD (pedido do Adriano em 04/12/2026): a janela arrastada fica onde o jogador a solta (nao se encaixa sozinha num
-- painel do canto) e nao passa por baixo da vida e mana nem do menu do topo: para logo abaixo (corelib: UIMiniWindow
-- desviarDosFixos e UIMiniWindowContainer onDrop). As que ja estao no painel da esquerda comecam abaixo da vida e mana.
local PAINEIS_DE_JANELAS = { 'gameLeftPanel', 'gameRightPanel', 'gameLeftExtraPanel', 'gameRightExtraPanel' }

local function layoutJanelas(estendido)
    local gi = modules.game_interface
    local raiz = gi.getRootPanel()
    for _, id in ipairs(PAINEIS_DE_JANELAS) do
        local painel = raiz and raiz:recursiveGetChildById(id)
        if painel then
            painel.semEncaixe = estendido or nil
        end
    end
    local esquerdo = gi.getLeftPanel and gi.getLeftPanel()
    if esquerdo then
        esquerdo:setMarginTop(estendido and hud and (MARGEM + hud:getHeight() + MARGEM) or 0)
    end
    if estendido then
        UIMiniWindow.fixosNaTela = function()
            return { hud, modules.client_topmenu.getTopMenu() }
        end
    else
        UIMiniWindow.fixosNaTela = nil
    end
end

function aplicarLayout(estendido)
    if g_platform.isMobile() then
        return
    end
    estendido = estendido and true or false
    if estendido == ativo then
        if estendido then
            aplicarIcones()
        end
        return
    end
    ativo = estendido
    if not hud then
        hud = g_ui.createWidget('HudPainel', modules.game_interface.getRootPanel())
        hud:setId('hudPainel')
        hud:addAnchor(AnchorTop, 'parent', AnchorTop)
        hud:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        hud:setMarginTop(MARGEM)
        hud:setMarginLeft(MARGEM)
    end
    hud:setVisible(estendido)
    local pingMapa = pingDoMapa()
    if pingMapa then
        pingMapa:setVisible(not estendido)
    end
    atualizarPing()
    atualizarCoordenadas()
    esconderBarrasOriginais(estendido)
    layoutTopo(estendido)
    layoutAcoes(estendido)
    layoutChat(estendido)
    layoutMinimapa(estendido)
    esconderPainelDeVida(estendido)
    layoutRodape(estendido)
    layoutJanelas(estendido)
    esconderEquipamentosAntigos(estendido)
    if modules.game_inventario and modules.game_inventario.modoPainel then
        modules.game_inventario.modoPainel(estendido)
    end
    if modules.game_atributos and modules.game_atributos.modo then
        modules.game_atributos.modo(estendido)
    end
    if estendido then
        aplicarIcones()
        ordenarBotoes()
        ajustarLarguraTopo()
        -- as barras dependem da largura final do HUD, calculada no proximo quadro
        addEvent(atualizarBarras)
    else
        restaurarBotoes()
    end
end

function estaAtivo()
    return ativo
end

local function aoMudarAba(tabBar, aba)
    if aba and aba.tabPanel then
        local buffer = aba.tabPanel:getChildById('consoleBuffer')
        if buffer then
            fundoDoChat(buffer)
        end
    end
end

local function aoIniciarJogo()
    -- os botoes do topo sao criados pelos modulos em momentos diferentes
    -- (alguns so depois do login); reaplica os icones algumas vezes
    if eventoIcones then
        removeEvent(eventoIcones)
    end
    local vezes = 0
    local function repetir()
        vezes = vezes + 1
        if ativo and modules.game_mainpanel and modules.game_mainpanel.toggleExtendedViewButtons then
            -- botoes criados depois da troca de modo ficaram no painel principal (escondido)
            modules.game_mainpanel.toggleExtendedViewButtons(true)
        end
        aplicarIcones()
        ordenarBotoes()
        esconderOutrosDoTopo()
        ajustarLarguraTopo()
        atualizarBarras()
        atualizarPing()
        atualizarCoordenadas()
        -- minimapa e painel de vida sao (re)criados no login
        layoutMinimapa(ativo)
        esconderPainelDeVida(ativo)
        if ativo then
            esconderEquipamentosAntigos(true)
            aoMoverBarra()
            if modules.game_inventario and modules.game_inventario.modoPainel then
                modules.game_inventario.modoPainel(true)
            end
        end
        if vezes < 4 then
            eventoIcones = scheduleEvent(repetir, 700)
        else
            eventoIcones = nil
        end
    end
    eventoIcones = scheduleEvent(repetir, 200)
end

-- ------------------------------------------------------------------ efeitos de pocao

-- Pocao de vida ou de mana correndo (curam em 30 s desde 03/12/2026; servidor lib/core/pocoes.lua). O livro de magias recebe
-- "pocao_efeito" e chama aqui: um icone por tipo ao lado da vida, com os segundos que faltam. Tomar outra do mesmo tipo troca.
local CORES_EFEITO = { vida = '#ff8a7a', mana = '#8ab4ff' }
local efeitos, relogioEfeitos = {}, nil -- [tipo] = { w, fim }

local function pintarEfeitos()
    local agora, algum = g_clock.millis(), false
    for tipo, e in pairs(efeitos) do
        local falta = e.fim - agora
        if falta <= 0 or e.w:isDestroyed() then
            if not e.w:isDestroyed() then
                e.w:destroy()
            end
            efeitos[tipo] = nil
        else
            e.w:getChildById('tempo'):setText(tostring(math.ceil(falta / 1000)))
            algum = true
        end
    end
    return algum
end

local function limparEfeitos()
    if relogioEfeitos then
        removeEvent(relogioEfeitos)
        relogioEfeitos = nil
    end
    for tipo, e in pairs(efeitos) do
        if not e.w:isDestroyed() then
            e.w:destroy()
        end
    end
    efeitos = {}
end

function efeitoPocao(tipo, itemId, ms)
    local caixa = hud and hud:getChildById('efeitos')
    if not caixa or not CORES_EFEITO[tipo] then
        return
    end
    local e = efeitos[tipo]
    if not e or e.w:isDestroyed() then
        e = { w = g_ui.createWidget('HudEfeito', caixa) }
        efeitos[tipo] = e
    end
    if itemId then
        e.w:getChildById('item'):setItemId(itemId)
    end
    e.w:getChildById('tempo'):setColor(CORES_EFEITO[tipo])
    e.w:setTooltip(tipo == 'vida' and tr('Poção de vida curando') or tr('Poção de mana recuperando'))
    e.fim = g_clock.millis() + (tonumber(ms) or 0)
    if pintarEfeitos() and not relogioEfeitos then
        relogioEfeitos = cycleEvent(function()
            if not pintarEfeitos() then
                removeEvent(relogioEfeitos)
                relogioEfeitos = nil
            end
        end, 250)
    end
end

local function relogioDosEfeitos()
    if pintarEfeitos() and not relogioEfeitos then
        relogioEfeitos = cycleEvent(function()
            if not pintarEfeitos() then
                removeEvent(relogioEfeitos)
                relogioEfeitos = nil
            end
        end, 250)
    end
end

-- Magia agindo sobre o jogador (livro de 16, etapa 6; o livro de magias recebe "efeito" e chama aqui): Solo Consagrado de um
-- inimigo (mana mais cara enquanto estiver dentro) e Provocar. O icone e o da magia; o aviso se renova a cada pulso do servidor.
function efeitoMagia(id, ms, dica)
    local caixa = hud and hud:getChildById('efeitos')
    if not caixa or not id or (tonumber(ms) or 0) <= 0 then
        return
    end
    local chave = 'magia_' .. id
    local e = efeitos[chave]
    if not e or e.w:isDestroyed() then
        e = { w = g_ui.createWidget('HudEfeito', caixa) }
        efeitos[chave] = e
        local icone = e.w:getChildById('icone')
        icone:setImageSource('/images/game/magias/' .. id)
        icone:setVisible(true)
        e.w:getChildById('item'):setVisible(false)
        e.w:setBorderColor('#f2c14e90')
    end
    e.w:getChildById('tempo'):setColor('#ffe9a0')
    e.w:setTooltip(dica or '')
    e.fim = g_clock.millis() + ms
    relogioDosEfeitos()
end

local function aoSairDoJogo()
    limparEfeitos()
    fecharSubmenu()
    fecharLoja()
end

function init()
    g_ui.importStyle('game_hud')
    connect(LocalPlayer, {
        onHealthChange = atualizarBarras,
        onManaChange = atualizarBarras,
        onLevelChange = atualizarBarras,
        onExperienceChange = atualizarBarras,
        onPositionChange = atualizarCoordenadas
    })
    connect(g_game, { onGameStart = aoIniciarJogo, onGameEnd = aoSairDoJogo, onPingBack = atualizarPing })
    local tabBar = barraDeAbas()
    if tabBar then
        connect(tabBar, { onTabChange = aoMudarAba })
    end
    if g_game.isOnline() then
        aoIniciarJogo()
        aplicarLayout(modules.game_interface.currentViewMode == 2)
    end
end

function terminate()
    disconnect(LocalPlayer, {
        onHealthChange = atualizarBarras,
        onManaChange = atualizarBarras,
        onLevelChange = atualizarBarras,
        onExperienceChange = atualizarBarras,
        onPositionChange = atualizarCoordenadas
    })
    disconnect(g_game, { onGameStart = aoIniciarJogo, onGameEnd = aoSairDoJogo, onPingBack = atualizarPing })
    removerPersonagem()
    local tabBar = barraDeAbas()
    if tabBar then
        disconnect(tabBar, { onTabChange = aoMudarAba })
    end
    if eventoIcones then
        removeEvent(eventoIcones)
        eventoIcones = nil
    end
    if ativo then
        aplicarLayout(false)
    end
    if hud then
        hud:destroy()
        hud = nil
    end
    if xp and not xp:isDestroyed() then
        xp:destroy()
    end
    xp = nil
    if botaoMostrarMinimapa then
        botaoMostrarMinimapa:destroy()
        botaoMostrarMinimapa = nil
    end
end
