-- Descricao do item ao passar o mouse (pedido do Robson em 02/12/2026), sem precisar do Olhar: a mesma informacao, pedida ao
-- servidor pelo Olhar (opcode 129 v1) e mostrada numa caixa ao lado do item. Se for equipamento, a peca equipada no mesmo espaco
-- aparece ao lado, para comparar. Nivel e classe que o personagem nao atende ficam em vermelho.
-- Vale para os itens do inventario, das bolsas e corpos abertos e dos espacos do corpo (posicao de recipiente, x = 65535).
-- Chamado por UIItem:onHoverChange (game_interface/widgets/uiitem.lua) e por aoReceber (olharitem.lua).

local ESPERA = 300        -- ms com o mouse no item antes de pedir (passar o mouse por cima rapido nao pede nada)
local VALIDADE = 15000    -- ms que a resposta do servidor fica guardada
local VERMELHO, BRANCO, OURO = '#ff5a4a', '#ffffff', '#f2c14e'
-- id da classe no cliente -> nome que o Olhar mostra (as quatro classes do jogo)
local CLASSES = { [1] = 'Guerreiro', [2] = 'Feiticeiro', [3] = 'Arqueiro', [4] = 'Guardião' }

local caixas = {}         -- item e equipado
local alvo, evento = nil, nil
local fila = {}           -- pedidos ao servidor que esperam resposta, em ordem: { chave, id, destino }
local guardadas = {}      -- [chave] = { msg, quando }

local function caixa(destino)
    if not caixas[destino] then
        caixas[destino] = g_ui.createWidget('OlharItemDica', rootWidget)
    end
    return caixas[destino]
end

local function chaveDe(item)
    local texto = item.getTooltip and item:getTooltip() or ''
    return string.format('%d:%d:%s', item:getId(), item:getCount(), tostring(texto))
end

local function esconder()
    alvo = nil
    if evento then
        removeEvent(evento)
        evento = nil
    end
    for _, c in pairs(caixas) do
        c:hide()
    end
end

-- Nivel ou classe que o personagem nao atende: vermelho.
local function naoAtende(rotulo, valor)
    local player = g_game.getLocalPlayer()
    if not player then
        return false
    end
    local r = rotulo:lower()
    if r == 'level' or r == 'nível' or r == 'nivel' then
        local n = tonumber(valor:match('%d+'))
        return n ~= nil and player:getLevel() < n
    end
    if r == 'classe' or r == 'class' then
        local minha = CLASSES[player:getVocation()]
        local v = valor:lower()
        return minha ~= nil and v ~= 'todas' and v ~= 'all' and not v:find(minha:lower(), 1, true)
    end
    return false
end

local function linha(conteudo, rotulo, valor, campo)
    local l = g_ui.createWidget(campo and 'OlharItemCampo' or 'OlharItemAtributo', conteudo)
    if campo then
        local cor = naoAtende(rotulo, valor) and VERMELHO or BRANCO
        local texto = valor ~= '' and string.format('{ %s, %s}', (valor:gsub('[{}]', '')), cor) or ''
        l:setColoredText(string.format('{%s =, %s}%s', rotulo, cor == VERMELHO and VERMELHO or OURO, texto))
    else
        l:setText(rotulo ~= '' and (rotulo .. ': ' .. valor) or valor)
    end
end

local function altura(c)
    local conteudo = c:getChildById('conteudo')
    local h = c:getPaddingTop() + 30 + 52 + c:getPaddingBottom()
    if conteudo:getChildCount() > 0 then
        h = h + 6 + conteudo:getHeight()
    end
    c:setHeight(h)
end

-- Poe as caixas ao lado do item: a do item encostada nele e a do equipado depois dela, para o lado com espaco.
local function posicionar()
    if not (alvo and not alvo:isDestroyed()) then
        return
    end
    local raiz = rootWidget
    local r = alvo:getRect()
    local paraEsquerda = r.x + r.width / 2 > raiz:getWidth() / 2
    local x = paraEsquerda and r.x - 8 or r.x + r.width + 8
    for _, destino in ipairs({ 'item', 'equipado' }) do
        local c = caixas[destino]
        if c and c:isVisible() then
            local cx = paraEsquerda and x - c:getWidth() or x
            local cy = math.max(4, math.min(r.y, raiz:getHeight() - c:getHeight() - 4))
            c:setPosition({ x = math.max(4, math.min(cx, raiz:getWidth() - c:getWidth() - 4)), y = cy })
            c:raise()
            x = paraEsquerda and cx - 6 or cx + c:getWidth() + 6
        end
    end
