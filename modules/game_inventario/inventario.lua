-- Inventario do personagem: conteineres 14 (itens) e 15 (missao), abertos pelo servidor (canary-jjk
-- Player::openCharacterContainers; datapack lib/core/inventario.lua). Aqui: filtro por tipo, so os espacos usados mais uma folga
-- para soltar itens, e a carga (opcode estendido 127 v1, docs/protocolo.md do mmo-jjk).
-- Cliente -> servidor: "1 pedir" (carga atual), "1 abrir" (reabre as janelas) e "1 ordenar" (o servidor poe os itens em ordem).
-- Botoes do topo: inventario (tecla I, configuravel; com o chat ligado, Ctrl+Shift+I) e itens de missao (Ctrl+Shift+M).
-- No HUD do PC as duas janelas moram no painel do inventario (painel.lua), junto com os equipamentos; fora dele, o painel de
-- equipamentos e o game_inventory.
-- O "abrir" do servidor abre as duas janelas juntas; a que o jogador nao quer ver fica escondida (mostrar[id]).

local OPCODE = 127
local ID_INVENTARIO, ID_MISSAO = 14, 15
local FOLGA = 5 -- espacos vazios mostrados depois do ultimo item
local FILTROS = {
    { 'todos', 'Todos' }, { 'arma', 'Armas' }, { 'armadura', 'Armaduras' }, { 'acessorio', 'Acessórios' },
    { 'consumivel', 'Consumíveis' }, { 'recurso', 'Recursos' }, { 'ferramenta', 'Ferramentas' }, { 'outro', 'Outros' },
}

local filtro = 'todos'
local filtroTier = 0 -- 0 = todos
local busca = '' -- nome procurado (painel do HUD), ja sem acento e em minusculas

-- Nome do item para a busca: o da Enciclopedia (gerado no mmo-jjk) ou, sem ele, o do appearances.
local SEM_ACENTO = {}
local function faixa(de, ate, letra)
    for b = de, ate do
        SEM_ACENTO[string.char(b)] = letra
    end
end
faixa(192, 197, 'a'); faixa(224, 229, 'a'); faixa(199, 199, 'c'); faixa(231, 231, 'c'); faixa(200, 203, 'e'); faixa(232, 235, 'e')
faixa(204, 207, 'i'); faixa(236, 239, 'i'); faixa(209, 209, 'n'); faixa(241, 241, 'n'); faixa(210, 214, 'o'); faixa(242, 246, 'o')
faixa(217, 220, 'u'); faixa(249, 252, 'u')

local function normalizar(s)
    return ((s or ''):lower():gsub('[\192-\255]', SEM_ACENTO))
end

local nomes = nil
local function nomeParaBusca(id)
    if not nomes then
        nomes = {}
        local enc = modules.game_cyclopedia and modules.game_cyclopedia.EnciclopediaItens
        for _, e in ipairs(enc or {}) do
            nomes[e.id] = normalizar(e.nome)
        end
    end
    if nomes[id] == nil then
        local tipo = g_things.getThingType(id, ThingCategoryItem)
        nomes[id] = tipo and normalizar(tipo:getName()) or ''
    end
    return nomes[id]
end
-- Para a janela do Cofre (game_cofre): a mesma busca por nome.
function nomeDoItemParaBusca(id)
    return nomeParaBusca(id)
end

function normalizarBusca(texto)
    return normalizar(texto)
end

local MAX_TIER = 8
local ajustada = false
local carga = nil -- { peso, cap, velocidade }
local ordena = false -- o servidor sabe ordenar o inventario (motor novo)
local alturaAntes = nil -- altura da janela ao pedir para ordenar: a reabertura a encolheria ate as linhas ocupadas

local JANELAS = {
    [ID_INVENTARIO] = { botao = 'inventarioButton', dica = 'Inventário (I)', icone = 'inventario',
        opcao = 'inventario_mostrar' },
    [ID_MISSAO] = { botao = 'itensMissaoButton', dica = 'Mostrar itens de missão (Ctrl+Shift+M)', icone = 'itens_missao',
        opcao = 'inventario_mostrar_missao' },
}
local mostrar = {} -- [id] = o jogador quer ver a janela (guardado entre sessoes)
local botoes = {}

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

