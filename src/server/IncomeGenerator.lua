--[[
    IncomeGenerator - Server-side income calculation
    Place in: ServerScriptService > Server (ModuleScript)
    
    Every INCOME_TICK seconds, calculates total income from
    owned equipment, applies rebirth multiplier, and adds
    to the player's balance.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)
local DataStoreHandler = require(script.Parent.DataStoreHandler)

local Remotes -- set in init()

local IncomeGenerator = {}

local activeLoops = {} -- [userId] = true

function IncomeGenerator.init()
    Remotes = ReplicatedStorage:WaitForChild("Remotes")
end

function IncomeGenerator.calculateIncome(player)
    local data = DataStoreHandler.getData(player)
    if not data then return 0 end

    local totalIncome = 0
    for _, equipId in ipairs(data.ownedEquipment) do
        local equipData = TycoonConfig.EquipmentById[equipId]
        if equipData then
            totalIncome = totalIncome + equipData.income
        end
    end

    -- Apply rebirth multiplier
    local multiplier = TycoonConfig.getRebirthMultiplier(data.rebirths)
    totalIncome = math.floor(totalIncome * multiplier)

    return totalIncome
end

function IncomeGenerator.startForPlayer(player)
    local userId = player.UserId
    activeLoops[userId] = true

    task.spawn(function()
        while activeLoops[userId] and player.Parent do
            task.wait(TycoonConfig.INCOME_TICK)

            if not activeLoops[userId] then break end

            local income = IncomeGenerator.calculateIncome(player)
            if income <= 0 then continue end

            local leaderstats = player:FindFirstChild("leaderstats")
            if not leaderstats then continue end

            local moneyValue = leaderstats:FindFirstChild("Money")
            if not moneyValue then continue end

            moneyValue.Value = moneyValue.Value + income

            -- Sync to data cache
            local data = DataStoreHandler.getData(player)
            if data then
                data.money = moneyValue.Value
                data.totalEarned = (data.totalEarned or 0) + income
                DataStoreHandler.markDirty(player)
            end

            -- Notify client for visual feedback
            Remotes.UpdateMoney:FireClient(player, moneyValue.Value, income)
        end
    end)
end

function IncomeGenerator.stopForPlayer(player)
    activeLoops[player.UserId] = nil
end

return IncomeGenerator
