ThingsLoaderController = Controller:new()

local filename = nil
local loaded = false

-- Fusion Legacy: o atualizar.ps1 (e a subida) regrava data/things/<versao>/ com o cliente aberto. O cliente guarda o
-- appearances.dat na memoria, mas le as folhas de sprite do disco quando precisa: com a tabela velha e as folhas novas, um id
-- aponta para o desenho de outra coisa (losangos numerados, itens trocados). Guardamos a assinatura do que foi carregado
-- (assets.json.sha256 + catalog-content.json), avisamos no jogo quando ela muda no disco e recarregamos ao sair do jogo.
local versaoCarregada = nil
local assinaturaCarregada = nil
local avisoEvento = nil
local avisado = false
local VERIFICAR_MS = 5000

local function lerAssinatura(version)
    local pasta = string.format('/data/things/%d/', version)
    local partes = {}
    for _, arquivo in ipairs({ 'assets.json.sha256', 'catalog-content.json' }) do
        local ok, conteudo = pcall(g_resources.readFileContents, pasta .. arquivo)
        partes[#partes + 1] = ok and conteudo or ''
    end
    return table.concat(partes, '\n')
end

local function graficosMudaram()
    return versaoCarregada and assinaturaCarregada and lerAssinatura(versaoCarregada) ~= assinaturaCarregada
end

function setFileName(name)
    filename = name
end

function isLoaded()
    return loaded
end

local function tryLoadDatWithFallbacks(datPath)
    if g_things.loadDat(datPath) then
        return true
    end

    local featureFlags = {
        GameSpritesU32,
        GameEnhancedAnimations,
        GameIdleAnimations
    }

    local combinations = {
        { 1 }, { 2 }, { 3 },
        { 1, 2 }, { 1, 3 }, { 2, 3 },
        { 1, 2, 3 }
    }

    for _, combo in ipairs(combinations) do
        for _, idx in ipairs(combo) do
            g_game.enableFeature(featureFlags[idx])
        end

        if g_things.loadDat(datPath) then
            return true
        end
    end

    return false
end

local function load(version)
    local errorList = {}

    if version >= 1281 and not g_game.getFeature(GameLoadSprInsteadProtobuf) then
        local filePath = resolvepath(string.format('/data/things/%d/', version))
        if not g_things.loadAppearances(filePath) then
            errorList[#errorList + 1] = "Couldn't load assets"
        end
        if not g_things.loadStaticData(filePath) then
            errorList[#errorList + 1] = "Couldn't load staticdata"
        end
        if g_game.getFeature(GameProficiency) and not g_things.resolveProficienciesFile(filePath) then
            g_logger.warning(string.format(
                    "[game_things.load()] Couldn't load /data/things/%d/proficiencies-<hash>.json", version))
        end
    else
        local datPath, sprPath
        if filename then
            datPath = resolvepath('/data/things/' .. filename)
            sprPath = resolvepath('/data/things/' .. filename)
        else
            datPath = resolvepath('/data/things/' .. version .. '/Tibia')
            sprPath = resolvepath('/data/things/' .. version .. '/Tibia')
        end

        g_logger.setLevel(5)
        if not tryLoadDatWithFallbacks(datPath) then
            errorList[#errorList + 1] = tr('Unable to load dat file, please place a valid dat in \'%s.dat\'', datPath)
        end
        g_logger.setLevel(1)

        if not g_sprites.loadSpr(sprPath) then
            errorList[#errorList + 1] = tr('Unable to load spr file, please place a valid spr in \'%s.spr\'', sprPath)
        end
        if g_game.getFeature(GameLoadSprInsteadProtobuf) and version >= 1281 then
            local staticPath = resolvepath(string.format('/data/things/%d/appearances', version))
            if not g_things.loadAppearances(staticPath) then
                g_logger.warning(string.format(
                    "[game_things.load()] Couldn't load /data/things/%d/appearances.dat, possible packets error.", version))
            end
        end
    end

    loaded = #errorList == 0
    if loaded then
        versaoCarregada, assinaturaCarregada, avisado = version, lerAssinatura(version), false
        -- loading client files was successful, try to load sounds now
        -- sound files are optional, this means that failing to load them
        -- will not block logging into game
        if g_sounds then
            g_sounds.loadClientFiles(resolvepath(string.format('/data/sounds/%d/', version)))
        end
        return
    end

    local messageBox = displayErrorBox(tr('Error'), table.concat(errorList, "\n"))
    addEvent(function()
        messageBox:raise()
        messageBox:focus()
    end)

    g_game.setClientVersion(0)
    g_game.setProtocolVersion(0)
end

local function pararVerificacao()
    if avisoEvento then
        removeEvent(avisoEvento)
        avisoEvento = nil
    end
end

-- Durante o jogo: avisa uma vez que os graficos mudaram no disco (o cliente so pode recarrega-los fora do jogo).
local function verificar()
    avisoEvento = nil
    if not g_game.isOnline() then
        return
    end
    if not avisado and graficosMudaram() then
        avisado = true
        local texto = tr('Os gráficos do jogo foram atualizados enquanto você jogava. Saia e entre de novo para carregá-los: até lá, alguns desenhos podem aparecer trocados.')
        if modules.game_textmessage then
            modules.game_textmessage.displayGameMessage(texto)
        end
        local caixa = displayInfoBox(tr('Gráficos atualizados'), texto)
        addEvent(function()
            if caixa then
                caixa:raise()
            end
        end)
    end
    avisoEvento = scheduleEvent(verificar, VERIFICAR_MS)
end

local function aoEntrar()
    pararVerificacao()
    avisoEvento = scheduleEvent(verificar, VERIFICAR_MS)
end

-- Ao sair do jogo, recarrega a tabela e as folhas se elas mudaram no disco: a proxima entrada ja usa os graficos novos.
local function aoSair()
    pararVerificacao()
    if graficosMudaram() then
        g_logger.info('[game_things] graficos mudaram no disco: recarregando ' .. versaoCarregada)
        load(versaoCarregada)
    end
end

function ThingsLoaderController:onInit()
    self:registerEvents(g_game, {
        onClientVersionChange = load,
        onGameStart = aoEntrar,
        onGameEnd = aoSair
    })
end

function ThingsLoaderController:onTerminate()
    pararVerificacao()
end
