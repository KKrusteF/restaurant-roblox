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
local dirtyPlayers = {}    -- [userId] = true (data changed since last save)
local pendingSaves = {}    -- [userId] = thread (debounce timer for queued save)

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

local SAVE_DEBOUNCE = 7 -- seconds between queued saves per player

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

    -- Snapshot the data to avoid mutations during async write
    local snapshot = deepCopy(data)

    for attempt = 1, MAX_RETRIES do
        local success, result = pcall(function()
            DataStore:UpdateAsync(key, function()
                return snapshot
            end)
        end)

        if success then
            dirtyPlayers[userId] = nil
            print("[DataStore] Saved data for " .. player.Name)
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
-- DIRTY TRACKING & QUEUED SAVE
-- ============================================================

function DataStoreHandler.markDirty(player)
    if not player then return end
    local userId = player.UserId
    if dataLoaded[userId] then
        dirtyPlayers[userId] = true
    end
end

function DataStoreHandler.isDirty(player)
    return dirtyPlayers[player.UserId] == true
end

-- Debounced save: schedules a save after SAVE_DEBOUNCE seconds.
-- If called again before the timer fires, the timer resets.
function DataStoreHandler.queueSave(player)
    local userId = player.UserId
    if not dataLoaded[userId] then return end

    dirtyPlayers[userId] = true

    -- Cancel existing pending save timer
    if pendingSaves[userId] then
        task.cancel(pendingSaves[userId])
        pendingSaves[userId] = nil
    end

    pendingSaves[userId] = task.delay(SAVE_DEBOUNCE, function()
        pendingSaves[userId] = nil
        if player.Parent and dataLoaded[userId] then
            DataStoreHandler.saveData(player)
        end
    end)
end

-- Cancel any pending queued save (used before immediate save on leave)
function DataStoreHandler.cancelQueuedSave(player)
    local userId = player.UserId
    if pendingSaves[userId] then
        task.cancel(pendingSaves[userId])
        pendingSaves[userId] = nil
    end
end

-- Save all players and wait for completion (used in BindToClose)
function DataStoreHandler.saveAllPlayers(Players)
    local threads = {}
    for _, player in ipairs(Players:GetPlayers()) do
        DataStoreHandler.cancelQueuedSave(player)
        table.insert(threads, task.spawn(function()
            DataStoreHandler.saveData(player)
        end))
    end
    -- Wait up to 25 seconds for all saves (BindToClose has 30s limit)
    local start = os.clock()
    while os.clock() - start < 25 do
        local allDone = true
        for _, p in ipairs(Players:GetPlayers()) do
            if dirtyPlayers[p.UserId] then
                allDone = false
                break
            end
        end
        if allDone then break end
        task.wait(0.5)
    end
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
    DataStoreHandler.cancelQueuedSave(player)
    playerDataCache[userId] = nil
    dataLoaded[userId] = nil
    dirtyPlayers[userId] = nil
    pendingSaves[userId] = nil
end

return DataStoreHandler
