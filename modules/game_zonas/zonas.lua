-- Zona de risco atual. O servidor manda pelo opcode estendido 126 v1 (JSON Latin-1, docs/protocolo.md do mmo-jjk):
--   {"v":1,"acao":"zona","zona":"segura|amarela|vermelha|preta","nome":"...","mensagem":"..."}
-- Amarela: cai o inventario. Vermelha: inventario + 1 equipamento. Preta: tudo. Segura: nao perde nada.
-- Aqui: icone de espadas cruzadas na cor da zona (data/images/zonas, gerado por tools/assets/gerar_icones_zonas.py),
-- no alto da tela enquanto o jogador estiver na zona, e um aviso colorido por alguns segundos ao entrar.
local OPCODE = 126

-- cor do texto/borda e fundo do aviso por zona (na preta, texto preto sobre fundo claro, para dar para ler)
local ESTILO = {
    amarela = { cor = '#ffd54a', fundo = '#1c1606d8', icone = '/images/zonas/amarela' },
    vermelha = { cor = '#ff6a55', fundo = '#1c0606d8', icone = '/images/zonas/vermelha' },
    preta = { cor = '#101014', fundo = '#d0d0d8e0', icone = '/images/zonas/preta' },
    segura = { cor = '#7fd18a', fundo = '#061206d0', icone = nil },
}
local DURACAO_AVISO = 8000

local indicador, aviso = nil, nil
local eventoAviso = nil
local zonaAtual, zonaNome = nil, nil

local function painelDoMapa()
    return modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
end

local function esconderAviso()
    if eventoAviso then
        removeEvent(eventoAviso)
        eventoAviso = nil
    end
    if aviso then
        aviso:setVisible(false)
    end
end

local function mostrarAviso(texto, est)
    if not aviso or not texto or texto == '' then
        return
    end
    aviso:setBackgroundColor(est.fundo)
    aviso:setBorderColor(est.cor)
    local rotulo = aviso:getChildById('texto')
    rotulo:setText(texto)
    rotulo:setColor(est.cor)
    aviso:setVisible(true)
    aviso:raise()
    if eventoAviso then
        removeEvent(eventoAviso)
    end
    eventoAviso = scheduleEvent(function()
        eventoAviso = nil
        if aviso then
            aviso:setVisible(false)
        end
    end, DURACAO_AVISO)
end

local function atualizar(zona, nome)
    local est = ESTILO[zona] or ESTILO.segura
    if not indicador then
        return est
    end
    if est.icone then
        indicador:getChildById('icone'):setImageSource(est.icone)
        local rotulo = indicador:getChildById('nome')
        rotulo:setText(nome or zona)
        rotulo:setColor(zona == 'preta' and '#d0d0d8' or est.cor)
        indicador:setBorderColor(zona == 'preta' and '#d0d0d8' or est.cor)
        indicador:setVisible(true)
    else
        indicador:setVisible(false)
    end
    return est
end

local function criarWidgets()
    if indicador then
        return
    end
    local painel = painelDoMapa()
    if not painel then
        return
    end
    indicador = g_ui.createWidget('IndicadorZona', painel)
    aviso = g_ui.createWidget('AvisoZona', painel)
end

local function aoReceber(protocolo, opcode, d)
    if type(d) ~= 'table' or d.acao ~= 'zona' then
        return
    end
    criarWidgets() -- no login o pacote pode chegar antes do onGameStart
    local zona = tostring(d.zona or 'segura')
    if not ESTILO[zona] then
        zona = 'segura'
    end
    local mudou = zona ~= zonaAtual
    local primeira = zonaAtual == nil
    zonaAtual, zonaNome = zona, d.nome
    local est = atualizar(zona, d.nome)
    -- segura so avisa quando o jogador sai de uma zona de risco (no login, nao)
    if mudou and not (zona == 'segura' and primeira) then
        local texto = d.mensagem or ''
        if d.nome and d.nome ~= '' then
            texto = d.nome .. '\n' .. texto
        end
        mostrarAviso(texto, est)
    end
end

local function aoEntrar()
    criarWidgets()
    if zonaAtual then
        atualizar(zonaAtual, zonaNome)
    end
    -- ao reconectar com o personagem ainda online o servidor nao manda a zona sozinho
    scheduleEvent(function()
        local protocolo = g_game.getProtocolGame()
        if g_game.isOnline() and protocolo then
            protocolo:sendExtendedOpcode(OPCODE, '1 pedir')
        end
    end, 800)
end

local function aoSair()
    zonaAtual, zonaNome = nil, nil
    esconderAviso()
    if indicador then
        indicador:setVisible(false)
    end
end

function init()
    g_ui.importStyle('zonas')
    ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
    esconderAviso()
    if indicador then
        indicador:destroy()
        indicador = nil
    end
    if aviso then
        aviso:destroy()
        aviso = nil
    end
end
