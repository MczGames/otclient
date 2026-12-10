-- Fusion Legacy: o equipamento aparece no corpo (piloto de 09/12/2026).
-- O jogador veste um corpo base em roupa de baixo (outfits 251 e 252) e cada peca equipada e uma CAMADA: um outfit proprio que o
-- Paperdoll do cliente desenha por cima do corpo, na mesma direcao e no mesmo quadro do andar (as camadas tem a mesma estrutura
-- do corpo: 1 quadro parado e 4 de andar). Quem decide as camadas de cada jogador e o servidor (lib/core/paperdoll.lua do
-- datapack, opcode estendido 142 v1, docs/protocolo.md do mmo-jjk):
--   servidor -> cliente: {"v":1,"c":{"<id da criatura>":[camadas]},"t":{"<id da criatura>":[tiers]}} (lista vazia = tirar
--   todas; "t" e o tier do item de cada camada, na mesma ordem: a camada ganha a cor do tier)
--   cliente -> servidor: "1 <id>,<id>" pede as camadas de quem acabou de aparecer na tela
local OPCODE = 142
local VERSAO = 1
local JUNTAR_MS = 150 -- quem aparece nesse intervalo vai num pedido so

-- camada (= looktype da peca) -> configuracao do PaperdollManager. A prioridade e a ordem de desenho do PixelLab
-- (draw_order do ZIP de camadas): pernas, botas, peito, arma, escudo/livro, cabeca (a menor e desenhada primeiro).
-- No corpo so aparecem os seis slots (capacete, armadura, calcas, botas, arma e escudo); qual camada cada jogador veste
-- vem do servidor (Paperdoll.BASES no lib/core/paperdoll.lua do datapack). Camadas do paperdoll: outfits 253-255 e 400-499
-- (masculino 251: 253-255 e 400-419; feminino 252: 420-442).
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

for id, c in pairs(CAMADAS) do
    PaperdollManager.register(id, c.nome, id, {
        priority = c.priority,
        showOnMount = false, -- o corpo base ainda nao monta; a camada nao tem a pose montada
    })
end

-- Cor por tier (Robson, 09/12/2026): do tier 2 ao 8 a camada pega o tom e a saturacao da cor do tier, a mesma do fundo do item
-- no inventario (game_inventario/visual.lua), e guarda a luz e a sombra do desenho; o tier 1 fica com o desenho original. A luz
-- da peca vira L * ganho + soma (prata e ouro mais claros, vermelho e verde mais fundos); FORCA_COR guarda um pouco do desenho.
-- Um shader por tier (a camada so tem um shader), criado aqui e fora do menu de shaders. docs/paperdoll.md do mmo-jjk.
-- Reflexo (Robson, 09/12/2026): do tier 5 ao 8 uma faixa de luz corre pela peca; `reflexo` e a forca e `passadas`, quantas
-- vezes ela passa a cada VOLTA_REFLEXO segundos (T5 devagar, T8 tres vezes).
local FORCA_COR = 0.9
local VOLTA_REFLEXO = 3.36
local ESPACO_REFLEXO = 240 -- px de tela entre duas faixas (a faixa fica sobre o boneco quase metade do tempo)
local TIERS = {
    [2] = { cor = '#8a6a45', ganho = 1.0, soma = 0.0 }, -- Reconstrucao: marrom
    [3] = { cor = '#38954a', ganho = 0.9, soma = 0.0 }, -- Despertar: verde
    [4] = { cor = '#487db5', ganho = 0.95, soma = 0.0 }, -- Ressonancia: azul
    [5] = { cor = '#d9d9d9', ganho = 0.75, soma = 0.3, reflexo = 0.45, passadas = 1 }, -- Veios da Ruptura: prata
    [6] = { cor = '#c68a36', ganho = 0.95, soma = 0.08, reflexo = 0.55, passadas = 2 }, -- Fendas da Ruptura: laranja
    [7] = { cor = '#c6ac42', ganho = 0.85, soma = 0.22, reflexo = 0.7, passadas = 2 }, -- Limiar do Nucleo: dourado
    [8] = { cor = '#b52e35', ganho = 0.8, soma = -0.02, reflexo = 0.8, passadas = 3 }, -- Legado Primordial: vermelho
}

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

local function pintar(pd, tier)
    pd:setShader(shaderNome[tonumber(tier) or 1] or '') -- sem shader = desenho original (tier 1)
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

local camadasDe = {} -- [id da criatura] = { lista de camadas, tiers } (o que o servidor mandou por ultimo)
local fila, filaEvento = {}, nil

local function aplicar(creature, lista, tiers)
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
end

local function aoReceber(protocol, opcode, dados)
    if type(dados) ~= 'table' or dados.v ~= VERSAO or type(dados.c) ~= 'table' then
        return
    end
    local tiersDe = type(dados.t) == 'table' and dados.t or {}
    for chave, lista in pairs(dados.c) do
        local cid = tonumber(chave)
        if cid then
            local camadas, tiers = {}, {}
            local recebidos = type(tiersDe[chave]) == 'table' and tiersDe[chave] or {}
            for i, id in ipairs(type(lista) == 'table' and lista or {}) do
                camadas[#camadas + 1] = tonumber(id)
                tiers[#tiers + 1] = tonumber(recebidos[i]) or 1
            end
            camadasDe[cid] = { camadas, tiers }
            local creature = g_map.getCreatureById(cid)
            if creature then
                aplicar(creature, camadas, tiers)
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
        aplicar(creature, camadasDe[cid][1], camadasDe[cid][2])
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
