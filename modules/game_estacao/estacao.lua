-- Janela das estacoes de fabricacao (bancada de alquimia e fogao de cozinha, M1 da economia dos jogadores). Quem decide e o
-- servidor (datapack lib/economia/servicos/estacao.lua, opcode estendido 135 v1, docs/protocolo.md do mmo-jjk): o cliente so mostra
-- as receitas e pede. Servidor -> cliente: "estado" (abre ou atualiza) e "recusa". Cliente -> servidor: "1 abrir" e
-- "1 fabricar <receita> <vezes>". Abre ao usar a estacao no mapa; fecha sozinha ao se afastar.
local OPCODE = 135
local LONGE = 3 -- tiles da posicao em que abriu: mais que isso, a janela fecha

local janela, dados, escolhida, origem = nil, nil, nil, nil
local VERMELHO, BRANCO, VERDE = '#ff5a4a', '#ffffff', '#7fd18a'

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

local function milhar(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local function receitaPorId(id)
    for _, r in ipairs(dados and dados.receitas or {}) do
        if r.id == id then
            return r
        end
    end
end

local function vezes()
    local n = tonumber(janela:recursiveGetChildById('vezes'):getText()) or 1
    return math.max(1, math.min(tonumber(dados and dados.lote) or 50, math.floor(n)))
end

local function definirVezes(n)
    janela:recursiveGetChildById('vezes'):setText(tostring(math.max(1, math.min(tonumber(dados and dados.lote) or 50, n))))
end

local function mensagem(texto, cor)
    local m = janela:getChildById('mensagem')
    m:setText(texto or '')
    m:setColor(cor or '#9fa6b2')
end

-- Detalhe da receita escolhida, para "n" vezes.
local function pintarDetalhe()
    local r = receitaPorId(escolhida)
    local d = janela:getChildById('detalhe')
    d:setVisible(r ~= nil)
    if not r then
        return
    end
    local n = vezes()
    d:getChildById('item'):setItemId(tonumber(r.item) or 0)
    d:getChildById('nome'):setText(tostring(r.nome))
    d:getChildById('sai'):setText(tr('Sai: %dx %s  (T%d)', r.saida * n, r.nome, r.tier))
    local req = d:getChildById('requisito')
    req:setText(tr('Pede %s nível %d', dados.profissao or '', r.nivel))
    req:setColor((tonumber(dados.nivel) or 0) >= r.nivel and '#c8ccd4' or VERMELHO)
    local lista = d:getChildById('ingredientes')
    lista:destroyChildren()
    for _, i in ipairs(r.ingredientes or {}) do
        local l = g_ui.createWidget('EstacaoIngrediente', lista)
        l:getChildById('item'):setItemId(tonumber(i.item) or 0)
        local precisa = i.qtd * n
        local nome = l:getChildById('nome')
        nome:setText(string.format('%d / %d  %s', i.tem, precisa, i.nome))
        nome:setColor(i.tem >= precisa and BRANCO or VERMELHO)
    end
    local taxa = (tonumber(r.taxa) or 0) * n
    local custo = d:getChildById('custo')
    custo:setText(tr('Taxa da estação: %s de ouro   |   +%s de experiência', milhar(taxa), milhar(r.xp * n)))
    custo:setColor((tonumber(dados.ouro) or 0) >= taxa and '#9fa6b2' or VERMELHO)
    d:getChildById('fabricar'):setEnabled((tonumber(r.pode) or 0) >= n)
end

local function escolher(id)
    escolhida = id
    for _, w in ipairs(janela:getChildById('lista'):getChildren()) do
        w:setOn(w.receita == id)
    end
    definirVezes(1)
    pintarDetalhe()
end

local function pintar()
    if not janela or not dados then
        return
    end
    janela:setText(tostring(dados.titulo or tr('Estação')))
    janela:getChildById('profissao'):setText(tr('%s nível %d', dados.profissao or '', tonumber(dados.nivel) or 1))
    janela:getChildById('ouro'):setText(tr('Ouro: %s', milhar(dados.ouro)))
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    local primeira = nil
    for _, r in ipairs(dados.receitas or {}) do
        local w = g_ui.createWidget('EstacaoReceita', lista)
        w.receita = r.id
        w:getChildById('item'):setItemId(tonumber(r.item) or 0)
        w:getChildById('nome'):setText(tostring(r.nome))
        local info = w:getChildById('info')
        if (tonumber(dados.nivel) or 0) < r.nivel then
            info:setText(tr('T%d  |  pede nível %d', r.tier, r.nivel))
            info:setColor(VERMELHO)
        else
            info:setText(tr('T%d  |  dá para fazer %d', r.tier, tonumber(r.pode) or 0))
            info:setColor((tonumber(r.pode) or 0) > 0 and VERDE or '#9fa6b2')
        end
        w.onClick = function()
            escolher(r.id)
        end
        primeira = primeira or r.id
    end
    if not receitaPorId(escolhida) then
        escolhida = primeira
    end
    for _, w in ipairs(lista:getChildren()) do
        w:setOn(w.receita == escolhida)
    end
    if not tonumber(janela:recursiveGetChildById('vezes'):getText()) then
        definirVezes(1)
    end
    pintarDetalhe()
end

function mudarVezes(d)
    definirVezes(vezes() + d)
    pintarDetalhe()
end

function vezesMaximo()
    local r = receitaPorId(escolhida)
    definirVezes(r and math.max(1, tonumber(r.pode) or 1) or 1)
    pintarDetalhe()
end

function fabricar()
    local r = receitaPorId(escolhida)
    if r then
        mensagem(tr('Fabricando...'))
        enviar(string.format('fabricar %s %d', r.id, vezes()))
    end
end

function fechar()
    if janela then
        janela:hide()
    end
    origem = nil
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' or not janela then
        return
    end
    if d.acao == 'estado' then
        local mesma = dados and dados.estacao == d.estacao and janela:isVisible()
        dados = d
        if not mesma then
            escolhida = nil
            mensagem('')
            local p = g_game.getLocalPlayer()
            origem = p and p:getPosition()
        end
        pintar()
        janela:show()
        janela:raise()
        janela:focus()
        if mesma then
            mensagem(tr('Pronto.'), VERDE)
        end
    elseif d.acao == 'recusa' and janela:isVisible() then
        mensagem(tostring(d.mensagem or ''), VERMELHO)
    end
end

-- Andou para longe da estacao: a janela fecha (o servidor tambem recusa de longe).
local function aoAndar(player, novaPos)
    if origem and janela and janela:isVisible() and novaPos then
        if novaPos.z ~= origem.z or math.max(math.abs(novaPos.x - origem.x), math.abs(novaPos.y - origem.y)) > LONGE then
            fechar()
        end
    end
end

local function aoSair()
    fechar()
    dados, escolhida = nil, nil
end

function init()
    g_ui.importStyle('estacao')
    janela = g_ui.createWidget('EstacaoJanela', rootWidget)
    janela:hide()
    janela:recursiveGetChildById('vezes').onTextChange = function()
        pintarDetalhe()
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
    connect(LocalPlayer, { onPositionChange = aoAndar })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    disconnect(LocalPlayer, { onPositionChange = aoAndar })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
end
