-- Barra da coleta. Quem confere, conta o tempo, sorteia e entrega e o servidor (datapack lib/economia/servicos/coleta.lua); aqui so se
-- mostra o que ele mandou e se pede para parar. Opcode estendido 134 v1 (docs/protocolo.md do mmo-jjk):
--   {"acao":"iniciou","nome","cargas","max","tempo","ferramenta","dur","durmax","item"}     item: o que o ponto rende
--   {"acao":"ciclo", ...os mesmos, "itemNome","qtd","xp"}     um ciclo terminou e o proximo ja comecou
--   {"acao":"parou","motivo","texto"}
--   {"acao":"corpos","ids":[...]}     corpos de bicho de caca: o clique direito esfola (resposta a "1 corpos")
-- Cliente -> servidor: "1 parar" e, ao entrar, "1 corpos". Comecar e o uso normal do ponto.
local OPCODE = 134
local esfolaveis = {} -- [id do corpo] = true
local PASSO = 40             -- ms entre dois desenhos da barra
local DURA_MOTIVO = 2600     -- ms com o motivo da parada na tela

local barra, relogio, sumir = nil, nil, nil
local inicio, tempo, ganho, ganhoAte = 0, 0, '', 0
local total = 0 -- unidades desta coleta

local function painelDoMapa()
    return modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
end

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

local function desligar()
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
    if sumir then
        removeEvent(sumir)
        sumir = nil
    end
end

local function esconder()
    desligar()
    if barra then
        barra:setVisible(false)
    end
end

local function largura(fracao)
    local trilho = barra:getChildById('trilho')
    trilho:getChildById('cheio'):setWidth(math.max(1, math.floor((trilho:getWidth() - 2) * math.max(0, math.min(1, fracao)))))
end

local function pintar()
    if not barra or tempo <= 0 then
        return
    end
    local agora = g_clock.millis()
    largura((agora - inicio) / tempo)
    local aviso = barra:getChildById('trilho'):getChildById('aviso')
    aviso:setText(agora < ganhoAte and ganho or '')
end

local function durabilidade(atual, maximo)
    local trilho = barra:getChildById('trilhoDur')
    local fracao = maximo > 0 and atual / maximo or 0
    local cheio = trilho:getChildById('dur')
    cheio:setWidth(math.max(1, math.floor(trilho:getWidth() * fracao)))
    cheio:setBackgroundColor(fracao > 0.3 and '#7fd18a' or (fracao > 0.1 and '#f2c14e' or '#ff6a55'))
    barra:getChildById('ferramenta'):setTooltip(tr('Durabilidade: %d de %d', atual, maximo))
end

-- Coletando: nome, cargas, tempo e botao. Parado: so o motivo, por alguns segundos.
local function modo(coletando)
    for _, id in ipairs({ 'nome', 'cargas', 'trilho', 'parar' }) do
        barra:getChildById(id):setVisible(coletando)
    end
    barra:getChildById('recurso'):setVisible(coletando and barra:getChildById('recurso'):getItemId() > 0)
    barra:getChildById('motivo'):setVisible(not coletando)
    barra:setBorderColor(coletando and '#6a5cff90' or '#a8483c')
end

local function criar()
    if barra then
        return barra
    end
    local painel = painelDoMapa()
    if not painel then
        return nil
    end
    barra = g_ui.createWidget('BarraColeta', painel)
    if g_platform.isMobile() then -- acima dos atalhos, sem cobrir a fileira de botoes
        barra:setMarginTop(96)
        barra:setMarginLeft(-80)
    end
    barra:getChildById('parar').onClick = function()
        enviar('parar')
    end
    return barra
end

local function mostrar(d)
    if not criar() then
        return
    end
    desligar()
    inicio, tempo = g_clock.millis(), tonumber(d.tempo) or 0
    barra:getChildById('nome'):setText(tostring(d.nome or ''))
    barra:getChildById('cargas'):setText(string.format('%d/%d', tonumber(d.cargas) or 0, tonumber(d.max) or 0))
    barra:getChildById('ferramenta'):setItemId(tonumber(d.ferramenta) or 0)
    local recurso = barra:getChildById('recurso')
    recurso:setItemId(tonumber(d.item) or 0)
    recurso:setDisplayCount(total)
    modo(true)
    barra:setVisible(true)
    barra:raise()
    durabilidade(tonumber(d.dur) or 0, tonumber(d.durmax) or 0)
    pintar()
    relogio = cycleEvent(pintar, PASSO)
end

local function parou(texto)
    if not barra or not barra:isVisible() then
        return
    end
    desligar()
    modo(false)
    barra:getChildById('motivo'):setText(texto)
    sumir = scheduleEvent(function()
        sumir = nil
        esconder()
    end, DURA_MOTIVO)
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' then
        return
    end
    if d.acao == 'iniciou' then
        ganho, ganhoAte, total = '', 0, 0
        mostrar(d)
    elseif d.acao == 'ciclo' then
        total = total + (tonumber(d.qtd) or 0)
        ganho, ganhoAte = string.format('+%d %s', tonumber(d.qtd) or 0, tostring(d.itemNome or '')), g_clock.millis() + 1500
        mostrar(d)
        if modules.game_profissoes then
            modules.game_profissoes.aoGanhar()
        end
    elseif d.acao == 'parou' then
        parou(tostring(d.texto or ''))
    elseif d.acao == 'corpos' then
        esfolaveis = {}
        for _, id in pairs(type(d.ids) == 'table' and d.ids or {}) do
            esfolaveis[tonumber(id) or 0] = true
        end
    end
end

-- O corpo no chao e de bicho de caca? O clique direito manda "abrir" nele (o servidor esfola), e nao o saque rapido
-- (game_interface, modo "saque no botao direito"; pedido do Robson, 05/12/2026).
function esfolavel(thing)
    return thing ~= nil and thing:isItem() and esfolaveis[thing:getId()] == true
end

local function pedirCorpos()
    enviar('corpos')
end

local function aoSair()
    esfolaveis = {}
    esconder()
end

function init()
    g_ui.importStyle('coleta')
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = pedirCorpos, onGameEnd = aoSair })
    if g_game.isOnline() then
        pedirCorpos()
    end
    iniciarOndeColetar()
end

function terminate()
    disconnect(g_game, { onGameStart = pedirCorpos, onGameEnd = aoSair })
    terminarOndeColetar()
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    esconder()
    if barra then
        barra:destroy()
        barra = nil
    end
end
