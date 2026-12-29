AuctionatorScanButtonMixin = {}

function AuctionatorScanButtonMixin:OnLoad()
  DynamicResizeButton_Resize(self)
  self:SetAttribute("tooltipTitleText", AUCTIONATOR_L_FULL_SCAN_BUTTON)
  self:HookScript("OnEnter", AuctionatorConfigTooltipMixin.OnEnter)
  self:HookScript("OnLeave", AuctionatorConfigTooltipMixin.OnLeave)
end

function AuctionatorScanButtonMixin:OnClick()
  Auctionator.State.IncrementalScanFrameRef:InitiateScan()
end
