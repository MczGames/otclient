-- Fusion Legacy: o equipamento aparece no corpo (piloto de 09/12/2026).
-- O jogador veste um corpo base em roupa de baixo (outfits 251 e 252) e cada peca equipada e uma CAMADA: um outfit proprio que o
-- Paperdoll do cliente desenha por cima do corpo, na mesma direcao e no mesmo quadro do andar (as camadas tem a mesma estrutura
-- do corpo: 1 quadro parado e 4 de andar). Quem decide as camadas de cada jogador e o servidor (lib/core/paperdoll.lua do
-- datapack, opcode estendido 142 v1, docs/protocolo.md do mmo-jjk):
--   servidor -> cliente: {"v":1,"c":{"<id da criatura>":[camadas]},"t":{"<id da criatura>":[tiers]},"a":{"<id>":[efeitos]}}
--   (lista vazia = tirar todas; "t" e o tier do item de cada camada, na mesma ordem: a camada ganha a cor do tier; na camada de
--   um cosmetico vem a tinta dele, "c:<cor>:<ganho>:<soma>:<reflexo>:<passadas>"; "a" sao as auras cosmeticas, efeitos em laco)
-- Cosmeticos (09/12/2026, docs/cosmeticos.md do mmo-jjk): skins sem atributo, escolhidas na janela Personalizar personagem
-- (modulo game_cosmeticos); o servidor ja manda a camada do cosmetico no lugar da peca do slot.
--   cliente -> servidor: "1 <id>,<id>" pede as camadas de quem acabou de aparecer na tela
local OPCODE = 142
local VERSAO = 1
local JUNTAR_MS = 150 -- quem aparece nesse intervalo vai num pedido so

