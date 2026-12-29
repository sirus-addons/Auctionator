AuctionatorTabMixin = {}

function AuctionatorTabMixin:Initialize(name, tabTemplate, tabHeader, displayMode)
  Auctionator.Debug.Message("AuctionatorTabMixin:Initialize()")

  AuctionHouseFrameDisplayMode[name] = displayMode

  self.ahTitle = tabHeader
  self.displayMode = name
  self:SetAttribute("displayMode", name)

  PanelTemplates_DeselectTab(self)

  -- Create this tab's frame
  self.frameRef = CreateFrame(
    "FRAME",
    displayMode[1],
    AuctionHouseFrame,
    tabTemplate
  )
  self.frameRef:Hide()
  AuctionHouseFrame.tabsForDisplayMode[displayMode] = #AuctionHouseFrame.Tabs
  
  local middleDisabled = self.MiddleDisabled or _G[self:GetName().."MiddleDisabled"]
  if middleDisabled then
    self:SetPoint("LEFT", AuctionHouseFrame.Tabs[#AuctionHouseFrame.Tabs - 1], "RIGHT", -15, 0)
  end
end

function AuctionatorTabMixin:Selected()
  PortraitFrameTemplate_SetTitle(AuctionHouseFrame, self.ahTitle)
end

function AuctionatorTabMixin:DeselectTab()
  PanelTemplates_DeselectTab(self)
  self.frameRef:Hide()
end

function AuctionatorTabMixin:OnShow()
  if not Auctionator.Config.Get(Auctionator.Config.Options.SMALL_TABS) then
    PanelTemplates_TabResize(self, 20)
  end
end
