-- Fusion Legacy: monstros que ocupam mais de um sqm (pedido do Robson em 11/12/2026; docs/monstros-grandes.md do mmo-jjk).
-- Quando o cliente passa a conhecer uma criatura maior que 1x1, o servidor manda a forma dela pelo opcode estendido 144
-- (canary-jjk, ProtocolGame::AddCreature; docs/protocolo.md do mmo-jjk):
--   servidor -> cliente: "<id da criatura> <largura> <altura>"   (largura e altura em sqm, 1 ou 2)
-- A mensagem chega antes da criatura, por isso a forma fica guardada pelo id no g_map (Map::setCreatureFootprint).
-- A posicao da criatura e o tile de baixo a direita da forma; nos outros tiles da forma (a sombra) o personagem nao anda, o
-- caminho desvia, e o clique e o cursor de ataque acham a criatura (Map::getFootprintOwner, Tile::isWalkable).
local OPCODE = 144

local function aoReceber(protocol, opcode, buffer)
    local id, largura, altura = tostring(buffer or ''):match('^%s*(%d+)%s+(%d+)%s+(%d+)')
    if id then
        g_map.setCreatureFootprint(tonumber(id), tonumber(largura), tonumber(altura))
    end
end

function init()
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
end