-- camada (= looktype da peca) -> configuracao do PaperdollManager. A prioridade e a ordem de desenho do PixelLab
-- (draw_order do ZIP de camadas): pernas, botas, peito, arma, escudo/livro, cabeca (a menor e desenhada primeiro).
-- No corpo so aparecem os seis slots (capacete, armadura, calcas, botas, arma e escudo); qual camada cada jogador veste
-- vem do servidor (Paperdoll.BASES no lib/core/paperdoll.lua do datapack). Camadas do paperdoll: outfits 253-255 e 400-499
-- (masculino 251: 253-255 e 400-419; feminino 252: 420-442) e, por serie, 1000-1954 (Paperdoll.SERIES).
local PERNAS, BOTAS, PEITO, ARMA, ESCUDO, CABECA = 1, 2, 3, 4, 5, 6
local CAMADAS = {
    [400] = { nome = 'Pernas de placas', priority = PERNAS },
    [404] = { nome = 'Calca de couro', priority = PERNAS },
    [408] = { nome = 'Calca de tecido', priority = PERNAS },
    [401] = { nome = 'Botas de placas', priority = BOTAS },
    [405] = { nome = 'Botas de couro', priority = BOTAS },
    [409] = { nome = 'Sapatos de tecido', priority = BOTAS },
    [254] = { nome = 'Peitoral de aco', priority = PEITO },
    [403] = { nome = 'Gibao de couro', priority = PEITO },
    [407] = { nome = 'Tunica de tecido', priority = PEITO },
    [255] = { nome = 'Espada', priority = ARMA },
    [414] = { nome = 'Montante', priority = ARMA },
    [415] = { nome = 'Lanca', priority = ARMA },
    [412] = { nome = 'Arco', priority = ARMA },
    [413] = { nome = 'Besta', priority = ARMA },
    [419] = { nome = 'Varinha', priority = ARMA },
    [416] = { nome = 'Cajado', priority = ARMA },
    [418] = { nome = 'Cetro', priority = ARMA },
    [417] = { nome = 'Baculo', priority = ARMA },
    [410] = { nome = 'Escudo de madeira', priority = ESCUDO },
    [411] = { nome = 'Livro', priority = ESCUDO },
    [253] = { nome = 'Elmo de aco', priority = CABECA },
    [402] = { nome = 'Capuz de couro', priority = CABECA },
    [406] = { nome = 'Capuz de tecido', priority = CABECA },
    -- camada por serie (16/12/2026): placas, espada e escudo do T2 no 251, o mesmo desenho nas quatro series do T2
    -- (Paperdoll.SERIES no lib/core/paperdoll.lua do datapack; ids de tools/assets/equipamentos_tiers/ids_camadas.json)
    [1250] = { nome = 'Pernas de placas T2 ruinas', priority = PERNAS },
    [1251] = { nome = 'Pernas de placas T2 jardim', priority = PERNAS },
    [1252] = { nome = 'Pernas de placas T2 centelha', priority = PERNAS },
    [1253] = { nome = 'Pernas de placas T2 vesper', priority = PERNAS },
    [1269] = { nome = 'Botas de placas T2 ruinas', priority = BOTAS },
    [1270] = { nome = 'Botas de placas T2 jardim', priority = BOTAS },
    [1271] = { nome = 'Botas de placas T2 centelha', priority = BOTAS },
    [1272] = { nome = 'Botas de placas T2 vesper', priority = BOTAS },
    [1231] = { nome = 'Peitoral de aco T2 ruinas', priority = PEITO },
    [1232] = { nome = 'Peitoral de aco T2 jardim', priority = PEITO },
    [1233] = { nome = 'Peitoral de aco T2 centelha', priority = PEITO },
    [1234] = { nome = 'Peitoral de aco T2 vesper', priority = PEITO },
    [1003] = { nome = 'Espada T2 ruinas', priority = ARMA },
    [1004] = { nome = 'Espada T2 jardim', priority = ARMA },
    [1005] = { nome = 'Espada T2 centelha', priority = ARMA },
    [1006] = { nome = 'Espada T2 vesper', priority = ARMA },
    [1174] = { nome = 'Escudo T2 ruinas', priority = ESCUDO },
    [1175] = { nome = 'Escudo T2 jardim', priority = ESCUDO },
    [1176] = { nome = 'Escudo T2 centelha', priority = ESCUDO },
    [1177] = { nome = 'Escudo T2 vesper', priority = ESCUDO },
    [1212] = { nome = 'Elmo de aco T2 ruinas', priority = CABECA },
    [1213] = { nome = 'Elmo de aco T2 jardim', priority = CABECA },
    [1214] = { nome = 'Elmo de aco T2 centelha', priority = CABECA },
    [1215] = { nome = 'Elmo de aco T2 vesper', priority = CABECA },
    -- corpo feminino (252): as mesmas pecas, desenhadas sobre ele
    [422] = { nome = 'Pernas de placas (F)', priority = PERNAS },
    [426] = { nome = 'Calca de couro (F)', priority = PERNAS },
    [430] = { nome = 'Calca de tecido (F)', priority = PERNAS },
    [423] = { nome = 'Botas de placas (F)', priority = BOTAS },
    [427] = { nome = 'Botas de couro (F)', priority = BOTAS },
    [431] = { nome = 'Sapatos de tecido (F)', priority = BOTAS },
    [421] = { nome = 'Peitoral de aco (F)', priority = PEITO },
    [425] = { nome = 'Gibao de couro (F)', priority = PEITO },
    [429] = { nome = 'Tunica de tecido (F)', priority = PEITO },
    [432] = { nome = 'Espada (F)', priority = ARMA },
    [433] = { nome = 'Montante (F)', priority = ARMA },
    [434] = { nome = 'Lanca (F)', priority = ARMA },
    [435] = { nome = 'Arco (F)', priority = ARMA },
    [436] = { nome = 'Besta (F)', priority = ARMA },
    [437] = { nome = 'Varinha (F)', priority = ARMA },
    [438] = { nome = 'Cajado (F)', priority = ARMA },
    [439] = { nome = 'Cetro (F)', priority = ARMA },
    [440] = { nome = 'Baculo (F)', priority = ARMA },
    [441] = { nome = 'Escudo de madeira (F)', priority = ESCUDO },
    [442] = { nome = 'Livro (F)', priority = ESCUDO },
    [420] = { nome = 'Elmo de aco (F)', priority = CABECA },
    [424] = { nome = 'Capuz de couro (F)', priority = CABECA },
    [428] = { nome = 'Capuz de tecido (F)', priority = CABECA },
}

