-- Descricao do item ao passar o mouse (pedido do Robson em 02/12/2026), sem precisar do Olhar: a mesma informacao, pedida ao
-- servidor pelo Olhar (opcode 129 v1) e mostrada numa caixa ao lado do item. Se for equipamento, a peca equipada no mesmo espaco
-- aparece ao lado, para comparar. Nivel e classe que o personagem nao atende ficam em vermelho.
-- Vale para os itens do inventario, das bolsas e corpos abertos e dos espacos do corpo (posicao de recipiente, x = 65535), e para os
-- do Cofre da cidade (game_cofre: widget.cofreOlhar pede pelo opcode 145).
-- Chamado por UIItem:onHoverChange (game_interface/widgets/uiitem.lua) e por aoReceber (olharitem.lua).

local ESPERA = 300        -- ms com o mouse no item antes de pedir (passar o mouse por cima rapido nao pede nada)
local VALIDADE = 15000    -- ms que a resposta do servidor fica guardada
local VERMELHO = '#ff5a4a'
-- Largura da caixa: a do dica.otui, alargada ate caber a linha de atributo mais comprida sem quebrar (pedido do Robson em
-- 07/12/2026: "Bonus de regeneracao de vida: +150%" quebrava em duas) e ate o cabecalho e a tabela caberem. Acima do maximo a linha
-- volta a quebrar.
local LARGURA, LARGURA_MAX = 300, 520
-- Moldura pela qualidade da peca (pedidos do Robson em 07/12/2026, no jeito da dica do Albion): o servidor manda "qual" (0 Normal a
-- 4 Obra-prima) so para equipamento com qualidade; o resto fica com a moldura violeta. O selo da quantidade e do mesmo metal (o tier ja
-- aparece no icone). Imagens: tools/assets/desenhar_molduras_dica.py (mmo-jjk).
-- Depois, ainda no jeito do Albion: o tier num circulo no canto de cima (o icone fica sem numeral, para nao repetir), a quantidade sempre
-- no selo, um cabecalho fixo com os campos curtos e os atributos numa tabela de linhas alternadas.
local IMAGENS = '/modules/game_olharitem/images/'
local function sufixo(qual)
    local q = tonumber(qual)
    if q and q >= 0 and q <= 4 then
        return 'q' .. math.floor(q)
    end
    return 'sem'
end
-- id da classe no cliente -> nome que o Olhar mostra (as quatro classes do jogo)
local CLASSES = { [1] = 'Guerreiro', [2] = 'Feiticeiro', [3] = 'Arqueiro', [4] = 'Clérigo' }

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
    local quadro, sub = c:getChildById('quadro'), c:getChildById('subtitulo')
    local cab, conteudo = c:getChildById('cabecalho'), c:getChildById('conteudo')
    -- nome comprido e subtitulo podem descer abaixo do icone: o cabecalho comeca depois do que for mais baixo
    local folga = math.max(8, sub:getY() + sub:getHeight() - (quadro:getY() + quadro:getHeight()) + 6)
    if cab:getMarginTop() ~= folga then
        cab:setMarginTop(folga)
    end
    -- os encantamentos e os selos ficam na moldura (faixa de baixo e cantos): nao contam na altura
    local h = c:getPaddingTop() + 18 + 56 + folga + cab:getHeight() + c:getPaddingBottom()
    if conteudo:getChildCount() > 0 then
        h = h + 6 + 1 + 4 + conteudo:getHeight()
    end
    c:setHeight(h)
end

-- Partes da descricao pela chave da linha (4o elemento, mmo-jjk lib/core/olhar_item.lua, OlharItem.ordenar). O tier vai no circulo e o tipo
-- embaixo do nome; o cabecalho tem duas colunas (os campos de ESQUERDA e os de DIREITA, lado a lado, e os de LARGO numa linha so, no fim).
local ESQUERDA = { 'qualidade', 'pi', 'encantamento', 'raridade', 'refino', 'cadeia', 'profissao', 'durabilidade' }
local DIREITA = { 'nivel', 'classe', 'peso' }
local LARGO = { 'fabricante' }
local NO_CABECALHO = {}
for _, lista in ipairs({ ESQUERDA, DIREITA, LARGO, { 'tier', 'tipo' } }) do
    for _, k in ipairs(lista) do
        NO_CABECALHO[k] = true
    end
end
local COR_ROTULO = '#9fa6c0'
local ESPACO_COLUNA = 18 -- entre a coluna da esquerda e a da direita (cabecalho e tabela)
local TEXTO_LIVRE = { descricao = true, magias = true }
local ZEBRA = { '#ffffff14', '#00000000' }

local function semChaves(s)
    return (tostring(s or ''):gsub('[{}]', ''))
end

