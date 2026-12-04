-- (Arquivo onde_coletar.lua, e nao marcas.lua: o game_inventario ja tem um marcas.lua e o cliente confunde os dois ao recarregar.)
-- Onde coletar um recurso: circulos verdes no minimapa e no mapa da Enciclopedia (pedido do Robson, 04/12/2026). A ficha do recurso
-- na Enciclopedia (botao "Marcar no mapa") manda os circulos: regioes com ponto de coleta dele (veio, arvore, planta, pedreira,
-- cardume) ou com bicho de caca que rende a pele. Os circulos vem prontos de dados_enciclopedia.lua (campo mapa: { x, y, z, raio,
-- nome }, gerado por tools/assets/gerar_enciclopedia.py no mmo-jjk a partir dos pontos gravados no datapack). So um recurso fica
-- marcado por vez; a marca some ao trocar, ao tirar ou ao sair do jogo. O ponto no meio de cada circulo leva andando ate la.
-- Imagens: data/images/guia/area_recurso e ponto_recurso (tools/assets/gerar_icones_guia.py no mmo-jjk).
local AREA, PONTO = '/images/guia/area_recurso', '/images/guia/ponto_recurso'

local marcado = nil -- { id, nome, circulos }
local mapasMarcas = {} -- [minimapa] = { widgets }

local function filtrarAndarMarcas(minimap)
    local cam = minimap:getCameraPosition()
    for _, w in ipairs(mapasMarcas[minimap] or {}) do
        if not w:isDestroyed() then
            w:setVisible(cam ~= nil and cam.z == w.andar)
        end
    end
end

local function limparMapaMarcas(minimap)
    for _, w in ipairs(mapasMarcas[minimap] or {}) do
        if not w:isDestroyed() then
            w:destroy()
        end
    end
    mapasMarcas[minimap] = {}
end

local function desenharMarcas(minimap)
    if minimap:isDestroyed() then
        mapasMarcas[minimap] = nil
        return
    end
    limparMapaMarcas(minimap)
    if not marcado then
        return
    end
    for _, c in ipairs(marcado.circulos) do
        local x, y, z, r = c[1], c[2], c[3], c[4]
        local dica = string.format('%s\n%s\n(clique no ponto para ir andando)', marcado.nome, tostring(c[5] or ''))
        local area = g_ui.createWidget('UIWidget')
        area:setPhantom(true)
        area:setFocusable(false)
        area:setImageSource(AREA)
        area:setImageSmooth(true)
        area.andar = z
        minimap:insertChild(1, area)
        local de, ate = { x = x - r, y = y - r, z = z }, { x = x + r + 1, y = y + r + 1, z = z }
        minimap:anchorPosition(area, AnchorLeft, de, AnchorHorizontalCenter)
        minimap:anchorPosition(area, AnchorTop, de, AnchorVerticalCenter)
        minimap:anchorPosition(area, AnchorRight, ate, AnchorHorizontalCenter)
        minimap:anchorPosition(area, AnchorBottom, ate, AnchorVerticalCenter)
        table.insert(mapasMarcas[minimap], area)
        local ponto = g_ui.createWidget('UIWidget')
        ponto:setSize({ width = 16, height = 16 })
        ponto:setImageSource(PONTO)
        ponto:setTooltip(dica)
        ponto.andar = z
        ponto.pos = { x = x, y = y, z = z }
        minimap:addChild(ponto)
        IrAndando.prepararClique(ponto)
        ponto.onMouseRelease = function(widget, mousePos, b)
            if IrAndando.cliqueValido(widget, mousePos, b) then
                IrAndando.ir(widget.pos)
            end
            return b == MouseLeftButton
        end
        minimap:centerInPosition(ponto, ponto.pos)
        table.insert(mapasMarcas[minimap], ponto)
    end
    filtrarAndarMarcas(minimap)
end

local function desenharTodasMarcas()
    for minimap in pairs(mapasMarcas) do
        desenharMarcas(minimap)
    end
end

-- Chamada pelo game_minimap e pela Enciclopedia quando o mapa deles existe (como a camada do game_guiamissoes).
function camadaMarcas(minimap)
    if not minimap then
        return
    end
    if not mapasMarcas[minimap] then
        mapasMarcas[minimap] = {}
        minimap:setClipping(true)
        local original = minimap.onCameraPositionChange
        minimap.onCameraPositionChange = function(self, ...)
            if original then
                original(self, ...)
            end
            filtrarAndarMarcas(self)
        end
    end
    desenharMarcas(minimap)
end

-- Marca no mapa onde se consegue o item. circulos: { { x, y, z, raio, nome do ponto ou do bicho }, ... }. Devolve o circulo mais
-- perto do personagem (no andar dele, se houver), para a Enciclopedia abrir o mapa ali.
function marcarRecurso(id, nome, circulos)
    if type(circulos) ~= 'table' or #circulos == 0 then
        return nil
    end
    marcado = { id = id, nome = nome, circulos = circulos }
    desenharTodasMarcas()
    local p = g_game.getLocalPlayer()
    local pos = p and p:getPosition()
    local melhor, dist = circulos[1], nil
    for _, c in ipairs(circulos) do
        if pos then
            local d = math.sqrt((c[1] - pos.x) ^ 2 + (c[2] - pos.y) ^ 2) + (c[3] == pos.z and 0 or 10000)
            if not dist or d < dist then
                melhor, dist = c, d
            end
        end
    end
    return { x = melhor[1], y = melhor[2], z = melhor[3] }
end

function limparMarcas()
    marcado = nil
    desenharTodasMarcas()
end

-- id do item marcado agora (nil sem marca).
function recursoMarcado()
    return marcado and marcado.id or nil
end

function iniciarOndeColetar()
    connect(g_game, { onGameEnd = limparMarcas })
end

function terminarOndeColetar()
    disconnect(g_game, { onGameEnd = limparMarcas })
    marcado = nil
    for minimap in pairs(mapasMarcas) do
        limparMapaMarcas(minimap)
    end
    mapasMarcas = {}
end
