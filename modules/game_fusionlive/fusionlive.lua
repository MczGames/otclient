-- Fusion Live: a janela da bola de cristal Lumenyx (lista de lives e a propria live) e a moldura enquanto se assiste.
-- Servidor: datapack lib/core/fusion_live.lua, opcode estendido 140 v1 (docs/protocolo.md do mmo-jjk). Assistir troca so o mapa da
-- tela: vida, skills, inventario e conversas continuam sendo os do proprio personagem, que segue treinando na arena.
-- Janela: usar a Lumenyx, botao do topo ou Ctrl+Shift+O.
local OPCODE = 140
local TECLA = 'Ctrl+Shift+O'
local COR_ZONA = { segura = '#7fd18a', amarela = '#ffd54a', vermelha = '#ff6a55', preta = '#c9c2d8' }
local NOME_ZONA = { segura = 'Área segura', amarela = 'Zona amarela', vermelha = 'Zona vermelha', preta = 'Zona preta' }

local janela, botao, barra, moldura = nil, nil, nil, nil
local estado = nil -- ultimo estado da janela
local vendo, vendoEm = nil, 0 -- live na tela e quando os dados chegaram
local relogio, atualizacao = nil, nil

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

local function painelDoMapa()
    return modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
end

local function tempo(s)
    s = math.max(0, math.floor(s))
    if s >= 3600 then
        return string.format('%d:%02d:%02d', math.floor(s / 3600), math.floor(s / 60) % 60, s % 60)
    end
    return string.format('%02d:%02d', math.floor(s / 60), s % 60)
end

local function espectadores(n)
    return n == 1 and tr('1 assistindo') or tr('%d assistindo', n)
end

local function aviso(texto, erro)
    if not texto or texto == '' or not modules.game_textmessage then
        return
    end
    if erro then
        modules.game_textmessage.displayFailureMessage(texto)
    else
        modules.game_textmessage.displayStatusMessage(texto)
    end
end

-- ------------------------------------------------------------------ janela

local function pintarMinha()
    local minha = janela:getChildById('minha')
    local no_ar = estado.transmitindo
    local situacao = minha:getChildById('situacao')
    minha:getChildById('ligar'):setText(no_ar and tr('Encerrar live') or tr('Iniciar live'))
    minha:getChildById('ligar'):setOn(no_ar)
    minha:getChildById('titulo'):setEnabled(not no_ar)
    if no_ar then
        situacao:setColor('#ff6a6a')
        situacao:setText(tr('NO AR') .. '   ' .. espectadores(estado.espectadores or 0))
        minha:getChildById('titulo'):setText(estado.titulo or '')
    else
        situacao:setColor('#9fb4d8')
        situacao:setText(tr('Sua live está desligada. Quem assiste vê o seu mapa e as falas por perto, nunca conversas privadas ou o inventário.'))
    end
end

local function criarLinha(lista, l)
    local w = g_ui.createWidget('LiveLinha', lista)
    w:getChildById('quadro'):getChildById('bicho'):setOutfit({
        type = l.look or 0, head = l.cabeca or 0, body = l.corpo or 0, legs = l.pernas or 0, feet = l.pes or 0, addons = l.adornos or 0,
    })
    w:getChildById('nome'):setText(l.nome)
    w:getChildById('ficha'):setText(tr('Nível %d', l.nivel) .. (l.classe ~= '' and ('  |  ' .. l.classe) or ''))
    w:getChildById('titulo'):setText(l.titulo ~= '' and l.titulo or tr('Sem título'))
    local zona = w:getChildById('zona')
    zona:setText(NOME_ZONA[l.zona] or '')
    zona:setColor(COR_ZONA[l.zona] or '#9fb4d8')
    w:getChildById('publico'):setText(espectadores(l.espectadores or 0) .. '  |  ' .. tempo(l.segundos or 0))
    local b = w:getChildById('assistir')
    local atual = estado.assistindo == l.nome
    b:setText(atual and tr('Assistindo') or tr('Assistir'))
    b:setEnabled(estado.orbe and not atual and not estado.transmitindo)
    b.onClick = function()
        enviar('assistir ' .. l.nome)
    end
end

