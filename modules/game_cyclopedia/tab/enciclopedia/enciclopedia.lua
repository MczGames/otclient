-- Enciclopédia de Eryndor: abas Itens e Quests. Os dados fixos vêm de dados_enciclopedia.lua (mmo-jjk
-- tools/assets/gerar_enciclopedia.py) e o andamento das quests, do servidor (opcode estendido 132 v1, docs/protocolo.md).
local OPCODE = 132
local ESTADO = { [0] = { 'Não iniciada', '#9fa6b2' }, [1] = { 'Em andamento', '#f2c14e' }, [2] = { 'Concluída', '#7fd18a' } }
local TIPO = { principal = 'Principal', secundaria = 'Secundária', contrato = 'Contratos', grupo = 'Grupo', raid = 'Raid' }
local COR_RARIDADE = { ['Comum'] = '#d9d9e6', ['Incomum'] = '#7fd18a', ['Raro'] = '#6fa8ff', ['Muito raro'] = '#d59bff' }
local NOME_CLASSE = { 'Guerreiro', 'Feiticeiro', 'Arqueiro', 'Guardião' }
local SEM_CLASSE = 'Todas as classes'
local SEM_TIER = 'Todos os tiers'
local MAX_TIER = 8
local MAX_DROPS = 14

local UI = nil
local porId = nil
local categoria, buscaTexto, classe, soMeuNivel, tier = 'todos', '', SEM_CLASSE, false, SEM_TIER
local itemAberto = nil
local andamento, questAberta, filtroQuest = {}, nil, 'todas'

local function indice()
    if not porId then
        porId = {}
        for _, it in ipairs(EnciclopediaItens) do
            porId[it.id] = it
        end
    end
    return porId
end

local function vivo()
    return UI and not UI:isDestroyed()
end

local function questPorId(id)
    for _, q in ipairs(EnciclopediaQuests) do
        if q.id == id then
            return q
        end
    end
end

-- ---------------------------------------------------------------- peças da página

local function texto(pai, s, cor, estilo)
    local w = g_ui.createWidget(estilo or 'EncTexto', pai)
    w:setText(s)
    if cor then
        w:setColor(cor)
    end
    return w
end

local function titulo(pai, s)
    return texto(pai, s, nil, 'EncTitulo')
end

local function campo(pai, rotulo, valor)
    if valor and valor ~= '' then
        local w = g_ui.createWidget('EncTexto', pai)
        w:setColoredText(string.format('{%s =, #f2c14e}{ %s, #ffffff}', rotulo, (tostring(valor):gsub('[{}]', ''))))
    end
end

local function iconeDeItem(pai, id, qtd)
    local w = g_ui.createWidget('EncIcone', pai)
    local it = indice()[id]
    w:getChildById('item'):setItemId(id)
    w:getChildById('qtd'):setText(qtd and qtd > 1 and tostring(qtd) or '')
    w:setTooltip(it and it.nome or '')
    if it then
        w.onClick = function()
            Cyclopedia.abrirItem(id)
        end
    end
    return w
end

-- Faixa de ícones que quebra em linhas.
local function faixa(pai, quantos)
    local w = g_ui.createWidget('EncFaixa', pai)
    local porLinha = math.max(1, math.floor((pai:getWidth() - 30) / 44))
    w:setHeight(math.ceil(quantos / porLinha) * 44)
    return w
end

local function limpar(painel)
    painel:destroyChildren()
    local barra = painel:getParent():getChildById(painel:getId() .. 'Barra')
    if barra then
        barra:setValue(0)
    end
end

-- ---------------------------------------------------------------- itens

