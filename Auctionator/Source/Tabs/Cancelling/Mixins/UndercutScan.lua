AuctionatorUndercutScanMixin = {}

local UNDERCUT_EVENTS = {
  "OWNED_AUCTIONS_UPDATED",
  "COMMODITY_SEARCH_RESULTS_UPDATED",
  "ITEM_SEARCH_RESULTS_UPDATED",
  "AUCTION_HOUSE_CLOSED",
  "AUCTION_HOUSE_DISABLED"
}

local CANCELLING_EVENTS = {
  "AUCTION_CANCELED"
}

function AuctionatorUndercutScanMixin:OnLoad()
  Auctionator.EventBus:RegisterSource(self, "AuctionatorUndercutScanMixin")
  Auctionator.EventBus:Register(self, {
    Auctionator.Cancelling.Events.CancelSent,
    Auctionator.Cancelling.Events.RequestCancelUndercut,
    Auctionator.AH.Events.Ready,
  })

  self.undercutAuctions = {}
  self.seenAuctionResults = {}

  self:SetCancel()
end

function AuctionatorUndercutScanMixin:OnShow()
  Auctionator.Events.UpdateBindings(self, {false, Auctionator.Config.Get(Auctionator.Config.Options.CANCEL_UNDERCUT_SHORTCUT), "CLICK AuctionatorCancelUndercutButton:LeftButton"})
end

function AuctionatorUndercutScanMixin:OnHide()
  self:ResetScan()
  Auctionator.Events.UpdateBindings(self)
end

function AuctionatorUndercutScanMixin:ResetScan()
  self.undercutAuctions = {}
  self.seenAuctionResults = {}
  self:EndScan()
  self.CancelAllButton:Enable()
  FrameUtil.UnregisterFrameForCustomEvents(self, CANCELLING_EVENTS)
end

function AuctionatorUndercutScanMixin:StartScan()
  Auctionator.Debug.Message("AuctionatorUndercutScanMixin:OnUndercutScanButtonClick()")

  self.scanning = true
  self.currentAuction = nil
  self.undercutAuctions = {}
  self.seenAuctionResults = {}

  Auctionator.EventBus:Fire(self, Auctionator.Cancelling.Events.UndercutScanStart)

  FrameUtil.RegisterFrameForCustomEvents(self, UNDERCUT_EVENTS)

  self.StartScanButton:SetEnabled(false)
  self:SetCancel()

  self:GetParent().DataProvider:QueryAuctions()
end

