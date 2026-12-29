-- Livro de magias do FUSIONTSU. Servidor: datapack lib/core/livro_magias.lua, opcode estendido 125 (contrato v1 em
-- docs/protocolo.md do repositorio mmo-jjk).
--
-- Cliente -> servidor (texto ASCII com prefixo de versao "1 "):
--   "1 pedir"                   sincroniza livro, barra e builds
--   "1 barra a b c d e f"       pede a barra inteira (6 posicoes, "-" = vazio)
--   "1 salvar n" / "1 aplicar n" grava a barra na build n (1 a 3) / troca a barra pela build n
--   "1 detalhe id"              pede os detalhes da magia (janela ao olhar a magia: Shift + clique ou o botao Detalhes)
--   "1 conjurar id [x y z]"     conjura a magia (o servidor valida barra, equipamento, mana e recarga); x y z e o ponto da
--                               mira, nas magias de area que caem no chao (campo mira do estado)
-- Servidor -> cliente (JSON Latin-1): acao "estado" (retrato completo), "pendente" (troca com espera),
-- "conjurada" (inicia a recarga) e "recusa" (motivo + mensagem). Livro de 16 (etapa 6): "requisitos" (requisito -> bool,
-- depois de equipar: apaga as magias que pedem escudo), "preparo" (id, ms: barra de preparo, que some ao andar; ms 0 = cortada),
-- "efeito" (id, ms, nome, mana_pct: magia agindo sobre o jogador, no HUD) e "alvo" (id, ms: o Provocar trocou o alvo).
-- XP de magia (11/12/2026, no lugar do aprimoramento com Fragmentos): cada magia do "estado" e a "conjurada" trazem nivel,
-- xp, xp_nivel (XP do comeco do nivel) e xp_proximo (do proximo; 0 no nivel maximo); "detalhe" traz tambem xp_por_uso,
-- so_em_combate, bonus_pct, recarga_pct e niveis (nivel, xp, dano, cura e recarga_ms de cada nivel, com o jogador de agora).
--
-- Regras que a interface mostra (quem decide e o servidor): 6 espacos, os 5 primeiros so de magias comuns e o ultimo so da
-- Suprema (livro de 16 magias por classe, 10/12/2026), troca na hora em qualquer lugar, ate em combate (desde 04/12/2026),
-- recarga de 60 s compartilhada entre as Supremas e 1 s entre duas magias. As Supremas sao escolhidas pelo jogador nos
-- niveis que o servidor manda em supremas_niveis (acao "suprema <id>").
-- Janela: menu Personagem do HUD, botao do topo ou Ctrl+Shift+L. Barra na tela: barra.lua (pocoes em F1 e F2, magias de F3 a F8; teclas trocaveis).

local OPCODE = 125
local VERSAO = '1 '
local ESPACOS = 6

local COR_TIPO = {
    dano = '#e0603c', area = '#e08a2c', controle = '#9a6cff',
    defesa = '#4c8de0', cura = '#4cc47a', mobilidade = '#38c0c8',
}
local COR_SUPREMA = '#f2c14e'
local NOME_CLASSE = { guerreiro = 'Guerreiro', feiticeiro = 'Feiticeiro', arqueiro = 'Arqueiro', guardiao = 'Clérigo' }
local ALTURA_JANELA = 720
local PASTA_ICONES = '/images/game/magias/'

local janela, lista, botao, barraHud = nil, nil, nil, nil
local dados = nil            -- ultimo "estado" do servidor
local espacoEscolhido = nil  -- espaco da barra marcado na janela (1..6) para a proxima troca
local recargaAte = {}        -- id da magia -> g_clock.millis() em que a recarga termina
local trocaAte = 0           -- fim da espera de troca de barra (0 = sem troca pendente)
local relogio = nil
local esperando = false     -- um pedido de barra/build aguarda o proximo estado
local globalAte = 0          -- fim da recarga global (intervalo minimo entre duas magias, global_ms do servidor)
local preparo = nil          -- barra de preparo em curso: { w, inicio, fim, evento }
local detalhe = nil          -- janela de detalhes aberta: { w, id, nivel }

-- ---------------------------------------------------------------- utilidades

local function agora()
    return g_clock.millis()
end

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, VERSAO .. texto)
    end
end

local function magiaPorId(id)
    if not dados or not dados.magias or not id then
        return nil
    end
    for _, m in ipairs(dados.magias) do
        if m.id == id then
            return m
        end
    end
    return nil
end

-- JSON null vira nil: le sempre por indice de 1 a 6.
local function idNoEspaco(lista6, i)
    local v = lista6 and lista6[i]
    return type(v) == 'string' and v ~= '' and v or nil
end

-- Espacos de magia comum: os primeiros da barra. Os restantes (o ultimo) sao so da Suprema.
local function espacosComuns()
    return dados and tonumber(dados.espacos_comuns) or (ESPACOS - 1)
end

local function espacoAceita(i, m)
    if m.suprema then
        return i > espacosComuns()
    end
    return i <= espacosComuns()
end

local function barraAtual()
    local b = {}
    for i = 1, ESPACOS do
        b[i] = idNoEspaco(dados and dados.barra, i)
    end
    return b
end

local function restanteMs(id)
    local fim = recargaAte[id]
    if not fim then
        return 0
    end
    return math.max(0, fim - agora())
end

local function mensagem(texto, cor)
    if janela then
        local m = janela:getChildById('mensagem')
        m:setText(texto or '')
        m:setColor(cor or '#9fa6b2')
    end
end

