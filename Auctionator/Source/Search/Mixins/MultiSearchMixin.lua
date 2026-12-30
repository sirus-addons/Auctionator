AuctionatorMultiSearchMixin = {}

function AuctionatorMultiSearchMixin:InitSearch(completionCallback, incrementCallback)
  Auctionator.Debug.Message("AuctionatorMultiSearchMixin:InitSearch()")

  self:RegisterProviderEvents()

  self.complete = true
  self.onSearchComplete = completionCallback or function()
    Auctionator.Debug.Message("Search completed.")
  end
  self.onNextSearch = incrementCallback or function()
    Auctionator.Debug.Message("Next search.")
  end
end

function AuctionatorMultiSearchMixin:OnEvent(event, ...)
  if not self.complete and not self.nextPending and Auctionator.AH.HasBrowseRequest(self) then
    self:OnSearchEventReceived(event, ...)
  end
end

function AuctionatorMultiSearchMixin:Search(terms)
  Auctionator.Debug.Message("AuctionatorMultiSearchMixin:Search()", terms)

  if self.ResetFilters then self:ResetFilters() end
  self.nextPending = nil
  self.complete = false
  self.results = {}

  self:SetTerms(terms)
  self:NextSearch()
end

function AuctionatorMultiSearchMixin:AddResults(results)
  Auctionator.Debug.Message("AuctionatorSearchProviderMixin:AddResults()")

  if self.complete or self.nextPending then return end
  for index = 1, #results do
    table.insert(self.results, results[index])
  end

  if self:HasCompleteTermResults() then
    local pending = {}
    self.nextPending = pending
    C_Timer.After(0, function()
      if self.nextPending == pending then
        self.nextPending = nil
        self:NextSearch()
      end
    end)
  end
end

function AuctionatorMultiSearchMixin:CancelSearch()
  if self.complete then return end
  self.complete = true
  Auctionator.AH.ReleaseBrowse(self)
  self.nextPending = nil
  if self.ResetFilters then self:ResetFilters() end
  self.onSearchComplete(self.results)
end

function AuctionatorMultiSearchMixin:NextSearch()
  if self:HasMoreTerms() then
    self.onNextSearch(
      self:GetCurrentSearchIndex(),
      self:GetSearchTermCount(),
      self.results
    )
    self:GetSearchProvider()(self:GetNextSearchParameter())
  else
    Auctionator.Debug.Message("AuctionatorMultiSearchMixin:NextSearch Complete")
    self:CancelSearch()
  end
end
