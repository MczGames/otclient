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
local function porLinha(conteudo, rotulo, valor, campo)
    local l = g_ui.createWidget(campo and 'OlharItemCampo' or 'OlharItemAtributo', conteudo)
    if campo then
        local branco = valor ~= '' and string.format('{ %s, #ffffff}', (valor:gsub('[{}]', ''))) or ''
        l:setColoredText(string.format('{%s =, #f2c14e}%s', rotulo, branco))
    else
        l:setText(rotulo ~= '' and (rotulo .. ': ' .. valor) or valor)
    end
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
    for _, a in ipairs(type(msg.atributos) == 'table' and msg.atributos or {}) do
        porLinha(conteudo, tostring(a[1] or ''), tostring(a[2] or ''), a[3] == true)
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
