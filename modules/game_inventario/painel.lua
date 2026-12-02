-- Painel do inventário no HUD do PC (game_hud liga e desliga com modoPainel): nome, equipamentos, combate, ouro, carga e a
-- mochila numa coluna só, presa no canto superior direito, abaixo do menu. Tecla I (Opções > Teclas; com o chat ligado,
-- Ctrl+Shift+I).
-- A mochila continua sendo o contêiner 14 (itens) ou 15 (missão) aberto pelo servidor: a janela dele só muda de lugar e de
-- tamanho, e o que ela já fazia (filtro, ordem, arrastar, identidade visual) continua igual. Fora do HUD (modo clássico, Ctrl+.)
-- e no celular as janelas voltam para os painéis laterais, como antes.

local IMG = '/modules/game_inventario/images/painel/'
local ID_ITENS, ID_MISSAO = 14, 15
local LADO, VAO = 64, 6                 -- espaços do painel (64 = tamanho real do item na tela HD)
local LADO_ANTIGO, VAO_ANTIGO = 34, 3   -- os da janela do contêiner fora do painel (container.otui)
local MARGEM = 6

-- coluna, linha, espaço do motor, silhueta, nome
local ESPACOS = {
    { 0, 0, InventorySlotNeck, 'inventory_neck', 'Colar' },
    { 1, 0, InventorySlotHead, 'inventory_head', 'Cabeça' },
    { 2, 0, InventorySlotBack, 'inventory_back', 'Bolsa' },
    { 0, 1, InventorySlotLeft, 'inventory_left_hand', 'Arma' },
    { 1, 1, InventorySlotBody, 'inventory_torso', 'Armadura' },
    { 2, 1, InventorySlotRight, 'inventory_right_hand', 'Escudo ou livro' },
    { 0, 2, InventorySlotFinger, 'inventory_finger', 'Anel' },
    { 1, 2, InventorySlotLeg, 'inventory_legs', 'Pernas' },
    { 2, 2, InventorySlotAmmo, 'inventory_hip', 'Munição' },
    { 1, 3, InventorySlotFeet, 'inventory_feet', 'Botas' },
}

local painel = nil
local emPainel = false      -- HUD ligado: as janelas 14 e 15 moram no painel
-- Compacto (Ctrl+I ou o botao "-" do painel; pedido de 02/12/2026): so as abas e a mochila, em 3 colunas, sem cobrir o minimapa.
local compacto = false
local LARGURA, LARGURA_COMPACTA = 332, 205   -- 4 colunas de 64 px; no compacto, 3 de 45 (o resto e moldura, margens e rolagem)
local LADO_COMPACTO, VAO_COMPACTO = 45, 6   -- itens 30% menores no inventario compacto (pedido de 02/12/2026)
local SO_NO_CHEIO = { 'atributosBotao', 'nome', 'classe', 'poder', 'equipamentos', 'combate', 'cargaBarra', 'busca' }
local aba = ID_ITENS
local espacos = {}          -- [slot do motor] = widget
local botoesCombate = {}    -- { widget, definição }
local cargaAtual = nil
local poderMedio = nil

-- ------------------------------------------------------------------ combate

local function folha(x, y)
    return { x = x, y = y, width = 20, height = 20 }
end

