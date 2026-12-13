-- Fusion Helper: o motor (pedido do Adriano em 12/12/2026).
--
-- Com o Helper ligado, a cada 200 ms o motor olha primeiro a Cura e depois o Ataque, cada um na ordem dos slots (o slot 1
-- primeiro), e faz a primeira acao que puder, uma por vez. Ataque e Cura ligam e desligam separados.
-- Cura (4 slots):
--  * Magia de cura da classe (so o Clerigo tem): com a vida abaixo da % do slot, manda o mesmo pedido da barra de magias
--    ("conjurar <id>"), se a magia esta liberada, na barra, fora da recarga e com mana. O servidor escolhe quem cura (o
--    aliado mais ferido da party ao alcance ou o proprio Clerigo: U.escolherAliado em scripts/spells/lib/magias_16.lua).
--  * Pocao de vida ou de mana: com a vida (ou a mana) abaixo da % do slot, usa a pocao em si mesmo como a barra de magias
--    (g_game.useInventoryItemWith), se ha pocao e se a espera daquele tipo acabou (vida e mana esperam separado,
--    lib/core/pocoes.lua).
--  * Nada de duas curas de vida juntas: depois de uma, as outras esperam a vida chegar (ESPERA_CURA_MS). Sem mana para a
--    magia, ou com ela na recarga, passa para o proximo slot de cura.
-- Ataque (6 slots):
--  * Auto Attack: sem alvo, ou com o alvo morto, seleciona o monstro mais perto que ja esta ao alcance, com visao livre. Nao
--    anda, nao procura monstro longe e nunca troca o alvo que o jogador escolheu. Com alvo valido nao faz nada: o ataque
--    basico ja e continuo no servidor (scripts/weapons/equipamento.lua, no ritmo da velocidade de ataque).
--  * Magia de ataque: manda o mesmo pedido da barra de magias ("conjurar <id>", opcode 125) quando a magia esta liberada, na
--    barra, fora da recarga (dela e da global), com mana, com o alvo ao alcance e com os monstros pedidos na area.
--  * Auto Speed: a magia de velocidade da classe (linha velocidade), assim que ela sai da recarga, fora da zona de protecao
--    e, se o slot pedir, so andando. A recarga dela (20 s) e maior que o efeito (6 s), entao ele nunca a repete com o efeito
--    ainda ativo. O icone de velocidade do servidor nao serve aqui: ele tambem aparece com a velocidade da montaria
--    (creaturescripts/montaria_velocidade.lua, permanente) e a do !velocidade, que sao outras condicoes e somam com a da
--    magia (acelerar, scripts/spells/lib/magias_16.lua).
-- Depois de cada magia (ou pocao) o motor espera a resposta do servidor antes de pedir outra. So ataca monstros. O servidor
-- confere tudo de novo (Livro.conjurar em datapack/data-fl/lib/core/livro_magias.lua; Pocoes.usar em lib/core/pocoes.lua).

local TICK_MS = 200
local ESPERA_RESPOSTA_MS = 1500 -- sem "conjurada" nem "recusa" nesse tempo, o pedido conta como perdido
local IGNORAR_MS = 30000        -- monstro que o servidor nao deixou atacar fica de fora do Auto Attack por esse tempo
local RECUSA_RAPIDA_MS = 2000   -- alvo largado antes disso, com o monstro vivo: o servidor recusou o ataque
local ESPERA_CURA_MS = 700      -- depois de uma cura de vida, as outras esperam a vida chegar
local ESPERA_POCAO_MS = 1100    -- entre duas pocoes quaisquer (o servidor tem uma espera curta entre dois usos de item)
local BLOQUEIO_POCAO_MS = 3000  -- pocao sem resposta do servidor: fica parada esse tempo

-- Alcance padrao do Auto Attack: a arma de maior alcance da classe (data/equipamentos.json). O jogador muda no painel.
ALCANCE_CLASSE = { guerreiro = 1, arqueiro = 6, feiticeiro = 5, guardiao = 5 }

