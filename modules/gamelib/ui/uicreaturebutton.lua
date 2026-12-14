-- @docclass
UICreatureButton = extends(UIWidget, 'UICreatureButton')

local CreatureButtonColors = {
    onIdle = {
        notHovered = '#888888',
        hovered = '#FFFFFF'
    },
    onTargeted = {
        notHovered = '#FF0000',
        hovered = '#FF8888'
    },
    onFollowed = {
        notHovered = '#00FF00',
        hovered = '#88FF88'
    }
}

local LifeBarColors = {} -- Must be sorted by percentAbove
table.insert(LifeBarColors, {
    percentAbove = 92,
    color = '#00BC00'
})
table.insert(LifeBarColors, {
    percentAbove = 60,
    color = '#50A150'
})
table.insert(LifeBarColors, {
    percentAbove = 30,
    color = '#A1A100'
})
table.insert(LifeBarColors, {
    percentAbove = 8,
    color = '#BF0A0A'
})
table.insert(LifeBarColors, {
    percentAbove = 3,
    color = '#910F0F'
})
table.insert(LifeBarColors, {
    percentAbove = -1,
    color = '#850C0C'
})

-- O motor de 12/12/2026 manda o nivel no fim do nome dos monstros ("Colhedor Lv 10"), e a lista de batalha e estreita:
-- o fim de um nome comprido ficava cortado, e o que sumia era justamente o nivel. Quando o nome nao cabe, a especie e
-- encurtada com "..." e o " Lv N" fica inteiro ("Clerigo Dos Colh... Lv 13"). Nome sem nivel (jogador, NPC) so ganha o "...".
local SUFIXO_NIVEL = '^(.-)( Lv %d+)$'
local RETICENCIAS = '...'
local FOLGA_DIREITA = 2 -- px livres entre o fim do nome e a borda direita do botao
local LARGURA_ICONE = 15 -- cada iconsMonsterSlot: 11 px mais 4 de margem

local function encurtado(especie, letras, sufixo)
    local inicio = especie:sub(1, letras):gsub('%s+$', '')
    return inicio .. RETICENCIAS .. sufixo
end

function UICreatureButton.create()
    local button = UICreatureButton.internalCreate()
    button:setFocusable(false)
    button.creature = nil
    button.isHovered = false
    button.isTarget = false
    button.isFollowed = false
    return button
end

function UICreatureButton.getCreatureButtonColors()
    return CreatureButtonColors
end

function UICreatureButton:setCreature(creature)
    self.creature = creature
end

function UICreatureButton:getCreature()
    return self.creature
end

function UICreatureButton:getCreatureId()
    return self.creature:getId()
end

function UICreatureButton:setup(creature, onlyOutfit)
    self.creature = creature

    local creatureWidget = self:getChildById('creature')
    local labelWidget = self:getChildById('label')
    --local lifeBarWidget = self:getChildById('lifeBar')

    self.nomeInteiro = creature:getName()
    labelWidget:setText(self.nomeInteiro)
    if onlyOutfit == true then
        creatureWidget:setOutfit(creature:getOutfit())
    else
        creatureWidget:setCreature(creature)
    end

    self:setId('CreatureButton_' .. creature:getName():gsub('%s', '_'))
    self:setLifeBarPercent(creature:getHealthPercent())

    -- caveira e emblema mudam onde o nome comeca; o nome e ajustado uma vez so, no fim
    self.montando = true
    self:updateSkull(creature:getSkull())
    self:updateEmblem(creature:getEmblem())
    self:updateIcons(creature:getIcons())
    self.montando = false
    self:ajustarNome()
end

