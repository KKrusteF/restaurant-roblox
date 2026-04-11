--[[
    TycoonManager - Core tycoon logic
    Place in: ServerScriptService > Server (ModuleScript)
    
    Handles: world creation, plot claiming, equipment purchasing,
    button visibility, equipment spawning, rebirth, cleanup.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules.TycoonConfig)
local FoodMenu = require(Modules.FoodMenu)
local DataStoreHandler = require(script.Parent.DataStoreHandler)
local ModelBuilder = require(script.Parent.ModelBuilder)

local Remotes -- set in init()

local TycoonManager = {}

-- State
local playerPlots = {}   -- [userId] = plotFolder
local plotOwners = {}    -- [plotName] = userId
local cookingState = {}  -- [userId] = { [equipmentId] = { foodId, startTime } }
local customerManager    -- set in init()

-- ============================================================
-- WORLD CREATION (Private)
-- ============================================================

local function createPlot(index, position)
    local plot = Instance.new("Folder")
    plot.Name = "Plot_" .. index

    -- Owner tracking
    local ownerVal = Instance.new("IntValue")
    ownerVal.Name = "OwnerId"
    ownerVal.Value = 0
    ownerVal.Parent = plot

    -- Base platform
    local base = Instance.new("Part")
    base.Name = "Base"
    base.Size = Vector3.new(TycoonConfig.PLOT_SIZE, 1, TycoonConfig.PLOT_SIZE)
    base.Position = position
    base.Anchored = true
    base.Material = Enum.Material.SmoothPlastic
    base.Color = Color3.fromRGB(200, 170, 130)
    base.Parent = plot

    -- Walls (3-sided, open front)
    local wallH = 14
    local wallT = 1
    local half = TycoonConfig.PLOT_SIZE / 2

    local function makeWall(name, size, pos)
        local w = Instance.new("Part")
        w.Name = name
        w.Size = size
        w.Position = pos
        w.Anchored = true
        w.Color = Color3.fromRGB(240, 230, 210)
        w.Material = Enum.Material.SmoothPlastic
        w.Parent = plot
        return w
    end

    makeWall("BackWall",
        Vector3.new(TycoonConfig.PLOT_SIZE, wallH, wallT),
        position + Vector3.new(0, wallH / 2, half))
    makeWall("LeftWall",
        Vector3.new(wallT, wallH, TycoonConfig.PLOT_SIZE),
        position + Vector3.new(-half, wallH / 2, 0))
    makeWall("RightWall",
        Vector3.new(wallT, wallH, TycoonConfig.PLOT_SIZE),
        position + Vector3.new(half, wallH / 2, 0))

    -- Claim button (green glowing sphere)
    local claimPart = Instance.new("Part")
    claimPart.Name = "ClaimButton"
    claimPart.Size = Vector3.new(6, 6, 6)
    claimPart.Position = position + Vector3.new(0, 4, -(half + 6))
    claimPart.Anchored = true
    claimPart.CanCollide = false
    claimPart.Shape = Enum.PartType.Ball
    claimPart.Material = Enum.Material.Neon
    claimPart.Color = Color3.fromRGB(0, 255, 100)
    claimPart.Parent = plot

    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Claim"
    prompt.ObjectText = "Restaurant Plot #" .. index
    prompt.HoldDuration = 0.5
    prompt.MaxActivationDistance = 15
    prompt.Parent = claimPart

    -- Sub-folders
    Instance.new("Folder", plot).Name = "Buttons"
    Instance.new("Folder", plot).Name = "Equipment"

    return plot
end

local function createLobby()
    local lobby = Instance.new("Folder")
    lobby.Name = "Lobby"

    local centerX = (TycoonConfig.PLOTS_PER_ROW - 1) * TycoonConfig.PLOT_SPACING / 2

    local floor = Instance.new("Part")
    floor.Name = "Floor"
    floor.Size = Vector3.new(100, 1, 80)
    floor.Position = Vector3.new(centerX, 0.5, -20)
    floor.Anchored = true
    floor.Material = Enum.Material.Marble
    floor.Color = Color3.fromRGB(220, 220, 240)
    floor.Parent = lobby

    local spawn = Instance.new("SpawnLocation")
    spawn.Name = "LobbySpawn"
    spawn.Size = Vector3.new(10, 1, 10)
    spawn.Position = floor.Position + Vector3.new(0, 0.5, 0)
    spawn.Anchored = true
    spawn.Color = Color3.fromRGB(80, 150, 255)
    spawn.Material = Enum.Material.SmoothPlastic
    spawn.Parent = lobby

    -- Connecting walkway from lobby to plots (fill the gap)
    local walkway = Instance.new("Part")
    walkway.Name = "Walkway"
    walkway.Size = Vector3.new((TycoonConfig.PLOTS_PER_ROW) * TycoonConfig.PLOT_SPACING, 1, 60)
    walkway.Position = Vector3.new(centerX, 0.5, 50)
    walkway.Anchored = true
    walkway.Material = Enum.Material.Cobblestone
    walkway.Color = Color3.fromRGB(160, 155, 145)
    walkway.Parent = lobby

    -- Welcome sign
    local sign = Instance.new("Part")
    sign.Name = "WelcomeSign"
    sign.Size = Vector3.new(24, 8, 1)
    sign.Position = floor.Position + Vector3.new(0, 12, -35)
    sign.Anchored = true
    sign.Color = Color3.fromRGB(180, 40, 40)
    sign.Material = Enum.Material.SmoothPlastic
    sign.Parent = lobby

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.Parent = sign

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, 0, 1, 0)
    text.BackgroundTransparency = 1
    text.Text = "RESTAURANT TYCOON"
    text.TextColor3 = Color3.new(1, 1, 1)
    text.TextScaled = true
    text.Font = Enum.Font.FredokaOne
    text.Parent = gui

    return lobby
