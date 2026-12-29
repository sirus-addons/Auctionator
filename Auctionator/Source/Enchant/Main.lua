local armorClassID = {
  [ITEM_CLASS_2] = LE_ITEM_CLASS_WEAPON,
  [ITEM_CLASS_4] = LE_ITEM_CLASS_ARMOR,
}

local function getItemID(itemLink)
  if type(itemLink) == "string" then
    return tonumber(string.match(itemLink, "item:(%d+)")) or 0
  end
  return 0
end

local disenchantBlacklist = {
  [20406] = true,
  [20407] = true,
  [20408] = true,
}

local function isDisenchantable(itemInfo)
  return
    itemInfo[Auctionator.Constants.ITEM_INFO.RARITY] ~= nil and (
      (
        itemInfo[Auctionator.Constants.ITEM_INFO.ITEM_TYPE] == ITEM_CLASS_2 or
        itemInfo[Auctionator.Constants.ITEM_INFO.ITEM_TYPE] == ITEM_CLASS_4
      ) and
      itemInfo[Auctionator.Constants.ITEM_INFO.RARITY] >= Enum.ItemQuality.Uncommon and
      itemInfo[Auctionator.Constants.ITEM_INFO.RARITY] <= Enum.ItemQuality.Epic and
      not disenchantBlacklist[getItemID(itemInfo[Auctionator.Constants.ITEM_INFO.LINK])]
    )
end

function Auctionator.Enchant.DisenchantStatus(itemInfo)
  local eligible = isDisenchantable(itemInfo)
  return {
    isDisenchantable = eligible,
    supportedXpac = eligible and Auctionator.Enchant.GetDisenchantReagents(itemInfo) ~= nil
  }
end

function Auctionator.Enchant.GetDisenchantReagents(itemInfo)
  local classID = armorClassID[itemInfo[Auctionator.Constants.ITEM_INFO.ITEM_TYPE]]
  local deTable = classID and Auctionator.Enchant.DE_TABLE[Auctionator.Enchant.DE_KEY(classID, itemInfo[Auctionator.Constants.ITEM_INFO.RARITY] or 2)]
  if deTable and itemInfo[Auctionator.Constants.ITEM_INFO.ILEVEL] then
    for i = 1, #deTable do
      if (itemInfo[Auctionator.Constants.ITEM_INFO.ILEVEL] >= deTable[i][1] and itemInfo[Auctionator.Constants.ITEM_INFO.ILEVEL] <= deTable[i][2]) then
        return deTable[i]
      end
    end
  else
    return nil
  end
end

function Auctionator.Enchant.GetDisenchantAuctionPrice(itemLink)
  local itemInfo = { GetItemInfo(itemLink) }

  if not isDisenchantable(itemInfo) then
    return nil
  end

  local disenchantInfo = Auctionator.Enchant.GetDisenchantReagents(itemInfo)

  if disenchantInfo == nil then
    return nil
  end

  local price = 0

  for i = 3, #disenchantInfo, 3 do
    local reagentPrice = Auctionator.Database:GetPrice(tostring(disenchantInfo[i + 2]));
    if not reagentPrice then return nil end
    price = price + (disenchantInfo[i] * disenchantInfo[i + 1] * reagentPrice)
  end

  return math.floor(price / 100)
end
