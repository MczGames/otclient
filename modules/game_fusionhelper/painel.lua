-- Fusion Helper: a gaveta e o editor de cada slot (pedido do Adriano em 12/12/2026: "uma aba dos lados das magias" que abre
-- as opcoes, com "slot igual as magias abaixo").
--  * A aba "Helper" fica a direita da engrenagem da barra de magias (fusionhelper.lua). O clique abre e fecha a gaveta, logo
--    acima da barra, por cima da barra de recargas e dos icones de status. Segurando o titulo, a gaveta vai para onde o jogador
--    quiser (Lugar do painel, abaixo); a aba Configuracoes a volta para cima da barra.
--  * A gaveta tem o botao ON / OFF (o Helper inteiro), o de minimizar e tres abas:
--    - Ataque: os 6 slots em fila, iguais aos espacos da barra de magias. A ordem e a prioridade: o slot 1 vem antes.
--    - Cura: 4 slots (magia de cura ou pocao, com a % de vida ou de mana) e as barras de vida e mana, com uma marca dourada em
--      cada %. A Cura vem antes do Ataque.
--    - Configuracoes: a tecla de ligar, 3 predefinicoes por personagem, o painel completo ou minimizado, o lugar e o padrao.
--    A luz de cada aba mostra se a parte esta ligada; o botao a direita das abas liga e desliga so aquela parte.
--  * Clique no slot: o editor, com o que ele faz e os ajustes. Botao direito no slot: liga e desliga o slot.
-- Cada mudanca grava na hora (config.lua). Com a gaveta aberta, o relogio repinta a cada 250 ms.

local ICONE_AUTO = '/modules/game_hud/images/icones/batalha'
local PASSO_MANA = 5
local PASSO_LIMIAR = 5
-- Acima da barra de magias ficam a barra de recargas, os icones de status e a linha da mensagem de status
-- (game_textmessage, posicionarStatus): a gaveta fica acima de tudo isso.
local ACIMA_DA_BARRA = 56
local SOBRA_DA_GAVETA = 9 -- borda (1) e folga (8) da gaveta ate os slots
-- Altura da gaveta em cada aba (o conteudo comeca em 57 px; o rodape fica embaixo) e minimizada (so o titulo e as abas).
local ALTURA = { ataque = 138, cura = 138, config = 287, mini = 57 }
-- Botao ON / OFF: cresce com a tecla escolhida (Ctrl+Shift+F12 cabe), sem passar por cima do titulo.
local LIGAR_MIN, LIGAR_FOLGA = 96, 24

-- Cores da borda, como na barra de magias (game_livromagias/livromagias.lua, COR_TIPO).
local COR_TIPO = {
    dano = '#e0603c', area = '#e08a2c', controle = '#9a6cff',
    defesa = '#4c8de0', cura = '#4cc47a', mobilidade = '#38c0c8',
}
local COR_SUPREMA = '#f2c14e'
local COR_AUTO = '#9aa0b8'
local COR_VAZIO = '#6a5cff60'
local COR_POCAO = { vida = '#d0504a', mana = '#4c7de0' }
local COR_MARCA = { vida = '#ff9a90', mana = '#9ac0ff' }
local COR_BARRA = { vida = '#a8322c', mana = '#2c56a8' }
local COR_LUZ_LIGADA, COR_LUZ_DESLIGADA = '#4cd070', '#e0604a'

local gaveta = nil
local slotsW = {}     -- i -> HelperSlot da aba Ataque
local curasW = {}     -- i -> HelperSlot da aba Cura
local marcas = { vida = {}, mana = {} } -- marcas das % nas barras
local relogio = nil
local editor = nil    -- fundo do editor aberto (HelperEditorFundo)
local editorSlot = nil
local editorTipo = nil -- 'ataque' ou 'cura'
local aba = 'ataque'
local captura = nil   -- tela da tecla nova
local caixa = nil     -- caixa de confirmacao aberta
local lugar = nil     -- lugar do painel arrastado ({ x, y } de 0 a 1 do espaco livre); nil = em cima da barra de magias
local arrasto = nil   -- o mouse e o canto da gaveta no comeco do arrasto
local paiDaGaveta = nil -- para seguir as mudancas de tamanho da tela do jogo

local function cfg()
    return helper.config
end

local function mudou()
    configGravar(helper.config)
    painelAtualizar()
end

local function limitar(v, limite)
    return math.max(limite[1], math.min(limite[2], v))
end

local function nomeDoSlot(s)
    if s.acao == 'auto' then
        return tr('Auto Attack')
    end
    local m = livroMagia(s.magia)
    local nome = m and (m.nome or m.id) or s.magia
    if motorEhVelocidade(m) then
        return tr('Auto Speed: %s', nome)
    end
    return nome ~= '' and nome or tr('Vazio')
end

local function nomeDaCura(s)
    if s.acao == 'pocao' then
        return motorNomeDoItem(s.item)
    elseif s.acao == 'magia' then
        local m = livroMagia(s.magia)
        return m and (m.nome or m.id) or s.magia
    end
    return tr('Vazio')
end

-- "Vida abaixo de 45%" ou "Mana abaixo de 30%".
local function textoLimiar(s)
    if configRecursoDaCura(s) == 'mana' then
        return tr('Mana abaixo de %d%%', s.limiar)
    end
    return tr('Vida abaixo de %d%%', s.limiar)
end

local function aviso(texto, bom)
    if not gaveta then
        return
    end
    local w = gaveta:getChildById('config'):getChildById('aviso')
    w:setText(texto or '')
    w:setColor(bom == false and COR_RUIM or (bom and COR_OK or '#9aa0b8'))
end

local function fecharCaixa()
    if caixa and not caixa:isDestroyed() then
        caixa:destroy()
    end
    caixa = nil
end

local function confirmar(titulo, texto, sim)
    fecharCaixa()
    local function aceitar()
        fecharCaixa()
        sim()
    end
    caixa = displayGeneralBox(titulo, texto, {
        { text = tr('Sim'), callback = aceitar },
        { text = tr('Não'), callback = fecharCaixa },
        anchor = AnchorHorizontalCenter,
    }, aceitar, fecharCaixa)
end

-- ------------------------------------------------------------------ Editor do slot

local function fecharEditor()
    if editor then
        editor:destroy()
        editor = nil
    end
    editorSlot = nil
    editorTipo = nil
end

local abrirEditor -- abre (ou refaz) o editor: abrirEditor('ataque' ou 'cura', i)

-- Uma opcao da grade. info: icone (caminho) ou auto ou item; texto (sem icone); dica; pronta (pode escolher); escolhida;
-- ocupado (numero do slot onde ela ja esta); qtd (pocoes); aoEscolher.
local function opcao(pai, info)
    local w = g_ui.createWidget('HelperEscolha', pai)
    local dica = info.dica or ''
    if info.auto then
        w:setIcon(ICONE_AUTO)
    elseif info.item then
        local item = w:getChildById('item')
        item:setItemId(info.item)
        item:setVisible(true)
        local qtd = w:getChildById('qtd')
        qtd:setText(tostring(info.qtd or 0))
        qtd:setVisible(true)
        if (info.qtd or 0) == 0 then
            item:setOpacity(0.5)
        end
    elseif info.icone then
        w:setImageSource(info.icone)
    else
        w:setText(tostring(info.texto or ''):sub(1, 3))
    end
    if not info.pronta then
        w:setOpacity(0.35)
    end
    w:setOn(info.escolhida == true)
    if info.ocupado then
        local marca = w:getChildById('marca')
        marca:setText(tostring(info.ocupado))
        marca:setVisible(true)
        dica = dica .. '\n' .. tr('Já está no slot %d: escolher aqui tira de lá.', info.ocupado)
    end
    w:setTooltip(dica)
    if info.pronta then
        w.onClick = info.aoEscolher
    end
    return w
