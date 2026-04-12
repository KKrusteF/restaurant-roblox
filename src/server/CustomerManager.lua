--[[
    CustomerManager - NPC customer spawning and order system
    Place in: ServerScriptService > Server (ModuleScript)
    
    Spawns NPC customers that walk to tables, sit, show orders via BillboardGui.
    Customers leave after being served or after a timeout.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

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

local CUSTOMER_TIMEOUT = 90 -- seconds before customer leaves unserved
local SPAWN_INTERVAL = 8    -- seconds between customer spawn attempts
local EAT_TIME = 4          -- seconds customer "eats" after being served

-- Satisfaction speed bonuses
local FAST_SERVE_TIME = 30      -- seconds: serve within this = fast bonus
local NORMAL_SERVE_TIME = 60    -- seconds: serve within this = normal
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

-- NPC pants colors
local PANTS_COLORS = {
    Color3.fromRGB(50, 60, 100),
    Color3.fromRGB(60, 50, 40),
    Color3.fromRGB(40, 40, 45),
    Color3.fromRGB(80, 70, 55),
}

-- Skin tone variety
local SKIN_TONES = {
    Color3.fromRGB(245, 215, 180),
    Color3.fromRGB(225, 190, 150),
    Color3.fromRGB(190, 150, 110),
    Color3.fromRGB(140, 100, 70),
    Color3.fromRGB(100, 70, 50),
}

-- Hair styles (simple Part on head)
local HAIR_COLORS = {
    Color3.fromRGB(40, 30, 20),
    Color3.fromRGB(80, 50, 30),
    Color3.fromRGB(160, 100, 40),
    Color3.fromRGB(200, 180, 50),
    Color3.fromRGB(120, 30, 20),
}

-- ============================================================
-- HELPERS
-- ============================================================

-- Build a simple R6-style Humanoid NPC with varied appearance
local function createNPCModel(spawnPosition, shirtColor)
    local model = Instance.new("Model")
    model.Name = "Customer"

    local skinTone = SKIN_TONES[math.random(1, #SKIN_TONES)]
    local pantsColor = PANTS_COLORS[math.random(1, #PANTS_COLORS)]
    local hairColor = HAIR_COLORS[math.random(1, #HAIR_COLORS)]

    -- Humanoid (gives walking, animation support)
    local humanoid = Instance.new("Humanoid")
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.Parent = model

    -- HumanoidRootPart (required anchor for Humanoid)
    local rootPart = Instance.new("Part")
    rootPart.Name = "HumanoidRootPart"
    rootPart.Size = Vector3.new(2, 2, 1)
    rootPart.Position = spawnPosition + Vector3.new(0, 3, 0)
    rootPart.Anchored = false
    rootPart.CanCollide = false
    rootPart.Transparency = 1
    rootPart.Parent = model

    -- Torso
    local torso = Instance.new("Part")
    torso.Name = "Torso"
    torso.Size = Vector3.new(2, 2, 1)
    torso.Position = rootPart.Position
    torso.Anchored = false
    torso.CanCollide = false
    torso.Material = Enum.Material.SmoothPlastic
    torso.Color = shirtColor
    torso.Parent = model

    -- Head
    local head = Instance.new("Part")
    head.Name = "Head"
    head.Size = Vector3.new(1.2, 1.2, 1.2)
    head.Position = rootPart.Position + Vector3.new(0, 1.6, 0)
    head.Anchored = false
    head.CanCollide = false
    head.Material = Enum.Material.SmoothPlastic
    head.Color = skinTone
    head.Parent = model

    -- Head mesh for rounded look
    local headMesh = Instance.new("SpecialMesh")
    headMesh.MeshType = Enum.MeshType.Head
    headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
    headMesh.Parent = head

    -- Simple face
    local face = Instance.new("Decal")
    face.Name = "face"
    face.Face = Enum.NormalId.Front
    face.Texture = "rbxassetid://144080495" -- default Roblox face
    face.Parent = head

    -- Hair (simple block or ball on top of head)
    local hairStyle = math.random(1, 3)
    local hair = Instance.new("Part")
    hair.Name = "Hair"
    hair.Anchored = false
    hair.CanCollide = false
    hair.Material = Enum.Material.SmoothPlastic
    hair.Color = hairColor
    if hairStyle == 1 then
        -- Short flat hair
        hair.Size = Vector3.new(1.3, 0.4, 1.3)
        hair.Position = head.Position + Vector3.new(0, 0.7, 0)
    elseif hairStyle == 2 then
        -- Taller block hair
        hair.Size = Vector3.new(1.3, 0.8, 1.3)
        hair.Position = head.Position + Vector3.new(0, 0.8, -0.05)
    else
        -- Round poof
        hair.Size = Vector3.new(1.4, 1, 1.4)
        hair.Shape = Enum.PartType.Ball
        hair.Position = head.Position + Vector3.new(0, 0.5, 0)
    end
    hair.Parent = model

    -- Left Arm
    local leftArm = Instance.new("Part")
    leftArm.Name = "Left Arm"
    leftArm.Size = Vector3.new(1, 2, 1)
    leftArm.Position = rootPart.Position + Vector3.new(-1.5, 0, 0)
    leftArm.Anchored = false
    leftArm.CanCollide = false
    leftArm.Material = Enum.Material.SmoothPlastic
    leftArm.Color = skinTone
    leftArm.Parent = model

    -- Right Arm
    local rightArm = Instance.new("Part")
    rightArm.Name = "Right Arm"
    rightArm.Size = Vector3.new(1, 2, 1)
    rightArm.Position = rootPart.Position + Vector3.new(1.5, 0, 0)
    rightArm.Anchored = false
    rightArm.CanCollide = false
    rightArm.Material = Enum.Material.SmoothPlastic
    rightArm.Color = skinTone
    rightArm.Parent = model

    -- Left Leg
    local leftLeg = Instance.new("Part")
    leftLeg.Name = "Left Leg"
    leftLeg.Size = Vector3.new(1, 2, 1)
    leftLeg.Position = rootPart.Position + Vector3.new(-0.5, -2, 0)
    leftLeg.Anchored = false
    leftLeg.CanCollide = false
    leftLeg.Material = Enum.Material.SmoothPlastic
    leftLeg.Color = pantsColor
    leftLeg.Parent = model

    -- Right Leg
    local rightLeg = Instance.new("Part")
    rightLeg.Name = "Right Leg"
    rightLeg.Size = Vector3.new(1, 2, 1)
    rightLeg.Position = rootPart.Position + Vector3.new(0.5, -2, 0)
    rightLeg.Anchored = false
    rightLeg.CanCollide = false
    rightLeg.Material = Enum.Material.SmoothPlastic
    rightLeg.Color = pantsColor
    rightLeg.Parent = model

    model.PrimaryPart = rootPart

    -- Build Motor6D joints (required for Humanoid movement)
    local function makeJoint(name, part0, part1, c0, c1)
        local motor = Instance.new("Motor6D")
        motor.Name = name
        motor.Part0 = part0
        motor.Part1 = part1
        motor.C0 = c0
        motor.C1 = c1
        motor.Parent = part0
        return motor
    end

    -- Root -> Torso
    makeJoint("RootJoint", rootPart, torso,
        CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
        CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))

    -- Torso -> Head (Neck)
    makeJoint("Neck", torso, head,
        CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
        CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))

    -- Torso -> Left Arm
    makeJoint("Left Shoulder", torso, leftArm,
        CFrame.new(-1, 0.5, 0) * CFrame.Angles(0, -math.pi/2, 0),
        CFrame.new(0.5, 0.5, 0) * CFrame.Angles(0, -math.pi/2, 0))

    -- Torso -> Right Arm
    makeJoint("Right Shoulder", torso, rightArm,
        CFrame.new(1, 0.5, 0) * CFrame.Angles(0, math.pi/2, 0),
        CFrame.new(-0.5, 0.5, 0) * CFrame.Angles(0, math.pi/2, 0))

    -- Torso -> Left Leg
    makeJoint("Left Hip", torso, leftLeg,
        CFrame.new(-1, -1, 0) * CFrame.Angles(0, -math.pi/2, 0),
        CFrame.new(-0.5, 1, 0) * CFrame.Angles(0, -math.pi/2, 0))

    -- Torso -> Right Leg
    makeJoint("Right Hip", torso, rightLeg,
        CFrame.new(1, -1, 0) * CFrame.Angles(0, math.pi/2, 0),
        CFrame.new(0.5, 1, 0) * CFrame.Angles(0, math.pi/2, 0))

    -- Hair weld to head
    local hairWeld = Instance.new("WeldConstraint")
    hairWeld.Part0 = head
    hairWeld.Part1 = hair
    hairWeld.Parent = hair

    return model
end

-- Walk the NPC from spawn to seat, then anchor
local function walkNPCToSeat(npcModel, targetPosition)
    local humanoid = npcModel:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end

    humanoid.WalkSpeed = 10
    humanoid:MoveTo(targetPosition)

    -- Wait for arrival or timeout
    local reached = false
    local conn
    conn = humanoid.MoveToFinished:Connect(function()
        reached = true
        if conn then conn:Disconnect() end
    end)

    -- Timeout after 8 seconds
    local startWalk = tick()
    while not reached and (tick() - startWalk) < 8 do
        task.wait(0.2)
    end
    if conn then conn:Disconnect() end

    -- Anchor all parts so NPC stays seated
    for _, part in ipairs(npcModel:GetDescendants()) do
        if part:IsA("BasePart") then
            part.Anchored = true
        end
    end

    -- Teleport to exact seat position (in case pathing was imperfect)
    if npcModel.PrimaryPart then
        npcModel:PivotTo(CFrame.new(targetPosition + Vector3.new(0, 3, 0)))
    end
end

-- Walk the NPC away from the table (exit animation)
local function walkNPCAway(npcModel, plot)
    -- Unanchor
    for _, part in ipairs(npcModel:GetDescendants()) do
        if part:IsA("BasePart") then
            part.Anchored = false
        end
    end

    local humanoid = npcModel:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end

    -- Walk toward front of plot (negative Z direction)
    local base = plot:FindFirstChild("Base")
    if base and npcModel.PrimaryPart then
        local exitTarget = base.Position + Vector3.new(
            math.random(-10, 10),
            0,
            -(TycoonConfig.PLOT_SIZE / 2 + 10)
        )
        humanoid.WalkSpeed = 12
        humanoid:MoveTo(exitTarget)
    end
end

local function addOrderBubble(npcModel, foodName, foodColor)
    local primary = npcModel.PrimaryPart
    if not primary then return end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "OrderBubble"
    billboard.Size = UDim2.new(0, 140, 0, 65)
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
    icon.Size = UDim2.new(0, 22, 0, 22)
    icon.Position = UDim2.new(0, 8, 0, 8)
    icon.BackgroundColor3 = foodColor or Color3.fromRGB(200, 150, 50)
    icon.Parent = bg

    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = icon

    -- Food name label
    local label = Instance.new("TextLabel")
    label.Name = "FoodLabel"
    label.Size = UDim2.new(1, -40, 0, 30)
    label.Position = UDim2.new(0, 34, 0, 4)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(40, 40, 40)
    label.Text = foodName
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = bg

    -- Timer bar background
    local timerBg = Instance.new("Frame")
    timerBg.Name = "TimerBG"
    timerBg.Size = UDim2.new(1, -16, 0, 8)
    timerBg.Position = UDim2.new(0, 8, 1, -14)
    timerBg.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    timerBg.BorderSizePixel = 0
    timerBg.Parent = bg

    local timerBgCorner = Instance.new("UICorner")
    timerBgCorner.CornerRadius = UDim.new(0, 3)
    timerBgCorner.Parent = timerBg

    -- Timer bar fill
    local timerFill = Instance.new("Frame")
    timerFill.Name = "TimerFill"
    timerFill.Size = UDim2.new(1, 0, 1, 0)
    timerFill.BackgroundColor3 = Color3.fromRGB(80, 200, 80)
    timerFill.BorderSizePixel = 0
    timerFill.Parent = timerBg

    local timerFillCorner = Instance.new("UICorner")
    timerFillCorner.CornerRadius = UDim.new(0, 3)
    timerFillCorner.Parent = timerFill

    -- Animate timer bar shrinking over CUSTOMER_TIMEOUT
    task.spawn(function()
        local startTime = tick()
        while timerFill and timerFill.Parent and billboard and billboard.Parent do
            local elapsed = tick() - startTime
            local pct = math.clamp(1 - elapsed / CUSTOMER_TIMEOUT, 0, 1)
            timerFill.Size = UDim2.new(pct, 0, 1, 0)

            -- Color transition: green > yellow > red
            if pct > 0.5 then
                timerFill.BackgroundColor3 = Color3.fromRGB(80, 200, 80)
            elseif pct > 0.25 then
                timerFill.BackgroundColor3 = Color3.fromRGB(220, 200, 50)
            else
                timerFill.BackgroundColor3 = Color3.fromRGB(220, 60, 50)
            end

            if pct <= 0 then break end
            task.wait(0.5)
        end
    end)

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

    -- Create NPC at entrance (front of plot) then walk to seat
    local shirtColor = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
    local base = plot:FindFirstChild("Base")
    local spawnPos = base and (base.Position + Vector3.new(math.random(-5, 5), 0, -(TycoonConfig.PLOT_SIZE / 2))) or position
    local npc = createNPCModel(spawnPos, shirtColor)

    -- Create customers folder if needed
    local custFolder = plot:FindFirstChild("Customers")
    if not custFolder then
        custFolder = Instance.new("Folder")
        custFolder.Name = "Customers"
        custFolder.Parent = plot
    end
    npc.Parent = custFolder

    -- Store customer data
    playerCustomers[userId][seatKey] = {
        npc = npc,
        foodId = food.id,
        foodName = food.name,
        spawnTime = tick(),
        plot = plot,
    }

    -- Walk to seat, then show order
    task.spawn(function()
        walkNPCToSeat(npc, position)

        -- Check still valid after walking
        if not playerCustomers[userId] or not playerCustomers[userId][seatKey] then
            if npc and npc.Parent then npc:Destroy() end
            return
        end

        -- Show order bubble after sitting
        addOrderBubble(npc, food.name, food.color)

        -- Notify client
        Remotes.CustomerArrived:FireClient(player, seatKey, food.id, food.name)

        -- Timeout: customer leaves if not served in time
        task.spawn(function()
            task.wait(CUSTOMER_TIMEOUT)
            if playerCustomers[userId] and playerCustomers[userId][seatKey] then
                CustomerManager.removeCustomer(player, seatKey, false)
            end
        end)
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

    -- Update bubble to show satisfaction feedback
    if custData.npc then
        removeOrderBubble(custData.npc)
        local primary = custData.npc.PrimaryPart
        if primary then
            local billboard = Instance.new("BillboardGui")
            billboard.Name = "SatisfactionBubble"
            billboard.Size = UDim2.new(0, 100, 0, 45)
            billboard.StudsOffset = Vector3.new(0, 5, 0)
            billboard.AlwaysOnTop = true
            billboard.Parent = primary

            local bg = Instance.new("Frame")
            bg.Size = UDim2.new(1, 0, 1, 0)
            bg.BackgroundTransparency = 0.2
            bg.BorderSizePixel = 0
            bg.Parent = billboard

            local bgCorner = Instance.new("UICorner")
            bgCorner.CornerRadius = UDim.new(0, 8)
            bgCorner.Parent = bg

            local label = Instance.new("TextLabel")
            label.Size = UDim2.new(1, 0, 1, 0)
            label.BackgroundTransparency = 1
            label.TextScaled = true
            label.Font = Enum.Font.GothamBold
            label.Parent = bg

            if served then
                label.Text = satisfactionLabel or "😊"
                -- Color based on satisfaction text
                if satisfactionLabel and string.find(satisfactionLabel, "Fast") then
                    bg.BackgroundColor3 = Color3.fromRGB(40, 160, 60)
                    label.TextColor3 = Color3.fromRGB(200, 255, 200)
                elseif satisfactionLabel and string.find(satisfactionLabel, "Slow") then
                    bg.BackgroundColor3 = Color3.fromRGB(180, 120, 30)
                    label.TextColor3 = Color3.fromRGB(255, 230, 180)
                else
                    bg.BackgroundColor3 = Color3.fromRGB(60, 140, 60)
                    label.TextColor3 = Color3.fromRGB(220, 255, 220)
                end
            else
                label.Text = "😠 Left!"
                bg.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
                label.TextColor3 = Color3.fromRGB(255, 200, 200)
            end

            -- Float up + fade animation
            task.spawn(function()
                local startY = 5
                local steps = 20
                for i = 1, steps do
                    if not billboard or not billboard.Parent then break end
                    billboard.StudsOffset = Vector3.new(0, startY + i * 0.15, 0)
                    local alpha = i / steps
                    bg.BackgroundTransparency = 0.2 + alpha * 0.8
                    label.TextTransparency = alpha * 0.8
                    task.wait(0.1)
                end
                if billboard and billboard.Parent then billboard:Destroy() end
            end)
        end

        -- Walk away then destroy
        local plot = custData.plot
        local npc = custData.npc

        task.spawn(function()
            task.wait(served and EAT_TIME or 1)
            if npc and npc.Parent and plot then
                walkNPCAway(npc, plot)
                task.wait(4)
            end
            if npc and npc.Parent then
                npc:Destroy()
            end
        end)
    end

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
