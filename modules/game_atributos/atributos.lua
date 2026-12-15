-- Janela de atributos e perícias do personagem. Tecla P (Opções > Teclas; com o chat ligado, Ctrl+Shift+A), botão no painel do
-- inventário e no menu Personagem. No HUD do PC fica à esquerda do painel do inventário (ou no canto superior direito, se ele
-- estiver fechado).
-- Dados: o cliente (nível, vida, mana, velocidade e perícias), a carga do game_inventario (opcode 127, a mesma do inventário) e o
-- servidor, pelo opcode estendido 137 v1 (poder médio,
-- ataque, armadura, resistência mágica, proteção, regeneração e o que vem das peças; datapack lib/core/atributos_janela.lua). Só mostra:
-- nenhuma conta do jogo muda aqui.

local OPCODE = 137
local MARGEM = 6
local janela = nil
local botao = nil
local dados = nil
local pedidoEvento = nil
local pinturaEvento = nil

local PERICIAS = {
    { 'nivelMagico', 'Magic Level' },
    { Skill.Fist, 'Fist Fighting' },
    { Skill.Club, 'Club Fighting' },
    { Skill.Sword, 'Sword Fighting' },
    { Skill.Axe, 'Axe Fighting' },
    { Skill.Distance, 'Distance Fighting' },
    { Skill.Shielding, 'Shielding' },
    { Skill.Fishing, 'Fishing' },
}

-- ------------------------------------------------------------------ servidor

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, '1 ' .. texto)
    end
end

local function painelDoInventarioAberto()
    local inv = modules.game_inventario
    return inv and inv.painelAberto and inv.painelAberto()
end

-- Pede o resumo ao servidor (no máximo um pedido a cada 250 ms), se alguém vai mostrar.
function pedir(forcar)
    if not forcar and not ((janela and janela:isVisible()) or painelDoInventarioAberto()) then
        return
    end
    if pedidoEvento then
        return
    end
    pedidoEvento = scheduleEvent(function()
        pedidoEvento = nil
        enviar('pedir')
    end, 250)
end

-- ------------------------------------------------------------------ formatação

local function milhar(n)
    local s = tostring(math.floor((n or 0) + 0.5))
    local negativo = s:sub(1, 1) == '-'
    if negativo then
        s = s:sub(2)
    end
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')
    return (negativo and '-' or '') .. r
end

local function decimal(v, casas)
    local s = string.format('%.' .. (casas or 1) .. 'f', v or 0)
    s = s:gsub('%.?0+$', '')
    return (s:gsub('%.', ','))
end

local function pct(v)
    return decimal(v or 0, 1) .. '%'
end

local function sinal(v, sufixo)
    v = v or 0
    return (v > 0 and '+' or '') .. decimal(v, 1) .. (sufixo or '')
end

-- pontos-base do motor (10000 = 100%)
local function base(v)
    return pct((v or 0) / 100)
end

-- ------------------------------------------------------------------ conteúdo

