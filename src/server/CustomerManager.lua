--[[
    CustomerManager - NPC customer spawning and order system
    Place in: ServerScriptService > Server (ModuleScript)
    
    Spawns NPC customers that walk to tables, sit, show orders via BillboardGui.
    Customers leave after being served or after a timeout.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)
local FoodMenu = require(Modules.FoodMenu)

local Remotes -- set in init()

local CustomerManager = {}

-- State per player
local playerCustomers = {} -- [userId] = { [seatIndex] = customerData }
local activeLoops = {}     -- [userId] = true
local noKitchenWarned = {} -- [userId] = true (prevent spam)
local rushHourActive = {}  -- [userId] = true (during rush hour)

local CUSTOMER_TIMEOUT = 45 -- seconds before customer leaves unserved
local SPAWN_INTERVAL = 8    -- seconds between customer spawn attempts
local EAT_TIME = 4          -- seconds customer "eats" after being served

-- Satisfaction speed bonuses
local FAST_SERVE_TIME = 15      -- seconds: serve within this = fast bonus
local NORMAL_SERVE_TIME = 30    -- seconds: serve within this = normal
-- Above NORMAL_SERVE_TIME = slow penalty

-- Rush Hour settings
local RUSH_HOUR_INTERVAL = 150  -- seconds between rush hours (2.5 min)
local RUSH_HOUR_DURATION = 30   -- seconds rush hour lasts
local RUSH_SPAWN_INTERVAL = 3   -- faster spawns during rush

-- NPC shirt colors
local SHIRT_COLORS = {
    Color3.fromRGB(200, 80, 80),
    Color3.fromRGB(80, 150, 200),
    Color3.fromRGB(100, 200, 100),
    Color3.fromRGB(200, 180, 80),
    Color3.fromRGB(180, 100, 200),
    Color3.fromRGB(200, 150, 120),
    Color3.fromRGB(120, 120, 200),
    Color3.fromRGB(200, 120, 160),
}

-- ============================================================
-- HELPERS
-- ============================================================

local function createNPCModel(position, color)
    local model = Instance.new("Model")
    model.Name = "Customer"

    -- Body (torso)
    local torso = Instance.new("Part")
    torso.Name = "Torso"
    torso.Size = Vector3.new(2, 2, 1)
    torso.Position = position + Vector3.new(0, 3, 0)
    torso.Anchored = true
    torso.CanCollide = false
    torso.Material = Enum.Material.SmoothPlastic
    torso.Color = color
    torso.Parent = model

    -- Head
    local head = Instance.new("Part")
    head.Name = "Head"
    head.Size = Vector3.new(1.2, 1.2, 1.2)
    head.Position = position + Vector3.new(0, 4.6, 0)
    head.Anchored = true
    head.CanCollide = false
    head.Material = Enum.Material.SmoothPlastic
    head.Color = Color3.fromRGB(245, 215, 180)
    head.Shape = Enum.PartType.Ball
    head.Parent = model

    -- Face (simple eyes + smile)
    local face = Instance.new("Decal")
    face.Name = "Face"
    face.Face = Enum.NormalId.Front
    face.Parent = head

    -- Legs
    for _, xOff in ipairs({-0.5, 0.5}) do
        local leg = Instance.new("Part")
        leg.Name = "Leg"
        leg.Size = Vector3.new(0.8, 2, 0.8)
        leg.Position = position + Vector3.new(xOff, 1, 0)
        leg.Anchored = true
        leg.CanCollide = false
        leg.Material = Enum.Material.SmoothPlastic
        leg.Color = Color3.fromRGB(60, 80, 120)
        leg.Parent = model
    end

    -- Arms
    for _, xOff in ipairs({-1.3, 1.3}) do
        local arm = Instance.new("Part")
        arm.Name = "Arm"
        arm.Size = Vector3.new(0.6, 1.8, 0.6)
        arm.Position = position + Vector3.new(xOff, 3, 0)
        arm.Anchored = true
        arm.CanCollide = false
        arm.Material = Enum.Material.SmoothPlastic
        arm.Color = color
        arm.Parent = model
    end

    model.PrimaryPart = torso
    return model
end

local function addOrderBubble(npcModel, foodName, foodColor)
    local primary = npcModel.PrimaryPart
    if not primary then return end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "OrderBubble"
    billboard.Size = UDim2.new(0, 120, 0, 50)
    billboard.StudsOffset = Vector3.new(0, 4, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = primary

    -- Background frame
    local bg = Instance.new("Frame")
    bg.Name = "BG"
    bg.Size = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    bg.BackgroundTransparency = 0.1
    bg.Parent = billboard

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = bg

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(200, 200, 200)
    stroke.Thickness = 1.5
    stroke.Parent = bg

    -- Food icon (colored circle)
    local icon = Instance.new("Frame")
    icon.Name = "FoodIcon"
    icon.Size = UDim2.new(0, 20, 0, 20)
    icon.Position = UDim2.new(0, 8, 0.5, -10)
    icon.BackgroundColor3 = foodColor or Color3.fromRGB(200, 150, 50)
    icon.Parent = bg

    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = icon

    -- Food name label
    local label = Instance.new("TextLabel")
    label.Name = "FoodLabel"
    label.Size = UDim2.new(1, -36, 1, 0)
    label.Position = UDim2.new(0, 32, 0, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(40, 40, 40)
    label.Text = foodName
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = bg

    return billboard
end

local function removeOrderBubble(npcModel)
    local primary = npcModel.PrimaryPart
    if not primary then return end
    local bubble = primary:FindFirstChild("OrderBubble")
    if bubble then bubble:Destroy() end
end

-- Get the world position for a customer seat at a specific table
local function getTableSeatPosition(plot, equipId, seatIndex)
    local equipment = plot:FindFirstChild("Equipment")
    if not equipment then return nil end
    local equipModel = equipment:FindFirstChild(equipId)
    if not equipModel or not equipModel.PrimaryPart then return nil end

    local pos = equipModel.PrimaryPart.Position
    -- Offset based on seat index (customers sit around the table)
    local offsets = {
        Vector3.new(0, 0, 4),
        Vector3.new(0, 0, -4),
        Vector3.new(4, 0, 0),
    }
    local offset = offsets[((seatIndex - 1) % #offsets) + 1] or Vector3.new(2, 0, 2)
    return pos + offset
end

-- ============================================================
-- PUBLIC API
-- ============================================================

function CustomerManager.init()
    Remotes = ReplicatedStorage:WaitForChild("Remotes")
end

function CustomerManager.onPlotClaimed(player, plot)
    local userId = player.UserId
    playerCustomers[userId] = {}
    activeLoops[userId] = true

    -- Start customer spawn loop
    task.spawn(function()
        -- Small delay before first customer
        task.wait(5)

        while activeLoops[userId] and player.Parent do
            local spawnDelay = rushHourActive[userId] and RUSH_SPAWN_INTERVAL or SPAWN_INTERVAL
            task.wait(spawnDelay)
            if not activeLoops[userId] then break end

            local data = require(script.Parent.DataStoreHandler).getData(player)
            if not data then continue end

            local maxCustomers = TycoonConfig.getMaxCustomers(data.ownedEquipment)
            if maxCustomers <= 0 then continue end

            -- Count current customers
            local currentCount = 0
            for _ in pairs(playerCustomers[userId] or {}) do
                currentCount = currentCount + 1
            end

            if currentCount >= maxCustomers then continue end

            -- Find an available table and seat
            local seatFound = false
            for _, equipId in ipairs(data.ownedEquipment) do
                if not TycoonConfig.TableEquipment[equipId] then continue end

                local maxSeats = TycoonConfig.TableEquipment[equipId]
                for seatIdx = 1, maxSeats do
                    local seatKey = equipId .. "_" .. seatIdx
                    if not playerCustomers[userId][seatKey] then
                        -- Spawn customer at this seat
                        local seatPos = getTableSeatPosition(plot, equipId, seatIdx)
                        if seatPos then
                            CustomerManager.spawnCustomer(player, plot, seatKey, seatPos, data.ownedEquipment)
                            seatFound = true
                            break
                        end
                    end
                end
                if seatFound then break end
            end
        end
    end)

    -- Start rush hour cycle
    task.spawn(function()
        task.wait(RUSH_HOUR_INTERVAL) -- First rush after 2.5 min

        while activeLoops[userId] and player.Parent do
            -- Start rush hour
            rushHourActive[userId] = true
            Remotes.RushHourStarted:FireClient(player, RUSH_HOUR_DURATION)

            task.wait(RUSH_HOUR_DURATION)

            -- End rush hour
            rushHourActive[userId] = nil
            Remotes.RushHourEnded:FireClient(player)

            task.wait(RUSH_HOUR_INTERVAL)
        end
    end)
end

function CustomerManager.spawnCustomer(player, plot, seatKey, position, ownedEquipment)
    local userId = player.UserId
    if not playerCustomers[userId] then return end

    -- Pick random food order based on player's equipment
    local food = FoodMenu.getRandomOrder(ownedEquipment)
    if not food then
        -- Player has tables but no kitchen equipment — warn once
        if not noKitchenWarned[player.UserId] then
            noKitchenWarned[player.UserId] = true
            Remotes.NotifyPlayer:FireClient(player, "Buy kitchen equipment to serve customers!")
        end
        return
    end
    noKitchenWarned[player.UserId] = nil -- Reset once they have kitchen gear

    -- Create NPC
    local shirtColor = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
    local npc = createNPCModel(position, shirtColor)

    -- Create customers folder if needed
    local custFolder = plot:FindFirstChild("Customers")
    if not custFolder then
        custFolder = Instance.new("Folder")
        custFolder.Name = "Customers"
        custFolder.Parent = plot
    end
    npc.Parent = custFolder

    -- Show order bubble
    addOrderBubble(npc, food.name, food.color)

    -- Store customer data
    playerCustomers[userId][seatKey] = {
        npc = npc,
        foodId = food.id,
        foodName = food.name,
        spawnTime = tick(),
    }

    -- Notify client
    Remotes.CustomerArrived:FireClient(player, seatKey, food.id, food.name)

    -- Timeout: customer leaves if not served in time
    task.spawn(function()
        task.wait(CUSTOMER_TIMEOUT)
        if playerCustomers[userId] and playerCustomers[userId][seatKey] then
            -- Customer got impatient and left
            CustomerManager.removeCustomer(player, seatKey, false)
        end
    end)
end

function CustomerManager.tryServeCustomer(player, foodId)
    local userId = player.UserId
    if not playerCustomers[userId] then return false end

    -- Find a customer wanting this food
    for seatKey, custData in pairs(playerCustomers[userId]) do
        if custData.foodId == foodId then
            -- Calculate satisfaction bonus based on serve speed
            local waitTime = tick() - custData.spawnTime
            local satisfactionMultiplier = 1.0
            local satisfactionLabel = "😊"
            if waitTime <= FAST_SERVE_TIME then
                satisfactionMultiplier = 1.5
                satisfactionLabel = "🤩 Fast!"
            elseif waitTime <= NORMAL_SERVE_TIME then
                satisfactionMultiplier = 1.0
                satisfactionLabel = "😊"
            else
                satisfactionMultiplier = 0.6
                satisfactionLabel = "😐 Slow..."
            end

            -- Serve this customer
            CustomerManager.removeCustomer(player, seatKey, true, satisfactionLabel)
            return true, satisfactionMultiplier, satisfactionLabel
        end
    end

    return false
end

function CustomerManager.removeCustomer(player, seatKey, served, satisfactionLabel)
    local userId = player.UserId
    if not playerCustomers[userId] then return end
    local custData = playerCustomers[userId][seatKey]
    if not custData then return end

    -- Track customers served stat
    if served then
        local DataStoreHandler = require(script.Parent.DataStoreHandler)
        local data = DataStoreHandler.getData(player)
        if data then
            data.customersServed = (data.customersServed or 0) + 1
        end
    end

    -- Update bubble to show served/leaving
    if custData.npc then
        removeOrderBubble(custData.npc)
        local primary = custData.npc.PrimaryPart
        if primary then
            local happyBillboard = Instance.new("BillboardGui")
            happyBillboard.Size = UDim2.new(0, 80, 0, 50)
            happyBillboard.StudsOffset = Vector3.new(0, 4, 0)
            happyBillboard.AlwaysOnTop = true
            happyBillboard.Parent = primary

            local label = Instance.new("TextLabel")
            label.Size = UDim2.new(1, 0, 1, 0)
            label.BackgroundTransparency = 1
            label.TextScaled = true
            label.Parent = happyBillboard

            if served then
                label.Text = satisfactionLabel or "😊"
            else
                label.Text = "😠"
            end
        end
    end

    -- Remove NPC after brief delay
    task.delay(served and EAT_TIME or 1, function()
        if custData.npc and custData.npc.Parent then
            custData.npc:Destroy()
        end
    end)

    playerCustomers[userId][seatKey] = nil

    -- Notify client
    if served then
        Remotes.CustomerServed:FireClient(player, seatKey)
    else
        Remotes.CustomerLeft:FireClient(player, seatKey)
    end
end

function CustomerManager.onEquipmentChanged(player)
    -- Customers will naturally adapt on next spawn cycle
    -- No immediate action needed
end

function CustomerManager.onPlayerLeft(player)
    local userId = player.UserId
    activeLoops[userId] = nil
    noKitchenWarned[userId] = nil
    rushHourActive[userId] = nil

    -- Destroy all customer NPCs
    if playerCustomers[userId] then
        for _, custData in pairs(playerCustomers[userId]) do
            if custData.npc and custData.npc.Parent then
                custData.npc:Destroy()
            end
        end
        playerCustomers[userId] = nil
    end
end

return CustomerManager
