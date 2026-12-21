-- O farol caido aceso (Ato V da Ilha Inicial; decisao do Robson em 21/12/2026: so quem levou as tres centelhas ve a chama). O servidor
-- manda { acao = "farol", x, y, z, item } pelo opcode 146 (lib/core/abertura_ilha.lua, A.farol) no login e quando o farol acende.
-- Aqui a fogueira daquela posicao sai da tela e a chama das centelhas (item 32135, com luz propria) entra no lugar, so para este
-- jogador. Quando o servidor descreve o tile de novo (o jogador se afasta e volta), a fogueira volta: a vigia confere a cada segundo.
local FOGUEIRA = 10886
local farolPos, farolItem, farolVigia

local function trocarFarol()
    if not farolPos or not g_game.isOnline() then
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

function acenderFarol(d)
    farolPos = { x = d.x, y = d.y, z = d.z }
    farolItem = d.item
    if not farolVigia then
        farolVigia = cycleEvent(trocarFarol, 1000)
    end
    trocarFarol()
end

function apagarFarol()
    if farolVigia then
        removeEvent(farolVigia)
        farolVigia = nil
    end
    farolPos = nil
end
