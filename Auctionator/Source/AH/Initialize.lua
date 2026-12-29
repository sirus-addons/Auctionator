function Auctionator.AH.Initialize()
  Auctionator.AH.Queue.closed = false
  if Auctionator.AH.Internals ~= nil then
    return
  end
  Auctionator.AH.Internals = {}

  hooksecurefunc(C_AuctionHouse, "SendBrowseQuery", Auctionator.AH.ResetBrowse)
  if C_AuctionHouse.SearchForItemKeys then
    hooksecurefunc(C_AuctionHouse, "SearchForItemKeys", Auctionator.AH.ResetBrowse)
  end

  Auctionator.AH.Internals.throttling = CreateFrame(
    "FRAME",
    "AuctionatorAHThrottlingFrame",
    AuctionHouseFrame,
    "AuctionatorAHThrottlingFrameTemplate"
  )

  Auctionator.AH.Internals.itemKeyLoader = CreateFrame(
    "FRAME",
    "AuctionatorAHItemKeyLoaderFrame",
    AuctionHouseFrame,
    "AuctionatorAHItemKeyLoaderFrameTemplate"
  )

  Auctionator.AH.Queue:Init()
end