end

-- ============================================================
-- PURCHASE BUTTONS (Private)
-- ============================================================

local function createPurchaseButton(plot, equipData, plotCenter)
    local offset = TycoonConfig.getButtonOffset(equipData.order)
    local position = plotCenter + offset + Vector3.new(0, 0.75, 0)

    local button = Instance.new("Part")
    button.Name = "Button_" .. equipData.id
    button.Size = Vector3.new(5, 0.5, 4)
    button.Position = position
    button.Anchored = true
    button.Material = Enum.Material.Neon
    button.Color = TycoonConfig.TierColors[equipData.tier] or TycoonConfig.TierColors[1]
    button:SetAttribute("EquipmentId", equipData.id)

    -- ProximityPrompt
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Buy ($" .. tostring(equipData.price) .. ")"
    prompt.ObjectText = equipData.name
    prompt.HoldDuration = 0.3
    prompt.MaxActivationDistance = 8
    prompt.Enabled = false
    prompt.Parent = button

    -- Billboard label
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.new(0, 160, 0, 50)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = false
    billboard.Enabled = false
    billboard.Parent = button

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Name = "NameLabel"
    nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
    nameLabel.BackgroundTransparency = 1
    nameLabel.TextColor3 = Color3.new(1, 1, 1)
    nameLabel.TextStrokeTransparency = 0.3
    nameLabel.Text = equipData.name
    nameLabel.TextScaled = true
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.Parent = billboard

    local priceLabel = Instance.new("TextLabel")
    priceLabel.Name = "PriceLabel"
    priceLabel.Size = UDim2.new(1, 0, 0.5, 0)
    priceLabel.Position = UDim2.new(0, 0, 0.5, 0)
    priceLabel.BackgroundTransparency = 1
    priceLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
    priceLabel.TextStrokeTransparency = 0.3
    priceLabel.Text = "$" .. tostring(equipData.price)
    priceLabel.TextScaled = true
    priceLabel.Font = Enum.Font.GothamBold
    priceLabel.Parent = billboard

    button.Parent = plot.Buttons
    return button
end

