local SALE_ITEM_EVENTS = {
  "ITEM_SEARCH_RESULTS_UPDATED",
  "COMMODITY_SEARCH_RESULTS_UPDATED",
}

-- Necessary because attempting to post an auction with copper value silently
-- failes
local function NormalizePrice(price)
  local normalizedPrice = price

  -- Round up
  if normalizedPrice % 100 ~= 0 then
    normalizedPrice = normalizedPrice + (100 - normalizedPrice % 100)
  end

  -- Need to have a price of at least one silver
  if normalizedPrice < 100 then
    normalizedPrice = 100
  end

  return normalizedPrice
end

local function IsEquipment(itemInfo)
  return itemInfo.classId == LE_ITEM_CLASS_WEAPON or itemInfo.classId == LE_ITEM_CLASS_ARMOR
end

local function IsValidItem(item)
  return item ~= nil and
    -- May be a favourite with no items available, ignore it.
    item.location ~= nil and
    -- Location may be invalid because of items being moved in the bag
    item.location:IsValid()
end

StaticPopupDialogs[Auctionator.Constants.DialogNames.ConfirmBidOnlyPrice] = {
  text = "%s\n" .. BUYOUT_PRICE .. ": %s\n\n" .. AUCTIONATOR_L_BID_ONLY_PRICE_CONFIRMATION,
  button1 = ACCEPT,
  button2 = CANCEL,
  OnAccept = function(self, frame, price)
    frame:PostItem(price)
  end,
  timeout = 0,
  exclusive = 1,
  whileDead = 1,
  hideOnEscape = 1
}

AuctionatorSaleItemMixin = {}

function AuctionatorSaleItemMixin:OnLoad()
  if Auctionator.Config.Get(Auctionator.Config.Options.SHOW_SELLING_BID_PRICE) then
    self.BidPrice:Show()
  end

  self.Deposit:SetPoint("TOPLEFT", self.Duration, "TOPRIGHT", -10, 0)
  self.DepositPrice:SetPoint("TOPLEFT", self.Deposit, "BOTTOMLEFT", 0, 0)
  self.Total:SetPoint("TOPLEFT", self.DepositPrice, "BOTTOMLEFT", 0, 0)
  self.TotalPrice:SetPoint("TOPLEFT", self.Total, "BOTTOMLEFT", 0, 0)
end

function AuctionatorSaleItemMixin:OnShow()
  Auctionator.EventBus:Register(self, {
    Auctionator.Selling.Events.BagItemClicked,
    Auctionator.Selling.Events.RequestPost,
    Auctionator.AH.Events.ThrottleUpdate,
    Auctionator.Selling.Events.PriceSelected,
    Auctionator.Selling.Events.RefreshSearch,
    Auctionator.Components.Events.EnterPressed,
  })
  Auctionator.EventBus:RegisterSource(self, "AuctionatorSaleItemMixin")

  Auctionator.Events.UpdateBindings(self,
    {false, Auctionator.Config.Get(Auctionator.Config.Options.SELLING_POST_SHORTCUT), "CLICK AuctionatorPostButton:LeftButton"},
    {false, Auctionator.Config.Get(Auctionator.Config.Options.SELLING_SKIP_SHORTCUT), "CLICK AuctionatorSkipPostingButton:LeftButton"}
  )

  self.lastItemInfo = nil
  self:UpdateSkipButton()
  self:Reset()
end

function AuctionatorSaleItemMixin:OnHide()
  Auctionator.EventBus:Unregister(self, {
    Auctionator.Selling.Events.BagItemClicked,
    Auctionator.Selling.Events.RequestPost,
    Auctionator.AH.Events.ThrottleUpdate,
    Auctionator.Selling.Events.PriceSelected,
    Auctionator.Selling.Events.RefreshSearch,
    Auctionator.Components.Events.EnterPressed,
  })
  Auctionator.EventBus:UnregisterSource(self)
  StaticPopup_Hide(Auctionator.Constants.DialogNames.ConfirmBidOnlyPrice)
  self:UnlockItem()
  Auctionator.Events.UpdateBindings(self)