local function avisoNaTela(texto)
    if texto and texto ~= '' and modules.game_textmessage then
        modules.game_textmessage.displayFailureMessage(texto)
    end
end

-- ---------------------------------------------------------------- pedidos ao servidor

local function pedirBarra(nova)
    local partes = {}
    for i = 1, ESPACOS do
        partes[i] = nova[i] or '-'
    end
    mensagem(tr('Enviando a barra...'))
    esperando = true
    enviar('barra ' .. table.concat(partes, ' '))
end

-- Coloca a magia comum no espaco escolhido, ou no primeiro vazio. A Suprema vai sempre para o ultimo espaco.
local function equipar(id)
    local m = magiaPorId(id)
    if not m then
        return
    end
    if not m.liberada then
        mensagem(tr('Essa magia ainda não foi liberada (%s).', m.liberacao_nome or ''), '#e05a4a')
        return
    end
    local b = barraAtual()
    for i = 1, ESPACOS do
        if b[i] == id then
            mensagem(tr('Essa magia já está no espaço %d.', i), '#e0a040')
            return
        end
    end
    local alvo = espacoEscolhido
    if alvo and not espacoAceita(alvo, m) then
        alvo = nil
    end
    if not alvo and m.suprema then
        alvo = espacosComuns() + 1
    end
    if not alvo then
        for i = 1, espacosComuns() do
            if not b[i] then
                alvo = i
                break
            end
        end
    end
    if not alvo then
        mensagem(tr('A barra está cheia: clique num espaço da barra para escolher qual trocar.'), '#e0a040')
        return
    end
    b[alvo] = id
    espacoEscolhido = nil
    pedirBarra(b)
end

local function remover(i)
    local b = barraAtual()
    if not b[i] then
        return
    end
    b[i] = nil
    if espacoEscolhido == i then
        espacoEscolhido = nil
    end
    pedirBarra(b)
end

-- Arrastar: da lista ou de um espaco para outro. Magia que ja esta na barra troca de lugar com a do destino.
local function soltarNoEspaco(destino, id)
    local m = magiaPorId(id)
    if not m or not m.liberada then
        return
    end
    local b = barraAtual()
    local origem
    for i = 1, ESPACOS do
        if b[i] == id then
            origem = i
        end
    end
    if origem == destino then
        return
    end
    if not espacoAceita(destino, m) then
        mensagem(m.suprema and tr('A Suprema só pode ficar no último espaço da barra.')
            or tr('O último espaço da barra é só para a Suprema.'), '#e0a040')
        return
    end
    if origem then
        b[origem] = b[destino]
    elseif m.suprema then
        for i = 1, ESPACOS do
            local outra = magiaPorId(b[i])
            if outra and outra.suprema then
                b[i] = nil
            end
        end
    end
    b[destino] = id
    espacoEscolhido = nil
    pedirBarra(b)
end

local fantasma = nil -- icone que segue o mouse enquanto a magia e arrastada
local listaPendente = false -- a lista mudou durante o arrasto: refazer ao soltar
local atualizarLista -- definida com a janela, mais abaixo

local function tirarFantasma()
    if fantasma and not fantasma:isDestroyed() then
        fantasma:destroy()
    end
    fantasma = nil
end

local function moverFantasma(pos)
    if fantasma then
        fantasma:setPosition({ x = pos.x - 24, y = pos.y - 24 })
    end
end

-- pegarId: devolve a magia que este widget leva (nil = nada para arrastar).
local function tornarArrastavel(w, pegarId)
    w:setDraggable(true)
    w.onDragEnter = function(self, pos)
        local id = pegarId()
        if not id then
            return false
        end
        self.magiaArrastada, self.arrastou = id, true
        tirarFantasma()
        fantasma = g_ui.createWidget('UIWidget', rootWidget)
        fantasma:setPhantom(true)
        fantasma:setSize({ width = 48, height = 48 })
        fantasma:setImageSource(PASTA_ICONES .. id)
        fantasma:setOpacity(0.85)
        moverFantasma(pos)
        return true
    end
    w.onDragMove = function(_, pos)
        moverFantasma(pos)
        return true
    end
    w.onDragLeave = function(self)
        self.magiaArrastada = nil
        tirarFantasma()
        -- o soltar do arrasto nao conta como clique
        addEvent(function()
            if not self:isDestroyed() then
                self.arrastou = nil
            end
            if listaPendente and not fantasma and janela and janela:isVisible() and dados then
                atualizarLista()
            end
        end)
        return true
    end
end

local function aceitarMagia(w, i)
    w.onDrop = function(_, arrastado)
        local id = arrastado and arrastado.magiaArrastada
        if not id then
            return false
        end
        soltarNoEspaco(i, id)
        return true
    end
end