-- Depois de uma recusa do servidor, quanto esperar para pedir a mesma magia de novo (motivo de Livro.recusar).
local RECUSA_MS = {
    ritmo = 400, recarga = 800, mana = 2000, alvo = 2500, destino = 2500, estase = 1500, silenciado = 1500,
    fora_barra = 8000, equipamento = 8000, bloqueada = 15000, classe = 15000, todo = 30000, pedido = 30000,
}

-- Tipos de magia que entram nos slots de ataque (data/magias.json). Da mobilidade so entra a linha velocidade, como Auto
-- Speed. As de cura vao para os slots de cura; as de defesa ficam de fora.
TIPOS_ATAQUE = { dano = true, area = true, controle = true }
local ANDANDO_MS = 1200 -- o personagem andou ha menos que isso: conta como andando (Auto Speed "andando")

COR_OK, COR_ESPERA, COR_RUIM = '#7fd18a', '#c8cce0', '#e8907a'

motor = {
    ligado = false,
    evento = nil,
    pendente = nil,  -- { id, slot, ate, cura }: pedido de magia esperando a resposta (slot de cura: 'c1' a 'c4')
    bloqueio = {},   -- id da magia -> ate quando nao pedir de novo (depois de uma recusa)
    motivo = {},     -- id da magia -> texto da ultima recusa
    proximoUso = {}, -- slot -> quando o intervalo do slot deixa usar de novo
    canaliza = {},   -- id -> true: a magia tem barra de preparo e o servidor corta se o personagem andar
    ignorar = {},    -- id da criatura -> ate quando o Auto Attack nao a escolhe
    escolhido = nil, -- { id, t }: ultimo monstro que o Auto Attack selecionou
    andouEm = 0,     -- quando o personagem mudou de tile pela ultima vez
    situacao = {},   -- slot -> { texto, cor }: o que o slot de ataque esta fazendo (o painel mostra)
    situacaoCura = {}, -- slot de cura -> { texto, cor }
    pocaoPendente = nil, -- { tipo, item, ate }: pocao usada esperando o aviso do servidor
    pocaoAte = 0,    -- proxima pocao (de qualquer tipo) so depois disso
    curaAte = 0,     -- as curas de vida esperam ate aqui (a ultima cura agir)
    bloqueioPocao = {}, -- item -> ate quando nao usar de novo (sem resposta do servidor)
    ultima = '',     -- ultima acao feita, com a hora
    ultimaCurta = '', -- so o nome dela (o rodape da gaveta mostra)
    erroAvisado = false,
}

local function agora()
    return g_clock.millis()
end

function motorSegundos(ms)
    local texto = string.format('%.1f', math.max(0, ms) / 1000)
    return (texto:gsub('%.', ','))
end

local function situacao(i, texto, cor)
    motor.situacao[i] = { texto = texto, cor = cor or COR_ESPERA }
end

local function situacaoCura(i, texto, cor)
    motor.situacaoCura[i] = { texto = texto, cor = cor or COR_ESPERA }
end

function motorAnotar(texto, curto)
    motor.ultima = os.date('%H:%M:%S') .. '  ' .. texto
    motor.ultimaCurta = curto or texto
end

function motorAlcance()
    local c = helper.config
    if c and c.alcance > 0 then
        return c.alcance
    end
    local classe = livro.dados and livro.dados.classe
    return ALCANCE_CLASSE[classe] or 1
end

-- Porcentagem inteira (0 a 100).
function motorPct(atual, maximo)
    return math.floor(math.max(0, atual or 0) * 100 / math.max(1, maximo or 1))
end

-- O nome do item vem do appearances.dat em UTF-8, mas a fonte do cliente desenha Latin-1 (o acento sai quebrado): os acentos
-- do portugues (U+0080 a U+00FF, dois bytes em UTF-8) viram um byte so.
local function emLatin1(texto)
    return (texto:gsub('([\194\195])([\128-\191])', function(a, b)
        return string.char((a:byte() - 192) * 64 + b:byte() - 128)
    end))
end

-- Nome da pocao (o nome do item que o cliente conhece).
function motorNomeDoItem(id)
    local tipo = g_things.getThingType(id, ThingCategoryItem)
    local nome = tipo and tipo:getName() or ''
    if nome ~= '' then
        return emLatin1(nome)
    end
    return TIPO_POCAO[id] == 'mana' and tr('Poção de mana') or tr('Poção de vida')
