-- Fusion Helper: configuracao por personagem.
-- Ataque: 6 slots em fila, iguais aos espacos da barra de magias (pedido do Adriano em 12/12/2026). A ordem e a prioridade:
-- o Helper tenta o slot 1 primeiro. Cada slot faz uma coisa so: o Auto Attack, uma magia de ataque ou o Auto Speed (a magia
-- de velocidade da classe), ou fica vazio.
-- Cura: 4 slots na mesma ideia, com a magia de cura da classe ou uma pocao (de vida ou de mana) e a % de vida (ou de mana)
-- abaixo da qual ele age. A Cura vem antes do Ataque.
-- Ataque e Cura ligam e desligam separados (ataque, cura); o botao ON / OFF liga e desliga o Helper inteiro.
-- A tecla de ligar tambem fica gravada por personagem (tecla; '' = sem tecla): fusionhelper.lua a aplica ao entrar.
-- Fica no PC do jogador (g_settings, no 'fusionHelper'), como as pocoes escolhidas na barra de magias, e e gravada a cada
-- mudanca. Vai "achatada" (chave = valor) porque o g_settings devolve os valores como texto. As 3 predefinicoes de cada
-- personagem e as preferencias do painel ficam no mesmo no.

local NO = 'fusionHelper'
local VAZIO = '-' -- texto vazio (o g_settings nao guarda texto vazio com seguranca)
-- 3 = Ataque e Cura (12/12/2026); 2 = so o Ataque, 6 slots; 1 = 3 slots fixos e prioridade em numero (so no cliente de teste)
local VERSAO = 3

NUM_SLOTS = 6
NUM_CURAS = 4
NUM_PREDEFINICOES = 3

-- Limites dos numeros (os editores usam os mesmos).
LIMITES = {
    alcance = { 1, 8 },     -- sqm do Auto Attack (0 gravado = alcance da arma da classe, motor.lua)
    mana = { 0, 100 },      -- % minima de mana para usar a magia
    intervalo = { 0, 60 },  -- s entre dois usos da magia de ataque (a recarga dela sempre vale)
    criaturas = { 1, 8 },   -- minimo de monstros juntos (so magias de area)
    limiar = { 5, 95 },     -- a cura age com a vida (ou a mana, na pocao de mana) abaixo desta %
}

-- Quando o Auto Speed usa a magia de velocidade.
QUANDO = { 'sempre', 'andando' }

-- As pocoes da Cura: as mesmas da barra de magias (game_livromagias/barra.lua; servidor: lib/core/pocoes.lua).
POCOES = { 10040, 10042, 10041, 10043 }
TIPO_POCAO = { [10040] = 'vida', [10042] = 'vida', [10041] = 'mana', [10043] = 'mana' }
local POCOES_PADRAO = { vida = 10040, mana = 10041 } -- as do kit inicial
-- % padrao de cada cura ao escolher: a magia cura cedo, a pocao de vida e para o aperto.
LIMIAR_PADRAO = { magia = 70, vida = 45, mana = 30 }

function configSlotVazio()
    return { acao = '', magia = '', ativo = true, mana = 0, intervalo = 0, criaturas = 1, quando = 'sempre' }
end

function configCuraVazia()
    return { acao = '', magia = '', item = 0, limiar = LIMIAR_PADRAO.vida, mana = 0, ativo = true }
end

function configPadrao()
    local c = { alcance = 0, slots = {}, curas = {}, ataque = true, cura = true, tecla = '' }
    for i = 1, NUM_SLOTS do
        c.slots[i] = configSlotVazio()
    end
    c.slots[1].acao = 'auto'
    for i = 1, NUM_CURAS do
        c.curas[i] = configCuraVazia()
    end
    return c
end

-- O que a cura olha: 'vida' (magia de cura e pocao de vida) ou 'mana' (pocao de mana).
function configRecursoDaCura(s)
    if s.acao == 'pocao' and TIPO_POCAO[s.item] == 'mana' then
        return 'mana'
    end
    return 'vida'
end