-- Camadas por serie (16/12/2026): cada tipo tem uma camada por serie (series.lua, gerado pelo
-- tools/assets/equipamentos_tiers/instalar.py do mmo-jjk). A prioridade e a do tipo.
local PRIORIDADE_DO_TIPO = {
    espada = ARMA, montante = ARMA, lanca = ARMA, arco = ARMA, besta = ARMA, varinha = ARMA, cajado = ARMA, cetro = ARMA,
    baculo = ARMA, escudo = ESCUDO, livro = ESCUDO,
}
for _, m in ipairs({ 'placas', 'couro', 'tecido' }) do
    PRIORIDADE_DO_TIPO[m .. '_cabeca'], PRIORIDADE_DO_TIPO[m .. '_peito'] = CABECA, PEITO
    PRIORIDADE_DO_TIPO[m .. '_pernas'], PRIORIDADE_DO_TIPO[m .. '_pes'] = PERNAS, BOTAS
end
for id, tipo in pairs(CAMADAS_SERIES or {}) do
    if PRIORIDADE_DO_TIPO[tipo] then
        CAMADAS[id] = { nome = tipo .. ' ' .. id, priority = PRIORIDADE_DO_TIPO[tipo] }
    end
end

-- Montado (10/12/2026): padrao da cintura para baixo. A MONTARIA ja traz as pernas do piloto, de calca e bota marrons de
-- montaria, e o corpo base entra da cintura para cima, na altura da sela, no desenho da pose montada dele. Por isso as
-- camadas de calca e de bota nao aparecem montado, e as outras (cabeca, peito, arma, escudo) usam a pose montada delas (o z 1
-- do outfit da camada: o desenho do parado em todos os quadros, porque o piloto nao anima montado) com o mesmo
-- deslocamento do corpo, por direcao. Numeros de data/encaixe_montarias.json -> paperdoll.piloto do mmo-jjk (dx
-- para a direita e quanto sobe, em px da arte HD); o cliente SUBTRAI o deslocamento, por isso (-dx, sobe).
-- Desde 14/12/2026 o Cavalo de Transporte e 20% menor (escala 0.8 no encaixe): a sela desceu e o piloto desce junto.
-- De frente e de costas o piloto senta mais fundo na sela (as coxas cobrem a manta e a cabeca do cavalo passa na frente).
local MONTADO = {
    [North] = { 0, -13 },
    [East] = { 5, 8 },
    [South] = { 1, -4 },
    [West] = { -4, 8 },
}

for id, c in pairs(CAMADAS) do
    PaperdollManager.register(id, c.nome, id, {
        priority = c.priority,
        showOnMount = c.priority ~= PERNAS and c.priority ~= BOTAS,
        useMountPattern = true,
        mountDirOffset = MONTADO,
    })
end

-- Sem cor por tier (Robson, 16/12/2026): cada item equipavel tera desenho proprio no personagem, entao a camada fica com o
-- desenho original em qualquer tier (antes, de 09/12, a camada pegava a cor do tier com um shader e um reflexo do T5 ao T8).
-- TIERS vazio = nenhum shader de tier; o shader abaixo continua para a tinta dos cosmeticos. docs/paperdoll.md do mmo-jjk.
local FORCA_COR = 0.9
local VOLTA_REFLEXO = 3.36
local ESPACO_REFLEXO = 240 -- px de tela entre duas faixas (a faixa fica sobre o boneco quase metade do tempo)
local TIERS = {}