end

function motorQuantas(id)
    local jogador = g_game.getLocalPlayer()
    return jogador and jogador:getInventoryCount(id, 0) or 0
end

-- ------------------------------------------------------------------ Mapa

local function mesma(c, outra)
    return outra ~= nil and outra:getId() == c:getId()
end

-- Monstros maiores que 1x1 (docs/monstros-grandes.md): a posicao e o tile de baixo a direita e a forma vai para oeste e
-- para o norte. O cliente guarda a forma pelo opcode 144 (game_monstros_grandes) e g_map.getFootprintOwner acha o dono.
local function forma(c)
    local p = c:getPosition()
    local largura, altura = 1, 1
    if mesma(c, g_map.getFootprintOwner({ x = p.x - 1, y = p.y, z = p.z })) then
        largura = 2
    end
    if mesma(c, g_map.getFootprintOwner({ x = p.x, y = p.y - 1, z = p.z })) then
        altura = 2
    end
    return p, largura, altura
end

-- O tile da forma mais perto de "origem" (como Creature:getNearestPosition no servidor).
local function pertoDe(c, origem)
    local p, largura, altura = forma(c)
    return {
        x = math.max(p.x - largura + 1, math.min(p.x, origem.x)),
        y = math.max(p.y - altura + 1, math.min(p.y, origem.y)),
        z = p.z,
    }
end

local function distancia(a, b)
    if a.z ~= b.z then
        return math.huge
    end
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

-- A mesma regra dos atalhos de alvo (game_battle/alvo.lua): monstro vivo, no andar do jogador, na tela do mapa e que nao e
-- invocacao de jogador.
local function ehMonstro(c, posJogador)
    if not c or c:isLocalPlayer() or not c:isMonster() then
        return false
    end
    if c:isDead() or c:getHealthPercent() <= 0 then
        return false
    end
    local pos = c:getPosition()
    if not pos or pos.z ~= posJogador.z or not c:canBeSeen() then
        return false
    end
    local mapa = modules.game_interface.getMapPanel()
    if mapa and not mapa:isInRange(pos) then
        return false
    end
    local mestre = c:getMasterId()
    if mestre and mestre ~= 0 then
        local dono = g_map.getCreatureById(mestre)
        if dono and dono:isPlayer() then
            return false
        end
    end
    return true
end

-- O monstro esta a ate "alcance" sqm (contando a forma inteira) e com visao livre? (alvoAoAlcance no servidor)
local function aoAlcance(c, origem, alcance)
    local pos = pertoDe(c, origem)
    return distancia(origem, pos) <= alcance and g_map.isSightClear(origem, pos)
end

-- Monstro mais perto ao alcance, com visao livre (empate: o mais perto em linha reta, depois o menor id).
local function maisPerto(jogador, alcance, t)
    local origem = jogador:getPosition()
    local melhor, melhorD, melhorD2
    for _, c in ipairs(g_map.getSpectators(origem, false)) do
        if ehMonstro(c, origem) and (motor.ignorar[c:getId()] or 0) <= t then
            local pos = pertoDe(c, origem)
            local d = distancia(origem, pos)
            if d <= alcance and g_map.isSightClear(origem, pos) then
                local dx, dy = pos.x - origem.x, pos.y - origem.y
                local d2 = dx * dx + dy * dy
                if not melhor or d < melhorD or (d == melhorD and (d2 < melhorD2
                        or (d2 == melhorD2 and c:getId() < melhor:getId()))) then
                    melhor, melhorD, melhorD2 = c, d, d2
                end
            end
        end
    end
    return melhor
end

local function monstrosNaArea(centro, raio, origem)
    local n = 0
    for _, c in ipairs(g_map.getSpectators(origem, false)) do
        if ehMonstro(c, origem) and distancia(centro, pertoDe(c, centro)) <= raio then
            n = n + 1
        end
    end
    return n
end

-- ------------------------------------------------------------------ Magias

