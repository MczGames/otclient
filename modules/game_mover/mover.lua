-- Janela de desenvolvimento /mover (pedido do Robson em 12/12/2026): lugares de teleporte separados em abas. O servidor
-- (datapack: scripts/talkactions/mover.lua e lib/core/mover.lua) manda as abas pelo opcode estendido 171 quando o jogador digita
-- /mover. Escolher um lugar mostra a posicao dele embaixo, e o botao Ir (ou Enter) pede a ida com o comando /moverir <aba> <n>.
-- Comando temporario: no lancamento (Dev.ativo = false no servidor) so GM recebe a janela.
local OPCODE = 171
local MAX_LINHAS = 500

local janela, barra, lista = nil, nil, nil
local abas = {} -- { {id, nome, itens = { {i, n, x, y, z, d, k} } } }, na ordem do servidor
local abaAtual = nil -- id da aba aberta (fica entre uma abertura e outra)
local selecionado = nil -- { aba, item }
local idsDasAbas = ''

local function porId(id)
    for _, a in ipairs(abas) do
        if a.id == id then
            return a
        end
    end
    return nil
end

local function textoPosicao(it)
    return string.format('%d, %d, %d', it.x, it.y, it.z)
end

local function mostrarSelecionado()
    if not janela then
        return
    end
    local nome = janela:recursiveGetChildById('selNome')
    local pos = janela:recursiveGetChildById('selPosicao')
    local det = janela:recursiveGetChildById('selDetalhe')
    local it = selecionado and selecionado.item
    if not it then
        nome:setText('Escolha um lugar na lista.')
        pos:setText('')
        det:setText('')
        janela:getChildById('botaoIr'):setEnabled(false)
        return
    end
    nome:setText(it.n)
    pos:setText('Posicao: ' .. textoPosicao(it))
    det:setText(it.d or '')
    janela:getChildById('botaoIr'):setEnabled(true)
end

local function passa(it, palavras)
    if #palavras == 0 then
        return true
    end
    local alvo = (it.n .. ' ' .. (it.d or '')):lower() -- nome e detalhe (a posicao poria todo numero em quase toda linha)
    for _, p in ipairs(palavras) do
        if not alvo:find(p, 1, true) then
            return false
        end
    end
    return true
end

function atualizarLista()
    if not janela or not lista then
        return
    end
    local aba = porId(abaAtual)
    local itens = aba and aba.itens or {}
    local palavras = {}
    for p in janela:getChildById('busca'):getText():lower():gmatch('%S+') do
        palavras[#palavras + 1] = p
    end

    lista:destroyChildren()
    local mostrados, total, foco = 0, 0, nil
    for _, it in ipairs(itens) do
        if passa(it, palavras) then
            total = total + 1
            if mostrados < MAX_LINHAS then
                mostrados = mostrados + 1
                local linha = g_ui.createWidget('MoverLinha', lista)
                linha:getChildById('nome'):setText(it.n)
                linha:getChildById('detalhe'):setText(it.d or '')
                linha:getChildById('posicao'):setText(textoPosicao(it))
                linha.item = it
                if selecionado and selecionado.aba == abaAtual and selecionado.item.n == it.n and selecionado.item.x == it.x and
                    selecionado.item.y == it.y and selecionado.item.z == it.z then
                    foco = linha
                end
            end
        end
    end
    janela:getChildById('contagem'):setText(total .. (total == 1 and ' lugar' or ' lugares') ..
        (total > mostrados and (' (mostrando ' .. mostrados .. ')') or ''))
    if foco then
        lista:focusChild(foco, KeyboardFocusReason)
        lista:ensureChildVisible(foco)
        selecionado = { aba = abaAtual, item = foco.item }
    else
        selecionado = nil
    end
    mostrarSelecionado()
end

local function aoTrocarAba(_, tab)
    if not tab or not tab.idAba or tab.idAba == abaAtual then
        return
    end
    abaAtual = tab.idAba
    selecionado = nil
    atualizarLista()
end

-- Refaz as abas so quando o servidor mandou outras (o normal e chegarem sempre as mesmas).
local function montarAbas()
    local ids = {}
    for _, a in ipairs(abas) do
        ids[#ids + 1] = a.id
    end
    local juntos = table.concat(ids, ',')
    if juntos ~= idsDasAbas then
        barra.onTabChange = nil
        barra:clearTabs()
        for _, a in ipairs(abas) do
            local tab = barra:addTab(a.nome)
            tab.idAba = a.id
        end
        idsDasAbas = juntos
        barra.onTabChange = aoTrocarAba
    end
    if not porId(abaAtual) then
        abaAtual = abas[1] and abas[1].id or nil
    end
    for _, tab in ipairs(barra.tabs) do
        if tab.idAba == abaAtual then
            barra.onTabChange = nil
            barra:selectTab(tab)
            barra.onTabChange = aoTrocarAba
        end
    end
end

local function abrir(dados)
    abas = {}
    for _, a in ipairs(dados.abas or {}) do
        if type(a) == 'table' and a.id then
            a.nome = a.nome or a.id
            a.itens = a.itens or {}
            abas[#abas + 1] = a
        end
    end
    montarAbas()
    atualizarLista()
    if not janela:isVisible() then
        janela:show()
        janela:raise()
        janela:focus()
    end
end

local function aoReceber(protocolo, opcode, dados)
    if type(dados) == 'table' and dados.acao == 'abrir' then
        abrir(dados)
    end
end

-- Para o cliente de teste (skill teste-isolado, cli.sh): abre a janela com um JSON gravado, sem servidor.
function abrirComDados(dados)
    aoReceber(nil, OPCODE, dados)
end

function irSelecionado()
    if not g_game.isOnline() or not selecionado then
        return
    end
    g_game.talk(string.format('/moverir %s %d', selecionado.aba, selecionado.item.i))
end

function pedirDeNovo()
    if g_game.isOnline() then
        g_game.talk('/mover')
    end
end

function fechar()
    if janela then
        janela:hide()
    end
end

function init()
    janela = g_ui.displayUI('mover')
    janela:hide()
    barra = janela:getChildById('abas')
    lista = janela:getChildById('lista')
    lista.onChildFocusChange = function(_, foco)
        if foco and foco.item then
            selecionado = { aba = abaAtual, item = foco.item }
            mostrarSelecionado()
        end
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = fechar })
end

function terminate()
    disconnect(g_game, { onGameEnd = fechar })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
    barra, lista = nil, nil
end
