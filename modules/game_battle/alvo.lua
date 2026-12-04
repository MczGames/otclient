-- Atalhos de alvo (pedido de 04/12/2026). Todos ignoram jogadores, NPCs e invocacoes de jogador:
--   Espaco (Ctrl+Espaco com o chat ligado): ataca o monstro mais proximo.
--   Tab / Shift+Tab: troca para o proximo / anterior monstro na ordem da lista de batalha.
--   F (Ctrl+F com o chat ligado): alterna entre seguir o alvo e atacar parado.
-- As teclas podem ser trocadas em Opcoes > Controles. A troca de canal do chat saiu do Tab e foi para Ctrl+Tab.

local function ehMonstroAtacavel(criatura, posJogador)
    if not criatura or criatura:isLocalPlayer() or not criatura:isMonster() then
        return false
    end
    if criatura:isDead() or criatura:getHealthPercent() <= 0 then
        return false
    end
    local pos = criatura:getPosition()
    if not pos or pos.z ~= posJogador.z then
        return false
    end
    -- mesma regra da lista de batalha: so o que aparece na tela do mapa
    if not criatura:canBeSeen() or not modules.game_interface.getMapPanel():isInRange(pos) then
        return false
    end
    -- invocacao de jogador conta como do jogador
    local mestre = criatura:getMasterId()
    if mestre and mestre ~= 0 then
        local dono = g_map.getCreatureById(mestre)
        if dono and dono:isPlayer() then
            return false
        end
    end
    return true
end

local function distancia(a, b)
    local dx, dy = math.abs(a.x - b.x), math.abs(a.y - b.y)
    return math.max(dx, dy), dx * dx + dy * dy
end

-- Monstros na tela, do mais perto ao mais longe (empate: menor id).
local function monstrosPorDistancia(jogador)
    local pos = jogador:getPosition()
    local lista = {}
    for _, c in ipairs(g_map.getSpectators(pos, false)) do
        if ehMonstroAtacavel(c, pos) then
            local d, d2 = distancia(pos, c:getPosition())
            table.insert(lista, { criatura = c, d = d, d2 = d2 })
        end
    end
    table.sort(lista, function(a, b)
        if a.d ~= b.d then return a.d < b.d end
        if a.d2 ~= b.d2 then return a.d2 < b.d2 end
        return a.criatura:getId() < b.criatura:getId()
    end)
    local out = {}
    for i, e in ipairs(lista) do
        out[i] = e.criatura
    end
    return out
end

-- Monstros na ordem em que aparecem na lista de batalha (so os botoes visiveis). Vazio se a lista nao estiver montada.
local function monstrosDaLista(jogador)
    local out = {}
    local pos = jogador:getPosition()
    for _, botao in ipairs(botoesDaListaPrincipal()) do
        if botao:isVisible() and ehMonstroAtacavel(botao.creature, pos) then
            table.insert(out, botao.creature)
        end
    end
    return out
end

local function atacar(criatura)
    -- g_game.attack no alvo atual cancela o ataque: so troca quando e outra criatura
    local atual = g_game.getAttackingCreature()
    if atual and atual:getId() == criatura:getId() then
        return
    end
    g_game.attack(criatura)
end

function atacarMaisProximo()
    local jogador = g_game.getLocalPlayer()
    if not g_game.isOnline() or not jogador then
        return
    end
    local lista = monstrosPorDistancia(jogador)
    if lista[1] then
        atacar(lista[1])
    end
end

function trocarAlvoMonstro(anterior)
    local jogador = g_game.getLocalPlayer()
    if not g_game.isOnline() or not jogador then
        return
    end
    local lista = monstrosDaLista(jogador)
    if #lista == 0 then
        -- lista de batalha fechada: usa a ordem por distancia, que e a ordem padrao dela
        lista = monstrosPorDistancia(jogador)
    end
    if #lista == 0 then
        return
    end
    local atual = g_game.getAttackingCreature()
    local idx = nil
    if atual then
        for i, c in ipairs(lista) do
            if c:getId() == atual:getId() then
                idx = i
                break
            end
        end
    end
    local alvo
    if not idx then
        alvo = anterior and lista[#lista] or lista[1]
    elseif anterior then
        alvo = lista[idx - 1] or lista[#lista]
    else
        alvo = lista[idx + 1] or lista[1]
    end
    atacar(alvo)
end

function alternarSeguir()
    if not g_game.isOnline() then
        return
    end
    if g_game.getChaseMode() == ChaseOpponent then
        g_game.setChaseMode(DontChase)
        modules.game_textmessage.displayStatusMessage(tr('Atacar parado'))
    else
        g_game.setChaseMode(ChaseOpponent)
        modules.game_textmessage.displayStatusMessage(tr('Seguir o alvo'))
    end
end

local ATALHOS = {
    { 'Atacar o monstro mais proximo', { [CHAT_MODE.ON] = 'Ctrl+Space', [CHAT_MODE.OFF] = 'Space' }, atacarMaisProximo },
    { 'Proximo monstro', 'Tab', function() trocarAlvoMonstro(false) end },
    { 'Monstro anterior', 'Shift+Tab', function() trocarAlvoMonstro(true) end },
    { 'Seguir o alvo / atacar parado', { [CHAT_MODE.ON] = 'Ctrl+F', [CHAT_MODE.OFF] = 'F' }, alternarSeguir },
}

function iniciarAtalhosAlvo()
    local raiz = modules.game_interface.getRootPanel()
    for _, a in ipairs(ATALHOS) do
        Keybind.new('Combate', a[1], a[2], '')
        Keybind.bind('Combate', a[1], { { type = KEY_DOWN, callback = a[3] } }, raiz)
    end
end

function encerrarAtalhosAlvo()
    for _, a in ipairs(ATALHOS) do
        Keybind.delete('Combate', a[1])
    end
end
