-- Barra principal da tela (BarraMagiasHud): duas poções (vida e mana) e as 6 magias equipadas. Teclas trocáveis na engrenagem ao
-- lado, e a barra pode ser movida. No PC ela nasce no centro; no celular, no canto direito, perto do polegar.
-- As teclas e a posição ficam no cliente (g_settings); as poções escolhidas, por personagem.
local PADRAO = { 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8' }
local POCOES_PADRAO = { 10040, 10041 } -- as do kit inicial: vida e mana
local POCOES = { 10040, 10042, 10041, 10043 } -- vida, vida forte, mana, mana forte
-- Desde 03/12/2026 as pocoes curam em 30 s e tem espera (servidor: lib/core/pocoes.lua); vida e mana esperam separado.
local TIPO_POCAO = { [10040] = 'vida', [10042] = 'vida', [10041] = 'mana', [10043] = 'mana' }
local esperaPocao = { vida = 0, mana = 0 } -- g_clock.millis() em que a espera termina
local relogioPocoes = nil
local CHAVE_TECLAS, CHAVE_POCOES = 'barraTeclas', 'barraPocoes'
local CHAVE_POSICAO = g_platform.isMobile() and 'barraPosicaoMovel' or 'barraPosicao'
local NUM_POCOES = 2
local LADO, VAO = 68, 4
-- No PC a barra fica 20% menor (pedido de 02/12/2026): espacos de 54 px, icone de 50 e pocao de 44. O celular fica como era.
local LADO_PC, ICONE_PC, POCAO_PC = 54, 50, 44
local MARGEM_MOVEL = { direita = 183, baixo = 14 } -- à esquerda dos botões Atacar, Seguir, Olhar e Usar
local RECUSADAS = { Escape = true, Enter = true, Tab = true, Up = true, Down = true, Left = true, Right = true, Backspace = true }

local barra, engrenagem, mover, janela, captura = nil, nil, nil, nil, nil
local combate = nil -- modos de combate, colados à esquerda da barra (PC)
local montar = nil -- botão de montar, à esquerda dos modos de combate (PC)
local teclas, ligadas = {}, {}
local posicao = nil -- { x, y }: canto superior esquerdo, em fração do espaço livre do mapa; nil = padrão

-- ---------------------------------------------------------------- teclas

local function lerTeclas()
    local salvas = g_settings.getNode(CHAVE_TECLAS) or {}
    for i, t in ipairs(PADRAO) do
        local s = salvas['t' .. i]
        teclas[i] = type(s) == 'string' and s or t -- '' = sem tecla
    end
end

local function gravarTeclas()
    local no = {}
    for i, t in ipairs(teclas) do
        no['t' .. i] = t
    end
    g_settings.setNode(CHAVE_TECLAS, no)
end

-- Letra ou número sem Ctrl, Alt ou Shift: com o chat ligado, é texto.
local function ehTexto(tecla)
    return not tecla:find('+', 1, true) and not tecla:match('^F%d+$')
end

local function acionar(i)
    if i <= NUM_POCOES then
        usarPocao(i)
    else
        conjurarEspaco(i - NUM_POCOES)
    end
end

local function desligarTeclas()
    for _, l in ipairs(ligadas) do
        g_keyboard.unbindKeyDown(l[1], l[2])
    end
    ligadas = {}
end

local function ligarTeclas()
    desligarTeclas()
    for i, tecla in ipairs(teclas) do
        if tecla ~= '' then
            local function apertou()
                if captura or (ehTexto(tecla) and modules.game_console and modules.game_console.isChatEnabled()) then
                    return
                end
                acionar(i)
            end
            g_keyboard.bindKeyDown(tecla, apertou)
            ligadas[#ligadas + 1] = { tecla, apertou }
        end
    end
end

-- Tecla da magia i (1 a 6), para o rótulo do espaço.
function teclaDaMagia(i)
    return not g_platform.isMobile() and teclas[i + NUM_POCOES] or ''
end

-- ---------------------------------------------------------------- poções

local function chaveDoPersonagem()
    local jogador = g_game.getLocalPlayer()
    return jogador and ('p_' .. jogador:getName():gsub('[^%w]', '_')) or nil
end

local function pocoesDoPersonagem()
    local chave = chaveDoPersonagem()
    local salvas = chave and (g_settings.getNode(CHAVE_POCOES) or {})[chave] or {}
    local ids = {}
    for i = 1, NUM_POCOES do
        local id = tonumber(salvas['s' .. i])
        ids[i] = id and table.contains(POCOES, id) and id or POCOES_PADRAO[i]
    end
    return ids
end

local function nomeDoItem(id)
    local tipo = g_things.getThingType(id, ThingCategoryItem)
    return tipo and tipo:getName() or ''
end

local function quantas(id)
    local jogador = g_game.getLocalPlayer()
    return jogador and jogador:getInventoryCount(id, 0) or 0
end

-- Contagem da espera sobre os espacos de pocao. Devolve true se ainda ha alguma correndo.
local function pintarEsperas()
    if not barra then
        return false
    end
    local agora, alguma = g_clock.millis(), false
    for i, id in ipairs(pocoesDoPersonagem()) do
        local w = barra:getChildById('pocao' .. i)
        local t = w and w:getChildById('tempo')
        if t then
            local falta = (esperaPocao[TIPO_POCAO[id]] or 0) - agora
            t:setVisible(falta > 0)
            if falta > 0 then
                t:setText(tostring(math.ceil(falta / 1000)))
                alguma = true
            end
        end
    end
    return alguma
end

-- Livro de magias (opcode 125): "pocao" (o jogador tomou ou deu uma pocao) e o "estado" (ao entrar) trazem a espera.
function esperaDaPocao(tipo, ms)
    if not esperaPocao[tipo] then
        return
    end
    esperaPocao[tipo] = g_clock.millis() + (tonumber(ms) or 0)
    if pintarEsperas() and not relogioPocoes then
        relogioPocoes = cycleEvent(function()
            if not pintarEsperas() then
                removeEvent(relogioPocoes)
                relogioPocoes = nil
            end
        end, 200)
    end
end

function atualizarPocoes()
    if not barra or not g_game.isOnline() then
        return
    end
    for i, id in ipairs(pocoesDoPersonagem()) do
        local w = barra:getChildById('pocao' .. i)
        local n = quantas(id)
        w:getChildById('item'):setItemId(id)
        w:getChildById('item'):setOpacity(n > 0 and 1 or 0.35)
        w:getChildById('qtd'):setText(tostring(n))
        w:getChildById('tecla'):setText(teclas[i])
        w:getChildById('tecla'):setVisible(teclas[i] ~= '' and not g_platform.isMobile())
        w:setTooltip(nomeDoItem(id) .. '\n' .. tr('Arraste uma poção para cá ou clique com o botão direito para trocar.'))
    end
    pintarEsperas()
end

local function escolherPocao(i, id)
    local chave = chaveDoPersonagem()
    if not chave or not table.contains(POCOES, id) then
        return false
    end
    local no, ids = g_settings.getNode(CHAVE_POCOES) or {}, pocoesDoPersonagem()
    ids[i] = id
    no[chave] = { s1 = ids[1], s2 = ids[2] }
    g_settings.setNode(CHAVE_POCOES, no)
    atualizarPocoes()
    return true
end

function usarPocao(i)
    local jogador = g_game.getLocalPlayer()
    if not g_game.isOnline() or not jogador then
        return
    end
    local id = pocoesDoPersonagem()[i]
    if quantas(id) == 0 then
        modules.game_textmessage.displayFailureMessage(tr('Você não tem mais: %s.', nomeDoItem(id)))
        return
    end
    local falta = (esperaPocao[TIPO_POCAO[id]] or 0) - g_clock.millis()
    if falta > 0 then
        modules.game_textmessage.displayFailureMessage(tr('Espere %d s para a próxima poção.', math.ceil(falta / 1000)))
        return
    end
    g_game.useInventoryItemWith(id, jogador, -1)
end

local function menuDaPocao(i, pos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    for _, id in ipairs(POCOES) do
        menu:addOption(string.format('%s (%d)', nomeDoItem(id), quantas(id)), function()
            escolherPocao(i, id)
        end)
    end
    menu:display(pos)
end

-- A barra fica dentro do painel do mapa: o clique que ela não segura chega ao mapa, e o personagem anda até o tile embaixo.
-- Os espaços passam o clique para a barra, que termina aqui (o onClick deles não depende disso).
local function segurarClique(w)
    w.onMousePress = function()
        return true
    end
    w.onMouseRelease = function()
        return true
    end
end

-- ---------------------------------------------------------------- combate
-- Pedido de 04/12/2026: os modos de combate que valem no jogo (ficar parado, seguir o alvo e o modo seguro) saem do painel do
-- inventário e ficam colados à esquerda da barra, acompanhando-a quando ela é arrastada. Ataque/equilibrado/defesa e os modos
-- de PvP (pomba, mãos, punho) saíram: o cliente fixa o modo equilibrado, o único sem bônus nem perda no motor (Player::attackTotal).
local TAM_BOTAO, VAO_BOTAO = 24, 3 -- BarraCombateBotao e o espaco da coluna (livromagias.otui)
local FOLGA_ESQUERDA = 0 -- largura reservada à esquerda da barra para os botões (0 no celular, que não os tem)

local COMBATE = {
    { id = 'parado', icone = '/modules/game_hud/images/icones/combate_parado', dica = 'Ficar parado ao atacar',
      ligado = function() return g_game.getChaseMode() == DontChase end,
      acao = function() g_game.setChaseMode(DontChase) end },
    { id = 'seguir', icone = '/modules/game_hud/images/icones/combate_seguir', dica = 'Seguir o alvo ao atacar',
      ligado = function() return g_game.getChaseMode() == ChaseOpponent end,
      acao = function() g_game.setChaseMode(ChaseOpponent) end },
    { id = 'seguro', icone = '/modules/game_hud/images/icones/combate_seguro', dica = 'Modo seguro: não ataca jogadores sem querer',
      ligado = function() return g_game.isSafeFight() end,
      acao = function() g_game.setSafeFight(not g_game.isSafeFight()) end },
}

local function pintarCombate()
    if not combate then
        return
    end
    for _, d in ipairs(COMBATE) do
        local w = combate:getChildById(d.id)
        local sim = g_game.isOnline() and d.ligado() or false
        w:setOn(sim)
    end
end

local function fixarEquilibrado()
    if g_game.isOnline() and g_game.getFightMode() ~= FightBalanced then
        g_game.setFightMode(FightBalanced)
    end
end

local function aoMudarCombate()
    addEvent(pintarCombate)
end

local function aoMudarModoDeLuta()
    addEvent(fixarEquilibrado)
end

local function aoEntrarCombate()
    -- depois do game_inventory, que devolve no início do jogo os modos salvos do personagem
    scheduleEvent(function()
        fixarEquilibrado()
        pintarCombate()
        pintarMontar()
    end, 200)
end

-- O botão de montar fica aceso com o personagem montado.
function pintarMontar()
    local player = g_game.getLocalPlayer()
    if montar then
        montar:setOn(g_game.isOnline() and player ~= nil and (player:getOutfit().mount or 0) ~= 0)
    end
end

local function aoMudarRoupa(criatura)
    if criatura and criatura:isLocalPlayer() then
        addEvent(pintarMontar)
    end
end

local function montarCombate(painel)
    combate = g_ui.createWidget('BarraCombate', painel)
    segurarClique(combate)
    combate:addAnchor(AnchorRight, barra:getId(), AnchorLeft)
    combate:addAnchor(AnchorVerticalCenter, barra:getId(), AnchorVerticalCenter)
    for _, d in ipairs(COMBATE) do
        local w = g_ui.createWidget('BarraCombateBotao', combate)
        w:setId(d.id)
        w:setIcon(d.icone)
        w:setTooltip(tr(d.dica))
        w.onClick = function()
            d.acao()
            addEvent(pintarCombate)
        end
    end
    local n = #COMBATE
    -- em coluna (pedido de 04/12/2026), no centro da altura da barra
    combate:setHeight(n * TAM_BOTAO + (n - 1) * VAO_BOTAO)
    -- Botão de montar (pedido do Robson em 10/12/2026), à esquerda dos modos de combate: o mesmo Ctrl+R/R do
    -- game_playermount, que no corpo base monta na montaria escolhida na aba Montaria do Personalizar personagem.
    montar = g_ui.createWidget('BarraMontarBotao', painel)
    montar:addAnchor(AnchorRight, combate:getId(), AnchorLeft)
    montar:addAnchor(AnchorVerticalCenter, barra:getId(), AnchorVerticalCenter)
    montar:setTooltip(tr('Montar ou desmontar (tecla R; com o chat ligado, Ctrl+R). Escolha a montaria em Personalizar personagem.'))
    montar.onClick = function()
        local pm = modules.game_playermount
        if pm and pm.toggleMount then
            pm.toggleMount()
        end
    end
    FOLGA_ESQUERDA = combate:getWidth() + combate:getMarginRight() + montar:getWidth() + montar:getMarginRight()
    pintarCombate()
    pintarMontar()
end

-- ---------------------------------------------------------------- posição

-- A coluna da direita (minimapa, painéis e, no celular, os botões de ação) fica por cima do mapa: a barra não entra embaixo
-- dela, e o lugar da engrenagem (à direita no PC, em cima no celular) fica reservado (no celular, abaixo dos botões do topo).
local FOLGA_PC, FOLGA_MOVEL = 34, 130
local function colunaDaDireita()
    if g_platform.isMobile() then
        return MARGEM_MOVEL.direita
    end
    local mini = modules.game_minimap and modules.game_minimap.getMiniMapUi and modules.game_minimap.getMiniMapUi()
    local janelaDoMapa = mini and mini:getParent() and mini:getParent():getParent()
    return FOLGA_PC + math.max(190, janelaDoMapa and janelaDoMapa:getWidth() + 12 or 0)
end

local function espacoLivre()
    local pai, topo = barra:getParent(), g_platform.isMobile() and FOLGA_MOVEL or 0
    return math.max(1, pai:getWidth() - barra:getWidth() - colunaDaDireita() - FOLGA_ESQUERDA), math.max(1, pai:getHeight() - barra:getHeight() - topo), topo
end

-- margemBaixo: do centro, no PC (definirMargemHud).
local margemBaixo = 130

function posicionarBarra()
    if not barra then
        return
    end
    barra:breakAnchors()
    barra:setMarginTop(0)
    barra:setMarginLeft(0)
    barra:setMarginRight(0)
    barra:setMarginBottom(0)
    if posicao then
        local lx, ly, topo = espacoLivre()
        barra:addAnchor(AnchorTop, 'parent', AnchorTop)
        barra:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        barra:setMarginLeft(FOLGA_ESQUERDA + math.floor(lx * posicao.x))
        barra:setMarginTop(topo + math.floor(ly * posicao.y))
    elseif g_platform.isMobile() then
        barra:addAnchor(AnchorRight, 'parent', AnchorRight)
        barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        barra:setMarginRight(MARGEM_MOVEL.direita)
        barra:setMarginBottom(MARGEM_MOVEL.baixo)
    else
        barra:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        barra:setMarginBottom(margemBaixo)
    end
    if modules.game_healthcircle then
        modules.game_healthcircle.StatusIconBar.updatePosition()
    end
    -- no HUD do PC, vida e mana ficam logo acima da barra quando ela está no lugar de sempre (game_hud)
    if modules.game_hud and modules.game_hud.aoMoverBarra then
        modules.game_hud.aoMoverBarra()
    end
end

-- A barra está no lugar de sempre (o jogador não a moveu)?
function barraNoLugar()
    return barra ~= nil and posicao == nil and not g_platform.isMobile()
end

function alturaBarra()
    return barra and barra:getHeight() or 68
end

-- Margem da barra até o rodapé do mapa no lugar padrão: a barra de status e a mensagem se guiam por ela. No celular, onde a barra
-- fica de lado, só a altura delas.
function margemHud()
    if not barra then
        return nil
    end
    return g_platform.isMobile() and MARGEM_MOVEL.baixo + 34 or margemBaixo
end

function definirMargemHud(margem)
    if g_platform.isMobile() then
        MARGEM_MOVEL.baixo = margem -- acima do rodapé, que sobe com o chat aberto (game_shortcuts)
    else
        margemBaixo = margem
    end
    posicionarBarra()
end

-- O mapa mudou de tamanho: a barra movida volta para a mesma fração dele.
local function aoMudarOMapa()
    if posicao then
        addEvent(posicionarBarra)
    end
end

local function gravarPosicao()
    g_settings.setNode(CHAVE_POSICAO, posicao and { x = posicao.x, y = posicao.y } or {})
end

local function lerPosicao()
    local no = g_settings.getNode(CHAVE_POSICAO) or {}
    local x, y = tonumber(no.x), tonumber(no.y)
    posicao = x and y and { x = math.max(0, math.min(1, x)), y = math.max(0, math.min(1, y)) } or nil
end

local function pararDeMover()
    if mover then
        mover:destroy()
        mover = nil
    end
end

-- Cobre a barra com uma alça; arrastar muda o lugar. Um toque simples nela termina.
local function comecarAMover()
    pararDeMover()
    mover = g_ui.createWidget('BarraMover', barra:getParent())
    mover:addAnchor(AnchorTop, barra:getId(), AnchorTop)
    mover:addAnchor(AnchorLeft, barra:getId(), AnchorLeft)
    mover:addAnchor(AnchorRight, barra:getId(), AnchorRight)
    mover:addAnchor(AnchorBottom, barra:getId(), AnchorBottom)
    segurarClique(mover)
    mover:raise()
    mover:setDraggable(true)
    local inicio
    mover.onDragEnter = function(_, pos)
        inicio = { x = pos.x, y = pos.y, bx = barra:getX() - barra:getParent():getX(), by = barra:getY() - barra:getParent():getY() }
        return true
    end
    mover.onDragMove = function(self, pos)
        local lx, ly, topo = espacoLivre()
        posicao = { x = math.max(0, math.min(1, (inicio.bx - FOLGA_ESQUERDA + pos.x - inicio.x) / lx)),
            y = math.max(0, math.min(1, (inicio.by + pos.y - inicio.y - topo) / ly)) }
        self.moveu = true
        posicionarBarra()
        return true
    end
    mover.onDragLeave = function()
        gravarPosicao()
        return true
    end
    mover.onClick = function(self)
        if self.moveu then
            self.moveu = nil -- o soltar do arrasto
        else
            pararDeMover()
        end
    end
end

-- ---------------------------------------------------------------- janela da engrenagem

local function nomeDoEspaco(i)
    if i <= NUM_POCOES then
        return i == 1 and tr('Poção de vida') or tr('Poção de mana')
    end
    return tr('Magia %d', i - NUM_POCOES)
end

local function pintarJanela()
    for i, t in ipairs(g_platform.isMobile() and {} or teclas) do
        janela:recursiveGetChildById('tecla' .. i):setText(t ~= '' and t or tr('sem tecla'))
    end
end

local function aplicar()
    gravarTeclas()
    ligarTeclas()
    atualizarPocoes()
    atualizarBarraDeMagias()
    if janela then
        pintarJanela()
    end
end

local function aviso(texto)
    janela:getChildById('aviso'):setText(texto or '')
end

local function fecharCaptura()
    if captura then
        captura:ungrabKeyboard()
        captura:destroy()
        captura = nil
    end
end

local function definirTecla(i, tecla)
    local extra
    for j, t in ipairs(teclas) do
        if j ~= i and tecla ~= '' and t:lower() == tecla:lower() then
            teclas[j] = teclas[i] -- troca com o espaço que a usava
            extra = tr('Trocada com: %s.', nomeDoEspaco(j))
        end
    end
    teclas[i] = tecla
    aplicar()
    aviso(extra)
end

local function capturar(i)
    fecharCaptura()
    captura = g_ui.createWidget('BarraCaptura', rootWidget)
    captura:getChildById('texto'):setText(tr('Aperte a nova tecla para: %s', nomeDoEspaco(i)) .. '\n' .. tr('(Esc cancela, Delete deixa sem tecla)'))
    captura:raise()
    captura:grabKeyboard()
    captura.onKeyDown = function(_, codigo, modificadores, txt)
        local tecla = determineKeyComboDesc(codigo, modificadores, txt)
        if tecla == '' or table.contains({ 'Shift', 'Ctrl', 'Alt' }, tecla) then
            return true
        end
        fecharCaptura()
        if tecla == 'Delete' then
            definirTecla(i, '')
        elseif RECUSADAS[tecla] then
            if tecla ~= 'Escape' then
                aviso(tr('Essa tecla não pode ser usada.'))
            end
        else
            definirTecla(i, tecla)
        end
        return true
    end
end

local function fecharJanela()
    fecharCaptura()
    if janela then
        janela:destroy()
        janela = nil
    end
end

function abrirConfiguracao()
    if janela then
        return fecharJanela()
    end
    janela = g_ui.createWidget('BarraConfigJanela', rootWidget)
    local lista = janela:getChildById('lista')
    local movel = g_platform.isMobile() -- sem teclado: só a posição da barra
    if movel then
        lista:setHeight(0)
        janela:setHeight(172)
        janela:getChildById('padrao'):hide()
    end
    for i in ipairs(movel and {} or PADRAO) do
        local l = g_ui.createWidget('BarraConfigLinha', lista)
        l:getChildById('nome'):setText(nomeDoEspaco(i))
        local t = l:getChildById('tecla')
        t:setId('tecla' .. i)
        l:getChildById('alterar').onClick = function()
            capturar(i)
        end
    end
    janela:getChildById('padrao').onClick = function()
        for i, t in ipairs(PADRAO) do
            teclas[i] = t
        end
        aplicar()
        aviso(tr('Teclas padrão de volta.'))
    end
    janela:getChildById('mover').onClick = function()
        fecharJanela()
        comecarAMover()
    end
    janela:getChildById('lugarPadrao').onClick = function()
        posicao = nil
        gravarPosicao()
        posicionarBarra()
        aviso(tr('Barra no lugar padrão.'))
    end
    janela:getChildById('fechar').onClick = fecharJanela
    janela.onEscape = fecharJanela
    pintarJanela()
    janela:show()
    janela:raise()
    janela:focus()
end

-- ---------------------------------------------------------------- ciclo de vida (chamado por livromagias.lua)

function montarBarra(painel)
    barra = g_ui.createWidget('BarraMagiasHud', painel)
    segurarClique(barra)
    if g_platform.isMobile() then
        local grade = UIGridLayout.create(barra)
        grade:setCellSize({ width = LADO, height = LADO })
        grade:setCellSpacing(VAO)
        grade:setNumColumns(4)
        barra:setLayout(grade)
        barra:setSize({ width = 4 * LADO + 3 * VAO, height = 2 * LADO + VAO })
    end
    if not g_platform.isMobile() then
        for _, w in ipairs(barra:getChildren()) do
            w:setSize({ width = LADO_PC, height = LADO_PC })
            local icone, item = w:getChildById('icone'), w:getChildById('item')
            if icone then
                icone:setSize({ width = ICONE_PC, height = ICONE_PC })
            end
            if item then
                item:setSize({ width = POCAO_PC, height = POCAO_PC })
            end
        end
        local n = barra:getChildCount()
        barra:setSize({ width = n * LADO_PC + (n - 1) * VAO, height = LADO_PC })
    end
    for i = 1, NUM_POCOES do
        local w = barra:getChildById('pocao' .. i)
        w.onClick = function()
            usarPocao(i)
        end
        w.onMouseRelease = function(self, pos, botao)
            if botao == MouseRightButton and self:containsPoint(pos) then
                menuDaPocao(i, pos)
                return true
            end
            return false
        end
        w.onDrop = function(_, arrastado)
            local item = arrastado and arrastado.currentDragThing
            return item ~= nil and item:isItem() and escolherPocao(i, item:getId())
        end
    end
    engrenagem = g_ui.createWidget('BarraEngrenagem', painel)
    segurarClique(engrenagem)
    engrenagem:addAnchor(AnchorLeft, barra:getId(), AnchorRight)
    engrenagem:addAnchor(AnchorVerticalCenter, barra:getId(), AnchorVerticalCenter)
    if g_platform.isMobile() then -- encostada em cima, para não sair da tela
        engrenagem:breakAnchors()
        engrenagem:addAnchor(AnchorRight, barra:getId(), AnchorRight)
        engrenagem:addAnchor(AnchorBottom, barra:getId(), AnchorTop)
        engrenagem:setMarginBottom(4)
        engrenagem:setSize({ width = 40, height = 40 })
        engrenagem:setIconSize({ width = 28, height = 28 })
        engrenagem:setIconOffset({ x = 6, y = 6 })
    end
    engrenagem.onClick = abrirConfiguracao
    if not g_platform.isMobile() then
        montarCombate(painel)
    end
    connect(painel, { onGeometryChange = aoMudarOMapa })
    connect(g_game, { updateInventoryItems = atualizarPocoes })
    lerPosicao()
    mostrarBarra(false)
    posicionarBarra()
    return barra
end

function mostrarBarra(sim)
    if barra then
        barra:setVisible(sim)
        engrenagem:setVisible(sim)
        if combate then
            combate:setVisible(sim)
            if sim then
                pintarCombate()
            end
        end
    end
    if not sim then
        pararDeMover()
        fecharJanela()
    end
end

local EVENTOS_COMBATE = {
    onGameStart = aoEntrarCombate,
    onFightModeChange = aoMudarModoDeLuta,
    onChaseModeChange = aoMudarCombate,
    onSafeFightChange = aoMudarCombate
}

function iniciarBarra()
    lerTeclas()
    ligarTeclas()
    connect(g_game, EVENTOS_COMBATE)
    connect(LocalPlayer, { onOutfitChange = aoMudarRoupa })
end

function terminarBarra()
    if relogioPocoes then
        removeEvent(relogioPocoes)
        relogioPocoes = nil
    end
    esperaPocao = { vida = 0, mana = 0 }
    desligarTeclas()
    disconnect(g_game, EVENTOS_COMBATE)
    pararDeMover()
    fecharJanela()
    if combate then
        combate:destroy()
        combate = nil
    end
    if montar then
        montar:destroy()
        montar = nil
    end
    disconnect(LocalPlayer, { onOutfitChange = aoMudarRoupa })
    FOLGA_ESQUERDA = 0
    if barra then
        disconnect(g_game, { updateInventoryItems = atualizarPocoes })
        disconnect(barra:getParent(), { onGeometryChange = aoMudarOMapa })
        engrenagem:destroy()
        barra:destroy()
        barra, engrenagem = nil, nil
    end
end
