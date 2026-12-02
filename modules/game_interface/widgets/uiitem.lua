function UIItem:onDragEnter(mousePos)
    if self:isVirtual() then
        return false
    end

    local item = self:getItem()
    if not item then
        return false
    end

    UIDragIcon:display(item)
    self:setBorderWidth(1)
    self.currentDragThing = item
    -- Use native cursor when enabled, otherwise use custom cursor
    if modules.client_options and modules.client_options.getOption('nativeCursor') then
        g_window.setSystemCursor('cross')
    else
        g_mouse.pushCursor('target')
    end
    return true
end

function UIItem:onDragLeave(droppedWidget, mousePos)
    if self:isVirtual() then
        return false
    end
    self.currentDragThing = nil
    -- Restore cursor
    if modules.client_options and modules.client_options.getOption('nativeCursor') then
        g_window.restoreMouseCursor()
    else
        g_mouse.popCursor('target')
    end
    UIDragIcon:hide()
    self:setBorderWidth(0)
    self.hoveredWho = nil
    return true
end

function UIItem:onDrop(widget, mousePos, forced)
    self:setBorderWidth(0)

    if not self:canAcceptDrop(widget, mousePos) and not forced then
        return false
    end

    local item = widget.currentDragThing
    if not item or not item:isItem() then
        return false
    end

    if self:isVirtual() then
        UIDragIcon:hide()
    end

    local itemPos = item:getPosition()
    local itemTile = item:getTile()
    local toPos = self.position
    if not (toPos) and self:getParent() and self:getParent().slotPosition then
        toPos = self:getParent().slotPosition
    end

    if self.selectable then
        if item:isPickupable() then
            self:setItem(Item.create(item:getId(), item:getCountOrSubType()))
            return true
        end
        return false
    end

    if not itemPos then
        return false
    end

    if itemPos.x ~= 65535 and not itemTile then
        return false
    end

    if itemPos.x == toPos.x and itemPos.y == toPos.y and itemPos.z == toPos.z then
        return false
    end

    if item:getCount() > 1 then
        modules.game_interface.moveStackableItem(item, toPos)
    else
        g_game.move(item, toPos, 1)
    end

    return true
end

function UIItem:onDestroy()
    if self == g_ui.getDraggingWidget() and self.hoveredWho then
        self.hoveredWho:setBorderWidth(0)
    end

    if self:isVirtual() then
        UIDragIcon:hide()
    end

    if self.hoveredWho then
        self.hoveredWho = nil
    end
end

function UIItem:onHoverChange(hovered)
    UIWidget.onHoverChange(self, hovered)
    -- descricao do item ao passar o mouse (game_olharitem/dica.lua)
    local olhar = modules.game_olharitem
    if olhar and olhar.aoPassarMouse then
        olhar.aoPassarMouse(self, hovered)
    end

    if self:isVirtual() or not self:isDraggable() then
        local draggingWidget = g_ui.getDraggingWidget()
        if not draggingWidget or draggingWidget == self then
            UIDragIcon:hide()
        end
        return
    end

    local draggingWidget = g_ui.getDraggingWidget()
    if draggingWidget and self ~= draggingWidget then
        local gotMap = draggingWidget:getClassName() == 'UIGameMap'
        local gotItem = draggingWidget:getClassName() == 'UIItem' and not draggingWidget:isVirtual()
        if hovered and (gotItem or gotMap) then
            self:setBorderWidth(1)
            draggingWidget.hoveredWho = self
        else
            self:setBorderWidth(0)
            draggingWidget.hoveredWho = nil
        end
    end
end

function UIItem:onMouseRelease(mousePosition, mouseButton)
    if self.cancelNextRelease then
        self.cancelNextRelease = false
        return true
    end

    if self:isVirtual() then
        UIDragIcon:hide()
        return false
    end

    local item = self:getItem()
    if not item or not self:containsPoint(mousePosition) then
        return false
    end

    if modules.client_options.getOption('classicControl') and not g_platform.isMobile() and
        ((g_mouse.isPressed(MouseLeftButton) and mouseButton == MouseRightButton) or
            (g_mouse.isPressed(MouseRightButton) and mouseButton == MouseLeftButton)) then
        g_game.look(item)
        self.cancelNextRelease = true
        return true
    elseif mouseButton == MouseRightButton and modules.game_inventario and
        modules.game_inventario.cliqueDireito(item, mousePosition) then
        return true
    elseif modules.game_interface.processMouseAction(mousePosition, mouseButton, nil, item, item, nil, nil) then
        return true
    end
    return false
end

function UIItem:canAcceptDrop(widget, mousePos)
    if not self.selectable and (self:isVirtual() or not self:isDraggable()) then
        return false
    end

    if not widget or not widget.currentDragThing then
        return false
    end

    local children = rootWidget:recursiveGetChildrenByPos(mousePos)
    for i = 1, #children do
        local child = children[i]
        if child == self then
            return true
        elseif not child:isPhantom() then
            return false
        end
    end

    error('Widget ' .. self:getId() .. ' not in drop list.')
    return false
end

function UIItem:onClick(mousePos)
    if not self.selectable or not self.editable then
        return
    end

    if modules.game_itemselector then
        modules.game_itemselector.show(self)
    end
end

-- Fusion Legacy: o texto do item (recurso 117) traz os dados da peca; vira marcas no icone e uma dica por extenso.
function UIItem:onItemChange()
    local inventario = modules.game_inventario
    if not inventario or not inventario.marcar then
        return
    end
    if inventario.marcar(self) == false then -- o mesmo item de antes
        return
    end
    -- item do inventario, das bolsas e do corpo: a descricao completa aparece ao passar o mouse (game_olharitem/dica.lua)
    local item = self:getItem()
    local pos = item and item:getPosition()
    local comDica = pos and pos.x == 65535
    self:setTooltip((not self:isVirtual() and not comDica) and inventario.dica(item) or '')
end
