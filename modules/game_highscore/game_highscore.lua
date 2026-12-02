-- Ranking de Fusion Legacy (refeito em 02/12/2026 no tema do jogo; pedido do Robson: "refazer completamente essa janela se
-- adequando ao nosso game"). Usa o pacote de highscores do motor: o servidor manda as categorias (experiencia e pericias) e as
-- classes, e esta janela mostra so o que o jogo tem, em portugues. Sem os filtros de mundo, tipo de mundo e BattlEye do Tibia: o
-- jogo tem um mundo so.

local highscoreButton = nil
local paginaAtual, totalPaginas = 0, 0
local mundo = ''
local preenchido = false

-- Categorias do motor que o jogo nao usa (Luta e Pesca). As outras aparecem com o nome traduzido (data/locales/pt.lua).
local CATEGORIAS_FORA = { [1] = true, [7] = true }
local NOME_CATEGORIA = { [0] = 'Nível' }
local POR_PAGINA = 20

highscoreController = Controller:new()
highscoreController:setUI('game_highscore')

local function ui()
    return highscoreController.ui
end

-- O servidor manda o nome interno da classe (sem acento).
local NOMES_CLASSE = { guerreiro = 'Guerreiro', feiticeiro = 'Feiticeiro', arqueiro = 'Arqueiro', guardiao = 'Guardião' }

local function nomeDaClasse(id, classes)
    for _, c in ipairs(classes or {}) do
        if c[1] == id then
            local nome = NOMES_CLASSE[c[2]:lower()] or tr(c[2])
            return nome:sub(1, 1):upper() .. nome:sub(2)
        end
    end
    return '-'
end

-- 2058474 -> 2.058.474
local function milhar(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', ''))
end

local classesDoServidor = {}

local function atualizado(ts)
    local segundos = math.max(0, os.difftime(os.time(), ts or os.time()))
    if segundos >= 3600 then
        return tr('Atualizado há %d h', math.floor(segundos / 3600))
    elseif segundos >= 60 then
        return tr('Atualizado há %d min', math.floor(segundos / 60))
    end
    return tr('Atualizado agora')
end

local function botoesDaPagina(ligar)
    local janela = ui()
    local rodape = janela:getChildById('rodape')
    for _, id in ipairs({ 'primeira', 'anterior', 'proxima', 'ultima' }) do
        rodape:getChildById(id):setEnabled(false)
    end
    janela:getChildById('minha'):setEnabled(ligar)
    if ligar then
        rodape:getChildById('primeira'):setEnabled(paginaAtual > 1)
        rodape:getChildById('anterior'):setEnabled(paginaAtual > 1)
        rodape:getChildById('proxima'):setEnabled(paginaAtual < totalPaginas)
        rodape:getChildById('ultima'):setEnabled(paginaAtual < totalPaginas)
    end
end

local function categoriaEscolhida()
    local o = ui():getChildById('categoria'):getCurrentOption()
    return o and o.data or 0
end

local function classeEscolhida()
    local o = ui():getChildById('classe'):getCurrentOption()
    return o and o.data or 0xFFFFFFFF
end

local function pedir(pagina, minhaPosicao)
    botoesDaPagina(false)
    ui():getChildById('vazio'):setText(tr('Carregando...'))
    g_game.requestHighscore(minhaPosicao and 1 or 0, categoriaEscolhida(), classeEscolhida(), mundo, 1, 1, pagina, POR_PAGINA)
end

local function preencherFiltros(categorias, classes)
    if preenchido then
        return
    end
    preenchido = true
    local combo = ui():getChildById('categoria')
    for _, c in ipairs(categorias) do
        if not CATEGORIAS_FORA[c[1]] then
            combo:addOption(NOME_CATEGORIA[c[1]] or tr(c[2]), c[1])
        end
    end
    combo.onOptionChange = function()
        pedir(1, false)
    end
    local comboClasse = ui():getChildById('classe')
    comboClasse:addOption(tr('Todas'), 0xFFFFFFFF)
    for _, c in ipairs(classes) do
        if c[1] ~= 0 then -- "nenhuma": personagem sem classe
            comboClasse:addOption(nomeDaClasse(c[1], classes), c[1])
        end
    end
    comboClasse.onOptionChange = function()
        pedir(1, false)
    end
end

local function mostrarLista(lista, categoria)
    local janela = ui()
    local painel = janela:getChildById('lista')
    painel:destroyChildren()
    local meu = g_game.getLocalPlayer() and g_game.getLocalPlayer():getName():lower() or ''
    janela:getChildById('cabecalho'):getChildById('cPontos'):setText(categoria == 0 and tr('Experiência') or tr('Perícia'))
    for i, e in ipairs(lista) do
        local linha = g_ui.createWidget('RankingLinha', painel)
        linha:setBackgroundColor(i % 2 == 0 and '#ffffff0c' or '#00000030')
        linha:getChildById('posicao'):setText(tostring(e[1]) .. '.')
        linha:getChildById('nome'):setText(e[2])
        linha:getChildById('classe'):setText(nomeDaClasse(e[4], classesDoServidor))
        linha:getChildById('nivel'):setText(tostring(e[6]))
        linha:getChildById('pontos'):setText(milhar(e[8]))
        if e[2]:lower() == meu then
            linha:setBackgroundColor('#f2c14e30')
            for _, id in ipairs({ 'posicao', 'nome', 'classe', 'nivel', 'pontos' }) do
                linha:getChildById(id):setColor('#ffe9a0')
            end
        end
    end
    janela:getChildById('vazio'):setText(#lista == 0 and tr('Ninguém nesta lista ainda.') or '')
end

function onProcessHighscores(serverName, world, worldType, battlEye, vocations, categories, page, totalInPages, highscores, entriesTs)
    mundo = world ~= '' and world or ''
    classesDoServidor = table.copy(vocations)
    preencherFiltros(categories, vocations)
    paginaAtual, totalPaginas = page, math.max(1, totalInPages)
    local janela = ui()
    janela:getChildById('rodape'):getChildById('pagina'):setText(tr('Página %d de %d', paginaAtual, totalPaginas))
    janela:getChildById('rodape'):getChildById('atualizado'):setText(atualizado(entriesTs))
    mostrarLista(highscores, categoriaEscolhida())
    botoesDaPagina(true)
end

function highscoreController:onInit()
    ui():hide()
    highscoreController:registerEvents(g_game, {
        onProcessHighscores = onProcessHighscores
    })
end

function highscoreController:onTerminate()
    if highscoreButton then
        highscoreButton:destroy()
        highscoreButton = nil
    end
end

function highscoreController:onGameStart()
    if g_game.getClientVersion() < 1310 then
        return
    end
    highscoreButton = modules.client_topmenu.addRightGameToggleButton('highscore', tr('Ranking'), '/images/options/highscores', toggle,
        false)
    highscoreButton:setOn(false)
end

function highscoreController:onGameEnd()
    hide()
end

function hide()
    if not ui() then
        return
    end
    ui():hide()
    if highscoreButton then
        highscoreButton:setOn(false)
    end
end

function show()
    if not ui() then
        return
    end
    ui():show()
    ui():raise()
    ui():focus()
    if highscoreButton then
        highscoreButton:setOn(true)
    end
    pedir(1, false)
end

function toggle()
    if ui() and ui():isVisible() then
        return hide()
    end
    show()
end

function nextPage()
    pedir(math.min(totalPaginas, paginaAtual + 1), false)
end

function nextEndPage()
    pedir(totalPaginas, false)
end

function prevPage()
    pedir(math.max(1, paginaAtual - 1), false)
end

function prevEndPage()
    pedir(1, false)
end

function showOwnRank()
    pedir(1, true)
end