end

function AuctionatorSaleItemMixin:UpdateSkipButton()
  if Auctionator.Config.Get(Auctionator.Config.Options.SELLING_AUTO_SELECT_NEXT) then
    self.PostButton:SetSize(114, 22)
    self.SkipButton:Show()
  else
    self.PostButton:SetSize(194, 22)
    self.SkipButton:Hide()
  end
end

function AuctionatorSaleItemMixin:UnlockItem()
  self.expectedItemKey = nil
  self.waitingForResults = nil
  FrameUtil.UnregisterFrameForCustomEvents(self, SALE_ITEM_EVENTS)
  if self.itemInfo ~= nil then
    --Existence check added because of a bug report from a user where (for an
    --unknown reason) the item no longer existed.
    if self.itemInfo.count > 0 and self.itemInfo.location:IsValid() then
--      C_Item.UnlockItem(self.itemInfo.location)
    end
    self.itemInfo = nil
  end
end

function AuctionatorSaleItemMixin:LockItem()
  if self.itemInfo.count > 0 then
--    C_Item.LockItem(self.itemInfo.location)
  end
end

function AuctionatorSaleItemMixin:OnUpdate()
  if self.itemInfo == nil then
    return

  elseif self.itemInfo.count == 0 then
    return

  elseif not self.itemInfo.location:IsValid() then
    --Bag item location invalid due to posting (race condition)
    self.itemInfo = nil
    self:Reset()
    return
  end

  local limit = self.displayLimit
  if not self.nextLimitCheck or GetTime() >= self.nextLimitCheck then
    limit = self:GetPostLimit()
  end
  if self.Quantity:GetNumber() > limit then
    self.Quantity:SetNumber(limit)
  end

  self.TotalPrice:SetText(
    Auctionator.Utilities.CreateMoneyString(
      self.Quantity:GetNumber() * self.Price:GetAmount()
    )
  )

  self.MaxButton:SetEnabled(self.Quantity:GetNumber() ~= limit)

  self.DepositPrice:SetText(Auctionator.Utilities.CreateMoneyString(self:GetDeposit()))
  self:UpdatePostButtonState(limit)
  self:UpdateSkipButtonState()
end

function AuctionatorSaleItemMixin:GetPostLimit()
  self.displayLimit = math.min(Auctionator.Selling.GetAvailablePostCount(self.itemInfo), self.itemInfo.count)
  self.nextLimitCheck = GetTime() + 0.2
  return self.displayLimit
end

function AuctionatorSaleItemMixin:SetMax()
  self.Quantity:SetNumber(self:GetPostLimit())
end

function AuctionatorSaleItemMixin:GetDeposit()
  local deposit = 0

  if self.itemInfo.itemType == Auctionator.Constants.ITEM_TYPES.COMMODITY then
    deposit = C_AuctionHouse.CalculateCommodityDeposit(
      self.itemInfo.itemKey.itemID,
      self:GetDuration(),
      self.Quantity:GetNumber()
    )

  elseif self.itemInfo.itemType == Auctionator.Constants.ITEM_TYPES.ITEM then
    deposit = C_AuctionHouse.CalculateItemDeposit(
      self.itemInfo.location,
      self:GetDuration(),
      self.Quantity:GetNumber()
    )
  end

  return NormalizePrice(deposit)
end