local function linhas(player)
    local d = dados or {}
    local tem = dados ~= nil
    -- da classe e das peças do Albion (só com comida; a vida das peças só fora de combate) mais a das peças antigas (sempre)
    local function regeneracao(nome, pecas, classe, albion, foraDeCombate)
        if not tem or (pecas == nil and classe == nil) then
            return { nome, '-' }
        end
        local total = (pecas or 0) + (classe or 0) + (albion or 0)
        local dica = tr('Com comida, da classe: %s/s. Das peças: %s/s', decimal(classe or 0, 2), decimal((albion or 0) + (pecas or 0), 2))
        return { nome, decimal(total, 2) .. '/s', dica .. (foraDeCombate and tr(' (a das peças só fora de combate).') or '.') }
    end
    local function srv(valor, formato)
        if not tem or valor == nil then
            return '-'
        end
        return formato and formato(valor) or tostring(valor)
    end
    -- carga do jogo: a do servidor (opcode 127, a mesma do inventário); a capacidade do motor não é a do jogo
    local inv = modules.game_inventario
    local c = inv and inv.cargaRecebida and inv.cargaRecebida()
    local carga, cargaDica = '-', nil
    if c and c.cap > 0 then
        local pctCarga = math.floor(100 * c.peso / c.cap)
        carga = pctCarga .. '%'
        cargaDica = tr('Carga: %d de %d.', math.floor(c.peso / 100), math.floor(c.cap / 100)) ..
            (pctCarga > 100 and ('\n' .. tr('Velocidade: %d%%', c.velocidade or 100)) or '')
    end
    local grupos = {
        { 'Geral', {
            { 'Nível', milhar(player:getLevel()) },
            { 'Experiência', player:getLevelPercent() .. '%', tr('%s pontos de experiência', milhar(player:getExperience())) },
            { 'Poder médio', srv(d.pi, function(v) return v > 0 and milhar(v) or '-' end),
              tr('Média do poder das peças de combate equipadas. Só informa: cada peça usa o próprio poder.') },
        } },
        { 'Recursos', {
            { 'Vida', milhar(player:getHealth()) .. ' / ' .. milhar(player:getMaxHealth()) },
            regeneracao('Regeneração de vida', d.regen_vida, d.regen_vida_classe, d.regen_vida_pecas, true),
            { 'Mana', milhar(player:getMana()) .. ' / ' .. milhar(player:getMaxMana()) },
            regeneracao('Regeneração de mana', d.regen_mana, d.regen_mana_classe, d.regen_energia_pecas),
        } },
        { 'Combate', {
            { 'Ataque da arma', srv(d.ataque, milhar),
              tr('Dano de cada golpe da arma, com a maestria e o bônus da perícia da classe (antes da defesa do alvo).') },
            { 'Poder de habilidade', srv(d.poder, function(v) return milhar(v) .. '%' end),
              tr('Multiplica o poder das magias: 100%% é o poder da magia, 120%% dá 20%% a mais.') },
            { 'Maestria', srv(d.maestria, function(v) return '+' .. milhar(v) end),
              tr('Poder que a perícia da classe soma a cada peça, menos o escudo e o livro defensivo (no T5 ao T8, mais o modificador de maestria da peça).') },
            { 'Bônus da perícia', srv(d.pericia_pct, function(v) return sinal(v, '%') end),
              tr('Dano a mais no golpe da arma e no poder das magias: 1%% por nível da perícia da classe (Armas, Pontaria ou Nível Mágico) acima de 10 (de 0 no Nível Mágico), até +100%%.') },
            { 'Maestria do escudo', srv(d.maestria_escudo, function(v) return '+' .. milhar(v) end),
              tr('Poder que a perícia Escudo soma ao escudo ou ao livro defensivo. A perícia sobe com os golpes recebidos com eles na mão.') },
            { 'Dano de ataque', srv(d.bonus_ataque_fisico, function(v)
                return sinal(v, '%') .. ' / ' .. sinal(d.bonus_ataque_magico, '%') end),
              tr('Bônus do peitoral no golpe da arma: físico / mágico (cajados).') },
            { 'Dano de habilidade', srv(d.bonus_hab_fisica, function(v)
                return sinal(v, '%') .. ' / ' .. sinal(d.bonus_hab_magica, '%') end),
              tr('Bônus do peitoral nas magias: físicas (Guerreiro e Arqueiro) / mágicas (Feiticeiro e Clérigo).') },
            { 'Cura causada', srv(d.bonus_cura, function(v) return sinal(v, '%') end), tr('Bônus do peitoral nas magias de cura.') },
            { 'Duração de controle', srv(d.duracao_controle_monstros, function(v)
                return sinal(v, '%') .. ' / ' .. sinal(d.duracao_controle_jogadores, '%') end),
              tr('Lentidão, imobilização e atordoamento que você aplica duram mais: contra monstros / contra jogadores.') },
            { 'Ataques por segundo', srv(d.ataques_s, function(v) return decimal(v, 2) end) },
            { 'Alcance', srv(d.alcance, function(v) return v > 0 and tr('%d quadrados', v) or '-' end) },
            { 'Chance de crítico', srv(d.critico_chance, base) },
            { 'Dano crítico', srv(d.critico_dano, function(v) return sinal(v / 100, '%') end) },
            { 'Roubo de vida', srv(d.roubo_chance, function(v) return base(v) .. ' (' .. base(d.roubo_qtd) .. ')' end),
              tr('Chance de roubar vida a cada golpe e quanto do dano volta como vida.') },
        } },
        { 'Defesa', {
            { 'Armadura', srv(d.armadura, milhar),
              tr('Reduz o dano físico recebido: passa %s%% do golpe.', d.passa_fisico and decimal(d.passa_fisico, 1) or '-') },
            { 'Resistência mágica', srv(d.resistencia_magica, milhar),
              tr('Reduz o dano mágico recebido: passa %s%% do golpe.', d.passa_magico and decimal(d.passa_magico, 1) or '-') },
            { 'Resistência a controle', srv(d.resistencia_controle, function(v) return milhar(math.floor(v + 0.5)) end),
              tr('Encurta a lentidão, a imobilização e o atordoamento que você sofre de jogadores: dura 100 / (100 + resistência).') },
            { 'Proteção', srv(d.protecao, function(v) return sinal(v, '%') end), tr('Reduz o dano recebido de todos os tipos.') },
            { 'Chance de bloqueio', srv(d.bloqueio, function(v) return sinal(v, '%') end),
              tr('Do escudo ou do livro defensivo: chance de zerar um ataque básico recebido (golpe de arma, flecha, cajado ou o ataque físico de um monstro). Magia nunca é bloqueada.') },
        } },
        { 'Utilidade', {
            { 'Velocidade', milhar(player:getSpeed()) },
            { 'Carga', carga, cargaDica },
            { 'Ameaça', srv(d.ameaca, function(v) return sinal(v, '%') end), tr('Do escudo, como no Albion. Ainda não muda o alvo dos monstros.') },
            { 'Redução de conjuração', srv(d.reducao_conjuracao, function(v) return sinal(v, '%') end),
              tr('Do livro, como no Albion. As magias daqui não têm tempo de conjuração.') },
        } },
    }
    local pecas = {}
    if tem then
        if (d.vida_pecas or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Vida máxima', sinal(d.vida_pecas) }
        end
        if (d.energia_pecas or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Mana máxima', sinal(d.energia_pecas) }
        end
        if (d.regen_vida_bonus or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Bônus de regeneração de vida', sinal(d.regen_vida_bonus, '%') }
        end
        if (d.regen_energia_bonus or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Bônus de regeneração de mana', sinal(d.regen_energia_bonus, '%') }
        end
        if (d.vida_pct or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Vida máxima', sinal(d.vida_pct, '%') }
        end
        if (d.mana_pct or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Mana máxima', sinal(d.mana_pct, '%') }
        end
        if (d.velocidade_pecas or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Velocidade', sinal(d.velocidade_pecas) }
        end
        if (d.carga_pct or 0) ~= 0 then
            pecas[#pecas + 1] = { 'Carga', sinal(d.carga_pct, '%') } -- bolsa de carga
        end
    end
    if #pecas > 0 then
        table.insert(grupos, 5, { 'Bônus das peças', pecas })
    end
    return grupos
end

local function pintarPericias(lista, player)
    local g = g_ui.createWidget('AtributosGrupo', lista)
    g:getChildById('nome'):setText(tr('Perícias'))
    for _, p in ipairs(PERICIAS) do
        local nivel, porcento, baseNivel
        if p[1] == 'nivelMagico' then
            nivel, porcento, baseNivel = player:getMagicLevel(), player:getMagicLevelPercent(), player:getBaseMagicLevel()
        else
            nivel, porcento, baseNivel = player:getSkillLevel(p[1]), player:getSkillLevelPercent(p[1]), player:getSkillBaseLevel(p[1])
        end
        local w = g_ui.createWidget('AtributosPericia', lista)
        w:getChildById('nome'):setText(tr(p[2]))
        local valor = w:getChildById('valor')
        valor:setText(tostring(nivel))
        if baseNivel and nivel ~= baseNivel then
            valor:setColor(nivel > baseNivel and '#7be08a' or '#ff7a5a')
            w:setTooltip(tr('Base %d, bônus %s', baseNivel, sinal(nivel - baseNivel)))
        else
            w:setTooltip(tr('%d%% até o próximo nível', porcento or 0))
        end
        local trilho = w:getChildById('trilho')
        local cheio = trilho:getChildById('cheio')
        local largura = math.floor((trilho:getWidth() - 2) * math.max(0, math.min(100, porcento or 0)) / 100)
        cheio:setWidth(largura)
        cheio:setVisible(largura > 0)
    end
end

function pintar()
    if not (janela and janela:isVisible()) then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player or not g_game.isOnline() then
        return
    end
    local lista = janela:getChildById('lista')
    local rolagem = janela:getChildById('barra'):getValue()
    lista:destroyChildren()
    for _, grupo in ipairs(linhas(player)) do
        local g = g_ui.createWidget('AtributosGrupo', lista)
        g:getChildById('nome'):setText(tr(grupo[1]))
        for _, l in ipairs(grupo[2]) do
            local w = g_ui.createWidget('AtributosLinha', lista)
            w:getChildById('nome'):setText(tr(l[1]))
            w:getChildById('valor'):setText(l[2])
            if l[3] then
                w:setTooltip(l[3])
            end
        end
    end
    pintarPericias(lista, player)
    -- a largura das barras das perícias só existe depois do layout
    addEvent(function()
        if janela and janela:isVisible() then
            for _, w in ipairs(lista:getChildren()) do
                local trilho = w:getChildById('trilho')
                local cheio = trilho and trilho:getChildById('cheio')
                if cheio and cheio:getWidth() > trilho:getWidth() then
                    cheio:setWidth(trilho:getWidth() - 2)
                end
            end
            janela:getChildById('barra'):setValue(rolagem)
        end
    end)
end

local function pintarDepois()
    if pinturaEvento or not (janela and janela:isVisible()) then
        return
    end
    pinturaEvento = scheduleEvent(function()
        pinturaEvento = nil
        pintar()
    end, 120)
end

-- O game_inventario avisa quando a carga muda (opcode 127).
function cargaMudou()
    pintarDepois()
end

-- ------------------------------------------------------------------ abrir, fechar e posição

function reposicionar()
    if not janela then
        return
    end
    local raiz = janela:getParent()
    local topo = modules.client_topmenu and modules.client_topmenu.getTopMenu()
    local margemTopo = MARGEM + 46
    if topo and topo:isVisible() then
        margemTopo = math.max(MARGEM, topo:getY() + topo:getHeight() - raiz:getY() + MARGEM)
    end
    local direita = MARGEM
    if painelDoInventarioAberto() then
        local painel = modules.game_inventario.painelDoInventario()
        direita = MARGEM + painel:getWidth() + 2
    end
    janela:setMarginTop(margemTopo)
    janela:setMarginRight(direita)
    local inv = modules.game_inventario
    janela:setMarginBottom(inv and inv.margemDeBaixoDaDireita and inv.margemDeBaixoDaDireita(janela:getWidth(), direita) or MARGEM)
end

local function pintarBotoes(ligado)
    if botao then
        botao:setOn(ligado)
    end
    local inv = modules.game_inventario
    if inv and inv.pintarBotaoAtributos then
        inv.pintarBotaoAtributos(ligado)
    end
end

-- A janela, se estiver aberta (o painel do inventário põe as bolsas soltas à esquerda dela).
function janelaVisivel()
    return janela and janela:isVisible() and janela or nil
end

function fechar()
    if janela and janela:isVisible() then
        janela:hide()
        pintarBotoes(false)
    end
end

function abrir()
    if not (janela and g_game.isOnline()) then
        return
    end
    reposicionar()
    janela:show()
    janela:raise()
    pintarBotoes(true)
    pintar()
    pedir(true)
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

-- HUD ligado ou desligado (game_hud): só muda o lugar.
function modo(sim)
    reposicionar()
end

-- ------------------------------------------------------------------ eventos

local function aoReceber(protocolo, opcode, msg)
    if type(msg) ~= 'table' or msg.acao ~= 'atributos' then
        return
    end
    dados = msg
    local inv = modules.game_inventario
    if inv and inv.definirPoderMedio then
        inv.definirPoderMedio(tonumber(msg.pi))
    end
    pintarDepois()
end

local function aoMudarPeca()
    pedir()
    pintarDepois()
end

local function aoEntrar()
    dados = nil
    -- o poder médio do painel do inventário vem daqui, mesmo com a janela fechada
    scheduleEvent(function()
        pedir(true)
    end, 1200)
end

local function aoSair()
    fechar()
    dados = nil
end

local SINAIS_JOGADOR = {
    onInventoryChange = aoMudarPeca,
    onSkillChange = pintarDepois,
    onBaseSkillChange = pintarDepois,
    onMagicLevelChange = pintarDepois,
    onBaseMagicLevelChange = pintarDepois,
    onHealthChange = pintarDepois,
    onManaChange = pintarDepois,
    onLevelChange = pintarDepois,
    onSpeedChange = pintarDepois,
    onFreeCapacityChange = pintarDepois,
}

function init()
    g_ui.importStyle('atributos')
    janela = g_ui.createWidget('AtributosJanela', modules.game_interface.getRootPanel())
    janela:addAnchor(AnchorTop, 'parent', AnchorTop)
    janela:addAnchor(AnchorRight, 'parent', AnchorRight)
    janela:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    janela:getChildById('titulo'):setText(tr('Atributos'))
    janela:getChildById('fechar').onClick = fechar
    janela:getChildById('fechar'):setTooltip(tr('Fechar (P)'))
    janela.onEscape = fechar
    janela.onMousePress = function(w)
        w:raise()
        return true
    end
    reposicionar()
    botao = modules.client_topmenu.addRightGameToggleButton('atributosButton', tr('Atributos e perícias (P)'),
        '/modules/game_hud/images/icones/atributos', alternar)
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(LocalPlayer, SINAIS_JOGADOR)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    Keybind.new('Windows', 'Mostrar/esconder atributos', { [CHAT_MODE.ON] = 'Ctrl+Shift+A', [CHAT_MODE.OFF] = 'P' }, '')
    Keybind.bind('Windows', 'Mostrar/esconder atributos', { { type = KEY_DOWN, callback = alternar } })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    Keybind.delete('Windows', 'Mostrar/esconder atributos')
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    disconnect(LocalPlayer, SINAIS_JOGADOR)
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    for _, e in ipairs({ pedidoEvento, pinturaEvento }) do
        removeEvent(e)
    end
    pedidoEvento, pinturaEvento = nil, nil
    if botao then
        botao:destroy()
        botao = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
end
