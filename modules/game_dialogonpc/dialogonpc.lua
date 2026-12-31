-- Conversa com NPC por janela. Clicar no NPC (game_interface chama modules.game_dialogonpc.falar) manda "falar <id>" no
-- opcode estendido 124; o servidor (datapack lib/core/dialogo_npc.lua) responde em JSON com o texto do NPC e as opcoes.
-- Clicar numa opcao manda "escolher <n>"; fechar a janela manda "fechar". Teclas 1 a 9 escolhem a opcao. Protocolo: docs/protocolo.md.
local OPCODE = 124
local DISTANCIA = 4 -- igual a Balanceamento.npcs.dialogo.distancia_max do servidor

-- Conversas importantes de missao (campos "destaques" e "marca" do servidor): cor da tarja por estado. O dourado e o mesmo do
-- guia de missoes (game_guiamissoes); azul = em andamento; verde = pronta para entregar.
local CORES_DESTAQUE = {
    nova = '#f2b82e',
    andamento = '#6fa8e8',
    entregar = '#4cc26a',
}

local janela = nil
local npcAberto = nil
local npcUltimo = nil -- da ultima conversa, mesmo ja fechada: a loja abre logo depois
local totalOpcoes = 0

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if protocolo then
        protocolo:sendExtendedOpcode(OPCODE, texto)
    end
end

local function esconder()
    npcAberto = nil
    if janela then
        janela:hide()
    end
end

-- Fecha a janela e avisa o servidor (Escape, botao de fechar, ao se afastar).
function fechar()
    if npcAberto then
        enviar('fechar')
    end
    esconder()
end

function escolher(n)
    if not npcAberto or n < 1 or n > totalOpcoes then
        return
    end
    -- missao em andamento ou pronta: a seta do guia passa para ela
    local b = janela:getChildById('opcoes'):getChildByIndex(n)
    local guia = modules.game_guiamissoes
    if b and b.missao and guia and guia.seguirPeloNome then
        guia.seguirPeloNome(b.missao)
    end
    enviar('escolher ' .. n)
end

-- Criatura da ultima conversa, se ainda estiver a vista (nome e retrato da loja em game_npctrade).
function ultimoNpc()
    return npcUltimo and g_map.getCreatureById(npcUltimo) or nil
end

-- Chamado pelo clique no NPC (game_interface). Devolve true se tratou o clique.
-- Clique (direito ou esquerdo) num NPC: perto, conversa; longe, o personagem vai ate ele (seguindo, porque o NPC anda) e
-- conversa ao chegar. Andar com o teclado ou clicar em outra coisa cancela (o seguir para).
local ALCANCE_CONVERSA = 3
local npcPendente, eventoPendente = nil, nil

local function perto(npc)
    local player = g_game.getLocalPlayer()
    if not (player and npc) then
        return false
    end
    local a, b = player:getPosition(), npc:getPosition()
    return a and b and a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) <= ALCANCE_CONVERSA
end

local function pararDeIr()
    npcPendente = nil
    if eventoPendente then
        removeEvent(eventoPendente)
        eventoPendente = nil
    end
end

local function conferirChegada()
    eventoPendente = nil
    local npc = npcPendente
    if not npc or not g_game.isOnline() or npc:isDead() then
        return pararDeIr()
    end
    if perto(npc) then
        pararDeIr()
        if g_game.isFollowing() then
            g_game.cancelFollow()
        end
        falar(npc)
        return
    end
    -- o jogador fez outra coisa (andou, atacou, clicou no chao): desiste
    local seguindo = g_game.getFollowingCreature()
    if not seguindo or seguindo:getId() ~= npc:getId() then
        return pararDeIr()
    end
    eventoPendente = scheduleEvent(conferirChegada, 150)
end

function irEFalar(npc)
    if not (npc and npc:isNpc()) then
        return false
    end
    pararDeIr()
    if perto(npc) then
        falar(npc)
        return true
    end
    local player = g_game.getLocalPlayer()
    if not player or player:getPosition().z ~= npc:getPosition().z then
        return false
    end
    npcPendente = npc
    g_game.follow(npc)
    eventoPendente = scheduleEvent(conferirChegada, 150)
    return true
end

function falar(creature)
    if not g_game.isOnline() or not creature or not creature:isNpc() then
        return false
    end
    local jogador = g_game.getLocalPlayer()
    if not jogador then
        return false
    end
    local a, b = jogador:getPosition(), creature:getPosition()
    if a.z ~= b.z or math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) > DISTANCIA then
        modules.game_textmessage.displayFailureMessage(tr('Chegue mais perto para conversar.'))
        return true
    end
    enviar('falar ' .. creature:getId())
    return true
end

