AuctionatorShoppingListTabMixin = {}

local ListDeleted = Auctionator.ShoppingLists.Events.ListDeleted
local ListSelected = Auctionator.ShoppingLists.Events.ListSelected
local ListItemSelected = Auctionator.ShoppingLists.Events.ListItemSelected
local EditListItem = Auctionator.ShoppingLists.Events.EditListItem
local DialogOpened = Auctionator.ShoppingLists.Events.DialogOpened
local DialogClosed = Auctionator.ShoppingLists.Events.DialogClosed
local ShowHistoricalPrices = Auctionator.ShoppingLists.Events.ShowHistoricalPrices

function AuctionatorShoppingListTabMixin:OnLoad()
  Auctionator.Debug.Message("AuctionatorShoppingListTabMixin:OnLoad()")

  Auctionator.ShoppingLists.InitializeDialogs()

  self:SetUpEvents()
  self:SetUpAddItemDialog()
  self:SetUpEditItemDialog()
  self:SetUpExportDialog()
  self:SetUpImportDialog()
  self:SetUpExportCSVDialog()
  self:SetUpItemHistoryDialog()

  -- Add Item button starts in the default state until a list is selected
  self.AddItem:Disable()

  self.ResultsListing:Init(self.DataProvider)
end

function AuctionatorShoppingListTabMixin:SetUpEvents()
  -- System Events
  self:RegisterCustomEvent("AUCTION_HOUSE_CLOSED")

  -- Auctionator Events
  Auctionator.EventBus:RegisterSource(self, "Auctionator Shopping List Tab")
  Auctionator.EventBus:Register(self, { ListSelected, ListDeleted, ListItemSelected, EditListItem, DialogOpened, DialogClosed,
    ShowHistoricalPrices, Auctionator.ShoppingLists.Events.ListImported })
end

function AuctionatorShoppingListTabMixin:SetUpAddItemDialog()
  self.addItemDialog = CreateFrame("Frame", "AuctionatorAddItemFrame", self, "AuctionatorShoppingItemTemplate")
  self.addItemDialog:Init(AUCTIONATOR_L_LIST_ADD_ITEM_HEADER, AUCTIONATOR_L_ADD_ITEM)
  self.addItemDialog:SetPoint("CENTER")

  self.addItemDialog:SetOnFinishedClicked(function(newItemString)
    self:AddItemToList(newItemString)
  end)
end

function AuctionatorShoppingListTabMixin:SetUpEditItemDialog()
  self.editItemDialog = CreateFrame("Frame", "AuctionatorEditItemFrame", self, "AuctionatorShoppingItemTemplate")
  self.editItemDialog:Init(AUCTIONATOR_L_LIST_EDIT_ITEM_HEADER, AUCTIONATOR_L_EDIT_ITEM)
  self.editItemDialog:SetPoint("CENTER")

  self.editItemDialog:SetOnFinishedClicked(function(newItemString)
    self:ReplaceItemInList(newItemString)
  end)
end

function AuctionatorShoppingListTabMixin:SetUpExportDialog()
  self.exportDialog = CreateFrame("Frame", "AuctionatorExportListFrame", self, "AuctionatorExportListTemplate")
  self.exportDialog:SetPoint("CENTER")
end

function AuctionatorShoppingListTabMixin:SetUpImportDialog()
  self.importDialog = CreateFrame("Frame", "AuctionatorImportListFrame", self, "AuctionatorImportListTemplate")
  self.importDialog:SetPoint("CENTER")
end

function AuctionatorShoppingListTabMixin:SetUpExportCSVDialog()
  self.exportCSVDialog = CreateFrame("Frame", "AuctionatorExportCSVDialog", self, "AuctionatorExportTextFrame")
  self.exportCSVDialog:SetPoint("CENTER")
  self.exportCSVDialog:SetOpeningEvents(DialogOpened, DialogClosed)
end

function AuctionatorShoppingListTabMixin:SetUpItemHistoryDialog()
  self.itemHistoryDialog = CreateFrame("Frame", "AuctionatorItemHistoryFrame", self, "AuctionatorItemHistoryTemplate")
  self.itemHistoryDialog:SetPoint("CENTER")
  self.itemHistoryDialog:Init()
end

function AuctionatorShoppingListTabMixin:OnShow()
  self:SetSelection(self.selectedList)
end