-- Raio da area pelo texto do livro ("3x3 centrada no guerreiro", "explosao 5x5"): 3x3 = 1, 5x5 = 2, 7x7 = 3; sem area = 0.
local raios = {}
function motorRaio(m)
    if raios[m.id] == nil then
        local a, b = tostring(m.area or ''):match('(%d+)%s*[xX\215\195\151]+%s*(%d+)')
        local lado = math.max(tonumber(a) or 0, tonumber(b) or 0)
        raios[m.id] = lado > 1 and math.floor((lado - 1) / 2) or 0
    end
    return raios[m.id]
end

-- Onde a magia cai, pelos dados do livro: 'alvo' precisa do monstro selecionado ao alcance (magia de alvo, de mira no chao
-- ou virada para o alvo, que o servidor centra no alvo); 'volta' cai em volta do personagem.
function motorFormaDaMagia(m)
    local alcance = livroAlcance(m.id)
    if alcance <= 0 then
        alcance = tonumber(m.mira) or 0
    end
    if m.alvo or alcance > 0 then
        return 'alvo', math.max(alcance, 1)
    end
    return 'volta', 0
end

-- A magia serve para um slot de ataque?
function motorMagiaDeAtaque(m)
    return m ~= nil and TIPOS_ATAQUE[m.tipo] == true
end

-- E a magia de velocidade da classe (Auto Speed)?
function motorEhVelocidade(m)
    return m ~= nil and m.tipo == 'mobilidade' and m.linha == 'velocidade'
end

-- E uma magia de cura (slots de cura)?
function motorEhCura(m)
    return m ~= nil and m.tipo == 'cura'
end

-- O Helper sabe usar a magia num slot de ataque?
function motorMagiaDoHelper(m)
    return motorMagiaDeAtaque(m) or motorEhVelocidade(m)
end

-- O que o slot de ataque faz agora: 'auto', 'ataque', 'velocidade', 'vazio', 'sem_livro' (o livro ainda nao chegou), 'fora'
-- (magia que nao e da classe) ou 'outra' (magia que o Helper nao usa).
function motorTipoDoSlot(s)
    if s.acao == 'auto' then
        return 'auto'
    end
    if s.acao ~= 'magia' or s.magia == '' then
        return 'vazio'
    end
    if not livro.dados then
        return 'sem_livro'
    end
    local m = livroMagia(s.magia)
    if not m then
        return 'fora'
    elseif motorMagiaDeAtaque(m) then
        return 'ataque'
    elseif motorEhVelocidade(m) then
        return 'velocidade'
    end
    return 'outra'
end

-- O que o slot de cura faz: 'magia', 'pocao_vida', 'pocao_mana', 'vazio', 'sem_livro', 'fora' ou 'outra'.
function motorTipoDaCura(s)
    if s.acao == 'pocao' and TIPO_POCAO[s.item] then
        return 'pocao_' .. TIPO_POCAO[s.item]
    end
    if s.acao ~= 'magia' or s.magia == '' then
        return 'vazio'
    end
    if not livro.dados then
        return 'sem_livro'
    end
    local m = livroMagia(s.magia)
    if not m then
        return 'fora'
    elseif motorEhCura(m) then
        return 'magia'
    end
    return 'outra'
end

function motorAndou()
    motor.andouEm = g_clock.millis()
end

local function andando(jogador, t)
    if t - (motor.andouEm or 0) < ANDANDO_MS or jogador:isWalking() then
        return true
    end
    return jogador.isAutoWalking ~= nil and jogador:isAutoWalking() == true
end

function motorPorQueIndisponivel(m)
    if not m.liberada then
        return m.liberacao_nome ~= '' and m.liberacao_nome or tr('Libera no nível %d', tonumber(m.nivel_personagem) or 0)
    elseif m.efeito_pronto == false then
        return tr('Magia ainda sem efeito')
    elseif not livroNaBarra(m.id) then
        return tr('Ponha a magia na barra de magias')
    elseif m.requisito_ok == false then
        return tr('Precisa de: %s', m.requisito_nome or '')
    end
    return nil
end

-- ------------------------------------------------------------------ Pedir a magia

