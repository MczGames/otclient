-- O navio da abertura, que desliza, e a marca do alvo (opcode 146, "navio", "marca" e "encher": docs/protocolo.md do mmo-jjk).
-- O navio sao tres imagens, uma por andar (casco no 7, conves no 6, velas no 4), presas a tiles do mapa e movidas a cada quadro, com
-- a gente de bordo por cima. Elas batem no pixel com o navio de tiles que o servidor poe no lugar quando ele encosta. As imagens saem de
-- tools/assets/prancha_abertura.py --cliente, do mmo-jjk. Carregado junto do abertura.lua, no mesmo ambiente.
local PASTA = '/modules/game_abertura/imagens/'
local PX = 64
local IDS = { navio_casco = 60011, navio_conves = 60012, navio_velas = 60013, nada = 60016 }
local CANTO_X, CANTO_Y = -217, -235 -- onde a imagem comeca, do canto do tile (0, 0, 7) do navio
local ANDAR_DE_CIMA = 3             -- as velas vao ate aqui
local LAMPIOES = { { 4, 3 }, { 3, 9 } }  -- por onde anda a luz dos dois lampioes de bordo
-- de: e ate:, em px ao sul do lugar; donos: o tile que segura cada peca (casco, conves, gente e velas), do canto do casco. Perto do farol
-- todas ficam a noroeste da torre, para o navio passar por tras dela.
local NO_PORTO = { { -1, 7, 7 }, { -1, 6, 6 }, { 0, 7, 6 }, { 1, 8, 4 } }
local ATOS = {
    chega = { de = 1000, ate = 0, donos = NO_PORTO, ritmo = function(k) return 1 - (1 - k) ^ 2.2, 1 - k end },
    parte = { de = 0, ate = -1400, donos = NO_PORTO, ritmo = function(k) return k ^ 2.2, math.min(1, k * 4) end },
    passa = { de = 850, ate = -1150, donos = { { 6, -2, 7 }, { 5, -2, 6 }, { 6, -2, 6 }, { 7, -2, 6 } }, ritmo = function(k) return k, 1 end },
}
local registrados = {}
local pecas, luzes, quadro, semDono = {}, {}, nil, nil
local seta, anel, cheio, seguir, marca

local function painel()
    return modules.game_interface and modules.game_interface.getMapPanel()
end

function temNavio()
    for nome in pairs(IDS) do
        if not g_resources.fileExists(PASTA .. nome .. '.png') then
            return false
        end
    end
    return true
end

local function efeito(nome)
    if not registrados[nome] then
        g_attachedEffects.registerByImage(IDS[nome], nome, PASTA .. nome, false)
        registrados[nome] = true
    end
    local e = g_attachedEffects.getById(IDS[nome])
    e:setOnTop(true)
    return e
end

local function tileEm(x, y, z)
    local p = { x = x, y = y, z = z }
    return g_map.getTile(p) or g_map.createTile(p)
end

-- O jogador esta desenhado na imagem: o de verdade some enquanto ela anda.
local function esconderJogador(sim)
    if sim and not semDono then
        local p = g_game.getLocalPlayer()
        if p then
            semDono = { dono = p, ef = efeito('nada') }
            semDono.ef:setHideOwner(true)
            p:attachEffect(semDono.ef)
        end
    elseif not sim and semDono then
        semDono.dono:detachEffect(semDono.ef)
        semDono = nil
    end
end

-- Enquanto o navio passa e chega nao ha o que o jogador fazer: a interface e os nomes somem e fica so a cena. So a opacidade muda (nada e
-- escondido de verdade), para cada janela voltar como estava, inclusive com o foco do chat.
local apagados
local function soACena(sim)
    local m = painel()
    if sim == (apagados ~= nil) or not m then
        return
    end
    if sim then
        apagados = {}
        local raiz, jogo = g_ui.getRootWidget(), m:getParent()
        for _, pai in ipairs({ raiz, jogo, m }) do
            for _, w in ipairs(pai:getChildren()) do
                if w ~= m and w ~= jogo and not w:getStyleName():find('^Abertura') and not w:recursiveGetChildById(m:getId()) then
                    apagados[w] = w:getOpacity()
                    w:setOpacity(0)
                end
            end
        end
    else
        for w, antes in pairs(apagados) do
            if not w:isDestroyed() then
                w:setOpacity(antes)
            end
        end
        apagados = nil
    end
    local opcoes = modules.client_options
    for funcao, nome in pairs({ setDrawNames = 'displayNames', setDrawHealthBars = 'displayHealth', setDrawManaBar = 'displayMana' }) do
        m[funcao](m, not sim and (not opcoes or opcoes.getOption(nome) ~= false))
    end
    legendaNoPlano(sim)
