--[[
    AchievementManager - Milestone tracking and reward system
    Place in: ServerScriptService > Server (ModuleScript)
    
    Checks player data against defined milestones.
    Awards money bonus and sends notification to client on unlock.
    Persisted in player data as achievements = { "first_equipment", ... }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)

local Remotes -- set in init()

local AchievementManager = {}

-- Achievement definitions
local ACHIEVEMENTS = {
    {
        id = "first_equipment",
        name = "Getting Started",
        description = "Buy your first equipment",
        icon = "🏗️",
        reward = 500,
        check = function(data)
            return #data.ownedEquipment >= 1
        end,
    },
    {
        id = "five_equipment",
        name = "Growing Business",
        description = "Own 5 equipment pieces",
        icon = "🏪",
        reward = 2000,
        check = function(data)
            return #data.ownedEquipment >= 5
        end,
    },
    {
        id = "ten_equipment",
        name = "Restaurant Empire",
        description = "Own 10 equipment pieces",
        icon = "🏰",
        reward = 5000,
        check = function(data)
            return #data.ownedEquipment >= 10
        end,
    },
    {
        id = "all_equipment",
        name = "Tycoon Master",
        description = "Own all equipment",
        icon = "👑",
        reward = 25000,
        check = function(data)
            return TycoonConfig.isTycoonComplete(data.ownedEquipment)
        end,
    },
    {
        id = "first_customer",
        name = "First Customer",
        description = "Serve your first customer",
        icon = "🍽️",
        reward = 300,
        check = function(data)
            return (data.customersServed or 0) >= 1
        end,
    },
    {
        id = "ten_customers",
        name = "Popular Spot",
        description = "Serve 10 customers",
        icon = "⭐",
        reward = 1500,
        check = function(data)
            return (data.customersServed or 0) >= 10
        end,
    },
    {
        id = "fifty_customers",
        name = "Five-Star Chef",
        description = "Serve 50 customers",
        icon = "🌟",
        reward = 5000,
        check = function(data)
            return (data.customersServed or 0) >= 50
        end,
    },
    {
        id = "hundred_customers",
        name = "Legendary Chef",
        description = "Serve 100 customers",
        icon = "🏆",
        reward = 15000,
        check = function(data)
            return (data.customersServed or 0) >= 100
        end,
    },
    {
        id = "first_rebirth",
        name = "Born Again",
        description = "Complete your first rebirth",
        icon = "⭐",
        reward = 0,  -- Rebirth itself is the reward
        check = function(data)
            return (data.rebirths or 0) >= 1
        end,
    },
    {
        id = "three_rebirths",
        name = "Rebirth Master",
        description = "Reach rebirth level 3",
        icon = "🌠",
        reward = 0,
        check = function(data)
            return (data.rebirths or 0) >= 3
        end,
    },
    {
        id = "earn_10k",
        name = "Making Bank",
        description = "Earn $10,000 total",
        icon = "💰",
        reward = 1000,
        check = function(data)
            return (data.totalEarned or 0) >= 10000
        end,
    },
    {
        id = "earn_100k",
        name = "Rich Chef",
        description = "Earn $100,000 total",
        icon = "💎",
        reward = 5000,
        check = function(data)
            return (data.totalEarned or 0) >= 100000
        end,
    },
    {
        id = "earn_1m",
        name = "Millionaire",
        description = "Earn $1,000,000 total",
        icon = "🤑",
        reward = 25000,
        check = function(data)
            return (data.totalEarned or 0) >= 1000000
        end,
    },
    {
        id = "login_7",
        name = "Dedicated Chef",
        description = "7-day login streak",
        icon = "🔥",
        reward = 10000,
        check = function(data)
            return (data.loginStreak or 0) >= 7
        end,
    },
    {
        id = "hire_staff",
        name = "Delegation Master",
        description = "Hire your first staff member",
        icon = "👨‍🍳",
        reward = 2000,
        check = function(data)
            return data.hiredStaff and #data.hiredStaff >= 1
        end,
    },
}

function AchievementManager.init()
    Remotes = ReplicatedStorage:WaitForChild("Remotes")
end

-- Check all achievements for a player, award any newly completed ones
function AchievementManager.checkAll(player)
    local DataStoreHandler = require(script.Parent.DataStoreHandler)
    local data = DataStoreHandler.getData(player)
    if not data then return end

    data.achievements = data.achievements or {}

    local unlockedSet = {}
    for _, id in ipairs(data.achievements) do
        unlockedSet[id] = true
    end

    for _, achievement in ipairs(ACHIEVEMENTS) do
        if not unlockedSet[achievement.id] then
            local success, result = pcall(achievement.check, data)
            if success and result then
                -- Achievement unlocked!
                table.insert(data.achievements, achievement.id)
                DataStoreHandler.markDirty(player)

                -- Award money
                if achievement.reward > 0 then
                    data.money = data.money + achievement.reward
                    local leaderstats = player:FindFirstChild("leaderstats")
                    if leaderstats then
                        local moneyVal = leaderstats:FindFirstChild("Money")
                        if moneyVal then
                            moneyVal.Value = data.money
                        end
                    end
                    Remotes.UpdateMoney:FireClient(player, data.money, achievement.reward)
                end

                -- Notify client
                Remotes.AchievementUnlocked:FireClient(player, {
                    name = achievement.name,
                    description = achievement.description,
                    icon = achievement.icon,
                    reward = achievement.reward,
                })
            end
        end
    end
end

-- Get list of all achievements with unlock status for a player
function AchievementManager.getAchievementList(player)
    local DataStoreHandler = require(script.Parent.DataStoreHandler)
    local data = DataStoreHandler.getData(player)
    if not data then return {} end

    data.achievements = data.achievements or {}
    local unlockedSet = {}
    for _, id in ipairs(data.achievements) do
        unlockedSet[id] = true
    end

    local list = {}
    for _, achievement in ipairs(ACHIEVEMENTS) do
        table.insert(list, {
            id = achievement.id,
            name = achievement.name,
            description = achievement.description,
            icon = achievement.icon,
            reward = achievement.reward,
            unlocked = unlockedSet[achievement.id] or false,
        })
    end
    return list
end

return AchievementManager