-- mirar: abre a mira mesmo com um alvo selecionado (botao direito no espaco).
function conjurarEspaco(i, mirar)
    if not dados then
        return
    end
    local id = idNoEspaco(dados.barra, i)
    if not id then
        return
    end
    local falta = restanteMs(id)
    if falta > 0 then
        avisoNaTela(tr('Magia em recarga: %.1f s.', falta / 1000))
        return
    end
    if agora() < globalAte then
        return
    end
    local m = magiaPorId(id)
    local gi = modules.game_interface
    -- Magia de alvo unico (campo alvo do estado) sem inimigo selecionado: abre a mira, como as de area; o clique num inimigo
    -- seleciona ele e lanca (pedido de 02/12/2026).
    if m and m.alvo and gi.iniciarMira and not g_game.getAttackingCreature() then
        if gi.mirando(id) then
            gi.confirmarMira()
            return
        end
        gi.iniciarMira(id, function(pos)
            local tile = g_map.getTile(pos)
            local alvo = tile and tile:getTopCreature()
            -- Monstro maior que 1x1: o clique em qualquer tile da forma acha o monstro (game_monstros_grandes).
            if not alvo and g_map.getFootprintOwner then
                alvo = g_map.getFootprintOwner(pos)
            end
            if alvo and alvo ~= g_game.getLocalPlayer() and not alvo:isNpc() then
                g_game.attack(alvo)
                enviar('conjurar ' .. id)
            else
                avisoNaTela(tr('Clique num inimigo para lançar.'))
            end
        end)
        return
    end
    if not m or (m.mira or 0) <= 0 or not gi.iniciarMira then
        enviar('conjurar ' .. id)
        return
    end
    -- apertar a tecla de novo com a mira aberta lanca onde o mouse esta
    if gi.mirando(id) then
        gi.confirmarMira()
        return
    end
    local alvo = g_game.getAttackingCreature()
    if alvo and not mirar and not m.mira_sempre then
        enviar('conjurar ' .. id)
        return
    end
    gi.iniciarMira(id, function(pos)
        enviar(string.format('conjurar %s %d %d %d', id, pos.x, pos.y, pos.z))
    end)
end

function salvarBuild(n)
    mensagem(tr('Salvando a build %d...', n))
    esperando = true
    enviar('salvar ' .. n)
end

function aplicarBuild(n)
    if not dados or not dados.builds or type(dados.builds[n]) ~= 'table' then
        mensagem(tr('A build %d ainda está vazia: monte a barra e clique em Salvar.', n), '#e0a040')
        return
    end
    mensagem(tr('Pedindo a build %d...', n))
    esperando = true
    enviar('aplicar ' .. n)
end

-- ---------------------------------------------------------------- desenho

local function textoTempo(ms)
    if ms >= 10000 then
        return string.format('%d', math.ceil(ms / 1000))
    end
    return string.format('%.1f', ms / 1000)
end

-- Recarga cheia de uma magia: sem casa decimal quando e um numero redondo de segundos.
local function textoRecarga(ms)
    return ms % 1000 == 0 and tostring(math.floor(ms / 1000)) or string.format('%.1f', ms / 1000)
end

-- Icone de 64x64 da magia (tools/assets/gerar_icones_magias.py, no repositorio mmo-jjk). Devolve false se faltar o arquivo.
local temIcone = {}
local function pintarIcone(w, id)
    if temIcone[id] == nil then
        temIcone[id] = g_resources.fileExists(PASTA_ICONES .. id .. '.png')
    end
    if temIcone[id] then
        w:setImageSource(PASTA_ICONES .. id)
    end
    w:setVisible(temIcone[id])
    return temIcone[id]
end

-- ---------------------------------------------------------------- XP da magia e janela de detalhes
-- A magia sobe do nivel 1 ao nivel_max com o uso em combate (servidor: LivroMagias.ganharXp).

local function fracaoXp(m)
    local base, proximo = tonumber(m.xp_nivel) or 0, tonumber(m.xp_proximo) or 0
    if proximo <= base then
        return 1
    end
    return math.max(0, math.min(1, ((tonumber(m.xp) or 0) - base) / (proximo - base)))
end

local function textoXp(m)
    local nivel, maximo = tonumber(m.nivel) or 1, (dados and tonumber(dados.nivel_max)) or 5
    if (tonumber(m.xp_proximo) or 0) <= 0 then
        return tr('Nível %d de %d (máximo)', nivel, maximo)
    end
    return tr('Nível %d de %d  |  %d / %d XP', nivel, maximo, tonumber(m.xp) or 0, tonumber(m.xp_proximo) or 0)
end

local function pintarXp(barra, m)
    local cheio = barra:getChildById('cheio')
    cheio:setWidth(math.floor(math.max(0, barra:getWidth() - 2) * fracaoXp(m)))
    cheio:setBackgroundColor((tonumber(m.xp_proximo) or 0) <= 0 and COR_SUPREMA or '#8a7cff')
end

local function textoEfeito(n)
    local dano, cura = tonumber(n.dano) or 0, tonumber(n.cura) or 0
    if dano > 0 and cura > 0 then
        return tr('%d de dano, %d de cura', dano, cura)
    elseif dano > 0 then
        return tr('%d de dano', dano)
    elseif cura > 0 then
        return tr('%d de cura', cura)
    end
    return '-'
end

function fecharDetalhe()
    if detalhe then
        detalhe.w:destroy()
        detalhe = nil
    end
end