-- O que vale para toda magia: liberada, fora da recarga, sem recusa recente e com mana; nos slots de ataque, tambem fora da
-- zona de protecao (textoPz) e do intervalo do slot (chaveIntervalo). Devolve a magia, ou nil (e "dizer" ja contou o motivo).
local function magiaDisponivel(dizer, s, jogador, t, emPz, textoPz, chaveIntervalo)
    local m = livroMagia(s.magia)
    local motivo = motorPorQueIndisponivel(m)
    if motivo then
        dizer(motivo, COR_RUIM)
        return nil
    end
    if emPz and textoPz then
        dizer(textoPz)
        return nil
    end
    local resta = livroRestante(m.id)
    if resta > 0 then
        dizer(tr('Recarga: %s s', motorSegundos(resta)))
        return nil
    end
    local espera = chaveIntervalo and ((motor.proximoUso[chaveIntervalo] or 0) - t) or 0
    if espera > 0 then
        dizer(tr('Próximo uso em %s s', motorSegundos(espera)))
        return nil
    end
    if (motor.bloqueio[m.id] or 0) > t then
        dizer(motor.motivo[m.id] or tr('Recusada pelo servidor'), COR_RUIM)
        return nil
    end
    if jogador:getMana() < (tonumber(m.mana) or 0) then
        dizer(tr('Sem mana (custa %d)', tonumber(m.mana) or 0), COR_RUIM)
        return nil
    end
    local manaMax = math.max(1, jogador:getMaxMana())
    if jogador:getMana() * 100 < s.mana * manaMax then
        dizer(tr('Guardando mana: abaixo de %d%%', s.mana))
        return nil
    end
    return m
end

-- Recarga global, preparo ou outro pedido no caminho: pronta, mas espera a vez. Senao, a acao que pede a magia.
local function pedirMagia(dizer, chave, m, t, cura)
    if motor.pendente or livro.globalAte > t or livro.preparoAte > t then
        dizer(tr('Pronta, esperando a vez'), COR_OK)
        return nil
    end
    dizer(tr('Pronta'), COR_OK)
    return function()
        if livroEnviar('conjurar ' .. m.id) then
            motor.pendente = { id = m.id, slot = chave, ate = agora() + ESPERA_RESPOSTA_MS, cura = cura }
            local nome = m.nome or m.id
            motorAnotar(cura and tr('Cura: %s', nome) or tr('Magia: %s', nome), nome)
        end
    end
end

-- ------------------------------------------------------------------ Slots de cura

local function dizerCura(i)
    return function(texto, cor)
        situacaoCura(i, texto, cor)
    end
end

-- A vida (ou a mana) ainda nao chegou a % do slot: nada a fazer.
local function semPrecisar(dizer, recurso, atual, limiar)
    if atual < limiar then
        return false
    end
    if recurso == 'mana' then
        dizer(tr('Mana %d%%: usa abaixo de %d%%', atual, limiar))
    else
        dizer(tr('Vida %d%%: usa abaixo de %d%%', atual, limiar))
    end
    return true
end

local function avaliarCuraMagia(i, s, jogador, t)
    local dizer = dizerCura(i)
    local vida = motorPct(jogador:getHealth(), jogador:getMaxHealth())
    local m = livroMagia(s.magia)
    local motivo = motorPorQueIndisponivel(m)
    if motivo then
        dizer(motivo, COR_RUIM)
        return nil
    end
    if semPrecisar(dizer, 'vida', vida, s.limiar) then
        return nil
    end
    if not magiaDisponivel(dizer, s, jogador, t, false) then
        return nil
    end
    if motor.curaAte > t then
        dizer(tr('Esperando a última cura agir'), COR_OK)
        return nil
    end
    return pedirMagia(dizer, 'c' .. i, m, t, true)
end

