function Auctionator.Utilities.DBKeyFromBrowseResult(result)
    if not result or not result.itemKey or not result.itemKey.itemID then return {} end
  if (result.itemKey.itemLevel or 0) >= Auctionator.Constants.ITEM_LEVEL_THRESHOLD then
      return {
        "g:" .. result.itemKey.itemID .. ":" .. result.itemKey.itemLevel,
        tostring(result.itemKey.itemID)
      }
    else
      return {tostring(result.itemKey.itemID)}
    end
end