local SHADER = [[
uniform sampler2D u_Tex0;
uniform float u_Time;
varying vec2 v_TexCoord;
const vec3 COR = vec3(%s, %s, %s);
const float GANHO = %s;
const float SOMA = %s;
const float FORCA = %s;
const float REFLEXO = %s;
const float VELOCIDADE = %s;
const float ESPACO = %s;
const vec3 BRILHO = vec3(%s, %s, %s);
const vec3 PESO = vec3(0.3, 0.59, 0.11);

vec3 ajustar(vec3 c)
{
    float l = dot(c, PESO);
    float n = min(min(c.r, c.g), c.b);
    float x = max(max(c.r, c.g), c.b);
    if (n < 0.0) c = l + (c - l) * l / max(l - n, 0.0001);
    if (x > 1.0) c = l + (c - l) * (1.0 - l) / max(x - l, 0.0001);
    return c;
}

void main()
{
    vec4 col = texture2D(u_Tex0, v_TexCoord);
    float l = dot(col.rgb, PESO);
    float luz = l > 0.02 ? clamp(l * GANHO + SOMA, 0.0, 1.0) : 0.0;
    vec3 cor = ajustar(COR + (luz - dot(COR, PESO)));
    if (REFLEXO > 0.0) {
        // faixa diagonal na tela (a mesma para todo o mapa): passa pelo boneco a cada ESPACO / VELOCIDADE segundos
        float d = mod(gl_FragCoord.x + 0.6 * gl_FragCoord.y - u_Time * VELOCIDADE, ESPACO) - ESPACO * 0.5;
        cor = min(cor + REFLEXO * exp(-d * d / 49.0) * BRILHO, 1.0);
    }
    gl_FragColor = vec4(mix(col.rgb, cor, FORCA), col.a);
}
]]

local function numero(v)
    return (string.format('%.4f', v):gsub(',', '.')) -- o GLSL quer ponto, qualquer que seja o idioma do sistema
end

-- O C++ guarda o nome e o codigo como ponteiros ate criar o shader no proximo quadro: as strings ficam vivas nestas tabelas.
local shaderNome, shaderCodigo = {}, {}
for tier, t in pairs(TIERS) do
    local r, g, b = tonumber(t.cor:sub(2, 3), 16) / 255, tonumber(t.cor:sub(4, 5), 16) / 255, tonumber(t.cor:sub(6, 7), 16) / 255
    shaderNome[tier] = 'FL - Paperdoll T' .. tier
    local reflexo, velocidade = t.reflexo or 0, ESPACO_REFLEXO * (t.passadas or 1) / VOLTA_REFLEXO
    shaderCodigo[tier] = string.format(SHADER, numero(r), numero(g), numero(b), numero(t.ganho), numero(t.soma), numero(FORCA_COR),
        numero(reflexo), numero(velocidade), numero(ESPACO_REFLEXO), numero(0.2 * r + 0.8), numero(0.2 * g + 0.8), numero(0.2 * b + 0.8))
    g_shaders.createFragmentShaderFromCode(shaderNome[tier], shaderCodigo[tier], false)
end