local function avaliarPocao(i, s, jogador, t)
    local dizer = dizerCura(i)
    local tipo = TIPO_POCAO[s.item]
    if motorQuantas(s.item) <= 0 then
        dizer(tr('Acabou: %s', motorNomeDoItem(s.item)), COR_RUIM)
        return nil
    end
    local atual
    if tipo == 'mana' then
        atual = motorPct(jogador:getMana(), jogador:getMaxMana())
    else
        atual = motorPct(jogador:getHealth(), jogador:getMaxHealth())
    end
    if semPrecisar(dizer, tipo, atual, s.limiar) then
        return nil
    end
    local resta = livroPocaoRestante(tipo)
    if resta > 0 then
        dizer(tr('Espera da poção: %s s', motorSegundos(resta)))
        return nil
    end
    if (motor.bloqueioPocao[s.item] or 0) > t then
        dizer(tr('O servidor não respondeu: tenta de novo já'), COR_RUIM)
        return nil
    end
    if tipo == 'vida' and motor.curaAte > t then
        dizer(tr('Esperando a última cura agir'), COR_OK)
        return nil
    end
    if motor.pocaoPendente or motor.pocaoAte > t then
        dizer(tr('Pronta, esperando a vez'), COR_OK)
        return nil
    end
    dizer(tr('Pronta'), COR_OK)
    return function()
        local nome = motorNomeDoItem(s.item)
        g_game.useInventoryItemWith(s.item, jogador, -1)
        motor.pocaoPendente = { tipo = tipo, item = s.item, ate = agora() + ESPERA_RESPOSTA_MS }
        motor.pocaoAte = agora() + ESPERA_POCAO_MS
        motorAnotar(tr('Poção: %s', nome), nome)
    end
end

local SITUACAO_DA_CURA = {
    vazio = { 'Vazio: clique para escolher' },
    sem_livro = { 'Esperando o livro de magias' },
    fora = { 'Essa magia não é da sua classe', true },
    outra = { 'Essa magia não é de cura', true },
}

local function avaliarCuras(c, jogador, t, agir, feito)
    for i, s in ipairs(c.curas) do
        local tipo = motorTipoDaCura(s)
        local acao
        if tipo ~= 'vazio' and not s.ativo then
            situacaoCura(i, tr('Desligado'))
        elseif not c.cura then
            situacaoCura(i, tr('Cura desligada'))
        elseif tipo == 'magia' then
            acao = avaliarCuraMagia(i, s, jogador, t)
        elseif tipo == 'pocao_vida' or tipo == 'pocao_mana' then
            acao = avaliarPocao(i, s, jogador, t)
        else
            local sit = SITUACAO_DA_CURA[tipo]
            situacaoCura(i, tr(sit[1]), sit[2] and COR_RUIM or nil)
        end
        if agir and not feito and acao then
            acao()
            feito = true
        end
    end
    return feito
end

-- ------------------------------------------------------------------ Slots de ataque

local function avaliarAuto(i, s, jogador, t, emPz, agir)
    if not s.ativo then
        situacao(i, tr('Desligado'))
        return nil
    end
    if emPz then
        situacao(i, tr('Zona de proteção: sem ataque'))
        return nil
    end
    local origem = jogador:getPosition()
    local atual = g_game.getAttackingCreature()
    if atual then
        if ehMonstro(atual, origem) then
            situacao(i, tr('Atacando: %s', atual:getName()), COR_OK)
            return nil
        end
        if not atual:isDead() and atual:getHealthPercent() > 0 then
            situacao(i, tr('Alvo escolhido por você: %s', atual:getName()))
            return nil
        end
    end
    -- O alvo que o Auto Attack escolheu caiu logo depois, com o monstro vivo: o servidor nao deixou atacar.
    local e = motor.escolhido
    if agir and e and not (atual and atual:getId() == e.id) then
        motor.escolhido = nil
        local c = g_map.getCreatureById(e.id)
        if c and not c:isDead() and c:getHealthPercent() > 0 and t - e.t < RECUSA_RAPIDA_MS then
            motor.ignorar[e.id] = t + IGNORAR_MS
        end
    end
    local alcance = motorAlcance()
    local novo = maisPerto(jogador, alcance, t)
    if not novo then
        situacao(i, tr('Nenhum monstro a até %d sqm', alcance))
        return nil
    end
    situacao(i, tr('Monstro ao alcance: %s', novo:getName()), COR_OK)
    return function()
        g_game.attack(novo)
        motor.escolhido = { id = novo:getId(), t = agora() }
        motorAnotar(tr('Auto Attack: %s', novo:getName()), tr('Auto Attack'))
    end