local function setButtonVisible(button, visible)
    button.Transparency = visible and 0 or 1
    button.CanCollide = visible

    local prompt = button:FindFirstChildOfClass("ProximityPrompt")
    if prompt then prompt.Enabled = visible end

    local billboard = button:FindFirstChildOfClass("BillboardGui")
    if billboard then billboard.Enabled = visible end
end

local function updateButtonVisibility(plot, ownedEquipment)
    local ownedSet = {}
    for _, id in ipairs(ownedEquipment) do
        ownedSet[id] = true
    end

    for _, button in ipairs(plot.Buttons:GetChildren()) do
        local equipId = button:GetAttribute("EquipmentId")
        if not equipId then continue end

        local equipData = TycoonConfig.EquipmentById[equipId]
        if not equipData then continue end

        -- Already owned -> hide
        if ownedSet[equipId] then
            setButtonVisible(button, false)
            continue
        end

        -- Show only if prerequisite is met
        local show = false
        if equipData.order == 1 then
            show = true
        else
            local prevEquip = TycoonConfig.Equipment[equipData.order - 1]
            if prevEquip and ownedSet[prevEquip.id] then
                show = true
            end
        end

        setButtonVisible(button, show)
    end
end

-- ============================================================
-- EQUIPMENT MODELS (Private)
-- ============================================================

local function createEquipmentModel(equipData, position)
    local model = ModelBuilder.buildAt(equipData.id, equipData.name, position)
    return model
end

-- Add cooking ProximityPrompt to cookable equipment
local function addCookingPrompt(model, equipData, player)
    if not FoodMenu.CookableEquipment[equipData.id] then return end

    local primary = model.PrimaryPart
    if not primary then return end

    local foods = FoodMenu.ByEquipment[equipData.id]
    if not foods or #foods == 0 then return end

    -- Default to first available food
    local defaultFood = foods[1]

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "CookPrompt"
    prompt.ActionText = "Cook " .. defaultFood.name
    prompt.ObjectText = equipData.name
    prompt.HoldDuration = 0.5
    prompt.MaxActivationDistance = 8
    prompt.RequiresLineOfSight = false
    prompt:SetAttribute("EquipmentId", equipData.id)
    prompt:SetAttribute("FoodIndex", 1)
    prompt.Parent = primary

    prompt.Triggered:Connect(function(triggerPlayer)
        if triggerPlayer.UserId ~= player.UserId then return end
        TycoonManager.handleCook(triggerPlayer, equipData.id)
    end)
end

-- ============================================================
-- PLOT CLAIM (Private)
-- ============================================================

local function setupClaimButton(plot)
    local claimButton = plot:FindFirstChild("ClaimButton")
    if not claimButton then return end

    local prompt = claimButton:FindFirstChildOfClass("ProximityPrompt")
    if not prompt then return end

    prompt.Triggered:Connect(function(player)
        TycoonManager.claimPlot(player, plot)
    end)
end

-- ============================================================
-- PUBLIC API
-- ============================================================

function TycoonManager.init(custManager)
    Remotes = ReplicatedStorage:WaitForChild("Remotes")
    customerManager = custManager

    local plotsFolder = Instance.new("Folder")
    plotsFolder.Name = "Plots"
    plotsFolder.Parent = Workspace

    -- Generate plots in a grid
    for i = 1, TycoonConfig.MAX_PLOTS do
        local row = math.floor((i - 1) / TycoonConfig.PLOTS_PER_ROW)
        local col = (i - 1) % TycoonConfig.PLOTS_PER_ROW
        local pos = Vector3.new(
            col * TycoonConfig.PLOT_SPACING,
            0.5,
            100 + row * TycoonConfig.PLOT_SPACING
        )

        local plot = createPlot(i, pos)
        plot.Parent = plotsFolder
        setupClaimButton(plot)
    end

    -- Create lobby
    createLobby().Parent = Workspace

    print("[TycoonManager] World created: " .. TycoonConfig.MAX_PLOTS .. " plots")
end