-- Tinta de cosmetico: um shader por tinta, criado na primeira vez que ela aparece, com o mesmo SHADER da cor por tier.
local function shaderDaTinta(tinta)
    if shaderNome[tinta] then
        return shaderNome[tinta]
    end
    local cor, ganho, soma, reflexo, passadas = tinta:match('^c:(#%x%x%x%x%x%x):([%d%.%-]+):([%d%.%-]+):([%d%.%-]+):(%d+)$')
    if not cor then
        return ''
    end
    local r, g, b = tonumber(cor:sub(2, 3), 16) / 255, tonumber(cor:sub(4, 5), 16) / 255, tonumber(cor:sub(6, 7), 16) / 255
    local velocidade = ESPACO_REFLEXO * tonumber(passadas) / VOLTA_REFLEXO
    shaderNome[tinta] = 'FL - Cosmetico ' .. tinta
    shaderCodigo[tinta] = string.format(SHADER, numero(r), numero(g), numero(b), numero(tonumber(ganho)), numero(tonumber(soma)),
        numero(FORCA_COR), numero(tonumber(reflexo)), numero(velocidade), numero(ESPACO_REFLEXO), numero(0.2 * r + 0.8),
        numero(0.2 * g + 0.8), numero(0.2 * b + 0.8))
    g_shaders.createFragmentShaderFromCode(shaderNome[tinta], shaderCodigo[tinta], false)
    return shaderNome[tinta]
end

-- O C++ cria o shader no despachante (quadro seguinte): a camada pintada com uma tinta nova fica sem cor ate la. As camadas pintadas
-- antes de a tinta ficar pronta ganham o shader de novo daqui a ESPERA_TINTA ms.
local ESPERA_TINTA = 150
local tintaPronta, tintaPendentes = {}, {}
local function pintarTinta(pd, tinta)
    local nome = shaderDaTinta(tinta)
    pd:setShader(nome)
    if tintaPronta[tinta] or nome == '' then
        return
    end
    if not tintaPendentes[tinta] then
        tintaPendentes[tinta] = {}
        scheduleEvent(function()
            tintaPronta[tinta] = true
            for _, quem in ipairs(tintaPendentes[tinta] or {}) do
                quem:setShader(nome)
            end
            tintaPendentes[tinta] = nil
        end, ESPERA_TINTA)
    end
    table.insert(tintaPendentes[tinta], pd)
end

-- tier: numero (sempre o desenho original desde 16/12/2026) ou a tinta de um cosmetico ("c:...").
local function pintar(pd, tier)
    if type(tier) == 'string' and tier:sub(1, 2) == 'c:' then
        pintarTinta(pd, tier)
        return
    end
    pd:setShader('') -- sem shader = desenho original, em qualquer tier
end

-- Tier que veio do servidor: numero, ou a tinta de um cosmetico.
local function lerTier(t)
    if type(t) == 'string' and t:sub(1, 2) == 'c:' then
        return t
    end
    return tonumber(t) or 1
end

-- Brilho do conjunto (Robson, 09/12/2026): com MINIMO_CONJUNTO pecas visiveis de tier 7 ou mais o personagem ganha faiscas
-- douradas; com o minimo de tier 8, brasas vermelhas e um anel no chao com luz propria (so aparece no escuro). Uma peca de tier
-- alto sozinha so tem a cor e o reflexo. Efeitos 373-375 do appearances (tools/assets/fx_magias.py, em laco), presos aqui no
-- cliente com o mesmo id; o servidor so manda os tiers.
local MINIMO_CONJUNTO = 4
local FAISCAS, BRASAS, AURA = 373, 374, 375
local BRILHO = { [7] = { [FAISCAS] = true }, [8] = { [BRASAS] = true, [AURA] = true } }
for id, c in pairs({ [FAISCAS] = { 'Paperdoll - Faiscas T7', true }, [BRASAS] = { 'Paperdoll - Brasas T8', true },
                     [AURA] = { 'Paperdoll - Aura T8', false } }) do
    local efeito = g_attachedEffects.registerByThing(id, c[1], id, ThingCategoryEffect)
    if efeito then
        efeito:setPermanent(true) -- o protocolo limpa os efeitos temporarios quando a criatura volta a tela
        efeito:setOnTop(c[2]) -- faiscas e brasas na frente do corpo, o anel atras (nos pes)
    end
end