end

local function dizerAtaque(i)
    return function(texto, cor)
        situacao(i, texto, cor)
    end
end

local function avaliarVelocidade(i, s, jogador, t, emPz)
    if not s.ativo then
        situacao(i, tr('Desligado'))
        return nil
    end
    local dizer = dizerAtaque(i)
    local m = magiaDisponivel(dizer, s, jogador, t, emPz, tr('Zona de proteção'), i)
    if not m then
        return nil
    end
    if s.quando == 'andando' and not andando(jogador, t) then
        situacao(i, tr('Esperando você andar'))
        return nil
    end
    return pedirMagia(dizer, i, m, t, false)
end

local function avaliarMagia(i, s, jogador, t, emPz)
    if not s.ativo then
        situacao(i, tr('Desligado'))
        return nil
    end
    local dizer = dizerAtaque(i)
    local m = magiaDisponivel(dizer, s, jogador, t, emPz, tr('Zona de proteção: sem ataque'), i)
    if not m then
        return nil
    end
    if motor.canaliza[m.id] and jogador:isWalking() then
        situacao(i, tr('Pare de andar para usar'))
        return nil
    end
    local origem = jogador:getPosition()
    local formaM, alcance = motorFormaDaMagia(m)
    local centro = origem
    if formaM == 'alvo' then
        local alvo = g_game.getAttackingCreature()
        if not alvo or not ehMonstro(alvo, origem) then
            situacao(i, tr('Sem alvo'))
            return nil
        end
        if not aoAlcance(alvo, origem, alcance) then
            situacao(i, tr('Alvo fora do alcance (%d sqm)', alcance))
            return nil
        end
        centro = alvo:getPosition()
    end
    local raio = motorRaio(m)
    if formaM == 'volta' then
        raio = math.max(raio, 1) -- em volta do personagem: so com monstro perto
    end
    if raio > 0 then
        local precisa = math.max(1, s.criaturas)
        local n = monstrosNaArea(centro, raio, origem)
        if n < precisa then
            situacao(i, tr('Monstros na área: %d de %d', n, precisa))
            return nil
        end
    end
    return pedirMagia(dizer, i, m, t, false)
end

local SITUACAO_DO_TIPO = {
    vazio = { 'Vazio: clique para escolher' },
    sem_livro = { 'Esperando o livro de magias' },
    fora = { 'Essa magia não é da sua classe', true },
    outra = { 'O Helper não usa essa magia', true },
}

local function avaliarAtaque(c, jogador, t, agir, feito)
    local emPz = jogador:hasState(PlayerStates.Pz)
    for i, s in ipairs(c.slots) do
        local tipo = motorTipoDoSlot(s)
        local acao
        if tipo ~= 'vazio' and not c.ataque and s.ativo then
            situacao(i, tr('Ataque desligado'))
        elseif tipo == 'auto' then
            acao = avaliarAuto(i, s, jogador, t, emPz, agir and not feito)
        elseif tipo == 'ataque' then
            acao = avaliarMagia(i, s, jogador, t, emPz)
        elseif tipo == 'velocidade' then
            acao = avaliarVelocidade(i, s, jogador, t, emPz)
        else
            local sit = SITUACAO_DO_TIPO[tipo]
            situacao(i, tr(sit[1]), sit[2] and COR_RUIM or nil)
        end
        if agir and not feito and acao then
            acao()
            feito = true
        end
    end
    return feito
end