-- Olhar uma magia (Shift + clique na barra ou no livro, ou o botao Detalhes): abre a janela com o que o livro ja sabe e
-- pede ao servidor a tabela dos niveis, que chega na acao "detalhe".
function abrirDetalhe(id)
    local m = magiaPorId(id)
    if not m then
        return
    end
    if not detalhe then
        detalhe = { w = g_ui.createWidget('DetalheMagiaJanela', rootWidget) }
    end
    detalhe.id, detalhe.nivel = id, m.nivel
    local w = detalhe.w
    w:setText(tr('Magia: %s', m.nome or id))
    local icone = w:getChildById('icone')
    pintarIcone(icone, id)
    icone:setVisible(true)
    icone:setBorderColor(m.suprema and COR_SUPREMA or (COR_TIPO[m.tipo] or '#6a5cff'))
    w:getChildById('nome'):setText(m.nome or id)
    w:getChildById('nome'):setColor(m.suprema and COR_SUPREMA or '#ffffff')
    local tipo = m.suprema and tr('Suprema') or (m.tipo_nome or m.tipo or '')
    if m.linha_nome and m.linha_nome ~= '' then
        tipo = tipo .. '  |  ' .. m.linha_nome
    end
    -- o nivel em que a magia libera e o do personagem: escrito por extenso para nao confundir com o nivel da magia
    if m.liberacao == 'nivel' and (tonumber(m.nivel_personagem) or 0) > 0 then
        tipo = tipo .. '  |  ' .. tr('liberada no nível %d', tonumber(m.nivel_personagem))
    elseif m.liberacao_nome and m.liberacao_nome ~= '' then
        tipo = tipo .. '  |  ' .. m.liberacao_nome
    end
    w:getChildById('tipo'):setText(tipo)
    local info = string.format('%d de mana  |  recarga %s s', m.mana or 0, textoRecarga(m.recarga_ms or 0))
    if m.area and m.area ~= '' then
        info = m.area .. '  |  ' .. info
    end
    if m.requisito_nome and m.requisito_nome ~= '' then
        info = info .. '  |  ' .. tr('exige') .. ' ' .. m.requisito_nome
    end
    w:getChildById('info'):setText(info)
    w:getChildById('desc'):setText(m.descricao or '')
    w:getChildById('nivelTexto'):setText(textoXp(m))
    w:getChildById('comoSobe'):setText(tr('Carregando os níveis...'))
    w:getChildById('rodape'):setText('')
    w:getChildById('tabela'):destroyChildren()
    -- a barra de XP so tem largura depois do layout
    addEvent(function()
        if detalhe and detalhe.w == w then
            pintarXp(w:getChildById('xp'), m)
        end
    end)
    w:show()
    w:raise()
    w:focus()
    enviar('detalhe ' .. id)
end

-- Resposta "detalhe": XP da magia e os niveis com o dano e a cura do jogador agora.
local function preencherDetalhe(d)
    if not detalhe or detalhe.id ~= d.id then
        return
    end
    local m = magiaPorId(d.id)
    if m then
        m.nivel, m.xp, m.xp_nivel, m.xp_proximo = d.nivel, d.xp, d.xp_nivel, d.xp_proximo
    end
    detalhe.nivel = d.nivel
    local w = detalhe.w
    w:getChildById('nivelTexto'):setText(textoXp(d))
    addEvent(function()
        if detalhe and detalhe.w == w then
            pintarXp(w:getChildById('xp'), d)
        end
    end)
    local como = d.so_em_combate and tr('Ganha %d de XP a cada uso em combate.', tonumber(d.xp_por_uso) or 0)
        or tr('Ganha %d de XP a cada uso.', tonumber(d.xp_por_uso) or 0)
    como = como .. ' ' .. tr('Cada nível dá +%d%% de dano e cura; nas magias sem dano nem cura, a recarga cai %d%%.',
        tonumber(d.bonus_pct) or 0, tonumber(d.recarga_pct) or 0)
    w:getChildById('comoSobe'):setText(como)
    local tabela = w:getChildById('tabela')
    tabela:destroyChildren()
    local atual = tonumber(d.nivel) or 1
    for _, n in ipairs(d.niveis or {}) do
        local linha = g_ui.createWidget('DetalheMagiaLinha', tabela)
        local nivel = tonumber(n.nivel) or 1
        linha:setOn(nivel == atual)
        local cor = nivel == atual and '#f2c14e' or (nivel < atual and '#c8ccd4' or '#9fa6b2')
        local textos = {
            nivel = tr('Nível %d', nivel), xp = tostring(tonumber(n.xp) or 0), efeito = textoEfeito(n),
            recarga = textoRecarga(tonumber(n.recarga_ms) or 0) .. ' s',
        }
        for campo, texto in pairs(textos) do
            local rotulo = linha:getChildById(campo)
            rotulo:setText(texto)
            rotulo:setColor(cor)
        end
    end
    w:getChildById('rodape'):setText(tr('Dano e cura antes da defesa do alvo, com a sua arma, equipamento e nível de agora.'))
end