local COMBATE = {
    { id = 'ataque', icone = '/images/inventory/buttons_general', linha = 40, dica = 'Ataque total',
      ligado = function() return g_game.getFightMode() == FightOffensive end,
      acao = function() g_game.setFightMode(FightOffensive) end },
    { id = 'equilibrio', icone = '/images/inventory/buttons_general', linha = 80, dica = 'Equilibrado',
      ligado = function() return g_game.getFightMode() == FightBalanced end,
      acao = function() g_game.setFightMode(FightBalanced) end },
    { id = 'defesa', icone = '/images/inventory/buttons_general', linha = 60, dica = 'Defesa total',
      ligado = function() return g_game.getFightMode() == FightDefensive end,
      acao = function() g_game.setFightMode(FightDefensive) end },
    '|',
    { id = 'parado', icone = '/images/inventory/buttons_general', linha = 0, dica = 'Ficar parado ao atacar',
      ligado = function() return g_game.getChaseMode() == DontChase end,
      acao = function() g_game.setChaseMode(DontChase) end },
    { id = 'seguir', icone = '/images/inventory/buttons_general', linha = 20, dica = 'Seguir o alvo ao atacar',
      ligado = function() return g_game.getChaseMode() == ChaseOpponent end,
      acao = function() g_game.setChaseMode(ChaseOpponent) end },
    '|',
    { id = 'seguro', icone = '/images/game/combatmodes/safefight', marcado = 20, dica = 'Modo seguro: não ataca jogadores sem querer',
      ligado = function() return g_game.isSafeFight() end,
      acao = function() g_game.setSafeFight(not g_game.isSafeFight()) end },
    { id = 'pomba', icone = '/images/game/combatmodes/whitedovemode', marcado = 20, pvp = true, dica = 'Pomba branca: só se defende',
      ligado = function() return g_game.getPVPMode() == PVPWhiteDove end,
      acao = function() g_game.setPVPMode(PVPWhiteDove) end },
    { id = 'maoBranca', icone = '/images/game/combatmodes/whitehandmode', marcado = 20, pvp = true, dica = 'Mão branca: ataca quem ataca o grupo',
      ligado = function() return g_game.getPVPMode() == PVPWhiteHand end,
      acao = function() g_game.setPVPMode(PVPWhiteHand) end },
    { id = 'maoAmarela', icone = '/images/game/combatmodes/yellowhandmode', marcado = 20, pvp = true, dica = 'Mão amarela: ataca quem tem marca',
      ligado = function() return g_game.getPVPMode() == PVPYellowHand end,
      acao = function() g_game.setPVPMode(PVPYellowHand) end },
    { id = 'punho', icone = '/images/game/combatmodes/redfistmode', marcado = 20, pvp = true, dica = 'Punho vermelho: ataca qualquer jogador',
      ligado = function() return g_game.getPVPMode() == PVPRedFist end,
      acao = function() g_game.setPVPMode(PVPRedFist) end },
}

local function pintarCombate()
    for _, b in ipairs(botoesCombate) do
        local w, d = b[1], b[2]
        local sim = g_game.isOnline() and d.ligado() or false
        w:setOn(sim)
        if d.linha then
            w:setIconClip(folha(sim and 20 or 0, d.linha))
        else
            w:setIconClip(folha(0, sim and d.marcado or 0))
        end
        if d.pvp then
            w:setVisible(g_game.getFeature(GamePVPMode))
        end
    end
end

