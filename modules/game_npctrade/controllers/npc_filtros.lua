-- Filtros da loja do NPC (Fusion Legacy, pedido do Robson em 04/12/2026): no painel da esquerda, abaixo do NPC,
-- botoes de tipo (os mesmos do inventario), de tier (T1 a T8), de ordem e "so o que posso pagar/vender".
-- A classificacao vem do game_inventario (CategoriasItens e TiersItens, gerados no mmo-jjk por
-- tools/assets/gerar_categorias_itens.py), entao a loja e o inventario sempre concordam no tipo de cada item.
-- Arquivo em ASCII: os acentos vao em escapes Latin-1 (\231 = c cedilha, \237 = i agudo, \243 = o agudo).

controllerNpcTrader.FILTROS_TIPO = {
    { id = 'todos', texto = 'Todos' },
    { id = 'arma', texto = 'Armas' },
    { id = 'armadura', texto = 'Armaduras' },
    { id = 'acessorio', texto = 'Acess\243rios' },
    { id = 'consumivel', texto = 'Consum\237veis' },
    { id = 'recurso', texto = 'Recursos' },
    { id = 'ferramenta', texto = 'Ferramentas' },
    { id = 'outro', texto = 'Outros' },
}
controllerNpcTrader.FILTROS_TIER = { 1, 2, 3, 4, 5, 6, 7, 8 }
controllerNpcTrader.ORDENS = {
    { id = 'name', texto = 'Nome' },
    { id = 'price', texto = 'Pre\231o' },
    { id = 'weight', texto = 'Peso' },
}
controllerNpcTrader.TEXTO_TIPO = 'Tipo'
controllerNpcTrader.TEXTO_TIER = 'Tier'
controllerNpcTrader.TEXTO_ORDEM = 'Ordenar por'

controllerNpcTrader.filtroTipo = 'todos'
controllerNpcTrader.filtroTier = 0 -- 0 = todos os tiers
controllerNpcTrader.soPossiveis = false
controllerNpcTrader.contagemTipo = {}
controllerNpcTrader.contagemTier = {}
controllerNpcTrader.temTier = false

local function tabelas()
    local inv = modules.game_inventario
    return (inv and inv.CategoriasItens) or {}, (inv and inv.TiersItens) or {}
end

function controllerNpcTrader:limparFiltros()
    self.filtroTipo = 'todos'
    self.filtroTier = 0
    self.soPossiveis = false
end

-- Conta quantos itens da lista atual (Comprar ou Vender) cabem em cada tipo e tier, para apagar os botoes vazios.
-- Um filtro que ficou sem item (por exemplo ao trocar de Comprar para Vender) volta para "todos".
function controllerNpcTrader:contarFiltros()
    local categorias, tiers = tabelas()
    local porTipo, porTier = { todos = 0 }, {}
    local temTier = false
    for _, item in ipairs(self.allTradeItems or {}) do
        local id = item.ptr and item.ptr:getId() or 0
        local tipo = categorias[id] or 'outro'
        local tier = tiers[id]
        item.tipo = tipo
        item.tier = tier
        porTipo.todos = porTipo.todos + 1
        porTipo[tipo] = (porTipo[tipo] or 0) + 1
        if tier then
            porTier[tier] = (porTier[tier] or 0) + 1
            temTier = true
        end
    end
    self.contagemTipo = porTipo
    self.contagemTier = porTier
    self.temTier = temTier
    if self.filtroTipo ~= 'todos' and not porTipo[self.filtroTipo] then
        self.filtroTipo = 'todos'
    end
    if self.filtroTier > 0 and not porTier[self.filtroTier] then
        self.filtroTier = 0
    end
end

function controllerNpcTrader:passaNosFiltros(item)
    if self.filtroTipo ~= 'todos' and item.tipo ~= self.filtroTipo then
        return false
    end
    if self.filtroTier > 0 and item.tier ~= self.filtroTier then
        return false
    end
    if self.soPossiveis and not self:canTradeItem(item) then
        return false
    end
    return true
end

function controllerNpcTrader:aplicarFiltros()
    self.shouldFocusFirst = true
    self:filterTradeList(self.searchText or "")
end

function controllerNpcTrader:escolherTipo(id)
    self.filtroTipo = id
    self:aplicarFiltros()
end

-- Clicar no tier marcado desmarca (volta a mostrar todos os tiers).
function controllerNpcTrader:escolherTier(tier)
    self.filtroTier = (self.filtroTier == tier) and 0 or tier
    self:aplicarFiltros()
end

function controllerNpcTrader:escolherOrdem(id)
    self.shouldFocusFirst = true
    self:setSortBy(id)
end

function controllerNpcTrader:alternarSoPossiveis()
    self.soPossiveis = not self.soPossiveis
    self:aplicarFiltros()
end

function controllerNpcTrader:textoSoPossiveis()
    if self.tradeMode == controllerNpcTrader.SELL then
        return 'S\243 o que tenho'
    end
    return 'S\243 o que posso pagar'
end

function controllerNpcTrader:dicaTipo(filtro)
    local n = self.contagemTipo[filtro.id] or 0
    return n == 1 and '1 item' or (n .. ' itens')
end

function controllerNpcTrader:dicaTier(tier)
    local n = self.contagemTier[tier] or 0
    local dica = n == 1 and '1 item' or (n .. ' itens')
    if self.filtroTier == tier then
        dica = dica .. ' (clique de novo para mostrar todos os tiers)'
    end
    return dica
end
