-- Descricao do item ao passar o mouse (pedido do Robson em 02/12/2026), sem precisar do Olhar: a mesma informacao, pedida ao
-- servidor pelo Olhar (opcode 129 v1) e mostrada numa caixa ao lado do item. Se for equipamento, a peca equipada no mesmo espaco
-- aparece ao lado, para comparar. Nivel e classe que o personagem nao atende ficam em vermelho.
-- Vale para os itens do inventario, das bolsas e corpos abertos e dos espacos do corpo (posicao de recipiente, x = 65535).
-- Chamado por UIItem:onHoverChange (game_interface/widgets/uiitem.lua) e por aoReceber (olharitem.lua).

local ESPERA = 300        -- ms com o mouse no item antes de pedir (passar o mouse por cima rapido nao pede nada)
local VALIDADE = 15000    -- ms que a resposta do servidor fica guardada
local VERMELHO = '#ff5a4a'
-- Largura da caixa: a do dica.otui, alargada ate caber a linha de atributo mais comprida sem quebrar (pedido do Robson em
-- 07/12/2026: "Bonus de regeneracao de vida: +150%" quebrava em duas). Acima do maximo a linha volta a quebrar.
local LARGURA, LARGURA_MAX = 260, 460
-- Moldura pela qualidade da peca (pedidos do Robson em 07/12/2026, no jeito da dica do Albion): o servidor manda "qual" (0 Normal a
-- 4 Obra-prima) so para equipamento com qualidade; o resto fica com a moldura violeta. Os selos do tier e da quantidade sao do mesmo
-- metal. Imagens: tools/assets/desenhar_molduras_dica.py (mmo-jjk).
local IMAGENS = '/modules/game_olharitem/images/'
local function sufixo(qual)
    local q = tonumber(qual)
    if q and q >= 0 and q <= 4 then
        return 'q' .. math.floor(q)
    end
    return 'sem'
end
-- id da classe no cliente -> nome que o Olhar mostra (as quatro classes do jogo)
local CLASSES = { [1] = 'Guerreiro', [2] = 'Feiticeiro', [3] = 'Arqueiro', [4] = 'Guardião' }

local caixas = {}         -- item e equipado
local alvo, evento = nil, nil
local fila = {}           -- pedidos ao servidor que esperam resposta, em ordem: { chave, id, destino }
local guardadas = {}      -- [chave] = { msg, quando }
local textos = {}         -- texto do MESSAGE_LOOK de cada pedido da dica: nao vai ao log (game_textmessage)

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

-- Cria a linha (cores de pintarLinha, olharitem.lua) e devolve a largura que ela ocupa inteira, numa linha so (texto sem quebra mais a
-- margem da esquerda), e a secao da proxima linha.
local function linha(conteudo, rotulo, valor, campo, secao)
    local l = g_ui.createWidget(campo and 'OlharItemCampo' or 'OlharItemAtributo', conteudo)
    l:setTextWrap(false)
    secao = pintarLinha(l, rotulo, valor, campo, secao, campo and naoAtende(rotulo, valor) and VERMELHO or nil)
    local largura = l:getTextSize().width + l:getMarginLeft() + l:getMarginRight()
    l:setTextWrap(true)
    return largura, secao
end

local function altura(c)
    local conteudo = c:getChildById('conteudo')
    -- os encantamentos e os selos ficam na moldura (faixa de baixo e cantos): nao contam na altura
    local h = c:getPaddingTop() + 18 + 52 + c:getPaddingBottom()
    if conteudo:getChildCount() > 0 then
        h = h + 6 + conteudo:getHeight()
    end
    c:setHeight(h)
end

-- Espacos de encantamento na faixa de baixo da moldura, a esquerda (pedido do Robson em 07/12/2026): o servidor manda "enc": [atual, maximo] so
-- para o que aceita encantamento (peca e recurso do T4 em diante). Os cheios levam a cor do encantamento atual, a mesma do icone.
local function encantos(c, enc)
    local fila = c:getChildById('encantos')
    fila:destroyChildren()
    local atual, maximo = type(enc) == 'table' and tonumber(enc[1]), type(enc) == 'table' and tonumber(enc[2])
    if not maximo or maximo <= 0 then
        fila:hide()
        return
    end
    local v = modules.game_inventario and modules.game_inventario.VisualItens
    local cor = v and v.encantamentos and v.encantamentos[atual] and v.encantamentos[atual].cor or '#ffffff'
    for i = 1, maximo do
        local e = g_ui.createWidget('UIWidget', fila)
        e:setSize({ width = 16, height = 16 })
        e:setPhantom(true)
        if i <= (atual or 0) then
            e:setImageSource(IMAGENS .. 'encanto_cheio')
            e:setImageColor(cor)
        else
            e:setImageSource(IMAGENS .. 'encanto_vazio')
        end
    end
    fila:setWidth(maximo * 19)
    fila:show()
