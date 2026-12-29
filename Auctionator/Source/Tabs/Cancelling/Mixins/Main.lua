AuctionatorCancellingFrameMixin = {}

local CANCEL_DIALOG = Auctionator.Constants.DialogNames.CancelAuction

StaticPopupDialogs[CANCEL_DIALOG] = {
  text = CANCEL_AUCTION_CONFIRMATION_MONEY,
  button1 = ACCEPT,
  button2 = CANCEL,
  OnShow = function(dialog, request)
    MoneyFrame_Update(dialog.moneyFrame, request.cost)
  end,
  OnAccept = function(dialog, request)
    request.submit()
  end,
  hasMoneyFrame = 1,
  showAlert = 1,
  timeout = 0,
  exclusive = 1,
  hideOnEscape = 1,
}

function AuctionatorCancellingFrameMixin:InvalidateCancellations()
  self.revision = self.revision + 1
  self.sent = {}
  StaticPopup_Hide(CANCEL_DIALOG)
end

function AuctionatorCancellingFrameMixin:OnEvent(event)
  if event == "OWNED_AUCTIONS_UPDATED" then
    self.needsRefresh = false
  else
    self:InvalidateCancellations()
    if event == "BIDS_UPDATED" and not Auctionator.AH.Queue.closed then
      self.needsRefresh = true
      local selling = self:GetParent().AuctionatorSellingFrame
      if self:IsVisible() or (selling and selling:IsVisible()) then
        Auctionator.AH.QueryOwnedAuctions({})
      end
    elseif event == "AUCTION_HOUSE_CLOSED" or event == "AUCTION_HOUSE_DISABLED" then
      self.needsRefresh = true
      self.Scan:ResetScan()
    end
  end
end

function AuctionatorCancellingFrameMixin:OnLoad()
  Auctionator.Debug.Message("AuctionatorCancellingFrameMixin:OnLoad()")

  self.ResultsListing:Init(self.DataProvider)
  self.revision = 0
  self.sent = {}
  FrameUtil.RegisterFrameForCustomEvents(self, {
    "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_DISABLED", "BIDS_UPDATED", "OWNED_AUCTIONS_UPDATED",
  })
  Auctionator.EventBus:RegisterSource(self, "AuctionatorCancellingFrame")

  Auctionator.EventBus:Register(self, {
    Auctionator.Cancelling.Events.RequestCancel,
    Auctionator.Cancelling.Events.RequestAllCancel,
    Auctionator.Cancelling.Events.TotalUpdated,
  })

  self.SearchFilter:HookScript("OnTextChanged", function()
    self.DataProvider:NoQueryRefresh()
  end)
end

function AuctionatorCancellingFrameMixin:RefreshButtonClicked()
  self.DataProvider:QueryAuctions()
end

function AuctionatorCancellingFrameMixin:CancelRow(id, row, tab)
  if Auctionator.AH.Queue.closed or self.needsRefresh or not row or not tab
      or not row:IsVisible() or not tab:IsVisible() then return end
  local entry = row.rowData
  if not entry or entry.cancelled or (entry.id or entry.auctionID) ~= id then return end
  local info = self.DataProvider:GetCancellableAuction(id, entry.sourceIndex)
  if not info then return end
  local cost = C_AuctionHouse.GetCancelCost(id)
  if type(cost) ~= "number" or cost < 0 or (info.bidder and info.bidder ~= "" and cost == 0) then return end

  local revision, attempt = self.revision, self.sent[id]
  local function valid()
    if self.revision ~= revision or self.sent[id] ~= attempt or self.needsRefresh or Auctionator.AH.Queue.closed
        or not row:IsVisible() or not tab:IsVisible() or row.rowData ~= entry or entry.cancelled
        or (entry.id or entry.auctionID) ~= id then return false end
    local current = self.DataProvider:GetCancellableAuction(id, entry.sourceIndex)
    return current and current.bidder == info.bidder and current.bidAmount == info.bidAmount
      and current.itemKey.itemID == info.itemKey.itemID and C_AuctionHouse.GetCancelCost(id) == cost
  end

  local function submit()
    Auctionator.AH.CancelAuction(id, valid, function()
      self.sent[id] = {}
      entry.cancelled = true
      if row.ApplyFade then row:ApplyFade() end
      Auctionator.EventBus:Fire(self, Auctionator.Cancelling.Events.CancelSent, id)
      PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
    end)
  end

  if cost > 0 then
    StaticPopup_Show(CANCEL_DIALOG, nil, nil, {cost = cost, submit = submit})
  else
    submit()
  end
end

function AuctionatorCancellingFrameMixin:ReceiveEvent(eventName, eventData, ...)
  if eventName == Auctionator.Cancelling.Events.RequestCancel then
    self:CancelRow(eventData, ...)

  elseif eventName == Auctionator.Cancelling.Events.RequestAllCancel then
    local sourceIndex, scan = ...
    local revision, attempt = self.revision, self.sent[eventData]
    Auctionator.AH.CancelAuction(eventData, function()
      return self.revision == revision and self.sent[eventData] == attempt and not self.needsRefresh and self:IsVisible()
        and (not scan or (scan == self.Scan.undercutAuctions and scan[1] and scan[1].auctionID == eventData))
        and self.DataProvider:CanBulkCancelAuction(eventData, sourceIndex)
    end, function()
      self.sent[eventData] = {}
      Auctionator.EventBus:Fire(self, Auctionator.Cancelling.Events.CancelSent, eventData)
    end)

  elseif eventName == Auctionator.Cancelling.Events.TotalUpdated then
    self.Total:SetText(
      AUCTIONATOR_L_TOTAL_ON_SALE:format(
        Auctionator.Utilities.CreateMoneyString(eventData)
      )
    )
  end
end
