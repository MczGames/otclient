-- Personalizar personagem (Fusion Legacy, pedido do Robson em 09/12/2026; docs/cosmeticos.md do mmo-jjk).
-- A roupa e as cores nao sao mais escolhidas: todo jogador veste o corpo base do paperdoll (251 masculino, 252 feminino) e o
-- visual extra vem dos cosmeticos, skins sem atributo nos slots cabeça, peito, mão direita, mão esquerda, pernas, pés e aura.
-- Eles não caem, não são vendidos nem trocados e ficam num armazenamento do personagem, mostrado aqui. O cosmético equipado
-- aparece SEMPRE, mesmo sem peça no slot e com qualquer arma.
-- Servidor (lib/core/cosmeticos.lua do datapack), opcode estendido 143 v1:
--   cliente -> servidor: "1 abrir" | "1 equipar <chave>" | "1 tirar <slot>"
--   servidor -> cliente: {"v":1,"slots":[{"id","n"}],"lista":[{"k","n","s","c","t","e"}],"eq":{"<slot>":"<chave>"}}
-- O corpo que os outros veem vem pelo opcode 142 (game_paperdolls/fusion.lua). A prévia copia as camadas do jogador e, com um
-- cosmético escolhido na lista, mostra como ele fica antes de equipar.

local OPCODE = 143
local VERSAO = 1

local janela = nil
local estado = nil -- o que o servidor mandou por último
local porChave = {}
local slotAtual = 'cabeca'
local selecionado = nil -- chave escolhida na lista (prova na prévia)
local direcao = South
local BRILHOS = { 373, 374, 375 } -- brilho do conjunto (fusion.lua): a prévia mostra igual ao jogo

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, VERSAO .. ' ' .. texto)
    end
end

local function equipado(slot)
    return estado and type(estado.eq) == 'table' and estado.eq[slot] or nil
end

-- ------------------------------------------------------------------ prévia

local function montarPrevia()
    local player = g_game.getLocalPlayer()
    if not janela or not player then
        return
    end
    local previa = janela:getChildById('previa')
    previa:setOutfit({ type = player:getOutfit().type })
    previa:setDirection(direcao)
    local criatura = previa:getCreature()
    if not criatura then
        return
    end
    criatura:clearPaperdolls()
    criatura:clearAttachedEffects()
    local fp = modules.game_paperdolls and modules.game_paperdolls.FusionPaperdoll
    local item = selecionado and porChave[selecionado]
    local grupo = item and item.s ~= 'aura' and fp and fp.GRUPOS[item.s] or nil
    for _, pd in ipairs(player:getPaperdolls()) do
        local id = pd:getId()
        if fp and (not grupo or fp.grupo(id) ~= grupo) then
            local copia = pd:clone()
            fp.pintar(copia, fp.tierDe(player:getId(), id)) -- a cor do jogo (a tinta pode ainda estar sendo criada)
            criatura:attachPaperdoll(copia)
        end
    end
    if grupo and (tonumber(item.c) or 0) > 0 then
        local modelo = g_paperdolls.getById(item.c)
        if modelo then
            local pd = modelo:clone()
            fp.pintar(pd, item.t)
            criatura:attachPaperdoll(pd)
        end
    end
    for _, id in ipairs(BRILHOS) do
        if player:getAttachedEffectById(id) then
            local efeito = g_attachedEffects.getById(id)
            if efeito then
                criatura:attachEffect(efeito)
            end
        end
    end
    local aura = porChave[equipado('aura') or '']
    if item and item.s == 'aura' then
        aura = item
    end
    if aura and fp then
        -- e = por cima do corpo; f = camada de tras (negativo para o game_paperdolls desenhar atras)
        for _, id in ipairs({ tonumber(aura.e) or 0, -(tonumber(aura.f) or 0) }) do
            local efeito = id ~= 0 and fp.aura(id)
            if efeito then
                criatura:attachEffect(efeito)
            end
        end
    end
end

local function girar(passo)
    direcao = (direcao + passo) % 4
    montarPrevia()
end

-- ------------------------------------------------------------------ janela

local function atualizarBotoes()
    if not janela then
        return
    end
    local eq = equipado(slotAtual)
    janela:getChildById('equipar'):setEnabled(selecionado ~= nil and porChave[selecionado] ~= nil and eq ~= selecionado)
    janela:getChildById('tirar'):setEnabled(eq ~= nil)
end

local pintar