local function pintar()
    if not janela or not estado then
        return
    end
    pintarMinha()
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    for _, l in ipairs(estado.lives) do
        criarLinha(lista, l)
    end
    local vazio = janela:getChildById('vazio')
    vazio:setVisible(#estado.lives == 0)
    local dica = janela:getChildById('dica')
    if estado.transmitindo then
        dica:setText(tr('Encerre a sua live para assistir às outras.'))
    elseif not estado.orbe then
        dica:setText(tr('Para assistir, chegue perto da Lumenyx, na Arena de Treino.'))
    else
        dica:setText(tr('O seu treino continua enquanto você assiste.'))
    end
end

function fechar()
    if janela then
        janela:hide()
    end
    if botao then
        botao:setOn(false)
    end
    if atualizacao then
        removeEvent(atualizacao)
        atualizacao = nil
    end
end

function abrir()
    if not janela or not g_game.isOnline() then
        return
    end
    janela:show()
    janela:raise()
    janela:focus()
    if botao then
        botao:setOn(true)
    end
    enviar('pedir')
    atualizacao = atualizacao or cycleEvent(function()
        enviar('pedir')
    end, 5000)
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

-- ------------------------------------------------------------------ enquanto assiste

function assistindo()
    return vendo ~= nil
end

local function pintarBarra()
    if not barra or not vendo then
        return
    end
    barra:getChildById('nome'):setText(vendo.nome)
    local partes = { tr('Nível %d', vendo.nivel) }
    if vendo.classe ~= '' then
        partes[#partes + 1] = vendo.classe
    end
    partes[#partes + 1] = espectadores(vendo.espectadores or 0)
    partes[#partes + 1] = tempo((vendo.segundos or 0) + (g_clock.millis() - vendoEm) / 1000)
    barra:getChildById('ficha'):setText(table.concat(partes, '  |  '))
    barra:getChildById('titulo'):setText(vendo.titulo or '')
    local linhas = {}
    for _, t in ipairs(vendo.treino or {}) do
        linhas[#linhas + 1] = string.format('%s %d (%d%%)', t[1], t[2], t[3])
    end
    barra:getChildById('treino'):setText(#linhas > 0 and (tr('Seu treino continua') .. ':  ' .. table.concat(linhas, '   ')) or '')
end

local function esconderMoldura()
    if moldura then
        moldura:destroy()
        moldura = nil
    end
    if barra then
        barra:destroy()
        barra = nil
    end
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
end

local function mostrarMoldura()
    local painel = painelDoMapa()
    if not painel then
        return
    end
    if not moldura then
        moldura = g_ui.createWidget('LiveMoldura', painel) -- cobre o mapa: clicar nele nao anda nem ataca
        moldura:lower()
    end
    if not barra then
        barra = g_ui.createWidget('LiveBarra', painel)
        barra:getChildById('voltar').onClick = function()
            enviar('parar')
        end
        barra:getChildById('outras').onClick = abrir
    end
    barra:raise()
    pintarBarra()
    relogio = relogio or cycleEvent(pintarBarra, 1000)
end

-- O servidor nunca soltou o alvo; aqui as criaturas da arena sao objetos novos e o quadrado de ataque precisa voltar.
local function mirarDeNovo(id)
    if not id or id == 0 then
        return
    end
    scheduleEvent(function()
        local criatura = g_game.isOnline() and g_map.getCreatureById(id)
        if criatura and g_game.getAttackingCreature() ~= criatura then
            g_game.attack(criatura)
        end
    end, 250)
end

-- ------------------------------------------------------------------ pacotes

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' or d.v ~= 1 then
        return
    end
    if d.acao == 'estado' or d.acao == 'abrir' then
        if type(d.lives) ~= 'table' then
            return
        end
        estado = d
        if janela then
            janela:getChildById('minha'):getChildById('titulo'):setMaxLength(d.titulo_max or 40)
        end
        if d.acao == 'abrir' and not janela:isVisible() then
            abrir()
        end
        pintar()
    elseif d.acao == 'assistindo' then
        local nova = not vendo or vendo.nome ~= d.nome
        vendo, vendoEm = d, g_clock.millis()
        if nova then
            fechar()
        end
        mostrarMoldura()
    elseif d.acao == 'fim' then
        vendo = nil
        esconderMoldura()
        aviso(d.mensagem)
        mirarDeNovo(tonumber(d.alvo))
        if janela and janela:isVisible() then
            enviar('pedir')
        end
    elseif d.acao == 'recusa' then
        aviso(d.mensagem, true)
    end
end

local function aoSair()
    fechar()
    esconderMoldura()
    vendo, estado = nil, nil
end

function init()
    g_ui.importStyle('fusionlive')
    janela = g_ui.createWidget('LiveJanela', rootWidget)
    janela:hide()
    local minha = janela:getChildById('minha')
    minha:getChildById('ligar').onClick = function()
        if estado and estado.transmitindo then
            enviar('desligar')
        else
            enviar('ligar ' .. minha:getChildById('titulo'):getText())
        end
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    botao = modules.client_topmenu.addRightGameToggleButton('fusionLiveButton', 'Fusion Live (' .. TECLA .. ')',
        '/modules/game_hud/images/icones/live', alternar)
    g_keyboard.bindKeyDown(TECLA, alternar)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    g_keyboard.unbindKeyDown(TECLA)
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    aoSair()
    if botao then
        botao:destroy()
        botao = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
end