function TycoonManager.claimPlot(player, plot)
    local ownerId = plot:FindFirstChild("OwnerId")
    if not ownerId then return end

    -- Check if plot is taken
    if ownerId.Value ~= 0 then
        Remotes.NotifyPlayer:FireClient(player, "This plot is already claimed!")
        return
    end

    -- Check if player already owns a plot
    if playerPlots[player.UserId] then
        Remotes.NotifyPlayer:FireClient(player, "You already have a plot!")
        return
    end

    -- Claim
    ownerId.Value = player.UserId
    playerPlots[player.UserId] = plot
    plotOwners[plot.Name] = player.UserId

    -- Remove claim button
    local claimButton = plot:FindFirstChild("ClaimButton")
    if claimButton then claimButton:Destroy() end

    -- Visual feedback on base
    local base = plot:FindFirstChild("Base")
    if base then
        base.Color = Color3.fromRGB(220, 200, 160)
    end

    -- Create all purchase buttons
    local plotCenter = base and base.Position or Vector3.new(0, 0.5, 0)
    for _, equipData in ipairs(TycoonConfig.Equipment) do
        local button = createPurchaseButton(plot, equipData, plotCenter)

        -- Connect server-side ProximityPrompt
        local prompt = button:FindFirstChildOfClass("ProximityPrompt")
        if prompt then
            prompt.Triggered:Connect(function(triggerPlayer)
                if triggerPlayer.UserId ~= player.UserId then return end
                local equipId = button:GetAttribute("EquipmentId")
                if equipId then
                    TycoonManager.handlePurchase(triggerPlayer, equipId)
                end
            end)
        end
    end

    -- Restore previously owned equipment
    local data = DataStoreHandler.getData(player)
    local owned = (data and data.ownedEquipment) or {}

    for _, equipId in ipairs(owned) do
        local equipData = TycoonConfig.EquipmentById[equipId]
        if equipData then
            local offset = TycoonConfig.getEquipmentOffset(equipData.order)
            local model = createEquipmentModel(equipData, plotCenter + offset)
            model.Parent = plot.Equipment
            addCookingPrompt(model, equipData, player)
        end
    end

    updateButtonVisibility(plot, owned)

    -- Start customer spawning if player has tables
    if customerManager then
        customerManager.onPlotClaimed(player, plot)
    end

    Remotes.NotifyPlayer:FireClient(player, "Plot claimed! Start buying equipment!")
    Remotes.PlotClaimed:FireClient(player)
    print("[TycoonManager] " .. player.Name .. " claimed " .. plot.Name)
end

function TycoonManager.handlePurchase(player, equipmentId)
    -- Validate
    local equipData = TycoonConfig.EquipmentById[equipmentId]
    if not equipData then return end

    local plot = playerPlots[player.UserId]
    if not plot then return end

    local data = DataStoreHandler.getData(player)
    if not data then return end

    -- Already owned?
    for _, id in ipairs(data.ownedEquipment) do
        if id == equipmentId then return end
    end

    -- Prerequisite check
    if equipData.order > 1 then
        local prevEquip = TycoonConfig.Equipment[equipData.order - 1]
        if prevEquip then
            local hasPrev = false
            for _, id in ipairs(data.ownedEquipment) do
                if id == prevEquip.id then
                    hasPrev = true
                    break
                end
            end
            if not hasPrev then
                Remotes.NotifyPlayer:FireClient(player, "Buy " .. prevEquip.name .. " first!")
                return
            end
        end
    end

    -- Money check
    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then return end
    local moneyValue = leaderstats:FindFirstChild("Money")
    if not moneyValue then return end

    if moneyValue.Value < equipData.price then
        Remotes.NotifyPlayer:FireClient(player, "Not enough money! Need $" .. equipData.price)
        return
    end

    -- === PURCHASE ===
    moneyValue.Value = moneyValue.Value - equipData.price
    table.insert(data.ownedEquipment, equipmentId)
    data.money = moneyValue.Value

    -- Spawn equipment
    local base = plot:FindFirstChild("Base")
    if base then
        local offset = TycoonConfig.getEquipmentOffset(equipData.order)
        local model = createEquipmentModel(equipData, base.Position + offset)
        model.Parent = plot.Equipment
        addCookingPrompt(model, equipData, player)
    end

    -- Update buttons
    updateButtonVisibility(plot, data.ownedEquipment)

    -- Notify customer manager of new equipment (may unlock more customers)
    if customerManager then
        customerManager.onEquipmentChanged(player)
    end

    -- Notify client
    Remotes.EquipmentPurchased:FireClient(player, equipmentId, moneyValue.Value)
    Remotes.UpdateMoney:FireClient(player, moneyValue.Value)

    print("[TycoonManager] " .. player.Name .. " bought " .. equipData.name)
