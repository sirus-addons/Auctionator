local BAG_TABLE_LAYOUT = { }
local BAG_EVENTS = {
  "BAG_UPDATE",
  "GET_ITEM_INFO_RECEIVED",
}
local BAG_AUCTIONATOR_EVENTS = {
  Auctionator.Selling.Events.BagRefresh,
}

AuctionatorBagDataProviderMixin = CreateFromMixins(AuctionatorDataProviderMixin)

function AuctionatorBagDataProviderMixin:Reload()
  if self.pendingReload then return end
  local token = {}
  self.pendingReload = token
  self:Reset()
  self:LoadBagData()

  --Reload once more, as in some cases a full scan running/having run will cause
  --the initial load to miss items and some information
  C_Timer.After(0.01, function()
    if self.pendingReload ~= token then return end
    self.pendingReload = nil
    self:Reset()
    self:LoadBagData()
  end)
end

function AuctionatorBagDataProviderMixin:ReceiveEvent(event)
  if event == Auctionator.Selling.Events.BagRefresh then
    self:Reload()
  end
end

function AuctionatorBagDataProviderMixin:OnShow()
  FrameUtil.RegisterFrameForEvents(self, BAG_EVENTS)
  Auctionator.EventBus:Register(self, BAG_AUCTIONATOR_EVENTS)

  self:Reload()
end

function AuctionatorBagDataProviderMixin:OnHide()
  self.pendingReload = nil
  FrameUtil.UnregisterFrameForEvents(self, BAG_EVENTS)
  Auctionator.EventBus:Unregister(self, BAG_AUCTIONATOR_EVENTS)
end

local function IsIgnoredItemKey(itemKey)
  local keyString = Auctionator.Utilities.ItemKeyString(itemKey)

  return tIndexOf(Auctionator.Config.Get(Auctionator.Config.Options.SELLING_IGNORED_KEYS), keyString) ~= nil
end

function AuctionatorBagDataProviderMixin:LoadBagData()
  Auctionator.Debug.Message("AuctionatorBagDataProviderMixin:LoadBagData()")

  local itemMap = {}
  self.missingItems = {}
  local results = {}

  for bagId = 0, NUM_BAG_SLOTS do
    for slot = 1, GetContainerNumSlots(bagId) do
      local location = ItemLocation:CreateFromBagAndSlot(bagId, slot)
      local itemKey = location:IsValid() and C_AuctionHouse.GetItemKeyFromItem(location)
      if itemKey and not IsIgnoredItemKey(itemKey) then
        local itemInfo = Auctionator.Utilities.ItemInfoFromLocation(location, itemKey)

        if not itemInfo then
          self.missingItems[itemKey.itemID] = true
        elseif itemInfo.quality ~= Enum.ItemQuality.Poor then
          local tempId = self:UniqueKey(itemInfo)

          if itemMap[tempId] == nil then
            itemMap[tempId] = itemInfo
          else
            itemMap[tempId].count = itemMap[tempId].count + itemInfo.count
          end
        end
      end
    end
  end

  for key, item in pairs(itemMap) do
    table.insert(results, item)
  end

  table.sort(results, function(left, right)
    return Auctionator.Selling.UniqueBagKey(left) < Auctionator.Selling.UniqueBagKey(right)
  end)

  self:AppendEntries(results, true)
end

function AuctionatorBagDataProviderMixin:OnEvent(event, itemID)
  if event == "BAG_UPDATE" or (self.missingItems and self.missingItems[itemID]) then self:Reload() end
end

function AuctionatorBagDataProviderMixin:UniqueKey(entry)
  return Auctionator.Selling.UniqueBagKey(entry)
end

function AuctionatorBagDataProviderMixin:GetTableLayout()
  return BAG_TABLE_LAYOUT
end

function AuctionatorBagDataProviderMixin:GetRowTemplate()
  return "AuctionatorBagListResultsRowTemplate"
end

local COMPARATORS = {
  name = Auctionator.Utilities.StringComparator,
  class = Auctionator.Utilities.NumberComparator,
  count = Auctionator.Utilities.NumberComparator
}

function AuctionatorBagDataProviderMixin:Sort(fieldName, sortDirection)
  local comparator = COMPARATORS[fieldName](sortDirection, fieldName)

  table.sort(self.results, function(left, right)
    return comparator(left, right)
  end)

  self.onUpdate(self.results)
end