end

-- Janela onde o item esta (painel do inventario, painel lateral ou janela solta): as caixas ficam fora dela, para nao cobrir
-- os outros itens.
local function janelaDe(widget)
    local w = widget
    local raiz = modules.game_interface.getRootPanel()
    while w:getParent() and w:getParent() ~= rootWidget and w:getParent() ~= raiz do
        w = w:getParent()
    end
    return w
end

-- Poe as caixas ao lado da janela do item, na altura dele: a do item primeiro e a do equipado depois, para o lado com espaco.
local function posicionar()
    if not (alvo and not alvo:isDestroyed()) then
        return
    end
    local raiz = rootWidget
    local r = alvo:getRect()
    local jr = janelaDe(alvo):getRect()
    local paraEsquerda = r.x + r.width / 2 > raiz:getWidth() / 2
    local x = paraEsquerda and jr.x - 6 or jr.x + jr.width + 6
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

-- Selo redondo de um canto: texto por cima do disco; vazio esconde.
local function selo(c, id, suf, texto)
    local s = c:getChildById(id)
    if not texto or texto == '' then
        s:hide()
        return
    end
    s:setImageSource(IMAGENS .. 'selo_' .. suf)
    s:getChildById('texto'):setText(texto)
    s:show()
end

-- Numeral do tier (I a VIII), da linha "Tier" dos atributos ("T4 Ressonancia").
local function numeralTier(atributos)
    local v = modules.game_inventario and modules.game_inventario.VisualItens
    for _, a in ipairs(type(atributos) == 'table' and atributos or {}) do
        if a[3] == true and tostring(a[1]):lower() == 'tier' then
            local t = tonumber(tostring(a[2]):match('^T(%d+)'))
            local def = t and v and v.tiers and v.tiers[t]
            return def and def.numeral or (t and tostring(t))
        end
    end
    return nil
end

local function pintar(destino, msg)
    local c = caixa(destino)
    local suf = sufixo(msg.qual)
    c:setImageSource(IMAGENS .. 'moldura_' .. suf)
    encantos(c, msg.enc)
    c:getChildById('titulo'):setText(destino == 'equipado' and tr('Equipado') or '')
    local qtd = tonumber(msg.qtd) or 1
    local item = c:getChildById('quadro'):getChildById('item')
    item:setItemId(tonumber(msg.id))
    marcarPeca(item, msg.peca)
    item:setItemCount(qtd)
    item:setShowCount(false)
    c:getChildById('nome'):setText(msg.nome or '')
    selo(c, 'selo_tier', suf, numeralTier(msg.atributos))
    selo(c, 'selo_qtd', suf, qtd > 1 and tostring(qtd) or nil)
    local conteudo = c:getChildById('conteudo')
    -- a altura das linhas so sai depois do layout: a caixa acompanha o conteudo (como a janela do Olhar)
    conteudo.onGeometryChange = function()
        if not c:isDestroyed() and c:isVisible() then
            altura(c)
            posicionar()
        end
    end
    conteudo:destroyChildren()
    local maior, secao = 0, nil
    for _, a in ipairs(type(msg.atributos) == 'table' and msg.atributos or {}) do
        local largura
        largura, secao = linha(conteudo, tostring(a[1] or ''), tostring(a[2] or ''), a[3] == true, secao)
        maior = math.max(maior, largura)
    end
    -- a caixa alarga ate a linha de atributo mais comprida caber inteira (as linhas de descricao continuam quebrando)
    c:setWidth(math.min(LARGURA_MAX, math.max(LARGURA, maior + c:getPaddingLeft() + c:getPaddingRight() + 6)))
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

-- game_textmessage: o texto deste Olhar veio de um pedido da dica? Entao some (vale uma vez).
function textoDaDica(texto)
    for i, t in ipairs(textos) do
        if t == texto then
            table.remove(textos, i)
            return true
        end
    end
    return false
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
    if msg.texto then
        textos[#textos + 1] = msg.texto
        while #textos > 8 do
            table.remove(textos, 1)
        end
    end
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
    fila, guardadas, textos = {}, {}, {}
end
