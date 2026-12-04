-- Janela de desenvolvimento /itens: lista todos os itens do jogo como uma loja a 0 gold, com filtros e subfiltros.
-- O servidor (scripts/talkactions/itens_dev.lua) envia o catalogo pelo opcode estendido 120 quando o jogador digita /itens;
-- "Pegar" pede o item com o comando /itensdar. REMOVER ANTES DO LANCAMENTO (junto do script do servidor).
local OPCODE = 120

local CATEGORIAS = {
    { 'todos', 'Todos' }, { 'armas', 'Armas' }, { 'escudos', 'Escudos' }, { 'armaduras', 'Armaduras' },
    { 'calcas', 'Calcas' }, { 'botas', 'Botas' }, { 'capacetes', 'Capacetes' }, { 'colares', 'Colares' },
    { 'aneis', 'Aneis' }, { 'capas', 'Capas' }, { 'potions', 'Potions' }, { 'comidas', 'Comidas' }, { 'bolsas', 'Bolsas' },
    { 'recursos', 'Recursos' }, { 'ferramentas', 'Ferramentas' }, { 'outros', 'Outros' },
}
local SERIES = {
    { '', 'Todas as series' }, { 'turno', 'de Turno (1)' }, { 'cais', 'do Cais (8)' }, { 'campos', 'dos Campos (15)' },
    { 'ruinas', 'das Ruinas (22)' }, { 'jardim', 'do Jardim (30)' }, { 'centelha', 'da Centelha (40)' }, { 'vesper', 'de Vesper (50)' },
    { 'unico', 'Unicos' }, { 'despertar', 'T3 Despertar (60)' }, { 'ressonancia', 'T4 Ressonancia (80)' }, { 'veios', 'T5 Veios (110)' },
    { 'fendas', 'T6 Fendas (150)' }, { 'limiar', 'T7 Limiar (200)' }, { 'legado', 'T8 Legado (260)' },
    { 'comum', 'Comum' }, { 'forte', 'Forte' },
}
local ENCANTAMENTOS = { { 0, 'Sem encantamento' }, { 1, '.1 Tocado' }, { 2, '.2 Vivo' }, { 3, '.3 Fulgente' }, { 4, '.4 Sublime' } }
local QUALIDADES = { { 0, 'Normal' }, { 1, 'Boa' }, { 2, 'Superior' }, { 3, 'Excelente' }, { 4, 'Obra-prima' } }
local CLASSES = {
    { '', 'Todas as classes' }, { 'guerreiro', 'Guerreiro' }, { 'feiticeiro', 'Feiticeiro' }, { 'arqueiro', 'Arqueiro' }, { 'guardiao', 'Guardiao' },
}
local ORDENS = {
    { 'nome', 'Ordem: nome' }, { 'id', 'Ordem: id' }, { 'atk', 'Maior ataque' }, { 'df', 'Maior defesa' },
    { 'arm', 'Maior armadura' }, { 'peso', 'Menor peso' }, { 'pi', 'Maior poder' },
}
local MAX_LINHAS = 400

local janela, lista, botoesCategoria = nil, nil, {}
local itens = {}
local NOME_CLASSE = {}
for _, c in ipairs(CLASSES) do
    if c[1] ~= '' then NOME_CLASSE[c[1]] = c[2] end
end

