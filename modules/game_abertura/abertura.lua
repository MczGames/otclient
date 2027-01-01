-- Abertura jogavel da Ilha Inicial (docs/fusiontsu/proposta-abertura-ilha.md do mmo-jjk). O servidor manda cada efeito pelo opcode
-- estendido 146 v1 (docs/protocolo.md) e conta a historia; aqui so se mostra e toca. A escuridao do mapa e a luz do mundo, que o
-- servidor manda so para o jogador (pacote 0x82): aqui so se garante que a opcao de luz minima nao a desfaz enquanto a cena dura.
local OPCODE = 146
local CANAIS = { fundo = SoundChannels.Ambient, efeito = SoundChannels.Effect, musica = SoundChannels.Music }
local cortina, titulo, dica, legenda, escolha = nil, nil, nil, nil, nil
local eventos, ativa = {}, false
local escondidos, vigia = {}, nil
local LIGOU = 'aberturaSomLigado' -- o som so e ligado sozinho uma vez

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
-- O jogo comeca mudo (volume geral em 1). Na primeira abertura o som liga em 25% com aviso (decisao do Robson em 19/12/2026); se o
-- jogador desligar depois, fica desligado.
local function ligarSom(aviso)
    local opcoes = modules.client_options
    if not opcoes or g_settings.getBoolean(LIGOU, false) then
        return
    end
    g_settings.set(LIGOU, true)
    if (tonumber(opcoes.getOption('soundMaster')) or 1) <= 1 then
        opcoes.setOption('soundMaster', 25)
        if aviso and modules.game_textmessage then
            modules.game_textmessage.displayStatusMessage(aviso)
        end
    end
end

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

