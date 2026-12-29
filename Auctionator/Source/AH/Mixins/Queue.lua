Auctionator.AH.Queue = {}

function Auctionator.AH.Queue:Init()
  self.queue = {}
  Auctionator.EventBus:Register(self, {
    Auctionator.AH.Events.Ready
  })
end

local function Dequeue(self)
  local throttle = Auctionator.AH.Internals.throttling
  while not self.closed and #self.queue > 0 and throttle:IsReady() do
    local request = table.remove(self.queue, 1)
    if not request.valid or request.valid() then
      throttle:Call(request.run)
      return
    end
  end
end

function Auctionator.AH.Queue:Clear()
  self.closed = true
  self.queue = {}
  Auctionator.AH.ResetBrowse()
end

function Auctionator.AH.Queue:Enqueue(func, valid)
  if self.closed then return end
  table.insert(self.queue, {run = func, valid = valid})
  Dequeue(self)
end

function Auctionator.AH.Queue:ReceiveEvent(event)
  Dequeue(self)
end