function AuctionatorShoppingListTabMixin:CloseEditors()
  self.addingTo, self.editing, self.editingItemIndex, self.editingTerm = nil, nil, nil, nil
  self.addItemDialog:Hide()
  self.editItemDialog:Hide()
  StaticPopup_Hide(Auctionator.Constants.DialogNames.DeleteShoppingList)
  StaticPopup_Hide(Auctionator.Constants.DialogNames.RenameShoppingList)
end

function AuctionatorShoppingListTabMixin:OnHide()
  Auctionator.ShoppingLists.CancelPendingImport()
  self.selection = nil
  self:CloseEditors()
  StaticPopup_Hide(Auctionator.Constants.DialogNames.CreateShoppingList)
  self.ScrollList.searchProvider:CancelSearch()
end

function AuctionatorShoppingListTabMixin:OnEvent(event, ...)
  self:OnHide()
  self.addItemDialog:ResetAll()
end

function AuctionatorShoppingListTabMixin:SetSelection(list)
  self:CloseEditors()
  self.selectedList = list
  self.selection = list and { list = list, items = list.items }
  self.AddItem:SetEnabled(list ~= nil and not self.isDialogOpen)
end

function AuctionatorShoppingListTabMixin:IsCurrentSelection(selection)
  if not selection or selection ~= self.selection or not self:IsVisible() then return false end
  local list = self.selectedList
  return list == selection.list and list.items == selection.items
    and Auctionator.ShoppingLists.Lists[Auctionator.ShoppingLists.ListIndex(list.name)] == list
end

function AuctionatorShoppingListTabMixin:ReceiveEvent(eventName, eventData, items, term)
  if eventName == ListSelected then
    self:SetSelection(eventData)
  elseif eventName == ListDeleted then
    self:SetSelection(nil)
  elseif eventName == Auctionator.ShoppingLists.Events.ListImported and self.selectedList == eventData then
    self.ListDropdown:SelectList(eventData, false)

  elseif eventName == DialogOpened then
    self.isDialogOpen = true
    self.AddItem:Disable()
    self.Export:Disable()
    self.Import:Disable()
    self.ExportCSV:Disable()
  elseif eventName == DialogClosed then
    self.isDialogOpen = false
    self.AddItem:SetEnabled(self.selectedList ~= nil)
    self.Export:Enable()
    self.Import:Enable()
    self.ExportCSV:Enable()

  elseif eventName == ShowHistoricalPrices and not self.isDialogOpen then
    self.itemHistoryDialog:Show()

  elseif eventName == EditListItem and not self.isDialogOpen then
    if items and (not self.selectedList or items ~= self.selectedList.items or items[eventData] ~= term) then return end
    self.editingItemIndex = eventData
    self:EditItemClicked()
  end
end

function AuctionatorShoppingListTabMixin:AddItemToList(newItemString)
  local selection = self.addingTo
  self.addingTo = nil
  if not self:IsCurrentSelection(selection) then return end

  table.insert(self.selectedList.items, newItemString)

  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListItemAdded, self.selectedList)
end

function AuctionatorShoppingListTabMixin:ReplaceItemInList(newItemString)
  local selection, index, term = self.editing, self.editingItemIndex, self.editingTerm
  self.editing, self.editingItemIndex, self.editingTerm = nil, nil, nil
  if not self:IsCurrentSelection(selection) or not term or selection.items[index] ~= term then return end

  selection.items[index] = newItemString

  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListItemReplaced, self.selectedList)
end

function AuctionatorShoppingListTabMixin:AddItemClicked()
  if self.isDialogOpen or not self:IsCurrentSelection(self.selection) then return end
  self.addingTo = self.selection
  self.addItemDialog:Show()
end

function AuctionatorShoppingListTabMixin:EditItemClicked()
  if self.isDialogOpen or not self:IsCurrentSelection(self.selection) then return end
  local term = self.selectedList.items[self.editingItemIndex]
  if not term then return end
  self.editing, self.editingTerm = self.selection, term
  self.editItemDialog:Show()
  self.editItemDialog:SetItemString(term)
end

function AuctionatorShoppingListTabMixin:ImportListsClicked()
  self.importDialog:Show()
end

function AuctionatorShoppingListTabMixin:ExportListsClicked()
  self.exportDialog:Show()
end

function AuctionatorShoppingListTabMixin:ExportCSVClicked()
  self.DataProvider:GetCSV(function(result)
    self.exportCSVDialog:SetExportString(result)
    self.exportCSVDialog:Show()
  end)
end