-- "guerreiro,arqueiro" -> "Guerreiro, Arqueiro"
local function nomesClasses(lista)
    local t = {}
    for c in lista:gmatch('[^,]+') do t[#t + 1] = NOME_CLASSE[c] or c end
    return table.concat(t, ', ')
end

local function temClasse(lista, classe)
    return (',' .. lista .. ','):find(',' .. classe .. ',', 1, true) ~= nil
end

local filtro = { cat = 'todos', tipo = '', serie = '', classe = '', ordem = 'nome' }
local variante = { enc = 0, qual = 0 } -- encantamento e qualidade da peca entregue
local carregando = false

local function combo(id)
    return janela:recursiveGetChildById(id)
end

local function preencherCombo(c, opcoes)
    carregando = true
    c:clearOptions()
    for _, o in ipairs(opcoes) do
        c:addOption(o[2], o[1])
    end
    c:setCurrentIndex(1)
    carregando = false
end

-- Tipos existentes na categoria atual (subfiltro "tipo").
local function atualizarTipos()
    local vistos, opcoes = {}, { { '', 'Todos os tipos' } }
    for _, it in ipairs(itens) do
        if (filtro.cat == 'todos' or it.cat == filtro.cat) and it.tipo ~= '' and not vistos[it.tipo] then
            vistos[it.tipo] = true
            opcoes[#opcoes + 1] = { it.tipo, it.tipo:gsub('_', ' ') }
        end
    end
    table.sort(opcoes, function(a, b)
        return a[1] == '' or (b[1] ~= '' and a[2] < b[2])
    end)
    preencherCombo(combo('tipo'), opcoes)
    filtro.tipo = ''
end

local function detalhe(it)
    local p = {}
    if it.tier then p[#p + 1] = string.format('T%d  |  PI %d  |  nivel %d', it.tier, it.pi, it.nivel) end
    if it.atk > 0 then p[#p + 1] = 'Atq ' .. it.atk end
    if it.df > 0 then p[#p + 1] = 'Def ' .. it.df end
    if it.arm > 0 then p[#p + 1] = 'Arm ' .. it.arm end
    if it.peso > 0 then p[#p + 1] = string.format('%.1f oz', it.peso / 100) end
    p[#p + 1] = it.cat .. (it.tipo ~= '' and (' / ' .. it.tipo:gsub('_', ' ')) or '')
    if it.serie ~= '' then p[#p + 1] = it.serie end
    if it.classe ~= '' then p[#p + 1] = nomesClasses(it.classe) end
    p[#p + 1] = 'id ' .. it.id
    return table.concat(p, '  |  ')
end

local function quantidade()
    local q = tonumber(janela:getChildById('qtd'):getText()) or 1
    return math.max(1, math.min(100, math.floor(q)))
end

local function pegar(it)
    if not g_game.isOnline() then
        return
    end
    -- cada peca aceita um limite (servidor): o que passar dele vai sem a variante
    local enc = math.min(variante.enc, it.enc or 0)
    local qual = math.min(variante.qual, it.qual or 0)
    g_game.talk(string.format('/itensdar %d %d %d %d', it.id, quantidade(), enc, qual))
end

local function passa(it, busca)
    if filtro.cat ~= 'todos' and it.cat ~= filtro.cat then return false end
    if filtro.tipo ~= '' and it.tipo ~= filtro.tipo then return false end
    if filtro.serie ~= '' and it.serie ~= filtro.serie then return false end
    if filtro.classe ~= '' and not temClasse(it.classe, filtro.classe) then return false end
    if busca ~= '' then
        local alvo = (it.nome .. ' ' .. it.id .. ' ' .. it.tipo .. ' ' .. it.serie .. ' ' .. it.classe .. ' ' .. nomesClasses(it.classe)):lower()
        for palavra in busca:gmatch('%S+') do
            if not alvo:find(palavra, 1, true) then return false end
        end
    end
    return true
end

function atualizar()
    if not janela then return end
    local busca = janela:recursiveGetChildById('busca'):getText():lower()
    local visiveis = {}
    for _, it in ipairs(itens) do
        if passa(it, busca) then
            visiveis[#visiveis + 1] = it
        end
    end
    local o = filtro.ordem
    table.sort(visiveis, function(a, b)
        if o == 'nome' then
            if a.nome ~= b.nome then return a.nome < b.nome end
        elseif o == 'peso' then
            if a.peso ~= b.peso then return a.peso < b.peso end
        elseif o ~= 'id' then
            local x, y = a[o] or 0, b[o] or 0
            if x ~= y then return x > y end
        end
        return a.id < b.id
    end)

    lista:destroyChildren()
    for i, it in ipairs(visiveis) do
        if i > MAX_LINHAS then break end
        local linha = g_ui.createWidget('DevItemLinha', lista)
        linha:getChildById('icone'):setItemId(it.id)
        linha:getChildById('nome'):setText(it.nome)
        linha:getChildById('detalhe'):setText(detalhe(it))
        linha:getChildById('pegar').onClick = function() pegar(it) end
        linha.onDoubleClick = function() pegar(it) end
    end
    janela:getChildById('contagem'):setText(#visiveis .. ' item(ns)' .. (#visiveis > MAX_LINHAS and (' (mostrando ' .. MAX_LINHAS .. ')') or ''))
end

function aoMudarFiltro()
    if carregando or not janela then return end
    local function valor(id, padrao)
        local c = combo(id)
        return c:getCurrentOption().data or padrao
    end
    filtro.tipo = valor('tipo', '')
    filtro.serie = valor('serie', '')
    filtro.classe = valor('classe', '')
    filtro.ordem = valor('ordem', 'nome')
    atualizar()
end

function aoMudarVariante()
    if carregando or not janela then return end
    variante.enc = combo('encantamento'):getCurrentOption().data or 0
    variante.qual = combo('qualidade'):getCurrentOption().data or 0
end

local function escolherCategoria(cat)
    filtro.cat = cat
    for c, b in pairs(botoesCategoria) do
        b:setOn(c == cat)
    end
    atualizarTipos()
    atualizar()
end

-- Identidade visual: uma linha por tier e tipo, com todas as combinacoes validas. Devolve { {id, texto da peca}, ... } por linha.
function linhasDeCombinacoes()
    local V = modules.game_inventario.VisualItens
    local linhas = {}
    for t = 1, #V.tiers do
        local maior = t >= V.tierEncanta and #V.encantamentos or 0
        for e = 0, maior do
            local linha = {}
            for q = 0, #V.qualidades do
                linha[#linha + 1] = { V.exemplos.peca[t], (e > 0 and 'e' .. e or '') .. (q > 0 and 'q' .. q or '') }
            end
            linha[#linha + 1] = { V.exemplos.recurso[t][e + 1], '' }
            if e == 0 then
                linha[#linha + 1] = { V.exemplos.ferramenta[t], '' }
                linha[#linha + 1] = { V.exemplos.acessorio[t], '' }
            end
            linhas[#linhas + 1] = linha
        end
    end
    return linhas
end

function combinacoes()
    local w = g_ui.createWidget('DevCombinacoes', rootWidget)
    w:getChildById('fechar').onClick = function() w:destroy() end
    local c = w:getChildById('tamanho')
    local function pintar(lado)
        local grade, total = w:getChildById('grade'), 0
        grade:destroyChildren()
        for _, linha in ipairs(linhasDeCombinacoes()) do
            local l = g_ui.createWidget('DevCombinacaoLinha', grade)
            l:getLayout():setCellSize({ width = lado + 2, height = lado + 2 })
            l:setHeight(lado + 2)
            for _, x in ipairs(linha) do
                local i = g_ui.createWidget('DevCombinacao', l)
                i:setSize({ width = lado, height = lado })
                i:setItemId(x[1])
                modules.game_inventario.marcarJanela(i, x[2])
                total = total + 1
            end
        end
        w:getChildById('contagem'):setText(total .. ' combinacoes')
    end
    c:addOption('34 px', 34)
    c:addOption('64 px', 64)
    c.onOptionChange = function(_, _, lado) pintar(lado) end
    pintar(34)
    w:raise()
    w:focus()
    return w
end

local function construirCategorias()
    local painel = janela:getChildById('categorias')
    painel:destroyChildren()
    botoesCategoria = {}
    for _, par in ipairs(CATEGORIAS) do
        local b = g_ui.createWidget('DevFiltroBotao', painel)
        b:setText(par[2])
        b.onClick = function() escolherCategoria(par[1]) end
        botoesCategoria[par[1]] = b
    end
end

local function abrir(dados)
    itens = dados.itens or {}
    for _, it in ipairs(itens) do
        it.nome = it.nome or ('item ' .. it.id)
    end
    preencherCombo(combo('serie'), SERIES)
    preencherCombo(combo('classe'), CLASSES)
    preencherCombo(combo('ordem'), ORDENS)
    preencherCombo(combo('encantamento'), ENCANTAMENTOS)
    preencherCombo(combo('qualidade'), QUALIDADES)
    variante = { enc = 0, qual = 0 }
    filtro = { cat = 'todos', tipo = '', serie = '', classe = '', ordem = 'nome' }
    janela:recursiveGetChildById('busca'):setText('')
    escolherCategoria('todos')
    janela:show()
    janela:raise()
    janela:focus()
end

local function aoReceber(protocolo, opcode, dados)
    if type(dados) == 'table' and dados.acao == 'abrir' then
        abrir(dados)
    end
end

function fechar()
    if janela then
        janela:hide()
    end
end

function init()
    janela = g_ui.displayUI('devitens')
    janela:hide()
    lista = janela:getChildById('lista')
    construirCategorias()
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = fechar })
end

function terminate()
    disconnect(g_game, { onGameEnd = fechar })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
end
