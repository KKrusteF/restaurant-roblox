--[[
    ClientMain - Client entry point for Restaurant Tycoon
    Place in: StarterPlayer > StarterPlayerScripts > Client (LocalScript)
    
    Listens for server events and updates the HUD.
    Handles leaderstats sync as backup.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

-- Require shared config & modules
local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)
local MainHUD = require(script.Parent.MainHUD)
local InteractionHUD = require(script.Parent.InteractionHUD)

-- New modules (fail-safe)
local TutorialHUD, ShopHUD
do
    local ok, mod = pcall(require, script.Parent.TutorialHUD)
    if ok then TutorialHUD = mod else warn("[Client] TutorialHUD failed: " .. tostring(mod)) end
end
do
    local ok, mod = pcall(require, script.Parent.ShopHUD)
    if ok then ShopHUD = mod else warn("[Client] ShopHUD failed: " .. tostring(mod)) end
end

-- Wait for remotes
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

-- Initialize GUI
MainHUD.init()
InteractionHUD.init()
if TutorialHUD then pcall(TutorialHUD.init) end
if ShopHUD then pcall(ShopHUD.init) end

-- Connect shop button to ShopHUD toggle
if ShopHUD then
    MainHUD.connectShopButton(function()
        ShopHUD.toggle()
    end)
end

-- ============================================================
-- LEADERSTATS SYNC (guards against race condition)
-- ============================================================

local leaderstats = player:WaitForChild("leaderstats", 10)
if leaderstats then
    local moneyVal = leaderstats:WaitForChild("Money", 5)
    local rebirthsVal = leaderstats:WaitForChild("Rebirths", 5)
    if moneyVal then
        MainHUD.updateMoney(moneyVal.Value)
    end
    if rebirthsVal then
        MainHUD.updateRebirths(rebirthsVal.Value)
    end
end

-- ============================================================
-- SERVER EVENT HANDLERS
-- ============================================================

-- Initial data loaded
Remotes.PlayerDataLoaded.OnClientEvent:Connect(function(data)
    MainHUD.updateMoney(data.money)
    MainHUD.updateRebirths(data.rebirths)

    -- Start tutorial if player has no equipment
    if TutorialHUD then
        local hasEquipment = data.ownedEquipment and #data.ownedEquipment > 0
        TutorialHUD.start(hasEquipment)
    end
end)

-- Money updated (from income ticks)
Remotes.UpdateMoney.OnClientEvent:Connect(function(newMoney, incomeAmount)
    MainHUD.updateMoney(newMoney)
    if incomeAmount and incomeAmount > 0 then
        MainHUD.showIncomePop(incomeAmount)
    end
end)

-- Equipment purchased
Remotes.EquipmentPurchased.OnClientEvent:Connect(function(equipmentId, newMoney)
    MainHUD.updateMoney(newMoney)
    local equipData = TycoonConfig.EquipmentById[equipmentId]
    if equipData then
        MainHUD.showNotification(
            "Purchased " .. equipData.name .. "!",
            Color3.fromRGB(100, 255, 100)
        )
        -- Tutorial triggers
        if TutorialHUD then
            TutorialHUD.onEvent("equipment_bought")
            if TycoonConfig.TableEquipment[equipmentId] then
                TutorialHUD.onEvent("table_bought")
            end
        end
    end
end)

-- Rebirth complete
Remotes.RebirthComplete.OnClientEvent:Connect(function(level, multiplier)
    MainHUD.updateRebirths(level)
    MainHUD.showNotification(
        "REBIRTH " .. level .. "! Income: " .. multiplier .. "x",
        Color3.fromRGB(255, 215, 0)
    )
end)

-- General notification
Remotes.NotifyPlayer.OnClientEvent:Connect(function(message)
    MainHUD.showNotification(message, Color3.fromRGB(255, 255, 255))
end)

-- ============================================================
-- COOKING & CUSTOMER EVENT HANDLERS
-- ============================================================

-- Cooking started
Remotes.CookStarted.OnClientEvent:Connect(function(equipmentId, foodId, foodName, cookTime)
    InteractionHUD.showCookingBar(equipmentId, foodName, cookTime)
end)

-- Cooking complete
Remotes.CookComplete.OnClientEvent:Connect(function(equipmentId, foodId, foodName)
    InteractionHUD.cookComplete(equipmentId, foodName)
    if TutorialHUD then TutorialHUD.onEvent("food_cooked") end
end)

-- Food served to customer
Remotes.FoodServed.OnClientEvent:Connect(function(foodName, earnings)
    InteractionHUD.showServePopup(foodName, earnings)
end)

-- Customer arrived at table
Remotes.CustomerArrived.OnClientEvent:Connect(function(seatKey, foodId, foodName)
    InteractionHUD.addOrder(seatKey, foodId, foodName)
end)

-- Customer served successfully
Remotes.CustomerServed.OnClientEvent:Connect(function(seatKey)
    InteractionHUD.removeOrder(seatKey)
    if TutorialHUD then TutorialHUD.onEvent("customer_served") end
end)

-- Customer left unserved
Remotes.CustomerLeft.OnClientEvent:Connect(function(seatKey)
    InteractionHUD.removeOrder(seatKey)
    MainHUD.showNotification("A customer left unserved!", Color3.fromRGB(255, 100, 100))
end)

-- ============================================================
-- DAILY REWARD & CODES & STATS HANDLERS
-- ============================================================

-- Daily reward granted
Remotes.DailyRewardGranted.OnClientEvent:Connect(function(reward, streak)
    MainHUD.showDailyReward(reward, streak)
end)

-- Stats response
Remotes.StatsResponse.OnClientEvent:Connect(function(stats)
    MainHUD.showStats(stats)
end)

-- ============================================================
-- ACHIEVEMENT & NEW FEATURE HANDLERS
-- ============================================================

-- Plot claimed (tutorial trigger)
Remotes.PlotClaimed.OnClientEvent:Connect(function()
    if TutorialHUD then TutorialHUD.onEvent("plot_claimed") end
end)

-- Achievement unlocked
Remotes.AchievementUnlocked.OnClientEvent:Connect(function(achievement)
    MainHUD.showNotification(
        achievement.icon .. " Achievement: " .. achievement.name .. "!",
        Color3.fromRGB(255, 215, 0)
    )
    if achievement.reward > 0 then
        MainHUD.showNotification(
            "Reward: +$" .. achievement.reward,
            Color3.fromRGB(100, 255, 100)
        )
    end
end)

-- Rush hour started
Remotes.RushHourStarted.OnClientEvent:Connect(function(duration)
    MainHUD.showNotification(
        "🍽️ LUNCH RUSH! Double customers for " .. duration .. "s!",
        Color3.fromRGB(255, 100, 50)
    )
end)

-- Rush hour ended
Remotes.RushHourEnded.OnClientEvent:Connect(function()
    MainHUD.showNotification(
        "Lunch Rush ended. Great work!",
        Color3.fromRGB(200, 200, 200)
    )
end)

-- ============================================================
-- LEADERSTATS BACKUP SYNC
-- ============================================================

local ls = player:FindFirstChild("leaderstats")
if not ls then
    ls = player:WaitForChild("leaderstats", 10)
end
if ls then
    local money = ls:WaitForChild("Money", 5)
    if money then
        money.Changed:Connect(function(newValue)
            MainHUD.updateMoney(newValue)
        end)
    end

    local rebirths = ls:WaitForChild("Rebirths", 5)
    if rebirths then
        rebirths.Changed:Connect(function(newValue)
            MainHUD.updateRebirths(newValue)
        end)
    end
end

print("[Client] Restaurant Tycoon client initialized!")
