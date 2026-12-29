local function SelectOwnItem(self)
  local bagID = self.GetBagID and self:GetBagID() or self:GetParent():GetID()
  local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, self:GetID());

  if not itemLocation:IsValid() or not C_AuctionHouse.IsSellItemValid(itemLocation) then
    return
  end

  local itemInfo = Auctionator.Utilities.ItemInfoFromLocation(itemLocation)
  if not itemInfo or not AuctionatorTabs_Selling then return end

  -- Deselect any items in the "Sell" tab
  AuctionHouseFrame.ItemSellFrame:SetItem(nil, nil, false)
  AuctionHouseFrame.CommoditiesSellFrame:SetItem(nil, nil, false)

  AuctionatorTabs_Selling:Click()

  itemInfo.count = Auctionator.Selling.GetAvailablePostCount(itemInfo)
  if itemInfo.count <= 0 then return end

  Auctionator.EventBus
    :RegisterSource(self, "ContainerFrameItemButton_OnModifiedClick hook")
    :Fire(self, Auctionator.Selling.Events.BagItemClicked, itemInfo)
    :UnregisterSource(self)
end

local function AHShown()
  return AuctionHouseFrame and AuctionHouseFrame:IsShown()
end

hooksecurefunc(_G, "ContainerFrameItemButton_OnClick", function(self, button)
  if AHShown() and
      Auctionator.Utilities.IsShortcutActive(Auctionator.Config.Get(Auctionator.Config.Options.SELLING_BAG_SELECT_SHORTCUT), button) then
    SelectOwnItem(self)
  end
end)

hooksecurefunc(_G, "ContainerFrameItemButton_OnModifiedClick", function(self, button)
  if AHShown() and
      Auctionator.Utilities.IsShortcutActive(Auctionator.Config.Get(Auctionator.Config.Options.SELLING_BAG_SELECT_SHORTCUT), button) then
    SelectOwnItem(self)
  end
end)
