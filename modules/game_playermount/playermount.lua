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
        -- mmo-jjk (pedido do Robson em 10/12/2026): tecla R com o chat desligado (W, A, S, D, Q, E, Z e C andam) e Ctrl+R
        -- com ele ligado, como o I do inventario; o Ctrl+R fica tambem como segunda tecla com o chat desligado. O botao do
        -- cavalo, a esquerda dos modos de combate (game_livromagias/barra.lua), faz o mesmo.
        -- Nome novo (era "Mount/dismount") para o R valer tambem em quem ja tinha os atalhos salvos com o Ctrl+R.
        Keybind.new("Movement", "Montar/desmontar", { [CHAT_MODE.ON] = "Ctrl+R", [CHAT_MODE.OFF] = "R" },
            { [CHAT_MODE.ON] = "", [CHAT_MODE.OFF] = "Ctrl+R" })
        Keybind.bind("Movement", "Montar/desmontar", {
            {
              type = KEY_DOWN,
              callback = toggleMount,
            }
          })
    end
end

function offline()
    if g_game.getFeature(GamePlayerMounts) then
        Keybind.delete("Movement", "Montar/desmontar")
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