-- Largura que o nome pode ocupar: do comeco do label ate a borda direita do botao, menos os icones de monstro.
function UICreatureButton:larguraDoNome()
    local label = self:getChildById('label')
    local direita = self:getX() + self:getWidth() - FOLGA_DIREITA
    local creature = self.creature
    if creature and creature:isMonster() then
        local icones = creature:getIcons()
        if icones and #icones > 0 then
            direita = direita - math.min(#icones, 3) * LARGURA_ICONE
        end
    end
    return direita - label:getX()
end

-- Escreve o nome inteiro e, se nao couber, procura (busca binaria) quantas letras da especie cabem antes do "..." e do nivel.
function UICreatureButton:ajustarNome()
    local nome = self.nomeInteiro
    local label = self:getChildById('label')
    if not nome or not label then
        return
    end
    label:setText(nome)
    local largura = self:larguraDoNome()
    if largura <= 0 or label:getWidth() <= largura then
        return
    end
    local especie, sufixo = nome:match(SUFIXO_NIVEL)
    if not especie then
        especie, sufixo = nome, ''
    end
    local letras, menor, maior = 0, 1, #especie - 1
    while menor <= maior do
        local meio = math.floor((menor + maior) / 2)
        label:setText(encurtado(especie, meio, sufixo))
        if label:getWidth() <= largura then
            letras, menor = meio, meio + 1
        else
            maior = meio - 1
        end
    end
    label:setText(encurtado(especie, letras, sufixo))
end

-- O botao so ganha a largura certa quando entra na lista, e ela muda se a janela for para um painel de outra largura.
-- O motor chama com (novo, antigo).
function UICreatureButton:onGeometryChange(newRect, oldRect)
    if newRect.width ~= oldRect.width then
        self:ajustarNome()
    end
end

function UICreatureButton:update()
    local color = CreatureButtonColors.onIdle
    if self.isTarget then
        color = CreatureButtonColors.onTargeted
    elseif self.isFollowed then
        color = CreatureButtonColors.onFollowed
    end
    color = self.isHovered and color.hovered or color.notHovered

    if self.isHovered or self.isTarget or self.isFollowed then
        self.creature:showStaticSquare(color)
        self:getChildById('creature'):setBorderWidth(1)
        self:getChildById('creature'):setBorderColor(color)
        self:getChildById('label'):setColor(color)
    else
        self.creature:hideStaticSquare()
        self:getChildById('creature'):setBorderWidth(0)
        self:getChildById('label'):setColor(color)
    end
end

function UICreatureButton:updateSkull(skullId)
    if not self.creature then
        return
    end
    local skullId = skullId or self.creature:getSkull()
    local skullWidget = self:getChildById('skull')
    local labelWidget = self:getChildById('label')

    if skullId ~= SkullNone then
        skullWidget:setWidth(skullWidget:getHeight())
        local imagePath = getSkullImagePath(skullId)
        skullWidget:setImageSource(imagePath)
        labelWidget:setMarginLeft(5)
    else
        skullWidget:setWidth(0)
        if self.creature:getEmblem() == EmblemNone then
            labelWidget:setMarginLeft(2)
        end
    end
    if not self.montando then
        self:ajustarNome()
    end
end

function UICreatureButton:updateEmblem(emblemId)
    if not self.creature then
        return
    end
    local emblemId = emblemId or self.creature:getEmblem()
    local emblemWidget = self:getChildById('emblem')
    local labelWidget = self:getChildById('label')

    if emblemId ~= EmblemNone then
        emblemWidget:setWidth(emblemWidget:getHeight())
        local imagePath = getEmblemImagePath(emblemId)
        emblemWidget:setImageSource(imagePath)
        emblemWidget:setMarginLeft(5)
        labelWidget:setMarginLeft(5)
    else
        emblemWidget:setWidth(0)
        emblemWidget:setMarginLeft(0)
        if self.creature:getSkull() == SkullNone then
            labelWidget:setMarginLeft(2)
        end
    end
    if not self.montando then
        self:ajustarNome()
    end
end

function UICreatureButton:setLifeBarPercent(percent)
    local lifeBarWidget = self:getChildById('lifeBar')
    lifeBarWidget:setPercent(percent)

    local color
    for i, v in pairs(LifeBarColors) do
        if percent > v.percentAbove then
            color = v.color
            break
        end
    end

    lifeBarWidget:setBackgroundColor(color)
end

function UICreatureButton:updateIcons(icons)
    if not self.creature or not icons or #icons == 0 then
        return
    end
    if not self.creature:isMonster() then
        return
    end
    for index, iconData in pairs(icons) do
        if index > 3 then
            break
        end
        local iconId = iconData[1] -- uint8_t icon
        -- local category = iconData[2] -- uint8_t category  
        -- local count = iconData[3] -- uint16_t count
        local widget = self:getChildById('iconsMonsterSlot' .. index)
        if widget then
            widget:setImageSource("/images/game/creatureicons/modifications")
            widget:setImageClip(torect((iconId - 1) * 11 .. ' 0 11 11'))
        end
    end
end

function UICreatureButton:resetState()
    self.nomeInteiro = nil
    self.isHovered = false
    self.isTarget = false
    self.isFollowed = false
    if self.creature then
        self.creature:hideStaticSquare()
    end
    self:getChildById('creature'):setBorderWidth(0)
    self:getChildById('label'):setColor(CreatureButtonColors.onIdle.notHovered)
    self:getChildById('skull'):setImageSource('')
    self:getChildById('emblem'):setImageSource('')
    for i = 1, 3 do
        self:getChildById('iconsMonsterSlot' .. i):setImageSource('')
    end
end