function AuctionatorSaleItemMixin:ReceiveEvent(event, ...)
  if event == Auctionator.Selling.Events.BagItemClicked then
    self:UnlockItem()
    self.itemInfo = ...
    self:LockItem()
    self:Update()

  elseif event == Auctionator.AH.Events.ThrottleUpdate then
    self:UpdatePostButtonState()

  elseif event == Auctionator.Selling.Events.RequestPost then
    self:PostItem()

  elseif event == Auctionator.Components.Events.EnterPressed then
    self:PostItem()

  elseif event == Auctionator.Selling.Events.PriceSelected and
         self.itemInfo ~= nil then
    local buyoutAmount, shouldUndercut, isBidOnly = ...

    if shouldUndercut then
      if Auctionator.Utilities.IsNotLIFOItemKey(self.itemInfo.itemKey) then
        buyoutAmount = Auctionator.Selling.CalculateNotLIFOPriceFromPrice(buyoutAmount)
      else --Not LIFO
        buyoutAmount = Auctionator.Selling.CalculateLIFOPriceFromPrice(buyoutAmount)
      end
    end

    self:UpdateSalesPrice(buyoutAmount, isBidOnly)

  elseif event == Auctionator.Selling.Events.RefreshSearch then
    self:RefreshButtonClicked()
  end
end

function AuctionatorSaleItemMixin:Update()
  self.nextLimitCheck = nil
  self:UpdateVisuals()

  if self.itemInfo ~= nil then
    self:UpdateForNewItem()
  else
    self:UpdateForNoItem()
  end

  self:UpdatePostButtonState()
  self:UpdateSkipButtonState()

end

function AuctionatorSaleItemMixin:UpdateVisuals()
  self.Icon:SetItemInfo(self.itemInfo)

  if self.itemInfo ~= nil then
    self:SetItemName()

    self.Icon:HideCount()

    -- Fade the (optionally visible) bid price if posting a commodity
    if self.itemInfo.itemType == Auctionator.Constants.ITEM_TYPES.COMMODITY then
      self.BidPrice:SetAlpha(0.5)
    else
      self.BidPrice:SetAlpha(1)
    end

  else
    -- No item, reset all the visuals
    self.TitleArea.Text:SetText("")
  end
end

-- The exact item name is only loaded when needed as it slows down loading the
-- bag items too much to do in BagDataProvider.
function AuctionatorSaleItemMixin:SetItemName()
  if self.itemInfo.keyName ~= nil then
    self.TitleArea.Text:SetText(self.itemInfo.keyName)

  else
    local selected = self.itemInfo
    Auctionator.AH.GetItemKeyInfo(selected.itemKey, function(itemInfo)
      if self.itemInfo ~= selected then return end
      self.itemInfo.keyName = AuctionHouseUtil.GetItemDisplayTextFromItemKey(
        self.itemInfo.itemKey, itemInfo, false
      )
      self.TitleArea.Text:SetText(self.itemInfo.keyName)
      self:UpdateVisuals()
    end)
  end
end

function AuctionatorSaleItemMixin:UpdateForNewItem()
  self:SetDuration()

  self:SetQuantity()

  local price = Auctionator.Database:GetFirstPrice(
    Auctionator.Utilities.DBKeyFromBrowseResult({ itemKey = self.itemInfo.itemKey })
  )

  if price ~= nil then
    self:UpdateSalesPrice(price)
  elseif IsEquipment(self.itemInfo) then
    self:SetEquipmentMultiplier(self.itemInfo.itemLink)
  else
    self:UpdateSalesPrice(0)
  end

  self:DoSearch(self.itemInfo)
end

function AuctionatorSaleItemMixin:UpdateForNoItem()
  self.Quantity:SetNumber(0)
  self.MaxButton:Disable()
  self:UpdateSalesPrice(0)

  self.DepositPrice:SetText(Auctionator.Utilities.CreateMoneyString(100))
  self.TotalPrice:SetText(Auctionator.Utilities.CreateMoneyString(100))
end

function AuctionatorSaleItemMixin:SetDuration()
  if Auctionator.Utilities.IsNotLIFOItemKey(self.itemInfo.itemKey) then
    self.Duration:SetSelectedValue(
      Auctionator.Config.Get(Auctionator.Config.Options.NOT_LIFO_AUCTION_DURATION)
    )

  else
    self.Duration:SetSelectedValue(
      Auctionator.Config.Get(Auctionator.Config.Options.LIFO_AUCTION_DURATION)
    )
  end
