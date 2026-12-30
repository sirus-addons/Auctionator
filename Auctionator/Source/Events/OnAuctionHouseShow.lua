local function AttachFrame()
  Auctionator.AH.Initialize()

  if Auctionator.State.AuctionatorFrame == nil then
    Auctionator.State.AuctionatorFrame = CreateFrame("FRAME", "AuctionatorAHFrame", AuctionHouseFrame, "AuctionatorAHFrameTemplate")
  else
    Auctionator.State.AuctionatorFrame:Show()
  end
end

function Auctionator.Events.OnAuctionHouseShow(isCustom)
  Auctionator.Debug.Message("Auctionator.Events.OnAuctionHouseShow()")

  if Auctionator.State.Loaded and AuctionHouseFrame and AuctionHouseFrame:IsShown() then
    Auctionator.Events.pendingShow = nil
    AttachFrame()
    return
  end

  local pending = {}
  Auctionator.Events.pendingShow = pending
  C_Timer.After(0, function()
    if Auctionator.Events.pendingShow ~= pending then return end
    Auctionator.Events.pendingShow = nil
    if not Auctionator.State.Loaded or not AuctionHouseFrame then return end
    if isCustom and not AuctionHouseFrame:IsShown() and CanOpenPanels() and not InCombatLockdown() then
      EventRegistry:TriggerEvent("AuctionFrame.PreShow")
      ShowUIPanel(AuctionHouseFrame)
    end
    if AuctionHouseFrame:IsShown() then AttachFrame() end
  end)
end
