AuctionatorScrollListLineMixin = CreateFromMixins(
  ScrollListLineMixin,
  TableBuilderRowMixin
)

function AuctionatorScrollListLineMixin:InitLine(currentList)
  Auctionator.Debug.Message("AuctionatorScrollListLineMixin:InitLine()")

  Auctionator.EventBus:RegisterSource(self, "Shopping List Line Item")

  Auctionator.EventBus:Register(self, {
    Auctionator.ShoppingLists.Events.ListDeleted,
    Auctionator.ShoppingLists.Events.ListSearchStarted,
    Auctionator.ShoppingLists.Events.ListSearchEnded,
    Auctionator.ShoppingLists.Events.DialogOpened,
    Auctionator.ShoppingLists.Events.DialogClosed,
  })

  self.currentList = currentList
  self.items = currentList and currentList.items
end

function AuctionatorScrollListLineMixin:ReceiveEvent(eventName, eventData, ...)
  local events = Auctionator.ShoppingLists.Events
  if eventName == events.ListDeleted then
    self.currentList, self.items = nil, nil
  elseif eventName == events.ListSearchStarted or eventName == events.ListSearchEnded then
    self.searching = eventName == events.ListSearchStarted
  elseif eventName == events.DialogOpened or eventName == events.DialogClosed then
    self.dialogOpen = eventName == events.DialogOpened
  end
  self:UpdateEnabled()
end

function AuctionatorScrollListLineMixin:UpdateEnabled()
  self:SetEnabled(self.currentList ~= nil and not self.searching and not self.dialogOpen)
end

function AuctionatorScrollListLineMixin:GetListIndex()
  if not self:IsEnabled() or not self:IsVisible() or not self.currentList or self.currentList.items ~= self.items then return end
  if self.dataIndex and self.searchTerm and self.items[self.dataIndex] == self.searchTerm then
    return self.dataIndex
  end
end

function AuctionatorScrollListLineMixin:DeleteItem()
  local itemIndex = self:GetListIndex()
  if not itemIndex then return end

  table.remove(self.items, itemIndex)
  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListItemDeleted)
end

function AuctionatorScrollListLineMixin:EditItem()
  local itemIndex = self:GetListIndex()
  if not itemIndex then return end

  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.EditListItem, itemIndex, self.items, self.searchTerm)
end

function AuctionatorScrollListLineMixin:ShiftItem(amount)
  local index = self:GetListIndex()
  if not index or not self.items[index + amount] then return end

  self.items[index], self.items[index + amount] = self.items[index + amount], self.items[index]
  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListOrderChanged)
end

function AuctionatorScrollListLineMixin:UpdateDisplay()
  self.Text:SetText(Auctionator.Search.PrettifySearchString(self.searchTerm))
end

function AuctionatorScrollListLineMixin:Populate(searchTerm, dataIndex)
  if self.dataIndex ~= dataIndex or self.searchTerm ~= searchTerm then self.dragStartY = nil end
  self.searchTerm = searchTerm
  self.dataIndex = dataIndex
end

local function ComposeTooltip(searchTerm)
  local tooltipDetails = Auctionator.Search.ComposeTooltip(searchTerm)

  GameTooltip:SetText(tooltipDetails.title, 1, 1, 1, 1)

  for _, line in ipairs(tooltipDetails.lines) do
    if line[2] == AUCTIONATOR_L_ANY_LOWER then
      -- Faded line when no filter set
      GameTooltip:AddDoubleLine(line[1], line[2], 0.4, 0.4, 0.4, 0.4, 0.4, 0.4)

    else
      GameTooltip:AddDoubleLine(
        line[1],
        WHITE_FONT_COLOR:WrapTextInColorCode(line[2])
      )
    end
  end
end

function AuctionatorScrollListLineMixin:ShowTooltip()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  ComposeTooltip(self.searchTerm)
  GameTooltip:Show()
end

function AuctionatorScrollListLineMixin:HideTooltip()
  GameTooltip:Hide()
end

function AuctionatorScrollListLineMixin:DetectDragStart()
  --If the mouse leaves above this point, its been dragged up, and if dragged
  --down, it has been dragged below this point
  self.dragStartY = select(2, GetCursorPosition())
end

function AuctionatorScrollListLineMixin:DetectDragEnd()
  if self.dragStartY and IsMouseButtonDown("LeftButton") then
    local y = select(2, GetCursorPosition())
    if y > self.dragStartY then
      self:ShiftItem(-1)
    elseif y < self.dragStartY then
      self:ShiftItem(1)
    end
  end
end

function AuctionatorScrollListLineMixin:OnEnter()
  -- Have to override since we arent building rows (see TableBuilder.lua)

  -- Our stuff
  self:ShowTooltip()

  self:DetectDragStart()
end

function AuctionatorScrollListLineMixin:OnLeave()
  -- Have to override since we arent building rows (see TableBuilder.lua)

  -- Our stuff
  self:HideTooltip()

  self:DetectDragEnd()
end

function AuctionatorScrollListLineMixin:OnSelected()
  if self:GetListIndex() then
    Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListItemSelected, self.searchTerm, self.items)
  end
end
