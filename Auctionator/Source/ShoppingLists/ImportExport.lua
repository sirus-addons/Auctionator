function Auctionator.ShoppingLists.GetBatchExportString(listName)
  local list = Auctionator.ShoppingLists.GetListByName(listName)

  if #list.items == 0 then return listName end
  return listName .. "^" .. table.concat(list.items, "^")
end

local pendingImport

function Auctionator.ShoppingLists.CancelPendingImport()
  pendingImport = nil
end

local function ImportList(name, text, pattern)
  pendingImport = nil
  if type(name) ~= "string" or type(text) ~= "string" then return end
  name = strtrim(name)
  if name == "" then return end

  local items = {}
  for item in text:gmatch(pattern) do
    item = strtrim(item)
    if item ~= "" then table.insert(items, item) end
  end
  if #items == 0 then return end
  if not Auctionator.ShoppingLists.ListIndex(name) then Auctionator.ShoppingLists.Create(name) end
  local list = Auctionator.ShoppingLists.GetListByName(name)
  list.items = items
  list.isTemporary = false
  Auctionator.EventBus:RegisterSource(ImportList, "ImportList")
    :Fire(ImportList, Auctionator.ShoppingLists.Events.ListImported, list)
    :UnregisterSource(ImportList)
end

function Auctionator.ShoppingLists.BatchImportFromString(importString)
  for line in importString:gmatch("[^\r\n]+") do
    local name, items = strsplit("^", line, 2)
    Auctionator.ShoppingLists.OneImportFromString(name, items)
  end
end

function Auctionator.ShoppingLists.OneImportFromString(listName, importString)
  ImportList(listName, importString, "[^^\r\n]+")
end

function Auctionator.ShoppingLists.OldBatchImportFromString(importString)
  for block in importString:gmatch("[^*]+") do
    local name, items = strsplit("\n", strtrim(block), 2)
    Auctionator.ShoppingLists.OldOneImportFromString(name, items)
  end
end

function Auctionator.ShoppingLists.OldOneImportFromString(listName, importString)
  ImportList(listName, importString, "[^\r\n]+")
end

local TSMImportName = "TSM (" .. AUCTIONATOR_L_TEMPORARY_LOWER_CASE .. ")"

function Auctionator.ShoppingLists.TSMImportFromString(importString)
  pendingImport = nil
  local ids, names = {}, {}
  for part in importString:gmatch("[^,\r\n]+") do
    local item = strtrim(part)
    local id = tonumber(item:match("^i:(%d+)$") or item:match("^(%d+)$"))
    if id and id > 0 and id < 2147483648 and names[id] == nil then
      names[id] = false
      table.insert(ids, id)
    end
  end
  local left = #ids
  if left == 0 then return end
  pendingImport = ids

  local function Finish()
    if pendingImport ~= ids then return end
    pendingImport = nil
    local items = {}
    for _, id in ipairs(ids) do
      if names[id] then table.insert(items, names[id]) end
    end
    if #items == 0 then return end
    local list = Auctionator.ShoppingLists.CreateTemporary(TSMImportName)
    list.items = items
    local source = Auctionator.ShoppingLists.TSMImportFromString
    Auctionator.EventBus:RegisterSource(source, "TSMImportFromString")
      :Fire(source, Auctionator.ShoppingLists.Events.ListCreated, list)
      :UnregisterSource(source)
  end

  local function Resolve(id, name)
    if pendingImport ~= ids or names[id] ~= false or not name then return end
    names[id] = name
    left = left - 1
    if left == 0 then Finish() end
  end

  for _, id in ipairs(ids) do
    local name = GetItemInfo(id)
    if not name then name = C_Item.GetItemInfo(id, true, Resolve) end
    Resolve(id, name)
  end
  if left > 0 then C_Timer.After(10, Finish) end
end
