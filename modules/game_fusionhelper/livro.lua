-- Fusion Helper: leitura do livro de magias (game_livromagias), sem mexer nele.
--
-- O livro recebe o opcode 125 pelo registro JSON do gamelib (ProtocolGame.registerExtendedJSONOpcode). O gamelib entrega a
-- mesma mensagem tambem ao ouvinte "cru" do opcode (ProtocolGame.registerExtendedOpcode, gamelib/protocolgame.lua), que
-- ninguem usa: o Helper ouve ali e guarda so o que precisa para nao mandar pedido que o servidor ja vai recusar (as magias da
-- classe, a barra, as recargas, a recarga global, a barra de preparo e a espera das pocoes de vida e de mana, que o servidor
-- manda no "estado" e a cada pocao tomada: lib/core/pocoes.lua).
-- Contrato do opcode 125 (v1): docs/protocolo.md do mmo-jjk e o cabecalho de game_livromagias/livromagias.lua.

local OPCODE = 125
local VERSAO = '1 '
local PASTA_ICONES = '/images/game/magias/'

livro = {
    dados = nil,      -- ultimo "estado" do servidor: classe, magias, barra
    recargaAte = {},  -- id da magia -> g_clock.millis() em que a recarga termina
    globalAte = 0,    -- fim da recarga global (o servidor pede global_ms entre duas magias)
    preparoAte = 0,   -- barra de preparo correndo (Disparo Pesado, Colapso do Vazio): o servidor solta a magia no fim
    pocaoAte = { vida = 0, mana = 0 }, -- fim da espera para a proxima pocao de cada tipo
    ouvindo = false,
}

local partes = nil   -- mensagem grande chegando em pedacos (S, P, E), como no gamelib
local temIcone = {}
local alcances = nil -- id -> alcance em sqm (gamelib/spells.lua, gerado de data/magias.json)

local function agora()
    return g_clock.millis()
end

-- O mesmo pedido que a barra de magias manda (livromagias.lua, enviar).
function livroEnviar(texto)
    local protocolo = g_game.getProtocolGame()
    if not g_game.isOnline() or not protocolo then
        return false
    end
    protocolo:sendExtendedOpcode(OPCODE, VERSAO .. texto)
    return true
end

function livroMagias()
    return livro.dados and livro.dados.magias or {}
end

function livroMagia(id)
    if not id or id == '' then
        return nil
    end
    for _, m in ipairs(livroMagias()) do
        if m.id == id then
            return m
        end
    end
    return nil
end

-- A barra chega com null nos espacos vazios: le por indice.
function livroNaBarra(id)
    local barra = livro.dados and livro.dados.barra
    if type(barra) ~= 'table' then
        return false
    end
    for i = 1, 8 do
        if barra[i] == id then
            return true
        end
    end
    return false
end

