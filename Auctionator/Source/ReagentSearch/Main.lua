function Auctionator.ReagentSearch.DoTradeSkillReagentsSearch()
  local id = GetTradeSkillSelectionIndex()
  if not id or id < 1 then return end
  local skillName, skillType, _, _, altVerb = GetTradeSkillInfo(id)
  if not skillName or skillType == "header" then return end
  if type(skillName) == "string" then
    skillName = string.gsub(skillName, "^"..AUCTIONATOR_L_ENCHANT, AUCTIONATOR_L_SCROLL_OF_ENCHANTS);
  end
  local items = {skillName}

  for i = 1, GetTradeSkillNumReagents(id) do
    local reagentName = GetTradeSkillReagentInfo(id, i);
    if reagentName then table.insert(items, reagentName) end
  end

  if altVerb then
    -- Enchanting names are pretty unique, and we want to be able to find the
    -- enchantment (which has a name that isn't exactly skillName)
    -- Hence we do a non-exact search.
    Auctionator.API.v1.MultiSearch(AUCTIONATOR_L_REAGENT_SEARCH, items)
  else
    -- Exact search to avoid spurious results, say with "Shrouded Cloth"
    Auctionator.API.v1.MultiSearchExact(AUCTIONATOR_L_REAGENT_SEARCH, items)
    --Auctionator.API.v1.MultiSearch(AUCTIONATOR_L_REAGENT_SEARCH, items)
  end
end

local function GetRecipeLink(id, reagent)
  if reagent and GetTradeSkillReagentItemLink then
    return GetTradeSkillReagentItemLink(id, reagent)
  elseif not reagent and GetTradeSkillItemLink then
    return GetTradeSkillItemLink(id)
  end

  local tip = AuctionatorScanningTooltip
  if tip and tip.SetTradeSkillItem then
    tip:ClearLines()
    tip:SetTradeSkillItem(id, reagent)
    return select(2, tip:GetItem())
  end
end

function Auctionator.ReagentSearch.GetSkillReagentsTotal()
  local id = GetTradeSkillSelectionIndex()
  if not id or id < 1 then return end
  local total = 0

  for i = 1, GetTradeSkillNumReagents(id) do
    local reagentCount = select(3, GetTradeSkillReagentInfo(id, i))
    local link = GetRecipeLink(id, i)
    local dbKey = Auctionator.Utilities.BasicDBKeyFromLink(link)
    if not dbKey or not reagentCount then return end
    local unitPrice = AUCTIONATOR_VENDOR_PRICE_CACHE[dbKey] or Auctionator.API.v1.GetAuctionPriceByItemLink(AUCTIONATOR_L_REAGENT_SEARCH, link)
    if not unitPrice then return end
    total = total + reagentCount * unitPrice
  end

  return total
end

function Auctionator.ReagentSearch.GetAHProfit()
  local id = GetTradeSkillSelectionIndex()
  if not id or id < 1 then return end
  local link = GetRecipeLink(id)
  local currentAH = link and Auctionator.API.v1.GetAuctionPriceByItemLink(AUCTIONATOR_L_REAGENT_SEARCH, link)
  local toCraft = Auctionator.ReagentSearch.GetSkillReagentsTotal()
  if not currentAH or not toCraft then return end

  local quantity = math.max(1, GetTradeSkillNumMade(id) or 1)
  return math.max(0, math.floor(currentAH * quantity * 0.95 - toCraft))
end

-- Add a button to the tradeskill frame to search the AH for the reagents.
-- The button (see Mixins/Button.lua) will be hidden when the AH is closed.
-- The total price is shown in a FontString next to the button
local addedFunctionality = false
function Auctionator.ReagentSearch.InitializeSearchButton()
  if addedFunctionality then
    return
  end

  if TradeSkillFrame then
    addedFunctionality = true

    local buttonFrame = CreateFrame("BUTTON", "AuctionatorTradeSkillSearch", TradeSkillFrame, "AuctionatorReagentSearchButtonTemplate");
  end
end

function Auctionator.ReagentSearch.CacheVendorPrices()
  for i = 1, GetMerchantNumItems() do
    local price, quantity, numAvailable, _, extendedCost = select(3, GetMerchantItemInfo(i))
    local itemLink = GetMerchantItemLink(i)
    local dbKey = Auctionator.Utilities.BasicDBKeyFromLink(itemLink)
    if dbKey ~= nil and price and price > 0 and quantity and quantity > 0 and numAvailable == -1 and not extendedCost then
      AUCTIONATOR_VENDOR_PRICE_CACHE[dbKey] = price / quantity
    elseif dbKey ~= nil then
      AUCTIONATOR_VENDOR_PRICE_CACHE[dbKey] = nil
    end
  end
end
