-- Janela das profissoes: nivel, experiencia e bonus. Quem guarda e calcula e o servidor (datapack lib/economia/servicos/progresso.lua,
-- opcode estendido 133 v1, docs/protocolo.md do mmo-jjk). Cliente -> servidor: "1 pedir". Ctrl+Shift+O, botao do topo ou menu Personagem.
local OPCODE = 133

local janela, botao, dados, pedido = nil, nil, nil, nil
local liberada = false -- o servidor diz se a coleta vale para este jogador (opcode 127, campo "coleta")

-- O HUD e o menu do celular so mostram a janela quando ela serve para alguma coisa.
function disponivel()
    return liberada
end

function definirDisponivel(sim)
    liberada = sim
    if not sim and janela and janela:isVisible() then
        fechar()
    end
end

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

local function pct(v)
    return (string.format('%.1f', tonumber(v) or 0):gsub('%.0$', ''):gsub('%.', ','))
end

local function atualizar()
    if not janela or not dados then
        return
    end
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    -- um titulo por grupo (Coleta, Fabricacao) e as linhas dele
    for _, grupo in ipairs(dados.grupos or {}) do
        g_ui.createWidget('ProfissaoGrupo', lista):setText(tostring(grupo.nome or ''))
        local coleta = grupo.id == 'coleta'
        local verbo = coleta and tr('Coleta') or (grupo.id == 'refino' and tr('Refina') or tr('Fabrica'))
        for _, r in ipairs(grupo.ramos or {}) do
            local l = g_ui.createWidget('ProfissaoLinha', lista)
            l:getChildById('icone'):setItemId(tonumber(r.icone) or 0)
            l:getChildById('nome'):setText(tostring(r.nome))
            l:getChildById('nivel'):setText(tr('nível %d', r.nivel))
            l:getChildById('tier'):setText(r.dominio and tr('%s até T%d  (T%d no nível %d)', verbo, r.tier, r.tier + 1, r.dominio) or tr('%s até T%d', verbo, r.tier))
            l:getChildById('bonus'):setText(coleta and tr('Velocidade +%s%%   Rendimento +%s%%', pct(r.velocidade), pct(r.rendimento))
                or tr(grupo.id == 'refino' and 'Use a estação da vila para refinar.' or 'Use a estação da vila para fabricar.'))
            local trilho = l:getChildById('trilho')
            local ultimo = (tonumber(r.proximo) or 0) <= 0
            trilho:getChildById('conta'):setText(ultimo and tr('nível máximo') or string.format('%s / %s', milhar(r.xp), milhar(r.proximo)))
            local cheio = trilho:getChildById('cheio')
            local function encher()
                cheio:setWidth(math.max(1, math.floor((trilho:getWidth() - 2) * (ultimo and 1 or math.min(1, r.xp / r.proximo)))))
            end
            trilho.onGeometryChange = encher -- a largura so existe depois do layout
            encher()
        end
    end
    janela:getChildById('vazio'):setVisible(lista:getChildCount() == 0)
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' or d.acao ~= 'lista' or type(d.grupos) ~= 'table' then
        return
    end
    dados = d
    if janela and janela:isVisible() then
        atualizar()
    end
end

-- A barra de coleta avisa a cada ciclo; com a janela aberta, pede os numeros novos (no maximo uma vez por segundo).
function aoGanhar()
    if janela and janela:isVisible() and not pedido then
        pedido = scheduleEvent(function()
            pedido = nil
            enviar('pedir')
        end, 1000)
    end
end

function fechar()
    if janela then
        janela:hide()
    end
    if botao then
        botao:setOn(false)
    end
end

function abrir()
    if not g_game.isOnline() or not janela then
        return
    end
    if not liberada then
        modules.game_textmessage.displayFailureMessage(tr('A coleta ainda não está disponível.'))
        return
    end
    janela:show()
    janela:raise()
    janela:focus()
    atualizar()
    if botao then
        botao:setOn(true)
    end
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
    if pedido then
        removeEvent(pedido)
        pedido = nil
    end
    fechar()
    dados = nil
    liberada = false
end

function init()
    g_ui.importStyle('profissoes')
    janela = g_ui.createWidget('ProfissoesJanela', rootWidget)
    janela:hide()
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    botao = modules.client_topmenu.addRightGameToggleButton('profissoesButton', tr('Profissões') .. ' (Ctrl+Shift+O)',
        '/modules/game_hud/images/icones/profissoes', alternar)
    g_keyboard.bindKeyDown('Ctrl+Shift+O', alternar)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    aoSair()
    g_keyboard.unbindKeyDown('Ctrl+Shift+O')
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