-- comTecla: espaco da barra na tela (so o icone; o nome fica na dica). Sem ele: espaco da janela, com o nome embaixo.
local function pintarEspaco(w, i, m, comTecla)
    local nome = w:getChildById('nome')
    local icone = w:getChildById('icone')
    local tempo = w:getChildById('tempo')
    if comTecla then
        w:getChildById('tecla'):setText(teclaDaMagia(i))
        w:getChildById('tecla'):setVisible(teclaDaMagia(i) ~= '')
    else
        w:getChildById('tecla'):setText(tostring(i))
    end
    if m then
        local desenhado = pintarIcone(icone, m.id)
        -- A quebra automatica corta palavra no meio: nome comprido quebra no ultimo espaco.
        nome:setText(#m.nome > 12 and (m.nome:gsub('^(.+) (%S+)$', '%1'..string.char(10)..'%2')) or m.nome)
        nome:setVisible(not comTecla or not desenhado)
        if not comTecla then
            nome:setMarginTop(66)
            nome:setMarginBottom(-34)
        end
        nome:setColor(m.suprema and COR_SUPREMA or '#ffffff')
        w:setBorderColor(m.suprema and COR_SUPREMA or (COR_TIPO[m.tipo] or '#6a5cff'))
        -- sem o equipamento que a magia pede (a linha do Escudo sem escudo na mao): apagada, com o motivo na dica
        local semRequisito = m.requisito_ok == false
        icone:setOpacity(semRequisito and 0.3 or 1)
        w:setTooltip((semRequisito and (tr('Precisa de: %s', m.requisito_nome or '') .. '\n') or '') ..
            string.format('%s\n%s  |  %d de mana  |  recarga %s s\n%s\n%s', m.nome, m.tipo_nome or '',
            m.mana or 0, textoRecarga(m.recarga_ms or 0), textoXp(m), m.descricao or '') ..
            ((m.mira or 0) > 0 and ('\n' .. (m.mira_sempre and tr('Clique no chão para lançar.') or
                tr('Sem alvo, clique no chão para lançar (botão direito sempre abre a mira).'))) or '') ..
            '\n' .. tr('Shift + clique: detalhes da magia.'))
        local falta = restanteMs(m.id)
        tempo:setVisible(falta > 0)
        tempo:setText(falta > 0 and textoTempo(falta) or '')
    else
        icone:setVisible(false)
        nome:setVisible(true)
        nome:setMarginTop(0)
        nome:setMarginBottom(0)
        local daSuprema = i > espacosComuns()
        nome:setText(daSuprema and tr('Suprema') or tr('vazio'))
        nome:setColor(daSuprema and '#a08a4a' or '#7a7f88')
        w:setBorderColor(daSuprema and (COR_SUPREMA .. '60') or '#6a5cff60')
        w:setTooltip('')
        tempo:setVisible(false)
    end
end

local function atualizarHud()
    if not barraHud then
        return
    end
    -- antes de pintar: mudar a visibilidade reaplica o estilo e apagaria as cores
    mostrarBarra(g_game.isOnline() and dados ~= nil)
    atualizarPocoes()
    for i = 1, ESPACOS do
        local id = idNoEspaco(dados and dados.barra, i)
        pintarEspaco(barraHud:getChildById('espaco' .. i), i, magiaPorId(id), true)
    end
end

local function atualizarTroca()
    if not janela then
        return
    end
    local rotulo = janela:getChildById('troca')
    local falta = trocaAte - agora()
    if falta > 0 then
        rotulo:setText(tr('Trocando a barra em %.1f s (não entre em combate).', falta / 1000))
        rotulo:setColor('#e0a040')
    else
        rotulo:setText(tr('Arraste a magia para o espaço. A troca vale na hora, até em combate. Máximo de 1 Suprema.'))
        rotulo:setColor('#9fa6b2')
    end
end

local function atualizarBuilds()
    for n = 1, 3 do
        local linha = janela:getChildById('build' .. n)
        local b = dados and dados.builds and dados.builds[n]
        local nomes = {}
        if type(b) == 'table' then
            for i = 1, ESPACOS do
                local m = magiaPorId(idNoEspaco(b, i))
                if m then
                    nomes[#nomes + 1] = m.nome
                end
            end
        end
        local resumo = linha:getChildById('resumo')
        if type(b) ~= 'table' then
            resumo:setText(tr('vazia'))
            resumo:setColor('#7a7f88')
        else
            resumo:setText(#nomes > 0 and table.concat(nomes, ', ') or tr('(sem magias)'))
            resumo:setColor('#c8ccd4')
        end
        linha:getChildById('aplicar'):setEnabled(type(b) == 'table')
    end
end

local caixaSuprema = nil

local function fecharCaixaSuprema()
    if caixaSuprema then
        caixaSuprema:destroy()
        caixaSuprema = nil
    end
end

-- A escolha da Suprema nao volta atras (as outras vem nos proximos niveis de supremas_niveis): pede confirmacao.
local function confirmarSuprema(m)
    fecharCaixaSuprema()
    local sim = function()
        fecharCaixaSuprema()
        enviar('suprema ' .. m.id)
    end
    caixaSuprema = displayGeneralBox(tr('Escolher Suprema'),
        tr('Liberar a Suprema %s?\nA escolha não pode ser desfeita.', m.nome or m.id),
        { { text = tr('Escolher'), callback = sim }, { text = tr('Cancelar'), callback = fecharCaixaSuprema },
          anchor = AnchorHorizontalCenter }, sim, fecharCaixaSuprema)
end

-- Refazer a lista destroi a linha que esta sendo arrastada, e o motor nao avisa (onDragLeave) um widget destruido: o icone ficava
-- solto na tela e a magia nao caia na barra. Em combate isso acontecia a cada magia lancada (XP). Durante o arrasto, espera soltar.
function atualizarLista()
    if fantasma then
        listaPendente = true
        return
    end
    listaPendente = false
    lista:destroyChildren()
    local b = barraAtual()
    local naBarra = {}
    for i = 1, ESPACOS do
        if b[i] then
            naBarra[b[i]] = i
        end
    end
    local escolhas = tonumber(dados.supremas_escolhas) or 0
    for _, m in ipairs(dados.magias or {}) do
        local escolher = m.suprema and not m.liberada and escolhas > 0
        local linha = g_ui.createWidget('MagiaLinha', lista)
        linha:setOn(naBarra[m.id] ~= nil)
        local icone = linha:getChildById('icone')
        pintarIcone(icone, m.id)
        icone:setOpacity((m.liberada and m.requisito_ok ~= false) and 1 or 0.45)
        local tipo = linha:getChildById('tipo')
        tipo:setText(m.suprema and tr('Suprema') or (m.tipo_nome or m.tipo or ''))
        tipo:setBackgroundColor(m.suprema and COR_SUPREMA or (COR_TIPO[m.tipo] or '#6a5cff'))
        tipo:setColor(m.suprema and '#1d1d28' or '#ffffff')

        local nome = linha:getChildById('nome')
        nome:setText(m.nome or m.id)
        nome:setColor(not m.liberada and '#7a7f88' or (m.suprema and COR_SUPREMA or '#ffffff'))

        local estado
        if naBarra[m.id] then
            estado = tr('(espaço %d)', naBarra[m.id])
        elseif escolher then
            estado = tr('(disponível: clique em Escolher)')
        elseif not m.liberada then
            estado = '(' .. (m.liberacao_nome or tr('bloqueada')) .. ')'
        else
            estado = '(' .. (m.liberacao_nome or '') .. ')'
        end
        if m.efeito_pronto == false then
            estado = estado .. '  ' .. tr('[efeito em construção]')
        end
        if m.liberada and m.requisito_ok == false then
            estado = estado .. '  ' .. tr('[sem %s na mão]', (m.requisito_nome or ''):lower())
        end
        linha:getChildById('estado'):setText(estado)

        local info = string.format('%s  |  %d de mana  |  recarga %s s', m.area or '', m.mana or 0,
            textoRecarga(m.recarga_ms or 0))
        if m.linha_nome and m.linha_nome ~= '' then
            info = m.linha_nome .. '  |  ' .. info
        end
        if m.requisito_nome and m.requisito_nome ~= '' then
            info = info .. '  |  ' .. tr('exige') .. ' ' .. m.requisito_nome
        end
        linha:getChildById('info'):setText(info)
        linha:getChildById('desc'):setText(m.descricao or '')

        -- nivel da magia: sobe com o uso em combate (XP); o botao e o Shift + clique abrem os detalhes (dano por nivel)
        local det = linha:getChildById('detalhes')
        det:setText(tr('Nível %d', tonumber(m.nivel) or 1))
        det:setTooltip(textoXp(m) .. '\n' .. tr('Clique para ver os detalhes da magia (ou Shift + clique nela).'))
        det.onClick = function()
            abrirDetalhe(m.id)
        end
        pintarXp(linha:getChildById('xp'), m)
        linha.onClick = function()
            if g_keyboard.isShiftPressed() then
                abrirDetalhe(m.id)
                return true
            end
            return false
        end

        local eq = linha:getChildById('equipar')
        if escolher then
            -- Suprema a escolha: uma por nivel de supremas_niveis; a escolha nao volta atras
            eq:setText(tr('Escolher'))
            eq:setEnabled(true)
            eq.onClick = function()
                confirmarSuprema(m)
            end
        else
            eq:setEnabled(m.liberada and naBarra[m.id] == nil)
            eq.onClick = function()
                equipar(m.id)
            end
        end
        tornarArrastavel(linha, function()
            return m.liberada and m.id or nil
        end)
        linha.onDoubleClick = function()
            if m.liberada and not naBarra[m.id] then
                equipar(m.id)
            end
            return true
        end
    end
end

local function atualizarJanela()
    if not janela or not dados then
        return
    end
    for i = 1, ESPACOS do
        local w = janela:recursiveGetChildById('espaco' .. i)
        local id = idNoEspaco(dados.barra, i)
        pintarEspaco(w, i, magiaPorId(id), false)
        w:setOn(espacoEscolhido == i)
        w.onClick = function()
            if w.arrastou then
                return
            end
            if g_keyboard.isShiftPressed() and id then
                abrirDetalhe(id)
                return
            end
            espacoEscolhido = (espacoEscolhido ~= i) and i or nil
            atualizarJanela()
            if espacoEscolhido then
                mensagem(tr('Espaço %d escolhido: clique em Equipar numa magia para colocar aqui.', i))
            else
                mensagem('')
            end
        end
        local tirar = w:getChildById('tirar')
        tirar:setVisible(id ~= nil)
        tirar.onClick = function()
            remover(i)
        end
    end
    local classe = dados.classe or ''
    janela:setText(tr('Livro de magias') .. (classe ~= '' and (' - ' .. (NOME_CLASSE[classe] or classe)) or ''))
    atualizarTroca()
    atualizarBuilds()
    atualizarLista()
end

-- ---------------------------------------------------------------- relogio (recargas e espera de troca)

local function algumaRecarga()
    for id, fim in pairs(recargaAte) do
        if fim > agora() then
            return true
        end
    end
    return trocaAte > agora()
end

local function pararRelogio()
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
end

local function iniciarRelogio()
    if relogio then
        return
    end
    relogio = cycleEvent(function()
        atualizarHud()
        if janela and janela:isVisible() and dados then
            for i = 1, ESPACOS do
                pintarEspaco(janela:recursiveGetChildById('espaco' .. i), i, magiaPorId(idNoEspaco(dados.barra, i)), false)
            end
            atualizarTroca()
        end
        if not algumaRecarga() then
            pararRelogio()
            atualizarHud()
        end
    end, 100)
end

-- ---------------------------------------------------------------- barra de preparo (Disparo Pesado, Colapso do Vazio)

local function pararPreparo()
    if not preparo then
        return
    end
    if preparo.evento then
        removeEvent(preparo.evento)
    end
    if not preparo.w:isDestroyed() then
        preparo.w:destroy()
    end
    preparo = nil
end

local function pintarPreparo()
    if not preparo or preparo.w:isDestroyed() then
        return false
    end
    local total = math.max(1, preparo.fim - preparo.inicio)
    local feito = math.min(1, (agora() - preparo.inicio) / total)
    local cheio = preparo.w:getChildById('cheio')
    cheio:setWidth(math.floor((preparo.w:getWidth() - 4) * feito))
    preparo.w:getChildById('tempo'):setText(string.format('%.1f s', math.max(0, preparo.fim - agora()) / 1000))
    return feito < 1
end

-- O servidor so solta a magia se o jogador nao andar ate o fim; a barra some no primeiro passo (aoAndar).
local function iniciarPreparo(id, ms)
    pararPreparo()
    ms = tonumber(ms) or 0
    local painel = barraHud and barraHud:getParent()
    if ms <= 0 or not painel then
        return
    end
    local m = magiaPorId(id)
    local w = g_ui.createWidget('BarraPreparo', painel)
    w:getChildById('nome'):setText(m and m.nome or '')
    pintarIcone(w:getChildById('icone'), id)
    preparo = { w = w, inicio = agora(), fim = agora() + ms }
    pintarPreparo()
    preparo.evento = cycleEvent(function()
        if not pintarPreparo() then
            pararPreparo()
        end
    end, 50)
end

local function aoAndar(criatura, novaPos, velhaPos)
    if preparo and velhaPos and novaPos then
        pararPreparo()
    end
end

-- O Provocar travou o alvo no servidor: o cliente ataca quem provocou (sem isso o quadrado vermelho fica no alvo antigo).
local function atacarProvocador(id)
    local c = g_map.getCreatureById(tonumber(id) or 0)
    if c and g_game.getAttackingCreature() ~= c then
        g_game.attack(c)
    end
end

-- ---------------------------------------------------------------- respostas do servidor

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' then
        return
    end
    if d.acao == 'estado' then
        dados = d
        dados.magias = dados.magias or {}
        local t = agora()
        recargaAte = {}
        for _, m in ipairs(dados.magias) do
            if (tonumber(m.restante_ms) or 0) > 0 then
                recargaAte[m.id] = t + m.restante_ms
            end
        end
        trocaAte = (tonumber(d.troca_ms) or 0) > 0 and (t + d.troca_ms) or 0
        esperaDaPocao('vida', d.pocao_vida_ms)
        esperaDaPocao('mana', d.pocao_mana_ms)
        if janela and janela:isVisible() then -- fechada, abrir() ja refaz a lista (60 a 90 ms parados por "estado")
            atualizarJanela()
        end
        atualizarHud()
        if algumaRecarga() then
            iniciarRelogio()
        end
        if esperando and (tonumber(d.troca_ms) or 0) == 0 then
            esperando = false
            mensagem(tr('Pronto.'), '#7fd18a')
        end
        if detalhe then
            -- a janela de detalhes aberta acompanha o nivel (e fecha se a magia nao e mais da classe)
            local m = magiaPorId(detalhe.id)
            if not m then
                fecharDetalhe()
            elseif tonumber(m.nivel) ~= tonumber(detalhe.nivel) then
                enviar('detalhe ' .. detalhe.id)
            end
        end
    elseif d.acao == 'pendente' then
        trocaAte = agora() + (tonumber(d.troca_ms) or 5000)
        mensagem(tr('Troca agendada: fique fora de combate até terminar.'), '#e0a040')
        atualizarTroca()
        iniciarRelogio()
    elseif d.acao == 'conjurada' then
        local m = magiaPorId(d.id)
        local fim = agora() + (tonumber(d.recarga_ms) or 0)
        globalAte = agora() + (tonumber(d.global_ms) or 0)
        if m and m.suprema then
            -- a recarga das Supremas e compartilhada
            for _, outra in ipairs(dados.magias) do
                if outra.suprema then
                    recargaAte[outra.id] = fim
                end
            end
        elseif d.id then
            recargaAte[d.id] = fim
        end
        if m and d.xp ~= nil then
            -- XP da magia: a barra do livro e a janela de detalhes acompanham (o nivel novo chega tambem num "estado")
            m.nivel, m.xp, m.xp_nivel, m.xp_proximo = d.nivel, d.xp, d.xp_nivel, d.xp_proximo
            if janela and janela:isVisible() then
                atualizarJanela()
            end
            if detalhe and detalhe.id == d.id and tonumber(d.nivel) == tonumber(detalhe.nivel) then
                detalhe.w:getChildById('nivelTexto'):setText(textoXp(m))
                pintarXp(detalhe.w:getChildById('xp'), m)
            end
        end
        atualizarHud()
        iniciarRelogio()
    elseif d.acao == 'detalhe' then
        preencherDetalhe(d)
    elseif d.acao == 'requisitos' then
        for _, m in ipairs(dados and dados.magias or {}) do
            if m.requisito and m.requisito ~= '' and d[m.requisito] ~= nil then
                m.requisito_ok = d[m.requisito] == true
            end
        end
        atualizarHud()
        if janela and janela:isVisible() and dados then
            atualizarJanela()
        end
    elseif d.acao == 'preparo' then
        iniciarPreparo(d.id, d.ms)
    elseif d.acao == 'efeito' then
        if modules.game_hud and modules.game_hud.efeitoMagia then
            local dica = d.nome or d.id or ''
            if tonumber(d.mana_pct) then
                dica = dica .. '\n' .. tr('Suas magias custam %d%% da mana aqui.', tonumber(d.mana_pct))
            elseif d.id == 'provocar' then
                dica = dica .. '\n' .. tr('Você só pode atacar quem o provocou.')
            end
            modules.game_hud.efeitoMagia(d.id, tonumber(d.ms), dica)
        end
    elseif d.acao == 'alvo' then
        atacarProvocador(d.id)
    elseif d.acao == 'pocao' then
        esperaDaPocao(d.tipo, d.recarga_ms)
    elseif d.acao == 'pocao_efeito' then
        if modules.game_hud and modules.game_hud.efeitoPocao then
            modules.game_hud.efeitoPocao(d.tipo, tonumber(d.item), tonumber(d.efeito_ms))
        end
    elseif d.acao == 'recusa' then
        local texto = d.mensagem or d.motivo or tr('Pedido recusado.')
        if d.motivo == 'versao' then
            texto = tr('Cliente desatualizado para o livro de magias: atualize o jogo.')
        end
        if d.operacao ~= 'conjurar' then
            esperando = false
        end
        if d.operacao ~= 'conjurar' or (janela and janela:isVisible()) then
            mensagem(texto, '#e05a4a')
        end
        if d.operacao == 'conjurar' then
            avisoNaTela(texto)
        end
        if d.operacao == 'barra' or d.operacao == 'aplicar' then
            trocaAte = 0
            atualizarTroca()
        end
    end
end

-- ---------------------------------------------------------------- janela e ciclo de vida

function fechar()
    espacoEscolhido = nil
    fecharCaixaSuprema()
    if janela then
        janela:hide()
    end
    if botao then
        botao:setOn(false)
    end
end

function abrir()
    if not g_game.isOnline() or not janela then
        return
    end
    mensagem('')
    atualizarJanela()
    -- em janela baixa do cliente o livro encolhe em vez de cortar o titulo e o botao Fechar
    janela:setHeight(math.min(ALTURA_JANELA, rootWidget:getHeight() - 20))
    janela:show()
    janela:raise()
    janela:focus()
    if botao then
        botao:setOn(true)
    end
    enviar('pedir')
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

local function aoMudarNivel(jogador, nivel, pct, nivelAntes)
    -- onLevelChange tambem dispara com a % do nivel; so pede de novo quando o nivel muda
    if nivelAntes and nivel ~= nivelAntes then
        enviar('pedir')
    end
end

local function posicionarHud()
    if barraHud then
        return
    end
    local painel = modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
    if not painel then
        return
    end
    barraHud = montarBarra(painel) -- barra.lua
    for i = 1, ESPACOS do
        local w = barraHud:getChildById('espaco' .. i)
        w.onClick = function()
            if w.arrastou then
                return
            end
            -- Shift + clique: olhar a magia (janela de detalhes), como olhar um item
            local id = g_keyboard.isShiftPressed() and idNoEspaco(dados and dados.barra, i)
            if id then
                abrirDetalhe(id)
                return
            end
            conjurarEspaco(i)
        end
        w.onMouseRelease = function(self, pos, botaoMouse)
            if botaoMouse == MouseRightButton and self:containsPoint(pos) then
                conjurarEspaco(i, true)
                return true
            end
            return false
        end
        tornarArrastavel(w, function()
            return idNoEspaco(dados and dados.barra, i)
        end)
        aceitarMagia(w, i)
    end
end

-- Depois de trocar as teclas (barra.lua).
function atualizarBarraDeMagias()
    atualizarHud()
end

local function aoEntrar()
    dados = nil
    recargaAte = {}
    trocaAte = 0
    posicionarHud()
    -- o servidor ja manda o estado no login; o pedido cobre o modulo recarregado com o jogo aberto
    scheduleEvent(function()
        enviar('pedir')
    end, 500)
end

local function aoSair()
    fechar()
    fecharDetalhe()
    pararRelogio()
    pararPreparo()
    dados = nil
    recargaAte = {}
    globalAte = 0
    mostrarBarra(false)
end

function init()
    g_ui.importStyle('livromagias')
    janela = g_ui.createWidget('LivroMagiasJanela', rootWidget)
    janela:hide()
    lista = janela:getChildById('lista')
    for n = 1, 3 do
        local linha = janela:getChildById('build' .. n)
        linha:getChildById('titulo'):setText(tr('Build %d', n))
        linha:getChildById('salvar').onClick = function()
            salvarBuild(n)
        end
        linha:getChildById('aplicar').onClick = function()
            aplicarBuild(n)
        end
    end
    for i = 1, ESPACOS do
        local w = janela:recursiveGetChildById('espaco' .. i)
        tornarArrastavel(w, function()
            return idNoEspaco(dados and dados.barra, i)
        end)
        aceitarMagia(w, i)
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    botao = modules.client_topmenu.addRightGameToggleButton('livroMagiasButton', tr('Livro de magias') .. ' (Ctrl+Shift+L)',
        '/images/options/button_spells', alternar)
    g_keyboard.bindKeyDown('Ctrl+Shift+L', alternar)
    -- K com o chat desligado (pedido de 02/12/2026); configuravel em Opcoes > Teclas
    Keybind.new('Windows', 'Livro de magias', { [CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = 'K' }, '')
    Keybind.bind('Windows', 'Livro de magias', { { type = KEY_DOWN, callback = alternar } })
    iniciarBarra()
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    connect(LocalPlayer, { onLevelChange = aoMudarNivel, onPositionChange = aoAndar })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    disconnect(LocalPlayer, { onLevelChange = aoMudarNivel, onPositionChange = aoAndar })
    pararRelogio()
    pararPreparo()
    fecharDetalhe()
    g_keyboard.unbindKeyDown('Ctrl+Shift+L')
    Keybind.delete('Windows', 'Livro de magias')
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if botao then
        botao:destroy()
        botao = nil
    end
    tirarFantasma()
    terminarBarra()
    barraHud = nil
    if janela then
        janela:destroy()
        janela = nil
    end
end
