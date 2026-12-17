-- Janela das estacoes de fabricacao: consumiveis (M1) e refino e fabricacao de equipamento (M2 da economia dos jogadores). Quem
-- decide e o servidor (datapack lib/economia/servicos/estacao.lua, opcode estendido 135 v1, docs/protocolo.md do mmo-jjk): o
-- cliente so mostra as receitas e pede. Servidor -> cliente: "estado" (as receitas de um tier, com o encantamento escolhido) e
-- "recusa" e "ficha" (o que sai da receita: nivel, classe, atributos...). Cliente -> servidor: "1 abrir [tier] [encantamento] [estacao]"
-- (a estacao da janela: sem ela o servidor abre a mais perto), "1 fabricar <receita> <vezes> [encantamento]", "1 ver <receita> [encantamento]" e, na estacao de guilda,
-- "1 gestao <alimentar|taxa|acesso> [valor] [tier] [encantamento]". Abre ao usar a estacao no mapa (ou um tile da base dela);
-- fecha sozinha ao se afastar.
-- Aba Encantar (pedido do Robson de 09/12/2026): "1 pecas <estacao>" pede as pecas do inventario que a estacao encanta (resposta
-- "pecas") e "1 encantar <uid> <alvo> <estacao>" sobe um encantamento da peca com Fragmentos do Nucleo.
local OPCODE = 135
local LONGE = 3 -- tiles da posicao em que abriu: mais que isso, a janela fecha

local janela, dados, escolhida, origem = nil, nil, nil, nil
local fabricando = false -- esperando a resposta de um "fabricar" (a troca de aba tambem devolve um estado)
local modo = 'receitas' -- 'receitas' ou 'encantar'
local pecas, escolhidaPeca = nil, nil -- resposta "pecas" e o uid da peca escolhida
local fichas, pedidas = {}, {} -- ficha do que sai, por "receita:encantamento" (a definicao do item nao muda na sessao)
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

-- Lote maximo da receita escolhida (refino 50, equipamento 10).
local function lote()
    local r = receitaPorId(escolhida)
    return tonumber(r and r.lote) or tonumber(dados and dados.lote) or 50
end

local function vezes()
    local n = tonumber(janela:recursiveGetChildById('vezes'):getText()) or 1
    return math.max(1, math.min(lote(), math.floor(n)))
end

local function definirVezes(n)
    janela:recursiveGetChildById('vezes'):setText(tostring(math.max(1, math.min(lote(), n))))
end

-- Material da receita: o nome e um link que abre a ficha dele na Enciclopedia (a aba Itens do game_cyclopedia). Na ficha do
-- recurso bruto, o botao "Marcar no mapa" mostra onde coletar ou esfolar; a do refinado mostra do que ele e feito.
local LINK = '#9fc3ff'

local function abrirNaEnciclopedia(id)
    local cyc = modules.game_cyclopedia
    if id and cyc and cyc.Cyclopedia and cyc.Cyclopedia.abrirItem then
        cyc.Cyclopedia.abrirItem(id)
    end
end

local function mensagem(texto, cor)
    local m = janela:getChildById('mensagem')
    m:setText(texto or '')
    m:setColor(cor or '#9fa6b2')
end

-- Ficha do que sai (pedido do Robson de 05/12/2026): as linhas da janela do Olhar, pedidas ao servidor na primeira vez.
-- campo (l[3]): "Rotulo = valor" (Tier, Nivel, Classe, Atributos, Peso, Descricao); sem campo e um atributo, recuado.
local function chaveFicha(r)
    return string.format('%s:%d', tostring(r.id), tonumber(r.enc) or 0)
end

