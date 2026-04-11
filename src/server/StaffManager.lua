--[[
    StaffManager - Hire staff to auto-cook on equipment
    Place in: ServerScriptService > Server (ModuleScript)
    
    Players can hire a staff member for specific equipment.
    Staff auto-cooks at reduced efficiency (70% sell price).
    Persisted in player data as hiredStaff = { "counter", "stove", ... }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)
local FoodMenu = require(Modules.FoodMenu)

local Remotes -- set in init()

local StaffManager = {}

-- State
local activeStaff = {}   -- [userId] = { [equipmentId] = staffCoroutine }
local STAFF_COOK_MULT = 0.7   -- Staff earns 70% of sell price
local STAFF_COOK_DELAY = 2    -- Extra seconds added to cook time for staff

-- Base cost to hire staff for equipment
local function getStaffCost(equipData)
    return math.floor(equipData.price * 1.5) + 5000
end

function StaffManager.init()
    Remotes = ReplicatedStorage:WaitForChild("Remotes")
end

function StaffManager.hireStaff(player, equipmentId)
    local userId = player.UserId
    if type(equipmentId) ~= "string" then return end

    local DataStoreHandler = require(script.Parent.DataStoreHandler)
    local data = DataStoreHandler.getData(player)
    if not data then return end

    -- Check equipment is owned
    local isOwned = false
    for _, id in ipairs(data.ownedEquipment) do
        if id == equipmentId then
            isOwned = true
            break
        end
    end
    if not isOwned then
        Remotes.NotifyPlayer:FireClient(player, "You don't own that equipment!")
        return
    end

    -- Check equipment can cook food
    local foods = FoodMenu.ByEquipment[equipmentId]
    if not foods or #foods == 0 then
        Remotes.NotifyPlayer:FireClient(player, "Can't hire staff for that equipment!")
        return
    end

    -- Check already hired
    data.hiredStaff = data.hiredStaff or {}
    for _, id in ipairs(data.hiredStaff) do
        if id == equipmentId then
            Remotes.NotifyPlayer:FireClient(player, "Staff already hired for this!")
            return
        end
    end

    -- Check cost
    local equipData = TycoonConfig.EquipmentById[equipmentId]
    if not equipData then return end
    local cost = getStaffCost(equipData)

    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then return end
    local moneyValue = leaderstats:FindFirstChild("Money")
    if not moneyValue or moneyValue.Value < cost then
        Remotes.NotifyPlayer:FireClient(player, "Need $" .. cost .. " to hire staff!")
        return
    end

    -- Deduct cost
    moneyValue.Value = moneyValue.Value - cost
    data.money = moneyValue.Value
    table.insert(data.hiredStaff, equipmentId)

    Remotes.UpdateMoney:FireClient(player, moneyValue.Value)
    Remotes.NotifyPlayer:FireClient(player,
        "👨‍🍳 Staff hired for " .. equipData.name .. "! Auto-cooking at 70% efficiency.")

    -- Start auto-cook loop for this equipment
    StaffManager.startStaffLoop(player, equipmentId)
end

function StaffManager.startStaffLoop(player, equipmentId)
    local userId = player.UserId
    if not activeStaff[userId] then
        activeStaff[userId] = {}
    end
    if activeStaff[userId][equipmentId] then return end -- Already running

    activeStaff[userId][equipmentId] = true

    task.spawn(function()
        local DataStoreHandler = require(script.Parent.DataStoreHandler)

        while activeStaff[userId] and activeStaff[userId][equipmentId] and player.Parent do
            local data = DataStoreHandler.getData(player)
            if not data then break end

            -- Pick a random food this equipment can make
            local foods = FoodMenu.ByEquipment[equipmentId]
            if not foods or #foods == 0 then break end
            local food = foods[math.random(1, #foods)]

            -- Wait cook time + staff delay
            task.wait(food.cookTime + STAFF_COOK_DELAY)

            -- Verify still active
            if not activeStaff[userId] or not activeStaff[userId][equipmentId] then break end
            if not player.Parent then break end

            data = DataStoreHandler.getData(player)
            if not data then break end

            -- Try to serve a customer first
            local CustomerManager = require(script.Parent.CustomerManager)
            local served, satisfactionMult = CustomerManager.tryServeCustomer(player, food.id)

            local multiplier = TycoonConfig.getRebirthMultiplier(data.rebirths)
            local earnings

            if served then
                satisfactionMult = satisfactionMult or 1.0
                earnings = math.floor(food.sellPrice * multiplier * satisfactionMult * STAFF_COOK_MULT)
            else
                -- No customer, small bonus
                earnings = math.floor(food.sellPrice * 0.2 * multiplier)
            end

            local leaderstats = player:FindFirstChild("leaderstats")
            if leaderstats then
                local moneyValue = leaderstats:FindFirstChild("Money")
                if moneyValue then
                    moneyValue.Value = moneyValue.Value + earnings
                    data.money = moneyValue.Value
                    data.totalEarned = (data.totalEarned or 0) + earnings
                    Remotes.UpdateMoney:FireClient(player, moneyValue.Value, earnings)
                end
            end

            -- Brief pause before next cook cycle
            task.wait(2)
        end
    end)
end

function StaffManager.startAllStaff(player)
    local DataStoreHandler = require(script.Parent.DataStoreHandler)
    local data = DataStoreHandler.getData(player)
    if not data or not data.hiredStaff then return end

    for _, equipmentId in ipairs(data.hiredStaff) do
        StaffManager.startStaffLoop(player, equipmentId)
    end
end

function StaffManager.onPlayerLeft(player)
    local userId = player.UserId
    activeStaff[userId] = nil
end

function StaffManager.onRebirth(player)
    local userId = player.UserId
    activeStaff[userId] = nil
    -- hiredStaff is cleared with data reset
end

function StaffManager.getStaffCost(equipmentId)
    local equipData = TycoonConfig.EquipmentById[equipmentId]
    if not equipData then return 0 end
    return getStaffCost(equipData)
end

return StaffManager
