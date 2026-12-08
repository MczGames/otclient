-- Equipamento visivel no outfit 3D: cada tipo de item (espada, arco, escudo, elmo...) e uma camada (um outfit so com o
-- item, renderizado do mesmo 3D) que o cliente desenha por cima do corpo, com a mesma direcao e o mesmo quadro do andar.
-- data/equip3d.json: outfits 3D, camada (outfit) de cada chave e chave de cada item. Sem o arquivo o modulo nao faz nada.
-- Proprio personagem: pelo inventario. Outros jogadores: o servidor conta os itens (opcode 141, docs/protocolo.md).

local OPCODE = 141
local BASE_ID = 1000   -- id do paperdoll = 1000 + outfit da camada (o game_paperdolls usa 1 a 5)
local SLOTS = { InventorySlotRight, InventorySlotLeft, InventorySlotHead }

local cfg = nil
local doServidor = {}  -- [id da criatura] = {direita, esquerda, cabeca} (ids dos itens)
local fila = {}        -- jogadores que apareceram e ainda nao foram pedidos
local eventoFila = nil

local function carregar()
  if not g_resources.fileExists('/equip3d.json') then
    return nil
  end
  local ok, dados = pcall(function() return json.decode(g_resources.readFileContents('/equip3d.json')) end)
  if not ok or type(dados) ~= 'table' or type(dados.camadas) ~= 'table' then
    g_logger.warning('[equip3d] data/equip3d.json invalido')
    return nil
  end
  dados.eh3d = {}
  for _, o in ipairs(dados.outfits or {}) do dados.eh3d[o] = true end
  dados.itens = dados.itens or {}
  for _, outfit in pairs(dados.camadas) do
    if not g_paperdolls.getById(BASE_ID + outfit) then   -- o getById avisa no log quando ainda nao existe
      g_paperdolls.register(BASE_ID + outfit, outfit)
    end
  end
  return dados
end

local function chavesDosItens(ids)
  local lista = {}
  for _, id in ipairs(ids or {}) do
    local chave = id and id ~= 0 and cfg.itens[tostring(id)]
    if chave and cfg.camadas[chave] then
      table.insert(lista, chave)
    end
  end
  return lista
end

-- desenha as camadas das chaves (na ordem: mao direita, mao esquerda, cabeca) no ser, se o outfit dele for 3D
local function aplicar(creature, chaves)
  if not cfg or not creature then return end
  for _, outfit in pairs(cfg.camadas) do
    creature:detachPaperdollById(BASE_ID + outfit)
  end
  if not cfg.eh3d[creature:getOutfit().type] then return end
  for ordem, chave in ipairs(chaves or {}) do
    local base = g_paperdolls.getById(BASE_ID + cfg.camadas[chave])
    if base then
      local pd = base:clone()
      -- o game_paperdolls trata o attach/detach de todo paperdoll pela tabela dele, que nao tem estas camadas
      pd.onAttach = function() end
      pd.onDetach = function() end
      pd:setPriority(10 + ordem)
      pd:setOnTop(true)
      creature:attachPaperdoll(pd)
    end
  end
end

local function atualizarLocal()
  local p = g_game.getLocalPlayer()
  if not cfg or not p then return end
  local ids = {}
  for k, slot in ipairs(SLOTS) do
    local item = p:getInventoryItem(slot)
    ids[k] = item and item:getId() or 0
  end
  aplicar(p, chavesDosItens(ids))
end

local function atualizar(creature)
  if creature:isLocalPlayer() then
    atualizarLocal()
  else
    aplicar(creature, chavesDosItens(doServidor[creature:getId()]))
  end
end

-- pede ao servidor o equipamento de quem apareceu (juntando os que aparecem no mesmo instante)
local function pedirFila()
  eventoFila = nil
  local protocolo = g_game.getProtocolGame()
  if not protocolo or not next(fila) then
    fila = {}
    return
  end
  local ids = {}
  for id in pairs(fila) do
    table.insert(ids, id)
    if #ids >= 60 then break end
  end
  for _, id in ipairs(ids) do fila[id] = nil end
  protocolo:sendExtendedOpcode(OPCODE, 'pedir ' .. table.concat(ids, ','))
  if next(fila) then
    eventoFila = scheduleEvent(pedirFila, 100)
  end
end

local function aoAparecer(creature)
  if not cfg or not creature:isPlayer() or creature:isLocalPlayer() then return end
  if doServidor[creature:getId()] then
    atualizar(creature)
  end
  fila[creature:getId()] = true
  if not eventoFila then
    eventoFila = scheduleEvent(pedirFila, 150)
  end
end

local function aoReceber(protocol, opcode, dados)
  if not cfg or type(dados) ~= 'table' or type(dados.e) ~= 'table' then return end
  for _, e in ipairs(dados.e) do
    local id, itens = tonumber(e[1]), e[2]
    if id and type(itens) == 'table' then
      doServidor[id] = itens
      local creature = g_map.getCreatureById(id)
      if creature and not creature:isLocalPlayer() then
        aplicar(creature, chavesDosItens(itens))
      end
    end
  end
end

local function aoMudarInventario(player)
  if player:isLocalPlayer() then
    scheduleEvent(atualizarLocal, 1)
  end
end

local function aoMudarOutfit(creature)
  scheduleEvent(function() atualizar(creature) end, 1)
end

local function aoEntrar()
  doServidor = {}
  fila = {}
  scheduleEvent(atualizarLocal, 500)
end

local function aoSair()
  doServidor = {}
  fila = {}
end

function init()
  cfg = carregar()
  if not cfg then return end
  -- ligado ja no carregamento (antes do login): o cliente guarda "sem funcao" por objeto e campo e nao chama de novo
  connect(LocalPlayer, { onInventoryChange = aoMudarInventario })
  connect(Creature, { onAppear = aoAparecer, onOutfitChange = aoMudarOutfit })
  connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
  if g_game.isOnline() then aoEntrar() end
end

function terminate()
  if not cfg then return end
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  disconnect(LocalPlayer, { onInventoryChange = aoMudarInventario })
  disconnect(Creature, { onAppear = aoAparecer, onOutfitChange = aoMudarOutfit })
  disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
  if eventoFila then removeEvent(eventoFila) end
  local p = g_game.getLocalPlayer()
  if p then aplicar(p, {}) end
  cfg = nil
end

-- para testar pelo terminal do cliente: modules.game_equip3d.Equip3d
Equip3d = {
  atualizar = atualizarLocal, aplicar = aplicar,
  cfg = function() return cfg end, doServidor = function() return doServidor end,
}
