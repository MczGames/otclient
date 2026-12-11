-- Cofre das cidades (pedido do Robson em 11/12/2026, no jeito do Banco do Albion): janela grande à esquerda, aberta pelo servidor
-- quando o jogador usa o baú de uma cidade (mmo-jjk: datapack lib/core/cofre_cidade.lua; opcode estendido 145 v1, docs/protocolo.md).
-- O servidor manda a lista inteira do Cofre, em partes; aqui ficam a busca por nome, os filtros de tier e categoria, a grade de 5
-- colunas, o valor estimado, a barra de peso e os botões Mover Tudo, Reparar Tudo, Classificar e Empilhar (também no menu Ações).
-- Atalhos com a janela aberta: botão direito num item do inventário guarda no Cofre (game_inventario/inventario.lua, cliqueDireito);
-- botão direito num item do Cofre devolve ao inventário; arrastar de uma janela para a outra faz o mesmo. Shift + clique num item do
-- Cofre abre o Olhar, e o mouse parado em cima mostra a dica (game_olharitem/dica.lua, widget.cofreOlhar).
-- O seletor mostra os Cofres das outras cidades só para ver: guardar e tirar, só no Cofre onde o jogador está.
-- Cliente -> servidor: "1 ver <cofre>", "1 depositar <índice> <id>", "1 retirar <índice> <id>", "1 tudo", "1 reparar <custo>",
-- "1 classificar", "1 empilhar", "1 olhar <índice> <id>" e "1 fechar".

local OPCODE = 145
local ID_INVENTARIO = 14
local ID_BAU = 3497
local MAX_TIER = 8
local FILTROS = {
    { 'todos', 'Categoria' }, { 'arma', 'Armas' }, { 'armadura', 'Armaduras' }, { 'acessorio', 'Acessórios' },
    { 'consumivel', 'Consumíveis' }, { 'recurso', 'Recursos' }, { 'ferramenta', 'Ferramentas' }, { 'outro', 'Outros' },
}
local VERMELHO, DOURADO, VERDE = '#ff6a55', '#f2c14e', '#8fd16a'

local janela = nil
local dados = nil      -- cabeçalho do último estado
local itens = {}       -- itens do Cofre mostrado, já com as partes juntas: { i, id, n, p }
local novos = nil      -- partes chegando
local widgets = {}     -- quadros da grade (reaproveitados)
local filtro, filtroTier, busca = 'todos', 0, ''
local eventoAviso = nil
local montando = false -- preenchendo os combos: a troca de opção não vira pedido

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

local function inventario()
    return modules.game_inventario
end

function aberta()
    return janela ~= nil and janela:isVisible()
end