-- "Qualidade: Boa" com o rotulo apagado e o valor na cor do campo (vermelho se o personagem nao atende).
local function textoCampo(l, rotulo, valor)
    local cor = naoAtende(rotulo, valor) and VERMELHO or corDoCampo(rotulo, valor)
    l:setColoredText(string.format('{%s:, %s}{ %s, %s}', semChaves(rotulo), COR_ROTULO, semChaves(valor), cor))
    return l:getTextSize().width
end

-- Cabecalho: devolve a largura que ele precisa.
local function cabecalho(c, campos)
    local cab = c:getChildById('cabecalho')
    cab:destroyChildren()
    local esq, dir, largos = {}, {}, {}
    for _, lista in ipairs({ { ESQUERDA, esq }, { DIREITA, dir }, { LARGO, largos } }) do
        for _, k in ipairs(lista[1]) do
            if campos[k] then
                table.insert(lista[2], campos[k])
            end
        end
    end
    -- mede numa linha de teste para saber a largura das colunas
    local medir = g_ui.createWidget('OlharItemCabLinha', cab)
    local function largura(f)
        return textoCampo(medir:getChildById('a'), f[1], f[2])
    end
    local le, ld = 0, 0
    for _, f in ipairs(esq) do
        le = math.max(le, largura(f))
    end
    for _, f in ipairs(dir) do
        ld = math.max(ld, largura(f))
    end
    local precisa = (le > 0 and ld > 0) and (le + ESPACO_COLUNA + ld) or math.max(le, ld)
    for _, f in ipairs(largos) do
        precisa = math.max(precisa, largura(f))
    end
    medir:destroy()
    local maximo = LARGURA_MAX - c:getPaddingLeft() - c:getPaddingRight()
    if precisa > maximo and le > 0 and ld > 0 then -- nao cabe lado a lado: a direita desce para linhas so dela
        for _, f in ipairs(dir) do
            table.insert(largos, 1, f)
        end
        dir, precisa = {}, math.min(maximo, math.max(le, ld))
    end
    for i = 1, math.max(#esq, #dir) do
        local linha = g_ui.createWidget('OlharItemCabLinha', cab)
        local a, b = linha:getChildById('a'), linha:getChildById('b')
        if esq[i] then
            textoCampo(a, esq[i][1], esq[i][2])
        end
        if dir[i] then
            textoCampo(b, dir[i][1], dir[i][2])
            b:setMarginLeft(#esq > 0 and le + ESPACO_COLUNA or 0)
        end
    end
    for _, f in ipairs(largos) do
        textoCampo(g_ui.createWidget('OlharItemCabLinha', cab):getChildById('a'), f[1], f[2])
    end
    return precisa
end

-- Valor de atributo: verde o que soma, vermelho o que tira.
local function corDoAtributo(valor)
    local C = CORES_OLHAR
    return (valor:find('^%+') and C.positivo) or (valor:find('^%-%d') and C.negativo) or C.numero
end

-- Tabela dos atributos (rotulo | valor, linhas alternadas). Devolve a largura que ela precisa.
local function tabela(conteudo, titulo, linhas)
    if titulo ~= '' then
        g_ui.createWidget('OlharItemSecao', conteudo):setText(semChaves(titulo))
    end
    local criadas, lr, lv = {}, 0, 0
    for i, a in ipairs(linhas) do
        local l = g_ui.createWidget('OlharItemTabLinha', conteudo)
        l:setBackgroundColor(ZEBRA[(i - 1) % 2 + 1])
        local r, v = l:getChildById('rotulo'), l:getChildById('valor')
        local rotulo, valor = semChaves(a[1]), semChaves(a[2])
        if rotulo == '' then -- efeito sem numero ("Invisibilidade"): ocupa a linha toda
            r:setText(valor)
            v:setText('')
            lr = math.max(lr, r:getTextSize().width)
        else
            r:setText(rotulo)
            v:setText(valor)
            v:setColor(corDoAtributo(valor))
            criadas[#criadas + 1] = l
            lr = math.max(lr, r:getTextSize().width)
            lv = math.max(lv, v:getTextSize().width)
        end
    end
    -- os valores numa coluna so, logo depois do rotulo mais comprido
    for _, l in ipairs(criadas) do
        l:getChildById('valor'):setMarginLeft(6 + lr + ESPACO_COLUNA)
    end
    return 6 + lr + ESPACO_COLUNA + lv + 6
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

local function pintar(destino, msg)
    local c = caixa(destino)
    local suf = sufixo(msg.qual)
    c:setImageSource(IMAGENS .. 'moldura_' .. suf)
    encantos(c, msg.enc)
    c:getChildById('titulo'):setText(destino == 'equipado' and tr('Equipado') or '')
    local qtd = tonumber(msg.qtd) or 1
    local id = tonumber(msg.id)
    local item = c:getChildById('quadro'):getChildById('item')
    item:setItemId(id)
    marcarPeca(item, msg.peca)
    item:setItemCount(qtd)
    item:setShowCount(false)
    c:getChildById('nome'):setText(msg.nome or '')
    selo(c, 'selo_qtd', suf, tostring(qtd))

    -- separa as linhas: campos do cabecalho, tabela dos atributos e o resto (campos longos, materiais, usos)
    local linhas = type(msg.atributos) == 'table' and msg.atributos or {}
    local campos, atributos, corpo, tituloAtributos = {}, {}, {}, ''
    for _, a in ipairs(linhas) do
        local rotulo, valor, campo, chave = tostring(a[1] or ''), tostring(a[2] or ''), a[3] == true, tostring(a[4] or '')
        if campo and NO_CABECALHO[chave] then
            campos[chave] = { rotulo, valor }
        elseif chave == 'atributos' then
            tituloAtributos = rotulo
        elseif chave == 'atributo' then
            atributos[#atributos + 1] = { rotulo, valor }
        else
            corpo[#corpo + 1] = { rotulo, valor, campo, chave }
        end
    end

    -- circulo do tier (do icone do inventario ou, sem ele, do campo "T3 ...") e o subtitulo: nome do tier e tipo
    local inv = modules.game_inventario
    local V = inv and inv.VisualItens
    local t = inv and inv.TiersItens and inv.TiersItens[id] or tonumber((campos.tier and campos.tier[2] or ''):match('^T(%d+)'))
    local dados = t and V and V.tiers and V.tiers[t]
    local circulo = c:getChildById('tier')
    if dados then
        circulo:getChildById('disco'):setImageColor(dados.fundo)
        circulo:getChildById('aro'):setImageSource(IMAGENS .. 'tier_' .. suf)
        local numeral = circulo:getChildById('numeral')
        numeral:setText(dados.numeral)
        numeral:setColor(dados.tinta == 'escuro' and '#1c1c28' or '#ffffff')
        circulo:show()
    else
        circulo:hide()
    end
    local partes = {}
    if campos.tier then
        local nomeTier = semChaves(campos.tier[2]):gsub('^T%d+%s*', '')
        partes[#partes + 1] = string.format('{%s, %s}', nomeTier, corDoCampo(campos.tier[1], campos.tier[2]))
    end
    if campos.tipo then
        partes[#partes + 1] = string.format('{%s%s, #9fa6b2}', #partes > 0 and ' - ' or '', semChaves(campos.tipo[2]))
    end
    local sub = c:getChildById('subtitulo')
    if #partes > 0 then
        sub:setColoredText(table.concat(partes))
    else
        sub:setText('')
    end

    local largura = cabecalho(c, campos)
    local conteudo = c:getChildById('conteudo')
    -- a altura das linhas so sai depois do layout: a caixa acompanha o conteudo (como a janela do Olhar)
    conteudo.onGeometryChange = function()
        if not c:isDestroyed() and c:isVisible() then
            altura(c)
            posicionar()
        end
    end
    conteudo:destroyChildren()
    if #atributos > 0 then
        largura = math.max(largura, tabela(conteudo, tituloAtributos, atributos))
    end
    local secao
    for _, a in ipairs(corpo) do
        local l
        l, secao = linha(conteudo, a[1], a[2], a[3], secao)
        -- textos livres (descricao, magias liberadas) quebram linha dentro da caixa: nao alargam a dica
        if not TEXTO_LIVRE[a[4]] then
            largura = math.max(largura, l)
        end
    end
    for _, l in ipairs(type(msg.linhas) == 'table' and msg.linhas or {}) do
        g_ui.createWidget('OlharItemLinha', conteudo):setText(l)
    end
    c:getChildById('separador'):setVisible(conteudo:getChildCount() > 0)
    -- a caixa alarga ate o cabecalho, a tabela e as linhas de campo caberem inteiros (a descricao continua quebrando)
    c:setWidth(math.min(LARGURA_MAX, math.max(LARGURA, largura + c:getPaddingLeft() + c:getPaddingRight() + 6)))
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

-- pedirAoServidor: no lugar do Olhar do motor (o item do Cofre da cidade nao tem posicao: game_cofre pede pelo opcode 145, e a
-- resposta vem pelo mesmo Olhar, opcode 129).
local function pedir(item, destino, pedirAoServidor)
    local chave = chaveDe(item)
    local g = guardadas[chave]
    if g and g_clock.millis() - g.quando < VALIDADE then
        pintar(destino, g.msg)
        return
    end
    fila[#fila + 1] = { chave = chave, id = item:getId(), destino = destino }
    if pedirAoServidor then
        pedirAoServidor()
    else
        g_game.look(item)
    end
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
    pedir(item, 'item', widget.cofreOlhar)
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
    if not g_game.isOnline() or (widget:isVirtual() and not widget.cofreOlhar) or g_ui.getDraggingWidget() then
        return
    end
    local item = widget:getItem()
    local pos = item and item:getPosition()
    if not widget.cofreOlhar and (not pos or pos.x ~= 65535) then -- so inventario, bolsas, corpos, o corpo e o Cofre da cidade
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