-- Botao direito num equipamento do inventario: equipa; num que esta em uso: volta para o inventario (com o Cofre aberto, guarda
-- qualquer item do inventario no Cofre). Ctrl + botao direito
-- abre o menu do item. No celular o toque longo continua abrindo o menu. Devolve true se tratou o clique.
local MAX_SLOT = 10
function cliqueDireito(item, posMouse)
    -- com o Cofre da cidade aberto, o botao direito num item do inventario guarda o item nele (game_cofre)
    local cofre = modules.game_cofre
    if cofre and cofre.aoCliqueDireitoNoInventario and cofre.aoCliqueDireitoNoInventario(item) then
        return true
    end
    local pos = item:getPosition()
    local slot = SlotsItens and SlotsItens[item:getId()]
    if g_platform.isMobile() or not slot or not pos or pos.x ~= 65535 then
        return false
    end
    if g_keyboard.isCtrlPressed() then
        modules.game_interface.createThingMenu(posMouse, item, item, nil)
        return true
    end
    if g_keyboard.getModifiers() ~= KeyboardNoModifier then
        return false
    end
    if pos.y >= 1 and pos.y <= MAX_SLOT then
        if not g_game.getContainer(ID_INVENTARIO) then
            return false
        end
        -- indice 255: o servidor acha o espaco
        g_game.move(item, { x = 65535, y = 64 + ID_INVENTARIO, z = 255 }, item:getCount())
    else
        g_game.move(item, { x = 65535, y = slot, z = 0 }, 1)
    end
    return true
end

local function janelaDe(id)
    local container = g_game.getContainer(id)
    return container and container.window
end

local function atualizarBotao(id)
    if botoes[id] then
        if estaEmPainel and estaEmPainel() then
            botoes[id]:setOn(id == ID_INVENTARIO and painelAberto())
            return
        end
        local janela = janelaDe(id)
        botoes[id]:setOn(janela ~= nil and janela:isExplicitlyVisible())
    end
end

local function querer(id, sim)
    mostrar[id] = sim
    g_settings.set(JANELAS[id].opcao, sim)
end

local function alternarJanela(id)
    if not g_game.isOnline() then
        return
    end
    local janela = janelaDe(id)
    if janela and janela:isExplicitlyVisible() then
        querer(id, false)
        janela:hide()
    else
        querer(id, true)
        if janela then
            janela:show()
            local painel = janela:getParent()
            if painel and painel:getClassName() == 'UIMiniWindowContainer' then
                painel:fitAll(janela)
            else
                janela:raise()
            end
        else
            enviar('abrir')
        end
    end
    atualizarBotao(id)
end

-- Botao do topo: abre o painel como estiver (cheio ou compacto).
function alternar()
    if alternarPainel and alternarPainel() then
        return
    end
    alternarJanela(ID_INVENTARIO)
end

-- Tecla I: painel cheio, com os equipamentos.
function alternarCheio()
    if alternarPainel and alternarPainel(nil, false) then
        return
    end
    alternarJanela(ID_INVENTARIO)
end

-- Ctrl+I: painel compacto, so a mochila em 3 colunas, acima do minimapa.
function alternarCompacto()
    if alternarPainel and alternarPainel(nil, true) then
        return
    end
    alternarJanela(ID_INVENTARIO)
end

function alternarMissao()
    if alternarPainel and alternarPainel(ID_MISSAO) then
        return
    end
    alternarJanela(ID_MISSAO)
end

-- Para o painel (painel.lua): o jogador quer ver a janela fora do painel? Pede ao servidor para abrir as duas.
function querVerJanela(id)
    return mostrar[id] ~= false
end

function abrirConteineres()
    enviar('abrir')
end

function atualizarBotoesDoTopo()
    for id in pairs(JANELAS) do
        atualizarBotao(id)
    end
end

local function nosso(container)
    return container:getId() == ID_INVENTARIO or container:getId() == ID_MISSAO
end

-- Bolsa guardada no inventario (ou nos itens de missao) abre numa janela propria. Pedida "na mesma janela", como o cliente faz
-- com bolsa dentro de bolsa, ela tomava o lugar do conteiner 14 ou 15 e o inventario sumia, sem botao para voltar.
local abrirOriginal = nil
local function abrirSemTrocar(item, anterior, ...)
    if anterior and nosso(anterior) then
        anterior = nil
    end
    return abrirOriginal(item, anterior, ...)
end

local function pintarCarga()
    local container = g_game.getContainer(ID_INVENTARIO)
    local janela = container and container.window
    local titulo = janela and janela:getChildById('miniwindowTitle')
    if not titulo then
        return
    end
    if not carga or carga.cap <= 0 then
        titulo:setText(container:getName())
        return
    end
    local pct = math.floor(100 * carga.peso / carga.cap)
    titulo:setText(string.format('%s  %d%%', container:getName(), pct))
    titulo:setColor(pct >= 200 and '#ff5a4a' or (pct > 100 and '#f2c14e' or '#9d9d9d'))
    titulo:setTooltip(tr('Carga: %d de %d.', math.floor(carga.peso / 100), math.floor(carga.cap / 100)) ..
        (pct > 100 and ('\n' .. tr('Velocidade: %d%%', carga.velocidade)) or ''))
