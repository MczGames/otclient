-- Evento global: faixa no alto da tela com o nome, o andamento da meta do servidor inteiro, o bônus de experiência atual e o tempo
-- que falta. Quem conta, liga os patamares e guarda o estado é o servidor (datapack lib/core/evento_global.lua, opcode estendido
-- 139 v1, docs/protocolo.md do mmo-jjk). Some quando não há evento nem bônus.
local OPCODE = 139
local faixa, dados, recebidoEm, relogio = nil, nil, 0, nil

local function milhar(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local function tempo(s)
    s = math.max(0, math.floor(s))
    local dias = math.floor(s / 86400)
    local texto = string.format('%02d:%02d:%02d', math.floor(s / 3600) % 24, math.floor(s / 60) % 60, s % 60)
    return dias > 0 and (dias .. 'd ' .. texto) or texto
end

local function passou()
    return (g_clock.millis() - recebidoEm) / 1000
end

local function pararRelogio()
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
end

local function pintarTempo()
    if not (faixa and dados and faixa:isVisible()) then
        return
    end
    local conta = faixa:getChildById('trilho'):getChildById('conta')
    if dados.ativo then
        conta:setText(tr('%s / %s (%d%%)  -  termina em %s', milhar(dados.abates), milhar(dados.meta), dados.pct, tempo((dados.falta or 0) - passou())))
    else
        local resta = (dados.bonus_falta or 0) - passou()
        if resta <= 0 then
            faixa:hide()
            pararRelogio()
            return
        end
        conta:setText(tr('Meta alcançada!  Bônus por mais %s', tempo(resta)))
    end
end

-- No alto, no centro. Se o menu do topo passa pelo meio da tela (layout clássico ou HUD antigo), a faixa fica logo abaixo dele.
local function posicionar()
    local raiz = faixa:getParent()
    local topo = modules.client_topmenu and modules.client_topmenu.getTopMenu()
    local margem = 6
    if topo and topo:isVisible() then
        local meio, metade = raiz:getX() + raiz:getWidth() / 2, faixa:getWidth() / 2 + 10
        if topo:getX() < meio + metade and topo:getX() + topo:getWidth() > meio - metade then
            margem = math.max(6, topo:getY() + topo:getHeight() - raiz:getY() + 6)
        end
    end
    faixa:setMarginTop(margem)
end

local function pintar()
    if not (faixa and dados) then
        return
    end
    posicionar()
    local visivel = dados.ativo == true or (dados.bonus_falta or 0) > 0
    faixa:setVisible(visivel)
    if not visivel then
        pararRelogio()
        return
    end
    faixa:getChildById('nome'):setText(dados.nome or tr('Evento global'))
    local bonus = faixa:getChildById('bonus')
    bonus:setText((dados.bonus or 0) > 0 and tr('+%d%% de experiência', dados.bonus) or tr('sem bônus ainda'))
    bonus:setColor((dados.bonus or 0) > 0 and '#7be08a' or '#9aa0c8')
    local trilho = faixa:getChildById('trilho')
    local cheio = trilho:getChildById('cheio')
    local pct = dados.ativo and math.min(100, dados.pct or 0) or 100
    cheio:setWidth(math.floor((trilho:getWidth() - 2) * pct / 100))
    local dica = { tr('Todo monstro derrotado no servidor conta para a meta.') }
    for _, p in ipairs(dados.patamares or {}) do
        dica[#dica + 1] = tr('%d%% da meta: +%d%% de experiência para todos', p.pct, p.xp)
    end
    faixa:setTooltip(table.concat(dica, '\n'))
    pintarTempo()
    relogio = relogio or cycleEvent(pintarTempo, 1000)
end

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'estado' then
        return
    end
    dados = msg
    recebidoEm = g_clock.millis()
    pintar()
    -- a largura do trilho so existe depois do layout
    addEvent(pintar)
end

-- O envio do servidor no login pode chegar antes do cliente aceitar opcodes: pede de novo depois de entrar.
local function aoEntrar()
    scheduleEvent(function()
        local protocolo = g_game.getProtocolGame()
        if g_game.isOnline() and protocolo then
            protocolo:sendExtendedOpcode(OPCODE, '1 pedir')
        end
    end, 1500)
end

local function aoSair()
    dados = nil
    pararRelogio()
    if faixa then
        faixa:hide()
    end
end

function init()
    g_ui.importStyle('eventoglobal')
    faixa = g_ui.createWidget('EventoGlobalFaixa', modules.game_interface.getRootPanel())
    faixa:addAnchor(AnchorTop, 'parent', AnchorTop)
    faixa:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    faixa:setMarginTop(6)
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    pararRelogio()
    if faixa then
        faixa:destroy()
        faixa = nil
    end
end
