-- Marcas das pecas no icone. Dois jeitos: a identidade visual (identidade.lua), quando o servidor liga a chave identidade_visual, e as
-- marcas de antes, daqui, quando so o poder do item vale. Marcas de antes: tier e encantamento em numero (4 ou 4.2), qualidade em simbolo, refino (+3) e raridade em pontos.
-- A forma e o numero dizem tudo; a cor so reforca. O tier sai do id (TiersItens, categorias.lua); o resto, do texto que o servidor
-- manda junto com cada item (recurso 117 do cliente, item:getTooltip(); docs/protocolo.md do mmo-jjk): letra e numero, so o que for
-- diferente do comum. e = encantamento, q = qualidade, r = raridade (1 = incomum), f = refino, d = durabilidade da ferramenta em %.
-- O encantamento do recurso sai do id (EncItens, categorias.lua): cada um e um item, para empilhar.
-- Quem chama: widgets/uiitem.lua, a cada troca de item. O servidor liga e desliga pelo opcode 127: "visual" (identidade) e "poder" (marcas).

local OPCAO, OPCAO_ANTES = 'pecas_identidade', 'pecas_marcas'
local COR_ENCANTAMENTO = { [0] = '#f2ead6', '#8fe08a', '#7fb6ff', '#d79bff', '#ffcf5a' }
local IMAGENS = '/modules/game_inventario/images/'
local COMPLETA, MARCAS = 'completa', 'marcas'
local modo = '' -- '' (nada), MARCAS ou COMPLETA

-- 'e2q3' -> { e = 2, q = 3 }
function lerPeca(texto)
    local peca = {}
    for letra, numero in (texto or ''):gmatch('(%l)(%d+)') do
        peca[letra] = tonumber(numero)
    end
    return peca
end

-- Texto da peca que o widget mostra: o que veio com o item ou, numa janela (Olhar, comparar), o que a janela recebeu.
local function textoDe(widget)
    if widget.pecaTexto then
        return widget.pecaTexto
    end
    local item = widget:getItem()
    return item and item:getTooltip() or ''
end

local function esconder(widget)
    if widget.marcas and not widget.marcas:isDestroyed() then
        widget.marcas:setVisible(false)
    end
end

local function porImagem(widget, nome, n, largura)
    widget:setVisible(n > 0)
    if n > 0 then
        widget:setImageSource(IMAGENS .. nome .. '_' .. n)
        widget:setWidth(largura)
    end
end

function marcar(widget)
    if modo == COMPLETA then
        esconder(widget)
        return porIdentidade(widget, lerPeca(textoDe(widget)))
    end
    tirarIdentidade(widget)
    local id = widget:getItemId()
    local tier = modo == MARCAS and TiersItens[id]
    if not tier then
        return esconder(widget)
    end
    local m = widget.marcas
    if not m or m:isDestroyed() then
        m = g_ui.createWidget('MarcasPeca', widget)
        widget.marcas = m
    end
    local peca = lerPeca(textoDe(widget))
    local enc, qual, rar, ref = peca.e or EncItens[id] or 0, math.min(4, peca.q or 0), math.min(4, peca.r or 0), peca.f or 0
    local t = m:getChildById('tier')
    t:setText(enc > 0 and (tier .. '.' .. enc) or tostring(tier))
    t:setColor(COR_ENCANTAMENTO[enc] or COR_ENCANTAMENTO[0])
    local f = m:getChildById('refino')
    f:setVisible(ref > 0)
    f:setText(ref > 0 and ('+' .. ref) or '')
    porImagem(m:getChildById('qualidade'), 'qualidade', qual, 12)
    porImagem(m:getChildById('raridade'), 'raridade', rar, rar * 5 + 1)
    -- ferramenta gasta: trilho embaixo do icone
    local trilho = m:getChildById('durabilidade')
    trilho:setVisible(peca.d ~= nil)
    if peca.d then
        local cheio = trilho:getChildById('cheio')
        cheio:setWidth(math.max(peca.d > 0 and 1 or 0, math.floor(trilho:getWidth() * peca.d / 100)))
        cheio:setBackgroundColor(peca.d > 30 and '#7fd18a' or (peca.d > 10 and '#f2c14e' or '#ff6a55'))
        trilho:setBorderColor(peca.d > 0 and '#00000000' or '#ff6a55')
    end
    m:setVisible(true)
end

-- Peca de uma janela (Olhar, comparar): o item e so o id, e o texto vem do servidor.
function marcarJanela(widget, texto)
    widget.pecaTexto = texto or ''
    marcar(widget)
end

-- Dica do mouse: o mesmo das marcas, por extenso. '' para o que nao e equipamento.
function dica(item)
    if modo == COMPLETA then
        return item and dicaCompleta(item:getId(), lerPeca(item:getTooltip())) or ''
    end
    local tier = modo == MARCAS and item and TiersItens[item:getId()]
    if not tier then
        return ''
    end
    local peca, partes = lerPeca(item:getTooltip()), { string.format('T%d %s', tier, NomesPecas.tier[tier]) }
    peca.e = peca.e or EncItens[item:getId()]
    for _, letra in ipairs({ 'e', 'q', 'r' }) do
        partes[#partes + 1] = NomesPecas[letra][peca[letra] or 0]
    end
    if peca.d then
        partes[#partes + 1] = peca.d > 0 and tr('Durabilidade: %d%%', peca.d) or tr('Quebrada: peça o conserto a um armeiro')
    end
    if peca.f then
        partes[#partes + 1] = '+' .. peca.f
    end
    return table.concat(partes, '\n')
end

local function remarcar(widget)
    if widget:getClassName() == 'UIItem' then
        marcar(widget)
    end
    for _, filho in ipairs(widget:getChildren()) do
        remarcar(filho)
    end
end

function identidadeLigada()
    return modo == COMPLETA
end

-- O servidor diz o que vale. A escolha fica guardada: na proxima entrada os icones ja nascem certos.
function mostrarMarcas(poder, visual)
    local novo = visual and COMPLETA or (poder and MARCAS or '')
    if novo ~= modo then
        modo = novo
        g_settings.set(OPCAO, novo == '' and 'nada' or novo)
        remarcar(rootWidget)
    end
end

function iniciarMarcas()
    g_ui.importStyle('marcas')
    iniciarIdentidade()
    local guardado = g_settings.getString(OPCAO, '')
    if guardado == '' then
        guardado = g_settings.getBoolean(OPCAO_ANTES, false) and MARCAS or ''
    end
    modo = guardado == 'nada' and '' or guardado
end