end

function AuctionatorSaleItemMixin:SetQuantity()
  local defaultQuantity = Auctionator.Config.Get(Auctionator.Config.Options.DEFAULT_QUANTITIES)[self.itemInfo.classId]

  if self.itemInfo.count == 0 then
    self.Quantity:SetNumber(0)
  elseif defaultQuantity ~= nil and defaultQuantity > 0 then
    -- If a default quantity has been selected (ie non-zero amount)
    self.Quantity:SetNumber(math.min(self.itemInfo.count, defaultQuantity, self:GetPostLimit()))
  else
    -- No default quantity setting, use the maximum possible
    self:SetMax()
  end
end

function AuctionatorSaleItemMixin:DoSearch(itemInfo, ...)
  self.waitingForResults = nil
  FrameUtil.RegisterFrameForCustomEvents(self, SALE_ITEM_EVENTS)

  local sortingOrder

  if itemInfo.itemType == Auctionator.Constants.ITEM_TYPES.COMMODITY then
    sortingOrder = {sortOrder = 0, reverseSort = false}
  else
    sortingOrder = {sortOrder = 4, reverseSort = false}
  end

  if IsEquipment(itemInfo) and not Auctionator.Config.Get(Auctionator.Config.Options.SELLING_GEAR_USE_ILVL) then
    -- Bug with PTR C_AuctionHouse.MakeItemKey(...), it always sets the
    -- itemLevel to a non-zero value, so we have to create the key directly
    self.expectedItemKey = {itemID = itemInfo.itemKey.itemID, itemLevel = 0, itemSuffix = 0}
    Auctionator.AH.SendSellSearchQuery(self.expectedItemKey, {sortingOrder}, true, self)
  else
    self.expectedItemKey = itemInfo.itemKey
    Auctionator.AH.SendSearchQuery(itemInfo.itemKey, {sortingOrder}, true, self)
  end
  Auctionator.EventBus:Fire(self, Auctionator.Selling.Events.SellSearchStart, self.expectedItemKey)
end

function AuctionatorSaleItemMixin:Reset()
  self:UnlockItem()

  self:Update()
end

function AuctionatorSaleItemMixin:UpdateSalesPrice(salesPrice, isBidOnly)
  if salesPrice == 0 then
    self.Price:SetAmount(0)
  else
    self.Price:SetAmount(NormalizePrice(salesPrice))
  end
  self.BidPrice:Clear()
  self.bidOnlyPrice = isBidOnly and self.Price:GetAmount() or nil
  StaticPopup_Hide(Auctionator.Constants.DialogNames.ConfirmBidOnlyPrice)
end

function AuctionatorSaleItemMixin:SetEquipmentMultiplier(itemLink)
  self:UpdateSalesPrice(0)

  local multiplier = Auctionator.Config.Get(Auctionator.Config.Options.GEAR_PRICE_MULTIPLIER)
  local vendorPrice = select(11, GetItemInfo(itemLink))
  if multiplier ~= 0 and vendorPrice and vendorPrice > 0 then
    -- Check for a vendor price multiplier being set (and a vendor price)
    self:UpdateSalesPrice(
      vendorPrice * multiplier + self:GetDeposit()
    )
  end
end

function AuctionatorSaleItemMixin:OnEvent(eventName, ...)
  if not self.expectedItemKey or self.waitingForResults ~= self.expectedItemKey then return end
  if eventName == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    local itemID = ...
    if itemID ~= self.expectedItemKey.itemID then
      return
    end

    self.waitingForResults = nil
    FrameUtil.UnregisterFrameForCustomEvents(self, SALE_ITEM_EVENTS)
    self:ProcessCommodityResults(...)

  elseif eventName == "ITEM_SEARCH_RESULTS_UPDATED" then
    local itemKey = ...
    if not Auctionator.Utilities.SameSearchKey(itemKey, self.expectedItemKey) then
      return
    end

    self.waitingForResults = nil
    FrameUtil.UnregisterFrameForCustomEvents(self, SALE_ITEM_EVENTS)
    self:ProcessItemResults(...)
  end

