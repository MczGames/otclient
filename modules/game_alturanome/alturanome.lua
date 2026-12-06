-- Altura do nome e da barra de vida dos monstros grandes (05/12/2026, pedido do Adriano: "alguns monstros quando vira
-- para o lado esquerdo cobre o rosto").
--
-- O cliente poe o nome e a barra acima da criatura pela altura do desenho (Creature::getExactSize, no C++) e guarda essa
-- medida na primeira vez que a criatura e desenhada. Quando a imagem do monstro ainda esta carregando nesse momento, a
-- medida sai 64 (um tile) e fica guardada assim: nos monstros de 2 x 2 tiles (os do Gemini, looks 192 a 215) o nome e a
-- barra caem no meio da cabeca, em cima do rosto. Medido no cliente de teste: o Orc Retalhador e o Orc Vidente ficavam
-- com 64 em vez de 97 e 110.
--
-- Aqui, quando um monstro grande aparece (ou troca de outfit), a medida e conferida um pouco depois e, se ficou presa em
-- um tile, e refeita: trocar o outfit zera a medida guardada no cliente. A troca e feita e desfeita na mesma hora, sem
-- avisar os outros modulos (setOutfit com fireEvent = false), e se repete ate a imagem carregar.
--
-- O conserto de verdade e no C++ (nao guardar a medida antes de a imagem carregar). Depois que o otclient.exe tiver esse
-- conserto, este modulo nao faz mais nada (a medida ja vem certa) e pode sair.

local ESPERA = 250        -- ms ate conferir a medida depois que o monstro aparece
local TENTATIVAS = 12     -- quantas vezes tenta de novo enquanto a imagem carrega (12 x 250 ms = 3 s)

local grande = {}         -- look -> true se o desenho ocupa mais de 1 tile (ex.: 2 x 2)

local function eGrande(look)
    local v = grande[look]
    if v == nil then
        local tipo = g_things.getThingType(look, ThingCategoryCreature)
        local tam = tipo and tipo:getSize()
        v = tam ~= nil and ((tam.width or 1) > 1 or (tam.height or 1) > 1)
        grande[look] = v
    end
    return v
end

local function conferir(id, tentativa)
    local criatura = g_map.getCreatureById(id)
    if not criatura then
        return
    end
    local outfit = criatura:getOutfit()
    if not outfit or not outfit.type or outfit.type == 0 or not eGrande(outfit.type) then
        return
    end
    local tile = g_gameConfig.getSpriteSize()
    if criatura:getExactSize() > tile then
        return
    end
    -- medida presa em 1 tile: troca o outfit (so a cor da cabeca) e desfaz, o que zera a medida guardada, e mede de novo
    local outro = criatura:getOutfit()
    outro.head = ((outfit.head or 0) == 0) and 1 or 0
    criatura:setOutfit(outro, false)
    criatura:setOutfit(outfit, false)
    if criatura:getExactSize() <= tile and tentativa < TENTATIVAS then
        scheduleEvent(function()
            conferir(id, tentativa + 1)
        end, ESPERA)
    end
end

local function agendar(criatura)
    if not criatura or criatura:isLocalPlayer() then
        return
    end
    local id = criatura:getId()
    scheduleEvent(function()
        conferir(id, 1)
    end, ESPERA)
end

function init()
    connect(Creature, {
        onAppear = agendar,
        onOutfitChange = agendar
    })
    if g_game.isOnline() then
        local jogador = g_game.getLocalPlayer()
        if jogador then
            for _, criatura in ipairs(g_map.getSpectators(jogador:getPosition(), true)) do
                agendar(criatura)
            end
        end
    end
end

function terminate()
    disconnect(Creature, {
        onAppear = agendar,
        onOutfitChange = agendar
    })
end
