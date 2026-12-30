AuctionatorAHThrottlingFrameMixin = {}

local THROTTLING_EVENTS = {
  "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
  "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
  "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
  "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT",
  "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
  "AUCTION_HOUSE_BROWSE_FAILURE",
  "AUCTION_HOUSE_AUCTION_CREATED",
  "AUCTION_MULTISELL_UPDATE",
  "AUCTION_MULTISELL_FAILURE",
  "AUCTION_HOUSE_CLOSED",
  "AUCTION_HOUSE_DISABLED"
}

function AuctionatorAHThrottlingFrameMixin:OnLoad()
  Auctionator.Debug.Message("AuctionatorAHThrottlingFrameMixin:OnLoad")
  self.oldReady = false

  FrameUtil.RegisterFrameForCustomEvents(self, THROTTLING_EVENTS)

  Auctionator.EventBus:RegisterSource(self, "AuctionatorAHThrottlingFrameMixin")
end

function AuctionatorAHThrottlingFrameMixin:FinishPost()
  local pending = self.pendingPost
  self.pendingPost = nil
  if not pending or pending.confirmed == 0 then return end
  pending.quantity = pending.confirmed
  Auctionator.EventBus:Fire(self, Auctionator.Selling.Events.AuctionCreated, pending)
  Auctionator.EventBus:Fire(self, Auctionator.Selling.Events.RefreshHistory)
end

function AuctionatorAHThrottlingFrameMixin:OnEvent(eventName, ...)
  local pending = self.pendingPost
  if pending then
    if eventName == "AUCTION_MULTISELL_UPDATE" then
      local progress, total = ...
      if pending.multiple and total == pending.quantity and progress > pending.confirmed and progress <= total then
        pending.confirmed = progress
      end
    elseif eventName == "AUCTION_HOUSE_AUCTION_CREATED" then
      if not pending.multiple then pending.confirmed = pending.quantity end
      if pending.confirmed == pending.quantity then self:FinishPost() end
    elseif eventName == "AUCTION_MULTISELL_FAILURE" or eventName == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY"
        or eventName == "AUCTION_HOUSE_CLOSED" or eventName == "AUCTION_HOUSE_DISABLED" then
      self:FinishPost()
    end
  end
  if eventName == "AUCTION_HOUSE_CLOSED" or eventName == "AUCTION_HOUSE_DISABLED" then
    Auctionator.AH.Queue:Clear()
    Auctionator.AH.Internals.itemKeyLoader:Reset()
    self.oldReady = false
    return
  end
  if Auctionator.AH.Queue.closed then return end
  if eventName == "AUCTION_HOUSE_BROWSE_FAILURE" then
    Auctionator.AH.ResetBrowse()
    if not Auctionator.Config.Get(Auctionator.Config.Options.SILENCE_AUCTION_ERRORS) then
      Auctionator.Utilities.Message(ERR_AUCTION_DATABASE_ERROR)
    end
  end
  if eventName == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" and self:IsReady() then
    Auctionator.EventBus:Fire(self, Auctionator.AH.Events.Ready)
  end
  local ready = self:IsReady()
  if self.oldReady ~= ready then
    self.oldReady = ready
    Auctionator.EventBus:Fire(self, Auctionator.AH.Events.ThrottleUpdate, ready)
  end
end

function AuctionatorAHThrottlingFrameMixin:Call(func)
  self.oldReady = false
  Auctionator.EventBus:Fire(self, Auctionator.AH.Events.ThrottleUpdate, false)
  func()
end

function AuctionatorAHThrottlingFrameMixin:IsReady()
  return not Auctionator.AH.Queue.closed and C_AuctionHouse.IsThrottledMessageSystemReady()
end
