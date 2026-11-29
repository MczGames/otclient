-- Inventario do personagem: conteineres 14 (itens) e 15 (missao), abertos pelo servidor (canary-jjk
-- Player::openCharacterContainers; datapack lib/core/inventario.lua). Aqui: filtro por tipo, so os espacos usados mais uma folga
-- para soltar itens, e a carga (opcode estendido 127 v1, docs/protocolo.md do mmo-jjk).
-- Cliente -> servidor: "1 pedir" (carga atual) e "1 abrir" (reabre as janelas). Tecla: Ctrl+Shift+I.

local OPCODE = 127
local ID_INVENTARIO, ID_MISSAO = 14, 15
local FOLGA = 5 -- espacos vazios mostrados depois do ultimo item
local FILTROS = {
    { 'todos', 'Todos' }, { 'arma', 'Armas' }, { 'armadura', 'Armaduras' }, { 'acessorio', 'Acessórios' },
    { 'consumivel', 'Consumíveis' }, { 'outro', 'Outros' },
}

local filtro = 'todos'
local ajustada = false
local carga = nil -- { peso, cap, velocidade }

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

function abrir()
    enviar('abrir')
end

local function nosso(container)
    return container:getId() == ID_INVENTARIO or container:getId() == ID_MISSAO
end

local function pintarCarga()
    local container = g_game.getContainer(ID_INVENTARIO)
    local janela = container and container.window
    local titulo = janela and janela:getChildById('miniwindowTitle')
    if not titulo then
        return
    end
    if not carga or carga.cap <= 0 then
        titulo:setText(container:getName())
        return
    end
    local pct = math.floor(100 * carga.peso / carga.cap)
    titulo:setText(string.format('%s  %d%%', container:getName(), pct))
    titulo:setColor(pct >= 200 and '#ff5a4a' or (pct > 100 and '#f2c14e' or '#9d9d9d'))
    titulo:setTooltip(tr('Carga: %d de %d.', math.floor(carga.peso / 100), math.floor(carga.cap / 100)) ..
        (pct > 100 and ('\n' .. tr('Velocidade: %d%%', carga.velocidade)) or ''))
end

-- Esconde o que o filtro nao quer e os espacos vazios que sobram na pagina.
local function aplicarFiltro(container)
    local painel = container.itemsPanel
    if not painel then
        return
    end
    local soFiltro = container:getId() == ID_INVENTARIO and filtro ~= 'todos'
    local ultimo = -1
    for slot = 0, container:getCapacity() - 1 do
        if container:getItem(slot) then
            ultimo = slot
        end
    end
    for slot = 0, container:getCapacity() - 1 do
        local w = painel:getChildById('item' .. slot)
        if w then
            local item = container:getItem(slot)
            local mostrar
            if item then
                mostrar = not soFiltro or (CategoriasItens[item:getId()] or 'outro') == filtro
            else
                mostrar = slot <= ultimo + FOLGA
            end
            w:setVisible(mostrar)
        end
    end
end

local function porFiltro(container)
    local painel = container.window:getChildById('pagePanel')
    if not painel then
        return
    end
    local paginas = container:getSize() > container:getCapacity()
    for _, id in ipairs({ 'prevPageButton', 'nextPageButton', 'pageLabel' }) do
        local w = painel:getChildById(id)
        if w then
            w:setVisible(paginas)
        end
    end
    if container:getId() ~= ID_INVENTARIO or painel:getChildById('filtroTipo') then
        return
    end
    local combo = g_ui.createWidget('ComboBox', painel)
    combo:setId('filtroTipo')
    combo:setWidth(110)
    combo:setHeight(18)
    combo:breakAnchors()
    combo:addAnchor(AnchorTop, 'parent', AnchorTop)
    combo:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    for _, f in ipairs(FILTROS) do
        combo:addOption(tr(f[2]), f[1])
        if f[1] == filtro then
            combo:setCurrentOptionByData(f[1], true)
        end
    end
    combo.onOptionChange = function(_, _, dado)
        filtro = dado
        local aberto = g_game.getContainer(ID_INVENTARIO)
        if aberto then
            aplicarFiltro(aberto)
        end
    end
end

local function aoAbrir(container)
    if not nosso(container) or not container.window then
        return
    end
    local up = container.window:getChildById('upButton')
    if up then
        up:setVisible(false)
    end
    porFiltro(container)
    aplicarFiltro(container)
    pintarCarga()
    -- primeira abertura: mostra algumas linhas, em vez de uma so
    if container:getId() == ID_INVENTARIO and not ajustada then
        ajustada = true
        container.window:setHeight(math.max(container.window:getHeight(), 215))
    end
end

local function aoMudar(container)
    if nosso(container) and container.window then
        porFiltro(container)
        aplicarFiltro(container)
    end
end

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'carga' then
        return
    end
    carga = { peso = tonumber(msg.peso) or 0, cap = tonumber(msg.cap) or 0, velocidade = tonumber(msg.velocidade) or 100 }
    pintarCarga()
end

local function aoEntrar()
    carga = nil
    ajustada = false
    scheduleEvent(function()
        enviar('pedir')
    end, 900)
end

function init()
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(Container, { onOpen = aoAbrir, onSizeChange = aoMudar, onUpdateItem = aoMudar })
    connect(g_game, { onGameStart = aoEntrar })
    g_keyboard.bindKeyDown('Ctrl+Shift+I', abrir)
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar })
    disconnect(Container, { onOpen = aoAbrir, onSizeChange = aoMudar, onUpdateItem = aoMudar })
    g_keyboard.unbindKeyDown('Ctrl+Shift+I')
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
end
