AuctionatorConfirmDropDownMixin = {}

local QUOTE_EVENTS = {
  "COMMODITY_PRICE_UPDATED",
  "COMMODITY_PRICE_UNAVAILABLE",
}

StaticPopupDialogs[Auctionator.Constants.DialogNames.BuyAuction] = {
  text = "%s\n" .. BUYOUT_AUCTION_CONFIRMATION .. " %s",
  button1 = ACCEPT,
  button2 = CANCEL,
  OnAccept = function(self, frame, offer)
    return frame:Confirm(offer)
  end,
  OnShow = function(dialog, frame)
    dialog.button1:SetEnabled(not frame.commoditiesPurchaseOngoing and Auctionator.AH.IsNotThrottled())
  end,
  OnUpdate = function(dialog)
    local frame = dialog.data
    if not frame.data or frame.data ~= dialog.data2 or Auctionator.AH.Queue.closed or not frame:IsVisible() then
      dialog:Hide()
    elseif frame.commoditiesPurchaseOngoing and C_AuctionHouse.GetQuoteDurationRemaining() <= 0 then
      dialog:Hide()
      UIErrorsFrame:AddMessage(AUCTION_HOUSE_DIALOG_PRICE_UNAVAILABLE, 1.0, 0.1, 0.1, 1.0)
    else
      dialog.button1:SetEnabled(Auctionator.AH.IsNotThrottled())
    end
  end,
  OnHide = function(self, frame)
    frame:CancelPurchase()
  end,
  timeout = 0,
  exclusive = 1,
  whileDead = 1,
  hideOnEscape = 1
}

function AuctionatorConfirmDropDownMixin:OnLoad()
  Auctionator.EventBus:Register(self, {
    Auctionator.Selling.Events.ConfirmCallback,
    Auctionator.AH.Events.Ready,
  })
end

function AuctionatorConfirmDropDownMixin:OnHide()
  self.waitingForThrottle = false
  StaticPopup_Hide(Auctionator.Constants.DialogNames.BuyAuction)
  self:CancelPurchase()
end

function AuctionatorConfirmDropDownMixin:OnEvent(event, unitPrice, totalPrice)
  if not self.commoditiesPurchaseOngoing or not self.data then return end
  if not self.offerShown and not Auctionator.AH.Queue.closed and self:IsVisible()
      and event == "COMMODITY_PRICE_UPDATED" and unitPrice and totalPrice and totalPrice > 0
      and math.abs(unitPrice * self.data.quantity - totalPrice) < 0.5 then
    local _, itemLink = GetItemInfo(self.data.itemID)
    if itemLink then
      self:ShowDialog(itemLink, self.data.quantity, totalPrice)
      return
    end
  end
  self:CancelPurchase(event == "COMMODITY_PRICE_UNAVAILABLE")
  StaticPopup_Hide(Auctionator.Constants.DialogNames.BuyAuction)
  UIErrorsFrame:AddMessage(AUCTION_HOUSE_DIALOG_PRICE_UNAVAILABLE, 1.0, 0.1, 0.1, 1.0)
end

function AuctionatorConfirmDropDownMixin:ReceiveEvent(event, ...)
  if event == Auctionator.Selling.Events.ConfirmCallback then
    self:Callback(...)
  elseif event == Auctionator.AH.Events.Ready and self.waitingForThrottle then
    self:StartPurchase()
  end
end

function AuctionatorConfirmDropDownMixin:Callback(itemInfo)
  if not self:IsVisible() or Auctionator.AH.Queue.closed or self.commoditiesPurchaseOngoing then return end
  StaticPopup_Hide(Auctionator.Constants.DialogNames.BuyAuction)
  self:CancelPurchase()

  if not itemInfo or not itemInfo.canBuy or not itemInfo.price or itemInfo.price <= 0 or itemInfo.cancelled then return end
  if not itemInfo.quantity or itemInfo.quantity < 1 then return end
  self.data = CopyTable(itemInfo)
  self:StartPurchase()
end

function AuctionatorConfirmDropDownMixin:StartPurchase()
  if not self.data or Auctionator.AH.Queue.closed or not self:IsVisible() then return end
  self.waitingForThrottle = not Auctionator.AH.IsNotThrottled()
  if self.waitingForThrottle then
    return
  end

  if self.data.itemType == Auctionator.Constants.ITEM_TYPES.COMMODITY then
    self.commoditiesPurchaseOngoing = true
    FrameUtil.RegisterFrameForCustomEvents(self, QUOTE_EVENTS)
    C_AuctionHouse.StartCommoditiesPurchase(self.data.itemID, self.data.quantity)
  else
    self:ShowDialog(self.data.itemLink, 1, self.data.price)
  end
end

function AuctionatorConfirmDropDownMixin:ShowDialog(itemLink, quantity, price)
  local priceText = Auctionator.Utilities.CreateMoneyString(price)
  if price > self.data.price * quantity then
    priceText = priceText .. "\n" .. RED_FONT_COLOR:WrapTextInColorCode(AUCTION_HOUSE_DIALOG_PRICE_UPDATED)
  end

  local dialog = StaticPopup_Show(
    Auctionator.Constants.DialogNames.BuyAuction,
    AUCTION_HOUSE_DIALOG_ITEM_FORMAT:format(itemLink, quantity),
    priceText,
    self
  )
  if dialog then
    self.offerShown = true
    dialog.data2 = self.data
  else
    self:CancelPurchase()
  end
end

function AuctionatorConfirmDropDownMixin:Confirm(offer)
  if not offer or offer ~= self.data or not self.offerShown or Auctionator.AH.Queue.closed or not self:IsVisible() then return end
  if not Auctionator.AH.IsNotThrottled() then return true end
  if offer.itemType == Auctionator.Constants.ITEM_TYPES.ITEM then
    self.data = nil
    C_AuctionHouse.PlaceBid(offer.auctionID, offer.price)
  elseif self.commoditiesPurchaseOngoing then
    if C_AuctionHouse.GetQuoteDurationRemaining() <= 0 then
      self:CancelPurchase()
      UIErrorsFrame:AddMessage(AUCTION_HOUSE_DIALOG_PRICE_UNAVAILABLE, 1.0, 0.1, 0.1, 1.0)
      return
    end
    FrameUtil.UnregisterFrameForCustomEvents(self, QUOTE_EVENTS)
    self.commoditiesPurchaseOngoing = false
    self.data = nil
    C_AuctionHouse.ConfirmCommoditiesPurchase(offer.itemID, offer.quantity)
  else
    return
  end
  PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
end

function AuctionatorConfirmDropDownMixin:CancelPurchase(unavailable)
  self.offerShown = false
  self.waitingForThrottle = false
  self.data = nil
  if self.commoditiesPurchaseOngoing then
    self.commoditiesPurchaseOngoing = false
    FrameUtil.UnregisterFrameForCustomEvents(self, QUOTE_EVENTS)
    if not unavailable and not Auctionator.AH.Queue.closed then C_AuctionHouse.CancelCommoditiesPurchase() end
  end
end
