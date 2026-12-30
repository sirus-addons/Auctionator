AuctionatorTabContainerMixin = {}

local function InitializeFromDetails(details)
  local frameName = "AuctionatorTabs_" .. details.name
  local frame = CreateFrame(
    "BUTTON",
    frameName,
    AuctionHouseFrame,
    "AuctionatorTabButtonTemplate"
  )

  frame:SetText(details.textLabel)

  frame:HookScript("OnShow", AuctionatorTabMixin.OnShow)

  if not Auctionator.Config.Get(Auctionator.Config.Options.SMALL_TABS) then
    PanelTemplates_TabResize(frame, 20)
  end

  frame:Initialize(details.name, details.tabTemplate, details.tabHeader, {details.tabFrameName})

  return frame
end

function AuctionatorTabContainerMixin:OnLoad()
  Auctionator.Debug.Message("AuctionatorTabContainerMixin:OnLoad()")

  -- Tabs are sorted to avoid inconsistent ordering based on the addon loading
  -- order
  table.sort(
    Auctionator.Tabs.State.knownTabs,
    function(left, right)
      return left.tabOrder < right.tabOrder
    end
  )

  self.Tabs = {}

  for _, details in ipairs(Auctionator.Tabs.State.knownTabs) do
    table.insert(self.Tabs, InitializeFromDetails(details))
  end

  PanelTemplates_SetNumTabs(AuctionHouseFrame, #AuctionHouseFrame.Tabs)
  self:HookTabs()
end

function AuctionatorTabContainerMixin:OnShow()
  local padding = 0

  if Auctionator.Config.Get(Auctionator.Config.Options.SMALL_TABS) then
    for i, tab in ipairs(AuctionHouseFrame.Tabs) do
      PanelTemplates_TabResize(tab, padding)
    end
  end
end

function AuctionatorTabContainerMixin:IsAuctionatorFrame(displayMode)
  for _, frame in pairs(self.Tabs) do
    if AuctionHouseFrameDisplayMode[frame.displayMode] == displayMode then
      return true, frame
    end
  end

  return false, nil
end

function AuctionatorTabContainerMixin:HookTabs()
  hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(frame)
    Auctionator.Debug.Message("SetDisplayMode", frame.displayMode)

    local isAuctionatorFrame, tab = self:IsAuctionatorFrame(frame.displayMode)

    for _, auctionatorTab in pairs(self.Tabs) do
      if auctionatorTab ~= tab then
        auctionatorTab:DeselectTab()
      end
    end

    if isAuctionatorFrame then
      tab:Selected()
    elseif frame.displayMode == AuctionHouseFrameDisplayMode.CommoditiesBuy
        or frame.displayMode == AuctionHouseFrameDisplayMode.ItemBuy then
      PanelTemplates_SetTab(frame, frame.tabsForDisplayMode[AuctionHouseFrameDisplayMode.Buy])
      frame:UpdateTitle()
    end
  end)
end