end

function AuctionatorSaleItemMixin:GetCommodityResult(itemId)
  if C_AuctionHouse.GetCommoditySearchResultsQuantity(itemId) > 0 then
    return C_AuctionHouse.GetCommoditySearchResultInfo(itemId, 1)
  else
    return nil
  end
end

function AuctionatorSaleItemMixin:ProcessCommodityResults(itemID, ...)
  Auctionator.Debug.Message("AuctionatorSaleItemMixin:ProcessCommodityResults()")

  local dbKeys = Auctionator.Utilities.DBKeyFromBrowseResult({ itemKey = C_AuctionHouse.MakeItemKey(itemID) })

  local result = self:GetCommodityResult(itemID)
  -- Update DB with current lowest price
  if result ~= nil then
    for _, key in ipairs(dbKeys) do
      Auctionator.Database:SetPrice(key, result.unitPrice)
    end
  end

  -- A few cases to process here:
  -- 1. If the entry containsOwnerItem=true, I should use this price as my
  -- calculated posting price (i.e. I do not want to undercut myself)
  -- 2. Otherwise, this entry is what to base my calculation on:
  --    a. Undercut by percentage (player can choose 0% to become first item chosen via LIFO)
  --    b. Undercut by static value
  local postingPrice = nil

  if result == nil then
    -- This commodity was not found in the AH, so use the last lowest price from DB
    postingPrice = Auctionator.Database:GetFirstPrice(dbKeys)
  elseif result.containsOwnerItem then
    -- No need to undercut myself
    postingPrice = result.unitPrice
  else
    -- Otherwise, we're not the lowest price, so calculate based on user preferences
    postingPrice = Auctionator.Selling.CalculateLIFOPriceFromPrice(result.unitPrice)
  end

  -- Didn't find anything currently posted, and nothing in DB
  if postingPrice == nil then
    Auctionator.Debug.Message("No prices have been recorded for this item.")
    return
  end

  self:UpdateSalesPrice(postingPrice)
end

local function RowDataCheapestBuyoutComparison(lhs, rhs)
  if (lhs == nil) and (rhs == nil) then
    return false;
  elseif (lhs == nil) or (rhs == nil) then
    return lhs ~= nil;
  elseif (lhs.buyoutAmount ~= nil) and (rhs.buyoutAmount ~= nil) then
    return lhs.buyoutAmount < rhs.buyoutAmount;
  elseif (lhs.buyoutAmount ~= nil) or (rhs.buyoutAmount ~= nil) then
    return lhs.buyoutAmount ~= nil;
  elseif (lhs.bidAmount ~= nil) and (rhs.bidAmount ~= nil) then
    return lhs.bidAmount < rhs.bidAmount;
  elseif (lhs.bidAmount ~= nil) or (rhs.bidAmount ~= nil) then
    return lhs.bidAmount ~= nil;
  end
  return false;
end

function AuctionatorSaleItemMixin:GetItemResult(itemKey)
  if C_AuctionHouse.GetItemSearchResultsQuantity(itemKey) > 0 then
    local bestResult = nil
    local numSearchResults = C_AuctionHouse.GetNumItemSearchResults(itemKey)
    for i = 1, numSearchResults do
      local searchResult = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
      if RowDataCheapestBuyoutComparison(searchResult, bestResult) then
        bestResult = searchResult
      end
      end
    return bestResult
  else
    return nil
  end
end

