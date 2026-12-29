AuctionatorEscapeToCloseMixin = {}

function AuctionatorEscapeToCloseMixin:OnShow()
  Auctionator.Events.UpdateBindings(self, {true, "ESCAPE", string.format("CLICK %s:RightButton", self:GetName())})
end

function AuctionatorEscapeToCloseMixin:OnHide()
  Auctionator.Events.UpdateBindings(self)
end
