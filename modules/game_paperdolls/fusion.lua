-- Fusion Legacy: o equipamento aparece no corpo (piloto de 09/12/2026).
-- O jogador veste um corpo base em roupa de baixo (outfits 251 e 252) e cada peca equipada e uma CAMADA: um outfit proprio que o
-- Paperdoll do cliente desenha por cima do corpo, na mesma direcao e no mesmo quadro do andar (as camadas tem a mesma estrutura
-- do corpo: 1 quadro parado e 4 de andar). Quem decide as camadas de cada jogador e o servidor (lib/core/paperdoll.lua do
-- datapack, opcode estendido 142 v1, docs/protocolo.md do mmo-jjk):
--   servidor -> cliente: {"v":1,"c":{"<id da criatura>":[camadas]}} (lista vazia = tirar todas)
--   cliente -> servidor: "1 <id>,<id>" pede as camadas de quem acabou de aparecer na tela
local OPCODE = 142
local VERSAO = 1
local JUNTAR_MS = 150 -- quem aparece nesse intervalo vai num pedido so

-- camada (= looktype da peca) -> configuracao do PaperdollManager. A prioridade e a ordem de desenho do PixelLab
-- (draw_order do ZIP de camadas): pernas, botas, peito, arma, escudo/livro, cabeca (a menor e desenhada primeiro).
-- No corpo so aparecem os seis slots (capacete, armadura, calcas, botas, arma e escudo); qual camada cada jogador veste
-- vem do servidor (Paperdoll.BASES no lib/core/paperdoll.lua do datapack). Camadas do paperdoll: outfits 253-255 e 400-499.
local PERNAS, BOTAS, PEITO, ARMA, ESCUDO, CABECA = 1, 2, 3, 4, 5, 6
local CAMADAS = {
    [400] = { nome = 'Pernas de placas', priority = PERNAS },
    [404] = { nome = 'Calca de couro', priority = PERNAS },
    [408] = { nome = 'Calca de tecido', priority = PERNAS },
    [401] = { nome = 'Botas de placas', priority = BOTAS },
    [405] = { nome = 'Botas de couro', priority = BOTAS },
    [409] = { nome = 'Sapatos de tecido', priority = BOTAS },
    [254] = { nome = 'Peitoral de aco', priority = PEITO },
    [403] = { nome = 'Gibao de couro', priority = PEITO },
    [407] = { nome = 'Tunica de tecido', priority = PEITO },
    [255] = { nome = 'Espada', priority = ARMA },
    [414] = { nome = 'Montante', priority = ARMA },
    [415] = { nome = 'Lanca', priority = ARMA },
    [412] = { nome = 'Arco', priority = ARMA },
    [413] = { nome = 'Besta', priority = ARMA },
    [419] = { nome = 'Varinha', priority = ARMA },
    [416] = { nome = 'Cajado', priority = ARMA },
    [418] = { nome = 'Cetro', priority = ARMA },
    [417] = { nome = 'Baculo', priority = ARMA },
    [410] = { nome = 'Escudo de madeira', priority = ESCUDO },
    [411] = { nome = 'Livro', priority = ESCUDO },
    [253] = { nome = 'Elmo de aco', priority = CABECA },
    [402] = { nome = 'Capuz de couro', priority = CABECA },
    [406] = { nome = 'Capuz de tecido', priority = CABECA },
}

for id, c in pairs(CAMADAS) do
    PaperdollManager.register(id, c.nome, id, {
        priority = c.priority,
        showOnMount = false, -- o corpo base ainda nao monta; a camada nao tem a pose montada
    })
end

local camadasDe = {} -- [id da criatura] = lista de camadas (o que o servidor mandou por ultimo)
local fila, filaEvento = {}, nil

local function aplicar(creature, lista)
    local quer = {}
    for _, id in ipairs(lista) do
        quer[id] = true
    end
    for _, pd in ipairs(creature:getPaperdolls()) do
        local id = pd:getId()
        if CAMADAS[id] and not quer[id] then
            creature:detachPaperdollById(id)
        end
    end
    for _, id in ipairs(lista) do
        if CAMADAS[id] and not creature:getPaperdollById(id) then
            local modelo = g_paperdolls.getById(id)
            if modelo then
                creature:attachPaperdoll(modelo:clone())
            end
        end
    end
end

local function aoReceber(protocol, opcode, dados)
    if type(dados) ~= 'table' or dados.v ~= VERSAO or type(dados.c) ~= 'table' then
        return
    end
    for chave, lista in pairs(dados.c) do
        local cid = tonumber(chave)
        if cid then
            local camadas = {}
            for _, id in ipairs(type(lista) == 'table' and lista or {}) do
                camadas[#camadas + 1] = tonumber(id)
            end
            camadasDe[cid] = camadas
            local creature = g_map.getCreatureById(cid)
            if creature then
                aplicar(creature, camadas)
            end
        end
    end
end

local function pedirFila()
    filaEvento = nil
    local ids = {}
    for cid in pairs(fila) do
        ids[#ids + 1] = tostring(cid)
    end
    fila = {}
    if #ids == 0 or not g_game.isOnline() then
        return
    end
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, VERSAO .. ' ' .. table.concat(ids, ',', 1, math.min(#ids, 60)))
    end
end

local function aoAparecer(creature)
    if not creature:isPlayer() then
        return
    end
    local cid = creature:getId()
    -- o que ja se sabe entra na hora (a criatura volta para a tela com o objeto de antes ou um novo)
    if camadasDe[cid] then
        aplicar(creature, camadasDe[cid])
    end
    fila[cid] = true
    if not filaEvento then
        filaEvento = scheduleEvent(pedirFila, JUNTAR_MS)
    end
end

ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)

controller:registerEvents(Creature, { onAppear = aoAparecer })
controller:registerEvents(LocalPlayer, { onAppear = aoAparecer })

local terminarAntes = controller.onTerminate
function controller:onTerminate()
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if filaEvento then
        removeEvent(filaEvento)
        filaEvento = nil
    end
    if terminarAntes then
        terminarAntes(self)
    end
end

local fimAntes = controller.onGameEnd
function controller:onGameEnd()
    camadasDe, fila = {}, {}
    if fimAntes then
        fimAntes(self)
    end
end
