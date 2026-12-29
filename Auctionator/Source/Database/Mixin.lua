Auctionator.DatabaseMixin = {}
function Auctionator.DatabaseMixin:Init(db)
  self.db = db
end

function Auctionator.DatabaseMixin:SetPrice(dbKey, newMinPrice, available)
  if not dbKey or type(newMinPrice) ~= "number" or newMinPrice <= 0 then return end
  if type(self.db[dbKey]) ~= "table" then
    self.db[dbKey] = {
      l={}, -- Lowest low price on a given day
      h={}, -- Highest low price on a given day
      a={}, -- Highest quantity seen on a given day
      m=0   -- Last seen minimum price
    }
  end

  self.db[dbKey].m = newMinPrice

  self:InternalUpdateHistory(dbKey, newMinPrice, available)
end

function Auctionator.DatabaseMixin:GetPrice(dbKey)
  if type(self.db[dbKey]) == "table" then
    return self.db[dbKey].m
  else
    return nil
  end
end

function Auctionator.DatabaseMixin:GetFirstPrice(dbKeys)
  for _, dbKey in ipairs(dbKeys) do
    local price = self:GetPrice(dbKey)
    if price then
      return price
    end
  end
  return nil
end

--Takes all the items with a list of their prices, and determines the minimum
--price.
function Auctionator.DatabaseMixin:ProcessScan(itemIndexes)
  Auctionator.Debug.Message("Auctionator.DatabaseMixin.ProcessScan")
  local startTime = debugprofilestop()

  local count = 0

  for dbKey, info in pairs(itemIndexes) do
    local minPrice, available = nil, 0
    for _, entry in ipairs(info) do
      if type(entry.price) == "number" and entry.price > 0 and type(entry.available) == "number" and entry.available > 0 then
        available = available + entry.available
        minPrice = minPrice and math.min(minPrice, entry.price) or entry.price
      end
    end
    if minPrice then
      self:SetPrice(dbKey, minPrice, available)
      count = count + 1
    end
  end

  Auctionator.Debug.Message("Processing time: " .. tostring(debugprofilestop() - startTime))
  return count
end

local function GetScanDay()
  return (math.floor ((time() - Auctionator.Constants.SCAN_DAY_0) / (86400)));
end

function Auctionator.DatabaseMixin:InternalUpdateHistory(dbKey, buyoutPrice, available)
  local daysSinceZero = GetScanDay()

  local data = self.db[dbKey]
  data.l = data.l or {}
  data.h = data.h or {}
  local highest = data.h[daysSinceZero]
  local lowest = data.l[daysSinceZero] or highest
  if not highest or buyoutPrice > highest then
    data.h[daysSinceZero] = buyoutPrice
  end
  if lowest and (lowest ~= buyoutPrice or data.l[daysSinceZero]) then
    data.l[daysSinceZero] = math.min(lowest, buyoutPrice)
  end

  if available == nil then
    return
  end

  -- Compatibility for databases without "Available" information in them, all
  -- databases prior to December 2020 would not have the "a" field in them
  if self.db[dbKey].a == nil then
    self.db[dbKey].a = {}
  end

  local prevAvailable = self.db[dbKey].a[daysSinceZero]
  if prevAvailable ~= nil then
    self.db[dbKey].a[daysSinceZero] = math.max(prevAvailable, available)
  else
    self.db[dbKey].a[daysSinceZero] = available
  end
end

function Auctionator.DatabaseMixin:GetItemCount()
  local count = 0
  for _, _ in pairs(self.db) do
    count = count + 1
  end

  return count
end

function Auctionator.DatabaseMixin:Prune()
  local cutoffDay = GetScanDay() - Auctionator.Config.Get(Auctionator.Config.Options.PRICE_HISTORY_DAYS)

  local entriesPruned = 0

  for _, priceData in pairs(self.db) do
    if type(priceData) == "table" then
      for _, field in ipairs({"h", "l", "a"}) do
        if type(priceData[field]) == "table" then
          for day in pairs(priceData[field]) do
            if type(day) == "number" and day <= cutoffDay then
              priceData[field][day] = nil
              entriesPruned = entriesPruned + 1
            end
          end
        end
      end
    end
  end

  Auctionator.Debug.Message("Auctionator.DatabaseMixin:Prune Pruned " .. tostring(entriesPruned) .. " entries")
end

function Auctionator.DatabaseMixin:GetPriceHistory(dbKey)
  if type(self.db[dbKey]) ~= "table" or type(self.db[dbKey].h) ~= "table" then
    return {}
  end

  local itemData = self.db[dbKey]

  local results = {}

  local sortedDays = {}
  for day in pairs(itemData.h) do
    if type(day) == "number" then table.insert(sortedDays, day) end
  end
  table.sort(sortedDays)

  for _, day in ipairs(sortedDays) do
    table.insert(results, {
     date = Auctionator.Utilities.PrettyDate(
        day * 86400 + Auctionator.Constants.SCAN_DAY_0
     ),
     rawDay = day,
     minSeen = itemData.l and itemData.l[day] or itemData.h[day],
     maxSeen = itemData.h[day],
     -- Compatibility for when the a[vailable] field is unavailable
     available = itemData.a and itemData.a[day],
   })
 end

 return results
end
