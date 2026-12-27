-- Loja VIP (Fusion Legacy, pedido do Robson em 25/12/2026; docs/loja-vip.md do mmo-jjk). Abre pelo botão do diamante (game_hud).
-- Paga em cristais da conta; a montaria comprada fica no personagem. Os preços vêm do servidor.
-- Opcode estendido 147 v1:
--   cliente -> servidor: "1 abrir" | "1 comprar <chave> <preco mostrado>"
--   servidor -> cliente: {"v":1,"ativa","cristais","ofertas":[{"k","n","d","l","p","tem","c","a","r"}],"ok","erro"}
--   pacote (set de cosméticos por tempo limitado): c camadas e a auras para a prévia, r segundos até o fim da venda
local OPCODE = 147
local VERSAO = 1

local janela = nil
local estado = nil
local direcao = South
local confirmando = nil -- chave da oferta que espera o segundo clique
local esperando = false -- compra enviada, sem resposta ainda
local aviso, corAviso = nil, nil
local recebido = 0 -- os.time() da última resposta (conta o prazo dos pacotes)
local LARGURA = 616 -- da janela com até três cartas (lojavip.otui)
local pintar

local COR_NORMAL, COR_BOA, COR_RUIM = '#9aa0c8', '#7be08a', '#ff8a7a'

local function enviar(texto)
    local protocolo = g_game.getProtocolGame()
    if g_game.isOnline() and protocolo then
        protocolo:sendExtendedOpcode(OPCODE, VERSAO .. ' ' .. texto)
        return true
    end
    return false
end

-- O personagem do jogador, com o que está vestindo, montado na montaria da oferta.
local function montarPrevia(previa, look)
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    previa:setOutfit({ type = player:getOutfit().type, mount = look })
    previa:setDirection(direcao)
    local criatura = previa:getCreature()
    if not criatura then
        return
    end
    criatura:clearPaperdolls()
    local fp = modules.game_paperdolls and modules.game_paperdolls.FusionPaperdoll
    for _, pd in ipairs(player:getPaperdolls()) do
        local copia = pd:clone()
        if fp then
            fp.pintar(copia, fp.tierDe(player:getId(), pd:getId()))
        end
        criatura:attachPaperdoll(copia)
    end
end

-- O personagem vestido só com o set do pacote (as peças do set cobrem os itens equipados).
local function montarPreviaPacote(previa, oferta)
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    previa:setOutfit({ type = player:getOutfit().type })
    previa:setDirection(direcao)
    local criatura = previa:getCreature()
    local fp = modules.game_paperdolls and modules.game_paperdolls.FusionPaperdoll
    if criatura and fp then
        fp.vestir(criatura, oferta.c, {}, oferta.a)
    end
end

local function tempoRestante(segundos)
    segundos = math.max(0, segundos)
    if segundos >= 2 * 86400 then
        return tr('Termina em %d dias', math.floor(segundos / 86400))
    elseif segundos >= 2 * 3600 then
        return tr('Termina em %d horas', math.floor(segundos / 3600))
    end
    return tr('Termina em %d min', math.ceil(segundos / 60))
end

local function comprar(oferta)
    if esperando then
        return
    end
    if confirmando ~= oferta.k then
        confirmando = oferta.k
        aviso, corAviso = tr('Clique de novo para comprar %s por %d cristais.', oferta.n, oferta.p), COR_NORMAL
        pintar()
        return
    end
    confirmando = nil
    esperando = enviar('comprar ' .. oferta.k .. ' ' .. oferta.p)
    pintar()
end

pintar = function()
    if not janela then
        return
    end
    local cristais = estado and tonumber(estado.cristais) or 0
    janela:getChildById('saldo'):setText(estado and tr('Seus cristais: %d', cristais) or tr('Carregando...'))
    local caixa = janela:getChildById('ofertas')
    caixa:destroyChildren()
    local n = estado and #estado.ofertas or 0
    janela:setWidth(LARGURA + math.max(0, n - 3) * 192) -- uma carta a mais: 184 da carta + 8 do espaço
    for _, o in ipairs(estado and estado.ofertas or {}) do
        local carta = g_ui.createWidget('LojaVipCarta', caixa)
        carta:setId(o.k)
        carta:getChildById('nome'):setText(o.n)
        carta:getChildById('descricao'):setText(o.d)
        carta:getChildById('preco'):setText(tr('%d cristais', o.p))
        local botao = carta:getChildById('comprar')
        if o.tem then
            botao:setText(tr('Comprada'))
        elseif cristais < o.p then
            botao:setText(tr('Faltam %d', o.p - cristais))
        else
            botao:setText(confirmando == o.k and tr('Confirmar') or tr('Comprar'))
        end
        botao:setEnabled(not o.tem and cristais >= o.p and not esperando)
        botao.onClick = function()
            comprar(o)
        end
        if type(o.c) == 'table' and #o.c > 0 then
            carta:setBorderColor('#f2c14e')
            carta:getChildById('preco'):setText(tr('%d cristais', o.p) .. '\n' .. tempoRestante((tonumber(o.r) or 0) - (os.time() - recebido)))
            carta:getChildById('preco'):setHeight(30)
            montarPreviaPacote(carta:getChildById('previa'), o)
        else
            montarPrevia(carta:getChildById('previa'), tonumber(o.l) or 0)
        end
    end
    local texto = aviso
    if not texto and estado and (not estado.ativa or #estado.ofertas == 0) then
        texto = tr('A loja está fechada no momento.')
    end
    local rotulo = janela:getChildById('aviso')
    rotulo:setText(texto or tr('A compra fica no personagem que comprou. Todas as montarias têm a mesma velocidade do Cavalo de Transporte.'))
    rotulo:setColor(texto and corAviso or COR_NORMAL)
end

function fechar()
    if janela then
        janela:hide()
    end
    confirmando, aviso = nil, nil
end

function abrir()
    if not janela or not g_game.isOnline() then
        return
    end
    confirmando, aviso, esperando, direcao = nil, nil, false, South
    janela:show()
    janela:raise()
    janela:focus()
    pintar()
    enviar('abrir')
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

local function aoReceber(protocolo, opcode, dados)
    if type(dados) ~= 'table' or dados.v ~= VERSAO then
        return
    end
    dados.ofertas = type(dados.ofertas) == 'table' and dados.ofertas or {}
    estado = dados
    recebido = os.time()
    esperando = false
    if dados.erro then
        aviso, corAviso = dados.erro, COR_RUIM
    elseif dados.ok then
        for _, o in ipairs(dados.ofertas) do
            if o.k == dados.ok then
                local texto = o.c and 'Compra feita: %s. Equipe as peças em Personalizar personagem.'
                    or 'Compra feita: %s. Escolha em Personalizar personagem, aba Montaria.'
                aviso, corAviso = tr(texto, o.n), COR_BOA
            end
        end
    end
    if janela and janela:isVisible() then
        pintar()
    end
end

local function aoSair()
    estado, esperando = nil, false
    fechar()
end

function init()
    g_ui.importStyle('lojavip')
    janela = g_ui.createWidget('LojaVipJanela', rootWidget)
    janela:setText(tr('Loja VIP'))
    janela:hide()
    janela.onEscape = fechar
    janela:getChildById('fechar'):setText(tr('Fechar'))
    janela:getChildById('fechar').onClick = fechar
    janela:getChildById('girar'):setText(tr('Girar'))
    janela:getChildById('girar').onClick = function()
        direcao = (direcao + 1) % 4
        pintar()
    end
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    disconnect(g_game, { onGameEnd = aoSair })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    if janela then
        janela:destroy()
        janela = nil
    end
end
