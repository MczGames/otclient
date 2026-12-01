-- Comparar equipamentos parecidos: o item olhado contra os que o jogador usa ou carrega. Quem escolhe os parecidos e manda os
-- atributos e o servidor (datapack lib/core/comparar_itens.lua, opcode estendido 130 v1, docs/protocolo.md do mmo-jjk).
-- Abre pelo menu do item (Comparar) ou pelo botao da janela de descricao.
local OPCODE = 130
local VERDE, VERMELHO, NEUTRO = '#7fd18a', '#ff7a6a', '#ffffff'
local MENOR_MELHOR = { peso = true }

local janela = nil
local base, outros, escolhido = nil, {}, nil

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

-- Item que pode ser comparado (arma, armadura, acessorio): mostra a opcao no menu.
function podeComparar(item)
    local categorias = modules.game_inventario and modules.game_inventario.CategoriasItens
    local tipo = item and item:isItem() and categorias and categorias[item:getId()]
    return tipo == 'arma' or tipo == 'armadura' or tipo == 'acessorio'
end

-- O servidor resolve o item pelo proprio Olhar; olhar e opcional (a loja usa g_game.inspectNpcTrade).
function comparar(item, olhar)
    enviar('comparar')
    if olhar then
        olhar(item)
    else
        g_game.look(item)
    end
end

function compararOlhado()
    enviar('olhado')
end

-- Devolve true se havia uma comparacao aberta.
function fecharComparacao()
    if janela and janela:isVisible() then
        janela:hide()
        return true
    end
    return false
end

local function ajustarAltura()
    if not janela then
        return
    end
    local altura = janela:getPaddingTop() + janela:getPaddingBottom() + janela:getChildById('escolha'):getHeight() + 6 +
        janela:getChildById('opcoes'):getHeight() + 10 + 72 + 10 + janela:getChildById('linhas'):getHeight()
    if janela:getHeight() ~= altura then
        janela:setHeight(altura)
    end
    janela:bindRectToParent()
end

local function pintarCartao(cartao, dados)
    local item = cartao:getChildById('quadro'):getChildById('item')
    cartao:setVisible(dados ~= nil)
    if not dados then
        return
    end
    item:setItemId(tonumber(dados.id) or 0)
    marcarPeca(item, dados.peca)
    cartao:getChildById('nome'):setText(dados.nome or '')
    cartao:getChildById('usando'):setText(dados.equipado and tr('Equipado') or '')
end

local function numeroTexto(n)
    local s = string.format('%.2f', n):gsub('0+$', ''):gsub('%.$', '')
    return (n > 0 and '+' or '') .. s
end

-- Linha com altura do texto mais alto.
local function alturaPelosFilhos(linha, minimo)
    local function ajustar()
        local h = minimo
        for _, w in ipairs(linha:getChildren()) do
            h = math.max(h, w:getHeight() + 4)
        end
        linha:setHeight(h)
    end
    for _, w in ipairs(linha:getChildren()) do
        w.onGeometryChange = ajustar
    end
    ajustar()
end

local function indice(dados)
    local t = {}
    for _, a in ipairs(dados.atributos or {}) do
        t[a[1]] = a
    end
    return t
end