function AuctionatorUndercutScanMixin:SetCancel()
  self.CancelNextButton:SetEnabled(not self.scanning and #self.undercutAuctions > 0)
end

function AuctionatorUndercutScanMixin:EndScan()
  Auctionator.Debug.Message("undercut scan ended")

  self.scanning = false
  self.currentAuction = nil
  self.expectedItemKey = nil
  self.waitingForResults = nil
  FrameUtil.UnregisterFrameForCustomEvents(self, UNDERCUT_EVENTS)

  self.StartScanButton:SetEnabled(true)

  self:SetCancel()
end

local function ShouldInclude(itemKey)
  if Auctionator.Config.Get(Auctionator.Config.Options.UNDERCUT_SCAN_NOT_LIFO) then
    return true
  else
    local classType = select(6, GetItemInfo(itemKey.itemID))
    return classType ~= ITEM_CLASS_2 and classType ~= ITEM_CLASS_4
  end
end
function AuctionatorUndercutScanMixin:NextStep()
  self.expectedItemKey = nil
  self.waitingForResults = nil
  while self.scanIndex < C_AuctionHouse.GetNumOwnedAuctions() do
    self.scanIndex = self.scanIndex + 1
    local info = C_AuctionHouse.GetOwnedAuctionInfo(self.scanIndex)
    if info and info.itemKey and info.status ~= 1 and (not info.bidder or info.bidder == "") and ShouldInclude(info.itemKey) then
      self.currentAuction = info
      local seen = self.seenAuctionResults[Auctionator.Utilities.ItemKeyString(info.itemKey)]
      if seen then
        self:ProcessUndercutResult(info, seen)
      else
        return self:SearchForUndercuts(info)
      end
    end
  end
  self:EndScan()
end

function AuctionatorUndercutScanMixin:OnEvent(eventName, ...)
  if eventName == "OWNED_AUCTIONS_UPDATED" then
    if self.scanning and not self.currentAuction then
      Auctionator.Debug.Message("next step auto")

      self.scanIndex = 0

      self:NextStep()
    else
      Auctionator.Debug.Message("list no step auto")
    end

  elseif eventName == "AUCTION_HOUSE_CLOSED" or eventName == "AUCTION_HOUSE_DISABLED" then
    self.undercutAuctions = {}
    self:EndScan()

  elseif eventName == "AUCTION_CANCELED" then
    FrameUtil.UnregisterFrameForCustomEvents(self, CANCELLING_EVENTS)
    self:SetCancel()

  elseif self.currentAuction and self.waitingForResults then
    local ref = ...
    if (eventName == "COMMODITY_SEARCH_RESULTS_UPDATED" and self.isCommodity and ref == self.waitingForResults.itemID)
        or (eventName == "ITEM_SEARCH_RESULTS_UPDATED" and not self.isCommodity and Auctionator.Utilities.SameSearchKey(self.waitingForResults, ref)) then
      self:ProcessSearchResults(self.currentAuction)
    end
  end
end

function AuctionatorUndercutScanMixin:ReceiveEvent(eventName, auctionID)
  if eventName == Auctionator.Cancelling.Events.CancelSent then
    -- Used to disable button if all the undercut auctions have been cancelled
    for index, info in ipairs(self.undercutAuctions) do
      if info.auctionID == auctionID then
        table.remove(self.undercutAuctions, index)
        self:SetCancel()
        break
      end
    end
  elseif eventName == Auctionator.Cancelling.Events.RequestCancelUndercut then
    if self.CancelNextButton:IsEnabled() then
      self:CancelNextAuction()
    end
  elseif eventName == Auctionator.AH.Events.Ready then
    if Auctionator.AH.Internals.throttling:IsReady() then
      self:SetCancel()

      self.CancelAllButton:Enable()
    end
  end
end

function AuctionatorUndercutScanMixin:SearchForUndercuts(auctionInfo)
  Auctionator.AH.GetItemKeyInfo(auctionInfo.itemKey, function(itemKeyInfo)
    if self.currentAuction ~= auctionInfo then return end
    self.isCommodity = itemKeyInfo.isCommodity
    self.expectedItemKey = auctionInfo.itemKey
    local sortingOrder = {sortOrder = self.isCommodity and 0 or 4, reverseSort = false}
    Auctionator.AH.SendSearchQuery(auctionInfo.itemKey, {sortingOrder}, true, self)
  end)
end

function AuctionatorUndercutScanMixin:ProcessSearchResults(auctionInfo)
  local notUndercutIDs = {}
  local resultCount = 0

  if self.isCommodity then
    resultCount = C_AuctionHouse.GetNumCommoditySearchResults(auctionInfo.itemKey.itemID)
  else
    resultCount = C_AuctionHouse.GetNumItemSearchResults(auctionInfo.itemKey)
  end

  if type(resultCount) ~= "number" or resultCount < 1 then return self:NextStep() end

  -- Identify all auctions which aren't undercut
  for index = 1, resultCount do
    local resultInfo
    if self.isCommodity then
      resultInfo = C_AuctionHouse.GetCommoditySearchResultInfo(auctionInfo.itemKey.itemID, index)
    else
      resultInfo = C_AuctionHouse.GetItemSearchResultInfo(auctionInfo.itemKey, index)
    end

    if not resultInfo or resultInfo.containsOwnerItem == nil or not resultInfo.auctionID then
      return self:NextStep()
    end
    if not resultInfo.containsOwnerItem then break end
    table.insert(notUndercutIDs, resultInfo.auctionID)
  end

  self:ProcessUndercutResult(auctionInfo, notUndercutIDs)
  self:NextStep()
end

function AuctionatorUndercutScanMixin:ProcessUndercutResult(auctionInfo, notUndercutIDs)
  local isUndercut = tIndexOf(notUndercutIDs, auctionInfo.auctionID) == nil
  if isUndercut then
    table.insert(self.undercutAuctions, auctionInfo)
  end

  local itemKeyString = Auctionator.Utilities.ItemKeyString(self.currentAuction.itemKey)
  self.seenAuctionResults[itemKeyString] = notUndercutIDs

  Auctionator.EventBus:Fire(
    self,
    Auctionator.Cancelling.Events.UndercutStatus,
    auctionInfo.auctionID,
    isUndercut
  )
end

function AuctionatorUndercutScanMixin:CancelNextAuction()
  if not self:IsVisible() or self.scanning or Auctionator.AH.Queue.closed then return end
  local provider = self:GetParent().DataProvider
  while self.undercutAuctions[1] do
    local id = self.undercutAuctions[1].auctionID
    if provider:CanBulkCancelAuction(id) then
      FrameUtil.RegisterFrameForCustomEvents(self, CANCELLING_EVENTS)
      self.CancelNextButton:Disable()
      Auctionator.EventBus:Fire(self, Auctionator.Cancelling.Events.RequestAllCancel, id, nil, self.undercutAuctions)
      return
    end
    table.remove(self.undercutAuctions, 1)
  end
  self:SetCancel()
end

function AuctionatorUndercutScanMixin:CancelAllAuctions()
  Auctionator.Debug.Message("AuctionatorUndercutScanMixin:CancelAllAuctions()")

  local provider = self:GetParent().DataProvider
  if not self:IsVisible() or Auctionator.AH.Queue.closed or not provider or not provider.results then return end

  local pending = {}
  for _, row in ipairs(provider.results) do
    if not row.cancelled and (not row.bidder or row.bidder == "") and provider:CanBulkCancelAuction(row.id, row.sourceIndex) then
      table.insert(pending, row)
    end
  end
  if #pending == 0 then return end

  self.CancelNextButton:Disable()
  self.CancelAllButton:Disable()
  for _, row in ipairs(pending) do
    Auctionator.EventBus:Fire(self, Auctionator.Cancelling.Events.RequestAllCancel, row.id, row.sourceIndex)
  end
end
