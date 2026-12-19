-- Abertura jogavel da Ilha Inicial (docs/fusiontsu/proposta-abertura-ilha.md do mmo-jjk). O servidor manda cada efeito pelo opcode
-- estendido 146 v1 (docs/protocolo.md) e conta a historia; aqui so se mostra e toca. A escuridao do mapa e a luz do mundo, que o
-- servidor manda so para o jogador (pacote 0x82): aqui so se garante que a opcao de luz minima nao a desfaz enquanto a cena dura.
local OPCODE = 146
local CANAIS = { fundo = SoundChannels.Ambient, efeito = SoundChannels.Effect, musica = SoundChannels.Music }
local cortina, titulo = nil, nil
local eventos, ativa = {}, false

local function depois(ms, f)
    eventos[#eventos + 1] = scheduleEvent(f, ms)
end

local function cancelar()
    for _, e in ipairs(eventos) do
        removeEvent(e)
    end
    eventos = {}
end

local function mapa()
    return modules.game_interface and modules.game_interface.getMapPanel()
end

-- ---------------------------------------------------------------- luz
local function opcao(nome)
    return modules.client_options and modules.client_options.getOption(nome)
end

local function prenderLuz()
    local m = mapa()
    if m then
        m:setMinimumAmbientLight(0)
        m:setDrawLights(true)
    end
end

local function soltarLuz()
    local m = mapa()
    if m then
        local minima = tonumber(opcao('ambientLight')) or 0
        m:setMinimumAmbientLight(minima / 100)
        m:setDrawLights(opcao('enableLights') ~= false and minima < 100)
    end
end

-- ---------------------------------------------------------------- som
local function canal(nome)
    return g_sounds and g_sounds.getChannel(CANAIS[nome] or CANAIS.efeito)
end

local function tocar(d)
    local c = canal(d.canal)
    local arquivo = '/modules/game_abertura/sons/' .. tostring(d.id):gsub('[^%w_]', '') .. '.ogg'
    if not c or not g_resources.fileExists(arquivo) then
        return -- sem o arquivo a cena segue muda
    end
    local fonte = c:play(arquivo, (d.ms or 0) / 1000, d.volume or 1)
    if fonte and d.repetir then
        fonte:setLooping(true)
    end
end

local function calar(ms)
    for nome in pairs(CANAIS) do
        local c = canal(nome)
        if c then
            c:stop((ms or 0) / 1000)
        end
    end
end

-- ---------------------------------------------------------------- cortina e titulo
local function abrirCortina(ms)
    if cortina:isVisible() then
        cortina:setPhantom(true)
        g_effects.fadeOut(cortina, ms)
        depois(ms + 60, function() cortina:hide() end)
    end
end

-- As linhas do comeco, uma de cada vez, no preto. Quem manda abrir a cortina e o fim da ultima.
local function mostrarLinhas(d)
    local linha, cada = cortina:getChildById('linha'), d.ms or 3200
    cortina:setOpacity(1)
    cortina:show()
    cortina:raise()
    cortina:setPhantom(false) -- no preto o clique nao passa para o mapa
    linha:setText('')
    for i, texto in ipairs(d.linhas or {}) do
        depois((i - 1) * cada, function()
            linha:setText(texto)
            linha:setOpacity(0)
            g_effects.fadeIn(linha, 500)
        end)
        depois(i * cada - 450, function() g_effects.fadeOut(linha, 400) end)
    end
    depois(#(d.linhas or {}) * cada, function() abrirCortina(1200) end)
end

local function mostrarTitulo(d)
    titulo:getChildById('nome'):setText(d.nome or '')
    titulo:getChildById('legenda'):setText(d.legenda or '')
    titulo:setOpacity(0)
    titulo:show()
    titulo:raise()
    g_effects.fadeIn(titulo, 900)
    local dura = d.ms or 5000
    depois(dura, function() g_effects.fadeOut(titulo, 900) end)
    depois(dura + 960, function() titulo:hide() end)
end

-- ---------------------------------------------------------------- servidor
local function encerrar(ms)
    cancelar()
    g_effects.cancelFade(cortina)
    g_effects.cancelFade(titulo)
    cortina:hide()
    titulo:hide()
    if ativa then
        ativa = false
        calar(ms)
        soltarLuz()
    end
end

local ACOES = {
    comecar = function()
        encerrar(0)
        ativa = true
        prenderLuz()
    end,
    linhas = mostrarLinhas,
    titulo = mostrarTitulo,
    som = tocar,
    silencio = function(d) calar(d.ms) end,
    fim = function(d) encerrar(d.ms or 2000) end,
}

local function aoReceber(protocolo, opcode, d)
    if type(d) == 'table' and ACOES[d.acao] then
        ACOES[d.acao](d)
    end
end

local function aoSair()
    encerrar(0)
end

function init()
    g_ui.importStyle('abertura')
    local raiz = g_ui.getRootWidget() -- por cima de tudo, inclusive do menu do alto e das janelas
    cortina = g_ui.createWidget('AberturaCortina', raiz)
    cortina:fill('parent')
    titulo = g_ui.createWidget('AberturaTitulo', raiz)
    titulo:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    titulo:addAnchor(AnchorRight, 'parent', AnchorRight)
    titulo:addAnchor(AnchorTop, 'parent', AnchorTop)
    titulo:setMarginTop(120)
    titulo:setHeight(120)
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    encerrar(0)
    cortina:destroy()
    titulo:destroy()
    cortina, titulo = nil, nil
end
