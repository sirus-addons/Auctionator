AuctionatorEventBusMixin = {}

function AuctionatorEventBusMixin:Init()
  self.registeredListeners = {}
  self.sources = {}
  self.queue = {}
end

function AuctionatorEventBusMixin:Register(listener, eventNames)
  if listener.ReceiveEvent == nil then
    error("Attempted to register an invalid listener! ReceiveEvent method must be defined.")
    return self
  end

  for _, eventName in ipairs(eventNames) do
    if self.registeredListeners[eventName] == nil then
      self.registeredListeners[eventName] = {}
    end

    local listeners = self.registeredListeners[eventName]
    if not tIndexOf(listeners, listener) then table.insert(listeners, listener) end
    Auctionator.Debug.Message("AuctionatorEventBusMixin:Register", eventName)
  end

  return self
end

-- Assumes events have been registered exactly once
function AuctionatorEventBusMixin:Unregister(listener, eventNames)
  for _, eventName in ipairs(eventNames) do
    local listeners = self.registeredListeners[eventName]
    local index = listeners and tIndexOf(listeners, listener)
    if index then table.remove(listeners, index) end
    Auctionator.Debug.Message("AuctionatorEventBusMixin:Unregister", eventName)
  end

  return self
end

function AuctionatorEventBusMixin:IsSourceRegistered(source)
  return self.sources[source] ~= nil
end

function AuctionatorEventBusMixin:RegisterSource(source, name)
  self.sources[source] = name

  return self
end

function AuctionatorEventBusMixin:UnregisterSource(source)
  self.sources[source] = nil

  return self
end

function AuctionatorEventBusMixin:Fire(source, eventName, ...)
  if self.sources[source] == nil then
    error("All sources must be registered (" .. eventName .. ")")
  end

  table.insert(self.queue, {sourceName = self.sources[source], eventName = eventName, params = {...}, count = select("#", ...)})

  Auctionator.Debug.Message(
    "AuctionatorEventBus:Fire()",
    self.sources[source],
    eventName,
    ...
  )

  --Already processing an event
  if #self.queue > 1 then
    return self
  end

  local current
  while #self.queue > 0 do
    Auctionator.Debug.Message("queued events", #self.queue)

    current = self.queue[1]

    if self.registeredListeners[current.eventName] ~= nil then
      Auctionator.Debug.Message("ReceiveEvent", #self.registeredListeners[current.eventName], current.eventName)

      local allListeners = Auctionator.Utilities.Slice(
        self.registeredListeners[current.eventName],
        1,
        #self.registeredListeners[current.eventName]
      )
      for _, listener in ipairs(allListeners) do
        xpcall(function()
          listener:ReceiveEvent(current.eventName, unpack(current.params, 1, current.count))
        end, geterrorhandler())
      end
    end

    table.remove(self.queue, 1)
  end

  return self
end

Auctionator.EventBus = CreateAndInitFromMixin(AuctionatorEventBusMixin)
