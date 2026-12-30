function Auctionator.Utilities.ItemKeyString(itemKey)
  return itemKey.itemID .. " " .. (itemKey.itemSuffix or 0) .. " " .. (itemKey.itemLevel or 0) .. " "
end

function Auctionator.Utilities.SameSearchKey(left, right)
  return left and right and left.itemID == right.itemID
    and (left.itemLevel or 0) == (right.itemLevel or 0)
    and math.abs(left.itemSuffix or 0) == math.abs(right.itemSuffix or 0)
end