local function nivelDoConjunto(tiers)
    for tier = 8, 7, -1 do
        local n = 0
        for _, t in ipairs(tiers or {}) do
            if (tonumber(t) or 1) >= tier then
                n = n + 1
            end
        end
        if n >= MINIMO_CONJUNTO then
            return tier
        end
    end
    return 0
end

-- Auras cosmeticas: efeitos em laco presos ao personagem, com o mesmo id do efeito (registrados na primeira vez). O servidor
-- manda o id positivo para o que fica por cima do corpo e negativo (-id) para a camada de tras de uma aura de duas camadas.
local aurasCosmeticas = {} -- [efeito] = true: os que este modulo prendeu (para saber o que tirar)
local function prepararAura(id)
    local atras = id < 0
    id = math.abs(id)
    if not aurasCosmeticas[id] then
        aurasCosmeticas[id] = true
        local modelo = g_attachedEffects.registerByThing(id, 'Cosmetico - Aura ' .. id, id, ThingCategoryEffect)
        if modelo then -- nil = ja registrado (o modulo foi recarregado)
            modelo:setPermanent(true) -- o protocolo limpa os efeitos temporarios quando a criatura volta a tela
            modelo:setOnTop(not atras)
        end
    end
    return g_attachedEffects.getById(id) -- uma copia do modelo
end

local function vestirAuras(creature, auras)
    local quer = {} -- [id do efeito] = 1 por cima / -1 atras (o sinal so diz onde desenhar; tirar e prender usam o id)
    for _, id in ipairs(auras or {}) do
        if id < 0 then
            quer[-id] = -1
        elseif id > 0 then
            quer[id] = quer[id] or 1
        end
    end
    for id in pairs(aurasCosmeticas) do
        if not quer[id] and creature:getAttachedEffectById(id) then
            creature:detachEffectById(id)
        end
    end
    for id, como in pairs(quer) do
        if not creature:getAttachedEffectById(id) then
            local efeito = prepararAura(como == -1 and -id or id)
            if efeito then
                creature:attachEffect(efeito)
            end
        end
    end
end

local function brilhar(creature, tiers)
    local quer = BRILHO[nivelDoConjunto(tiers)] or {}
    for _, id in ipairs({ FAISCAS, BRASAS, AURA }) do
        local tem = creature:getAttachedEffectById(id)
        if quer[id] and not tem then
            local efeito = g_attachedEffects.getById(id)
            if efeito then
                creature:attachEffect(efeito)
            end
        elseif tem and not quer[id] then
            creature:detachEffectById(id)
        end
    end
end

local camadasDe = {} -- [id da criatura] = { lista de camadas, tiers, auras } (o que o servidor mandou por ultimo)
local fila, filaEvento = {}, nil

local function aplicar(creature, lista, tiers, auras)
    local quer = {}
    for _, id in ipairs(lista) do
        quer[id] = true
    end
    for _, pd in ipairs(creature:getPaperdolls()) do
        local id = pd:getId()
        if CAMADAS[id] and not quer[id] then
            creature:detachPaperdollById(id)
        end
    end
    for i, id in ipairs(lista) do
        if CAMADAS[id] then
            local pd = creature:getPaperdollById(id)
            if pd then
                pintar(pd, tiers and tiers[i]) -- a mesma camada pode trocar de tier (peca T1 por T2 do mesmo tipo)
            else
                local modelo = g_paperdolls.getById(id)
                if modelo then
                    pd = modelo:clone()
                    pintar(pd, tiers and tiers[i])
                    creature:attachPaperdoll(pd)
                end
            end
        end
    end
    brilhar(creature, tiers)
    vestirAuras(creature, auras)
end