-- 1234567 -> "1.234.567"
local function milhar(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local r
    repeat
        s, r = s:gsub('^(%d+)(%d%d%d)', '%1.%2')
    until r == 0
    return s
end

-- peso do motor (centésimos) -> "1.119,8"
local function peso(c)
    c = math.floor(tonumber(c) or 0)
    local inteiro, decimo = math.floor(c / 100), math.floor((c % 100) / 10)
    return decimo > 0 and string.format('%s,%d', milhar(inteiro), decimo) or milhar(inteiro)
end

function mostrarAviso(texto, cor)
    if not janela then
        return
    end
    local rotulo = janela:getChildById('aviso')
    rotulo:setText(texto or '')
    rotulo:setColor(cor or DOURADO)
    rotulo:setHeight((texto and texto ~= '') and 28 or 0)
    if eventoAviso then
        removeEvent(eventoAviso)
    end
    eventoAviso = scheduleEvent(function()
        eventoAviso = nil
        if janela then
            janela:getChildById('aviso'):setText('')
            janela:getChildById('aviso'):setHeight(0)
        end
    end, 7000)
end

-- ------------------------------------------------------------------ filtros
local function passa(e)
    local inv = inventario()
    if filtro ~= 'todos' then
        local cat = inv and inv.CategoriasItens and inv.CategoriasItens[e.id] or 'outro'
        if cat ~= filtro then
            return false
        end
    end
    if filtroTier > 0 and not (inv and inv.TiersItens and inv.TiersItens[e.id] == filtroTier) then
        return false
    end
    if busca ~= '' then
        local nome = inv and inv.nomeDoItemParaBusca and inv.nomeDoItemParaBusca(e.id) or ''
        if not nome:find(busca, 1, true) then
            return false
        end
    end
    return true
end

-- ------------------------------------------------------------------ grade
local function soVer()
    return dados ~= nil and dados.so_ver == true
end

local function retirar(w)
    local e = w.cofre
    if e and not soVer() then
        enviar(string.format('retirar %d %d', e.i, e.id))
    end
end

local function olhar(w)
    local e = w.cofre
    if e then
        enviar(string.format('olhar %d %d', e.i, e.id))
    end
end

-- Item arrastado do inventário (conteiner 14) e solto no Cofre: guarda.
local function guardarArrastado(arrastado)
    local item = arrastado and arrastado.currentDragThing
    if not item or not item.isItem or not item:isItem() or not aberta() then
        return false
    end
    return aoCliqueDireitoNoInventario(item, true)
end

-- O mouse esta sobre o inventário (o painel do HUD ou a janela do conteiner 14)?
local function sobreInventario(posMouse)
    local inv = inventario()
    local painel = inv and inv.painelDoInventario and inv.painelDoInventario()
    local c = g_game.getContainer(ID_INVENTARIO)
    local alvos = { painel, c and c.window }
    for _, filho in ipairs(rootWidget:recursiveGetChildrenByPos(posMouse)) do
        local w = filho
        while w do
            for _, a in pairs(alvos) do
                if a and w == a then
                    return true
                end
            end
            w = w:getParent()
        end
    end
    return false
end

local function criarQuadro(grade)
    local w = g_ui.createWidget('CofreItem', grade)
    w.onMouseRelease = function(self, posMouse, botao)
        if not self:containsPoint(posMouse) then
            return false
        end
        if botao == MouseRightButton and g_keyboard.getModifiers() == KeyboardNoModifier then
            retirar(self)
            return true
        end
        if botao == MouseLeftButton and g_keyboard.isShiftPressed() then
            olhar(self)
            return true
        end
        return false
    end
    w.onDragEnter = function(self, posMouse)
        if not self.cofre or soVer() then
            return false
        end
        UIDragIcon:display(self:getItem())
        self.currentDragThing = nil -- nada de mover um item de verdade: o servidor faz
        return true
    end
    w.onDragLeave = function(self, solto, posMouse)
        UIDragIcon:hide()
        if self.cofre and posMouse and sobreInventario(posMouse) then
            retirar(self)
        end
        return true
    end
    w.onDrop = function(self, arrastado, posMouse)
        return guardarArrastado(arrastado)
    end
    -- dica do mouse: o servidor responde pelo Olhar (opcode 129), e a dica pega a resposta
    w.cofreOlhar = function()
        olhar(w)
    end
    return w
end

local function pintarQuadro(w, e)
    w.cofre = e
    local n = math.max(1, tonumber(e.n) or 1)
    local item = Item.create(e.id, n)
    if item.setTooltip then
        item:setTooltip(e.p or '')
    end
    w:setItem(item)
    -- o segundo argumento do Item.create nao vira a quantidade da pilha: sem isto o quadro mostra a pilha sem o numero
    w:setItemCount(n)
    w:setTooltip('')
    w:show()
end

local function pintarGrade()
    if not janela then
        return
    end
    local grade = janela:getChildById('grade')
    local lista = {}
    for _, e in ipairs(itens) do
        if passa(e) then
            lista[#lista + 1] = e
        end
    end
    for k, e in ipairs(lista) do
        widgets[k] = widgets[k] or criarQuadro(grade)
        pintarQuadro(widgets[k], e)
    end
    for k = #lista + 1, #widgets do
        widgets[k].cofre = nil
        widgets[k]:hide()
    end
    local vazio = janela:getChildById('vazio')
    if #itens == 0 then
        vazio:setText(soVer() and tr('Este Cofre está vazio.') or
            tr('O Cofre está vazio.\nBotão direito num item do inventário guarda aqui.'))
    elseif #lista == 0 then
        vazio:setText(tr('Nenhum item com esse filtro.'))
    else
        vazio:setText('')
    end
end

-- ------------------------------------------------------------------ cabeçalho e rodapé
local function pintarSeletor()
    local seletor = janela:getChildById('seletor')
    montando = true
    seletor:clearOptions()
    for _, c in ipairs(type(dados.cofres) == 'table' and dados.cofres or {}) do
        local texto = string.format('%s (%d)', tostring(c.nome), tonumber(c.qtd) or 0)
        if c.aqui then
            texto = texto .. '  -  ' .. tr('você está aqui')
        end
        seletor:addOption(texto, c.id)
    end
    seletor:setCurrentOptionByData(dados.cofre, true)
    montando = false
end

local function pintarCabecalho()
    janela:getChildById('icone'):setItemId(ID_BAU)
    janela:getChildById('titulo'):setText(tostring(dados.nome or tr('Cofre')))
    local sub = janela:getChildById('subtitulo')
    if soVer() then
        sub:setText(tr('Só para ver: vá até este Cofre para guardar ou tirar.'))
        sub:setColor(VERMELHO)
    else
        sub:setText(tr('%d item(ns) guardado(s)', tonumber(dados.total) or #itens))
        sub:setColor('#9fa6b2')
    end
    pintarSeletor()
end

local function pintarRodape()
    janela:getChildById('valor'):setText(tr('Valor est. de mercado: %s de ouro', milhar(dados.valor)))
    local barra = janela:getChildById('peso')
    local atual, maximo = tonumber(dados.peso) or 0, math.max(1, tonumber(dados.peso_max) or 1)
    barra:setPercent(math.min(100, math.floor(100 * atual / maximo)))
    barra:setText(string.format('%s / %s oz', peso(atual), peso(maximo)))
    barra:setTooltip(tr('Peso guardado neste Cofre e o máximo que ele aguenta'))
    local bloqueado = soVer()
    for _, id in ipairs({ 'moverTudo', 'repararTudo', 'classificar', 'empilhar' }) do
        janela:recursiveGetChildById(id):setEnabled(not bloqueado)
    end
    local r = type(dados.reparo) == 'table' and dados.reparo or {}
    local reparar = janela:recursiveGetChildById('repararTudo')
    if (tonumber(r.n) or 0) > 0 then
        reparar:setTooltip(tostring(r.dica or ''))
    elseif dados.durabilidade then
        reparar:setTooltip(tr('Nada para reparar no Cofre'))
    else
        reparar:setTooltip(tr('A durabilidade dos equipamentos está desligada: só as ferramentas se gastam'))
    end
end

local function pintar()
    if not janela or not dados then
        return
    end
    pintarCabecalho()
    pintarRodape()
    pintarGrade()
end

-- ------------------------------------------------------------------ botões
function moverTudo()
    if not soVer() then
        enviar('tudo')
    end
end

function repararTudo()
    if soVer() or not dados then
        return
    end
    local r = type(dados.reparo) == 'table' and dados.reparo or {}
    local custo = tonumber(r.custo) or 0
    if (tonumber(r.n) or 0) == 0 then
        enviar('reparar 0') -- o servidor diz que não há o que reparar (ou que a durabilidade está desligada)
        return
    end
    local caixa
    local function fecharCaixa()
        if caixa and not caixa:isDestroyed() then
            caixa:destroy()
        end
        caixa = nil
    end
    caixa = displayGeneralBox(tr('Reparar Tudo'), tostring(r.dica or '') .. '\n' .. tr('Confirmar?'), {
        { text = tr('Sim'), callback = function()
            fecharCaixa()
            enviar('reparar ' .. custo)
        end },
        { text = tr('Não'), callback = fecharCaixa },
        anchor = AnchorHorizontalCenter,
    }, function()
        fecharCaixa()
        enviar('reparar ' .. custo)
    end, fecharCaixa)
end

function classificar()
    if not soVer() then
        enviar('classificar')
    end
end

function empilhar()
    if not soVer() then
        enviar('empilhar')
    end
end

function menuAcoes(botao)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Mover Tudo'), moverTudo)
    menu:addOption(tr('Reparar Tudo'), repararTudo)
    menu:addOption(tr('Classificar'), classificar)
    menu:addOption(tr('Empilhar'), empilhar)
    menu:addSeparator()
    menu:addOption(tr('Limpar os filtros'), limparFiltros)
    menu:addOption(tr('Fechar'), fechar)
    local pos = botao:getPosition()
    menu:display({ x = pos.x, y = pos.y + botao:getHeight() })
end

function limparFiltros()
    if not janela then
        return
    end
    filtro, filtroTier, busca = 'todos', 0, ''
    montando = true
    janela:getChildById('busca'):clearText()
    janela:getChildById('filtroTipo'):setCurrentOptionByData('todos', true)
    janela:getChildById('filtroTier'):setCurrentOptionByData(0, true)
    montando = false
    pintarGrade()
end

-- ------------------------------------------------------------------ atalhos de fora
-- Botão direito (ou soltar no Cofre) num item do inventário com o Cofre aberto: guarda a pilha. Devolve true se tratou.
function aoCliqueDireitoNoInventario(item, arrastado)
    if not aberta() or g_platform.isMobile() then
        return false
    end
    if not arrastado and g_keyboard.getModifiers() ~= KeyboardNoModifier then
        return false
    end
    local pos = item and item:getPosition()
    if not pos or pos.x ~= 65535 or pos.y ~= 64 + ID_INVENTARIO then
        return false
    end
    if soVer() then
        mostrarAviso(tr('Só para ver: vá até este Cofre para guardar ou tirar.'), VERMELHO)
        return true
    end
    local c = g_game.getContainer(ID_INVENTARIO)
    local primeiro = c and c.getFirstIndex and c:getFirstIndex() or 0
    enviar(string.format('depositar %d %d', primeiro + pos.z, item:getId()))
    return true
end

-- ------------------------------------------------------------------ abrir e fechar
local function abrirInventario()
    local inv = inventario()
    if not inv then
        return
    end
    if inv.painelAberto and inv.abrirPainel and not inv.painelAberto() then
        inv.abrirPainel(ID_INVENTARIO)
    end
end

local function ajustarAltura()
    if not janela then
        return
    end
    local raiz = janela:getParent()
    local altura = raiz and raiz:getHeight() or 768
    janela:setHeight(math.max(420, altura - janela:getMarginTop() - 130))
end

function fechar(semAvisar)
    if janela and janela:isVisible() then
        janela:hide()
        if not semAvisar then
            enviar('fechar')
        end
    end
    dados, itens, novos = nil, {}, nil
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' or not janela then
        return
    end
    if d.acao == 'estado' then
        local primeira = not aberta()
        dados = d
        novos = type(d.itens) == 'table' and d.itens or {}
        if (tonumber(d.partes) or 1) <= 1 then
            itens, novos = novos, nil
        end
        if primeira then
            ajustarAltura()
            janela:show()
            janela:raise()
            abrirInventario()
        end
        if not novos then
            pintar()
        end
    elseif d.acao == 'itens' then
        if not novos or not dados then
            return
        end
        for _, e in ipairs(type(d.itens) == 'table' and d.itens or {}) do
            novos[#novos + 1] = e
        end
        if (tonumber(d.parte) or 0) >= (tonumber(dados.partes) or 1) then
            itens, novos = novos, nil
            pintar()
        end
    elseif d.acao == 'aviso' then
        if aberta() then
            mostrarAviso(tostring(d.texto or ''))
        end
    elseif d.acao == 'fechar' then
        fechar(true)
    end
end

-- Andou para longe do baú: a janela fecha (o servidor também recusa de longe).
local function aoAndar(player, novaPos)
    if not aberta() or not dados or type(dados.pos) ~= 'table' or not novaPos then
        return
    end
    local x, y, z = tonumber(dados.pos[1]), tonumber(dados.pos[2]), tonumber(dados.pos[3])
    local longe = tonumber(dados.distancia) or 3
    if not x or novaPos.z ~= z or math.max(math.abs(novaPos.x - x), math.abs(novaPos.y - y)) > longe then
        fechar()
    end
end

local function aoSair()
    fechar(true)
end

local function montarFiltros()
    local tipo = janela:getChildById('filtroTipo')
    for _, f in ipairs(FILTROS) do
        tipo:addOption(tr(f[2]), f[1])
    end
    tipo:setCurrentOptionByData(filtro, true)
    tipo.onOptionChange = function(_, _, dado)
        filtro = dado or 'todos'
        pintarGrade()
    end
    local tier = janela:getChildById('filtroTier')
    tier:addOption(tr('Tier'), 0)
    for t = 1, MAX_TIER do
        tier:addOption('T' .. t, t)
    end
    tier:setCurrentOptionByData(filtroTier, true)
    tier.onOptionChange = function(_, _, dado)
        filtroTier = tonumber(dado) or 0
        pintarGrade()
    end
    local campo = janela:getChildById('busca')
    campo.onTextChange = function(_, texto)
        local inv = inventario()
        busca = inv and inv.normalizarBusca and inv.normalizarBusca(texto) or (texto or ''):lower()
        pintarGrade()
    end
    -- com a busca em foco as teclas ficam nela: não andam o personagem nem acionam atalhos
    campo.onKeyPress = function(_, tecla)
        if tecla == KeyEscape then
            if campo:getText() ~= '' then
                campo:clearText()
            else
                fechar()
            end
            return true
        end
        return false
    end
    janela:getChildById('seletor').onOptionChange = function(_, _, dado)
        if not montando and dados and dado and dado ~= dados.cofre then
            enviar('ver ' .. tostring(dado))
        end
    end
    -- soltar um item do inventário em qualquer ponto da grade também guarda
    janela:getChildById('grade').onDrop = function(_, arrastado)
        return guardarArrastado(arrastado)
    end
end

function init()
    g_ui.importStyle('cofre')
    janela = g_ui.createWidget('CofreJanela', rootWidget)
    janela:hide()
    montarFiltros()
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
    connect(LocalPlayer, { onPositionChange = aoAndar })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    disconnect(LocalPlayer, { onPositionChange = aoAndar })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if eventoAviso then
        removeEvent(eventoAviso)
        eventoAviso = nil
    end
    widgets = {}
    if janela then
        janela:destroy()
        janela = nil
    end
end
