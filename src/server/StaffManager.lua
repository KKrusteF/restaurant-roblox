--[[
    StaffManager - Hire staff to auto-cook on equipment
    Place in: ServerScriptService > Server (ModuleScript)
    
    Players can hire a staff member for specific equipment.
    Staff auto-cooks at reduced efficiency (70% sell price).
    Persisted in player data as hiredStaff = { "counter", "stove", ... }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)
local FoodMenu = require(Modules.FoodMenu)

local Remotes -- set in init()

local StaffManager = {}

-- State
local activeStaff = {}   -- [userId] = { [equipmentId] = staffCoroutine }
local staffModels = {}    -- [userId] = { [equipmentId] = Model }
local STAFF_COOK_MULT = 0.7   -- Staff earns 70% of sell price
local STAFF_COOK_DELAY = 2    -- Extra seconds added to cook time for staff

-- Base cost to hire staff for equipment
local function getStaffCost(equipData)
    return math.floor(equipData.price * 1.5) + 5000
end

-- Create a visual chef NPC near the equipment
local function createStaffModel(plot, equipmentId)
    local equipment = plot:FindFirstChild("Equipment")
    if not equipment then return nil end
    local equipModel = equipment:FindFirstChild(equipmentId)
    if not equipModel or not equipModel.PrimaryPart then return nil end

    local pos = equipModel.PrimaryPart.Position + Vector3.new(-2.5, 0, 0)

    local model = Instance.new("Model")
    model.Name = "Staff_" .. equipmentId

    local skinColor = Color3.fromRGB(225, 190, 150)
    local whiteColor = Color3.fromRGB(240, 240, 240)

    -- Torso (white chef coat)
    local torso = Instance.new("Part")
    torso.Name = "Torso"
    torso.Size = Vector3.new(2, 2, 1)
    torso.Position = pos + Vector3.new(0, 3, 0)
    torso.Anchored = true
    torso.CanCollide = false
    torso.Material = Enum.Material.SmoothPlastic
    torso.Color = whiteColor
    torso.Parent = model

    -- Head
    local head = Instance.new("Part")
    head.Name = "Head"
    head.Size = Vector3.new(1.2, 1.2, 1.2)
    head.Position = pos + Vector3.new(0, 4.6, 0)
    head.Anchored = true
    head.CanCollide = false
    head.Material = Enum.Material.SmoothPlastic
    head.Color = skinColor
    head.Parent = model

    local headMesh = Instance.new("SpecialMesh")
    headMesh.MeshType = Enum.MeshType.Head
    headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
    headMesh.Parent = head

    -- Face
    local face = Instance.new("Decal")
    face.Name = "face"
    face.Face = Enum.NormalId.Front
    face.Texture = "rbxassetid://144080495"
    face.Parent = head

    -- Chef hat (white tall cylinder on head)
    local hat = Instance.new("Part")
    hat.Name = "ChefHat"
    hat.Size = Vector3.new(1.4, 1.5, 1.4)
    hat.Position = pos + Vector3.new(0, 5.9, 0)
    hat.Anchored = true
    hat.CanCollide = false
    hat.Material = Enum.Material.SmoothPlastic
    hat.Color = whiteColor
    hat.Parent = model

    -- Hat brim
    local brim = Instance.new("Part")
    brim.Name = "HatBrim"
    brim.Size = Vector3.new(1.8, 0.2, 1.8)
    brim.Position = pos + Vector3.new(0, 5.2, 0)
    brim.Anchored = true
    brim.CanCollide = false
    brim.Material = Enum.Material.SmoothPlastic
    brim.Color = whiteColor
    brim.Parent = model

    -- Apron (thin white part in front of torso)
    local apron = Instance.new("Part")
    apron.Name = "Apron"
    apron.Size = Vector3.new(1.6, 2.5, 0.15)
    apron.Position = pos + Vector3.new(0, 2.5, -0.6)
    apron.Anchored = true
    apron.CanCollide = false
    apron.Material = Enum.Material.SmoothPlastic
    apron.Color = whiteColor
    apron.Parent = model

    -- Arms (skin color)
    for _, xOff in ipairs({-1.3, 1.3}) do
        local arm = Instance.new("Part")
        arm.Name = "Arm"
        arm.Size = Vector3.new(0.8, 1.8, 0.8)
        arm.Position = pos + Vector3.new(xOff, 3, 0)
        arm.Anchored = true
        arm.CanCollide = false
        arm.Material = Enum.Material.SmoothPlastic
        arm.Color = skinColor
        arm.Parent = model
    end

    -- Legs (dark pants)
    for _, xOff in ipairs({-0.5, 0.5}) do
        local leg = Instance.new("Part")
        leg.Name = "Leg"
        leg.Size = Vector3.new(0.9, 2, 0.9)
        leg.Position = pos + Vector3.new(xOff, 1, 0)
        leg.Anchored = true
        leg.CanCollide = false
        leg.Material = Enum.Material.SmoothPlastic
        leg.Color = Color3.fromRGB(40, 40, 50)
        leg.Parent = model
    end

    -- Name tag above head
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.new(0, 100, 0, 30)
    billboard.StudsOffset = Vector3.new(0, 4, 0)
    billboard.AlwaysOnTop = false
    billboard.Parent = head

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(1, 0, 1, 0)
    nameLabel.BackgroundTransparency = 1
    nameLabel.TextColor3 = Color3.new(1, 1, 1)
    nameLabel.TextStrokeTransparency = 0.3
    nameLabel.Text = "👨‍🍳 Chef"
    nameLabel.TextScaled = true
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.Parent = billboard

    model.PrimaryPart = torso

    -- Place in a StaffModels folder on the plot
    local staffFolder = plot:FindFirstChild("StaffModels")
    if not staffFolder then
        staffFolder = Instance.new("Folder")
        staffFolder.Name = "StaffModels"
        staffFolder.Parent = plot
    end
    model.Parent = staffFolder

    return model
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
    DataStoreHandler.markDirty(player)

    Remotes.UpdateMoney:FireClient(player, moneyValue.Value)
    Remotes.NotifyPlayer:FireClient(player,
        "👨‍🍳 Staff hired for " .. equipData.name .. "! Auto-cooking at 70% efficiency.")

    -- Spawn visible chef model
    local TycoonManager = require(script.Parent.TycoonManager)
    local plot = TycoonManager.getPlayerPlot(player)
    if plot then
        if not staffModels[userId] then staffModels[userId] = {} end
        local model = createStaffModel(plot, equipmentId)
        if model then
            staffModels[userId][equipmentId] = model
        end
    end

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
    local userId = player.UserId
    local DataStoreHandler = require(script.Parent.DataStoreHandler)
    local data = DataStoreHandler.getData(player)
    if not data or not data.hiredStaff then return end

    local TycoonManager = require(script.Parent.TycoonManager)
    local plot = TycoonManager.getPlayerPlot(player)

    for _, equipmentId in ipairs(data.hiredStaff) do
        StaffManager.startStaffLoop(player, equipmentId)

        -- Spawn chef model
        if plot then
            if not staffModels[userId] then staffModels[userId] = {} end
            if not staffModels[userId][equipmentId] then
                local model = createStaffModel(plot, equipmentId)
                if model then
                    staffModels[userId][equipmentId] = model
                end
            end
        end
    end
end

local function cleanupStaffModels(userId)
    if staffModels[userId] then
        for _, model in pairs(staffModels[userId]) do
            if model and model.Parent then
                model:Destroy()
            end
        end
        staffModels[userId] = nil
    end
end

function StaffManager.onPlayerLeft(player)
    local userId = player.UserId
    activeStaff[userId] = nil
    cleanupStaffModels(userId)
end

function StaffManager.onRebirth(player)
    local userId = player.UserId
    activeStaff[userId] = nil
    cleanupStaffModels(userId)
    -- hiredStaff is cleared with data reset
end

function StaffManager.getStaffCost(equipmentId)
    local equipData = TycoonConfig.EquipmentById[equipmentId]
    if not equipData then return 0 end
    return getStaffCost(equipData)
end

return StaffManager