end

-- Esconde o que o filtro nao quer e os espacos vazios que sobram na pagina.
local function aplicarFiltro(container)
    local painel = container.itemsPanel
    if not painel then
        return
    end
    local soFiltro = container:getId() == ID_INVENTARIO and (filtro ~= 'todos' or filtroTier > 0)
    local buscando = busca ~= ''
    local ultimo = -1
    for slot = 0, container:getCapacity() - 1 do
        if container:getItem(slot) then
            ultimo = slot
        end
    end
    for slot = 0, container:getCapacity() - 1 do
        local w = painel:getChildById('item' .. slot)
        if w then
            local item = container:getItem(slot)
            local mostrar
            if item then
                mostrar = (not soFiltro or ((filtro == 'todos' or (CategoriasItens[item:getId()] or 'outro') == filtro) and
                    (filtroTier == 0 or TiersItens[item:getId()] == filtroTier))) and
                    (not buscando or nomeParaBusca(item:getId()):find(busca, 1, true) ~= nil)
            else
                mostrar = not buscando and slot <= ultimo + FOLGA
            end
            w:setVisible(mostrar)
        end
    end
end

-- Busca por nome (campo do painel do inventario): vale para a mochila e para os itens de missao.
function definirBusca(texto)
    busca = normalizar(texto)
    for id in pairs(JANELAS) do
        local aberto = g_game.getContainer(id)
        if aberto then
            aplicarFiltro(aberto)
        end
    end
end

