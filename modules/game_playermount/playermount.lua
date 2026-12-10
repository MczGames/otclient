function init()
    connect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })
    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })
    offline()
end

function online()
    if g_game.getFeature(GamePlayerMounts) then
        Keybind.new("Movement", "Mount/dismount", "Ctrl+R", "")
        Keybind.bind("Movement", "Mount/dismount", {
            {
              type = KEY_DOWN,
              callback = toggleMount,
            }
          })
    end
end

function offline()
    if g_game.getFeature(GamePlayerMounts) then
        Keybind.delete("Movement", "Mount/dismount")
    end
end

-- mmo-jjk: o corpo base do paperdoll (251 e 252) so monta nas montarias da familia paperdoll, e o montar do motor nao
-- serve para ele (usa a "montaria atual", que so a troca de roupa grava, e a troca de roupa esta desligada). No corpo base o
-- atalho manda o pedido "montar" do opcode 143 (cosmeticos), e o servidor monta na montaria do corpo base ou desmonta
-- (datapack/data-fl/lib/core/cosmeticos.lua, Cosmeticos.montar).
local CORPO_BASE = { [251] = true, [252] = true }
local OPCODE_COSMETICOS, VERSAO_COSMETICOS = 143, 1

function toggleMount()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    local protocolo = g_game.getProtocolGame()
    if CORPO_BASE[player:getOutfit().type] and protocolo then
        protocolo:sendExtendedOpcode(OPCODE_COSMETICOS, VERSAO_COSMETICOS .. ' montar')
        return
    end
    player:toggleMount()
end

function mount()
    local player = g_game.getLocalPlayer()
    if player then
        player:mount()
    end
end

function dismount()
    local player = g_game.getLocalPlayer()
    if player then
        player:dismount()
    end
end
