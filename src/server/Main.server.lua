--[[
    Main Server Script - Entry point for Restaurant Tycoon
    Place in: ServerScriptService > Server (Script)
    
    Initializes all systems, connects player events,
    handles auto-save and server shutdown.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ============================================================
-- CREATE REMOTE EVENTS
-- ============================================================

local Remotes = Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = ReplicatedStorage

local remoteEventNames = {
    "PurchaseEquipment",    -- Client -> Server (future shop GUI)
    "RequestRebirth",       -- Client -> Server
    "CycleCookFood",        -- Client -> Server (cycle food selection)
    "RedeemCode",           -- Client -> Server
    "RequestStats",         -- Client -> Server
    "HireStaff",            -- Client -> Server
    "RequestAchievements",  -- Client -> Server
    "RequestLeaderboard",   -- Client -> Server
    "UpdateMoney",          -- Server -> Client
    "EquipmentPurchased",   -- Server -> Client
    "RebirthComplete",      -- Server -> Client
    "NotifyPlayer",         -- Server -> Client
    "PlayerDataLoaded",     -- Server -> Client
    "CookStarted",          -- Server -> Client
    "CookComplete",         -- Server -> Client
    "FoodServed",           -- Server -> Client
    "CustomerArrived",      -- Server -> Client
    "CustomerServed",       -- Server -> Client
    "CustomerLeft",         -- Server -> Client
    "DailyRewardGranted",   -- Server -> Client
    "StatsResponse",        -- Server -> Client
    "AchievementUnlocked",  -- Server -> Client
    "AchievementsResponse", -- Server -> Client
    "LeaderboardData",      -- Server -> Client
    "RushHourStarted",      -- Server -> Client
    "RushHourEnded",        -- Server -> Client
    "PlotClaimed",          -- Server -> Client
}

for _, name in ipairs(remoteEventNames) do
    local remote = Instance.new("RemoteEvent")
    remote.Name = name
    remote.Parent = Remotes
end

-- ============================================================
-- REQUIRE MODULES
-- ============================================================

local DataStoreHandler = require(script.Parent.DataStoreHandler)
local TycoonManager = require(script.Parent.TycoonManager)
local IncomeGenerator = require(script.Parent.IncomeGenerator)
local CustomerManager = require(script.Parent.CustomerManager)

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)

-- New modules (fail-safe: wrapped in pcall so they can't crash core game)
local StaffManager, AchievementManager, LeaderboardManager

do
    local ok, mod = pcall(require, script.Parent.StaffManager)
    if ok then StaffManager = mod else warn("[Server] StaffManager failed to load: " .. tostring(mod)) end
end
do
    local ok, mod = pcall(require, script.Parent.AchievementManager)
    if ok then AchievementManager = mod else warn("[Server] AchievementManager failed to load: " .. tostring(mod)) end
end
do
    local ok, mod = pcall(require, script.Parent.LeaderboardManager)
    if ok then LeaderboardManager = mod else warn("[Server] LeaderboardManager failed to load: " .. tostring(mod)) end
end

-- ============================================================
-- INITIALIZE SYSTEMS
-- ============================================================

CustomerManager.init()
TycoonManager.init(CustomerManager)
IncomeGenerator.init()

if StaffManager then
    local ok, err = pcall(StaffManager.init)
    if not ok then warn("[Server] StaffManager.init failed: " .. tostring(err)); StaffManager = nil end
end
if AchievementManager then
    local ok, err = pcall(AchievementManager.init)
    if not ok then warn("[Server] AchievementManager.init failed: " .. tostring(err)); AchievementManager = nil end
end
if LeaderboardManager then
    local ok, err = pcall(LeaderboardManager.init)
    if not ok then warn("[Server] LeaderboardManager.init failed: " .. tostring(err)); LeaderboardManager = nil end
end

print("[Server] Core systems initialized. Staff=" .. tostring(StaffManager ~= nil) .. " Achievements=" .. tostring(AchievementManager ~= nil) .. " Leaderboard=" .. tostring(LeaderboardManager ~= nil))

-- ============================================================
-- RATE LIMITING
-- ============================================================

local lastAction = {}

local function isRateLimited(player, action, cooldown)
    local key = tostring(player.UserId) .. "_" .. action
    local now = tick()
    if lastAction[key] and now - lastAction[key] < cooldown then
        return true
    end
    lastAction[key] = now
    return false
end

-- ============================================================
-- PLAYER CONNECTIONS
-- ============================================================

local function onPlayerAdded(player)
    local data = DataStoreHandler.loadData(player)
    if not data then return end -- Player kicked due to load failure

    -- Start income generation (will produce income once plot is claimed)
    IncomeGenerator.startForPlayer(player)

    -- Daily reward check
    local now = os.time()
    local ONE_DAY = 86400
    local timeSinceLogin = now - (data.lastLogin or 0)

    if timeSinceLogin >= ONE_DAY then
        -- Check if streak continues (within 48h) or resets
        if timeSinceLogin < ONE_DAY * 2 and data.lastLogin > 0 then
            data.loginStreak = (data.loginStreak or 0) + 1
        else
            data.loginStreak = 1
        end

        local reward = TycoonConfig.getDailyReward(data.loginStreak)
        data.lastLogin = now
        data.money = data.money + reward

        -- Update leaderstats
        local leaderstats = player:FindFirstChild("leaderstats")
        if leaderstats then
            local moneyVal = leaderstats:FindFirstChild("Money")
            if moneyVal then
                moneyVal.Value = data.money
            end
        end

        -- Notify client (small delay so client is ready)
        task.delay(2, function()
            if player.Parent then
                Remotes.DailyRewardGranted:FireClient(player, reward, data.loginStreak)
                Remotes.UpdateMoney:FireClient(player, data.money)
            end
        end)
    end

    -- Notify client that data is ready
    Remotes.PlayerDataLoaded:FireClient(player, {
        money = data.money,
        rebirths = data.rebirths,
        ownedEquipment = data.ownedEquipment,
    })

    -- Start staff auto-cook loops for previously hired staff
    if StaffManager then
        pcall(StaffManager.startAllStaff, player)
    end

    -- Check achievements on join
    if AchievementManager then
        task.delay(3, function()
            if player.Parent then
                pcall(AchievementManager.checkAll, player)
            end
        end)
    end

    print("[Server] Player " .. player.Name .. " fully loaded. Money: $" .. data.money)
end

local function onPlayerRemoving(player)
    IncomeGenerator.stopForPlayer(player)
    if StaffManager then pcall(StaffManager.onPlayerLeft, player) end
    TycoonManager.onPlayerLeft(player) -- This also notifies CustomerManager
    DataStoreHandler.cancelQueuedSave(player) -- Cancel pending debounced save
    DataStoreHandler.saveData(player)          -- Immediate final save
    DataStoreHandler.cleanup(player)

    -- Clear rate limit entries
    local toRemove = {}
    for key in pairs(lastAction) do
        if string.find(key, tostring(player.UserId), 1, true) then
            table.insert(toRemove, key)
        end
    end
    for _, key in ipairs(toRemove) do
        lastAction[key] = nil
    end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Handle players who joined before this script ran
for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(onPlayerAdded, player)
end

-- ============================================================
-- REMOTE EVENT HANDLERS
-- ============================================================

-- Future: shop GUI purchases (currently purchases go through ProximityPrompt)
Remotes.PurchaseEquipment.OnServerEvent:Connect(function(player, equipmentId)
    if type(equipmentId) ~= "string" then return end
    if #equipmentId > 50 then return end
    if isRateLimited(player, "purchase", 0.5) then return end
    TycoonManager.handlePurchase(player, equipmentId)
    DataStoreHandler.queueSave(player)
    -- Check achievements after purchase
    if AchievementManager then
        task.delay(0.5, function()
            if player.Parent then
                pcall(AchievementManager.checkAll, player)
            end
        end)
    end
end)

Remotes.RequestRebirth.OnServerEvent:Connect(function(player)
    if isRateLimited(player, "rebirth", 2) then return end
    TycoonManager.handleRebirth(player)
    if StaffManager then pcall(StaffManager.onRebirth, player) end
    DataStoreHandler.queueSave(player)
    -- Check achievements after rebirth
    if AchievementManager then
        task.delay(0.5, function()
            if player.Parent then
                pcall(AchievementManager.checkAll, player)
            end
        end)
    end
end)

Remotes.CycleCookFood.OnServerEvent:Connect(function(player, equipmentId)
    if type(equipmentId) ~= "string" then return end
    if #equipmentId > 50 then return end
    if isRateLimited(player, "cycle_cook", 0.3) then return end
    TycoonManager.handleCycleCook(player, equipmentId)
end)

-- Promo code redemption
Remotes.RedeemCode.OnServerEvent:Connect(function(player, code)
    if type(code) ~= "string" then return end
    if #code > 30 then return end
    if isRateLimited(player, "redeem_code", 1) then return end

    local data = DataStoreHandler.getData(player)
    if not data then return end

    local upperCode = string.upper(code)
    local codeData = TycoonConfig.PromoCodes[upperCode]
    if not codeData then
        Remotes.NotifyPlayer:FireClient(player, "Invalid code!")
        return
    end

    -- Check if already redeemed
    for _, redeemed in ipairs(data.redeemedCodes) do
        if redeemed == upperCode then
            Remotes.NotifyPlayer:FireClient(player, "Code already redeemed!")
            return
        end
    end

    -- Redeem
    table.insert(data.redeemedCodes, upperCode)
    data.money = data.money + codeData.reward

    local leaderstats = player:FindFirstChild("leaderstats")
    if leaderstats then
        local moneyVal = leaderstats:FindFirstChild("Money")
        if moneyVal then
            moneyVal.Value = data.money
        end
    end

    Remotes.UpdateMoney:FireClient(player, data.money, codeData.reward)
    Remotes.NotifyPlayer:FireClient(player, codeData.description .. " +$" .. codeData.reward)
    DataStoreHandler.queueSave(player)
end)

-- Stats request
Remotes.RequestStats.OnServerEvent:Connect(function(player)
    if isRateLimited(player, "stats", 1) then return end

    local data = DataStoreHandler.getData(player)
    if not data then return end

    Remotes.StatsResponse:FireClient(player, {
        totalEarned = data.totalEarned or 0,
        customersServed = data.customersServed or 0,
        equipmentOwned = #(data.ownedEquipment or {}),
        equipmentTotal = #TycoonConfig.Equipment,
        rebirths = data.rebirths or 0,
        loginStreak = data.loginStreak or 0,
    })
end)

-- Hire staff
Remotes.HireStaff.OnServerEvent:Connect(function(player, equipmentId)
    if not StaffManager then return end
    if type(equipmentId) ~= "string" then return end
    if #equipmentId > 50 then return end
    if isRateLimited(player, "hire_staff", 1) then return end
    StaffManager.hireStaff(player, equipmentId)
    DataStoreHandler.queueSave(player)
    if AchievementManager then
        task.delay(0.5, function()
            if player.Parent then
                pcall(AchievementManager.checkAll, player)
            end
        end)
    end
end)

-- Request achievements list
Remotes.RequestAchievements.OnServerEvent:Connect(function(player)
    if not AchievementManager then return end
    if isRateLimited(player, "achievements", 1) then return end
    local list = AchievementManager.getAchievementList(player)
    Remotes.AchievementsResponse:FireClient(player, list)
end)

-- Request leaderboard data
Remotes.RequestLeaderboard.OnServerEvent:Connect(function(player)
    if not LeaderboardManager then return end
    if isRateLimited(player, "leaderboard", 2) then return end
    LeaderboardManager.getTopPlayers(player)
end)

-- ============================================================
-- AUTO-SAVE LOOP
-- ============================================================

task.spawn(function()
    while true do
        task.wait(60)
        for _, player in ipairs(Players:GetPlayers()) do
            task.spawn(function()
                -- Only save players with changed data
                if DataStoreHandler.isDirty(player) then
                    DataStoreHandler.cancelQueuedSave(player)
                    DataStoreHandler.saveData(player)
                end
                if AchievementManager then
                    pcall(AchievementManager.checkAll, player)
                end
            end)
        end
    end
end)

-- ============================================================
-- SHUTDOWN SAVE
-- ============================================================

game:BindToClose(function()
    DataStoreHandler.saveAllPlayers(Players)
end)

print("[RestaurantTycoon] Server initialized!")
