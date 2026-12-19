-- Fusion Legacy: aviso de monstro forte pela cor do nome (decisao do Robson em 18/12/2026, docs/fusiontsu/plano-construcao-hunts.md
-- do mmo-jjk). O nivel do monstro vem no fim do nome (" Lv 14", posto pelo servidor: MonstrosNiveis.aplicar) e a cor sai da
-- diferenca entre ele e o nivel do jogador:
--   6 ou mais abaixo: cinza (facil, pouco XP) | de 5 abaixo a 2 acima: branco | 3 a 5 acima: amarelo | 6 ou mais acima: vermelho
-- Mestres e mini-mestres tem cor propria em qualquer nivel. O vermelho, os mestres e os mini-mestres ganham tambem um icone a
-- esquerda do nome, para quem nao distingue bem as cores. A lista de mestres e mini-mestres vem de /data/monstros_categorias.json
-- (gerada no mmo-jjk por tools/assets/gerar_marcas_monstros.py a partir das fichas). A barra de vida continua com a cor da vida:
-- o C++ separa a cor do nome (Creature::setNameColor).

local CINZA = '#9a9a9a'
local BRANCO = '#f0f0f0'
local AMARELO = '#ffd23c'
local VERMELHO = '#ff4b3c'
local ROXO = '#c27cff'
local DOURADO = '#ffc832'

local ABAIXO_FACIL = -6      -- diferenca (monstro - jogador) a partir da qual o nome fica cinza
local ACIMA_CUIDADO = 3      -- amarelo
local ACIMA_PERIGO = 6       -- vermelho com icone

local ICONES = '/images/game/monstros/'
local categorias = nil       -- nome em minusculas (sem o " Lv N") -> "mestre" | "mini_mestre"

local function carregar()
    categorias = {}
    local ok, dados = pcall(function()
        return json.decode(g_resources.readFileContents('/data/monstros_categorias.json'))
    end)
    if not ok or type(dados) ~= 'table' then
        return
    end
    for categoria, nomes in pairs(dados) do
        if type(nomes) == 'table' then
            for _, nome in ipairs(nomes) do
                categorias[nome:lower()] = categoria
            end
        end
    end
end

-- nome sem o nivel e o nivel (nil quando o nome nao tem " Lv N")
local function separar(nome)
    local base, nivel = nome:match('^(.-)%s+Lv%s+(%d+)$')
    if base then
        return base, tonumber(nivel)
    end
    return nome, nil
end

-- cor e icone do nome (cor nil = a cor da vida, como antes). Global do modulo para os testes.
function escolher(nome, nivelJogador)
    local base, nivel = separar(nome or '')
    local categoria = categorias[base:lower()]
    if categoria == 'mestre' then
        return DOURADO, ICONES .. 'mestre'
    elseif categoria == 'mini_mestre' then
        return ROXO, ICONES .. 'mini_mestre'
    elseif nivel and nivelJogador then
        local diferenca = nivel - nivelJogador
        if diferenca >= ACIMA_PERIGO then
            return VERMELHO, ICONES .. 'perigo'
        elseif diferenca >= ACIMA_CUIDADO then
            return AMARELO, ''
        elseif diferenca <= ABAIXO_FACIL then
            return CINZA, ''
        end
        return BRANCO, ''
    end
    return nil, ''
end

function aplicar(criatura, nivelJogador)
    local cor, icone = escolher(criatura:getName(), nivelJogador)
    if cor then
        criatura:setNameColor(cor)
    else
        criatura:clearNameColor()
    end
    criatura:setNameIconTexture(icone)
end

local function pintar(criatura)
    if not criatura or not criatura:isMonster() then
        return
    end
    local jogador = g_game.getLocalPlayer()
    aplicar(criatura, jogador and jogador:getLevel() or nil)
end

local function pintarTodos()
    local jogador = g_game.getLocalPlayer()
    local pos = jogador and jogador:getPosition()
    if not pos then -- ao entrar, o mapa ainda nao chegou: cada criatura e pintada quando aparece
        return
    end
    for _, criatura in ipairs(g_map.getSpectators(pos, true)) do
        pintar(criatura)
    end
end

local function aoMudarNivel()
    pintarTodos()
end

function init()
    carregar()
    connect(Creature, {
        onAppear = pintar,
        onChangeName = pintar
    })
    connect(LocalPlayer, {
        onLevelChange = aoMudarNivel
    })
    connect(g_game, {
        onGameStart = pintarTodos
    })
    if g_game.isOnline() then
        pintarTodos()
    end
end

function terminate()
    disconnect(Creature, {
        onAppear = pintar,
        onChangeName = pintar
    })
    disconnect(LocalPlayer, {
        onLevelChange = aoMudarNivel
    })
    disconnect(g_game, {
        onGameStart = pintarTodos
    })
end

-- para os testes (cli.sh): mostra o que o modulo decidiu para cada monstro na tela
function conferir()
    local saida = {}
    local jogador = g_game.getLocalPlayer()
    for _, criatura in ipairs(g_map.getSpectators(jogador:getPosition(), true)) do
        if criatura:isMonster() then
            local c = criatura:getNameColor()
            local cor = criatura:hasNameColor() and string.format('#%02x%02x%02x', c.r, c.g, c.b) or 'vida'
            saida[#saida + 1] = string.format('%s cor=%s', criatura:getName(), cor)
        end
    end
    return table.concat(saida, '\n')
end