local function pintarFicha(r)
    local painel = janela:recursiveGetChildById('fichaLinhas')
    painel:destroyChildren()
    if not r then
        return
    end
    local linhas = fichas[chaveFicha(r)]
    if not linhas then
        g_ui.createWidget('EstacaoFichaAtributo', painel):setText(tr('Carregando...'))
        if not pedidas[chaveFicha(r)] then
            pedidas[chaveFicha(r)] = true
            enviar(string.format('ver %s %d', r.id, tonumber(r.enc) or 0))
        end
        return
    end
    for _, l in ipairs(linhas) do
        local rotulo, valor, campo = tostring(l[1] or ''), tostring(l[2] or ''), l[3] == true
        local w = g_ui.createWidget(campo and 'EstacaoFichaCampo' or 'EstacaoFichaAtributo', painel)
        if campo then
            local branco = valor ~= '' and string.format('{ %s, #ffffff}', (valor:gsub('[{}]', ''))) or ''
            w:setColoredText(string.format('{%s =, #f2c14e}%s', (rotulo:gsub('[{},]', '')), branco))
        else
            w:setText(rotulo ~= '' and (rotulo .. ': ' .. valor) or valor)
        end
    end
end

-- Detalhe da receita escolhida, para "n" vezes.
local function pintarDetalhe()
    local r = receitaPorId(escolhida)
    local d = janela:getChildById('detalhe')
    d:setVisible(r ~= nil)
    janela:getChildById('ficha'):setVisible(r ~= nil)
    if not r then
        return
    end
    if janela.fichaDe ~= chaveFicha(r) then -- a ficha so muda com a receita (nao a cada "vezes")
        janela.fichaDe = chaveFicha(r)
        pintarFicha(r)
    end
    local n = vezes()
    d:getChildById('item'):setItemId(tonumber(r.item) or 0)
    d:getChildById('nome'):setText(tostring(r.nome))
    d:getChildById('sai'):setText(tr('Sai: %dx %s  (T%d)', r.saida * n, r.nome, r.tier))
    local req = d:getChildById('requisito')
    if r.trava then
        req:setText(tostring(r.trava))
        req:setColor(VERMELHO)
    else
        req:setText(tr('Pede %s nível %d', dados.profissao or '', r.nivel))
        req:setColor((tonumber(dados.nivel) or 0) >= r.nivel and '#c8ccd4' or VERMELHO)
    end
    local lista = d:getChildById('ingredientes')
    lista:destroyChildren()
    for _, i in ipairs(r.ingredientes or {}) do
        local l = g_ui.createWidget('EstacaoIngrediente', lista)
        l:getChildById('item'):setItemId(tonumber(i.item) or 0)
        local precisa = i.qtd * n
        local nome = l:getChildById('nome')
        nome:setColoredText(string.format('{%d / %d  , %s}{%s, %s}', i.tem, precisa, i.tem >= precisa and BRANCO or VERMELHO,
            (tostring(i.nome):gsub('[{},]', '')), LINK))
        l:setTooltip(tr('Ver %s na Enciclopédia', tostring(i.nome)))
        local id = tonumber(i.item)
        l.onClick = function()
            abrirNaEnciclopedia(id)
        end
    end
    local taxa = (tonumber(r.taxa) or 0) * n
    local custo = d:getChildById('custo')
    if r.nut then
        custo:setText(tr('Taxa da guilda: %s de ouro   |   nutrição %s   |   +%s de experiência', milhar(taxa), milhar(r.nut * n), milhar(r.xp * n)))
    else
        custo:setText(tr('Taxa da estação: %s de ouro   |   +%s de experiência', milhar(taxa), milhar(r.xp * n)))
    end
    custo:setColor((tonumber(dados.ouro) or 0) >= taxa and '#9fa6b2' or VERMELHO)
    local retorno = d:getChildById('retorno')
    retorno:setVisible(dados.retorno ~= nil)
    retorno:setText(dados.retorno and tr('Retorno: cerca de %s%% dos materiais voltam.', tostring(dados.retorno)) or '')
    retorno:setColor(dados.bonus and '#8fd16a' or '#9fa6b2')
    local q = d:getChildById('qualidade')
    if r.qualidade and type(dados.chances) == 'table' then
        local partes = {}
        for _, c in ipairs(dados.chances) do
            partes[#partes + 1] = string.format('%s %s%%', tostring(c.nome), tostring(c.pct))
        end
        q:setText(tr('Qualidade: ') .. table.concat(partes, '  |  '))
        q:setVisible(true)
    else
        q:setVisible(false)
    end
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

-- Estacao de guilda (P3): a guilda e o terreno no alto, nutricao, taxa e acesso embaixo; botoes de gestao para lider e vice.
local function pintarGuilda()
    local g = dados.guilda
    local painel = janela:getChildById('guildaPainel')
    painel:setVisible(g ~= nil)
    painel:setHeight(g and 26 or 0)
    if not g then
        return
    end
    local bonus = janela:getChildById('bonus')
    bonus:setVisible(true)
    local cab = tr('Guilda %s  |  %s (%s)  |  nível %d', tostring(g.nome), tostring(g.terreno), tostring(g.zona), tonumber(g.nivel) or 1)
    if g.situacao ~= 'ativo' then
        cab = cab .. tr('  |  aluguel vencido')
    end
    bonus:setText(cab)
    bonus:setColor(g.situacao == 'ativo' and '#8fd16a' or VERMELHO)
    local acesso = g.acesso == 'guilda' and tr('só a guilda') or tr('aberta a todos')
    painel:getChildById('guildaInfo'):setText(tr('Nutrição %s / %s   |   taxa %s a cada 100   |   %s', milhar(g.nutricao), milhar(g.max), tostring(g.taxa), acesso))
    for _, id in ipairs({ 'alimentar', 'taxaMenos', 'taxaMais', 'acesso' }) do
        painel:getChildById(id):setVisible(g.gestor == true)
    end
end

-- Botoes de gestao da estacao de guilda: o servidor confere o cargo e devolve a janela no mesmo tier e encantamento.
function gerir(acao, passo)
    local g = dados and dados.guilda
    if not g then
        return
    end
    local tier, enc = tonumber(dados.tier) or 1, tonumber(dados.enc) or 0
    if acao == 'taxa' then
        local n = (tonumber(g.taxa) or 0) + (passo or 0) * (tonumber(g.passo) or 50)
        n = math.max(tonumber(g.taxa_min) or 0, math.min(tonumber(g.taxa_max) or 2000, n))
        enviar(string.format('gestao taxa %d %d %d', n, tier, enc))
    elseif acao == 'acesso' then
        enviar(string.format('gestao acesso %s %d %d', g.acesso == 'guilda' and 'todos' or 'guilda', tier, enc))
    else
        enviar(string.format('gestao alimentar 0 %d %d', tier, enc))
    end
end

-- Abas: um botao por tier que a estacao tem e, quando o tier encanta, um por encantamento.
local function pintarAbas()
    local tiers = janela:getChildById('tiers')
    tiers:destroyChildren()
    for _, t in ipairs(dados.tiers or {}) do
        local b = g_ui.createWidget('EstacaoAba', tiers)
        b:setText('T' .. t)
        b:setOn(modo == 'receitas' and t == dados.tier)
        b.onClick = function()
            enviar(string.format('abrir %d %d %s', t, tonumber(dados.enc) or 0, tostring(dados.estacao)))
        end
    end
    if dados.encanta then
        local b = g_ui.createWidget('EstacaoAba', tiers)
        b:setText(tr('Encantar'))
        b:setWidth(76)
        b:setOn(modo == 'encantar')
        b:setTooltip(tr('Encantar uma peça pronta do inventário com Fragmentos do Núcleo'))
        b.onClick = function()
            enviar('pecas ' .. tostring(dados.estacao))
        end
    end
    local encs = janela:getChildById('encantamentos')
    encs:destroyChildren()
    if modo == 'encantar' then
        return
    end
    for k, nome in ipairs(dados.encantamentos or {}) do
        local b = g_ui.createWidget('EstacaoAba', encs)
        b:setText(tostring(nome))
        b:setWidth(k == 1 and 110 or 64)
        b:setOn(k - 1 == (tonumber(dados.enc) or 0))
        b.onClick = function()
            enviar(string.format('abrir %d %d %s', tonumber(dados.tier) or 1, k - 1, tostring(dados.estacao)))
        end
    end
end

-- Controles que so existem no modo receitas (vezes, retorno, qualidade, ficha) e o texto do botao.
local function ajustarModo()
    local d = janela:getChildById('detalhe')
    for _, id in ipairs({ 'menos', 'vezes', 'mais', 'maximo' }) do
        d:getChildById(id):setVisible(modo == 'receitas')
    end
    d:getChildById('fabricar'):setText(modo == 'encantar' and tr('Encantar') or tr('Fabricar'))
    d:getChildById('tituloIngredientes'):setText(modo == 'encantar' and tr('Custo do encantamento') or tr('Ingredientes'))
end

local function pecaPorUid(uid)
    for _, p in ipairs(pecas and pecas.pecas or {}) do
        if p.uid == uid then
            return p
        end
    end
end

-- Detalhe da peca escolhida no modo encantar: de que encantamento para qual, o poder do item e o custo.
local function pintarDetalhePeca()
    local p = pecaPorUid(escolhidaPeca)
    local d = janela:getChildById('detalhe')
    d:setVisible(p ~= nil)
    janela:getChildById('ficha'):setVisible(false)
    if not p then
        return
    end
    d:getChildById('item'):setItemId(tonumber(p.item) or 0)
    d:getChildById('nome'):setText(tostring(p.nome))
    local sai, req = d:getChildById('sai'), d:getChildById('requisito')
    if p.proximo then
        sai:setText(tr('Encantamento: %s  ->  %s', tostring(p.nomeEnc), tostring(p.nomeProximo)))
        req:setText(p.pi and p.piDepois and tr('Poder do item: %d  ->  %d', p.pi, p.piDepois) or '')
    else
        sai:setText(tr('Encantamento: %s', tostring(p.nomeEnc)))
        req:setText('')
    end
    req:setColor('#c8ccd4')
    if p.trava then
        req:setText(tostring(p.trava))
        req:setColor(VERMELHO)
    end
    local lista = d:getChildById('ingredientes')
    lista:destroyChildren()
    local custo = d:getChildById('custo')
    if p.proximo then
        local l = g_ui.createWidget('EstacaoIngrediente', lista)
        l:getChildById('item'):setItemId(tonumber(pecas.fragmento) or 0)
        local tem, precisa = tonumber(pecas.temFragmentos) or 0, tonumber(p.fragmentos) or 0
        l:getChildById('nome'):setColoredText(string.format('{%d / %d  , %s}{%s, %s}', tem, precisa, tem >= precisa and BRANCO or VERMELHO,
            (tostring(pecas.nomeFragmento or ''):gsub('[{},]', '')), LINK))
        l:setTooltip(tr('Ver %s na Enciclopédia', tostring(pecas.nomeFragmento or '')))
        local id = tonumber(pecas.fragmento)
        l.onClick = function()
            abrirNaEnciclopedia(id)
        end
        local taxa = tonumber(p.taxa) or 0
        custo:setText(tr('Taxa da estação: %s de ouro   |   sucesso garantido', milhar(taxa)))
        custo:setColor((tonumber(pecas.ouro) or 0) >= taxa and '#9fa6b2' or VERMELHO)
    else
        custo:setText('')
    end
    d:getChildById('retorno'):setVisible(false)
    d:getChildById('qualidade'):setVisible(false)
    d:getChildById('fabricar'):setEnabled(p.pode == true)
end

local function escolherPeca(uid)
    escolhidaPeca = uid
    for _, w in ipairs(janela:getChildById('lista'):getChildren()) do
        w:setOn(w.peca == uid)
    end
    pintarDetalhePeca()
end

-- Lista das pecas que a estacao encanta (modo encantar).
local function pintarPecas()
    if not janela or not pecas then
        return
    end
    pintarAbas()
    ajustarModo()
    janela:getChildById('ouro'):setText(tr('Ouro: %s', milhar(pecas.ouro)))
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    local primeira = nil
    for _, p in ipairs(pecas.pecas or {}) do
        local w = g_ui.createWidget('EstacaoReceita', lista)
        w.peca = p.uid
        w:getChildById('item'):setItemId(tonumber(p.item) or 0)
        w:getChildById('nome'):setText(tostring(p.nome))
        local info = w:getChildById('info')
        if p.proximo then
            info:setText(tr('T%d  |  %s -> %s', tonumber(p.tier) or 0, tostring(p.nomeEnc), tostring(p.nomeProximo)))
            info:setColor(p.pode and VERDE or '#9fa6b2')
        else
            info:setText(tr('T%d  |  %s (máximo)', tonumber(p.tier) or 0, tostring(p.nomeEnc)))
            info:setColor('#9fa6b2')
        end
        w.onClick = function()
            escolherPeca(p.uid)
        end
        primeira = primeira or p.uid
    end
    if not pecaPorUid(escolhidaPeca) then
        escolhidaPeca = primeira
    end
    for _, w in ipairs(lista:getChildren()) do
        w:setOn(w.peca == escolhidaPeca)
    end
    pintarDetalhePeca()
end

function encantar()
    local p = pecaPorUid(escolhidaPeca)
    if p and p.proximo and pecas then
        fabricando = true
        mensagem(tr('Encantando...'))
        enviar(string.format('encantar %s %d %s', tostring(p.uid), tonumber(p.proximo) or 0, tostring(pecas.estacao)))
    end
end

local function pintar()
    if not janela or not dados then
        return
    end
    pintarAbas()
    ajustarModo()
    local titulo = tostring(dados.titulo or tr('Estação'))
    janela:setText(dados.cidade and string.format('%s - %s', titulo, tostring(dados.cidade)) or titulo)
    -- bonus da cidade (P1 do plano das estacoes): o servidor manda o texto pronto quando a estacao tem bonus
    local bonus = janela:getChildById('bonus')
    bonus:setVisible(dados.bonus ~= nil)
    bonus:setText(dados.bonus and tostring(dados.bonus) or '')
    bonus:setColor('#8fd16a')
    pintarGuilda()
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
        if r.trava then
            info:setText(tostring(r.trava))
            info:setColor(VERMELHO)
        elseif (tonumber(dados.nivel) or 0) < r.nivel then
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
    if modo == 'encantar' then
        return encantar()
    end
    local r = receitaPorId(escolhida)
    if r then
        fabricando = true
        mensagem(tr('Fabricando...'))
        enviar(string.format('fabricar %s %d %d', r.id, vezes(), tonumber(dados.enc) or 0))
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
        modo, pecas = 'receitas', nil
        pedidas = {} -- um "ver" que o limite do servidor descartou volta a ser pedido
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
        if mesma and fabricando then
            mensagem(tr('Pronto.'), VERDE)
        end
        fabricando = false
    elseif d.acao == 'pecas' then
        if not dados or dados.estacao ~= d.estacao then
            return
        end
        local antes = modo
        modo, pecas = 'encantar', d
        if antes ~= 'encantar' then
            escolhidaPeca = nil
            mensagem('')
        elseif fabricando then
            mensagem(tr('Pronto.'), VERDE)
        end
        if d.vazio then
            mensagem(tostring(d.vazio))
        end
        fabricando = false
        pintarPecas()
    elseif d.acao == 'ficha' then
        local chave = string.format('%s:%d', tostring(d.receita), tonumber(d.enc) or 0)
        fichas[chave] = type(d.linhas) == 'table' and d.linhas or {}
        local r = receitaPorId(escolhida)
        if r and chaveFicha(r) == chave then
            pintarFicha(r)
        end
    elseif d.acao == 'recusa' and janela:isVisible() then
        fabricando = false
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
    fichas, pedidas = {}, {}
    modo, pecas, escolhidaPeca = 'receitas', nil, nil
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
