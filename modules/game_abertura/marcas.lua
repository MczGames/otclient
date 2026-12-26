-- As marcas de cada jogador no mapa e as lunetas do turno (Ilha Inicial nova; docs/fusiontsu/proposta-ilha-nova.md). O servidor manda, pelo
-- opcode 146 (lib/core/ilha_nova.lua):
--   { acao = "marcas", pecas = { { x, y, z, item, sai }, ... } }   a lista inteira, no lugar da anterior; vazia desfaz tudo
--   { acao = "luneta", vista = "escuro", ms = 6000 }              a imagem redonda imagens/luneta_<vista>.png por cima do mapa
-- Cada peca troca o item `sai` do tile por `item`, no mesmo lugar da pilha, so na tela deste jogador; sem `sai`, a peca so entra. Quando
-- o servidor descreve o tile de novo, ele volta como era: a vigia confere a cada segundo e a cada passo.
local pecas = {}
local vigiaMarcas, passoMarcado
local luneta, lunetaFim

local function achar(tile, id)
    for _, it in ipairs(tile:getItems()) do
        if it:getId() == id then
            return it
        end
    end
end

-- de sai para entra (nil: so tira ou so poe)
local function trocar(p, sai, entra)
    local tile = g_map.getTile({ x = p.x, y = p.y, z = p.z })
    if not tile or entra and achar(tile, entra) then
        return
    end
    local velho, onde = sai and achar(tile, sai), -1
    if sai and not velho then
        return
    elseif velho then
        onde = velho:getStackPos()
        g_map.removeThing(velho)
    end
    if entra then
        g_map.addThing(Item.create(entra), { x = p.x, y = p.y, z = p.z }, onde)
    end
end

local function conferirMarcas()
    passoMarcado = nil
    if g_game.isOnline() then
        for _, p in ipairs(pecas) do
            trocar(p, p.sai, p.item)
        end
    end
end

function aoAndarNasMarcas()
    if #pecas > 0 and not passoMarcado then
        passoMarcado = scheduleEvent(conferirMarcas, 30)
    end
end

function mostrarMarcas(d)
    for _, p in ipairs(pecas) do
        trocar(p, p.item, p.sai)
    end
    pecas = type(d.pecas) == 'table' and d.pecas or {}
    if #pecas > 0 and not vigiaMarcas then
        vigiaMarcas = cycleEvent(conferirMarcas, 1000)
    elseif #pecas == 0 and vigiaMarcas then
        removeEvent(vigiaMarcas)
        vigiaMarcas = nil
    end
    conferirMarcas()
end

function fecharLuneta()
    if lunetaFim then
        removeEvent(lunetaFim)
        lunetaFim = nil
    end
    if luneta then
        luneta:destroy()
        luneta = nil
    end
end

function olharLuneta(d)
    local vista = tostring(d.vista or ''):match('^[%w_]+$')
    local arquivo = vista and '/modules/game_abertura/imagens/luneta_' .. vista
    if not arquivo or not g_resources.fileExists(arquivo .. '.png') then
        return
    end
    fecharLuneta()
    luneta = g_ui.createWidget('AberturaLuneta', g_ui.getRootWidget())
    luneta:setImageSource(arquivo)
    luneta.onClick = fecharLuneta
    g_effects.fadeIn(luneta, 300)
    lunetaFim = scheduleEvent(function()
        lunetaFim = nil
        if luneta then
            g_effects.fadeOut(luneta, 300)
            lunetaFim = scheduleEvent(fecharLuneta, 320)
        end
    end, math.max(1000, tonumber(d.ms) or 6000))
end

function limparMarcas()
    fecharLuneta()
    for _, e in ipairs({ vigiaMarcas or false, passoMarcado or false }) do
        if e then
            removeEvent(e)
        end
    end
    vigiaMarcas, passoMarcado, pecas = nil, nil, {}
end
