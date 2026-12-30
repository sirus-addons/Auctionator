AuctionatorListRenameButtonMixin = {}

local ListRenamed = Auctionator.ShoppingLists.Events.ListRenamed
local ListSelected = Auctionator.ShoppingLists.Events.ListSelected
local ListDeleted = Auctionator.ShoppingLists.Events.ListDeleted
local RenameDialogOnAccept = Auctionator.ShoppingLists.Events.RenameDialogOnAccept

function AuctionatorListRenameButtonMixin:OnLoad()
  DynamicResizeButton_Resize(self)
  self:Disable()

  self:SetUpEvents()
end

function AuctionatorListRenameButtonMixin:SetUpEvents()
  Auctionator.EventBus:RegisterSource(self, "Shopping List Rename Button")

  Auctionator.EventBus:Register(self, {
    ListSelected,
    ListDeleted,
    RenameDialogOnAccept
  })
end

function AuctionatorListRenameButtonMixin:OnClick()
  local tab = self:GetParent()
  if not self.currentList or tab.isDialogOpen or not tab:IsCurrentSelection(tab.selection) then return end
  StaticPopup_Show(Auctionator.Constants.DialogNames.RenameShoppingList, nil, nil, tab.selection)
end

function AuctionatorListRenameButtonMixin:RenameList(newListName, selection)
  if not self:GetParent():IsCurrentSelection(selection) or selection.list ~= self.currentList then return end
  if newListName ~= self.currentList.name then
    newListName = Auctionator.ShoppingLists.GetUnusedListName(newListName)

    Auctionator.ShoppingLists.Rename(
      Auctionator.ShoppingLists.ListIndex(self.currentList.name),
      newListName
    )
  end

  if self.currentList.isTemporary then
    Auctionator.ShoppingLists.MakePermanent(newListName)
  end

  Auctionator.EventBus:Fire(self, ListRenamed, self.currentList)
end

-- Renaming a temporary list doesn't have much point, so we repurpose the rename
-- button to save a temporary list
function AuctionatorListRenameButtonMixin:UpdateForTemporary()
  if self.currentList and self.currentList.isTemporary then
    self:SetText(AUCTIONATOR_L_SAVE_AS)
  else
    self:SetText(AUCTIONATOR_L_RENAME)
  end
  DynamicResizeButton_Resize(self)
end

function AuctionatorListRenameButtonMixin:ReceiveEvent(eventName, eventData, selection)
  Auctionator.Debug.Message("AuctionatorListRenameButtonMixin:ReceiveEvent " .. eventName, eventData)

  if eventName == ListSelected then
    self.currentList = eventData
    self:Enable()
  elseif eventName == ListDeleted then
    self.currentList = nil
    self:Disable()
  elseif eventName == RenameDialogOnAccept then
    self:RenameList(eventData, selection)
  end
  self:UpdateForTemporary()
end