end

function TycoonManager.handleRebirth(player)
    local data = DataStoreHandler.getData(player)
    if not data then return end

    -- Must complete tycoon
    if not TycoonConfig.isTycoonComplete(data.ownedEquipment) then
        Remotes.NotifyPlayer:FireClient(player, "Complete your tycoon to rebirth!")
        return
    end

    -- Rebirth cost
    local nextRebirth = data.rebirths + 1
    local cost = TycoonConfig.getRebirthCost(nextRebirth)

    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then return end
    local moneyValue = leaderstats:FindFirstChild("Money")
    if not moneyValue then return end

    if moneyValue.Value < cost then
        Remotes.NotifyPlayer:FireClient(player, "Need $" .. cost .. " to rebirth!")
        return
    end

    -- === REBIRTH ===
    data.rebirths = nextRebirth
    data.money = 100
    data.ownedEquipment = {}
    data.hiredStaff = {}

    moneyValue.Value = 100
    leaderstats.Rebirths.Value = nextRebirth

    -- Clear plot equipment
    local plot = playerPlots[player.UserId]
    if plot then
        local equipment = plot:FindFirstChild("Equipment")
        if equipment then equipment:ClearAllChildren() end
        updateButtonVisibility(plot, {})
    end

    local multiplier = TycoonConfig.getRebirthMultiplier(nextRebirth)
    Remotes.RebirthComplete:FireClient(player, nextRebirth, multiplier)
    Remotes.NotifyPlayer:FireClient(player,
        "REBIRTH " .. nextRebirth .. "! Income multiplier: " .. multiplier .. "x")

    print("[TycoonManager] " .. player.Name .. " rebirthed to level " .. nextRebirth)
end

function TycoonManager.onPlayerLeft(player)
    local plot = playerPlots[player.UserId]
    if not plot then return end

    -- Clear ownership
    local ownerId = plot:FindFirstChild("OwnerId")
    if ownerId then ownerId.Value = 0 end

    -- Clear spawned objects
    local equipment = plot:FindFirstChild("Equipment")
    if equipment then equipment:ClearAllChildren() end
    local buttons = plot:FindFirstChild("Buttons")
    if buttons then buttons:ClearAllChildren() end

    -- Restore base color
    local base = plot:FindFirstChild("Base")
    if base then
        base.Color = Color3.fromRGB(200, 170, 130)
    end

    -- Recreate claim button
    if base then
        local half = TycoonConfig.PLOT_SIZE / 2
        local index = tonumber(plot.Name:match("%d+")) or 0

        local claimPart = Instance.new("Part")
        claimPart.Name = "ClaimButton"
        claimPart.Size = Vector3.new(6, 6, 6)
        claimPart.Position = base.Position + Vector3.new(0, 4, -(half + 6))
        claimPart.Anchored = true
        claimPart.CanCollide = false
        claimPart.Shape = Enum.PartType.Ball
        claimPart.Material = Enum.Material.Neon
        claimPart.Color = Color3.fromRGB(0, 255, 100)
        claimPart.Parent = plot

        local prompt = Instance.new("ProximityPrompt")
        prompt.ActionText = "Claim"
        prompt.ObjectText = "Restaurant Plot #" .. index
        prompt.HoldDuration = 0.5
        prompt.MaxActivationDistance = 15
        prompt.Parent = claimPart

        prompt.Triggered:Connect(function(triggerPlayer)
            TycoonManager.claimPlot(triggerPlayer, plot)
        end)
    end

    -- Clear tracking
    plotOwners[plot.Name] = nil
    playerPlots[player.UserId] = nil
    TycoonManager.cleanupCooking(player.UserId)

    -- Notify customer manager
    if customerManager then
        customerManager.onPlayerLeft(player)
    end

    print("[TycoonManager] Cleaned up " .. plot.Name)