-- ---------------------------------------------------------------- a tela limpa: sem guia de missoes e sem minimapa
local function aEsconder()
    local lista, mini = {}, modules.game_minimap and modules.game_minimap.getMiniMapUi and modules.game_minimap.getMiniMapUi()
    local borda = mini and mini:getParent()
    if borda and borda:getId() == 'minimapBorder' then
        lista[1] = borda:getParent()
    end
    for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
        if w:getStyleName() == 'GuiaPainel' then
            lista[#lista + 1] = w
        end
    end
    return lista
end

local function esconder()
    for _, w in ipairs(aEsconder()) do -- de novo a cada meio segundo: o guia reaparece quando uma missao anda
        if w:isVisible() then
            escondidos[w] = true
            w:hide()
        end
    end
end

local function mostrarTudo()
    if vigia then
        removeEvent(vigia)
        vigia = nil
    end
    for w in pairs(escondidos) do
        if not w:isDestroyed() then
            w:show()
        end
    end
    escondidos = {}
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

-- png de imagens/ com o tamanho dele, ou escondido sem imagem; devolve se mostrou
local function porImagem(w, nome)
    local caminho = nome and nome:match('^[%w_]+$') and '/modules/game_abertura/imagens/' .. nome
    local tem = caminho and g_resources.fileExists(caminho .. '.png') or false
    if tem then
        w:setImageSource(caminho)
    end
    w:setVisible(tem)
    return tem
end

-- O alto da tela, de cima para baixo: o cartao de nivel e habilidade (game_notifications, ate 105 px), a dica da cena ou o quadro
-- "Missao concluida" (game_guiamissoes), e o titulo do ato embaixo do que estiver aberto. Um nao cobre o outro.
local ABAIXO_DO_CARTAO = 112

local function mostrarTitulo(d)
    local pintado = porImagem(titulo:getChildById('imagem'), d.imagem)
    titulo:setMarginTop(pintado and 70 or math.max(ABAIXO_DO_CARTAO, modules.game_guiamissoes.fimDoQuadro() + 6))
    titulo:getChildById('nome'):setVisible(not pintado)
    titulo:getChildById('legenda'):setVisible(not pintado)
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

-- A tela escurece em ms e volta sozinha logo depois: no preto o servidor troca o jogador de lugar.
local function cortar(d)
    local ms = d.ms or 350
    cortina:getChildById('linha'):setText('')
    cortina:setPhantom(true)
    cortina:setOpacity(0)
    cortina:show()
    cortina:raise()
    g_effects.fadeIn(cortina, ms)
    depois(ms + 450, function() abrirCortina(500) end)
end

-- ---------------------------------------------------------------- dica, legenda e escolha
local function mostrarDica(d)
    local texto = d.texto or ''
    dica:setVisible(#texto > 0)
    dica:getChildById('texto'):setText(texto)
    dica:raise()
end

-- Sem a interface embaixo (navio.lua), a faixa desce para nao cobrir a cena.
function legendaNoPlano(sim)
    if legenda then
        legenda:setMarginBottom(sim and 24 or 190)
    end
end

local function mostrarLegenda(d)
    porImagem(legenda:getChildById('imagem'), d.imagem)
    legenda:getChildById('nome'):setText(d.nome or '')
    local texto = legenda:getChildById('texto')
    texto:setText(d.texto or '')
    -- a faixa cresce para cima com a fala: em altura fixa a terceira linha saia cortada
    legenda:getChildById('faixa'):setHeight(math.max(64, texto:getTextSize().height + 34))
    legenda:show()
    legenda:raise()
    removeEvent(legenda.some)
    legenda.some = scheduleEvent(function() legenda:hide() end, d.ms or 4500)
end

local function responder(n)
    escolha:hide()
    local protocolo = g_game.getProtocolGame()
    if protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 escolher ' .. n)
    end
end

local function mostrarEscolha(d)
    escolha:getChildById('texto'):setText(d.texto or '')
    for i = 1, 2 do
        local b = escolha:getChildById('opcao' .. i)
        b:setText(d.opcoes and d.opcoes[i] or '')
        b.onClick = function() responder(i) end
    end
    local fim = g_clock.millis() + (d.ms or 10000)
    escolha:show()
    escolha:raise()
    local function contar()
        local resta = math.ceil((fim - g_clock.millis()) / 1000)
        if resta <= 0 then
            escolha:hide()
        elseif escolha:isVisible() then
            escolha:getChildById('tempo'):setText(tostring(resta))
            depois(250, contar)
        end
    end
    contar()
end

-- ---------------------------------------------------------------- servidor
-- A seta nos pes do jogador e do guia de missoes: na cena, ela aponta o que o servidor manda (31/12/2026).
local function rumar(d)
    local guia = modules.game_guiamissoes
    if guia and guia.rumoDaCena then
        guia.rumoDaCena(d)
    end
end

local function encerrar(ms)
    cancelar()
    g_effects.cancelFade(cortina)
    g_effects.cancelFade(titulo)
    for _, w in ipairs({ cortina, titulo, dica, legenda, escolha }) do
        w:hide()
    end
    removeEvent(legenda.some)
    mostrarTudo()
    tirarNavio()
    tirarMarca()
    rumar(nil)
    if ativa then
        ativa = false
        vistaDaCena(false)
        calar(ms)
        soltarLuz()
    end
end

-- Uma cena esta na tela (o aviso do auto ataque, game_fusionhelper, espera ela acabar).
function emCena()
    return ativa
end

local ACOES = {
    comecar = function(d)
        encerrar(0)
        ativa = true
        prenderLuz()
        vistaDaCena(true)
        criarMarca()
        if temNavio() then
            g_game.getProtocolGame():sendExtendedOpcode(OPCODE, '1 navio') -- sem as imagens o servidor corta a cena
        end
        ligarSom(d.som)
        esconder()
        vigia = cycleEvent(esconder, 500)
    end,
    linhas = mostrarLinhas,
    titulo = mostrarTitulo,
    dica = mostrarDica,
    legenda = mostrarLegenda,
    escolha = mostrarEscolha,
    som = tocar,
    corte = cortar,
    navio = mostrarNavio,
    marca = mostrarMarca,
    encher = encherMarca,
    rumo = rumar,
    silencio = function(d) calar(d.ms) end,
    fim = function(d) encerrar(d.ms or 2000) end,
    farol = function(d) acenderFarol(d) end, -- farol.lua: so para quem terminou a ilha
    farol_torre = function(d) erguerTorre(d) end, -- farol.lua: a torre do farol caido em estagios (bloco F)
    trocar = function(d) trocarItens(d) end, -- farol.lua: itens do mapa trocados so para este jogador (Ato II, o lampiao fraco)
    esconder = function(d) esconderNpcs(d) end, -- farol.lua: um Iven so para cada um (bloco F)
    marcas = function(d) mostrarMarcas(d) end, -- marcas.lua: o que so este jogador ve na ilha nova
    luneta = function(d) olharLuneta(d) end, -- marcas.lua: o farol visto de longe
}

local function aoReceber(protocolo, opcode, d)
    if type(d) == 'table' and ACOES[d.acao] then
        ACOES[d.acao](d)
    end
end

-- Quem caiu no meio da cena volta com o cliente sem saber dela: pede de novo.
local function aoEntrar()
    scheduleEvent(function()
        local protocolo = g_game.getProtocolGame()
        if g_game.isOnline() and protocolo then
            protocolo:sendExtendedOpcode(OPCODE, '1 pedir')
        end
    end, 2500)
end

local function aoSair()
    encerrar(0)
    apagarFarol()
    limparMarcas()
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
    titulo:setMarginTop(70)
    titulo:setHeight(190)
    dica = g_ui.createWidget('AberturaDica', raiz)
    dica:setMarginTop(g_platform.isMobile() and 70 or ABAIXO_DO_CARTAO)
    legenda = g_ui.createWidget('AberturaLegendaFala', raiz)
    escolha = g_ui.createWidget('AberturaEscolha', raiz)
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    connect(LocalPlayer, { onPositionChange = aoAndarNasMarcas })
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    disconnect(LocalPlayer, { onPositionChange = aoAndarNasMarcas })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    encerrar(0)
    apagarFarol()
    limparMarcas()
    destruirMarca()
    for _, w in ipairs({ cortina, titulo, dica, legenda, escolha }) do
        w:destroy()
    end
    cortina, titulo, dica, legenda, escolha = nil, nil, nil, nil, nil
end