-- Ids da barra, na ordem dos espacos (para sugerir as magias na primeira vez).
function livroBarra()
    local barra = livro.dados and livro.dados.barra
    local ids = {}
    if type(barra) == 'table' then
        for i = 1, 8 do
            if type(barra[i]) == 'string' and barra[i] ~= '' then
                ids[#ids + 1] = barra[i]
            end
        end
    end
    return ids
end

function livroRestante(id)
    local fim = livro.recargaAte[id]
    return fim and math.max(0, fim - agora()) or 0
end

-- Quanto falta para a proxima pocao do tipo ('vida' ou 'mana').
function livroPocaoRestante(tipo)
    return math.max(0, (livro.pocaoAte[tipo] or 0) - agora())
end

local function esperaDaPocao(tipo, ms)
    if livro.pocaoAte[tipo] ~= nil then
        livro.pocaoAte[tipo] = agora() + (tonumber(ms) or 0)
    end
end

function livroIcone(id)
    if not id or id == '' then
        return nil
    end
    if temIcone[id] == nil then
        temIcone[id] = g_resources.fileExists(PASTA_ICONES .. id .. '.png')
    end
    return temIcone[id] and (PASTA_ICONES .. id) or nil
end

-- Alcance da magia em sqm, da tabela de magias do cliente (as palavras de cada uma sao "!magia <id>").
function livroAlcance(id)
    if not alcances then
        alcances = {}
        local lista = SpellInfo and SpellInfo.Default or {}
        for _, s in pairs(lista) do
            local sid = type(s) == 'table' and type(s.words) == 'string' and s.words:match('^!magia ([%w_]+)$')
            if sid then
                alcances[sid] = tonumber(s.range) or 0
            end
        end
    end
    return alcances[id] or 0
end

local function aoEstado(d)
    d.magias = type(d.magias) == 'table' and d.magias or {}
    livro.dados = d
    local t = agora()
    livro.recargaAte = {}
    for _, m in ipairs(d.magias) do
        local r = tonumber(m.restante_ms) or 0
        if r > 0 then
            livro.recargaAte[m.id] = t + r
        end
    end
    esperaDaPocao('vida', d.pocao_vida_ms)
    esperaDaPocao('mana', d.pocao_mana_ms)
end

local function aoConjurada(d)
    local t = agora()
    local m = livroMagia(d.id)
    local fim = t + (tonumber(d.recarga_ms) or 0)
    livro.globalAte = t + (tonumber(d.global_ms) or 0)
    if m and m.suprema then
        -- a recarga das Supremas e compartilhada
        for _, outra in ipairs(livroMagias()) do
            if outra.suprema then
                livro.recargaAte[outra.id] = fim
            end
        end
    elseif d.id then
        livro.recargaAte[d.id] = fim
    end
end

local function aoMensagem(d)
    if d.acao == 'estado' then
        aoEstado(d)
    elseif d.acao == 'conjurada' then
        aoConjurada(d)
    elseif d.acao == 'requisitos' then
        for _, m in ipairs(livroMagias()) do
            if m.requisito and m.requisito ~= '' and d[m.requisito] ~= nil then
                m.requisito_ok = d[m.requisito] == true
            end
        end
    elseif d.acao == 'preparo' then
        local ms = tonumber(d.ms) or 0
        livro.preparoAte = ms > 0 and (agora() + ms) or 0
    elseif d.acao == 'pocao' then
        esperaDaPocao(d.tipo, d.recarga_ms)
    end
    motorAoLivro(d) -- motor.lua: resposta a um pedido do Helper
end

-- O gamelib chama este ouvinte antes do livro e sem pcall: nenhum erro daqui pode chegar ao livro.
local function aoOpcode(protocolo, opcode, buffer)
    local ok, erro = pcall(function()
        if type(buffer) ~= 'string' or buffer == '' then
            return
        end
        local status, texto = buffer:sub(1, 1), nil
        if status == 'S' then
            partes = buffer:sub(2)
            return
        elseif status == 'P' then
            partes = (partes or '') .. buffer:sub(2)
            return
        elseif status == 'E' then
            texto = (partes or '') .. buffer:sub(2)
            partes = nil
        else
            texto = buffer
        end
        local lido, d = pcall(json.decode, texto)
        if lido and type(d) == 'table' then
            aoMensagem(d)
        end
    end)
    if not ok then
        g_logger.warning('[game_fusionhelper] opcode 125: ' .. tostring(erro))
    end
end

function livroIniciar()
    if livro.ouvindo then
        return
    end
    local ok, erro = pcall(ProtocolGame.registerExtendedOpcode, OPCODE, aoOpcode)
    livro.ouvindo = ok
    if not ok then
        g_logger.warning('[game_fusionhelper] sem o opcode 125 (as magias do Helper ficam paradas): ' .. tostring(erro))
    end
end

function livroTerminar()
    if livro.ouvindo then
        pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE)
        livro.ouvindo = false
    end
end

function livroLimpar()
    livro.dados = nil
    livro.recargaAte = {}
    livro.globalAte = 0
    livro.preparoAte = 0
    livro.pocaoAte = { vida = 0, mana = 0 }
    partes = nil
end

-- O jogador andou: a barra de preparo some (o servidor corta a magia).
function livroAndou()
    livro.preparoAte = 0
end