local function aoReceber(protocol, opcode, dados)
    if type(dados) ~= 'table' or dados.v ~= VERSAO or type(dados.c) ~= 'table' then
        return
    end
    local tiersDe = type(dados.t) == 'table' and dados.t or {}
    local aurasDe = type(dados.a) == 'table' and dados.a or {}
    for chave, lista in pairs(dados.c) do
        local cid = tonumber(chave)
        if cid then
            local camadas, tiers, auras = {}, {}, {}
            local recebidos = type(tiersDe[chave]) == 'table' and tiersDe[chave] or {}
            for i, id in ipairs(type(lista) == 'table' and lista or {}) do
                camadas[#camadas + 1] = tonumber(id)
                tiers[#tiers + 1] = lerTier(recebidos[i])
            end
            for _, id in ipairs(type(aurasDe[chave]) == 'table' and aurasDe[chave] or {}) do
                auras[#auras + 1] = tonumber(id)
            end
            camadasDe[cid] = { camadas, tiers, auras }
            local creature = g_map.getCreatureById(cid)
            if creature then
                aplicar(creature, camadas, tiers, auras)
            end
        end
    end
end

local function pedirFila()
    filaEvento = nil
    local ids = {}
    for cid in pairs(fila) do
        ids[#ids + 1] = tostring(cid)
    end
    fila = {}
    if #ids == 0 or not g_game.isOnline() then
        return
    end
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, VERSAO .. ' ' .. table.concat(ids, ',', 1, math.min(#ids, 60)))
    end
end

local function aoAparecer(creature)
    if not creature:isPlayer() then
        return
    end
    local cid = creature:getId()
    -- o que ja se sabe entra na hora (a criatura volta para a tela com o objeto de antes ou um novo)
    if camadasDe[cid] then
        aplicar(creature, camadasDe[cid][1], camadasDe[cid][2], camadasDe[cid][3])
    end
    fila[cid] = true
    if not filaEvento then
        filaEvento = scheduleEvent(pedirFila, JUNTAR_MS)
    end
end

ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)

controller:registerEvents(Creature, { onAppear = aoAparecer })
controller:registerEvents(LocalPlayer, { onAppear = aoAparecer })

local terminarAntes = controller.onTerminate
function controller:onTerminate()
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    for cid in pairs(camadasDe) do
        local creature = g_map.getCreatureById(cid)
        if creature then
            brilhar(creature, {})
            vestirAuras(creature, {})
        end
    end
    if filaEvento then
        removeEvent(filaEvento)
        filaEvento = nil
    end
    if terminarAntes then
        terminarAntes(self)
    end
end

local fimAntes = controller.onGameEnd
function controller:onGameEnd()
    camadasDe, fila = {}, {}
    if fimAntes then
        fimAntes(self)
    end
end

-- Para a janela Personalizar personagem (modulo game_cosmeticos): pintar uma camada com tier ou tinta, o grupo de uma camada
-- (1 pernas, 2 botas, 3 peito, 4 arma, 5 escudo ou livro, 6 cabeca) e o efeito de uma aura cosmetica, para a previa.
FusionPaperdoll = {
    pintar = pintar,
    grupo = function(id)
        return CAMADAS[id] and CAMADAS[id].priority
    end,
    -- tier ou tinta da camada `camada` da criatura `cid`, pelo ultimo aviso do servidor (1 se nao souber)
    tierDe = function(cid, camada)
        local dados = camadasDe[cid]
        for i, id in ipairs(dados and dados[1] or {}) do
            if id == camada then
                return dados[2][i]
            end
        end
        return 1
    end,
    aura = prepararAura,
    -- Para a lista de personagens (client_entergame/characterlist.lua, 10/12/2026): veste a criatura da previa com as camadas,
    -- os tiers ou tintas e as auras, no mesmo formato do opcode 142 (lista vazia = so o corpo base).
    vestir = function(creature, camadas, tiers, auras)
        aplicar(creature, camadas or {}, tiers or {}, auras or {})
    end,
    lerTier = lerTier,
    GRUPOS = { pernas = PERNAS, pes = BOTAS, peito = PEITO, mao_direita = ARMA, mao_esquerda = ESCUDO, cabeca = CABECA },
}