function AuctionatorSaleItemMixin:ProcessItemResults(itemKey)
  Auctionator.Debug.Message("AuctionatorSaleItemMixin:ProcessItemResults()")

  local dbKeys = Auctionator.Utilities.DBKeyFromBrowseResult({ itemKey = itemKey })

  local result = self:GetItemResult(itemKey)
  if result and not (result.buyoutAmount or result.bidAmount) then result = nil end

  -- Update DB with current lowest price
  if result ~= nil and result.buyoutAmount ~= nil then
    for _, key in ipairs(dbKeys) do
      Auctionator.Database:SetPrice(key, result.buyoutAmount)
    end
  end

  local postingPrice = nil

  if result == nil then
    -- This item was not found in the AH, so use the lowest price from the dbKey
    postingPrice = Auctionator.Database:GetFirstPrice(dbKeys)
  elseif result.containsOwnerItem then
    -- Posting an item I have alread posted, and that is the current lowest price, so just
    -- use this price
    postingPrice = result.buyoutAmount or result.bidAmount
  else
    -- Otherwise, we're not the lowest price, so calculate based on user preferences
    if Auctionator.Utilities.IsNotLIFOItemKey(itemKey) then
      postingPrice = Auctionator.Selling.CalculateNotLIFOPriceFromPrice(result.buyoutAmount or result.bidAmount)
    else --Not LIFO
      postingPrice = Auctionator.Selling.CalculateLIFOPriceFromPrice(result.buyoutAmount or result.bidAmount)
    end
  end

  -- Didn't find anything currently posted, and nothing in DB
  if postingPrice == nil then
    Auctionator.Debug.Message("Lowest price not found.")
    return
  end

  self:UpdateSalesPrice(postingPrice, result ~= nil and result.buyoutAmount == nil and not result.containsOwnerItem)
end

function AuctionatorSaleItemMixin:GetPostPriceTotal()
  if self.itemInfo.itemType == Auctionator.Constants.ITEM_TYPES.ITEM then
    return self.Price:GetAmount()
  else
    return self.Price:GetAmount() * self.Quantity:GetNumber()
  end
end

function AuctionatorSaleItemMixin:GetMaxPriceError()
  if self.itemInfo == nil then
    return nil
  end

  local maxBidPrice, isLevel = C_AuctionHouse.GetMaxBidPrice()
  if self:GetPostPriceTotal() <= maxBidPrice then
    return nil
  elseif isLevel then
    return AUCTION_HOUSE_SELL_FRAME_ERROR_MAX_PRICE_LEVEL:format(maxBidPrice / 10000)
  else
    return AUCTION_HOUSE_SELL_FRAME_ERROR_MAX_PRICE
  end
end

function AuctionatorSaleItemMixin:GetPostButtonState(limit)
  return
    self.itemInfo ~= nil and
    self.itemInfo.count > 0 and

    self.itemInfo.location:IsValid() and

    -- Sufficient money to cover deposit
    GetMoney() >= self:GetDeposit() and

    -- Valid quantity
    self.Quantity:GetNumber() > 0 and
    self.Quantity:GetNumber() <= (limit or self:GetPostLimit()) and

    -- Positive price
    self.Price:GetAmount() > 0 and

    -- Bid price is not bigger than buyout
    self.BidPrice:GetAmount() <= self.Price:GetAmount() and

    self:GetMaxPriceError() == nil and

    -- Not throttled (to avoid silent post failure)
    Auctionator.AH.IsNotThrottled()
end

function AuctionatorSaleItemMixin:UpdatePostButtonState(limit)
  if self:GetPostButtonState(limit) then
    self.PostButton:Enable()
  else
    self.PostButton:Disable()
  end
  self.PostButton.tooltip = self:GetMaxPriceError()
end

function AuctionatorSaleItemMixin:UpdateSkipButtonState()
  self.SkipButton:SetEnabled(self.SkipButton:IsShown() and IsValidItem(self.itemInfo and self.itemInfo.nextItem))
end

local AUCTION_DURATIONS = {
  [12] = 1,
  [24] = 2,
  [48] = 3,
}

function AuctionatorSaleItemMixin:GetDuration()
  return AUCTION_DURATIONS[self.Duration:GetValue()]