end

local function campo(pai, rotulo, dica, ler, mudar, ativo)
    local w = g_ui.createWidget('HelperCampo', pai)
    w:getChildById('rotulo'):setText(rotulo)
    w:setTooltip(dica)
    local ajuste = w:getChildById('ajuste')
    local pode = ativo == nil or ativo
    ajuste:getChildById('valor'):setText(ler())
    ajuste:getChildById('menos'):setEnabled(pode)
    ajuste:getChildById('mais'):setEnabled(pode)
    ajuste:getChildById('menos').onClick = function()
        mudar(-1)
        mudou()
        ajuste:getChildById('valor'):setText(ler())
    end
    ajuste:getChildById('mais').onClick = function()
        mudar(1)
        mudou()
        ajuste:getChildById('valor'):setText(ler())
    end
    return w
end

-- Ajustes de um slot de ataque.
local function ajustesAtaque(pai, i)
    local s = cfg().slots[i]
    local tipo = motorTipoDoSlot(s)
    local linha = g_ui.createWidget('HelperLinhaCampos', pai)
    if tipo == 'auto' then
        campo(linha, tr('Alcance (sqm)'), tr('Até onde o Auto Attack procura monstro. "arma" = alcance da arma da classe.'),
            function()
                local c = cfg()
                return c.alcance > 0 and tostring(c.alcance) or tr('%d arma', motorAlcance())
            end,
            function(d)
                local c = cfg()
                local classe = livro.dados and livro.dados.classe
                local padrao = ALCANCE_CLASSE[classe] or 1
                local novo = limitar(motorAlcance() + d, LIMITES.alcance)
                c.alcance = (novo == padrao) and 0 or novo
            end)
        return
    end
    if tipo ~= 'ataque' and tipo ~= 'velocidade' then
        linha:destroy()
        local nada = g_ui.createWidget('HelperEditorTexto', pai)
        nada:setText(tipo == 'vazio' and tr('Escolha acima o que este slot faz.') or tr('Escolha outra magia acima.'))
        return
    end
    campo(linha, tr('Mana mín. %%'), tr('Só usa a magia com a mana nesta porcentagem ou mais.'),
        function()
            return tostring(cfg().slots[i].mana)
        end,
        function(d)
            local atual = cfg().slots[i]
            atual.mana = limitar(atual.mana + d * PASSO_MANA, LIMITES.mana)
        end)
    if tipo == 'velocidade' then
        campo(linha, tr('Usar'), tr('sempre: mantém a velocidade fora da zona de proteção.\nandando: só quando você anda.'),
            function()
                return cfg().slots[i].quando == 'andando' and tr('andando') or tr('sempre')
            end,
            function()
                local atual = cfg().slots[i]
                atual.quando = atual.quando == 'andando' and 'sempre' or 'andando'
            end)
        return
    end
    campo(linha, tr('A cada (s)'), tr('Tempo mínimo entre dois usos desta magia. "pronta" = assim que a recarga acabar.'),
        function()
            local v = cfg().slots[i].intervalo
            return v > 0 and tostring(v) or tr('pronta')
        end,
        function(d)
            local atual = cfg().slots[i]
            atual.intervalo = limitar(atual.intervalo + d, LIMITES.intervalo)
        end)
    local m = livroMagia(s.magia)
    local deAlvo = m and motorRaio(m) == 0 and motorFormaDaMagia(m) == 'alvo'
    campo(linha, tr('Monstros'), tr('Magia de área: só usa com pelo menos esta quantidade de monstros na área.'),
        function()
            return deAlvo and tr('alvo') or tostring(cfg().slots[i].criaturas)
        end,
        function(d)
            local atual = cfg().slots[i]
            atual.criaturas = limitar(atual.criaturas + d, LIMITES.criaturas)
        end,
        not deAlvo)
end

-- Ajustes de um slot de cura.
local function ajustesCura(pai, i)
    local s = cfg().curas[i]
    local tipo = motorTipoDaCura(s)
    if tipo ~= 'magia' and tipo ~= 'pocao_vida' and tipo ~= 'pocao_mana' then
        local nada = g_ui.createWidget('HelperEditorTexto', pai)
        nada:setText(tipo == 'vazio' and tr('Escolha acima a magia de cura ou a poção deste slot.')
            or tr('Escolha outra magia acima.'))
        return
    end
    local linha = g_ui.createWidget('HelperLinhaCampos', pai)
    local mana = configRecursoDaCura(s) == 'mana'
    campo(linha, mana and tr('Mana abaixo %%') or tr('Vida abaixo %%'),
        mana and tr('Usa a poção quando a mana fica abaixo desta porcentagem.')
            or tr('Cura quando a vida fica abaixo desta porcentagem.'),
        function()
            return tostring(cfg().curas[i].limiar)
        end,
        function(d)
            local atual = cfg().curas[i]
            atual.limiar = limitar(atual.limiar + d * PASSO_LIMIAR, LIMITES.limiar)
        end)
    if tipo == 'magia' then
        campo(linha, tr('Mana mín. %%'), tr('Só usa a magia com a mana nesta porcentagem ou mais. 0 = sempre que der.'),
            function()
                return tostring(cfg().curas[i].mana)
            end,
            function(d)
                local atual = cfg().curas[i]
                atual.mana = limitar(atual.mana + d * PASSO_MANA, LIMITES.mana)
            end)
    end
end

