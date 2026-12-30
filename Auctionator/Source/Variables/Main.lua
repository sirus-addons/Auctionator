local VERSION_8_3 = 6
local POSTING_HISTORY_DB_VERSION = 1
local VENDOR_PRICE_CACHE_DB_VERSION = 2
local SHOPPING_LISTS_VERSION = 1

function Auctionator.Variables.Initialize()
  Auctionator.Variables.InitializeSavedState()

  Auctionator.Config.Initialize()

  Auctionator.State.CurrentVersion = GetAddOnMetadata("Auctionator", "Version")
  AUCTIONATOR_STATE_CURRENT_VERSION = Auctionator.State.CurrentVersion

  Auctionator.Variables.InitializeDatabase()
  Auctionator.Variables.InitializeShoppingLists()
  Auctionator.Variables.InitializePostingHistory()
  Auctionator.Variables.InitializeVendorPriceCache()

  Auctionator.State.Loaded = true
end

function Auctionator.Variables.InitializeSavedState()
  if type(AUCTIONATOR_SAVEDVARS) ~= "table" then
    AUCTIONATOR_SAVEDVARS = {}
  end
  Auctionator.SavedState = AUCTIONATOR_SAVEDVARS
end

-- All "realms" that are connected together use the same AH database, this
-- determines which database is in use.
local function NormalizeRealmName(realm)
  return (string.gsub(realm, "^Proxy%a* ", ""))
end

function Auctionator.Variables.GetConnectedRealmRoot()
  local currentRealm = NormalizeRealmName(GetRealmName())
  local connections = {} -- TODO: GetAutoCompleteRealms()

  -- We sort so that we always get the same first realm to use for the database
  table.sort(connections)

  if connections[1] ~= nil then
    -- Case where we are on a connected realm
    return connections[1]
  else
    -- We are not on a connected realm
    return currentRealm
  end
end

-- Attempt to import from other connected realms (this may happen if another
-- realm was connected or the databases are not currently shared)
--
-- Assumes rootRealm has no active database
local function ImportFromConnectedRealm(rootRealm)
  local connections = {}
  for realm in pairs(AUCTIONATOR_PRICE_DATABASE) do
    if type(realm) == "string" and realm ~= "__dbversion" and type(AUCTIONATOR_PRICE_DATABASE[realm]) == "table" and NormalizeRealmName(realm) == rootRealm then
      table.insert(connections, realm)
    end
  end
  table.sort(connections)

  if #connections == 0 then
    return false
  end

  for _, altRealm in ipairs(connections) do

    if AUCTIONATOR_PRICE_DATABASE[altRealm] ~= nil then

      AUCTIONATOR_PRICE_DATABASE[rootRealm] = AUCTIONATOR_PRICE_DATABASE[altRealm]
      -- Remove old database (no longer needed)
      AUCTIONATOR_PRICE_DATABASE[altRealm] = nil
      return true
    end
  end

  return false
end

local function GetDatabase(data, version, name)
  if type(data) == "table" and data.__dbversion == version then
    return data
  end
  if data ~= nil then
    local saved = Auctionator.SavedState
    saved.previousDatabases = saved.previousDatabases or {}
    local previous = saved.previousDatabases[name] or {}
    table.insert(previous, data)
    saved.previousDatabases[name] = previous
  end
  return {__dbversion = version}
end

function Auctionator.Variables.InitializeDatabase()
  Auctionator.Debug.Message("Auctionator.Database.Initialize()")
  AUCTIONATOR_PRICE_DATABASE = GetDatabase(AUCTIONATOR_PRICE_DATABASE, VERSION_8_3, "prices")

  local realm = Auctionator.Variables.GetConnectedRealmRoot()

  -- Check for current realm and initialize if not present
  if type(AUCTIONATOR_PRICE_DATABASE[realm]) ~= "table" then
    if not ImportFromConnectedRealm(realm) then
      AUCTIONATOR_PRICE_DATABASE[realm] = {}
    end
  end

  Auctionator.Database = CreateAndInitFromMixin(Auctionator.DatabaseMixin, AUCTIONATOR_PRICE_DATABASE[realm])
  Auctionator.Database:Prune()
end

function Auctionator.Variables.InitializePostingHistory()
  Auctionator.Debug.Message("Auctionator.Variables.InitializePostingHistory()")

  AUCTIONATOR_POSTING_HISTORY = GetDatabase(AUCTIONATOR_POSTING_HISTORY, POSTING_HISTORY_DB_VERSION, "posting")

  Auctionator.PostingHistory = CreateAndInitFromMixin(Auctionator.PostingHistoryMixin, AUCTIONATOR_POSTING_HISTORY)
end

local function ModernizeShopingLists()
  if not Auctionator.SavedState.ShoppingListsVersion then
    for _, list in ipairs(AUCTIONATOR_SHOPPING_LISTS) do
      if type(list) == "table" and type(list.items) == "table" then
        for index, item in ipairs(list.items) do
          if type(item) == "string" then
            local s, e = string.find(strlower(item), "изначальная тьма", 1, true)
            if s and e then
              list.items[index] = strconcat(string.sub(item, 1, s - 1), "Изначальная тень", string.sub(item, e + 1))
            end
          end
        end
      end
    end
  end
  Auctionator.SavedState.ShoppingListsVersion = SHOPPING_LISTS_VERSION
end

function Auctionator.Variables.InitializeShoppingLists()
  if type(AUCTIONATOR_SHOPPING_LISTS) ~= "table" then
    AUCTIONATOR_SHOPPING_LISTS = {}
  else
    if Auctionator.SavedState.ShoppingListsVersion == nil or
     Auctionator.SavedState.ShoppingListsVersion ~= SHOPPING_LISTS_VERSION then
      ModernizeShopingLists()
    end
  end

  for index, list in ipairs(AUCTIONATOR_SHOPPING_LISTS) do
    if type(list) == "table" then
      if type(list.name) ~= "string" then list.name = tostring(index) end
      if type(list.items) ~= "table" then list.items = {} end
    end
  end
  Auctionator.ShoppingLists.Lists = AUCTIONATOR_SHOPPING_LISTS
  Auctionator.ShoppingLists.Prune()
  Auctionator.ShoppingLists.Sort()
  AUCTIONATOR_SHOPPING_LISTS = Auctionator.ShoppingLists.Lists
end

function Auctionator.Variables.InitializeVendorPriceCache()
  Auctionator.Debug.Message("Auctionator.Variables.InitializeVendorPriceCache()")

  AUCTIONATOR_VENDOR_PRICE_CACHE = GetDatabase(AUCTIONATOR_VENDOR_PRICE_CACHE, VENDOR_PRICE_CACHE_DB_VERSION, "vendors")
end