local function montarCombate()
    local linha = painel:getChildById('combate')
    linha:destroyChildren()
    botoesCombate = {}
    for _, d in ipairs(COMBATE) do
        if d == '|' then
            g_ui.createWidget('PainelSeparador', linha)
        else
            local w = g_ui.createWidget('PainelCombate', linha)
            w:setId(d.id)
            w:setIcon(d.icone)
            w:setTooltip(tr(d.dica))
            w.onClick = function()
                d.acao()
                addEvent(pintarCombate)
            end
            botoesCombate[#botoesCombate + 1] = { w, d }
        end
    end
    pintarCombate()
end

-- ------------------------------------------------------------------ equipamentos

local function pintarEspaco(slot, item)
    local w = espacos[slot]
    if not w then
        return
    end
    w:setItem(item)
    w:getChildById('silhueta'):setVisible(item == nil)
    if item then
        w:removeTooltip()
    else
        w:setTooltip(w.nomeDoEspaco)
    end
end

local function pintarEquipamentos()
    local player = g_game.getLocalPlayer()
    for slot in pairs(espacos) do
        pintarEspaco(slot, player and g_game.isOnline() and player:getInventoryItem(slot) or nil)
    end
end

local function montarEquipamentos()
    local grade = painel:getChildById('equipamentos')
    for _, e in ipairs(ESPACOS) do
        local w = g_ui.createWidget('PainelEspaco', grade)
        w:setId('espaco' .. e[3])
        w:addAnchor(AnchorTop, 'parent', AnchorTop)
        w:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        w:setMarginLeft(e[1] * (LADO + VAO))
        w:setMarginTop(e[2] * (LADO + VAO))
        w.position = { x = 65535, y = e[3], z = 0 }
        w.nomeDoEspaco = tr(e[5])
        w:getChildById('silhueta'):setImageSource('/images/inventory/' .. e[4])
        espacos[e[3]] = w
    end
    -- linha de baixo: ouro à esquerda e carga à direita das botas
    for i, info in ipairs({ { 'ouro', 'Ouro', 0 }, { 'carga', 'Carga', 2 } }) do
        local w = g_ui.createWidget('PainelInfo', grade)
        w:setId(info[1])
        w:addAnchor(AnchorTop, 'parent', AnchorTop)
        w:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        w:setMarginLeft(info[3] * (LADO + VAO))
        w:setMarginTop(3 * (LADO + VAO))
        w:getChildById('rotulo'):setText(tr(info[2]))
    end
end

-- ------------------------------------------------------------------ ouro, carga e cabeçalho

local function milhar(n)
    local s = tostring(math.floor(n or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

local function curto(n)
    n = math.floor(n or 0)
    if n >= 1000000 then
        return string.format('%.1fM', n / 1000000)
    elseif n >= 100000 then
        return string.format('%dk', math.floor(n / 1000))
    end
    return milhar(n)
end

local function pintarOuro()
    if not painel then
        return
    end
    local player = g_game.getLocalPlayer()
    local valor = player and player:getResourceBalance(ResourceTypes.BANK_BALANCE) or 0
    local w = painel:recursiveGetChildById('ouro')
    w:getChildById('valor'):setText(curto(valor))
    w:setTooltip(milhar(valor) .. ' ' .. tr('de ouro'))
end

local function pintarCarga()
    if not painel then
        return
    end
    local peso, cap, velocidade
    if cargaAtual and cargaAtual.cap > 0 then
        peso, cap, velocidade = cargaAtual.peso / 100, cargaAtual.cap / 100, cargaAtual.velocidade
    else
        local player = g_game.getLocalPlayer()
        local total = player and player:getTotalCapacity() or 0
        if total > 0 then
            peso, cap, velocidade = total - player:getFreeCapacity(), total, 100
        end
    end
    local w = painel:recursiveGetChildById('carga')
    local barra = painel:getChildById('cargaBarra')
    local cheia = barra:getChildById('cheia')
    if not peso then
        w:getChildById('valor'):setText('-')
        cheia:setWidth(0)
        return
    end
    local pct = math.floor(100 * peso / cap)
    local valor = w:getChildById('valor')
    valor:setText(pct .. '%')
    valor:setColor(pct >= 200 and '#ff5a4a' or (pct > 100 and '#f2c14e' or '#dfe2f2'))
    local dica = tr('Carga: %d de %d.', math.floor(peso), math.floor(cap)) ..
        (pct > 100 and ('\n' .. tr('Velocidade: %d%%', velocidade or 100)) or '')
    w:setTooltip(dica)
    barra:setTooltip(dica)
    local largura = math.floor(barra:getWidth() * math.min(1, pct / 100))
    cheia:setWidth(largura >= 8 and largura or (largura > 0 and 8 or 0))
    cheia:setImageColor(pct > 100 and '#ff7a5a' or '#ffffff')
end

local function pintarCabecalho()
    if not painel then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player or not g_game.isOnline() then
        return
    end
    painel:getChildById('nome'):setText(player:getName())
    painel:getChildById('classe'):setText(tr('Nível %d', player:getLevel()))
    local poder = painel:getChildById('poder')
    poder:setVisible(poderMedio ~= nil and not compacto)
    if poderMedio then
        poder:setText(poderMedio > 0 and tr('Poder médio: %d', poderMedio) or tr('Poder médio: -'))
        poder:setTooltip(tr('Média do poder das peças de combate equipadas (arma, mão secundária e armadura). Só informa: cada peça usa o próprio poder.'))
    end
end

-- O game_atributos manda o poder médio que o servidor calculou (opcode 137).
function definirPoderMedio(valor)
    poderMedio = valor
    pintarCabecalho()
end

-- O inventario.lua manda a carga do opcode 127.
function definirCargaDoPainel(c)
    cargaAtual = c
    pintarCarga()
end

-- ------------------------------------------------------------------ mochila embutida

local function areaDaMochila()
    return painel and painel:getChildById('mochila')
end

local function devolverJanela(janela)
    if not janela or janela:isDestroyed() or not janela.noPainel then
        return
    end
    janela.noPainel = nil
    local o = janela.antesDoPainel or {}
    janela.antesDoPainel = nil
    janela:breakAnchors()
    janela:setMarginTop(0)
    janela:setMarginLeft(0)
    janela:setMarginRight(0)
    janela:setMarginBottom(0)
    janela:setImageColor('#ffffff')
    janela:enableResize()
    janela:setDraggable(true)
    janela.onMousePress = o.onMousePress
    janela.onMouseRelease = o.onMouseRelease
    local conteudo = janela:getChildById('contentsPanel')
    local grade = conteudo and conteudo:getLayout()
    if grade and grade.setCellSize then
        grade:setCellSize({ width = LADO_ANTIGO, height = LADO_ANTIGO })
        grade:setCellSpacing(VAO_ANTIGO)
    end
    local destino = modules.game_interface.findContentPanelAvailable(janela, LADO_ANTIGO)
    janela:setParent(destino, true)
    janela:setHeight(o.altura or 215)
    if destino and destino.fitAll then
        destino:fitAll(janela)
    end
end

local function ajustarTopoDaJanela(janela)
    -- o título da janela fica acima da área visível (a área corta), e o conteúdo começa logo abaixo das abas
    local conteudo = janela:getChildById('contentsPanel')
    if conteudo and janela.noPainel then
        local dy = conteudo:getY() - janela:getY()
        janela:setMarginTop(-math.max(0, dy - 2))
    end
end

local function pintarAbas()
    if not painel then
        return
    end
    painel:getChildById('abaItens'):setOn(aba == ID_ITENS)
    painel:getChildById('abaMissao'):setOn(aba == ID_MISSAO)
    local vazia = painel:getChildById('vazia')
    local alguma = false
    for _, id in ipairs({ ID_ITENS, ID_MISSAO }) do
        local c = g_game.getContainer(id)
        local janela = c and c.window
        if janela and janela.noPainel then
            janela:setVisible(id == aba)
            alguma = alguma or id == aba
        end
    end
    vazia:setText(tr('Abrindo...'))
    vazia:setVisible(not alguma)
end

-- Chamado pelo inventario.lua a cada abertura dos contêineres 14 e 15.
function embutirJanela(container)
    local area = areaDaMochila()
    local janela = container and container.window
    if not (emPainel and area and janela) or janela:isDestroyed() then
        return false
    end
    if not janela.noPainel then
        janela.antesDoPainel = { altura = janela:getHeight(), onMousePress = janela.onMousePress, onMouseRelease = janela.onMouseRelease }
    else
        janela.antesDoPainel.onMousePress = janela.onMousePress
        janela.antesDoPainel.onMouseRelease = janela.onMouseRelease
    end
    janela.noPainel = true
    if janela:getParent() ~= area then
        janela:setParent(area, true)
    end
    janela:breakAnchors()
    janela:addAnchor(AnchorTop, 'parent', AnchorTop)
    janela:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    janela:addAnchor(AnchorRight, 'parent', AnchorRight)
    janela:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    janela:disableResize()
    janela:setDraggable(false)
    janela:setImageColor('#ffffff00')
    -- a janela não se arrasta nem pega o clique para si dentro do painel
    janela.onMousePress = function()
        return false
    end
    janela.onMouseRelease = function()
        return false
    end
    local conteudo = janela:getChildById('contentsPanel')
    local grade = conteudo and conteudo:getLayout()
    if grade and grade.setCellSize then
        local lado = compacto and LADO_COMPACTO or LADO
        grade:setCellSize({ width = lado, height = lado })
        grade:setCellSpacing(compacto and VAO_COMPACTO or VAO)
    end
    addEvent(function()
        if not janela:isDestroyed() then
            ajustarTopoDaJanela(janela)
        end
    end)
    pintarAbas()
    return true
end

local function janelasParaOPainel()
    for _, id in ipairs({ ID_ITENS, ID_MISSAO }) do
        local c = g_game.getContainer(id)
        if c then
            embutirJanela(c)
        end
    end
end

local function janelasDeVolta()
    for _, id in ipairs({ ID_ITENS, ID_MISSAO }) do
        local c = g_game.getContainer(id)
        if c and c.window then
            devolverJanela(c.window)
            c.window:setVisible(querVerJanela(id))
        end
    end
end

-- ------------------------------------------------------------------ outras janelas ao lado do painel
-- Bolsa aberta de dentro do inventário, corpo ou baú: com o painel aberto, a janela iria para o painel lateral direito, que
-- fica atrás dele. Enquanto o painel está aberto ela fica solta à esquerda dele (e da janela de atributos), uma abaixo da
-- outra; quando o painel fecha, ela volta para o painel lateral.

local soltas = {}

local function deOutroConteiner(container)
    local id = container and container:getId()
    return id ~= nil and id ~= ID_ITENS and id ~= ID_MISSAO and container.window ~= nil and not container.window:isDestroyed()
end

local function numPainelLateral(janela)
    local pai = janela:getParent()
    return pai ~= nil and pai:getClassName() == 'UIMiniWindowContainer'
end

function arrumarSoltas()
    if not painel then
        return
    end
    local raiz = painel:getParent()
    local vivas = {}
    for _, janela in ipairs(soltas) do
        if not janela:isDestroyed() then
            if janela.solta and janela:getParent() == raiz then
                vivas[#vivas + 1] = janela
            else
                janela.solta = nil -- o jogador arrastou para um painel lateral
            end
        end
    end
    soltas = vivas
    local direita = painel:getX()
    local atributos = modules.game_atributos and modules.game_atributos.janelaVisivel and modules.game_atributos.janelaVisivel()
    if atributos and atributos:getX() < direita then
        direita = atributos:getX()
    end
    direita = direita - MARGEM
    local topo, fundo = painel:getY(), painel:getY() + painel:getHeight()
    local y, largura = topo, 0
    for _, janela in ipairs(soltas) do
        if y > topo and y + janela:getHeight() > fundo then
            -- não cabe mais na coluna: começa outra à esquerda
            direita = direita - largura - MARGEM
            y, largura = topo, 0
        end
        janela:setPosition({ x = direita - janela:getWidth(), y = y })
        y = y + janela:getHeight() + MARGEM
        largura = math.max(largura, janela:getWidth())
    end
end

local function soltar(janela)
    if janela.solta or janela.noPainel or not numPainelLateral(janela) then
        return
    end
    janela.solta = true
    janela:setParent(painel:getParent(), true)
    janela:breakAnchors()
    janela:raise()
    soltas[#soltas + 1] = janela
end

local function pousarSoltas()
    local lista = soltas
    soltas = {}
    for _, janela in ipairs(lista) do
        if not janela:isDestroyed() and janela.solta then
            janela.solta = nil
            local destino = modules.game_interface.findContentPanelAvailable(janela, janela:getHeight())
            if destino then
                janela:setParent(destino, true)
                if destino.fitAll then
                    destino:fitAll(janela)
                end
            end
        end
    end
end

local function soltarAbertas()
    if not painelAberto() then
        return
    end
    for _, c in pairs(g_game.getContainers()) do
        if deOutroConteiner(c) then
            soltar(c.window)
        end
    end
    arrumarSoltas()
end

local function aoAbrirOutro(container)
    if deOutroConteiner(container) and painelAberto() then
        -- depois do game_containers pôr a janela no painel lateral
        addEvent(soltarAbertas)
    end
end

local function aoFecharOutro(container)
    if #soltas > 0 then
        addEvent(arrumarSoltas)
    end
end

-- ------------------------------------------------------------------ abrir, fechar e posição

-- Margem de baixo de uma janela presa a direita: acima do rodape do HUD se ela ficaria por cima da barra de magias.
function margemDeBaixoDaDireita(largura, direita)
    local hud = modules.game_hud
    local ocupa = hud and hud.rodapeOcupa and hud.rodapeOcupa()
    if ocupa then
        local raiz = modules.game_interface.getRootPanel()
        if raiz:getX() + raiz:getWidth() - direita - largura < ocupa.direita then
            return ocupa.altura + MARGEM
        end
    end
    return MARGEM
end

local function posicionar()
    if not painel then
        return
    end
    local raiz = painel:getParent()
    local topo = modules.client_topmenu and modules.client_topmenu.getTopMenu()
    local margem = MARGEM + 46
    if topo and topo:isVisible() then
        margem = math.max(MARGEM, topo:getY() + topo:getHeight() - raiz:getY() + MARGEM)
    end
    painel:setMarginTop(margem)
    painel:setMarginRight(MARGEM)
    local baixo = margemDeBaixoDaDireita(painel:getWidth(), MARGEM)
    local hud = modules.game_hud
    if compacto and hud and hud.alturaDoMinimapa then
        baixo = math.max(baixo, hud.alturaDoMinimapa())
    end
    painel:setMarginBottom(baixo)
end

local function aplicarCompacto()
    if not painel then
        return
    end
    painel:setWidth(compacto and LARGURA_COMPACTA or LARGURA)
    for _, id in ipairs(SO_NO_CHEIO) do
        painel:getChildById(id):setVisible(not compacto)
    end
    local abaItens = painel:getChildById('abaItens')
    abaItens:setWidth(compacto and 82 or 92) -- no compacto (205 px) as duas abas cabem com folga
    painel:getChildById('abaMissao'):setWidth(compacto and 82 or 92)
    abaItens:breakAnchors()
    abaItens:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    abaItens:setMarginLeft(14)
    if compacto then
        abaItens:addAnchor(AnchorTop, 'parent', AnchorTop)
        abaItens:setMarginTop(40)
        local campoBusca = painel:getChildById('busca')
        if campoBusca:getText() ~= '' then
            campoBusca:clearText()
        end
    else
        abaItens:addAnchor(AnchorTop, 'cargaBarra', AnchorBottom)
        abaItens:setMarginTop(10)
    end
    for _, id in ipairs({ ID_ITENS, ID_MISSAO }) do
        local c = g_game.getContainer(id)
        if c and c.window and c.window.noPainel then
            embutirJanela(c)
        end
    end
    local botao = painel:getChildById('compactar')
    botao:setIcon('/modules/game_hud/images/icones/' .. (compacto and 'expandir' or 'minimizar'))
    botao:setTooltip(compacto and tr('Mostrar os equipamentos (I)') or tr('Diminuir o inventário (Ctrl+I)'))
    posicionar()
end

function inventarioCompacto()
    return compacto
end

function posicionarPainel()
    posicionar()
end

local eventoTela = nil
local function aoMudarTela()
    if eventoTela then
        return
    end
    -- depois do quadro: mexer nas margens dentro da mudanca de tamanho do pai nao e seguro
    eventoTela = scheduleEvent(function()
        eventoTela = nil
        posicionar()
        if modules.game_atributos and modules.game_atributos.reposicionar then
            modules.game_atributos.reposicionar()
        end
        addEvent(arrumarSoltas)
    end, 50)
end

local function aoMudarPainel()
    if modules.game_atributos and modules.game_atributos.reposicionar then
        modules.game_atributos.reposicionar()
    end
    if modules.game_hud and modules.game_hud.aoMudarPainelDireito then
        modules.game_hud.aoMudarPainelDireito()
    end
end

function painelAberto()
    return painel ~= nil and emPainel and painel:isVisible()
end

function painelDoInventario()
    return painel
end

function abrirPainel(qualAba, querCompacto)
    if not (painel and emPainel) then
        return false
    end
    if querCompacto ~= nil and querCompacto ~= compacto then
        compacto = querCompacto
        aplicarCompacto()
    end
    aba = qualAba or aba
    posicionar()
    painel:show()
    painel:raise()
    pintarCabecalho()
    pintarEquipamentos()
    pintarCombate()
    pintarOuro()
    pintarCarga()
    local c = g_game.getContainer(aba)
    if c and c.window then
        embutirJanela(c)
    elseif g_game.isOnline() then
        abrirConteineres()
    end
    pintarAbas()
    atualizarBotoesDoTopo()
    aoMudarPainel()
    addEvent(soltarAbertas)
    return true
end

function fecharPainel()
    if painel and painel:isVisible() then
        local campoBusca = painel:getChildById('busca')
        if campoBusca:getText() ~= '' then
            campoBusca:clearText()
        end
        painel:hide()
        pousarSoltas()
        atualizarBotoesDoTopo()
        aoMudarPainel()
    end
end

-- Tecla I (cheio), Ctrl+I (compacto) e botao do topo (como estiver). Devolve false fora do HUD (o inventario.lua cuida da janela
-- antiga). Com o painel aberto no outro modo, so troca o modo.
function alternarPainel(qualAba, querCompacto)
    if not (painel and emPainel) then
        return false
    end
    local mesmoModo = querCompacto == nil or querCompacto == compacto
    if painel:isVisible() and (not qualAba or qualAba == aba) and mesmoModo then
        fecharPainel()
    else
        abrirPainel(qualAba, querCompacto)
    end
    return true
end

local function criarPainel()
    if painel then
        return
    end
    painel = g_ui.createWidget('InventarioPainel', modules.game_interface.getRootPanel())
    painel:addAnchor(AnchorTop, 'parent', AnchorTop)
    painel:addAnchor(AnchorRight, 'parent', AnchorRight)
    painel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    painel:getChildById('titulo'):setText(tr('Inventário'))
    painel:getChildById('fechar').onClick = fecharPainel
    painel:getChildById('fechar'):setTooltip(tr('Fechar (I)'))
    painel:getChildById('compactar').onClick = function()
        abrirPainel(nil, not compacto)
    end
    local botaoAtributos = painel:getChildById('atributosBotao')
    botaoAtributos:setTooltip(tr('Atributos e perícias (P)'))
    botaoAtributos.onClick = function()
        if modules.game_atributos and modules.game_atributos.alternar then
            modules.game_atributos.alternar()
        end
    end
    local abaItens, abaMissao = painel:getChildById('abaItens'), painel:getChildById('abaMissao')
    abaItens:setText(tr('Itens'))
    abaMissao:setText(tr('Missão'))
    abaItens.onClick = function()
        abrirPainel(ID_ITENS)
    end
    local campoBusca = painel:getChildById('busca')
    campoBusca:setTooltip(tr('Procurar pelo nome (Esc limpa)'))
    campoBusca.onTextChange = function(_, texto)
        definirBusca(texto)
    end
    -- com a busca em foco as teclas ficam nela: nao andam o personagem nem acionam atalhos (I, P...)
    local function teclaNaBusca(_, tecla)
        if not campoBusca:isFocused() then
            return false
        end
        if tecla == KeyEscape then
            if campoBusca:getText() ~= '' then
                campoBusca:clearText()
            else
                modules.game_interface.getRootPanel():focus()
            end
        end
        return true
    end
    painel.onKeyDown = teclaNaBusca
    painel.onKeyPress = teclaNaBusca
    abaMissao.onClick = function()
        abrirPainel(ID_MISSAO)
    end
    painel.onMousePress = function(w)
        w:raise()
        return true
    end
    painel.onEscape = fecharPainel
    painel.onGeometryChange = function()
        addEvent(pintarCarga)
    end
    montarEquipamentos()
    montarCombate()
    aplicarCompacto()
    connect(painel:getParent(), { onGeometryChange = aoMudarTela })
end

function pintarBotaoAtributos(ligado)
    if painel then
        painel:getChildById('atributosBotao'):setOn(ligado)
        -- a janela de atributos abriu ou fechou ao lado do painel: as bolsas soltas mudam de lugar
        addEvent(arrumarSoltas)
    end
end

-- Liga (HUD do PC) ou desliga (modo clássico) o painel.
function modoPainel(sim)
    sim = sim and not g_platform.isMobile() and true or false
    if sim == emPainel then
        if sim then
            posicionar()
        end
        return
    end
    emPainel = sim
    if sim then
        criarPainel()
        janelasParaOPainel()
        pintarAbas()
    else
        if painel then
            painel:hide()
        end
        pousarSoltas()
        janelasDeVolta()
    end
    atualizarBotoesDoTopo()
    aoMudarPainel()
end

function estaEmPainel()
    return emPainel
end

-- ------------------------------------------------------------------ eventos

local function aoMudarEspaco(player, slot, item)
    if painel and espacos[slot] then
        pintarEspaco(slot, item)
    end
end

local function aoMudarCombate()
    if painel then
        pintarCombate()
    end
end

local function aoMudarSaldo(valor, antes, tipo)
    if tipo == ResourceTypes.BANK_BALANCE then
        pintarOuro()
    end
end

local function aoMudarJogador()
    pintarCabecalho()
end

local function aoMudarCapacidade()
    if not cargaAtual then
        pintarCarga()
    end
end

local function aoEntrarNoPainel()
    poderMedio = nil
    cargaAtual = nil
    if painel then
        addEvent(function()
            pintarCabecalho()
            pintarEquipamentos()
            pintarCombate()
            pintarOuro()
            pintarCarga()
        end)
    end
end

local function aoSairDoPainel()
    fecharPainel()
end

function iniciarPainel()
    -- ligado na carga do módulo, e não no início do jogo: o primeiro pacote do login chega antes (ver game_inventory)
    connect(LocalPlayer, {
        onInventoryChange = aoMudarEspaco,
        onLevelChange = aoMudarJogador,
        onFreeCapacityChange = aoMudarCapacidade
    })
    connect(g_game, {
        onGameStart = aoEntrarNoPainel,
        onGameEnd = aoSairDoPainel,
        onFightModeChange = aoMudarCombate,
        onChaseModeChange = aoMudarCombate,
        onSafeFightChange = aoMudarCombate,
        onPVPModeChange = aoMudarCombate,
        onResourcesBalanceChange = aoMudarSaldo
    })
    connect(Container, { onOpen = aoAbrirOutro, onClose = aoFecharOutro })
end

function terminarPainel()
    disconnect(Container, { onOpen = aoAbrirOutro, onClose = aoFecharOutro })
    pousarSoltas()
    disconnect(LocalPlayer, {
        onInventoryChange = aoMudarEspaco,
        onLevelChange = aoMudarJogador,
        onFreeCapacityChange = aoMudarCapacidade
    })
    disconnect(g_game, {
        onGameStart = aoEntrarNoPainel,
        onGameEnd = aoSairDoPainel,
        onFightModeChange = aoMudarCombate,
        onChaseModeChange = aoMudarCombate,
        onSafeFightChange = aoMudarCombate,
        onPVPModeChange = aoMudarCombate,
        onResourcesBalanceChange = aoMudarSaldo
    })
    if emPainel then
        janelasDeVolta()
    end
    emPainel = false
    if eventoTela then
        removeEvent(eventoTela)
        eventoTela = nil
    end
    if painel then
        disconnect(painel:getParent(), { onGeometryChange = aoMudarTela })
        painel:destroy()
        painel = nil
    end
    espacos = {}
    botoesCombate = {}
end
