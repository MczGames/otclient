-- Janela de aceite da party para entrar numa masmorra (primeira: o Cofre Afogado, no fundo do esgoto da Vila da Ilha).
-- O Vigia da Comporta abre um pedido para todos da party; cada um ve esta janela com a lista dos membros e o estado de cada um
-- (esperando, aceitou, recusou) e o tempo que falta. Quem guarda o pedido, confere a distancia e o prazo e leva todos e o servidor
-- (datapack lib/core/cofre_afogado.lua, opcode estendido 141 v1, docs/protocolo.md do mmo-jjk).
-- Cliente -> servidor: "aceitar <pedido>" ou "recusar <pedido>". Fechar a janela antes de aceitar conta como recusa.
local OPCODE = 141

local ESTADOS = {
    esperando = { texto = 'esperando', cor = '#c8c8c8' },
    aceitou = { texto = 'aceitou', cor = '#4cc26a' },
    recusou = { texto = 'recusou', cor = '#e05a4f' },
}

local janela = nil
local pedido = nil -- numero do pedido aberto
local respondi = false -- ja aceitei este pedido (a janela fica aberta esperando os outros)
local prazoFim = 0 -- g_clock.millis() em que o prazo acaba
local relogio = nil

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if protocolo then
        protocolo:sendExtendedOpcode(OPCODE, texto)
    end
end

local function pararRelogio()
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
end

local function esconder()
    pedido = nil
    respondi = false
    pararRelogio()
    if janela then
        janela:hide()
    end
end

local function pintarTempo()
    if not (janela and pedido) then
        pararRelogio()
        return
    end
    local resta = math.max(0, math.ceil((prazoFim - g_clock.millis()) / 1000))
    local tempo = janela:getChildById('tempo')
    if respondi then
        tempo:setText(tr('Esperando o grupo responder... %d s', resta))
    else
        tempo:setText(tr('Tempo para responder: %d s', resta))
    end
end

local function ajustarAltura()
    if not janela then
        return
    end
    local texto = janela:getChildById('texto')
    local membros = janela:getChildById('membros')
    local altura = texto:getHeight() + membros:getHeight() + 110
    janela:setHeight(math.max(180, altura))
end

local function mostrar(d)
    if pedido ~= d.pedido then
        respondi = false
    end
    pedido = d.pedido
    prazoFim = g_clock.millis() + (tonumber(d.prazo) or 0) * 1000
    janela:setText(d.titulo or tr('Entrar na masmorra'))
    janela:getChildById('texto'):setText(d.texto or '')

    local eu = g_game.getLocalPlayer()
    local meuNome = eu and eu:getName() or ''
    local lista = janela:getChildById('membros')
    lista:destroyChildren()
    for _, m in ipairs(type(d.membros) == 'table' and d.membros or {}) do
        if type(m) == 'table' then
            local linha = g_ui.createWidget('AceiteMembro', lista)
            local e = ESTADOS[m.estado] or ESTADOS.esperando
            local nome = tostring(m.nome or '?')
            if nome == meuNome then
                nome = nome .. tr(' (voc\234)')
                if m.estado == 'aceitou' then
                    respondi = true
                end
            end
            linha:getChildById('nome'):setText(nome)
            local estado = linha:getChildById('estado')
            estado:setText(tr(e.texto))
            estado:setColor(e.cor)
        end
    end
    janela:getChildById('aceitar'):setEnabled(not respondi)
    janela:getChildById('aceitar'):setText(respondi and tr('Aceito') or tr('Aceitar'))

    if not janela:isVisible() then
        janela:show()
        local tela = g_ui.getRootWidget():getSize()
        janela:setPosition({ x = math.floor((tela.width - janela:getWidth()) / 2), y = math.floor(tela.height * 0.3) })
    end
    janela:raise()
    janela:focus()
    pintarTempo()
    relogio = relogio or cycleEvent(pintarTempo, 250)
    -- a altura do texto so e conhecida depois do layout
    scheduleEvent(ajustarAltura, 1)
end

function aceitar()
    if not pedido or respondi then
        return
    end
    respondi = true
    enviar('aceitar ' .. pedido)
    if janela then
        janela:getChildById('aceitar'):setEnabled(false)
        janela:getChildById('aceitar'):setText(tr('Aceito'))
    end
    pintarTempo()
end

-- Recusar (botao, Escape ou fechar a janela). Depois de aceitar, fechar so esconde a janela: o servidor continua esperando os outros.
function recusar()
    if not pedido then
        esconder()
        return
    end
    if not respondi then
        enviar('recusar ' .. pedido)
        esconder()
    elseif janela then
        janela:hide()
    end
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' then
        return
    end
    if d.acao == 'abrir' or d.acao == 'atualizar' then
        -- "atualizar" de um pedido que nao e o aberto (chegou atrasado) fica de fora
        if d.acao == 'atualizar' and pedido ~= nil and pedido ~= d.pedido then
            return
        end
        mostrar(d)
    elseif d.acao == 'fechar' then
        if pedido == nil or d.pedido == nil or d.pedido == pedido then
            esconder()
        end
    end
end

function init()
    janela = g_ui.displayUI('aceiteparty')
    janela:hide()
    local botaoFechar = janela:recursiveGetChildById('closeButton')
    if botaoFechar then
        botaoFechar.onClick = recusar
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = esconder })
end

function terminate()
    disconnect(g_game, { onGameEnd = esconder })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    pararRelogio()
    if janela then
        janela:destroy()
        janela = nil
    end
end