end

function tirarNavio()
    if quadro then
        removeEvent(quadro)
        quadro = nil
    end
    for _, p in ipairs(pecas) do
        p.dono:detachEffect(p.ef)
    end
    for _, l in ipairs(luzes) do
        if l.dono then
            l.dono:detachEffect(l.ef)
        end
    end
    pecas, luzes = {}, {}
    esconderJogador(false)
    soACena(false)
end

-- As camadas de uma pessoa: o corpo e, no jogador, o equipamento por cima (o mesmo paperdoll do jogo).
local function camadas(g)
    if g.look ~= 0 then
        return { g.look }
    end
    local p = g_game.getLocalPlayer()
    local t = { p:getOutfit().type }
    for _, c in ipairs(p:getPaperdolls() or {}) do
        t[#t + 1] = c:getId()
    end
    return t
end

function mostrarNavio(d)
    local ato, m = ATOS[d.ato], painel()
    if not ato then -- "some": os tiles do navio ja chegaram, ou a cena cortou
        scheduleEvent(tirarNavio, 60)
        return
    end
    tirarNavio()
    if not m or not temNavio() then
        return
    end
    local function prender(i, ef, px, py)
        local o = ato.donos[i]
        local t = tileEm(d.x + o[1], d.y + o[2], o[3])
        local sobe = (7 - o[3]) * PX -- cada andar e desenhado um tile para cima e para a esquerda
        t:attachEffect(ef)
        pecas[#pecas + 1] = { ef = ef, dono = t, x = px - o[1] * PX + sobe, y = py - o[2] * PX + sobe }
    end
    prender(1, efeito('navio_casco'), CANTO_X, CANTO_Y)
    prender(2, efeito('navio_conves'), CANTO_X, CANTO_Y)
    for _, g in ipairs(type(d.gente) == 'table' and d.gente or {}) do
        if type(g) == 'table' then
            esconderJogador(g.look == 0 or semDono ~= nil)
            for _, look in ipairs(camadas(g)) do
                local ef = AttachedEffect.create(look, ThingCategoryCreature)
                ef:setDirection(g.dir or 3)
                ef:setOnTop(true)
                prender(3, ef, (g.x - 1) * PX, (g.y - 1) * PX)
            end
        end
    end
    prender(4, efeito('navio_velas'), CANTO_X, CANTO_Y)
    for _, l in ipairs(LAMPIOES) do
        local ef = efeito('nada')
        ef:setLight({ color = 207, intensity = 6 })
        luzes[#luzes + 1] = { ef = ef, x = d.x + l[1], y = d.y + l[2] }
    end
    m:lockVisibleFloor(ANDAR_DE_CIMA)
    soACena(d.ato ~= 'parte')
    if (d.parado or 0) > 0 then -- o servidor ja o prende; aqui as teclas nao viram aviso de "nao e possivel"
        g_game.getLocalPlayer():lockWalk(d.parado)
        for _, ms in ipairs({ 60, 250, 500 }) do -- e o do passo que ja estava a caminho
            scheduleEvent(function() modules.game_textmessage.clearMessages() end, ms)
        end
    end
    local inicio, dura = g_clock.millis(), math.max(1, d.ms or 6000)
    local function passo()
        local k = math.min(1, (g_clock.millis() - inicio) / dura)
        local feito, balanco = ato.ritmo(k)
        local y = ato.de + (ato.ate - ato.de) * feito + math.sin(k * 18) * 2.5 * balanco
        for _, p in ipairs(pecas) do
            p.ef:setOffset(-p.x, -math.floor(p.y + y + 0.5))
        end
        local mudou = false
        for _, l in ipairs(luzes) do
            local ty = l.y + math.floor(y / PX + 0.5)
            if ty ~= l.em then
                if l.dono then
                    l.dono:detachEffect(l.ef)
                end
                l.em, l.dono = ty, tileEm(l.x, ty, 6)
                l.dono:attachEffect(l.ef)
                mudou = true
            end
        end
        if mudou then
            m:lockVisibleFloor(ANDAR_DE_CIMA) -- refaz a lista de tiles a vista: a luz mudou de dono
        end
        if k < 1 then
            quadro = scheduleEvent(passo, 10)
        else
            quadro = nil
            if d.ato == 'parte' then
                tirarNavio()
            end
        end
    end
    passo()
end

-- O mapa da cena: a agua do andar de baixo sem a sombra de andar e as velas sempre a vista.
function vistaDaCena(sim)
    local m = painel()
    if not m then
        return
    end
    if sim then
        m:setShadowFloorIntensity(0)
        m:lockVisibleFloor(ANDAR_DE_CIMA)
    else
        local opcao = modules.client_options and tonumber(modules.client_options.getOption('shadowFloorIntensity')) or 100
        m:setShadowFloorIntensity(1 - opcao / 100)
        m:unlockVisibleFloor()
    end
end

-- ---------------------------------------------------------------- a marca do alvo
-- Seta em cima do objeto e anel no tile onde parar. Ficam por cima do mapa: aparecem tambem no escuro.
local QUADROS, ANEL_W, ANEL_H = 24, 80, 52
local enchendo

function tirarMarca()
    if seguir then
        removeEvent(seguir)
        seguir = nil
    end
    marca, enchendo = nil, nil
    if seta then
        seta:hide()
        anel:hide()
        cheio:hide()
    end
end

local function centro(m, pos, w, larg, alt, dx, dy)
    local r = m:getTileRect(pos)
    if not r or r.width <= 0 then
        w:hide()
        return
    end
    local f = r.width / PX
    w:setSize({ width = math.floor(larg * f), height = math.floor(alt * f) })
    w:setPosition({ x = math.floor(r.x + r.width / 2 + (dx - larg / 2) * f), y = math.floor(r.y + r.height / 2 + (dy - alt / 2) * f) })
    w:show()
end

local function desenharMarca()
    local m, p = painel(), g_game.getLocalPlayer()
    if not m or not p or not marca then
        return tirarMarca()
    end
    local t = g_clock.millis()
    local pulsa = math.sin(t / 260)
    -- o objeto pende 0,577 px para a esquerda por px de altura (camera do jogo)
    centro(m, marca.alvo, seta, 56, 48, -0.577 * marca.alto + 4, 24 - marca.alto - 34 + pulsa * 5)
    local pos = p:getPosition()
    local eu = enchendo and { x = pos.x, y = pos.y, z = pos.z } or marca.onde
    centro(m, eu, anel, ANEL_W, ANEL_H, 0, 18)
    anel:setOpacity(0.65 + 0.35 * pulsa)
    if enchendo then
        local k = math.min(QUADROS - 1, math.floor((t - enchendo.de) / enchendo.ms * QUADROS))
        cheio:setImageClip({ x = k * ANEL_W, y = 0, width = ANEL_W, height = ANEL_H })
        centro(m, eu, cheio, ANEL_W, ANEL_H, 0, 18)
    else
        cheio:hide()
    end
end

function mostrarMarca(d)
    tirarMarca()
    if not d.x or not seta or not painel() then
        return
    end
    marca = { alvo = { x = d.x, y = d.y, z = d.z }, onde = { x = d.ax or d.x, y = d.ay or d.y, z = d.z }, alto = d.alto or 64 }
    seguir = cycleEvent(desenharMarca, 20)
    desenharMarca()
end

function encherMarca(d)
    enchendo = marca and (d.ms or 0) > 0 and { de = g_clock.millis(), ms = d.ms } or nil
end

function criarMarca()
    local m = painel()
    if m and not seta then
        anel = g_ui.createWidget('AberturaAnel', m)
        cheio = g_ui.createWidget('AberturaAnelCheio', m)
        seta = g_ui.createWidget('AberturaSeta', m)
    end
end

function destruirMarca()
    tirarMarca()
    for _, w in pairs({ seta, anel, cheio }) do
        if not w:isDestroyed() then
            w:destroy()
        end
    end
    seta, anel, cheio = nil, nil, nil
end
