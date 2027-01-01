-- Aviso do auto ataque para quem esta comecando (pedido do Adriano em 01/01/2027: "informar ao player que existe o auto ataque,
-- mostrar em setas"). Depois da cena do barco, uma caixa com uma seta aponta a aba Helper; com a gaveta aberta, a seta passa para o
-- botao OFF. Some quando o Helper liga ou em "Entendi", e nao volta mais para aquele personagem.
-- So aparece na historia da Ilha Inicial (o ato que o guia de missoes recebe do servidor) e ate o nivel NIVEL_MAX.
local NIVEL_MAX = 20
local ESPERA = 3000 -- ms de tela livre (sem cena) antes de aparecer
local PASSO = 60

local caixa, seta, relogio, livreDesde = nil, nil, nil, nil

local function chave()
    return 'avisoAuto_' .. g_game.getCharacterName()
end

local function esconder()
    for _, w in ipairs({ caixa or false, seta or false }) do
        if w and not w:isDestroyed() then
            w:destroy()
        end
    end
    caixa, seta = nil, nil
end

function avisoLimpar()
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
    livreDesde = nil
    esconder()
end

local function entendi()
    if g_game.isOnline() then
        configGravarPreferencia(chave(), true)
    end
    avisoLimpar()
end

-- Em janela pequena o minimapa cobre a aba: ai a seta aponta o botao da mira, no alto da tela.
local function coberto(w)
    local p = { x = w:getX() + math.floor(w:getWidth() / 2), y = w:getY() + math.floor(w:getHeight() / 2) }
    return g_ui.getRootWidget():recursiveGetChildByPos(p, false) ~= w
end

-- na historia da ilha, sem cena na tela e com a barra a vista
local function podeMostrar()
    local guia, cena, aba = modules.game_guiamissoes, modules.game_abertura, helperAba()
    local ato = guia and guia.atoDaHistoria and guia.atoDaHistoria()
    return ato ~= nil and aba ~= nil and aba:isVisible() and not (cena and cena.emCena and cena.emCena())
end

local function criar()
    local raiz = g_ui.getRootWidget()
    caixa = g_ui.createWidget('HelperAviso', raiz)
    seta = g_ui.createWidget('HelperAvisoSeta', raiz)
    caixa:getChildById('entendi').onClick = entendi
end

local function tique()
    local jogador = g_game.getLocalPlayer()
    if not g_game.isOnline() or not jogador then
        return avisoLimpar()
    end
    if motor.ligado then
        return entendi()
    end
    if not podeMostrar() then
        livreDesde = nil
        return esconder()
    end
    livreDesde = livreDesde or g_clock.millis()
    if g_clock.millis() - livreDesde < ESPERA then
        return
    end
    if jogador:getLevel() > NIVEL_MAX then
        return avisoLimpar()
    end
    if not caixa then
        criar()
    end
    local botao = painelAberto() and painelBotaoLigar() or nil
    local alvo = botao or helperAba()
    if not botao and coberto(alvo) then
        alvo = helperBotaoDoTopo() or alvo
    end
    local doTopo = not botao and alvo ~= helperAba()
    local texto = botao and tr('Agora clique em OFF para ligar. Com ON, voc\234 ataca sozinho o monstro mais perto.')
        or doTopo and tr('O jogo tem auto ataque! Clique na mira para abrir.')
        or tr('O jogo tem auto ataque! Clique em Helper para abrir.')
    local rotulo = caixa:getChildById('texto')
    if rotulo:getText() ~= texto then
        rotulo:setText(texto)
    end
    caixa:setHeight(rotulo:getHeight() + 46)
    -- a seta em cima do alvo, subindo e descendo, e a caixa em cima dela (no botao do alto, as duas embaixo, com a seta para cima).
    -- Sem lugar em cima, a caixa vai para o lado esquerdo
    local tela, pulo = g_ui.getRootWidget():getSize(), math.floor(4 + 4 * math.sin(g_clock.millis() / 160))
    local meio = alvo:getX() + math.floor(alvo:getWidth() / 2)
    local y = doTopo and alvo:getY() + alvo:getHeight() + 4 + pulo or alvo:getY() - seta:getHeight() - 4 - pulo
    seta:setRotation(doTopo and 180 or 0)
    seta:setPosition({ x = meio - math.floor(seta:getWidth() / 2), y = y })
    local x, cy = meio - math.floor(caixa:getWidth() / 2), alvo:getY() - seta:getHeight() - 16 - caixa:getHeight()
    if doTopo then
        cy = alvo:getY() + alvo:getHeight() + seta:getHeight() + 16
    elseif cy < 4 then
        x, cy = alvo:getX() - caixa:getWidth() - 24, math.max(4, alvo:getY())
    end
    caixa:setPosition({ x = math.max(4, math.min(x, tela.width - caixa:getWidth() - 4)), y = cy })
    caixa:raise()
    seta:raise()
end

function avisoIniciar()
    avisoLimpar()
    if not g_platform.isMobile() and not configPreferencia(chave()) then
        relogio = cycleEvent(tique, PASSO)
    end
end
