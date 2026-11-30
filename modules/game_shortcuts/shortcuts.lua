local shortcutsWindow
local shortcuts
local shortcutIcons
local eventoLayout

-- Fusion Legacy, tela de jogo no celular: o chat comeca fechado (botao de chat acima dos atalhos) e as barras de
-- acao e de magias descem para o rodape. Com o chat aberto, as barras sobem junto.
local RODAPE_FECHADO = 48
local RODAPE_ABERTO = 200
local ALTURA_BARRA_ACOES = 8

local function ajustarRodape()
  local gi = modules.game_interface
  local divisor, chat = gi.getBottomSplitter(), gi.getBottomPanel()
  if not divisor or not chat then return end
  local rodape = chat:isVisible() and RODAPE_ABERTO or RODAPE_FECHADO
  divisor:setMarginBottom(rodape)
  if modules.game_livromagias and modules.game_livromagias.definirMargemHud then
    modules.game_livromagias.definirMargemHud(rodape + ALTURA_BARRA_ACOES)
  end
end

local function layoutInicial()
  eventoLayout = nil
  if not g_game.isOnline() then return end
  modules.game_console.extendedViewHide(true)
  ajustarRodape()
end

function init()
  if not g_platform.isMobile() then return end

  shortcutsWindow = g_ui.displayUI('shortcuts')
  shortcuts = shortcutsWindow.shortcuts
  shortcutIcons = shortcuts.shortcutIcons

  connect(g_game, {
    onGameStart = onGameStart,
    onGameEnd = onGameEnd 
  })
  
  setupShortcuts()
end

function terminate()
  if not g_platform.isMobile() then return end

  disconnect(g_game, {
    onGameStart = onGameStart,
    onGameEnd = onGameEnd 
  })

  shortcutsWindow:destroy()
  shortcutsWindow = nil
end

function onGameStart()
  shortcuts:show()
  connect(modules.game_interface.getBottomPanel(), { onVisibilityChange = ajustarRodape })
  removeEvent(eventoLayout)
  -- depois que a interface e o livro de magias montaram a tela
  eventoLayout = scheduleEvent(layoutInicial, 1200)
end

function onGameEnd()
  shortcuts:hide()
  removeEvent(eventoLayout)
  eventoLayout = nil
  disconnect(modules.game_interface.getBottomPanel(), { onVisibilityChange = ajustarRodape })
end

function hide()
  shortcutsWindow:hide()
end

function show()
  shortcutsWindow:show()
end

function setupShortcuts()
  if not g_platform.isMobile() then return end
  for _, widget in ipairs(shortcutIcons:getChildren()) do
    widget.image:setChecked(false)
    widget.lastClicked = 0
    widget.onClick = function()
      if widget.image:isChecked() then
        widget.image:setChecked(false)
        return
      end
      resetShortcuts()
      widget.image:setChecked(true)
      widget.lastClicked = g_clock.millis()
    end
  end
end

function resetShortcuts()
  for _, widget in ipairs(shortcutIcons:getChildren()) do
    widget.image:setChecked(false)
    widget.lastClicked = 0
  end
end

function getShortcut()
  for _, widget in ipairs(shortcutIcons:getChildren()) do
    if widget.image:isChecked() then
      return widget:getId()
    end
  end
  return ""
end

function getPanel()
  return shortcuts
end