local function botoes(pai, tipoEditor, i)
    local lista = tipoEditor == 'cura' and cfg().curas or cfg().slots
    local s = lista[i]
    local linha = g_ui.createWidget('HelperLinhaBotoes', pai)
    local ligar = g_ui.createWidget('HelperChaveSlot', linha)
    ligar:setOn(s.ativo)
    ligar:setText(s.ativo and tr('Slot ligado') or tr('Slot desligado'))
    ligar:setTooltip(tr('Liga e desliga só este slot (também com o botão direito no slot).'))
    ligar:setEnabled(s.acao ~= '')
    ligar.onClick = function()
        local atual = (tipoEditor == 'cura' and cfg().curas or cfg().slots)[i]
        atual.ativo = not atual.ativo
        mudou()
        abrirEditor(tipoEditor, i)
    end
    local function mover(d)
        local c = cfg()
        local j
        if tipoEditor == 'cura' then
            j = configMoverCura(c, i, d)
            if j then
                motorEsquecerCura(i)
                motorEsquecerCura(j)
            end
        else
            j = configMover(c, i, d)
            if j then
                motorEsquecerSlot(i)
                motorEsquecerSlot(j)
            end
        end
        if j then
            mudou()
            abrirEditor(tipoEditor, j)
        end
    end
    local antes = g_ui.createWidget('HelperBotao', linha)
    antes:setText(tr('< Antes'))
    antes:setTooltip(tr('Passa para a esquerda: o Helper tenta antes.'))
    antes:setEnabled(i > 1)
    antes.onClick = function()
        mover(-1)
    end
    local depois = g_ui.createWidget('HelperBotao', linha)
    depois:setText(tr('Depois >'))
    depois:setTooltip(tr('Passa para a direita: o Helper tenta depois.'))
    depois:setEnabled(i < #lista)
    depois.onClick = function()
        mover(1)
    end
    local tirar = g_ui.createWidget('HelperBotao', linha)
    tirar:setText(tr('Esvaziar'))
    tirar:setTooltip(tr('Deixa o slot vazio.'))
    tirar:setEnabled(s.acao ~= '')
    tirar.onClick = function()
        if tipoEditor == 'cura' then
            configEscolherCura(cfg(), i, '')
            motorEsquecerCura(i)
        else
            configEscolher(cfg(), i, '')
            motorEsquecerSlot(i)
        end
        mudou()
        abrirEditor(tipoEditor, i)
    end
end

-- Coloca a caixa acima da gaveta, centrada no slot, sem sair da tela (a altura so existe depois do layout).
local function posicionar(caixaEditor, slot)
    if not slot or not gaveta then
        return
    end
    local function colocar()
        if not editor or caixaEditor:isDestroyed() then
            return
        end
        local tela = rootWidget:getSize()
        local ps, pg = slot:getPosition(), gaveta:getPosition()
        local x = ps.x + math.floor(slot:getWidth() / 2) - math.floor(caixaEditor:getWidth() / 2)
        x = math.max(4, math.min(x, tela.width - caixaEditor:getWidth() - 4))
        local y = pg.y - caixaEditor:getHeight() - 6
        if y < 4 then -- sem espaco em cima (barra movida para o alto): embaixo da gaveta
            y = math.min(pg.y + gaveta:getHeight() + 6, tela.height - caixaEditor:getHeight() - 4)
        end
        caixaEditor:setPosition({ x = x, y = y })
    end
    colocar()
    scheduleEvent(colocar, 30)
end

-- As opcoes do slot de ataque i: o Auto Attack e as magias que o Helper sabe usar (as prontas primeiro, as indisponiveis
-- apagadas, com o motivo).
local function opcoesAtaque(caixaEditor, i)
    local c = cfg()
    local s = c.slots[i]
    local ondeEsta = {}
    for j, outro in ipairs(c.slots) do
        if outro.acao == 'auto' then
            ondeEsta.auto = j
        elseif outro.acao == 'magia' then
            ondeEsta[outro.magia] = j
        end
    end
    local function ocupado(chave)
        local j = ondeEsta[chave]
        return (j and j ~= i) and j or nil
    end
    local function escolher(acao, id)
        return function()
            local atual = cfg().slots[i]
            if not (atual.acao == acao and (acao == 'auto' or atual.magia == id)) then
                local antes = configEscolher(cfg(), i, acao, id)
                if antes then
                    motorEsquecerSlot(antes)
                end
                motorEsquecerSlot(i)
            end
            mudou()
            abrirEditor('ataque', i)
        end
    end
    local prontas, outras = {}, {}
    for _, m in ipairs(livroMagias()) do
        if motorMagiaDoHelper(m) then
            table.insert(motorPorQueIndisponivel(m) and outras or prontas, m)
        end
    end
    local function dicaDa(m)
        if motorEhVelocidade(m) then
            return tr('%s (Auto Speed)\nUsa a magia de velocidade assim que ela sai da recarga.', m.nome or m.id)
        end
        return tr('%s\nMagia de ataque  |  %d de mana  |  recarga %s s', m.nome or m.id, tonumber(m.mana) or 0,
            motorSegundos(tonumber(m.recarga_ms) or 0))
    end
    local grade = g_ui.createWidget('HelperGrade', caixaEditor)
    opcao(grade, { auto = true, pronta = true, escolhida = s.acao == 'auto', ocupado = ocupado('auto'),
        dica = tr('Auto Attack: ataca o monstro mais perto que já está ao alcance da arma. Não anda até ele.'),
        aoEscolher = escolher('auto') })
    for _, m in ipairs(prontas) do
        opcao(grade, { icone = livroIcone(m.id), texto = m.nome or m.id, pronta = true, dica = dicaDa(m),
            escolhida = s.acao == 'magia' and s.magia == m.id, ocupado = ocupado(m.id), aoEscolher = escolher('magia', m.id) })
    end
    if #prontas == 0 then
        local nada = g_ui.createWidget('HelperEditorTexto', caixaEditor)
        if not livro.dados then
            nada:setText(tr('Esperando o livro de magias.'))
        elseif #livroMagias() == 0 then
            nada:setText(tr('Sem magias: o personagem ainda não tem classe.'))
        else
            nada:setText(tr('Nenhuma magia pronta: ponha magias de ataque ou a de velocidade na barra de magias.'))
        end
    end
    if #outras > 0 then
        local t2 = g_ui.createWidget('HelperEditorTitulo', caixaEditor)
        t2:setText(tr('Indisponíveis'))
        local grade2 = g_ui.createWidget('HelperGrade', caixaEditor)
        for _, m in ipairs(outras) do
            opcao(grade2, { icone = livroIcone(m.id), texto = m.nome or m.id, pronta = false,
                dica = dicaDa(m) .. '\n' .. (motorPorQueIndisponivel(m) or ''),
                escolhida = s.acao == 'magia' and s.magia == m.id })
        end
    end
end

-- As opcoes do slot de cura i: as magias de cura da classe e as quatro pocoes.
local function opcoesCura(caixaEditor, i)
    local c = cfg()
    local s = c.curas[i]
    local ondeEsta = {}
    for j, outro in ipairs(c.curas) do
        if outro.acao == 'magia' then
            ondeEsta['m_' .. outro.magia] = j
        elseif outro.acao == 'pocao' then
            ondeEsta['i_' .. outro.item] = j
        end
    end
    local function ocupado(chave)
        local j = ondeEsta[chave]
        return (j and j ~= i) and j or nil
    end
    local function escolher(acao, valor)
        return function()
            local atual = cfg().curas[i]
            local igual = atual.acao == acao and ((acao == 'magia' and atual.magia == valor) or (acao == 'pocao' and atual.item == valor))
            if not igual then
                local antes = configEscolherCura(cfg(), i, acao, valor)
                if antes then
                    motorEsquecerCura(antes)
                end
                motorEsquecerCura(i)
            end
            mudou()
            abrirEditor('cura', i)
        end
    end
    local prontas, outras = {}, {}
    for _, m in ipairs(livroMagias()) do
        if motorEhCura(m) then
            table.insert(motorPorQueIndisponivel(m) and outras or prontas, m)
        end
    end
    local function dicaDa(m)
        return tr('%s\nMagia de cura  |  %d de mana  |  recarga %s s', m.nome or m.id, tonumber(m.mana) or 0,
            motorSegundos(tonumber(m.recarga_ms) or 0))
    end
    local grade = g_ui.createWidget('HelperGrade', caixaEditor)
    for _, m in ipairs(prontas) do
        opcao(grade, { icone = livroIcone(m.id), texto = m.nome or m.id, pronta = true, dica = dicaDa(m),
            escolhida = s.acao == 'magia' and s.magia == m.id, ocupado = ocupado('m_' .. m.id),
            aoEscolher = escolher('magia', m.id) })
    end
    for _, id in ipairs(POCOES) do
        local n = motorQuantas(id)
        local tipo = TIPO_POCAO[id]
        local dica = tr('%s\nPoção de %s  |  você tem %d', motorNomeDoItem(id), tipo == 'mana' and tr('mana') or tr('vida'), n)
        if n == 0 then
            dica = dica .. '\n' .. tr('Sem nenhuma agora: o slot espera até você ter.')
        end
        opcao(grade, { item = id, qtd = n, pronta = true, dica = dica,
            escolhida = s.acao == 'pocao' and s.item == id, ocupado = ocupado('i_' .. id), aoEscolher = escolher('pocao', id) })
    end
    if #prontas == 0 then
        local nada = g_ui.createWidget('HelperEditorTexto', caixaEditor)
        if not livro.dados then
            nada:setText(tr('Esperando o livro de magias.'))
        elseif #outras == 0 then
            nada:setText(tr('Sua classe não tem magia de cura: use as poções.'))
        else
            nada:setText(tr('Ponha a magia de cura na barra de magias para usar aqui.'))
        end
    end
    if #outras > 0 then
        local t2 = g_ui.createWidget('HelperEditorTitulo', caixaEditor)
        t2:setText(tr('Indisponíveis'))
        local grade2 = g_ui.createWidget('HelperGrade', caixaEditor)
        for _, m in ipairs(outras) do
            opcao(grade2, { icone = livroIcone(m.id), texto = m.nome or m.id, pronta = false,
                dica = dicaDa(m) .. '\n' .. (motorPorQueIndisponivel(m) or ''),
                escolhida = s.acao == 'magia' and s.magia == m.id })
        end
    end
end

abrirEditor = function(tipoEditor, i)
    fecharEditor()
    local c = cfg()
    local lista = c and (tipoEditor == 'cura' and c.curas or c.slots)
    local s = lista and lista[i]
    local slot = (tipoEditor == 'cura' and curasW or slotsW)[i]
    if not s or not gaveta or not slot then
        return
    end
    editorSlot, editorTipo = i, tipoEditor
    editor = g_ui.createWidget('HelperEditorFundo', rootWidget)
    editor.onMousePress = function()
        fecharEditor()
        painelAtualizar()
        return true
    end
    editor.onKeyDown = function(_, tecla)
        if tecla == KeyEscape then
            fecharEditor()
            painelAtualizar()
            return true
        end
        return false
    end
    local caixaEditor = g_ui.createWidget('HelperEditor', editor)
    caixaEditor.onMousePress = function()
        return true
    end

    local titulo = g_ui.createWidget('HelperEditorTitulo', caixaEditor)
    local escolhaTexto
    if tipoEditor == 'cura' then
        titulo:setText(tr('Cura %d: escolha a magia ou a poção', i))
        opcoesCura(caixaEditor, i)
        escolhaTexto = s.acao == '' and tr('Slot vazio') or (nomeDaCura(s) .. '  |  ' .. textoLimiar(s))
    else
        titulo:setText(tr('Slot %d: escolha o que ele faz', i))
        opcoesAtaque(caixaEditor, i)
        escolhaTexto = s.acao == '' and tr('Slot vazio') or nomeDoSlot(s)
    end

    g_ui.createWidget('HelperSeparador', caixaEditor)
    local escolha = g_ui.createWidget('HelperEditorNome', caixaEditor)
    escolha:setText(escolhaTexto)
    if tipoEditor == 'cura' then
        ajustesCura(caixaEditor, i)
    else
        ajustesAtaque(caixaEditor, i)
    end
    botoes(caixaEditor, tipoEditor, i)

    posicionar(caixaEditor, slot)
    editor:focus()
    painelAtualizar()
end

-- ------------------------------------------------------------------ Slots

local function pintarLuz(w, s, sit)
    local desligado = s.acao ~= '' and not s.ativo
    w:getChildById('off'):setVisible(desligado)
    local luz = w:getChildById('luz')
    if s.acao == '' or desligado then
        luz:setBackgroundColor('#00000000')
    else
        local cor = sit and sit.cor or COR_ESPERA
        luz:setBackgroundColor(cor .. (motor.ligado and 'ff' or '70'))
    end
end

local function dicaDoEstado(s, sit, parteLigada)
    if s.acao == '' then
        return ''
    end
    local estado = not s.ativo and tr('Desligado') or (sit and sit.texto or '')
    if not motor.ligado and s.ativo and parteLigada then
        estado = tr('Helper pausado') .. (estado ~= '' and ('  |  ' .. estado) or '')
    end
    return '\n' .. estado
end

local function pintarSlot(i, w)
    local s = cfg().slots[i]
    local tipo = motorTipoDoSlot(s)
    local m = s.acao == 'magia' and livroMagia(s.magia) or nil
    local icone, auto = w:getChildById('icone'), w:getChildById('auto')
    local nome, rotulo = w:getChildById('nome'), w:getChildById('rotulo')
    local tempo, marca = w:getChildById('tempo'), w:getChildById('marca')
    w:getChildById('numero'):setText(tostring(i))

    auto:setVisible(tipo == 'auto')
    rotulo:setVisible(tipo == 'auto')
    local caminho = m and livroIcone(m.id)
    icone:setVisible(caminho ~= nil)
    if caminho then
        icone:setImageSource(caminho)
    end
    nome:setVisible(tipo ~= 'auto' and not caminho)
    if tipo == 'vazio' then
        nome:setText(tr('vazio'))
        nome:setColor('#7a7f88')
    elseif not caminho and tipo ~= 'auto' then
        nome:setText(m and tostring(m.nome or m.id) or s.magia)
        nome:setColor('#ffffff')
    end

    if tipo == 'auto' then
        w:setBorderColor(COR_AUTO)
    elseif m then
        w:setBorderColor(m.suprema and COR_SUPREMA or (COR_TIPO[m.tipo] or '#6a5cff'))
    else
        w:setBorderColor(COR_VAZIO)
    end

    local resta = m and livroRestante(m.id) or 0
    tempo:setVisible(resta > 0 and caminho ~= nil)
    if resta > 0 then
        tempo:setText(motorSegundos(resta))
    end

    marca:setColor('#f2c14e')
    if tipo == 'velocidade' then
        marca:setText(tr('Speed'))
        marca:setVisible(true)
    elseif tipo == 'ataque' and s.intervalo > 0 then
        marca:setText(tr('%ds', s.intervalo))
        marca:setVisible(true)
    elseif tipo == 'ataque' and s.criaturas > 1 and not (motorRaio(m) == 0 and motorFormaDaMagia(m) == 'alvo') then
        marca:setText(tr('x%d', s.criaturas))
        marca:setVisible(true)
    else
        marca:setVisible(false)
    end

    local sit = motor.situacao[i]
    pintarLuz(w, s, sit)
    w:setOn(editorTipo == 'ataque' and editorSlot == i)
    w:setTooltip(tr('Slot %d: %s', i, nomeDoSlot(s)) .. dicaDoEstado(s, sit, cfg().ataque)
        .. '\n' .. tr('Clique: escolher e ajustar. Botão direito: liga e desliga o slot.'))
end

local function pintarCura(i, w)
    local s = cfg().curas[i]
    local tipo = motorTipoDaCura(s)
    local icone, item = w:getChildById('icone'), w:getChildById('item')
    local nome, tempo = w:getChildById('nome'), w:getChildById('tempo')
    local marca, qtd = w:getChildById('marca'), w:getChildById('qtd')
    w:getChildById('numero'):setText(tostring(i))

    local m = s.acao == 'magia' and livroMagia(s.magia) or nil
    local pocao = s.acao == 'pocao' and TIPO_POCAO[s.item] or nil
    local caminho = m and livroIcone(m.id)
    icone:setVisible(caminho ~= nil)
    if caminho then
        icone:setImageSource(caminho)
    end
    item:setVisible(pocao ~= nil)
    qtd:setVisible(pocao ~= nil)
    if pocao then
        local n = motorQuantas(s.item)
        if item:getItemId() ~= s.item then
            item:setItemId(s.item)
        end
        item:setOpacity(n > 0 and 1 or 0.4)
        qtd:setText(tostring(n))
    end
    nome:setVisible(not caminho and not pocao)
    if s.acao == '' then
        nome:setText(tr('vazio'))
        nome:setColor('#7a7f88')
    elseif not caminho and not pocao then
        nome:setText(m and tostring(m.nome or m.id) or s.magia)
        nome:setColor('#ffffff')
    end

    if pocao then
        w:setBorderColor(COR_POCAO[pocao])
    elseif m then
        w:setBorderColor(m.suprema and COR_SUPREMA or COR_TIPO.cura)
    else
        w:setBorderColor(COR_VAZIO)
    end

    local resta = 0
    if m then
        resta = livroRestante(m.id)
    elseif pocao then
        resta = livroPocaoRestante(pocao)
    end
    tempo:setVisible(resta > 0 and (caminho ~= nil or pocao ~= nil))
    if resta > 0 then
        tempo:setText(motorSegundos(resta))
    end

    if s.acao ~= '' and tipo ~= 'fora' and tipo ~= 'outra' then
        marca:setText(tr('%d%%', s.limiar))
        marca:setColor(COR_MARCA[configRecursoDaCura(s)])
        marca:setVisible(true)
    else
        marca:setVisible(false)
    end

    local sit = motor.situacaoCura[i]
    pintarLuz(w, s, sit)
    w:setOn(editorTipo == 'cura' and editorSlot == i)
    local dica = tr('Cura %d: %s', i, nomeDaCura(s))
    if s.acao ~= '' then
        dica = dica .. '  |  ' .. textoLimiar(s)
    end
    w:setTooltip(dica .. dicaDoEstado(s, sit, cfg().cura)
        .. '\n' .. tr('Clique: escolher e ajustar. Botão direito: liga e desliga o slot.'))
end

-- Barra de vida ou de mana, com uma marca em cada % de cura ligada daquele recurso.
local function pintarBarra(w, recurso, atual, maximo)
    local pct = motorPct(atual, maximo)
    local largura = w:getWidth() - 2
    local cheio = w:getChildById('cheio')
    cheio:setBackgroundColor(COR_BARRA[recurso])
    cheio:setWidth(math.max(0, math.floor(largura * math.min(pct, 100) / 100)))
    w:getChildById('texto'):setText(recurso == 'mana' and tr('Mana %d%%', pct) or tr('Vida %d%%', pct))
    local lista = marcas[recurso]
    local n = 0
    local partes = {}
    for i, s in ipairs(cfg().curas) do
        if s.acao ~= '' and s.ativo and configRecursoDaCura(s) == recurso then
            n = n + 1
            local m = lista[n]
            if not m then
                m = g_ui.createWidget('HelperMarcaLimiar', w)
                m:addAnchor(AnchorTop, 'parent', AnchorTop)
                m:addAnchor(AnchorBottom, 'parent', AnchorBottom)
                m:addAnchor(AnchorLeft, 'parent', AnchorLeft)
                lista[n] = m
            end
            m:setMarginLeft(1 + math.floor(largura * s.limiar / 100))
            m:setVisible(true)
            partes[#partes + 1] = tr('cura %d abaixo de %d%%', i, s.limiar)
        end
    end
    for k = n + 1, #lista do
        lista[k]:setVisible(false)
    end
    local nomeRecurso = recurso == 'mana' and tr('Mana') or tr('Vida')
    w:setTooltip(tr('%s: %d de %d (%d%%)', nomeRecurso, atual, maximo, pct)
        .. (#partes > 0 and ('\n' .. tr('Marcas douradas: ') .. table.concat(partes, ', ')) or ''))
end

local function pintarBarras()
    local jogador = g_game.getLocalPlayer()
    if not jogador then
        return
    end
    local area = gaveta:getChildById('curas')
    pintarBarra(area:getChildById('barraVida'), 'vida', jogador:getHealth(), jogador:getMaxHealth())
    pintarBarra(area:getChildById('barraMana'), 'mana', jogador:getMana(), jogador:getMaxMana())
end

local function cliqueNoSlot(w, tipoEditor, i)
    w.onMousePress = function()
        return true
    end
    w.onClick = function()
        if editorTipo == tipoEditor and editorSlot == i then
            fecharEditor()
            painelAtualizar()
        else
            abrirEditor(tipoEditor, i)
        end
    end
    w.onMouseRelease = function(self, pos, botao)
        if botao == MouseRightButton and self:containsPoint(pos) then
            local c = cfg()
            local s = c and (tipoEditor == 'cura' and c.curas or c.slots)[i]
            if s and s.acao ~= '' then
                s.ativo = not s.ativo
                mudou()
                if editorTipo == tipoEditor and editorSlot == i then
                    abrirEditor(tipoEditor, i)
                end
            end
            return true
        end
        return false
    end
end

local function montarSlots()
    local area = gaveta:getChildById('slots')
    slotsW = {}
    for i = 1, NUM_SLOTS do
        local w = g_ui.createWidget('HelperSlot', area)
        slotsW[i] = w
        cliqueNoSlot(w, 'ataque', i)
    end
    local lista = gaveta:getChildById('curas'):getChildById('lista')
    curasW = {}
    for i = 1, NUM_CURAS do
        local w = g_ui.createWidget('HelperSlot', lista)
        curasW[i] = w
        cliqueNoSlot(w, 'cura', i)
    end
    marcas = { vida = {}, mana = {} }
end

-- ------------------------------------------------------------------ Configuracoes

local function fecharCaptura()
    if captura then
        captura:ungrabKeyboard()
        captura:destroy()
        captura = nil
    end
end

local function capturarTecla()
    fecharCaptura()
    fecharEditor()
    captura = g_ui.createWidget('HelperCaptura', rootWidget)
    captura:getChildById('texto'):setText(tr('Aperte a tecla que vai ligar e desligar o Fusion Helper') .. '\n'
        .. tr('F1 a F12 e as teclas com Ctrl ou Alt valem sempre; as outras, só com o chat desligado.') .. '\n'
        .. tr('Esc cancela.'))
    captura:raise()
    captura:focus()
    captura:grabKeyboard()
    captura.onMousePress = function()
        fecharCaptura()
        return true
    end
    captura.onKeyDown = function(_, codigo, modificadores, txt)
        local tecla = determineKeyComboDesc(codigo, modificadores, txt)
        if tecla == '' or table.contains({ 'Shift', 'Ctrl', 'Alt', 'Meta' }, tecla) then
            return true
        end
        fecharCaptura()
        if tecla ~= 'Escape' then
            local ok, texto = helperTrocarTecla(tecla)
            aviso(texto, ok)
        end
        painelAtualizar()
        return true
    end
end

local function salvarPredefinicao(k)
    local function fazer()
        if configSalvarPredefinicao(cfg(), k) then
            aviso(tr('Predefinição %d salva.', k), true)
        end
        painelAtualizar()
    end
    if configPredefinicao(k) then
        confirmar(tr('Predefinição %d', k), tr('Trocar o que está na predefinição %d pela configuração de agora?', k), fazer)
    else
        fazer()
    end
end

local function carregarPredefinicao(k)
    if not configPredefinicao(k) then
        return
    end
    confirmar(tr('Predefinição %d', k), tr('Carregar a predefinição %d? O Ataque e a Cura de agora são trocados por ela.', k),
        function()
            local c, curaNova = configCarregarPredefinicao(k)
            if c then
                fecharEditor()
                helperTrocarConfig(c, false, curaNova)
                aviso(tr('Predefinição %d carregada.', k), true)
            end
        end)
end

local function restaurarPadrao()
    confirmar(tr('Restaurar o padrão'),
        tr('Voltar o Ataque e a Cura ao padrão da sua classe e da sua barra de magias?\nAs predefinições ficam como estão.'),
        function()
            fecharEditor()
            helperTrocarConfig(configPadrao(), true, true)
            aviso(tr('Padrão restaurado.'), true)
        end)
end

-- ------------------------------------------------------------------ Lugar do painel
-- Pedido do Adriano em 13/12/2026: "arrasta pra onde eu quiser". O jogador segura o titulo (ou qualquer parte do painel sem
-- botao) e arrasta. O lugar fica gravado como a barra de magias guarda o dela, em fracao do espaco livre da tela do jogo, o
-- mesmo para todos os personagens do PC (config.lua): o painel nunca sai da tela, nem com outro tamanho de janela, e ao trocar
-- de aba ele cresce para cima quando esta embaixo e para baixo quando esta no alto. Sem lugar gravado, fica em cima da barra.
-- Arrastado, o painel passa do mapa para a tela inteira do jogo (gameRootPanel): vai para qualquer canto (tambem por cima do
-- chat e dos paineis do lado), e a barra de recargas e os icones de status, que ficam nela por cima do mapa, nao o cobrem.

local function telaDoJogo()
    local gi = modules.game_interface
    return gi and gi.getRootPanel and gi.getRootPanel() or nil
end

local function trocarDePai(novo)
    if novo and gaveta:getParent() ~= novo then
        gaveta:breakAnchors()
        gaveta:setParent(novo)
    end
end

local function espacoLivre()
    local pai = gaveta:getParent()
    return math.max(1, pai:getWidth() - gaveta:getWidth()), math.max(1, pai:getHeight() - gaveta:getHeight())
end

local function posicionarGaveta()
    if not gaveta then
        return
    end
    local abaHud = helperAba()
    trocarDePai(lugar and telaDoJogo() or (abaHud and abaHud:getParent()))
    gaveta:breakAnchors()
    gaveta:setMarginTop(0)
    gaveta:setMarginLeft(0)
    gaveta:setMarginRight(0)
    gaveta:setMarginBottom(0)
    if lugar then
        local lx, ly = espacoLivre()
        gaveta:addAnchor(AnchorTop, 'parent', AnchorTop)
        gaveta:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        gaveta:setMarginLeft(math.floor(lx * lugar.x + 0.5))
        gaveta:setMarginTop(math.floor(ly * lugar.y + 0.5))
        return
    end
    local barra = abaHud and abaHud:getParent():getChildById('barraMagiasHud')
    if barra then
        -- os 6 slots ficam bem em cima dos 6 espacos de magia da barra (F3 a F8): a borda e a folga da gaveta passam da ponta
        gaveta:addAnchor(AnchorRight, barra:getId(), AnchorRight)
        gaveta:addAnchor(AnchorBottom, barra:getId(), AnchorTop)
        gaveta:setMarginRight(-SOBRA_DA_GAVETA)
    elseif abaHud then
        gaveta:addAnchor(AnchorRight, abaHud:getId(), AnchorRight)
        gaveta:addAnchor(AnchorBottom, abaHud:getId(), AnchorTop)
    end
    gaveta:setMarginBottom(ACIMA_DA_BARRA)
end

-- A tela do jogo mudou de tamanho: o painel arrastado volta para a mesma fracao dela.
local function aoMudarATela()
    if lugar and gaveta then
        addEvent(posicionarGaveta)
    end
end

local function comecarArrasto(pos)
    if not gaveta or not gaveta:isVisible() then
        return false
    end
    fecharEditor()
    fecharCaixa()
    local tela = telaDoJogo()
    if not lugar and tela then
        -- sai de cima da barra: passa para a tela inteira do jogo, no mesmo lugar em que esta
        local lx, ly = math.max(1, tela:getWidth() - gaveta:getWidth()), math.max(1, tela:getHeight() - gaveta:getHeight())
        lugar = {
            x = math.max(0, math.min(1, (gaveta:getX() - tela:getX()) / lx)),
            y = math.max(0, math.min(1, (gaveta:getY() - tela:getY()) / ly)),
        }
        posicionarGaveta()
    end
    local pai = gaveta:getParent()
    arrasto = { x = pos.x, y = pos.y, gx = gaveta:getX() - pai:getX(), gy = gaveta:getY() - pai:getY() }
    gaveta:raise()
    return true
end

local function arrastar(pos)
    if not arrasto or not gaveta then
        return false
    end
    local lx, ly = espacoLivre()
    lugar = {
        x = math.max(0, math.min(1, (arrasto.gx + pos.x - arrasto.x) / lx)),
        y = math.max(0, math.min(1, (arrasto.gy + pos.y - arrasto.y) / ly)),
    }
    posicionarGaveta()
    return true
end

local function soltarArrasto()
    if arrasto and lugar then
        configGravarLugarDoPainel(lugar)
        lugar = configLugarDoPainel()
    end
    arrasto = nil
    if aba == 'config' then
        aviso('')
    end
    painelAtualizar()
    return true
end

-- Segurar e arrastar o widget leva a gaveta junto (o titulo e o fundo da gaveta).
local function arrastavel(w)
    w:setDraggable(true)
    w.onDragEnter = function(_, pos)
        return comecarArrasto(pos)
    end
    w.onDragMove = function(_, pos)
        return arrastar(pos)
    end
    w.onDragLeave = function()
        return soltarArrasto()
    end
end

local function voltarParaABarra()
    if not lugar then
        return false, tr('O painel já está em cima da barra de magias.')
    end
    lugar = nil
    configGravarLugarDoPainel(nil)
    posicionarGaveta()
    return true, tr('Painel de volta em cima da barra de magias.')
end

local function montarConfig()
    local area = gaveta:getChildById('config')
    local linhaTecla = area:getChildById('linhaTecla')
    linhaTecla:getChildById('botao').onClick = capturarTecla
    linhaTecla:getChildById('botao'):setTooltip(tr('Escolha a tecla que liga e desliga o Fusion Helper neste personagem.'))
    linhaTecla:getChildById('tirar').onClick = function()
        local ok, texto = helperTirarTecla()
        aviso(texto, ok)
        painelAtualizar()
    end
    linhaTecla:getChildById('tirar'):setTooltip(tr('Fica sem tecla: o Helper liga só pelo botão ON / OFF.'))
    for k = 1, NUM_PREDEFINICOES do
        local linha = area:getChildById('pre' .. k)
        linha:getChildById('nome'):setText(tostring(k))
        linha:getChildById('salvar'):setTooltip(tr('Guarda nesta predefinição o Ataque e a Cura de agora.'))
        linha:getChildById('carregar'):setTooltip(tr('Troca o Ataque e a Cura de agora pelos desta predefinição.'))
        linha:getChildById('salvar').onClick = function()
            salvarPredefinicao(k)
        end
        linha:getChildById('carregar').onClick = function()
            carregarPredefinicao(k)
        end
    end
    local painel = area:getChildById('linhaPainel')
    painel:getChildById('completo'):setTooltip(tr('O painel mostra os slots, as barras e o rodapé.'))
    painel:getChildById('mini'):setTooltip(tr('O painel mostra só o título, as abas e o botão de ligar.'))
    painel:getChildById('completo').onClick = function()
        painelMinimizar(false)
    end
    painel:getChildById('mini').onClick = function()
        painelMinimizar(true)
    end
    local voltar = area:getChildById('linhaLugar'):getChildById('voltar')
    voltar:setTooltip(tr('Volta o painel para cima da barra de magias.'))
    voltar.onClick = function()
        local ok, texto = voltarParaABarra()
        aviso(texto, ok)
        painelAtualizar()
    end
    local padrao = area:getChildById('linhaPadrao'):getChildById('padrao')
    padrao:setTooltip(tr('Volta o Ataque e a Cura ao começo: Auto Attack e as magias da barra; a cura e as poções da classe.'))
    padrao.onClick = restaurarPadrao
end

local function pintarConfig()
    local area = gaveta:getChildById('config')
    local tecla, soChat = helperTeclaEscolhida()
    local linhaTecla = area:getChildById('linhaTecla')
    linhaTecla:getChildById('valor'):setText(tecla == '' and tr('nenhuma')
        or (soChat and tr('%s (chat desligado)', tecla) or tecla))
    linhaTecla:getChildById('botao'):setText(tecla == '' and tr('Escolher') or tr('Trocar'))
    linhaTecla:getChildById('tirar'):setEnabled(tecla ~= '')
    for k = 1, NUM_PREDEFINICOES do
        local linha = area:getChildById('pre' .. k)
        local quando = configPredefinicao(k)
        linha:getChildById('quando'):setText(quando and tr('salva em %s', quando) or tr('vazia'))
        linha:getChildById('carregar'):setEnabled(quando ~= nil)
    end
    local mini = configPreferencia('minimizado')
    local painel = area:getChildById('linhaPainel')
    painel:getChildById('completo'):setOn(not mini)
    painel:getChildById('mini'):setOn(mini)
    local linhaLugar = area:getChildById('linhaLugar')
    linhaLugar:getChildById('valor'):setText(lugar and tr('onde você deixou') or tr('em cima da barra'))
    linhaLugar:getChildById('dica'):setVisible(lugar == nil)
    linhaLugar:getChildById('voltar'):setEnabled(lugar ~= nil)
end

-- ------------------------------------------------------------------ Gaveta

local function aplicarLayout()
    local mini = configPreferencia('minimizado')
    gaveta:setHeight(ALTURA[mini and 'mini' or aba])
    gaveta:getChildById('slots'):setVisible(not mini and aba == 'ataque')
    gaveta:getChildById('curas'):setVisible(not mini and aba == 'cura')
    gaveta:getChildById('config'):setVisible(not mini and aba == 'config')
    gaveta:getChildById('rodape'):setVisible(not mini and aba ~= 'config')
    local botao = gaveta:getChildById('minimizar')
    botao:setText(mini and '+' or '-')
    botao:setTooltip(mini and tr('Abrir o painel inteiro.') or tr('Minimizar: fica só o título, as abas e o botão de ligar.'))
    posicionarGaveta()
end

local function pintarAbas()
    local c = cfg()
    local function luz(id, ligada)
        local w = gaveta:getChildById(id)
        w:setChecked(aba == id:sub(4):lower() and not configPreferencia('minimizado'))
        local l = w:getChildById('luz')
        if ligada == nil then
            l:setVisible(false)
        else
            l:setBackgroundColor(ligada and COR_LUZ_LIGADA or COR_LUZ_DESLIGADA)
        end
    end
    luz('abaAtaque', c.ataque)
    luz('abaCura', c.cura)
    luz('abaConfig', nil)
    gaveta:getChildById('abaAtaque'):setTooltip(tr('Ataque: Auto Attack, magias e Auto Speed em 6 slots. O slot 1 vem antes.')
        .. '\n' .. (c.ataque and tr('Ligado.') or tr('Desligado.')))
    gaveta:getChildById('abaCura'):setTooltip(tr('Cura: magia de cura e poções pela vida e pela mana. O slot 1 vem antes, e a Cura vem antes do Ataque.')
        .. '\n' .. (c.cura and tr('Ligada.') or tr('Desligada.')))
    gaveta:getChildById('abaConfig'):setTooltip(tr('Configurações: tecla, predefinições e o painel.'))
    local parte = gaveta:getChildById('parte')
    if aba == 'config' then
        parte:setVisible(false)
        return
    end
    parte:setVisible(true)
    local ligada = aba == 'cura' and c.cura or (aba == 'ataque' and c.ataque)
    parte:setOn(ligada)
    if aba == 'cura' then
        parte:setText(ligada and tr('Cura ligada') or tr('Cura desligada'))
        parte:setTooltip(tr('Liga e desliga só a Cura. O botão ON / OFF liga o Helper inteiro.'))
    else
        parte:setText(ligada and tr('Ataque ligado') or tr('Ataque desligado'))
        parte:setTooltip(tr('Liga e desliga só o Ataque. O botão ON / OFF liga o Helper inteiro.'))
    end
end

local function pintarRodape(tecla)
    local rodape = gaveta:getChildById('rodape')
    local c = cfg()
    if not motor.ligado then
        rodape:setText(tecla ~= '' and tr('Pausado: aperte %s ou clique em OFF.', tecla)
            or tr('Pausado: clique em OFF para ligar.'))
        rodape:setColor(COR_ESPERA)
        return
    end
    if not c.ataque and not c.cura then
        rodape:setText(tr('Ataque e Cura desligados: ligue um deles nas abas.'))
        rodape:setColor(COR_RUIM)
        return
    end
    local partes = {}
    if c.ataque then
        local alvo = g_game.getAttackingCreature()
        partes[1] = alvo and tr('Alvo: %s', alvo:getName()) or tr('Sem alvo')
    else
        partes[1] = tr('Ataque desligado')
    end
    if motor.ultimaCurta ~= '' then
        partes[#partes + 1] = tr('Última: %s', motor.ultimaCurta)
    end
    rodape:setText(table.concat(partes, '   |   '))
    rodape:setColor(COR_OK)
end

function painelAtualizar()
    if not gaveta or not gaveta:isVisible() or not cfg() then
        return
    end
    local ligado = motor.ligado
    local tecla = helperTecla()
    local botao = gaveta:getChildById('ligar')
    botao:setOn(ligado)
    local texto = ligado and 'ON' or 'OFF' -- pedido do Adriano em 13/12/2026 (antes LIGADO / DESLIGADO)
    botao:setText(tecla ~= '' and tr('%s  (%s)', texto, tecla) or texto)
    local titulo, mini = gaveta:getChildById('titulo'), gaveta:getChildById('minimizar')
    local maximo = gaveta:getWidth() - botao:getMarginRight() - mini:getWidth() - mini:getMarginRight()
        - (titulo:getMarginLeft() + titulo:getWidth()) - 8
    local largura = math.max(LIGAR_MIN, math.min(maximo, botao:getTextSize().width + LIGAR_FOLGA))
    if botao:getWidth() ~= largura then
        botao:setWidth(largura)
    end
    botao:setTooltip(ligado and tr('Clique para desligar o Helper.') or tr('Clique para ligar o Helper.'))
    pintarAbas()
    if configPreferencia('minimizado') then
        return
    end
    if aba == 'ataque' then
        for i, w in ipairs(slotsW) do
            pintarSlot(i, w)
        end
    elseif aba == 'cura' then
        for i, w in ipairs(curasW) do
            pintarCura(i, w)
        end
        pintarBarras()
    else
        pintarConfig()
    end
    if aba ~= 'config' then
        pintarRodape(tecla)
    end
end

local function pararRelogio()
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
end

local function iniciarRelogio()
    pararRelogio()
    relogio = cycleEvent(function()
        if not gaveta or not gaveta:isVisible() then
            pararRelogio()
            return
        end
        if not motor.ligado then
            pcall(motorAvaliar, false) -- so para mostrar o que cada slot faria
        end
        painelAtualizar()
    end, 250)
end

-- Troca de aba ('ataque', 'cura' ou 'config'). Minimizado, a aba abre o painel inteiro.
function painelAba(nova)
    if not gaveta or (nova ~= 'ataque' and nova ~= 'cura' and nova ~= 'config') then
        return
    end
    fecharEditor()
    fecharCaptura()
    aba = nova
    if configPreferencia('minimizado') then
        configGravarPreferencia('minimizado', false)
    end
    if aba == 'config' then
        aviso('')
    end
    aplicarLayout()
    painelAtualizar()
end

function painelMinimizar(sim)
    if not gaveta then
        return
    end
    fecharEditor()
    fecharCaptura()
    configGravarPreferencia('minimizado', sim == true)
    aplicarLayout()
    painelAtualizar()
end

local function criarGaveta()
    local abaHud = helperAba()
    if not abaHud then
        return false
    end
    gaveta = g_ui.createWidget('HelperGaveta', abaHud:getParent())
    lugar = configLugarDoPainel()
    arrastavel(gaveta)
    local titulo = gaveta:getChildById('titulo')
    titulo:setPhantom(false)
    arrastavel(titulo)
    titulo:setTooltip(tr('Segure aqui e arraste para levar o painel para onde quiser.') .. '\n'
        .. tr('Para voltar para cima da barra: aba Config.'))
    paiDaGaveta = telaDoJogo() or gaveta:getParent()
    connect(paiDaGaveta, { onGeometryChange = aoMudarATela })
    gaveta.onMousePress = function()
        return true
    end
    gaveta.onMouseRelease = function()
        return true
    end
    gaveta:getChildById('ligar').onClick = function()
        helperAlternar()
    end
    gaveta:getChildById('minimizar').onClick = function()
        painelMinimizar(not configPreferencia('minimizado'))
    end
    gaveta:getChildById('abaAtaque').onClick = function()
        painelAba('ataque')
    end
    gaveta:getChildById('abaCura').onClick = function()
        painelAba('cura')
    end
    gaveta:getChildById('abaConfig').onClick = function()
        painelAba('config')
    end
    gaveta:getChildById('parte').onClick = function()
        local c = cfg()
        if not c then
            return
        end
        if aba == 'cura' then
            c.cura = not c.cura
        elseif aba == 'ataque' then
            c.ataque = not c.ataque
        end
        mudou()
    end
    montarSlots()
    montarConfig()
    aplicarLayout()
    return true
end

-- lembrar = o jogador abriu (a gaveta volta aberta quando ele entrar de novo).
function painelAbrir(lembrar)
    if not g_game.isOnline() or not cfg() then
        return
    end
    if not gaveta and not criarGaveta() then
        return
    end
    gaveta:show()
    gaveta:raise()
    if lembrar then
        configGravarPreferencia('aberto', true)
    end
    if not motor.ligado then
        pcall(motorAvaliar, false)
    end
    aplicarLayout()
    helperPintarAba()
    painelAtualizar()
    iniciarRelogio()
end

-- lembrar = o jogador fechou (ao sair do jogo a gaveta fecha sem mudar a lembranca).
function painelFechar(lembrar)
    fecharEditor()
    fecharCaptura()
    fecharCaixa()
    pararRelogio()
    if gaveta then
        gaveta:hide()
    end
    if lembrar then
        configGravarPreferencia('aberto', false)
    end
    helperPintarAba()
end

function painelAlternar()
    if gaveta and gaveta:isVisible() then
        painelFechar(true)
    else
        painelAbrir(true)
    end
end

function painelAberto()
    return gaveta ~= nil and gaveta:isVisible()
end

-- O botao ON / OFF da gaveta (aviso.lua aponta para ele).
function painelBotaoLigar()
    return gaveta and gaveta:getChildById('ligar')
end

-- A aba sumiu (saiu do jogo, a barra foi refeita): a gaveta vai junto.
function painelDestruir()
    fecharEditor()
    fecharCaptura()
    fecharCaixa()
    pararRelogio()
    if paiDaGaveta then
        disconnect(paiDaGaveta, { onGeometryChange = aoMudarATela })
        paiDaGaveta = nil
    end
    arrasto = nil
    if gaveta then
        gaveta:destroy()
        gaveta = nil
    end
    slotsW, curasW = {}, {}
    marcas = { vida = {}, mana = {} }
end

-- Para os testes: o slot aberto no editor (ou nil), a aba e os editores.
function painelEditorSlot()
    return editorSlot, editorTipo
end

function painelAbaAtual()
    return aba
end

function painelAbrirEditor(i, tipoEditor)
    if painelAberto() then
        abrirEditor(tipoEditor or 'ataque', i)
    end
end

function painelFecharEditor()
    fecharEditor()
end
