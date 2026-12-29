AuctionatorAHItemKeyLoaderFrameMixin = {}

local ITEM_KEY_INFO_EVENTS = {
  "ITEM_KEY_ITEM_INFO_RECEIVED"
}

function AuctionatorAHItemKeyLoaderFrameMixin:OnLoad()
  Auctionator.EventBus:RegisterSource(self, "AuctionatorItemKeyLoadingMixin")
  self:Reset()
end

function AuctionatorAHItemKeyLoaderFrameMixin:Reset()
  if self.registered then FrameUtil.UnregisterFrameForCustomEvents(self, ITEM_KEY_INFO_EVENTS) end
  self.waiting = {}
  self.cache = {}
  self.callbackMap = {}
  self.waitingCount = 0
  self.registered = false
end

local function CacheKey(itemKey)
  return Auctionator.Utilities.ItemKeyString(itemKey) .. (itemKey.enchantID or 0) .. " " .. (itemKey.itemUnique or 0)
end

function AuctionatorAHItemKeyLoaderFrameMixin:Get(itemKey, callback)
  local itemKeyString = CacheKey(itemKey)

  local info = self.cache[itemKeyString]
  if info then
    if callback then callback(info, true) end
    return
  end

  if self.callbackMap[itemKeyString] == nil then
    self.callbackMap[itemKeyString] = {}
  end
  if callback ~= nil then
    table.insert(self.callbackMap[itemKeyString], callback)
  end

  info = C_AuctionHouse.GetItemKeyInfo(itemKey)
  if info then
    self.cache[itemKeyString] = info
    local callbacks = self.callbackMap[itemKeyString]
    self.callbackMap[itemKeyString] = nil
    for _, callback in ipairs(callbacks) do
      callback(info, false)
    end
  else
    if self.waiting[itemKey.itemID] == nil then
      self.waiting[itemKey.itemID] = {}

      self.waitingCount = self.waitingCount + 1
    end

    if not self.registered then
      self.registered = true
      FrameUtil.RegisterFrameForCustomEvents(self, ITEM_KEY_INFO_EVENTS)

      Auctionator.Debug.Message("AuctionatorAHItemKeyLoaderFrameMixin", self.registered)
    end

    self:MergeRequests(itemKey)
  end
end

function AuctionatorAHItemKeyLoaderFrameMixin:MergeRequests(itemKey)
  local keyString = CacheKey(itemKey)
  for _, key in ipairs(self.waiting[itemKey.itemID]) do
    if keyString == CacheKey(key) then
      return
    end
  end

  table.insert(self.waiting[itemKey.itemID], itemKey)
end

function AuctionatorAHItemKeyLoaderFrameMixin:OnEvent(event, itemID)
  if (
    event == "ITEM_KEY_ITEM_INFO_RECEIVED" and
    self.waiting[itemID] ~= nil
  ) then

    local itemKeys = self.waiting[itemID]

    self.waitingCount = self.waitingCount -1
    self.waiting[itemID] = nil

    for _, key in ipairs(itemKeys) do
      self:Get(key)
    end
  end

  if self.waitingCount == 0 and self.registered then
    self.registered = false
    FrameUtil.UnregisterFrameForCustomEvents(self, ITEM_KEY_INFO_EVENTS)

    Auctionator.Debug.Message("AuctionatorAHItemKeyLoaderFrameMixin", self.registered)
  end
end