local CAMPOS = { 'acao', 'magia', 'ativo', 'mana', 'intervalo', 'criaturas', 'quando' }
local CAMPOS_CURA = { 'acao', 'magia', 'item', 'limiar', 'mana', 'ativo' }

local function gravavel(v)
    if type(v) == 'boolean' then
        return v and 'true' or 'false'
    elseif v == '' then
        return VAZIO
    end
    return v
end

-- A tecla vai com o prefixo 'k:' (13/12/2026). Antes, a tecla vazia ia como VAZIO ('-'), e o cliente le '-' do config.otml
-- como o numero 0 (framework/stdext/cast.h: so '-' e digitos viram numero): o personagem sem tecla entrava com a tecla 0.
-- Com o prefixo, o texto nunca vira numero: 'k:' = sem tecla, 'k:0' = a tecla 0. O que foi gravado sem o prefixo vem das
-- versoes de teste de 12 e 13/12 (quase sempre o F10, que era o padrao): fica sem tecla, e o jogador escolhe de novo.
local function lerTecla(v)
    local t = type(v) == 'string' and v:match('^k:(.*)$') or nil
    return (t and #t <= 40) and t or ''
end

local function achatar(c)
    local f = { v = VERSAO, alcance = c.alcance, ataque = gravavel(c.ataque ~= false), cura = gravavel(c.cura ~= false),
        tecla = 'k:' .. (c.tecla or '') }
    for i, s in ipairs(c.slots) do
        for _, campo in ipairs(CAMPOS) do
            local v = gravavel(s[campo])
            if v ~= nil then
                f['s' .. i .. '_' .. campo] = v
            end
        end
    end
    for i, s in ipairs(c.curas) do
        for _, campo in ipairs(CAMPOS_CURA) do
            local v = gravavel(s[campo])
            if v ~= nil then
                f['c' .. i .. '_' .. campo] = v
            end
        end
    end
    return f
end

local function lerBool(v, padrao)
    if v == nil then
        return padrao
    end
    if type(v) == 'boolean' then
        return v
    end
    return tostring(v) == 'true'
end

local function lerNumero(v, padrao, limite)
    local n = tonumber(v)
    if not n then
        return padrao
    end
    n = math.floor(n + 0.5)
    if limite then
        n = math.max(limite[1], math.min(limite[2], n))
    end
    return n
end

local function lerId(v)
    v = v ~= nil and tostring(v) or ''
    return v:match('^[%a_][%w_]*$') and v or ''
end

local function lerAlcance(f, c)
    local alcance = tonumber(f.alcance)
    c.alcance = (alcance and alcance >= 1) and lerNumero(alcance, 0, LIMITES.alcance) or 0
end

local function lerSlot(f, p, s)
    s.ativo = lerBool(f[p .. 'ativo'], s.ativo)
    s.mana = lerNumero(f[p .. 'mana'], s.mana, LIMITES.mana)
    s.intervalo = lerNumero(f[p .. 'intervalo'], s.intervalo, LIMITES.intervalo)
    s.criaturas = lerNumero(f[p .. 'criaturas'], s.criaturas, LIMITES.criaturas)
end

-- Versao 1: o slot 1 era o Auto Attack e os slots 2 e 3 eram magias, cada um com a sua prioridade (1 a 3). Viram os primeiros
-- slots da fila, na ordem da prioridade.
local function deVersao1(f)
    local c = configPadrao()
    lerAlcance(f, c)
    local velhos = {}
    for i = 1, 3 do
        local p = 's' .. i .. '_'
        local s = configSlotVazio()
        if i == 1 then
            s.acao = 'auto'
        else
            s.magia = lerId(f[p .. 'magia'])
            s.acao = s.magia ~= '' and 'magia' or ''
        end
        lerSlot(f, p, s)
        velhos[#velhos + 1] = { s = s, prioridade = lerNumero(f[p .. 'prioridade'], i, { 1, 3 }), i = i }
    end
    table.sort(velhos, function(a, b)
        if a.prioridade ~= b.prioridade then
            return a.prioridade < b.prioridade
        end
        return a.i < b.i
    end)
    local n = 0
    for i = 1, NUM_SLOTS do
        c.slots[i] = configSlotVazio()
    end
    for _, v in ipairs(velhos) do
        if v.s.acao ~= '' then
            n = n + 1
            c.slots[n] = v.s
        end
    end
    return c
end

local function lerSlotsDeAtaque(f, c)
    lerAlcance(f, c)
    local autoVisto, magiasVistas = false, {}
    for i = 1, NUM_SLOTS do
        local p = 's' .. i .. '_'
        local s = configSlotVazio()
        local acao = tostring(f[p .. 'acao'] or '')
        if acao == 'auto' and not autoVisto then
            s.acao, autoVisto = 'auto', true
        elseif acao == 'magia' then
            s.magia = lerId(f[p .. 'magia'])
            if s.magia ~= '' and not magiasVistas[s.magia] then
                s.acao, magiasVistas[s.magia] = 'magia', true
            else
                s.magia = ''
            end
        end
        lerSlot(f, p, s)
        local quando = tostring(f[p .. 'quando'] or '')
        s.quando = (quando == 'andando') and 'andando' or 'sempre'
        c.slots[i] = s
    end
end

local function lerCuras(f, c)
    local vistas = {}
    for i = 1, NUM_CURAS do
        local p = 'c' .. i .. '_'
        local s = configCuraVazia()
        local acao = tostring(f[p .. 'acao'] or '')
        if acao == 'magia' then
            local id = lerId(f[p .. 'magia'])
            if id ~= '' and not vistas['m_' .. id] then
                s.acao, s.magia, vistas['m_' .. id] = 'magia', id, true
            end
        elseif acao == 'pocao' then
            local item = tonumber(f[p .. 'item'])
            if item and TIPO_POCAO[item] and not vistas['i_' .. item] then
                s.acao, s.item, vistas['i_' .. item] = 'pocao', item, true
            end
        end
        s.limiar = lerNumero(f[p .. 'limiar'], s.limiar, LIMITES.limiar)
        s.mana = lerNumero(f[p .. 'mana'], s.mana, LIMITES.mana)
        s.ativo = lerBool(f[p .. 'ativo'], s.ativo)
        c.curas[i] = s
    end
end

-- Devolve a configuracao e se a Cura ainda precisa receber o padrao da classe (versoes antigas nao tinham Cura).
local function montar(f)
    if type(f) ~= 'table' then
        return configPadrao(), true
    end
    local versao = tonumber(f.v)
    if versao == VERSAO then
        local c = configPadrao()
        lerSlotsDeAtaque(f, c)
        lerCuras(f, c)
        c.ataque = lerBool(f.ataque, true)
        c.cura = lerBool(f.cura, true)
        c.tecla = lerTecla(f.tecla)
        return c, false
    end
    if versao == 2 then
        local c = configPadrao()
        lerSlotsDeAtaque(f, c)
        return c, true
    end
    return deVersao1(f), true
end

-- Ao sair do jogo o nome do personagem pode ja ter ido embora: fica o ultimo que entrou.
local ultimaChave = nil
local function chavePersonagem()
    local jogador = g_game.getLocalPlayer()
    local nome = jogador and jogador:getName() or ''
    if nome == '' then
        return ultimaChave
    end
    ultimaChave = 'p_' .. (nome:gsub('[^%w]', '_'))
    return ultimaChave
end

local function lerNo()
    local no = g_settings.getNode(NO)
    return type(no) == 'table' and no or {}
end

-- Configuracao do personagem que esta jogando. nova = ainda nao havia nada gravado (as magias da barra entram no Ataque como
-- sugestao); curaNova = a Cura recebe o padrao da classe (fusionhelper.lua).
function configLer()
    local chave = chavePersonagem()
    local f = chave and lerNo()[chave] or nil
    if type(f) ~= 'table' then
        return configPadrao(), true, true
    end
    local c, curaNova = montar(f)
    return c, false, curaNova
end

function configGravar(c)
    local chave = chavePersonagem()
    if not chave or not c then
        return
    end
    local no = lerNo()
    no[chave] = achatar(c)
    g_settings.setNode(NO, no)
end

-- ------------------------------------------------------------------ Slots de ataque

-- O slot i passa a fazer 'auto' ou 'magia' (com o id), ou fica vazio (acao ''). O Auto Attack e cada magia ficam num slot so:
-- se ja estavam em outro, ele fica vazio. Devolve o slot que foi esvaziado assim (ou nil).
function configEscolher(c, i, acao, magia)
    local s = c.slots[i]
    if not s then
        return nil
    end
    local esvaziado = nil
    for j, outro in ipairs(c.slots) do
        if j ~= i and ((acao == 'auto' and outro.acao == 'auto')
                or (acao == 'magia' and outro.acao == 'magia' and outro.magia == magia)) then
            c.slots[j] = configSlotVazio()
            esvaziado = j
        end
    end
    local novo = configSlotVazio()
    novo.ativo = s.ativo
    if acao == 'auto' then
        novo.acao = 'auto'
    elseif acao == 'magia' and magia and magia ~= '' then
        novo.acao, novo.magia = 'magia', magia
        if s.acao == 'magia' then -- trocou uma magia por outra: os ajustes ficam
            novo.mana, novo.intervalo, novo.criaturas, novo.quando = s.mana, s.intervalo, s.criaturas, s.quando
        end
    end
    c.slots[i] = novo
    return esvaziado
end

-- Troca o slot i com o vizinho (d = -1 para a esquerda, +1 para a direita). Devolve o novo numero do slot, ou nil.
function configMover(c, i, d)
    local j = i + d
    if not c.slots[i] or not c.slots[j] then
        return nil
    end
    c.slots[i], c.slots[j] = c.slots[j], c.slots[i]
    return j
end

-- ------------------------------------------------------------------ Slots de cura

local function mesmaCura(a, acao, valor)
    return a.acao == acao and ((acao == 'magia' and a.magia == valor) or (acao == 'pocao' and a.item == valor))
end

-- O slot de cura i passa a usar a magia (acao 'magia', valor = id) ou a pocao (acao 'pocao', valor = id do item), ou fica
-- vazio (acao ''). Cada magia e cada pocao ficam num slot so. Devolve o slot que foi esvaziado assim (ou nil).
function configEscolherCura(c, i, acao, valor)
    local s = c.curas[i]
    if not s then
        return nil
    end
    local esvaziado = nil
    for j, outro in ipairs(c.curas) do
        if j ~= i and mesmaCura(outro, acao, valor) then
            c.curas[j] = configCuraVazia()
            esvaziado = j
        end
    end
    local novo = configCuraVazia()
    novo.ativo = s.ativo
    if acao == 'magia' and valor and valor ~= '' then
        novo.acao, novo.magia = 'magia', valor
    elseif acao == 'pocao' and TIPO_POCAO[valor] then
        novo.acao, novo.item = 'pocao', valor
    end
    if novo.acao ~= '' then
        if s.acao ~= '' and configRecursoDaCura(s) == configRecursoDaCura(novo) then
            novo.limiar = s.limiar -- trocou por outra do mesmo tipo: a % fica
            if s.acao == novo.acao then
                novo.mana = s.mana
            end
        elseif novo.acao == 'magia' then
            novo.limiar = LIMIAR_PADRAO.magia
        else
            novo.limiar = LIMIAR_PADRAO[TIPO_POCAO[novo.item]]
        end
    end
    c.curas[i] = novo
    return esvaziado
end

function configMoverCura(c, i, d)
    local j = i + d
    if not c.curas[i] or not c.curas[j] then
        return nil
    end
    c.curas[i], c.curas[j] = c.curas[j], c.curas[i]
    return j
end

-- Pocoes escolhidas na barra de magias (F1 e F2) para o padrao da Cura: a primeira de vida e a primeira de mana, ou as do kit.
function configPocoesDaBarra()
    local chave = chavePersonagem()
    local no = g_settings.getNode('barraPocoes')
    local salvas = (chave and type(no) == 'table' and type(no[chave]) == 'table') and no[chave] or {}
    local achadas = {}
    for i = 1, 2 do
        local id = tonumber(salvas['s' .. i])
        local tipo = id and TIPO_POCAO[id]
        if tipo and not achadas[tipo] then
            achadas[tipo] = id
        end
    end
    return achadas.vida or POCOES_PADRAO.vida, achadas.mana or POCOES_PADRAO.mana
end

-- ------------------------------------------------------------------ Predefinicoes e preferencias

local function chavePredefinicao(k)
    local chave = chavePersonagem()
    return chave and (chave .. '_pre' .. k) or nil
end

-- O painel pergunta varias vezes por segundo: as respostas ficam guardadas ate a proxima gravacao.
local lembrado = { quando = {}, pref = {} }

local function esquecerLembrado()
    lembrado = { quando = {}, pref = {} }
end

-- Quando a predefinicao k foi salva (texto), ou nil se esta vazia.
function configPredefinicao(k)
    local chave = chavePredefinicao(k)
    if not chave then
        return nil
    end
    local guardado = lembrado.quando[chave]
    if guardado == nil then
        local f = lerNo()[chave]
        if type(f) ~= 'table' then
            guardado = false
        else
            local quando = tostring(f.quando or '')
            guardado = quando ~= VAZIO and quando or ''
        end
        lembrado.quando[chave] = guardado
    end
    return guardado or nil
end

function configSalvarPredefinicao(c, k)
    local chave = chavePredefinicao(k)
    if not chave or not c then
        return false
    end
    local no = lerNo()
    local f = achatar(c)
    f.quando = os.date('%d/%m %H:%M')
    no[chave] = f
    g_settings.setNode(NO, no)
    esquecerLembrado()
    return true
end

-- A configuracao da predefinicao k (nil se esta vazia) e se a Cura dela ainda precisa do padrao da classe.
function configCarregarPredefinicao(k)
    local chave = chavePredefinicao(k)
    local f = chave and lerNo()[chave] or nil
    if type(f) ~= 'table' then
        return nil
    end
    return montar(f)
end

-- Preferencias do painel, as mesmas para todos os personagens do PC: 'minimizado' e 'aberto' (a gaveta volta aberta ao entrar).
function configPreferencia(nome)
    local guardado = lembrado.pref[nome]
    if guardado == nil then
        guardado = lerBool(lerNo()['ui_' .. nome], false)
        lembrado.pref[nome] = guardado
    end
    return guardado
end

function configGravarPreferencia(nome, valor)
    local no = lerNo()
    no['ui_' .. nome] = valor and 'true' or 'false'
    g_settings.setNode(NO, no)
    lembrado.pref[nome] = valor == true
end

-- Lugar do painel que o jogador arrastou (pedido do Adriano em 13/12/2026: "arrasta pra onde eu quiser"), o mesmo para todos
-- os personagens do PC: { x, y } de 0 a 1, em fracao do espaco livre da tela do jogo, como a barra de magias guarda o dela.
-- nil = em cima da barra de magias (o lugar padrao).
local function fracao(v)
    v = tonumber(v)
    return v and v == v and math.max(0, math.min(1, v)) or nil -- v == v tira o nan
end

function configLugarDoPainel()
    local guardado = lembrado.pref.lugar
    if guardado == nil then
        local no = lerNo()
        local x, y = fracao(no.ui_x), fracao(no.ui_y)
        guardado = (x and y) and { x = x, y = y } or false
        lembrado.pref.lugar = guardado
    end
    return guardado and { x = guardado.x, y = guardado.y } or nil
end

function configGravarLugarDoPainel(lugar)
    local x, y = lugar and fracao(lugar.x), lugar and fracao(lugar.y)
    local no = lerNo()
    no.ui_x = (x and y) and string.format('%.4f', x) or nil
    no.ui_y = (x and y) and string.format('%.4f', y) or nil
    g_settings.setNode(NO, no)
    lembrado.pref.lugar = (x and y) and { x = tonumber(no.ui_x), y = tonumber(no.ui_y) } or false
end
