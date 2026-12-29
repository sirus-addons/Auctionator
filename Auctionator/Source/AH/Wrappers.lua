local function QueueSearch(send, itemKey, sorts, separateOwnerItems, owner)
  Auctionator.AH.Queue:Enqueue(function()
    if owner then owner.waitingForResults = itemKey end
    send(itemKey, sorts, separateOwnerItems)
  end, function() return not owner or owner.expectedItemKey == itemKey end)
end

function Auctionator.AH.SendSearchQuery(itemKey, sorts, separateOwnerItems, owner)
  QueueSearch(C_AuctionHouse.SendSearchQuery, itemKey, sorts, separateOwnerItems, owner)
end

function Auctionator.AH.SendSellSearchQuery(itemKey, sorts, separateOwnerItems, owner)
  QueueSearch(C_AuctionHouse.SendSellSearchQuery, itemKey, sorts, separateOwnerItems, owner)
end

function Auctionator.AH.QueryOwnedAuctions(...)
  local args, count = {...}, select("#", ...)
  Auctionator.AH.Queue:Enqueue(function()
    C_AuctionHouse.QueryOwnedAuctions(unpack(args, 1, count))
  end)
end

local browse

function Auctionator.AH.ResetBrowse(query)
  if browse and browse.query ~= query then
    local owner = browse.owner
    browse = nil
    if owner and owner.CancelSearch then owner:CancelSearch() end
  end
end

function Auctionator.AH.ReleaseBrowse(owner)
  if browse and browse.owner == owner then browse = nil end
end

function Auctionator.AH.IsBrowsePending()
  return browse and not browse.sent
end

function Auctionator.AH.HasBrowseRequest(owner)
  return browse and browse.sent and (not owner or browse.owner == owner)
end

function Auctionator.AH.SendBrowseQuery(query, owner)
  if type(query) ~= "table" or Auctionator.AH.Queue.closed then return end
  if browse and browse.owner ~= owner then Auctionator.AH.ResetBrowse() end
  local request = {query = CopyTable(query), owner = owner}
  request.query.filters = request.query.filters or {}
  request.query.sorts = request.query.sorts or {}
  request.query.itemClassFilters = request.query.itemClassFilters or {}
  browse = request
  Auctionator.AH.Queue:Enqueue(function()
    request.sent = true
    C_AuctionHouse.SendBrowseQuery(request.query)
  end, function() return browse == request end)
end

function Auctionator.AH.HasFullBrowseResults()
  return (not browse or browse.sent) and C_AuctionHouse.HasFullBrowseResults()
end

function Auctionator.AH.RequestMoreBrowseResults()
  local request = browse
  if not request or not request.sent or request.waiting or C_AuctionHouse.HasFullBrowseResults() then return end
  request.waiting = true
  Auctionator.AH.Queue:Enqueue(function()
    request.waiting = false
    C_AuctionHouse.RequestMoreBrowseResults()
  end, function() return browse == request and not C_AuctionHouse.HasFullBrowseResults() end)
end

function Auctionator.AH.IsNotThrottled()
  return Auctionator.AH.Internals.throttling:IsReady()
end

function Auctionator.AH.CancelAuction(auctionID, validate, onSend)
  if not auctionID or not validate or not validate() then return end
  Auctionator.AH.Queue:Enqueue(function()
    if validate() then
      C_AuctionHouse.CancelAuction(auctionID)
      if onSend then onSend() end
    end
  end, function()
    return C_AuctionHouse.CanCancelAuction(auctionID) and validate()
  end)
end

function Auctionator.AH.SupportsReplication()
  local count = C_AuctionHouse.GetNumReplicateItems and C_AuctionHouse.GetNumReplicateItems()
  return type(count) == "number"
end

function Auctionator.AH.ReplicateItems()
  if Auctionator.AH.SupportsReplication() then
    Auctionator.AH.Queue:Enqueue(C_AuctionHouse.ReplicateItems)
  elseif Auctionator.State.IncrementalScanFrameRef then
    Auctionator.State.IncrementalScanFrameRef:InitiateScan()
  end
end

function Auctionator.AH.GetItemKeyInfo(itemKey, callback)
  Auctionator.AH.Internals.itemKeyLoader:Get(itemKey, callback)
end