-- Avalia os slots e, com agir, faz a primeira acao possivel: a Cura antes do Ataque, cada um na ordem dos slots (o slot 1
-- primeiro). Sem agir so atualiza o que a gaveta mostra.
function motorAvaliar(agir)
    local jogador = g_game.getLocalPlayer()
    local c = helper.config
    if not g_game.isOnline() or not jogador or not c then
        return
    end
    local t = agora()
    if motor.pendente and motor.pendente.ate <= t then
        motor.pendente = nil
    end
    local p = motor.pocaoPendente
    if p and p.ate <= t then
        -- nem o aviso da pocao nem a espera chegaram: o servidor nao usou a pocao (ou a mensagem se perdeu)
        motor.bloqueioPocao[p.item] = t + BLOQUEIO_POCAO_MS
        motor.pocaoPendente = nil
    end
    local feito = jogador:getHealth() <= 0
    feito = avaliarCuras(c, jogador, t, agir, feito)
    avaliarAtaque(c, jogador, t, agir, feito)
end

local function tique()
    local ok, erro = pcall(motorAvaliar, true)
    if not ok and not motor.erroAvisado then
        motor.erroAvisado = true
        g_logger.error('[game_fusionhelper] ' .. tostring(erro))
    end
end

function motorLigar(sim)
    sim = sim == true
    if motor.evento then
        removeEvent(motor.evento)
        motor.evento = nil
    end
    motor.ligado = sim
    motor.pendente = nil
    motor.bloqueio = {}
    motor.motivo = {}
    motor.proximoUso = {}
    motor.escolhido = nil
    motor.pocaoPendente = nil
    motor.bloqueioPocao = {}
    if sim then
        motor.evento = cycleEvent(tique, TICK_MS)
    end
end

-- O slot de ataque i mudou de lugar ou de acao: esquece o intervalo e o que ele dizia.
function motorEsquecerSlot(i)
    motor.proximoUso[i] = nil
    motor.situacao[i] = nil
    if motor.pendente and motor.pendente.slot == i then
        motor.pendente.slot = 0
    end
end

function motorEsquecerCura(i)
    motor.situacaoCura[i] = nil
    if motor.pendente and motor.pendente.slot == ('c' .. i) then
        motor.pendente.slot = 0
    end
end

-- A configuracao inteira mudou (predefinicao, padrao): esquece o que cada slot dizia.
function motorEsquecerTudo()
    motor.proximoUso = {}
    motor.situacao = {}
    motor.situacaoCura = {}
    if motor.pendente then
        motor.pendente.slot = 0
    end
end

function motorLimpar()
    motorLigar(false)
    motor.ignorar = {}
    motor.canaliza = {}
    motor.situacao = {}
    motor.situacaoCura = {}
    motor.pocaoAte = 0
    motor.curaAte = 0
    motor.ultima = ''
    motor.ultimaCurta = ''
    raios = {}
end

-- Resposta do servidor a um pedido (livro.lua chama a cada mensagem do opcode 125).
function motorAoLivro(d)
    local p = motor.pendente
    if d.acao == 'conjurada' then
        if p and p.id == d.id then
            local s = type(p.slot) == 'number' and helper.config and helper.config.slots[p.slot] or nil
            if s then
                motor.proximoUso[p.slot] = agora() + (s.intervalo or 0) * 1000
            end
            motor.pendente = nil
        end
        if motorEhCura(livroMagia(d.id)) then -- tambem a cura que o jogador usou na mao
            motor.curaAte = agora() + ESPERA_CURA_MS
        end
    elseif d.acao == 'recusa' then
        if p and d.operacao == 'conjurar' and p.id == d.id then
            motor.bloqueio[d.id] = agora() + (RECUSA_MS[d.motivo] or 3000)
            motor.motivo[d.id] = (type(d.mensagem) == 'string' and d.mensagem ~= '') and d.mensagem or tostring(d.motivo)
            motor.pendente = nil
        end
    elseif d.acao == 'pocao' then
        local pp = motor.pocaoPendente
        if pp and pp.tipo == d.tipo then
            motor.pocaoPendente = nil
        end
        if d.tipo == 'vida' then -- tambem a pocao que o jogador tomou na mao
            motor.curaAte = agora() + ESPERA_CURA_MS
        end
    elseif d.acao == 'preparo' then
        if d.id and (tonumber(d.ms) or 0) > 0 then
            motor.canaliza[d.id] = true
        end
    elseif d.acao == 'estado' then
        helperAoEstado() -- fusionhelper.lua: sugere as magias da barra e a Cura da classe na primeira vez
    end
end
