AuctionatorShoppingListDropdownMixin = {}

function AuctionatorShoppingListDropdownMixin:OnLoad()
  UIDropDownMenu_Initialize(self, self.Initialize, "taint prevention")
  UIDropDownMenu_SetWidth(self, 190)

  self.searchNextTime = true
  self:SetUpEvents()
end

function AuctionatorShoppingListDropdownMixin:OnShow()
  if not self.searchNextTime then
    return
  end
  self.searchNextTime = false

  local listName = Auctionator.Config.Get(Auctionator.Config.Options.DEFAULT_LIST)

  if listName == Auctionator.Constants.NO_LIST then
    return
  end

  local listIndex = Auctionator.ShoppingLists.ListIndex(listName)

  if listIndex ~= nil then
    self:SelectList(Auctionator.ShoppingLists.Lists[listIndex])
  end
end

function AuctionatorShoppingListDropdownMixin:OnEvent(eventName, ...)
  if eventName == "AUCTION_HOUSE_CLOSED" then
    self.searchNextTime = true
  end
end

function AuctionatorShoppingListDropdownMixin:SetUpEvents()
  Auctionator.EventBus:RegisterSource(self, "Shopping List Dropdown")

  Auctionator.EventBus:Register(self, {
    Auctionator.ShoppingLists.Events.ListCreated,
    Auctionator.ShoppingLists.Events.ListDeleted,
    Auctionator.ShoppingLists.Events.ListImported,
    Auctionator.ShoppingLists.Events.ListRenamed
  })
  FrameUtil.RegisterFrameForCustomEvents(self, {
    "AUCTION_HOUSE_CLOSED"
  })
end

function AuctionatorShoppingListDropdownMixin:Initialize()
  local listEntry

  for index, list in ipairs(Auctionator.ShoppingLists.Lists) do
    listEntry = UIDropDownMenu_CreateInfo()
    listEntry.notCheckable = true
    listEntry.text = list.name
    listEntry.value = index
    local selected = list
    listEntry.func = function()
      self:SelectList(selected)
    end

    UIDropDownMenu_AddButton(listEntry)
  end
end

function AuctionatorShoppingListDropdownMixin:SelectList(selectedList, search)
  if not selectedList or Auctionator.ShoppingLists.Lists[Auctionator.ShoppingLists.ListIndex(selectedList.name)] ~= selectedList then return end
  Auctionator.ShoppingLists.CancelPendingImport()
  UIDropDownMenu_SetText(self, selectedList.name)
  Auctionator.EventBus:Fire(self, Auctionator.ShoppingLists.Events.ListSelected, selectedList, search)
end

function AuctionatorShoppingListDropdownMixin:ReceiveEvent(eventName, eventData, search)
  if eventName == Auctionator.ShoppingLists.Events.ListDeleted then
    Auctionator.ShoppingLists.CancelPendingImport()
  end
  if eventName ~= Auctionator.ShoppingLists.Events.ListRenamed then
    UIDropDownMenu_Initialize(self, self.Initialize, "taint prevention")
  end

  if eventName == Auctionator.ShoppingLists.Events.ListCreated then
    self:SelectList(eventData, search)
  end

  if eventName == Auctionator.ShoppingLists.Events.ListRenamed then
    self:SelectList(eventData)
  end

  if eventName == Auctionator.ShoppingLists.Events.ListDeleted then
    UIDropDownMenu_SetText(self, "")
  end
end
