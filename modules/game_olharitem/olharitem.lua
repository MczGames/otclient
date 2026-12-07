-- Olhar um item que da para pegar abre esta janela com a descricao. Quem monta os textos e o servidor
-- (datapack lib/core/olhar_item.lua, opcode estendido 129 v1, docs/protocolo.md do mmo-jjk).
-- A janela nao pega o foco, para nao parar o personagem. Fecha no X ou com Esc.
local OPCODE = 129
local janela = nil
local textosOlhados = {} -- textos do MESSAGE_LOOK que vem logo depois: ficam so no log (game_textmessage); a dica pede varios

function fechar()
    if janela then
        janela:hide()
    end
end

-- O texto do proximo MESSAGE_LOOK ja esta numa janela nossa (descricao ou comparacao).
function guardarTexto(texto)
    if texto then
        textosOlhados[#textosOlhados + 1] = texto
        while #textosOlhados > 8 do
            table.remove(textosOlhados, 1)
        end
    end
end

-- Marcas de tier, encantamento, qualidade, refino e raridade no icone da janela (game_inventario).
function marcarPeca(widget, peca)
    if modules.game_inventario and modules.game_inventario.marcarJanela then
        modules.game_inventario.marcarJanela(widget, tostring(peca or ''))
    end
end

-- Cores das linhas da descricao (pedido do Robson em 07/12/2026, para facilitar a leitura), na janela do Olhar e na dica do mouse.
-- O servidor manda os rotulos ja traduzidos (pt ou en): a cor sai do rotulo e da secao em que a linha esta (as linhas sem campo, recuadas,
-- seguem o ultimo campo: Atributos, Materiais ou Usado para fazer).
CORES_OLHAR = {
    rotulo = '#f2c14e',     -- "Rotulo ="
    valor = '#ffffff',
    atributo = '#b9bdcc',   -- rotulo do atributo ("Ataque:")
    numero = '#ffffff',
    positivo = '#7ddc6f',   -- "+87", "+5%"
    negativo = '#ff7a6a',
    quantidade = '#f2c14e', -- "16x" dos materiais
    material = '#e6c99a',
    uso = '#9fd4ff',
    mais = '#9fa6b2',       -- "e mais N itens"
    ouro = '#fff0a8',       -- mais claro que o dourado dos rotulos
    fabricante = '#8fe0c8',
    descricao = '#d9cfa8',
    peso = '#aeb3c2',
}
local SECOES = { ['Atributos'] = 'atributos', ['Attributes'] = 'atributos', ['Materiais'] = 'materiais', ['Materials'] = 'materiais',
    ['Usado para fazer'] = 'usos', ['Used to make'] = 'usos' }
local VALORES = { ['Valor estimado no mercado'] = 'ouro', ['Estimated market value'] = 'ouro', ['Fabricado por'] = 'fabricante',
    ['Crafted by'] = 'fabricante', ['Descri\231\227o'] = 'descricao', ['Description'] = 'descricao', ['Peso'] = 'peso', ['Weight'] = 'peso',
    ['Materiais'] = 'material', ['Materials'] = 'material' }

-- "#8a6a45" -> mais claro (t de 0 a 1), para ler no fundo escuro da caixa
local function clarear(cor, t)
    local r, g, b = cor:match('#(%x%x)(%x%x)(%x%x)')
    if not r then
        return cor
    end
    local function c(x)
        x = tonumber(x, 16)
        return math.floor(x + (255 - x) * t + 0.5)
    end
    return string.format('#%02x%02x%02x', c(r), c(g), c(b))
end

-- Tier, qualidade, encantamento, raridade e refino: a cor do icone (game_inventario/visual.lua, gerado de data/visual_itens.json).
local function corDoNivel(rotulo, valor)
    local v = modules.game_inventario and modules.game_inventario.VisualItens
    if not v then
        return nil
    end
    local r = rotulo:lower()
    local lista = (r == 'qualidade' or r == 'quality') and v.qualidades or ((r == 'encantamento' or r == 'enchantment') and v.encantamentos)
        or ((r == 'raridade' or r == 'rarity') and v.raridades) or nil
    if lista then
        for _, n in pairs(lista) do
            if valor:sub(1, #n.nome) == n.nome then
                return clarear(n.cor, 0.25)
            end
        end
        return nil
    end
    if (r == 'refino' or r == 'refinement') and v.refino then
        return v.refino
    end
    if r == 'tier' and v.tiers then
        local t = v.tiers[tonumber(valor:match('^T(%d+)') or 0)]
        return t and clarear(t.fundo, 0.35) or nil
    end
    return nil
end

local function semChaves(s)
    return (tostring(s or ''):gsub('[{}]', ''))
end

-- Cor do valor de um campo ("Qualidade", "Valor estimado no mercado"...), a mesma na janela e no cabecalho da dica.
function corDoCampo(rotulo, valor)
    rotulo, valor = semChaves(rotulo), semChaves(valor)
    return (VALORES[rotulo] and CORES_OLHAR[VALORES[rotulo]]) or corDoNivel(rotulo, valor) or CORES_OLHAR.valor
end

-- Escreve a linha com cores. campo: "Rotulo = valor"; sem campo e um atributo recuado. secao: a do ultimo campo. cor: forca a cor do
-- campo inteiro (o vermelho do nivel ou da classe que o personagem nao atende). Devolve a secao da proxima linha.
function pintarLinha(l, rotulo, valor, campo, secao, cor)
    local C = CORES_OLHAR
    rotulo, valor = semChaves(rotulo), semChaves(valor)
    if campo then
        local corValor = cor or corDoCampo(rotulo, valor)
        local texto = valor ~= '' and string.format('{ %s, %s}', valor, corValor) or ''
        l:setColoredText(string.format('{%s =, %s}%s', rotulo, cor or C.rotulo, texto))
        return SECOES[rotulo]
    end
    if valor == '' then
        l:setColoredText(string.format('{%s, %s}', rotulo ~= '' and rotulo or ' ', C.atributo))
    elseif secao == 'materiais' then
        local qtd, nome = valor:match('^(%d+x) (.+)$')
        if qtd then
            l:setColoredText(string.format('{%s, %s}{ %s, %s}', qtd, C.quantidade, nome, C.material))
        else
            l:setColoredText(string.format('{%s, %s}', valor, C.material))
        end
    elseif secao == 'usos' then
        local mais = valor:find('^e mais ') or valor:find('^and ')
        l:setColoredText(string.format('{%s, %s}', valor, mais and C.mais or C.uso))
    else
        local corValor = (valor:find('^%+') and C.positivo) or (valor:find('^%-%d') and C.negativo) or C.numero
        if rotulo ~= '' then
            l:setColoredText(string.format('{%s:, %s}{ %s, %s}', rotulo, C.atributo, valor, corValor))
        else
            l:setColoredText(string.format('{%s, %s}', valor, corValor))
        end
    end
    return secao
end

-- game_textmessage pergunta se este texto ja esta na janela (vale uma vez).
function jaMostrado(texto)
    for i, t in ipairs(textosOlhados) do
        if t == texto then
            table.remove(textosOlhados, i)
            return true
        end
    end
    return false
end

local function ajustarAltura()
    if not janela then
        return
    end
    local conteudo = janela:getChildById('conteudo')
    local altura = janela:getPaddingTop() + 72 + janela:getPaddingBottom()
    if conteudo:getChildCount() > 0 then
        altura = altura + 10 + conteudo:getHeight()
    end
    if janela:getChildById('comparar'):isExplicitlyVisible() then
        altura = altura + 32
    end
    if janela:getHeight() ~= altura then
        janela:setHeight(altura)
    end
    janela:bindRectToParent()
end

-- campo: Level, Classe, Atributos, Peso e Descricao ("Rotulo = valor"). Sem campo e um atributo, recuado.
local function porLinha(conteudo, rotulo, valor, campo, secao)
    local l = g_ui.createWidget(campo and 'OlharItemCampo' or 'OlharItemAtributo', conteudo)
    return pintarLinha(l, rotulo, valor, campo, secao)
end

local function pertoDoMouse()
    local pai, mouse = janela:getParent(), g_window.getMousePosition()
    local x = mouse.x + 24
    if x + janela:getWidth() > pai:getX() + pai:getWidth() then
        x = mouse.x - 24 - janela:getWidth()
    end
    janela:setPosition({ x = x, y = mouse.y - 40 })
end

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'item' or not tonumber(msg.id) or not janela then
        return
    end
    if receberDica(msg) then -- pedido da descricao ao passar o mouse (dica.lua): nem a janela abre nem o texto vai ao log
        return
    end
    guardarTexto(msg.texto)
    janela:getChildById('comparar'):setVisible(msg.comparar == true)
    local qtd = tonumber(msg.qtd) or 1
    janela:setText(tr('Descrição do item'))
    local item = janela:getChildById('quadro'):getChildById('item')
    item:setItemId(tonumber(msg.id))
    marcarPeca(item, msg.peca)
    item:setItemCount(qtd)
    item:setShowCount(false)
    janela:getChildById('nome'):setText(msg.nome or '')
    local q = janela:getChildById('qtd')
    q:setText(qtd > 1 and tr('Quantidade: %d', qtd) or '')

    local conteudo = janela:getChildById('conteudo')
    conteudo:destroyChildren()
    local estavaAberta = janela:isVisible()
    janela:show()
    janela:raise()
    local secao
    for _, a in ipairs(type(msg.atributos) == 'table' and msg.atributos or {}) do
        secao = porLinha(conteudo, tostring(a[1] or ''), tostring(a[2] or ''), a[3] == true, secao)
    end
    for _, linha in ipairs(type(msg.linhas) == 'table' and msg.linhas or {}) do
        g_ui.createWidget('OlharItemLinha', conteudo):setText(linha)
    end
    if not estavaAberta then
        pertoDoMouse()
    end
    ajustarAltura()
end

-- Esc fecha uma janela por vez, a da comparacao primeiro.
local function aoEsc()
    if not fecharComparacao() then
        fechar()
    end
end

local function aoSair()
    textosOlhados = {}
    fechar()
    fecharComparacao()
end

function init()
    g_ui.importStyle('olharitem')
    janela = g_ui.createWidget('OlharItemJanela', rootWidget) -- como a loja: no painel do jogo, ficaria por tras dela
    janela:hide()
    janela:getChildById('fechar').onClick = fechar
    janela:getChildById('conteudo').onGeometryChange = ajustarAltura
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    iniciarComparacao()
    iniciarDica()
    g_keyboard.bindKeyDown('Escape', aoEsc, modules.game_interface.getRootPanel())
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    terminarComparacao()
    terminarDica()
    g_keyboard.unbindKeyDown('Escape', aoEsc, modules.game_interface.getRootPanel())
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
end