local function escolherSlot(slot)
    slotAtual = slot
    selecionado = nil
    pintar()
end

local function pintarSlots()
    local caixa = janela:getChildById('slots')
    caixa:destroyChildren()
    for _, s in ipairs(estado and estado.slots or {}) do
        local b = g_ui.createWidget('CosmeticoSlot', caixa)
        b:getChildById('nome'):setText(s.n)
        local eq = porChave[equipado(s.id) or '']
        b:getChildById('equipado'):setText(eq and eq.n or tr('nenhum'))
        b:setOn(s.id == slotAtual)
        b.onClick = function()
            escolherSlot(s.id)
        end
    end
end

local function pintarLista()
    local lista = janela:getChildById('lista')
    local queria = selecionado -- destruir a linha em foco avisa a lista (e zera o selecionado)
    lista:destroyChildren()
    local eq = equipado(slotAtual)
    local foco = nil
    local n = 0
    for _, item in ipairs(estado and estado.lista or {}) do
        if item.s == slotAtual then
            n = n + 1
            local linha = g_ui.createWidget('CosmeticoLinha', lista)
            linha.chave = item.k
            linha:getChildById('nome'):setText(item.n)
            linha:getChildById('estado'):setText(item.k == eq and tr('equipado') or '')
            linha.onDoubleClick = function()
                if item.k ~= equipado(slotAtual) then
                    enviar('equipar ' .. item.k)
                end
                return true
            end
            if item.k == queria then
                foco = linha
            end
        end
    end
    if foco then
        lista:focusChild(foco, KeyboardFocusReason)
    end
    selecionado = foco and queria or nil
    local vazio = janela:getChildById('vazio')
    vazio:setText(tr('Nenhum cosmético deste slot no seu armazenamento.'))
    vazio:setVisible(n == 0)
end

pintar = function()
    if not janela then
        return
    end
    porChave = {}
    for _, item in ipairs(estado and estado.lista or {}) do
        porChave[item.k] = item
    end
    pintarSlots()
    pintarLista()
    atualizarBotoes()
    montarPrevia()
end

function fechar()
    if janela then
        janela:hide()
    end
    selecionado = nil
end

-- Abre a janela e pede o armazenamento ao servidor (menu do personagem: Personalizar personagem).
function abrir()
    if not g_game.isOnline() or not janela then
        return
    end
    local player = g_game.getLocalPlayer()
    direcao = player and player:getDirection() or South
    selecionado = nil
    janela:show()
    janela:raise()
    janela:focus()
    pintar()
    enviar('abrir')
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

local function aoReceber(protocol, opcode, dados)
    if type(dados) ~= 'table' or dados.v ~= VERSAO then
        return
    end
    estado = {
        slots = type(dados.slots) == 'table' and dados.slots or {},
        lista = type(dados.lista) == 'table' and dados.lista or {},
        eq = type(dados.eq) == 'table' and dados.eq or {},
    }
    if janela and janela:isVisible() then
        pintar()
    end
end

local function aoSair()
    estado = nil
    fechar()
end

function init()
    g_ui.importStyle('cosmeticos')
    janela = g_ui.createWidget('CosmeticosJanela', rootWidget)
    janela:setText(tr('Personalizar personagem'))
    janela:hide()
    janela.onEscape = fechar
    janela:getChildById('dica'):setText(tr('Cosméticos mudam só a aparência: não dão atributo, não caem e não podem ser vendidos '
        .. 'nem trocados. O cosmético equipado aparece sempre, mesmo sem peça no slot. Escolha um na lista para ver antes de equipar.'))
    janela:getChildById('equipar'):setText(tr('Equipar'))
    janela:getChildById('tirar'):setText(tr('Tirar'))
    janela:getChildById('fechar'):setText(tr('Fechar'))
    janela:getChildById('girarEsquerda').onClick = function()
        girar(1)
    end
    janela:getChildById('girarDireita').onClick = function()
        girar(-1)
    end
    janela:getChildById('equipar').onClick = function()
        if selecionado then
            enviar('equipar ' .. selecionado)
        end
    end
    janela:getChildById('tirar').onClick = function()
        enviar('tirar ' .. slotAtual)
    end
    janela:getChildById('fechar').onClick = fechar
    janela:getChildById('lista').onChildFocusChange = function(_, filho)
        selecionado = filho and filho.chave or nil
        atualizarBotoes()
        montarPrevia()
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
    estado = nil
end