end

function AuctionatorSaleItemMixin:PostItem(confirmedPrice)
  if not self:GetPostButtonState() then
    Auctionator.Debug.Message("Trying to post when we can't. Returning")
    return
  end

  local quantity = self.Quantity:GetNumber()
  local duration = self:GetDuration()
  local startingBid = self.BidPrice:GetAmount()
  local buyout = self.Price:GetAmount()
  local item = self.itemInfo
  local currentKey = C_AuctionHouse.GetItemKeyFromItem(item.location)
  if not currentKey or not item.itemKey or not item.itemLink or item.itemLink == ""
      or Auctionator.Utilities.ItemKeyString(currentKey) ~= Auctionator.Utilities.ItemKeyString(item.itemKey)
      or not C_AuctionHouse.IsSellItemValid(item.location, false)
      or GetContainerItemLink(item.location:GetBagAndSlot()) ~= item.itemLink then
    self:Reset()
    return
  end
  if confirmedPrice and (confirmedPrice.item ~= item or confirmedPrice.quantity ~= quantity
      or confirmedPrice.duration ~= duration or confirmedPrice.buyout ~= buyout or confirmedPrice.bid ~= startingBid) then
    return
  end

  if self.bidOnlyPrice ~= nil and buyout <= self.bidOnlyPrice and not confirmedPrice then
    local dialog = StaticPopup_Show(
      Auctionator.Constants.DialogNames.ConfirmBidOnlyPrice,
      AUCTION_HOUSE_DIALOG_ITEM_FORMAT:format(self.itemInfo.itemLink, quantity),
      Auctionator.Utilities.CreateMoneyString(buyout),
      self
    )
    if dialog then
      dialog.data2 = {item = item, quantity = quantity, duration = duration, buyout = buyout, bid = startingBid}
    end
    return
  end

  local throttling = Auctionator.AH.Internals.throttling
  if throttling.pendingPost then return end
  local singleItem = item.itemType == Auctionator.Constants.ITEM_TYPES.ITEM
  if singleItem and quantity > 1 and quantity > self:GetPostLimit() then return end
  local bid = singleItem and startingBid ~= 0 and startingBid or nil
  self.MultisellProgress:SetDetails(item.iconTexture, quantity)
  throttling.pendingPost = {
    itemLink = item.itemLink,
    quantity = quantity,
    buyoutAmount = buyout,
    bidAmount = bid,
    multiple = singleItem and quantity > 1,
    confirmed = 0,
  }
  if singleItem then
    C_AuctionHouse.PostItem(item.location, duration, quantity, bid, buyout)
  else
    C_AuctionHouse.PostCommodity(item.location, duration, quantity, buyout)
  end

  self.lastItemInfo = self.itemInfo
  self:Reset()

  if (Auctionator.Config.Get(Auctionator.Config.Options.SELLING_AUTO_SELECT_NEXT) and
      IsValidItem(self.lastItemInfo.nextItem)
     ) then
    -- Option to automatically select the next item in the bag view
    Auctionator.EventBus:Fire(
      self, Auctionator.Selling.Events.BagItemClicked, self.lastItemInfo.nextItem
    )

  else
    -- Search for current auctions of the last item posted
    self:DoSearch(self.lastItemInfo)
  end
end

function AuctionatorSaleItemMixin:SkipItem()
  if self.SkipButton:IsEnabled() and self.itemInfo and IsValidItem(self.itemInfo.nextItem) then
    Auctionator.EventBus:Fire(
      self, Auctionator.Selling.Events.BagItemClicked, self.itemInfo.nextItem
    )
  end
end

function AuctionatorSaleItemMixin:RefreshButtonClicked()
  -- Search for the current item or the last item posted
  if self.itemInfo ~= nil then
    self:DoSearch(self.itemInfo)
  elseif self.lastItemInfo ~= nil then
    self:DoSearch(self.lastItemInfo)
  end
end
