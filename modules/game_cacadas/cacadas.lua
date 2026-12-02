-- Cacadas do dia: Presa do Dia (bonus de XP), tarefas diarias e semanais (abas). Quem sorteia, conta, cobra e entrega e o servidor
-- (datapack lib/core/cacadas.lua, opcode estendido 128 v1, docs/protocolo.md do mmo-jjk). Janela: Ctrl+Shift+J, botao do topo ou
-- menu Personagem do HUD.
local OPCODE = 128
local COR = { comum = '#b9c0cc', rara = '#4c8de0', epica = '#b06aff', lendaria = '#f2a03c' }

local janela, botao = nil, nil
local dados, viraEm, relogio = nil, 0, nil
local viraSemanaEm = 0
local aba = 'hoje' -- 'hoje' ou 'semana'

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

-- 12345 -> 12.345
local function milhar(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local function pintarBicho(quadro, c)
    local bicho = quadro:getChildById('bicho')
    bicho:setOutfit({ type = c.look or 0, head = c.cabeca or 0, body = c.corpo or 0, legs = c.pernas or 0, feet = c.pes or 0 })
end

local function tempo(s)
    return string.format('%02d:%02d:%02d', math.floor(s / 3600), math.floor(s / 60) % 60, s % 60)
end

local function pintarRelogio()
    if janela and dados then
        local alvo = aba == 'semana' and viraSemanaEm or viraEm
        local s = math.max(0, math.floor((alvo - g_clock.millis()) / 1000))
        local dias = math.floor(s / 86400)
        local texto = dias > 0 and tr('Renova em %dd %s', dias, tempo(s % 86400)) or tr('Renova em %s', tempo(s))
        janela:getChildById('relogio'):setText(texto)
    end
end

local function atualizar()
    if not janela or not dados then
        return
    end
    local p = dados.presa
    local cor = COR[p.categoria] or COR.comum
    local cartao = janela:getChildById('presa')
    cartao:setBorderColor(cor)
    pintarBicho(cartao:getChildById('quadro'), p)
    local cat = cartao:getChildById('categoria')
    cat:setText(p.categoria_nome)
    cat:setColor(cor)
    cartao:getChildById('nome'):setText(p.nome)
    cartao:getChildById('area'):setText(string.format('%s  |  %s %s', p.area, tr('níveis'), p.niveis))
    cartao:getChildById('bonus'):setText(tr('+%d%% de experiência ao derrotar esta criatura hoje', p.bonus))
    local resta = p.trocas_max - p.trocas
    cartao:getChildById('trocar'):setEnabled(resta > 0)
    cartao:getChildById('custo'):setText(resta > 0 and tr('%s de ouro  (%d restantes)', milhar(p.custo), resta) or tr('sem trocas hoje'))

    janela:getChildById('subtitulo'):setOn(aba == 'hoje')
    local abaSemana = janela:getChildById('abaSemana')
    abaSemana:setOn(aba == 'semana')
    abaSemana:setVisible(type(dados.semanais) == 'table' and #dados.semanais > 0)
    local semana = aba == 'semana' and type(dados.semanais) == 'table'
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    for _, t in ipairs(semana and dados.semanais or dados.tarefas) do
        local l = g_ui.createWidget('TarefaLinha', lista)
        pintarBicho(l:getChildById('quadro'), t)
        l:getChildById('nome'):setText(t.nome)
        l:getChildById('area'):setText(string.format('%s (%s)', t.area, t.niveis))
        local trilho = l:getChildById('trilho')
        trilho:getChildById('conta'):setText(string.format('%d / %d', t.n, t.qtd))
        l:getChildById('premio'):setText(tr('%s de experiência, %s de ouro, %d ponto(s)', milhar(t.xp), milhar(t.ouro), t.pontos))
        local b = l:getChildById('resgatar')
        b:setEnabled(t.n >= t.qtd and not t.pego)
        b:setText(t.pego and tr('Resgatada') or tr('Resgatar'))
        b.onClick = function()
            enviar((semana and 'resgatar_semana ' or 'resgatar ') .. t.k)
        end
        local cheio = trilho:getChildById('cheio')
        local function encher()
            cheio:setWidth(math.max(1, math.floor((trilho:getWidth() - 2) * math.min(1, t.n / t.qtd))))
        end
        trilho.onGeometryChange = encher -- a largura so existe depois do layout
        encher()
    end
    janela:getChildById('pontos'):setText(tr('Pontos de caça: %d', dados.pontos))
    pintarRelogio()
end

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'estado' or type(msg.presa) ~= 'table' or type(msg.tarefas) ~= 'table' then
        return
    end
    dados = msg
    viraEm = g_clock.millis() + (tonumber(msg.falta) or 0) * 1000
    viraSemanaEm = g_clock.millis() + (tonumber(msg.falta_semana) or 0) * 1000
    if janela and janela:isVisible() then
        atualizar()
    end
end

-- Aba das tarefas: 'hoje' ou 'semana'.
function mostrarAba(qual)
    aba = qual == 'semana' and 'semana' or 'hoje'
    atualizar()
end

function fechar()
    if janela then
        janela:hide()
    end
    if botao then
        botao:setOn(false)
    end
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
end

function abrir()
    if not g_game.isOnline() or not janela then
        return
    end
    janela:show()
    janela:raise()
    janela:focus()
    atualizar()
    if botao then
        botao:setOn(true)
    end
    relogio = relogio or cycleEvent(pintarRelogio, 1000)
    enviar('pedir')
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

local function aoSair()
    fechar()
    dados = nil
end

function init()
    g_ui.importStyle('cacadas')
    janela = g_ui.createWidget('CacadasJanela', rootWidget)
    janela:hide()
    janela:getChildById('presa'):getChildById('trocar').onClick = function()
        enviar('trocar')
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    botao = modules.client_topmenu.addRightGameToggleButton('cacadasButton', tr('Caçadas do dia') .. ' (Ctrl+Shift+J)',
        '/images/options/button_preydialog', alternar)
    g_keyboard.bindKeyDown('Ctrl+Shift+J', alternar)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    fechar()
    g_keyboard.unbindKeyDown('Ctrl+Shift+J')
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if botao then
        botao:destroy()
        botao = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
end
