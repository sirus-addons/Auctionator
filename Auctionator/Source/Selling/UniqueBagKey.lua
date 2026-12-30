function Auctionator.Selling.UniqueBagKey(entry)
  local result = Auctionator.Utilities.ItemKeyString(entry.itemKey) .. " " .. entry.quality

  if not entry.auctionable then
    result = result .. " x"
  end

  return result
end

function Auctionator.Selling.GetAvailablePostCount(entry)
  if not entry or not entry.location or not entry.location:IsValid() then return 0 end
  if entry.itemType == Auctionator.Constants.ITEM_TYPES.COMMODITY then
    return C_AuctionHouse.GetAvailablePostCount(entry.location) or 0
  end
  if entry.itemType ~= Auctionator.Constants.ITEM_TYPES.ITEM or not entry.auctionable then return 0 end

  local key = entry.itemKey
  if not key or not key.itemID or not key.itemSuffix or not key.itemLevel or key.itemLevel <= 0
      or not entry.quality or not entry.itemLink or entry.itemLink == "" then return 1 end

  local wanted = Auctionator.Selling.UniqueBagKey(entry)
  local count = 0
  for bag = 0, NUM_BAG_SLOTS do
    local slots = GetContainerNumSlots(bag)
    if not slots then return 1 end
    for slot = 1, slots do
      local itemID = GetContainerItemID(bag, slot)
      if not itemID or itemID == 0 then
        local icon, quantity = GetContainerItemInfo(bag, slot)
        if icon or (quantity and quantity > 0) or GetContainerItemLink(bag, slot) then return 1 end
      elseif itemID == key.itemID then
        local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
        if not location:IsValid() or GetContainerItemLink(bag, slot) ~= entry.itemLink then return 1 end
        local info = Auctionator.Utilities.ItemInfoFromLocation(location)
        if not info or info.count ~= 1 or not info.itemKey.itemSuffix or not info.itemKey.itemLevel
            or info.itemType ~= entry.itemType or info.itemLink ~= entry.itemLink
            or Auctionator.Selling.UniqueBagKey(info) ~= wanted then return 1 end
        count = count + info.count
      end
    end
  end
  local available = C_AuctionHouse.GetAvailablePostCount(entry.location)
  if not available or available < 1 then return 0 end
  return count == available and count or 1
end