local function ajustarAltura()
    local texto = janela:recursiveGetChildById('texto')
    local cartao = janela:getChildById('cartao')
    cartao:setHeight(math.max(76, texto:getHeight() + 34))
    local opcoes = janela:getChildById('opcoes')
    local altura = cartao:getHeight() + 6 + totalOpcoes * 28
    janela:setHeight(altura + janela:getPaddingTop() + janela:getPaddingBottom() + 8)
    opcoes:setHeight(totalOpcoes * 28)
end

-- Pinta (ou limpa) a tarja de um botao de opcao. d = { tipo = "nova" | "andamento" | "entregar", texto = etiqueta }.
local function pintarOpcao(botao, d)
    local cor = d and CORES_DESTAQUE[d.tipo]
    local tarja, fundo, etiqueta = botao:getChildById('tarja'), botao:getChildById('fundo'), botao:getChildById('etiqueta')
    tarja:setVisible(cor ~= nil)
    fundo:setVisible(cor ~= nil)
    etiqueta:setVisible(cor ~= nil and (d.texto or '') ~= '')
    if not cor then
        return
    end
    tarja:setBackgroundColor(cor)
    fundo:setBackgroundColor(cor .. '2a')
    etiqueta:setText(d.texto or '')
    etiqueta:setColor(cor)
    -- o texto da opcao sai centralizado no tema: puxa para a esquerda metade do espaco da etiqueta, para os dois nao se tocarem
    botao:setTextOffset({ x = -math.floor((etiqueta:getWidth() + 12) / 2), y = 0 })
end

-- Tarja do cartao: a tela foi aberta por uma opcao de missao.
local function pintarCartao(d)
    local cartao = janela:getChildById('cartao')
    local cor = d and CORES_DESTAQUE[d.tipo]
    local tarja, marca = cartao:getChildById('tarja'), cartao:getChildById('marca')
    tarja:setVisible(cor ~= nil)
    marca:setVisible(cor ~= nil and (d.texto or '') ~= '')
    if cor then
        tarja:setBackgroundColor(cor)
        marca:setText(d.texto or '')
        marca:setColor(cor)
        cartao:setBorderColor(cor)
    else
        cartao:setBorderColor('#272727')
    end
end

local function mostrar(d)
    npcAberto = d.npc
    npcUltimo = d.npc
    local criatura = g_map.getCreatureById(d.npc)
    local retrato = janela:recursiveGetChildById('retrato')
    if criatura then
        retrato:setCreature(criatura)
    else
        retrato:setOutfit({ type = 0 })
    end
    janela:setText(d.nome or '')
    janela:recursiveGetChildById('nome'):setText(d.nome or '')
    janela:recursiveGetChildById('texto'):setText(d.texto or '')

    pintarCartao(type(d.marca) == 'table' and d.marca or nil)

    local destaques = {}
    for _, m in ipairs(type(d.destaques) == 'table' and d.destaques or {}) do
        if type(m) == 'table' and tonumber(m.i) then
            destaques[tonumber(m.i)] = m
        end
    end
    local opcoes = janela:getChildById('opcoes')
    opcoes:destroyChildren()
    totalOpcoes = 0
    for i, rotulo in ipairs(d.opcoes or {}) do
        local b = g_ui.createWidget('DialogoOpcao', opcoes)
        b:setText(i .. '. ' .. rotulo)
        pintarOpcao(b, destaques[i])
        b.onClick = function()
            escolher(i)
        end
        b.missao = destaques[i] and destaques[i].tipo ~= 'nova' and rotulo or nil
        totalOpcoes = i
    end
    if not janela:isVisible() then
        janela:show()
        local tela = g_ui.getRootWidget():getSize()
        janela:setPosition({ x = math.floor((tela.width - janela:getWidth()) / 2), y = math.floor(tela.height * 0.55) })
    end
    janela:raise()
    janela:focus()
    -- a altura do texto so e conhecida depois do layout
    scheduleEvent(ajustarAltura, 1)
    ajustarAltura()
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' then
        return
    end
    if d.acao == 'abrir' then
        mostrar(d)
    elseif d.acao == 'fechar' then
        esconder()
    end
end

local function aoTecla(widget, tecla)
    local n = tecla - KeyNumpad1 + 1
    if n < 1 or n > 9 then
        n = tecla - Key1 + 1
    end
    if n >= 1 and n <= 9 and n <= totalOpcoes then
        escolher(n)
        return true
    end
    return false
end

function esquecer()
    npcUltimo = nil
end

function init()
    janela = g_ui.displayUI('dialogonpc')
    janela:hide()
    janela.onKeyPress = function(w, tecla, mods)
        if mods == KeyboardNoModifier then
            return aoTecla(w, tecla)
        end
        return false
    end
    local botaoFechar = janela:recursiveGetChildById('closeButton')
    if botaoFechar then
        botaoFechar.onClick = fechar
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = esconder, onGameStart = esquecer })
end

function terminate()
    disconnect(g_game, { onGameEnd = esconder, onGameStart = esquecer })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
end