local function pintarLinhas()
    local painel = janela:getChildById('linhas')
    painel:destroyChildren()
    local outro = escolhido
    local doOutro = outro and indice(outro) or {}
    local daBase = indice(base)

    local ordem = {}
    for _, a in ipairs(base.atributos or {}) do
        if a[1] ~= 'peso' then
            ordem[#ordem + 1] = a
        end
    end
    for _, a in ipairs(outro and outro.atributos or {}) do
        if not daBase[a[1]] and a[1] ~= 'peso' then
            ordem[#ordem + 1] = a
        end
    end
    local peso = daBase.peso or doOutro.peso -- o peso fica por ultimo
    if peso then
        ordem[#ordem + 1] = peso
    end

    for _, ref in ipairs(ordem) do
        local chave, a, b = ref[1], daBase[ref[1]], doOutro[ref[1]]
        local l = g_ui.createWidget('CompararLinha', painel)
        local wa, wb = l:getChildById('a'), l:getChildById('b')
        local semRotulo = ref[2] == '' -- efeito sem numero: o texto vira o rotulo
        l:getChildById('rotulo'):setText(semRotulo and ref[3] or ref[2])
        local function valor(x)
            return x and (semRotulo and tr('sim') or x[3]) or '-'
        end
        local ta, tb = valor(a), outro and valor(b) or ''
        local ca, cb = NEUTRO, NEUTRO
        if outro then
            -- sem o atributo vale 0, menos no peso: de longe o jogo nao mostra o peso
            local na = a and (semRotulo and 1 or tonumber(a[4])) or (chave ~= 'peso' and not a and 0 or nil)
            local nb = b and (semRotulo and 1 or tonumber(b[4])) or (chave ~= 'peso' and not b and 0 or nil)
            if na and nb and na ~= nb then
                local bMelhor = nb > na
                if MENOR_MELHOR[chave] then
                    bMelhor = not bMelhor
                end
                ca, cb = bMelhor and VERMELHO or VERDE, bMelhor and VERDE or VERMELHO
                if not semRotulo then
                    tb = string.format('%s (%s)', tb, numeroTexto(nb - na))
                end
            end
        end
        wa:setText(ta)
        wa:setColor(ca)
        wb:setText(tb)
        wb:setColor(cb)
        alturaPelosFilhos(l, 20)
    end

    local textoA = table.concat(base.linhas or {}, '\n')
    local textoB = outro and table.concat(outro.linhas or {}, '\n') or ''
    if textoA ~= '' or textoB ~= '' then
        local l = g_ui.createWidget('CompararTextos', painel)
        l:getChildById('a'):setText(textoA)
        l:getChildById('b'):setText(textoB)
        alturaPelosFilhos(l, 4)
    end
end

local function escolher(dados)
    escolhido = dados
    for _, w in ipairs(janela:getChildById('opcoes'):getChildren()) do
        w:setOn(w.dados == dados)
    end
    pintarCartao(janela:getChildById('base'), base)
    pintarCartao(janela:getChildById('outro'), escolhido)
    pintarLinhas()
    ajustarAltura()
end

local function abrir()
    local opcoes = janela:getChildById('opcoes')
    opcoes:destroyChildren()
    local estavaAberta = janela:isVisible()
    janela:show()
    janela:raise()
    for _, dados in ipairs(outros) do
        local w = g_ui.createWidget('CompararOpcao', opcoes)
        w.dados = dados
        w:getChildById('item'):setItemId(tonumber(dados.id) or 0)
        marcarPeca(w:getChildById('item'), dados.peca)
        w:getChildById('emUso'):setVisible(dados.equipado == true)
        w:setTooltip(dados.nome .. (dados.equipado and (' (' .. tr('Equipado') .. ')') or ''))
        w.onClick = function()
            escolher(dados)
        end
    end
    opcoes:setHeight(#outros == 0 and 0 or math.ceil(#outros / 12) * 40 - 2)
    janela:getChildById('escolha'):setText(#outros == 0 and tr('Você não tem outro equipamento deste tipo para comparar.') or
        tr('Comparar com (o ponto verde marca o que você está usando):'))
    escolher(outros[1])
    if not estavaAberta then
        local pai = janela:getParent()
        janela:setPosition({ x = pai:getX() + math.floor((pai:getWidth() - janela:getWidth()) / 2),
            y = pai:getY() + math.floor((pai:getHeight() - janela:getHeight()) / 2) })
        janela:bindRectToParent()
    end
end

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or not janela then
        return
    end
    if msg.acao == 'base' and type(msg.item) == 'table' then
        base, outros, escolhido = msg.item, {}, nil
        guardarTexto(msg.texto)
    elseif msg.acao == 'outro' and base and type(msg.item) == 'table' then
        outros[#outros + 1] = msg.item
    elseif msg.acao == 'fim' and base then
        fechar() -- a janela de descricao
        abrir()
    end
end

function iniciarComparacao()
    g_ui.importStyle('comparar')
    janela = g_ui.createWidget('CompararJanela', rootWidget)
    janela:hide()
    janela:setText(tr('Comparar equipamentos'))
    janela:getChildById('fechar').onClick = fecharComparacao
    janela:getChildById('linhas').onGeometryChange = ajustarAltura
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
end

function terminarComparacao()
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    base, outros, escolhido = nil, {}, nil
    if janela then
        janela:destroy()
        janela = nil
    end
end
