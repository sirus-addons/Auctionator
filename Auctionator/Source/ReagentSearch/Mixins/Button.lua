AuctionatorReagentSearchButtonMixin = {}

function AuctionatorReagentSearchButtonMixin:OnLoad()
  DynamicResizeButton_Resize(self)

  FrameUtil.RegisterFrameForCustomEvents(self, {
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
  })

  hooksecurefunc("TradeSkillFrame_SetSelection", function(id)
    self:ShowWhenRecipeAndAHOpen()
    if self:IsVisible() then
      self:UpdateTotal()
    end
  end)

  Auctionator.API.v1.RegisterForDBUpdate(AUCTIONATOR_L_REAGENT_SEARCH, function()
    self:ShowWhenRecipeAndAHOpen()

    if self:IsVisible() then
      self:UpdateTotal()
    end
  end)

  DynamicResizeButton_Resize(self)
end

function AuctionatorReagentSearchButtonMixin:ShowWhenRecipeAndAHOpen()
  local selectionIndex = GetTradeSkillSelectionIndex()
  local valid = selectionIndex and selectionIndex > 0 and selectionIndex <= GetNumTradeSkills()
  self:SetShown(AuctionHouseFrame and AuctionHouseFrame:IsShown() and valid and select(2, GetTradeSkillInfo(selectionIndex)) ~= "header")
end

function AuctionatorReagentSearchButtonMixin:UpdateTotal()
  local price, label
  if Auctionator.Config.Get(Auctionator.Config.Options.CRAFTING_COST_SHOW_PROFIT) then
    price, label = Auctionator.ReagentSearch.GetAHProfit(), AUCTIONATOR_L_PROFIT_COLON
  else
    price, label = Auctionator.ReagentSearch.GetSkillReagentsTotal(), AUCTIONATOR_L_TO_CRAFT_COLON
  end
  local value = price and Auctionator.Utilities.CreateMoneyString(price) or AUCTIONATOR_L_UNKNOWN
  self.Total:SetText(label .. " " .. WHITE_FONT_COLOR:WrapTextInColorCode(value))
end

function AuctionatorReagentSearchButtonMixin:OnClick()
  if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
    Auctionator.ReagentSearch.DoTradeSkillReagentsSearch()
  end
end

function AuctionatorReagentSearchButtonMixin:OnEvent(...)
  self:ShowWhenRecipeAndAHOpen()
  if self:IsVisible() then self:UpdateTotal() end
end
