AuctionatorListSearchButtonMixin = {}

function AuctionatorListSearchButtonMixin:OnLoad()
  Auctionator.Debug.Message("AuctionatorListSearchButtonMixin:OnLoad()")

  DynamicResizeButton_Resize(self)
  self:Disable()

  self:SetUpEvents()
end

function AuctionatorListSearchButtonMixin:SetUpEvents()
  -- Auctionator Events
  Auctionator.EventBus:RegisterSource(self, "List Search Button")

  Auctionator.EventBus:Register(self, {
    Auctionator.ShoppingLists.Events.ListSelected,
    Auctionator.ShoppingLists.Events.ListDeleted,
    Auctionator.ShoppingLists.Events.ListSearchStarted,
    Auctionator.ShoppingLists.Events.ListSearchEnded,
    Auctionator.ShoppingLists.Events.DialogOpened,
    Auctionator.ShoppingLists.Events.DialogClosed
  })
end

function AuctionatorListSearchButtonMixin:OnClick()
  if self.currentList and self:IsEnabled() then
    Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListSearchRequested, self.currentList)
  end
end

function AuctionatorListSearchButtonMixin:ReceiveEvent(eventName, eventData)
  Auctionator.Debug.Message("AuctionatorListSearchButtonMixin:ReceiveEvent " .. eventName, eventData)

  local events = Auctionator.ShoppingLists.Events
  if eventName == events.ListSelected then
    self.currentList = eventData
  elseif eventName == events.ListDeleted then
    self.currentList = nil
  elseif eventName == events.ListSearchStarted or eventName == events.ListSearchEnded then
    self.searching = eventName == events.ListSearchStarted
  elseif eventName == events.DialogOpened or eventName == events.DialogClosed then
    self.dialogOpen = eventName == events.DialogOpened
  end
  self:SetEnabled(self.currentList ~= nil and not self.searching and not self.dialogOpen)
end
