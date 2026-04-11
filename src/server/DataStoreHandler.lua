--[[
    DataStoreHandler - Player data persistence
    Place in: ServerScriptService > Server (ModuleScript)
    
    Handles save/load with retry logic, data migration,
    and leaderstats creation.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local DataTemplate = require(Modules:WaitForChild("DataTemplate"))

local DATA_STORE_KEY = "RestaurantTycoon_v1"
local MAX_RETRIES = 3

local DataStore
do
    local ok, store = pcall(function()
        return DataStoreService:GetDataStore(DATA_STORE_KEY)
    end)
    if ok then
        DataStore = store
    else
        warn("[DataStore] Failed to get DataStore (API access may be disabled): " .. tostring(store))
    end
end

local DataStoreHandler = {}

-- In-memory cache
local playerDataCache = {} -- [userId] = data
local dataLoaded = {}      -- [userId] = true

-- ============================================================
-- HELPERS
-- ============================================================

local function deepCopy(original)
    local copy = {}
    for key, value in pairs(original) do
        if type(value) == "table" then
            copy[key] = deepCopy(value)
        else
            copy[key] = value
        end
    end
    return copy
end

-- ============================================================
-- LOAD
-- ============================================================

function DataStoreHandler.loadData(player)
    local userId = player.UserId
    local key = "Player_" .. userId
    local data

    if DataStore then
        for attempt = 1, MAX_RETRIES do
            local success, result = pcall(function()
                return DataStore:GetAsync(key)
            end)

            if success then
                data = result
                break
            else
                warn("[DataStore] Load attempt " .. attempt .. " failed for " .. player.Name .. ": " .. tostring(result))
                if attempt < MAX_RETRIES then
                    task.wait(2)
                end
            end

            if attempt == MAX_RETRIES then
                warn("[DataStore] All retries failed for " .. player.Name .. ". Using default data.")
            end
        end
    else
        warn("[DataStore] DataStore unavailable (Studio?). Using default data for " .. player.Name)
    end

    -- New player: use template defaults
    if not data then
        data = deepCopy(DataTemplate)
    else
        -- Data migration: fill in any fields added in newer versions
        for field, defaultValue in pairs(DataTemplate) do
            if data[field] == nil then
                if type(defaultValue) == "table" then
                    data[field] = deepCopy(defaultValue)
                else
                    data[field] = defaultValue
                end
            end
        end
        data.dataVersion = DataTemplate.dataVersion
    end

    -- Cache
    playerDataCache[userId] = data
    dataLoaded[userId] = true

    -- Create leaderstats
    local leaderstats = Instance.new("Folder")
    leaderstats.Name = "leaderstats"
    leaderstats.Parent = player

    local moneyValue = Instance.new("IntValue")
    moneyValue.Name = "Money"
    moneyValue.Value = data.money
    moneyValue.Parent = leaderstats

    local rebirthsValue = Instance.new("IntValue")
    rebirthsValue.Name = "Rebirths"
    rebirthsValue.Value = data.rebirths
    rebirthsValue.Parent = leaderstats

    print("[DataStore] Loaded data for " .. player.Name .. " ($" .. data.money .. ", Rebirths: " .. data.rebirths .. ")")
    return data
end

-- ============================================================
-- SAVE
-- ============================================================

function DataStoreHandler.saveData(player)
    local userId = player.UserId
    if not dataLoaded[userId] then return false end

    local data = playerDataCache[userId]
    if not data then return false end

    -- Sync leaderstats -> data cache
    local leaderstats = player:FindFirstChild("leaderstats")
    if leaderstats then
        local m = leaderstats:FindFirstChild("Money")
        if m then data.money = m.Value end
        local r = leaderstats:FindFirstChild("Rebirths")
        if r then data.rebirths = r.Value end
    end

    local key = "Player_" .. userId

    if not DataStore then return false end

    for attempt = 1, MAX_RETRIES do
        local success, result = pcall(function()
            DataStore:SetAsync(key, data)
        end)

        if success then
            return true
        else
            warn("[DataStore] Save attempt " .. attempt .. " failed for " .. player.Name .. ": " .. tostring(result))
            if attempt < MAX_RETRIES then
                task.wait(2)
            end
        end
    end

    return false
end

-- ============================================================
-- ACCESSORS
-- ============================================================

function DataStoreHandler.getData(player)
    return playerDataCache[player.UserId]
end

function DataStoreHandler.isLoaded(player)
    return dataLoaded[player.UserId] == true
end

function DataStoreHandler.cleanup(player)
    local userId = player.UserId
    playerDataCache[userId] = nil
    dataLoaded[userId] = nil
end

return DataStoreHandler