local function ondeConseguir(p, it)
    titulo(p, 'Onde conseguir')
    local algo = false
    for _, l in ipairs(it.loja or {}) do
        texto(p, string.format('Compra: %s, por %d de ouro', l[1], l[2]))
        algo = true
    end
    for _, linha in ipairs(it.coleta or {}) do
        texto(p, linha)
        algo = true
    end
    -- do que o item e feito na estacao: cada material abre a ficha dele (e dali o recurso bruto, com o Marcar no mapa)
    if it.feito and #it.feito > 0 then
        texto(p, 'Feito de (clique no material para ver a ficha):', '#f2c14e')
        local f = faixa(p, #it.feito)
        for _, x in ipairs(it.feito) do
            iconeDeItem(f, x[1], x[2])
        end
    end
    -- onde coletar: circulos verdes no minimapa e no mapa (game_coleta/onde_coletar.lua), em volta dos pontos ou dos bichos de caca
    local marcas = modules.game_coleta
    if it.mapa and #it.mapa > 0 and marcas and marcas.marcarRecurso then
        local b = g_ui.createWidget('EncBotao', p)
        local function rotulo()
            b:setText(marcas.recursoMarcado() == it.id and 'Tirar as marcas do mapa' or 'Marcar no mapa')
        end
        rotulo()
        b:setTooltip('Marca com círculos verdes, no minimapa e no mapa, as regiões onde se coleta ou se esfola este recurso.')
        b.onClick = function()
            if marcas.recursoMarcado() == it.id then
                marcas.limparMarcas()
                rotulo()
            else
                Cyclopedia.mostrarNoMapa(marcas.marcarRecurso(it.id, it.nome, it.mapa))
            end
        end
    end
    for _, id in ipairs(it.quests or {}) do
        local q = questPorId(id)
        if q then
            local w = texto(p, 'Quest: ' .. q.nome .. '  (ver)', '#9fc3ff', 'EncLink')
            w.onClick = function()
                Cyclopedia.abrirQuest(id)
            end
            algo = true
        end
    end
    for i, d in ipairs(it.drops or {}) do
        if i > MAX_DROPS then
            texto(p, string.format('e mais %d monstros.', #it.drops - MAX_DROPS), '#9fa6b2')
            break
        end
        local w = g_ui.createWidget('EncMonstro', p)
        if d[2] > 0 then
            w:getChildById('criatura'):setOutfit({ type = d[2] })
        end
        w:getChildById('nome'):setText(d[1])
        local r = w:getChildById('raridade')
        r:setText(d[3])
        r:setColor(COR_RARIDADE[d[3]] or '#ffffff')
        algo = true
    end
    if not algo then
        texto(p, 'Ainda não disponível no jogo.', '#9fa6b2')
    end
    if it.venda then
        texto(p, string.format('Venda ao armeiro: %d de ouro', it.venda), '#9fa6b2')
    end
end

local function mostrarItem(id)
    local it = vivo() and UI.detalhe and indice()[id]
    if not it then
        return
    end
    itemAberto = id
    local p = UI.detalhe
    limpar(p)
    local topo = g_ui.createWidget('EncTopoItem', p)
    topo:getChildById('quadro'):getChildById('item'):setItemId(id)
    topo:getChildById('nome'):setText(it.nome)
    campo(p, 'Tier', it.tier and string.format('T%d %s', it.tier, EnciclopediaTiers[it.tier]) or nil)
    campo(p, 'Encantamento', it.enc)
    campo(p, 'Poder do item', it.pi)
    campo(p, 'Profissão', it.prof)
    campo(p, 'Durabilidade', it.dur)
    campo(p, 'Level', it.nivel and it.nivel > 0 and it.nivel or nil)
    campo(p, 'Classe', it.classes)
    if it.atr and #it.atr > 0 then
        texto(p, 'Atributos =', '#f2c14e')
        for _, a in ipairs(it.atr) do
            texto(p, '    ' .. a[1] .. ': ' .. a[2])
        end
    end
    campo(p, 'Peso', it.peso)
    campo(p, 'Descrição', it.desc)
    ondeConseguir(p, it)
    for _, w in ipairs(UI.lista:getChildren()) do
        w:setOn(w.idItem == id)
    end
end

-- "Como ler um item": os mesmos icones do jogo, um por nivel. Cada exemplo e { id, texto da peca, nome, quantidade }.
local function exemplos(p, frase, lista)
    texto(p, frase)
    local f = g_ui.createWidget('EncExemplos', p)
    local porLinha = math.max(1, math.floor((p:getWidth() - 30) / 66))
    f:setHeight(math.ceil(#lista / porLinha) * 58)
    for _, e in ipairs(lista) do
        local w = g_ui.createWidget('EncExemplo', f)
        local item = w:getChildById('item')
        item:setItemId(e[1])
        if e[4] then
            item:setItemCount(e[4])
        end
        modules.game_inventario.marcarJanela(item, e[2])
        w:getChildById('nome'):setText(e[3])
    end
end

local function mostrarLegenda()
    local V = vivo() and UI.detalhe and modules.game_inventario and modules.game_inventario.VisualItens
    if not V then
        return
    end
    itemAberto = nil
    for _, w in ipairs(UI.lista:getChildren()) do
        w:setOn(false)
    end
    local p, t, e = UI.detalhe, V.textos, V.exemplos
    limpar(p)
    titulo(p, t.legenda)
    local tiers, qualidades, encantamentos, raridades = {}, {}, {}, {}
    for n, v in ipairs(V.tiers) do
        tiers[n] = { e.peca[n], '', 'T' .. n }
    end
    for n = 0, #V.qualidades do
        qualidades[n + 1] = { e.peca[V.tierEncanta], n > 0 and 'q' .. n or '', V.qualidades[n].nome }
    end
    for n, v in ipairs(V.encantamentos) do
        encantamentos[n] = { e.peca[V.tierEncanta], 'e' .. n, v.nome }
    end
    for n, v in ipairs(V.raridades) do
        raridades[n] = { e.peca[2], 'r' .. n, v.nome }
    end
    exemplos(p, t.legenda_tier, tiers)
    exemplos(p, t.legenda_qualidade, qualidades)
    exemplos(p, t.legenda_sem_qualidade, { { e.recurso[V.tierEncanta][1], '', '' }, { e.ferramenta[V.tierEncanta], '', '' }, { e.acessorio[V.tierEncanta], '', '' } })
    exemplos(p, string.format(t.legenda_encantamento, V.tierEncanta), encantamentos)
    exemplos(p, t.legenda_raridade, raridades)
    exemplos(p, t.legenda_refino, { { e.peca[2], 'f5', '' }, { e.recurso[V.tierEncanta][1], '', '', 37 } })
    exemplos(p, t.legenda_durabilidade, { { e.ferramenta[1], 'd24', '' } })
    exemplos(p, t.legenda_sem_tier, { { e.semTier, '', '' } })
end

local function serve(it, nivel)
    if categoria ~= 'todos' and it.cat ~= categoria then
        return false
    elseif buscaTexto ~= '' and not it.nome:lower():find(buscaTexto, 1, true) then
        return false
    elseif tier ~= SEM_TIER and 'T' .. (it.tier or 0) ~= tier then
        return false
    elseif classe ~= SEM_CLASSE and it.classes and it.classes ~= '' and it.classes ~= 'Todas' and not it.classes:find(classe, 1, true) then
        return false
    end
    return not soMeuNivel or (it.nivel or 0) <= nivel
end

local function listarItens()
    if not vivo() or not UI.lista then
        return
    end
    limpar(UI.lista)
    local jogador = g_game.getLocalPlayer()
    local nivel, primeiro, achou = jogador and jogador:getLevel() or 1, nil, false
    for _, it in ipairs(EnciclopediaItens) do
        if serve(it, nivel) then
            local w = g_ui.createWidget('EncLinhaItem', UI.lista)
            w.idItem = it.id
            w:getChildById('item'):setItemId(it.id)
            w:getChildById('nome'):setText(it.nome)
            local info = (it.nivel or 0) > 0 and ('Level ' .. it.nivel) or ''
            if it.classes and it.classes ~= '' then
                info = info .. (info ~= '' and '  |  ' or '') .. it.classes
            end
            w:getChildById('info'):setText(info)
            w.onClick = function()
                mostrarItem(it.id)
            end
            primeiro = primeiro or it.id
            achou = achou or it.id == itemAberto
        end
    end
    if primeiro then
        mostrarItem(achou and itemAberto or primeiro)
    else
        texto(UI.lista, 'Nenhum item com esse filtro.', '#9fa6b2')
        limpar(UI.detalhe)
    end
end

local function escolherCategoria(chave)
    categoria = chave
    for _, w in ipairs(UI.categorias:getChildren()) do
        w:setOn(w.chave == chave)
    end
    listarItens()
end

function showItens()
    UI = g_ui.loadUI('enciclopedia_itens', contentContainer)
    UI:show()
    local cats = { { 'todos', 'Todos' } }
    for _, c in ipairs(EnciclopediaCategorias) do
        cats[#cats + 1] = c
    end
    for _, c in ipairs(cats) do
        local b = g_ui.createWidget('EncCategoria', UI.categorias)
        b.chave = c[1]
        b:setText(c[2])
        b.onClick = function()
            escolherCategoria(c[1])
        end
    end
    local inventario = modules.game_inventario
    UI.legenda:setVisible(inventario ~= nil and inventario.identidadeLigada ~= nil and inventario.identidadeLigada())
    UI.legenda:setText(inventario and inventario.VisualItens and inventario.VisualItens.textos.legenda or '')
    UI.legenda.onClick = mostrarLegenda
    UI.busca:setText(buscaTexto)
    UI.busca.onTextChange = function(_, s)
        buscaTexto = s:lower()
        listarItens()
    end
    UI.classe:addOption(SEM_CLASSE)
    for _, c in ipairs(NOME_CLASSE) do
        UI.classe:addOption(c)
    end
    UI.classe:setCurrentOption(classe, true)
    UI.classe.onOptionChange = function(_, s)
        classe = s
        listarItens()
    end
    UI.tier:addOption(SEM_TIER)
    for t = 1, MAX_TIER do
        UI.tier:addOption('T' .. t)
    end
    UI.tier:setCurrentOption(tier, true)
    UI.tier.onOptionChange = function(_, s)
        tier = s
        listarItens()
    end
    UI.meuNivel:setChecked(soMeuNivel)
    UI.meuNivel.onCheckChange = function(_, v)
        soMeuNivel = v
        listarItens()
    end
    escolherCategoria(categoria)
end

-- Abre a ficha do item (ícones de recompensa das quests).
function Cyclopedia.abrirItem(id)
    if not indice()[id] then
        return
    end
    categoria, buscaTexto, classe, soMeuNivel, itemAberto, tier = indice()[id].cat, '', SEM_CLASSE, false, id, SEM_TIER
    if not Cyclopedia.openTab('items') and vivo() and UI.lista then
        escolherCategoria(categoria)
    end
end

-- ---------------------------------------------------------------- quests

local function pedirAndamento()
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 pedir')
    end
end

local function etapaDe(q, i)
    local a = andamento[q.id]
    local e = a and a[i]
    return e and tonumber(e[1]) or 0, e and e[2] or ''
end

-- Estado da quest inteira e quantas etapas já foram feitas.
local function estadoDe(q)
    local feitas, alguma = 0, false
    for i in ipairs(q.etapas) do
        local e = etapaDe(q, i)
        feitas = feitas + (e == 2 and 1 or 0)
        alguma = alguma or e > 0
    end
    if feitas == #q.etapas then
        return 2, feitas
    end
    return alguma and 1 or 0, feitas
end

local function aparece(q)
    if next(andamento) ~= nil and not andamento[q.id] then
        return false
    end
    local e = estadoDe(q)
    return filtroQuest == 'todas' or (filtroQuest == 'andamento' and e == 1) or (filtroQuest == 'novas' and e == 0) or
        (filtroQuest == 'feitas' and e == 2)
end

local function recompensas(p, lista)
    if not lista or #lista == 0 then
        return
    end
    texto(p, 'Recompensa:', '#f2c14e')
    local soltos = {} -- itens que todo mundo ganha, numa linha só
    for _, g in ipairs(lista) do
        if g.t then
            texto(p, '    ' .. g.t)
        end
        if g.ids and #g.ids == 1 and not g.t then
            soltos[#soltos + 1] = { g.ids[1], g.q }
        elseif g.ids then
            local f = faixa(p, #g.ids)
            for _, id in ipairs(g.ids) do
                iconeDeItem(f, id, g.q)
            end
        end
    end
    if #soltos > 0 then
        local f = faixa(p, #soltos)
        for _, x in ipairs(soltos) do
            iconeDeItem(f, x[1], x[2])
        end
    end
end

local function botaoIr(p, pos, nome)
    local b = g_ui.createWidget('EncBotao', p)
    b:setText('Ir até ' .. nome)
    b.onClick = function()
        hide()
        IrAndando.ir({ x = pos[1], y = pos[2], z = pos[3] })
    end
end

local function mostrarQuest(id)
    local q = vivo() and UI.detalheQuest and questPorId(id)
    if not q then
        return
    end
    questAberta = id
    local p = UI.detalheQuest
    limpar(p)
    local estado, feitas = estadoDe(q)
    titulo(p, q.nome)
    texto(p, string.format('%s  (%d de %d etapas)', ESTADO[estado][1], feitas, #q.etapas), ESTADO[estado][2])
    campo(p, 'Tipo', TIPO[q.tipo] or q.tipo)
    campo(p, 'Level', q.nivel)
    campo(p, 'Começa com', q.npc)
    texto(p, q.resumo, '#d9cfa8')
    if q.pos then
        botaoIr(p, q.pos, q.npc)
    end
    for i, e in ipairs(q.etapas) do
        local ee, andando = etapaDe(q, i)
        g_ui.createWidget('HorizontalSeparator', p):setMarginTop(8)
        local cab = string.format('%d. %s', i, e.titulo)
        if e.nivel then
            cab = cab .. string.format('  (level %d)', e.nivel)
        end
        texto(p, cab, ESTADO[ee][2], 'EncSubtitulo')
        if ee == 2 then
            texto(p, 'Concluída', ESTADO[2][2])
        end
        if e.npc then
            campo(p, 'Com', e.npc)
        end
        for _, o in ipairs(e.obj or {}) do
            texto(p, '- ' .. o, ee == 2 and '#9fa6b2' or '#ffffff')
        end
        if ee == 1 and andando ~= '' then
            texto(p, 'Andamento: ' .. andando, '#f2c14e')
        end
        if e.pos and ee ~= 2 then
            botaoIr(p, e.pos, e.npc)
        end
        recompensas(p, e.ganha)
    end
    for _, w in ipairs(UI.listaQuests:getChildren()) do
        w:setOn(w.idQuest == id)
    end
end

local function listarQuests()
    if not vivo() or not UI.listaQuests then
        return
    end
    limpar(UI.listaQuests)
    local primeiro, achou = nil, false
    for _, q in ipairs(EnciclopediaQuests) do
        if aparece(q) then
            local estado, feitas = estadoDe(q)
            local w = g_ui.createWidget('EncLinhaQuest', UI.listaQuests)
            w.idQuest = q.id
            w:getChildById('nome'):setText(q.nome)
            w:getChildById('marca'):setBackgroundColor(ESTADO[estado][2])
            w:getChildById('info'):setText(string.format('%s  |  level %d  |  %d/%d', TIPO[q.tipo] or q.tipo, q.nivel, feitas, #q.etapas))
            w.onClick = function()
                mostrarQuest(q.id)
            end
            primeiro = primeiro or q.id
            achou = achou or q.id == questAberta
        end
    end
    if primeiro then
        mostrarQuest(achou and questAberta or primeiro)
    else
        texto(UI.listaQuests, 'Nenhuma quest com esse filtro.', '#9fa6b2')
        limpar(UI.detalheQuest)
    end
end

function showQuests()
    UI = g_ui.loadUI('enciclopedia_quests', contentContainer)
    UI:show()
    for _, f in ipairs({ { 'todas', 'Todas' }, { 'andamento', 'Em andamento' }, { 'novas', 'Não iniciadas' }, { 'feitas', 'Concluídas' } }) do
        UI.filtro:addOption(f[2], f[1])
        if f[1] == filtroQuest then
            UI.filtro:setCurrentOptionByData(f[1], true)
        end
    end
    UI.filtro.onOptionChange = function(_, _, dado)
        filtroQuest = dado
        listarQuests()
    end
    listarQuests()
    pedirAndamento()
end

function Cyclopedia.abrirQuest(id)
    questAberta, filtroQuest = id, 'todas'
    if not Cyclopedia.openTab('quests') and vivo() and UI.listaQuests then
        listarQuests()
    end
end

local function aoReceber(_, _, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'quests' or type(msg.quests) ~= 'table' then
        return
    end
    andamento = {}
    for _, q in ipairs(msg.quests) do
        andamento[tonumber(q.id) or 0] = q.etapas
    end
    listarQuests()
end

function Cyclopedia.iniciarEnciclopedia()
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
end

function Cyclopedia.terminarEnciclopedia()
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
end

-- Outro personagem: o andamento é dele.
function Cyclopedia.esquecerAndamento()
    andamento = {}
end