local function porFiltro(container)
    local painel = container.window:getChildById('pagePanel')
    if not painel then
        return
    end
    local paginas = container:getSize() > container:getCapacity()
    for _, id in ipairs({ 'prevPageButton', 'nextPageButton', 'pageLabel' }) do
        local w = painel:getChildById(id)
        if w then
            w:setVisible(paginas)
        end
    end
    if container:getId() ~= ID_INVENTARIO then
        return
    end
    local botaoOrdenar = painel:getChildById('ordenar')
    if botaoOrdenar then
        botaoOrdenar:setVisible(ordena)
    end
    if painel:getChildById('filtroTipo') then
        return
    end
    local function porCombo(id, largura, recuo, opcoes, atual, aoEscolher)
        local combo = g_ui.createWidget('ComboBox', painel)
        combo:setId(id)
        combo:setWidth(largura)
        combo:setHeight(18)
        combo:setFont('verdana-11px-antialised') -- "Ferramentas" cabe
        combo:setTextOffset({ x = -7, y = 1 })
        combo:breakAnchors()
        combo:addAnchor(AnchorTop, 'parent', AnchorTop)
        combo:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        combo:setMarginLeft(recuo)
        for _, o in ipairs(opcoes) do
            combo:addOption(o[2], o[1])
        end
        combo:setCurrentOptionByData(atual, true)
        combo.onOptionChange = function(_, _, dado)
            aoEscolher(dado)
            local aberto = g_game.getContainer(ID_INVENTARIO)
            if aberto then
                aplicarFiltro(aberto)
            end
        end
    end
    local tipos, tiers = {}, { { 0, tr('Tier') } }
    for i, f in ipairs(FILTROS) do
        tipos[i] = { f[1], tr(f[2]) }
    end
    for t = 1, MAX_TIER do
        tiers[#tiers + 1] = { t, 'T' .. t }
    end
    porCombo('filtroTipo', 94, -37, tipos, filtro, function(dado)
        filtro = dado
    end)
    porCombo('filtroTier', 46, 35, tiers, filtroTier, function(dado)
        filtroTier = dado
    end)
    local b = g_ui.createWidget('UIButton', painel)
    b:setId('ordenar')
    b:setSize({ width = 22, height = 18 })
    b:breakAnchors()
    b:addAnchor(AnchorTop, 'parent', AnchorTop)
    b:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    b:setMarginLeft(71)
    b:setImageSource('/modules/game_inventario/images/ordenar')
    b:setTooltip(tr('Ordenar o inventário'))
    b.onClick = function()
        local janela = janelaDe(ID_INVENTARIO)
        alturaAntes = janela and janela:getHeight()
        enviar('ordenar')
    end
    b:setVisible(ordena)
end

local function aoAbrir(container)
    if not nosso(container) or not container.window then
        return
    end
    -- o inventario nao tem conteiner acima; se uma bolsa ainda assim abrir no lugar dele, o botao de voltar aparece
    local up = container.window:getChildById('upButton')
    if up then
        up:setVisible(container:hasParent())
    end
    porFiltro(container)
    aplicarFiltro(container)
    pintarCarga()
    -- primeira abertura: mostra algumas linhas, em vez de uma so
    if container:getId() == ID_INVENTARIO and not ajustada then
        ajustada = true
        container.window:setHeight(math.max(container.window:getHeight(), 215))
    end
    if container:getId() == ID_INVENTARIO and alturaAntes then
        container.window:setHeight(alturaAntes)
        alturaAntes = nil
    end
    if not embutirJanela(container) then
        container.window:setVisible(mostrar[container:getId()])
    end
    atualizarBotao(container:getId())
end

-- Fechar pelo X da janela tambem vale como escolha. Na reabertura o container antigo fecha, mas ja existe um novo no lugar.
local function aoFechar(container)
    local id = container:getId()
    if not JANELAS[id] then
        return
    end
    addEvent(function()
        if g_game.isOnline() and not g_game.getContainer(id) then
            querer(id, false)
        end
        atualizarBotao(id)
    end)
end

local function aoMudar(container)
    if nosso(container) and container.window then
        porFiltro(container)
        aplicarFiltro(container)
    end
end

-- Carga do opcode 127 ({ peso, cap, velocidade }; peso e cap em centésimos) para a janela de atributos. nil antes da primeira.
function cargaRecebida()
    return carga
end

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'carga' then
        return
    end
    carga = { peso = tonumber(msg.peso) or 0, cap = tonumber(msg.cap) or 0, velocidade = tonumber(msg.velocidade) or 100 }
    pintarCarga()
    definirCargaDoPainel(carga)
    if modules.game_atributos and modules.game_atributos.cargaMudou then
        modules.game_atributos.cargaMudou()
    end
    mostrarMarcas(msg.poder == true, msg.visual == true)
    if modules.game_profissoes then
        modules.game_profissoes.definirDisponivel(msg.coleta == true)
    end
    if ordena ~= (msg.ordenar == true) then
        ordena = msg.ordenar == true
        local aberto = g_game.getContainer(ID_INVENTARIO)
        if aberto and aberto.window then
            porFiltro(aberto)
        end
    end
    local barra = modules.game_healthcircle and modules.game_healthcircle.StatusIconBar
    if barra then
        local cheia = carga.cap > 0 and carga.peso >= carga.cap
        barra.setSobrepeso(cheia and math.floor(100 * carga.peso / carga.cap) or nil, carga.velocidade)
    end
end

local function aoEntrar()
    carga = nil
    ajustada = false
    alturaAntes = nil
    scheduleEvent(function()
        enviar('pedir')
    end, 900)
end

function init()
    iniciarMarcas()
    abrirOriginal = g_game.open
    g_game.open = abrirSemTrocar
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    for id, j in pairs(JANELAS) do
        mostrar[id] = g_settings.getBoolean(j.opcao, true)
        botoes[id] = modules.client_topmenu.addRightGameToggleButton(j.botao, tr(j.dica), '/modules/game_hud/images/icones/' .. j.icone,
            function()
                -- no HUD o botao abre o painel do inventario (antes abria a janela antiga, escondida, e parecia nao abrir)
                if id == ID_INVENTARIO then
                    alternar()
                else
                    alternarMissao()
                end
            end)
    end
    connect(Container, { onOpen = aoAbrir, onClose = aoFechar, onSizeChange = aoMudar, onUpdateItem = aoMudar })
    connect(g_game, { onGameStart = aoEntrar })
    g_ui.importStyle('painel')
    iniciarPainel()
    Keybind.new('Windows', 'Mostrar/esconder inventário', { [CHAT_MODE.ON] = 'Ctrl+Shift+I', [CHAT_MODE.OFF] = 'I' }, '')
    Keybind.bind('Windows', 'Mostrar/esconder inventário', { { type = KEY_DOWN, callback = alternarCheio } })
    Keybind.new('Windows', 'Inventário compacto', { [CHAT_MODE.ON] = 'Ctrl+I', [CHAT_MODE.OFF] = 'Ctrl+I' }, '')
    Keybind.bind('Windows', 'Inventário compacto', { { type = KEY_DOWN, callback = alternarCompacto } })
    g_keyboard.bindKeyDown('Ctrl+Shift+M', alternarMissao)
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    if abrirOriginal then
        g_game.open = abrirOriginal
        abrirOriginal = nil
    end
    terminarPainel()
    disconnect(g_game, { onGameStart = aoEntrar })
    disconnect(Container, { onOpen = aoAbrir, onClose = aoFechar, onSizeChange = aoMudar, onUpdateItem = aoMudar })
    for id, botao in pairs(botoes) do
        botao:destroy()
        botoes[id] = nil
    end
    Keybind.delete('Windows', 'Mostrar/esconder inventário')
    Keybind.delete('Windows', 'Inventário compacto')
    g_keyboard.unbindKeyDown('Ctrl+Shift+M')
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    terminarIdentidade()
end
