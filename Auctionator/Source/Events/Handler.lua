local pendingBindings = {}

function Auctionator.Events.UpdateBindings(frame, ...)
  if InCombatLockdown() then
    pendingBindings[frame] = {...}
    return
  end
  pendingBindings[frame] = nil
  ClearOverrideBindings(frame)
  for i = 1, select("#", ...) do
    local binding = select(i, ...)
    if binding[2] and binding[2] ~= "" then
      SetOverrideBinding(frame, unpack(binding))
    end
  end
end

-- Called from AuctionatorCore frame's OnEvent (defined in Auctionator.xml)
-- self: AuctionatorCore Frame (see Auctionator.xml)
-- event: Event name string
function Auctionator.Events.Handler(self, event, ...)
  -- Auctionator.Debug.Message("Auctionator.Events.Handler", event, ...)
  if event == "VARIABLES_LOADED" then
    Auctionator.Events.VariablesLoaded()
  elseif event == "AUCTION_HOUSE_SHOW" then
    Auctionator.Events.OnAuctionHouseShow(...)
  elseif event == "AUCTION_HOUSE_CLOSED" or event == "AUCTION_HOUSE_DISABLED" then
    Auctionator.Events.pendingShow = nil
    local selling = AuctionHouseFrame and AuctionHouseFrame.AuctionatorSellingFrame
    if selling and selling.ConfirmDropDown then selling.ConfirmDropDown:OnHide() end
    if Auctionator.State.AuctionatorFrame then Auctionator.State.AuctionatorFrame:Hide() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    for frame, bindings in pairs(pendingBindings) do
      Auctionator.Events.UpdateBindings(frame, unpack(bindings))
    end
  elseif event == "TRADE_SKILL_SHOW" then
    Auctionator.ReagentSearch.InitializeSearchButton()
  elseif event == "MERCHANT_SHOW" then
    Auctionator.ReagentSearch.CacheVendorPrices()
  elseif event == "CHAT_MSG_ADDON" then
    -- For now, just drop the message - we
    -- need to aggregate the messages and provide a pop up
    -- asking people if they want to import
  end
end