end

function TycoonManager.getPlayerPlot(player)
    return playerPlots[player.UserId]
end

function TycoonManager.getOwnedEquipment(player)
    local data = DataStoreHandler.getData(player)
    if data then return data.ownedEquipment end
    return {}
end

-- ============================================================
-- COOKING SYSTEM
-- ============================================================

function TycoonManager.handleCook(player, equipmentId)
    local userId = player.UserId
    local plot = playerPlots[userId]
    if not plot then return end

    local data = DataStoreHandler.getData(player)
    if not data then return end

    -- Check player owns this equipment
    local ownsEquip = false
    for _, id in ipairs(data.ownedEquipment) do
        if id == equipmentId then
            ownsEquip = true
            break
        end
    end
    if not ownsEquip then return end

    -- Check not already cooking on this equipment
    if not cookingState[userId] then
        cookingState[userId] = {}
    end
    if cookingState[userId][equipmentId] then
        Remotes.NotifyPlayer:FireClient(player, "Already cooking here!")
        return
    end

    -- Get available foods for this equipment
    local foods = FoodMenu.ByEquipment[equipmentId]
    if not foods or #foods == 0 then return end

    -- Pick the food (cycle through via CookPrompt attribute)
    local equipment = plot.Equipment:FindFirstChild(equipmentId)
    if not equipment or not equipment.PrimaryPart then return end

    local prompt = equipment.PrimaryPart:FindFirstChild("CookPrompt")
    local foodIndex = 1
    if prompt then
        foodIndex = prompt:GetAttribute("FoodIndex") or 1
    end
    local food = foods[((foodIndex - 1) % #foods) + 1]

    -- Start cooking
    cookingState[userId][equipmentId] = {
        foodId = food.id,
        startTime = tick(),
        cookTime = food.cookTime,
    }

    -- Notify client
    Remotes.CookStarted:FireClient(player, equipmentId, food.id, food.name, food.cookTime)

    -- Visual: add a small colored part on top of equipment to show cooking
    local cookVisual = Instance.new("Part")
    cookVisual.Name = "CookingFood"
    cookVisual.Size = Vector3.new(1.5, 0.8, 1.5)
    cookVisual.Position = equipment.PrimaryPart.Position + Vector3.new(0, 3, 0)
    cookVisual.Anchored = true
    cookVisual.Material = Enum.Material.SmoothPlastic
    cookVisual.Color = food.color
    cookVisual.CanCollide = false
    cookVisual.Parent = equipment

    -- Disable cook prompt while cooking
    if prompt then prompt.Enabled = false end

    -- Cooking timer
    task.spawn(function()
        task.wait(food.cookTime)

        -- Check still valid
        if not cookingState[userId] or not cookingState[userId][equipmentId] then
            if cookVisual and cookVisual.Parent then cookVisual:Destroy() end
            return
        end

        -- Cooking complete - change visual to show ready
        if cookVisual and cookVisual.Parent then
            cookVisual.Material = Enum.Material.Neon
        end

        -- Add pickup prompt
        if equipment and equipment.PrimaryPart then
            local pickupPrompt = Instance.new("ProximityPrompt")
            pickupPrompt.Name = "PickupPrompt"
            pickupPrompt.ActionText = "Pick Up " .. food.name
            pickupPrompt.ObjectText = "Ready!"
            pickupPrompt.HoldDuration = 0.2
            pickupPrompt.MaxActivationDistance = 8
            pickupPrompt.Parent = equipment.PrimaryPart

            pickupPrompt.Triggered:Connect(function(triggerPlayer)
                if triggerPlayer.UserId ~= userId then return end
                -- Remove cooking state
                if cookingState[userId] then
                    cookingState[userId][equipmentId] = nil
                end
                -- Clean up visuals
                if cookVisual and cookVisual.Parent then cookVisual:Destroy() end
                pickupPrompt:Destroy()
                -- Re-enable cook prompt
                if prompt then prompt.Enabled = true end
                -- Give player the food to serve
                TycoonManager.handlePickup(triggerPlayer, food)
            end)
        end

        Remotes.CookComplete:FireClient(player, equipmentId, food.id, food.name)
    end)
end

function TycoonManager.handlePickup(player, food)
    local userId = player.UserId
    local plot = playerPlots[userId]
    if not plot then return end

    -- Check if there's a waiting customer
    if customerManager then
        local served, satisfactionMult, satisfactionLabel = customerManager.tryServeCustomer(player, food.id)
        if served then
            -- Apply rebirth multiplier AND satisfaction multiplier
            local data = DataStoreHandler.getData(player)
            local multiplier = 1
            if data then
                multiplier = TycoonConfig.getRebirthMultiplier(data.rebirths)
            end
            satisfactionMult = satisfactionMult or 1.0
            local earnings = math.floor(food.sellPrice * multiplier * satisfactionMult)

            local leaderstats = player:FindFirstChild("leaderstats")
            if leaderstats then
                local moneyValue = leaderstats:FindFirstChild("Money")
                if moneyValue then
                    moneyValue.Value = moneyValue.Value + earnings
                    if data then
                        data.money = moneyValue.Value
                        data.totalEarned = (data.totalEarned or 0) + earnings
                    end
                    Remotes.UpdateMoney:FireClient(player, moneyValue.Value, earnings)
                end
            end

            local bonusText = ""
            if satisfactionMult > 1 then
                bonusText = " (SPEED BONUS!)"
            elseif satisfactionMult < 1 then
                bonusText = " (slow penalty)"
            end
            Remotes.FoodServed:FireClient(player, food.name, earnings)
            if bonusText ~= "" then
                Remotes.NotifyPlayer:FireClient(player, (satisfactionLabel or "") .. bonusText)
            end
            return
        end
    end

    -- No customer waiting - just give a small bonus
    local data = DataStoreHandler.getData(player)
    local smallBonus = math.floor(food.sellPrice * 0.3)
    local leaderstats = player:FindFirstChild("leaderstats")
    if leaderstats then
        local moneyValue = leaderstats:FindFirstChild("Money")
        if moneyValue then
            moneyValue.Value = moneyValue.Value + smallBonus
            if data then
                data.money = moneyValue.Value
            end
            Remotes.UpdateMoney:FireClient(player, moneyValue.Value, smallBonus)
        end
    end

    Remotes.NotifyPlayer:FireClient(player, "No customer waiting. Sold " .. food.name .. " for $" .. smallBonus)
end

-- Cycle food selection on equipment
function TycoonManager.handleCycleCook(player, equipmentId)
    local userId = player.UserId
    local plot = playerPlots[userId]
    if not plot then return end

    -- Already cooking? Can't switch
    if cookingState[userId] and cookingState[userId][equipmentId] then return end

    local foods = FoodMenu.ByEquipment[equipmentId]
    if not foods or #foods <= 1 then return end

    local equipment = plot.Equipment:FindFirstChild(equipmentId)
    if not equipment or not equipment.PrimaryPart then return end

    local prompt = equipment.PrimaryPart:FindFirstChild("CookPrompt")
    if not prompt then return end

    local current = prompt:GetAttribute("FoodIndex") or 1
    local next = (current % #foods) + 1
    prompt:SetAttribute("FoodIndex", next)
    prompt.ActionText = "Cook " .. foods[next].name
end

-- Clean up cooking state on player leave
function TycoonManager.cleanupCooking(userId)
    cookingState[userId] = nil
end

return TycoonManager