end

local function pintar(destino, msg)
    local c = caixa(destino)
    c:getChildById('titulo'):setText(destino == 'equipado' and tr('Equipado') or '')
    local qtd = tonumber(msg.qtd) or 1
    local item = c:getChildById('quadro'):getChildById('item')
    item:setItemId(tonumber(msg.id))
    marcarPeca(item, msg.peca)
    item:setItemCount(qtd)
    item:setShowCount(false)
    c:getChildById('nome'):setText(msg.nome or '')
    c:getChildById('qtd'):setText(qtd > 1 and tr('Quantidade: %d', qtd) or '')
    local conteudo = c:getChildById('conteudo')
    conteudo:destroyChildren()
    for _, a in ipairs(type(msg.atributos) == 'table' and msg.atributos or {}) do
        linha(conteudo, tostring(a[1] or ''), tostring(a[2] or ''), a[3] == true)
    end
    for _, l in ipairs(type(msg.linhas) == 'table' and msg.linhas or {}) do
        g_ui.createWidget('OlharItemLinha', conteudo):setText(l)
    end
    c:show()
    -- a altura do conteudo so existe depois do layout
    addEvent(function()
        if not c:isDestroyed() and c:isVisible() then
            altura(c)
            posicionar()
        end
    end)
    posicionar()
end

local function pedir(item, destino)
    local chave = chaveDe(item)
    local g = guardadas[chave]
    if g and g_clock.millis() - g.quando < VALIDADE then
        pintar(destino, g.msg)
        return
    end
    fila[#fila + 1] = { chave = chave, id = item:getId(), destino = destino }
    g_game.look(item)
end

local function mostrar(widget)
    evento = nil
    if alvo ~= widget or widget:isDestroyed() or not widget:isHovered() or g_ui.getDraggingWidget() then
        return
    end
    local item = widget:getItem()
    if not item then
        return
    end
    for _, c in pairs(caixas) do
        c:hide()
    end
    pedir(item, 'item')
    -- equipamento: a peca do mesmo espaco do corpo, se o item passado nao for ela mesma
    local inv = modules.game_inventario
    local slot = inv and inv.SlotsItens and inv.SlotsItens[item:getId()]
    local pos = item:getPosition()
    local player = g_game.getLocalPlayer()
    if slot and player and not (pos.x == 65535 and pos.y == slot) then
        local equipado = player:getInventoryItem(slot)
        if equipado then
            pedir(equipado, 'equipado')
        end
    end
end

-- UIItem:onHoverChange: mouse entrou ou saiu de um item.
function aoPassarMouse(widget, dentro)
    if not dentro then
        if widget == alvo then
            esconder()
        end
        return
    end
    if not g_game.isOnline() or widget:isVirtual() or g_ui.getDraggingWidget() then
        return
    end
    local item = widget:getItem()
    local pos = item and item:getPosition()
    if not pos or pos.x ~= 65535 then -- so inventario, bolsas, corpos e o corpo do personagem
        return
    end
    esconder()
    alvo = widget
    evento = scheduleEvent(function()
        mostrar(widget)
    end, ESPERA)
end

-- Resposta do Olhar (olharitem.lua): se e de um pedido da dica, mostra aqui e devolve true (a janela do Olhar nao abre).
function receberDica(msg)
    if #fila == 0 then
        return false
    end
    local p = table.remove(fila, 1)
    if tonumber(msg.id) ~= p.id then
        fila = {} -- desencontrou (o jogador olhou outra coisa): a janela do Olhar segue normal
        return false
    end
    guardadas[p.chave] = { msg = msg, quando = g_clock.millis() }
    if alvo and not alvo:isDestroyed() and alvo:isHovered() then
        pintar(p.destino, msg)
    end
    return true
end

function iniciarDica()
    g_ui.importStyle('dica')
    connect(g_game, { onGameEnd = esconder })
end

function terminarDica()
    disconnect(g_game, { onGameEnd = esconder })
    esconder()
    for d, c in pairs(caixas) do
        c:destroy()
        caixas[d] = nil
    end
    fila, guardadas = {}, {}
end
