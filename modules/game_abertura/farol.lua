-- O farol caido aceso (Ato V da Ilha Inicial; decisao do Robson em 21/12/2026: so quem levou as tres centelhas ve a chama). O servidor
-- manda { acao = "farol", x, y, z, item } pelo opcode 146 (lib/core/abertura_ilha.lua, A.farol) no login e quando o farol acende.
-- Aqui a fogueira daquela posicao sai da tela e a chama das centelhas (item 32135, com luz propria) entra no lugar, so para este
-- jogador. Quando o servidor descreve o tile de novo (o jogador se afasta e volta), a fogueira volta: a vigia confere a cada segundo.
local FOGUEIRA = 10886
local farolPos, farolItem, farolVigia
-- A torre do farol caido se erguendo (bloco F da ilha): { acao = "farol_torre", pecas = { { x, y, z, item }, ... } } troca as pecas
-- deste jogador pelas do estagio novo (base, quase inteira ou o farol inteiro). Mesma vigia: o tile descrito de novo perde a peca.
local torre = {}
-- NPCs que este jogador nao ve (bloco F: um Iven so para cada um): { acao = "esconder", pos = { { x, y, z }, ... } }. O NPC parado
-- nesses tiles sai da tela; se o servidor o descrever de novo (o jogador voltou a ver o tile), a vigia tira outra vez.
local escondidos = {}
-- Itens do mapa trocados so na tela deste jogador (Ato II: o lampiao mais fraco perto do Odran): { acao = "trocar", pecas = { { x, y,
-- z, de, item }, ... } }. O "de" sai do tile e o "item" entra; a vigia repete quando o servidor descreve o tile de novo.
local trocados = {}

local function porPeca(p)
    local tile = g_map.getTile({ x = p.x, y = p.y, z = p.z })
    if not tile then
        return
    end
    for _, it in ipairs(tile:getItems()) do
        if it:getId() == p.item then
            return
        end
    end
    g_map.addThing(Item.create(p.item), { x = p.x, y = p.y, z = p.z }, -1)
end

local function tirarPeca(p)
    local tirou = false
    local tile = g_map.getTile({ x = p.x, y = p.y, z = p.z })
    for _, it in ipairs(tile and tile:getItems() or {}) do
        if it:getId() == p.item then
            g_map.removeThing(it)
            tirou = true
        end
    end
    return tirou
end

-- Troca, no tile de p, os itens "de" por um "para" (nada acontece se o "de" nao esta la).
local function trocarNoTile(p, de, para)
    if tirarPeca({ x = p.x, y = p.y, z = p.z, item = de }) then
        porPeca({ x = p.x, y = p.y, z = p.z, item = para })
    end
end

local function trocarFarol()
    if not g_game.isOnline() then
        return
    end
    for _, p in ipairs(trocados) do
        trocarNoTile(p, p.de, p.item)
    end
    for _, p in ipairs(torre) do
        porPeca(p)
    end
    for _, p in ipairs(escondidos) do
        local tile = g_map.getTile({ x = p.x, y = p.y, z = p.z })
        for _, c in ipairs(tile and tile:getCreatures() or {}) do
            if c:isNpc() then
                g_map.removeThing(c)
            end
        end
    end
    if not farolPos then
        return
    end
    local tile = g_map.getTile(farolPos)
    if not tile then
        return
    end
    local tem = false
    for _, it in ipairs(tile:getItems()) do
        local id = it:getId()
        if id == farolItem then
            tem = true
        elseif id == FOGUEIRA then
            g_map.removeThing(it)
        end
    end
    if not tem then
        g_map.addThing(Item.create(farolItem), farolPos, -1)
    end
end

local function vigiar()
    if not farolVigia then
        farolVigia = cycleEvent(trocarFarol, 1000)
    end
end

function erguerTorre(d)
    for _, p in ipairs(torre) do
        tirarPeca(p)
    end
    torre = type(d.pecas) == 'table' and d.pecas or {}
    vigiar()
    trocarFarol()
end

function trocarItens(d)
    for _, p in ipairs(trocados) do
        trocarNoTile(p, p.item, p.de)
    end
    trocados = type(d.pecas) == 'table' and d.pecas or {}
    vigiar()
    trocarFarol()
end

function esconderNpcs(d)
    escondidos = type(d.pos) == 'table' and d.pos or {}
    vigiar()
    trocarFarol()
end

function acenderFarol(d)
    farolPos = { x = d.x, y = d.y, z = d.z }
    farolItem = d.item
    vigiar()
    trocarFarol()
end

function apagarFarol()
    if farolVigia then
        removeEvent(farolVigia)
        farolVigia = nil
    end
    farolPos = nil
    torre = {}
    escondidos = {}
    trocados = {}
end
