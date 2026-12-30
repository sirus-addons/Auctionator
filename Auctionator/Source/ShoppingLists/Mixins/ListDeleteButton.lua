AuctionatorListDeleteButtonMixin = {}

local ListSelected = Auctionator.ShoppingLists.Events.ListSelected
local ListDeleted = Auctionator.ShoppingLists.Events.ListDeleted
local DeleteDialogOnAccept = Auctionator.ShoppingLists.Events.DeleteDialogOnAccept

function AuctionatorListDeleteButtonMixin:OnLoad()
  DynamicResizeButton_Resize(self)
  self:Disable()

  self:SetUpEvents()
end

function AuctionatorListDeleteButtonMixin:SetUpEvents()
  Auctionator.EventBus:RegisterSource(self, "Shopping List Delete Button")

  Auctionator.EventBus:Register(self, { ListSelected, ListDeleted, DeleteDialogOnAccept })
end

function AuctionatorListDeleteButtonMixin:ReceiveEvent(eventName, eventData)
  Auctionator.Debug.Message("AuctionatorListDeleteButtonMixin:ReceiveEvent " .. eventName, eventData)

  if eventName == ListSelected then
    self.currentList = eventData
    self:SetEnabled(self.currentList ~= nil)
  elseif eventName == ListDeleted then
    self.currentList = nil
    self:Disable()
  elseif eventName == DeleteDialogOnAccept then
    self:DeleteList(eventData)
  end
end

function AuctionatorListDeleteButtonMixin:OnClick()
  local tab = self:GetParent()
  if not self.currentList or tab.isDialogOpen or not tab:IsCurrentSelection(tab.selection) then return end
  local dialog = Auctionator.Constants.DialogNames.DeleteShoppingList
  StaticPopup_Show(dialog, self.currentList.name, nil, tab.selection)
end

function AuctionatorListDeleteButtonMixin:DeleteList(selection)
  if not self:GetParent():IsCurrentSelection(selection) or selection.list ~= self.currentList then return end

  Auctionator.ShoppingLists.Delete(self.currentList.name)

  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListDeleted)
end
