--[[
    ModelBuilder - Creates recognizable 3D restaurant models from Parts
    Place in: ServerScriptService > Server (ModuleScript)
    
    Each equipment item gets a unique multi-part model built from
    basic Roblox Parts (blocks, cylinders, wedges). No external assets needed.
    
    Custom models: Place .rbxm files in assets/models/ (synced to
    ReplicatedStorage.Models via Rojo). Files named by equipment id
    (e.g. counter.rbxm) will override the procedural builder.
    
    Toolbox models: Configure asset IDs in MeshModelConfig.lua.
    Models are loaded via InsertService, sanitized (scripts removed),
    scaled to fit, and cached. Falls back to Part builders on failure.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")

local MeshModelConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MeshModelConfig"))

local ModelBuilder = {}

-- Folder where custom .rbxm models are synced by Rojo
local customModelsFolder = ReplicatedStorage:FindFirstChild("Models")

-- Cache for loaded Toolbox models (template clones)
local modelCache = {}
-- Cache for loaded Toolbox asset packs (avoids re-downloading the same pack)
local assetPackCache = {}

-- ============================================================
-- HELPERS
-- ============================================================

local function makePart(parent, name, size, offset, color, material, shape)
    local p = Instance.new("Part")
    p.Name = name or "Part"
    p.Size = size
    p.CFrame = CFrame.new(offset)
    p.Anchored = true
    p.CanCollide = true
    p.Material = material or Enum.Material.SmoothPlastic
    p.Color = color or Color3.fromRGB(200, 200, 200)
    if shape then p.Shape = shape end
    p.Parent = parent
    return p
end

local function makeWeld(parent, p0, p1)
    local w = Instance.new("WeldConstraint")
    w.Part0 = p0
    w.Part1 = p1
    w.Parent = parent
    return w
end

local function addLabel(model, text, offsetY)
    local primary = model.PrimaryPart
    if not primary then return end
    
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.new(0, 140, 0, 28)
    billboard.StudsOffset = Vector3.new(0, offsetY or 4, 0)
    billboard.AlwaysOnTop = false
    billboard.Parent = primary

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundColor3 = Color3.new(0, 0, 0)
    label.BackgroundTransparency = 0.4
    label.TextColor3 = Color3.new(1, 1, 1)
    label.Text = text
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = billboard

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 4)
    corner.Parent = label
end

-- ============================================================
-- TOOLBOX MODEL HELPERS
-- ============================================================

-- Remove all scripts from a model for security (free models often contain scripts)
local function sanitizeModel(model)
    for _, desc in ipairs(model:GetDescendants()) do
        if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("ModuleScript") then
            desc:Destroy()
        end
    end
end

-- Scale a model to fit within targetSize bounding box
local function scaleModel(model, targetSize)
    local _, currentSize = model:GetBoundingBox()
    if currentSize.Magnitude < 0.01 then return end

    -- Compute ratio needed per axis, use smallest to fit within bounds
    local scaleX = targetSize.X / math.max(currentSize.X, 0.01)
    local scaleY = targetSize.Y / math.max(currentSize.Y, 0.01)
    local scaleZ = targetSize.Z / math.max(currentSize.Z, 0.01)
    local ratio = math.min(scaleX, scaleY, scaleZ)

    if ratio > 0.01 and math.abs(ratio - 1) > 0.05 then
        -- ScaleTo is absolute relative to original size, so multiply with current scale
        local currentScale = model:GetScale()
        model:ScaleTo(currentScale * ratio)
    end
end

-- Inject transparent Seat objects for dining items
local function injectSeats(model, seatOffsets)
    if not seatOffsets or #seatOffsets == 0 then return end
    local primary = model.PrimaryPart
    if not primary then return end

    for i, offset in ipairs(seatOffsets) do
        local seat = Instance.new("Seat")
        seat.Name = "Seat" .. i
        seat.Size = Vector3.new(2, 0.2, 2)
        seat.CFrame = primary.CFrame + offset
        seat.Anchored = true
        seat.CanCollide = false
        seat.Transparency = 1
        seat.Parent = model
    end
end

-- Ensure model has a valid PrimaryPart
local function ensurePrimaryPart(model)
    if model.PrimaryPart then return end
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then
            model.PrimaryPart = p
            return
        end
    end
end

-- Load a model from Roblox Toolbox via InsertService, with caching
local function loadToolboxModel(equipmentId)
    local config = MeshModelConfig.Models[equipmentId]
    if not config or config.assetId == 0 then
        return nil -- No Toolbox model configured, use fallback
    end

    -- Return cached template clone if available
    if modelCache[equipmentId] then
        local clone = modelCache[equipmentId]:Clone()
        clone.Name = equipmentId
        local _, size = clone:GetBoundingBox()
        return clone, size.Y + 1
    end

    -- Load from Toolbox (or use cached asset pack)
    local assetModel = assetPackCache[config.assetId]
    if not assetModel then
        local success, result = pcall(function()
            return InsertService:LoadAsset(config.assetId)
        end)
        if not success or not result then
            warn("[ModelBuilder] Failed to load Toolbox model for '" .. equipmentId .. "': " .. tostring(result))
            return nil
        end
        assetModel = result
        -- Cache the asset pack for other equipment that share this assetId
        assetPackCache[config.assetId] = assetModel
    end

    -- Extract model: if childName specified, find that specific child in the pack
    local model = nil
    if config.childName then
        -- Search recursively for the named child (packs may nest models)
        local function findChild(parent, name)
            local direct = parent:FindFirstChild(name)
            if direct then return direct end
            local nameLower = string.lower(name)
            for _, desc in ipairs(parent:GetDescendants()) do
                if string.lower(desc.Name) == nameLower and (desc:IsA("Model") or desc:IsA("BasePart")) then
                    return desc
                end
            end
            return nil
        end
        model = findChild(assetModel, config.childName)
        if not model then
            -- Try partial match
            local nameLower = string.lower(config.childName)
            for _, desc in ipairs(assetModel:GetDescendants()) do
                if (desc:IsA("Model") or desc:IsA("BasePart")) and string.find(string.lower(desc.Name), nameLower, 1, true) then
                    model = desc
                    break
                end
            end
        end
        if not model then
            warn("[ModelBuilder] Could not find child '" .. config.childName .. "' in asset " .. config.assetId .. " for '" .. equipmentId .. "'")
            return nil
        end
        model = model:Clone() -- Clone so the pack stays intact for others
    else
        -- No childName: take the first Model or BasePart child
        for _, child in ipairs(assetModel:GetChildren()) do
            if child:IsA("Model") or child:IsA("BasePart") then
                model = child:Clone()
                break
            end
        end
    end

    if not model then
        warn("[ModelBuilder] Toolbox asset " .. config.assetId .. " contained no Model for '" .. equipmentId .. "'")
        return nil
    end

    -- Wrap loose BasePart in a Model
    if model:IsA("BasePart") and not model:IsA("Model") then
        local wrapper = Instance.new("Model")
        wrapper.Name = equipmentId
        model.Parent = wrapper
        wrapper.PrimaryPart = model
        model = wrapper
    end

    model.Name = equipmentId
    model.Parent = nil -- Detach from wrapper

    -- Security: strip all scripts
    sanitizeModel(model)

    -- Ensure PrimaryPart is set
    ensurePrimaryPart(model)

    -- Scale to target size
    scaleModel(model, config.targetSize)

    -- Apply rotation if configured
    if config.rotation and config.rotation ~= 0 and model.PrimaryPart then
        local pivot = model:GetPivot()
        model:PivotTo(pivot * CFrame.Angles(0, math.rad(config.rotation), 0))
    end

    -- Inject seats for dining items
    injectSeats(model, config.seatOffsets)

    -- Cache a template clone for future use
    local template = model:Clone()
    template.Parent = nil
    modelCache[equipmentId] = template

    local _, size = model:GetBoundingBox()
    return model, size.Y + 1
end

-- ============================================================
-- TIER 1 BUILDERS
-- ============================================================

local builders = {}

-- Counter: brown countertop with front panel + back splash + details
builders["counter"] = function()
    local model = Instance.new("Model")
    model.Name = "counter"
    -- Countertop
    local top = makePart(model, "Top", Vector3.new(6, 0.5, 3), Vector3.zero, Color3.fromRGB(160, 110, 60), Enum.Material.Wood)
    -- Front panel
    makePart(model, "Front", Vector3.new(6, 3, 0.4), Vector3.new(0, -1.75, -1.3), Color3.fromRGB(140, 95, 50), Enum.Material.Wood)
    -- Back splash
    makePart(model, "BackSplash", Vector3.new(6, 2, 0.3), Vector3.new(0, 1.2, 1.35), Color3.fromRGB(230, 225, 215), Enum.Material.Marble)
    -- Legs
    makePart(model, "LegFL", Vector3.new(0.4, 3, 0.4), Vector3.new(-2.5, -1.75, 1), Color3.fromRGB(120, 80, 40), Enum.Material.Wood)
    makePart(model, "LegFR", Vector3.new(0.4, 3, 0.4), Vector3.new(2.5, -1.75, 1), Color3.fromRGB(120, 80, 40), Enum.Material.Wood)
    -- Front edge trim
    makePart(model, "EdgeTrim", Vector3.new(6, 0.15, 0.15), Vector3.new(0, -0.15, -1.5), Color3.fromRGB(100, 65, 30), Enum.Material.Wood)
    -- Knife block
    local kb = makePart(model, "KnifeBlock", Vector3.new(0.6, 1, 0.4), Vector3.new(-2, 0.7, 0.3), Color3.fromRGB(90, 55, 25), Enum.Material.Wood)
    kb.CanCollide = false
    -- Cutting board
    local cb = makePart(model, "CuttingBoard", Vector3.new(1.5, 0.1, 1), Vector3.new(1, 0.3, 0), Color3.fromRGB(190, 160, 100), Enum.Material.Wood)
    cb.CanCollide = false
    -- Napkin holder
    local nh = makePart(model, "NapkinHolder", Vector3.new(0.4, 0.5, 0.3), Vector3.new(2.2, 0.5, 0.5), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
    nh.CanCollide = false

    -- ★ Coffee Machine — sleek espresso machine on the counter
    -- Main body (tall dark metal housing)
    local cmBody = makePart(model, "CoffeeMachineBody", Vector3.new(1.6, 2.2, 1.2), Vector3.new(-0.5, 1.35, 0.4), Color3.fromRGB(35, 35, 40), Enum.Material.Metal)
    cmBody.CanCollide = false
    -- Top dome (rounded cap)
    local cmDome = makePart(model, "CoffeeMachineDome", Vector3.new(1.4, 0.5, 1.0), Vector3.new(-0.5, 2.55, 0.4), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, Enum.PartType.Cylinder)
    cmDome.CanCollide = false
    -- Chrome front panel
    local cmPanel = makePart(model, "CoffeeMachinePanel", Vector3.new(1.2, 1.2, 0.1), Vector3.new(-0.5, 1.5, -0.25), Color3.fromRGB(180, 180, 190), Enum.Material.Metal)
    cmPanel.CanCollide = false
    -- Small display screen (neon glow)
    local cmScreen = makePart(model, "CoffeeMachineScreen", Vector3.new(0.7, 0.35, 0.05), Vector3.new(-0.5, 2.0, -0.3), Color3.fromRGB(60, 200, 255), Enum.Material.Neon)
    cmScreen.CanCollide = false
    -- Drip tray (chrome)
    local cmTray = makePart(model, "CoffeeMachineTray", Vector3.new(1.0, 0.08, 0.6), Vector3.new(-0.5, 0.3, -0.1), Color3.fromRGB(160, 160, 170), Enum.Material.Metal)
    cmTray.CanCollide = false
    -- Drip grate (dark grid)
    local cmGrate = makePart(model, "CoffeeMachineGrate", Vector3.new(0.8, 0.05, 0.4), Vector3.new(-0.5, 0.35, -0.1), Color3.fromRGB(50, 50, 55), Enum.Material.DiamondPlate)
    cmGrate.CanCollide = false
    -- Group head / spout (where coffee comes out)
    local cmSpout = makePart(model, "CoffeeMachineSpout", Vector3.new(0.3, 0.5, 0.3), Vector3.new(-0.5, 0.85, -0.1), Color3.fromRGB(150, 150, 155), Enum.Material.Metal, Enum.PartType.Cylinder)
    cmSpout.CanCollide = false
    -- Steam wand (thin rod on the side)
    local cmWand = makePart(model, "CoffeeMachineWand", Vector3.new(0.1, 1.0, 0.1), Vector3.new(0.15, 0.9, 0.0), Color3.fromRGB(190, 190, 195), Enum.Material.Metal, Enum.PartType.Cylinder)
    cmWand.CanCollide = false
    -- Portafilter handle (wooden knob on front)
    local cmHandle = makePart(model, "CoffeeMachineHandle", Vector3.new(0.5, 0.15, 0.15), Vector3.new(-0.5, 0.65, -0.35), Color3.fromRGB(130, 80, 35), Enum.Material.Wood, Enum.PartType.Cylinder)
    cmHandle.CanCollide = false
    -- Two small buttons (chrome dots)
    local cmBtn1 = makePart(model, "CoffeeMachineBtn1", Vector3.new(0.15, 0.15, 0.06), Vector3.new(-0.8, 1.65, -0.3), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, Enum.PartType.Ball)
    cmBtn1.CanCollide = false
    local cmBtn2 = makePart(model, "CoffeeMachineBtn2", Vector3.new(0.15, 0.15, 0.06), Vector3.new(-0.2, 1.65, -0.3), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, Enum.PartType.Ball)
    cmBtn2.CanCollide = false
    -- Power indicator light (subtle red neon)
    local cmLight = makePart(model, "CoffeeMachineLight", Vector3.new(0.1, 0.1, 0.05), Vector3.new(-0.5, 1.3, -0.3), Color3.fromRGB(255, 50, 30), Enum.Material.Neon, Enum.PartType.Ball)
    cmLight.CanCollide = false
    -- Coffee cup sitting on the drip tray
    local cmCup = makePart(model, "CoffeeCup", Vector3.new(0.4, 0.5, 0.4), Vector3.new(-0.5, 0.6, -0.1), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
    cmCup.CanCollide = false
    -- Cup handle (tiny detail)
    local cmCupH = makePart(model, "CoffeeCupHandle", Vector3.new(0.08, 0.25, 0.2), Vector3.new(-0.25, 0.6, -0.1), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic)
    cmCupH.CanCollide = false

    model.PrimaryPart = top
    return model, 3.5
end

-- Cash Register: box with screen + buttons + receipt slot + drawer handle
builders["cash_register"] = function()
    local model = Instance.new("Model")
    model.Name = "cash_register"
    -- Base/drawer
    local base = makePart(model, "Base", Vector3.new(3, 1.5, 2.5), Vector3.zero, Color3.fromRGB(80, 80, 90), Enum.Material.Metal)
    -- Screen (tilted look via thin part)
    makePart(model, "Screen", Vector3.new(2.2, 1.8, 0.2), Vector3.new(0, 1.5, -0.4), Color3.fromRGB(40, 40, 40), Enum.Material.Glass)
    -- Screen glow (brighter)
    makePart(model, "Display", Vector3.new(1.8, 1.2, 0.1), Vector3.new(0, 1.5, -0.55), Color3.fromRGB(80, 240, 120), Enum.Material.Neon)
    -- Button pad
    makePart(model, "Buttons", Vector3.new(2, 0.15, 1.2), Vector3.new(0, 0.85, 0.4), Color3.fromRGB(60, 60, 65), Enum.Material.SmoothPlastic)
    -- Individual button rows (detail)
    for i = -1, 1 do
        local btn = makePart(model, "BtnRow" .. i, Vector3.new(0.4, 0.08, 0.25), Vector3.new(i * 0.5, 0.95, 0.4), Color3.fromRGB(230, 230, 235), Enum.Material.SmoothPlastic)
        btn.CanCollide = false
    end
    -- Receipt printer slit
    local slit = makePart(model, "ReceiptSlit", Vector3.new(1.2, 0.08, 0.1), Vector3.new(0, 0.5, -1.27), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic)
    slit.CanCollide = false
    -- Drawer handle
    local handle = makePart(model, "DrawerHandle", Vector3.new(1, 0.15, 0.15), Vector3.new(0, -0.2, -1.3), Color3.fromRGB(190, 190, 195), Enum.Material.Metal, Enum.PartType.Cylinder)
    handle.CanCollide = false
    model.PrimaryPart = base
    return model, 3
end

-- Small Table 1: round cafe table + 2 solid chairs
builders["small_table_1"] = function()
    local model = Instance.new("Model")
    model.Name = "small_table_1"

    local woodDark = Color3.fromRGB(110, 70, 40)
    local woodMed = Color3.fromRGB(145, 100, 60)
    local woodLight = Color3.fromRGB(175, 135, 85)
    local cushionCol = Color3.fromRGB(155, 45, 40)

    -- Table top (round)
    local top = makePart(model, "Top", Vector3.new(4, 0.35, 4), Vector3.zero, woodLight, Enum.Material.Wood, Enum.PartType.Cylinder)
    -- Table pedestal
    makePart(model, "Pedestal", Vector3.new(1.2, 2.6, 1.2), Vector3.new(0, -1.5, 0), woodMed, Enum.Material.Wood, Enum.PartType.Cylinder)
    -- Pedestal foot
    makePart(model, "PedFoot", Vector3.new(2.5, 0.3, 2.5), Vector3.new(0, -2.85, 0), woodDark, Enum.Material.Wood, Enum.PartType.Cylinder)

    -- Chair builder: solid chunky chairs
    local function makeChair(prefix, cx, cz, bx, bz)
        -- Seat (thick slab)
        makePart(model, prefix .. "Seat", Vector3.new(2, 0.35, 2), Vector3.new(cx, -0.85, cz), woodMed, Enum.Material.Wood)
        -- Cushion
        local cush = makePart(model, prefix .. "Cush", Vector3.new(1.7, 0.2, 1.7), Vector3.new(cx, -0.6, cz), cushionCol, Enum.Material.Fabric)
        cush.CanCollide = false
        -- 4 chunky legs
        for _, lp in ipairs({{-0.7, -0.7}, {0.7, -0.7}, {-0.7, 0.7}, {0.7, 0.7}}) do
            makePart(model, prefix .. "Leg", Vector3.new(0.35, 1.8, 0.35), Vector3.new(cx + lp[1], -1.9, cz + lp[2]), woodDark, Enum.Material.Wood)
        end
        -- Solid backrest (one thick board)
        makePart(model, prefix .. "Back", Vector3.new(2, 1.8, 0.35), Vector3.new(bx, 0.4, bz), woodDark, Enum.Material.Wood)
    end

    makeChair("C1", 0, 3.5, 0, 4.35)    -- back
    makeChair("C2", 0, -3.5, 0, -4.35)  -- front

    -- Seat objects for customers to sit on
    local seat1 = Instance.new("Seat")
    seat1.Name = "Seat1"
    seat1.Size = Vector3.new(1.7, 0.2, 1.7)
    seat1.Position = Vector3.new(0, -0.6, 3.5)
    seat1.Anchored = true
    seat1.Transparency = 1
    seat1.CanCollide = false
    seat1.Parent = model

    model.PrimaryPart = top
    return model, 3.5
end

-- Stove: gray box with 4 burner cylinders + knobs + vent hood
builders["stove"] = function()
    local model = Instance.new("Model")
    model.Name = "stove"
    local body = makePart(model, "Body", Vector3.new(4, 3.5, 3), Vector3.zero, Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    -- Burners with orange rings
    for _, pos in ipairs({{-0.8, 1.85, -0.6}, {0.8, 1.85, -0.6}, {-0.8, 1.85, 0.6}, {0.8, 1.85, 0.6}}) do
        makePart(model, "Burner", Vector3.new(1.2, 0.15, 1.2), Vector3.new(pos[1], pos[2], pos[3]), Color3.fromRGB(30, 30, 30), Enum.Material.Metal, Enum.PartType.Cylinder)
        local ring = makePart(model, "BurnerRing", Vector3.new(1, 0.08, 1), Vector3.new(pos[1], pos[2] + 0.1, pos[3]), Color3.fromRGB(255, 120, 30), Enum.Material.Neon, Enum.PartType.Cylinder)
        ring.CanCollide = false
    end
    -- Oven door
    makePart(model, "Door", Vector3.new(3.2, 1.5, 0.15), Vector3.new(0, -0.5, -1.55), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
    -- Handle
    makePart(model, "Handle", Vector3.new(2, 0.15, 0.15), Vector3.new(0, 0.35, -1.6), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
    -- Control knobs (front panel)
    for i = -1, 1 do
        local knob = makePart(model, "Knob" .. i, Vector3.new(0.35, 0.35, 0.15), Vector3.new(i * 1, 1.2, -1.55), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
        knob.CanCollide = false
    end
    -- Vent hood above
    makePart(model, "VentHood", Vector3.new(4.5, 0.4, 3.2), Vector3.new(0, 3.5, 0), Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
    makePart(model, "VentChimney", Vector3.new(1.5, 2, 0.8), Vector3.new(0, 4.7, 0.5), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
    model.PrimaryPart = body
    return model, 4
end

-- Refrigerator: tall white box with handle + ice dispenser + details
builders["fridge"] = function()
    local model = Instance.new("Model")
    model.Name = "fridge"
    local body = makePart(model, "Body", Vector3.new(3.5, 6, 3), Vector3.zero, Color3.fromRGB(240, 240, 245), Enum.Material.SmoothPlastic)
    -- Upper door (freezer)
    makePart(model, "FreezerDoor", Vector3.new(3.3, 1.8, 0.15), Vector3.new(0, 1.8, -1.55), Color3.fromRGB(230, 230, 240), Enum.Material.SmoothPlastic)
    -- Lower door (fridge)
    makePart(model, "FridgeDoor", Vector3.new(3.3, 3.8, 0.15), Vector3.new(0, -0.8, -1.55), Color3.fromRGB(232, 232, 240), Enum.Material.SmoothPlastic)
    -- Gap between doors
    makePart(model, "DoorGap", Vector3.new(3.3, 0.12, 0.2), Vector3.new(0, 0.85, -1.55), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    -- Handles
    local h1 = makePart(model, "HandleUpper", Vector3.new(0.2, 1.2, 0.2), Vector3.new(1, 1.8, -1.65), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    h1.CanCollide = false
    local h2 = makePart(model, "HandleLower", Vector3.new(0.2, 1.5, 0.2), Vector3.new(1, -0.3, -1.65), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    h2.CanCollide = false
    -- Ice/water dispenser (on upper door)
    local disp = makePart(model, "Dispenser", Vector3.new(1.2, 1, 0.15), Vector3.new(-0.5, 1.8, -1.7), Color3.fromRGB(60, 60, 65), Enum.Material.SmoothPlastic)
    disp.CanCollide = false
    -- Dispenser button
    local btn = makePart(model, "DispBtn", Vector3.new(0.3, 0.3, 0.08), Vector3.new(-0.5, 2.1, -1.8), Color3.fromRGB(100, 180, 255), Enum.Material.Neon)
    btn.CanCollide = false
    -- Brand logo area
    local logo = makePart(model, "Logo", Vector3.new(1.5, 0.4, 0.05), Vector3.new(0, -2.2, -1.58), Color3.fromRGB(180, 180, 190), Enum.Material.Metal)
    logo.CanCollide = false
    model.PrimaryPart = body
    return model, 5
end

-- Sink: counter with basin depression
builders["sink"] = function()
    local model = Instance.new("Model")
    model.Name = "sink"
    local counter = makePart(model, "Counter", Vector3.new(4, 0.5, 3), Vector3.zero, Color3.fromRGB(200, 200, 205), Enum.Material.Marble)
    -- Basin (darker inset)
    makePart(model, "Basin", Vector3.new(2.5, 0.4, 1.8), Vector3.new(0, -0.15, 0), Color3.fromRGB(170, 170, 180), Enum.Material.Metal)
    -- Faucet
    makePart(model, "FaucetBase", Vector3.new(0.3, 1.5, 0.3), Vector3.new(0, 0.9, -1.1), Color3.fromRGB(190, 190, 200), Enum.Material.Metal)
    makePart(model, "FaucetSpout", Vector3.new(0.2, 0.2, 1), Vector3.new(0, 1.6, -0.6), Color3.fromRGB(190, 190, 200), Enum.Material.Metal)
    -- Cabinet below
    makePart(model, "Cabinet", Vector3.new(3.8, 2.5, 2.8), Vector3.new(0, -1.5, 0), Color3.fromRGB(160, 110, 60), Enum.Material.Wood)
    model.PrimaryPart = counter
    return model, 3.5
end

-- Small Table 2: square table with cloth + 2 solid chairs (side-facing)
builders["small_table_2"] = function()
    local model = Instance.new("Model")
    model.Name = "small_table_2"

    local woodDark = Color3.fromRGB(80, 50, 30)
    local woodMed = Color3.fromRGB(120, 80, 45)
    local cushionCol = Color3.fromRGB(45, 80, 130)

    -- Table top (square)
    local top = makePart(model, "Top", Vector3.new(4, 0.35, 3.5), Vector3.zero, woodMed, Enum.Material.Wood)
    -- Tablecloth
    local cloth = makePart(model, "Cloth", Vector3.new(3.6, 0.06, 3.1), Vector3.new(0, 0.2, 0), Color3.fromRGB(245, 242, 235), Enum.Material.Fabric)
    cloth.CanCollide = false
    -- 4 thick table legs
    for _, lp in ipairs({{-1.6, -1.4}, {1.6, -1.4}, {-1.6, 1.4}, {1.6, 1.4}}) do
        makePart(model, "TLeg", Vector3.new(0.4, 2.6, 0.4), Vector3.new(lp[1], -1.5, lp[2]), woodDark, Enum.Material.Wood)
    end
    -- Plate
    local plate = makePart(model, "Plate", Vector3.new(1, 0.06, 1), Vector3.new(0, 0.25, 0), Color3.fromRGB(245, 245, 250), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
    plate.CanCollide = false

    -- Solid chairs (side-facing)
    local function makeChair(prefix, cx, cz, bx, bz)
        -- Seat slab
        makePart(model, prefix .. "Seat", Vector3.new(2, 0.35, 2), Vector3.new(cx, -0.85, cz), woodMed, Enum.Material.Wood)
        -- Cushion
        local cush = makePart(model, prefix .. "Cush", Vector3.new(1.7, 0.2, 1.7), Vector3.new(cx, -0.6, cz), cushionCol, Enum.Material.Fabric)
        cush.CanCollide = false
        -- 4 legs
        for _, lp in ipairs({{-0.7, -0.7}, {0.7, -0.7}, {-0.7, 0.7}, {0.7, 0.7}}) do
            makePart(model, prefix .. "Leg", Vector3.new(0.35, 1.8, 0.35), Vector3.new(cx + lp[1], -1.9, cz + lp[2]), woodDark, Enum.Material.Wood)
        end
        -- Solid backrest
        makePart(model, prefix .. "Back", Vector3.new(0.35, 1.8, 2), Vector3.new(bx, 0.4, cz), woodDark, Enum.Material.Wood)
    end

    makeChair("C1", 3.5, 0, 4.35, 0)    -- right
    makeChair("C2", -3.5, 0, -4.35, 0)  -- left

    -- Seat object for customer
    local seat1 = Instance.new("Seat")
    seat1.Name = "Seat1"
    seat1.Size = Vector3.new(1.7, 0.2, 1.7)
    seat1.Position = Vector3.new(3.5, -0.6, 0)
    seat1.Anchored = true
    seat1.Transparency = 1
    seat1.CanCollide = false
    seat1.Parent = model

    model.PrimaryPart = top
    return model, 3.5
end

-- Sandwich Station: deli counter with bread rack, panini press, condiments
builders["sandwich_station"] = function()
    local model = Instance.new("Model")
    model.Name = "sandwich_station"
    -- Main counter
    local counter = makePart(model, "Counter", Vector3.new(6, 0.5, 3.5), Vector3.zero, Color3.fromRGB(220, 200, 170), Enum.Material.Marble)
    -- Front panel (wood)
    makePart(model, "Front", Vector3.new(6, 3, 0.4), Vector3.new(0, -1.75, -1.55), Color3.fromRGB(150, 100, 50), Enum.Material.Wood)
    -- Glass sneeze guard
    local glass = makePart(model, "SneezeGuard", Vector3.new(5.5, 2.5, 0.1), Vector3.new(0, 1.5, -0.5), Color3.fromRGB(180, 220, 240), Enum.Material.Glass)
    glass.Transparency = 0.5
    -- Bread display rack (back)
    makePart(model, "BreadRack", Vector3.new(1.8, 2.5, 0.3), Vector3.new(-1.8, 1.5, 1.4), Color3.fromRGB(120, 80, 40), Enum.Material.Wood)
    -- Bread loaves on rack
    local b1 = makePart(model, "Bread1", Vector3.new(1.2, 0.5, 0.5), Vector3.new(-1.8, 2.3, 1.1), Color3.fromRGB(200, 160, 80), Enum.Material.SmoothPlastic)
    b1.CanCollide = false
    local b2 = makePart(model, "Bread2", Vector3.new(1.2, 0.5, 0.5), Vector3.new(-1.8, 1.6, 1.1), Color3.fromRGB(190, 150, 70), Enum.Material.SmoothPlastic)
    b2.CanCollide = false
    -- Panini press (right side)
    makePart(model, "PressBase", Vector3.new(1.6, 0.4, 1.4), Vector3.new(1.8, 0.45, 0.3), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
    makePart(model, "PressLid", Vector3.new(1.6, 0.3, 1.4), Vector3.new(1.8, 0.85, 0.3), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
    -- Press heat indicator
    local heat = makePart(model, "PressHeat", Vector3.new(0.3, 0.15, 0.15), Vector3.new(2.4, 1.1, -0.3), Color3.fromRGB(255, 60, 20), Enum.Material.Neon)
    heat.CanCollide = false
    -- Ingredient bins (3 colored containers in front area)
    local bin1 = makePart(model, "Bin1", Vector3.new(1.2, 0.6, 0.8), Vector3.new(-1.5, 0.5, -0.1), Color3.fromRGB(60, 160, 50), Enum.Material.SmoothPlastic) -- lettuce
    bin1.CanCollide = false
    local bin2 = makePart(model, "Bin2", Vector3.new(1.2, 0.6, 0.8), Vector3.new(0, 0.5, -0.1), Color3.fromRGB(220, 60, 40), Enum.Material.SmoothPlastic) -- tomato
    bin2.CanCollide = false
    local bin3 = makePart(model, "Bin3", Vector3.new(1.2, 0.6, 0.8), Vector3.new(1.5, 0.5, 0.8), Color3.fromRGB(240, 220, 80), Enum.Material.SmoothPlastic) -- cheese
    bin3.CanCollide = false
    -- Condiment bottles (back shelf)
    for i = 0, 2 do
        local bottle = makePart(model, "Bottle" .. i, Vector3.new(0.25, 0.9, 0.25), Vector3.new(0.8 + i * 0.5, 0.7, 1.2), Color3.fromRGB(200 + i * 20, 50 + i * 40, 30), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
        bottle.CanCollide = false
    end
    -- Cutting board
    local cb = makePart(model, "CuttingBoard", Vector3.new(1.4, 0.1, 1), Vector3.new(-0.3, 0.3, 0.8), Color3.fromRGB(180, 150, 90), Enum.Material.Wood)
    cb.CanCollide = false
    -- Knife on cutting board
    local knife = makePart(model, "Knife", Vector3.new(0.08, 0.06, 0.8), Vector3.new(-0.3, 0.38, 0.8), Color3.fromRGB(200, 200, 210), Enum.Material.Metal)
    knife.CanCollide = false
    model.PrimaryPart = counter
    return model, 3.5
end

-- Salad Bar: refrigerated counter with glass guard, vegetable compartments, ice bed
builders["salad_bar"] = function()
    local model = Instance.new("Model")
    model.Name = "salad_bar"
    -- Main counter body (refrigerated look - light blue tint)
    local body = makePart(model, "Body", Vector3.new(6, 3, 3.5), Vector3.zero, Color3.fromRGB(210, 225, 235), Enum.Material.SmoothPlastic)
    -- Counter top surface
    local top = makePart(model, "Top", Vector3.new(6, 0.3, 3.5), Vector3.new(0, 1.65, 0), Color3.fromRGB(200, 200, 210), Enum.Material.Marble)
    -- Ice bed (visible in top inset area)
    local ice = makePart(model, "IceBed", Vector3.new(5.2, 0.25, 2), Vector3.new(0, 1.55, -0.2), Color3.fromRGB(190, 220, 245), Enum.Material.Ice)
    ice.CanCollide = false
    -- Glass sneeze guard (angled look with tall back piece)
    local guard1 = makePart(model, "GuardFront", Vector3.new(5.6, 2.5, 0.1), Vector3.new(0, 3, -1.2), Color3.fromRGB(180, 220, 240), Enum.Material.Glass)
    guard1.Transparency = 0.5
    local guardTop = makePart(model, "GuardTop", Vector3.new(5.6, 0.1, 1.5), Vector3.new(0, 4.25, -0.45), Color3.fromRGB(180, 220, 240), Enum.Material.Glass)
    guardTop.Transparency = 0.5
    -- Vegetable compartments (6 colorful bins)
    local veggieColors = {
        Color3.fromRGB(60, 170, 50),   -- lettuce (green)
        Color3.fromRGB(220, 50, 40),   -- tomatoes (red)
        Color3.fromRGB(240, 170, 30),  -- corn (yellow)
        Color3.fromRGB(220, 130, 50),  -- carrots (orange)
        Color3.fromRGB(180, 60, 160),  -- beets (purple)
        Color3.fromRGB(240, 240, 230), -- onion (white)
    }
    for i = 1, 6 do
        local x = -2.2 + (i - 1) * 0.88
        local bin = makePart(model, "Veggie" .. i, Vector3.new(0.8, 0.5, 1), Vector3.new(x, 1.95, -0.2), veggieColors[i], Enum.Material.SmoothPlastic)
        bin.CanCollide = false
    end
    -- Dividers between compartments
    for i = 1, 5 do
        local x = -1.76 + (i - 1) * 0.88
        local div = makePart(model, "Divider" .. i, Vector3.new(0.06, 0.6, 1.1), Vector3.new(x, 1.95, -0.2), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
        div.CanCollide = false
    end
    -- Tong holder (right side)
    local tongBase = makePart(model, "TongHolder", Vector3.new(0.5, 0.8, 0.3), Vector3.new(2.5, 2.2, 0.8), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    tongBase.CanCollide = false
    -- Salad bowl display (left side, decorative)
    local bowl = makePart(model, "SaladBowl", Vector3.new(1.2, 0.5, 1.2), Vector3.new(-2.2, 2, 0.8), Color3.fromRGB(240, 240, 245), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
    bowl.CanCollide = false
    -- Leafy salad inside bowl
    local salad = makePart(model, "SaladLeaves", Vector3.new(1, 0.3, 1), Vector3.new(-2.2, 2.3, 0.8), Color3.fromRGB(80, 180, 60), Enum.Material.Grass, Enum.PartType.Cylinder)
    salad.CanCollide = false
    -- Front label strip
    local labelStrip = makePart(model, "LabelStrip", Vector3.new(5.8, 0.5, 0.1), Vector3.new(0, 0.5, -1.78), Color3.fromRGB(50, 140, 60), Enum.Material.SmoothPlastic)
    labelStrip.CanCollide = false
    -- "FRESH" text glow
    local freshGlow = makePart(model, "FreshGlow", Vector3.new(2.5, 0.3, 0.05), Vector3.new(0, 0.5, -1.84), Color3.fromRGB(100, 255, 100), Enum.Material.Neon)
    freshGlow.CanCollide = false
    -- Temperature display (small neon)
    local tempDisplay = makePart(model, "TempDisplay", Vector3.new(0.8, 0.4, 0.08), Vector3.new(2.2, 0.5, -1.84), Color3.fromRGB(80, 200, 255), Enum.Material.Neon)
    tempDisplay.CanCollide = false
    model.PrimaryPart = body
    return model, 4.5
end

-- ============================================================
-- TIER 2 BUILDERS
-- ============================================================

-- Oven: large box with glass window door
builders["oven"] = function()
    local model = Instance.new("Model")
    model.Name = "oven"
    local body = makePart(model, "Body", Vector3.new(4, 4, 3.5), Vector3.zero, Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
    -- Glass door
    makePart(model, "Glass", Vector3.new(3, 2.5, 0.15), Vector3.new(0, -0.2, -1.8), Color3.fromRGB(100, 120, 130), Enum.Material.Glass)
    -- Handle
    makePart(model, "Handle", Vector3.new(2.5, 0.2, 0.2), Vector3.new(0, 1.2, -1.85), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
    -- Top surface
    makePart(model, "TopSurface", Vector3.new(4, 0.15, 3.5), Vector3.new(0, 2.05, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
    -- Inner glow (visible through glass)
    makePart(model, "InnerGlow", Vector3.new(2.8, 0.3, 0.1), Vector3.new(0, -1.2, -1.6), Color3.fromRGB(255, 120, 30), Enum.Material.Neon)
    model.PrimaryPart = body
    return model, 4.5
end

-- Grill: dark box with silver grate lines on top
builders["grill"] = function()
    local model = Instance.new("Model")
    model.Name = "grill"
    local body = makePart(model, "Body", Vector3.new(5, 3, 3), Vector3.zero, Color3.fromRGB(45, 45, 50), Enum.Material.Metal)
    -- Grill grates (several thin bars)
    for i = -4, 4, 2 do
        makePart(model, "Grate", Vector3.new(0.12, 0.1, 2.5), Vector3.new(i * 0.25, 1.55, 0), Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
    end
    -- Red heat glow beneath grates
    makePart(model, "HeatGlow", Vector3.new(4.2, 0.1, 2.2), Vector3.new(0, 1.4, 0), Color3.fromRGB(255, 60, 20), Enum.Material.Neon)
    -- Control knobs (front)
    for i = -1, 1 do
        makePart(model, "Knob" .. i, Vector3.new(0.4, 0.4, 0.15), Vector3.new(i * 1, -0.5, -1.55), Color3.fromRGB(200, 200, 200), Enum.Material.Metal, Enum.PartType.Cylinder)
    end
    model.PrimaryPart = body
    return model, 4
end

-- Deep Fryer: box with 2 basket cylinders sticking up
builders["fryer"] = function()
    local model = Instance.new("Model")
    model.Name = "fryer"
    local body = makePart(model, "Body", Vector3.new(3.5, 3, 2.5), Vector3.zero, Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
    -- Oil vats (2 square holes visible)
    makePart(model, "Vat1", Vector3.new(1.2, 0.5, 1.8), Vector3.new(-0.8, 1.3, 0), Color3.fromRGB(200, 170, 50), Enum.Material.SmoothPlastic)
    makePart(model, "Vat2", Vector3.new(1.2, 0.5, 1.8), Vector3.new(0.8, 1.3, 0), Color3.fromRGB(200, 170, 50), Enum.Material.SmoothPlastic)
    -- Basket handles sticking up
    makePart(model, "Handle1", Vector3.new(0.15, 1.5, 0.15), Vector3.new(-0.8, 2.3, 0), Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
    makePart(model, "Handle2", Vector3.new(0.15, 1.5, 0.15), Vector3.new(0.8, 2.3, 0), Color3.fromRGB(160, 160, 165), Enum.Material.Metal)
    model.PrimaryPart = body
    return model, 4.5
end

-- Dining Set: large table + 4 solid chairs
builders["table_set_1"] = function()
    local model = Instance.new("Model")
    model.Name = "table_set_1"

    local woodDark = Color3.fromRGB(100, 65, 35)
    local woodMed = Color3.fromRGB(140, 95, 55)
    local woodLight = Color3.fromRGB(165, 120, 70)
    local cushionCol = Color3.fromRGB(140, 45, 45)

    -- Table top
    local top = makePart(model, "Top", Vector3.new(5, 0.35, 3.5), Vector3.zero, woodLight, Enum.Material.Wood)
    -- 4 thick table legs
    for _, lp in ipairs({{-2.1, -1.4}, {2.1, -1.4}, {-2.1, 1.4}, {2.1, 1.4}}) do
        makePart(model, "TLeg", Vector3.new(0.45, 2.6, 0.45), Vector3.new(lp[1], -1.5, lp[2]), woodDark, Enum.Material.Wood)
    end

    -- 4 chunky chairs around table
    -- Front/back chairs: backrest is along X axis
    for _, d in ipairs({{0, 3.5, "A", 0, 4.35}, {0, -3.5, "B", 0, -4.35}}) do
        local cx, cz, prefix, bx, bz = d[1], d[2], d[3], d[4], d[5]
        makePart(model, prefix .. "Seat", Vector3.new(2, 0.35, 2), Vector3.new(cx, -0.85, cz), woodMed, Enum.Material.Wood)
        local cush = makePart(model, prefix .. "Cush", Vector3.new(1.7, 0.2, 1.7), Vector3.new(cx, -0.6, cz), cushionCol, Enum.Material.Fabric)
        cush.CanCollide = false
        for _, lp in ipairs({{-0.7, -0.7}, {0.7, -0.7}, {-0.7, 0.7}, {0.7, 0.7}}) do
            makePart(model, prefix .. "Leg", Vector3.new(0.35, 1.8, 0.35), Vector3.new(cx + lp[1], -1.9, cz + lp[2]), woodDark, Enum.Material.Wood)
        end
        makePart(model, prefix .. "Back", Vector3.new(2, 1.8, 0.35), Vector3.new(bx, 0.4, bz), woodDark, Enum.Material.Wood)
    end
    -- Side chairs: backrest is along Z axis
    for _, d in ipairs({{3.5, 0, "C", 4.35, 0}, {-3.5, 0, "D", -4.35, 0}}) do
        local cx, cz, prefix, bx, bz = d[1], d[2], d[3], d[4], d[5]
        makePart(model, prefix .. "Seat", Vector3.new(2, 0.35, 2), Vector3.new(cx, -0.85, cz), woodMed, Enum.Material.Wood)
        local cush = makePart(model, prefix .. "Cush", Vector3.new(1.7, 0.2, 1.7), Vector3.new(cx, -0.6, cz), cushionCol, Enum.Material.Fabric)
        cush.CanCollide = false
        for _, lp in ipairs({{-0.7, -0.7}, {0.7, -0.7}, {-0.7, 0.7}, {0.7, 0.7}}) do
            makePart(model, prefix .. "Leg", Vector3.new(0.35, 1.8, 0.35), Vector3.new(cx + lp[1], -1.9, cz + lp[2]), woodDark, Enum.Material.Wood)
        end
        makePart(model, prefix .. "Back", Vector3.new(0.35, 1.8, 2), Vector3.new(bx, 0.4, bz), woodDark, Enum.Material.Wood)
    end

    -- Seat objects for 2 customers
    local seat1 = Instance.new("Seat")
    seat1.Name = "Seat1"
    seat1.Size = Vector3.new(1.7, 0.2, 1.7)
    seat1.Position = Vector3.new(0, -0.6, 3.5)
    seat1.Anchored = true
    seat1.Transparency = 1
    seat1.CanCollide = false
    seat1.Parent = model

    local seat2 = Instance.new("Seat")
    seat2.Name = "Seat2"
    seat2.Size = Vector3.new(1.7, 0.2, 1.7)
    seat2.Position = Vector3.new(0, -0.6, -3.5)
    seat2.Anchored = true
    seat2.Transparency = 1
    seat2.CanCollide = false
    seat2.Parent = model

    model.PrimaryPart = top
    return model, 3.5
end

-- Drinks Machine: tall box with dispensers
builders["drinks_machine"] = function()
    local model = Instance.new("Model")
    model.Name = "drinks_machine"
    local body = makePart(model, "Body", Vector3.new(3, 5, 2.5), Vector3.zero, Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic)
    -- Display panel
    makePart(model, "Panel", Vector3.new(2.2, 2.5, 0.1), Vector3.new(0, 0.5, -1.3), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
    -- 3 dispensers
    for i = -1, 1 do
        makePart(model, "Dispenser" .. i, Vector3.new(0.5, 0.5, 0.3), Vector3.new(i * 0.7, -0.3, -1.35), Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
    end
    -- Drip tray
    makePart(model, "Tray", Vector3.new(2.2, 0.15, 0.8), Vector3.new(0, -1.5, -1.1), Color3.fromRGB(100, 100, 105), Enum.Material.Metal)
    model.PrimaryPart = body
    return model, 5
end

-- Prep Station: stainless steel table with shelf
builders["prep_station"] = function()
    local model = Instance.new("Model")
    model.Name = "prep_station"
    local top = makePart(model, "Top", Vector3.new(5, 0.3, 3), Vector3.zero, Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
    -- Legs
    for _, pos in ipairs({{-2.2, -1.65, -1.2}, {2.2, -1.65, -1.2}, {-2.2, -1.65, 1.2}, {2.2, -1.65, 1.2}}) do
        makePart(model, "Leg", Vector3.new(0.25, 3, 0.25), Vector3.new(pos[1], pos[2], pos[3]), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    end
    -- Lower shelf
    makePart(model, "Shelf", Vector3.new(4.5, 0.2, 2.5), Vector3.new(0, -2.2, 0), Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
    -- Cutting board on top
    makePart(model, "CuttingBoard", Vector3.new(2, 0.15, 1.5), Vector3.new(-1, 0.2, 0), Color3.fromRGB(180, 150, 90), Enum.Material.Wood)
    model.PrimaryPart = top
    return model, 3.5
end

-- Walk-in Freezer: large frosted box
builders["freezer"] = function()
    local model = Instance.new("Model")
    model.Name = "freezer"
    local body = makePart(model, "Body", Vector3.new(6, 7, 5), Vector3.zero, Color3.fromRGB(210, 225, 240), Enum.Material.SmoothPlastic)
    -- Door
    makePart(model, "Door", Vector3.new(3, 6, 0.3), Vector3.new(0, -0.3, -2.65), Color3.fromRGB(190, 210, 230), Enum.Material.Metal)
    -- Handle
    makePart(model, "Handle", Vector3.new(0.2, 1.5, 0.3), Vector3.new(1, 0, -2.85), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    -- Frost effect (subtle neon strip)
    makePart(model, "Frost", Vector3.new(5.5, 0.1, 4.5), Vector3.new(0, 3.45, 0), Color3.fromRGB(200, 230, 255), Enum.Material.Neon)
    model.PrimaryPart = body
    return model, 6
end

-- Dishwasher: box with round door
builders["dishwasher"] = function()
    local model = Instance.new("Model")
    model.Name = "dishwasher"
    local body = makePart(model, "Body", Vector3.new(3, 3, 3), Vector3.zero, Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
    -- Door
    makePart(model, "Door", Vector3.new(2.6, 2.6, 0.15), Vector3.new(0, 0, -1.6), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
    -- Window circle (approximated with cylinder)
    makePart(model, "Window", Vector3.new(1.5, 0.1, 1.5), Vector3.new(0, 0.3, -1.7), Color3.fromRGB(120, 150, 170), Enum.Material.Glass, Enum.PartType.Cylinder)
    -- Control panel at top
    makePart(model, "Controls", Vector3.new(2.5, 0.5, 0.1), Vector3.new(0, 1.2, -1.55), Color3.fromRGB(50, 50, 55), Enum.Material.SmoothPlastic)
    -- Status light
    makePart(model, "Light", Vector3.new(0.3, 0.3, 0.1), Vector3.new(0.8, 1.2, -1.6), Color3.fromRGB(0, 255, 100), Enum.Material.Neon)
    model.PrimaryPart = body
    return model, 3.5
end

-- ============================================================
-- TIER 3 BUILDERS
-- ============================================================

-- Booth Seating: classic diner booth - padded benches + wood dividers + table
builders["booth_seats"] = function()
    local model = Instance.new("Model")
    model.Name = "booth_seats"

    local boothRed = Color3.fromRGB(165, 30, 35)
    local boothRedDark = Color3.fromRGB(130, 20, 25)
    local woodCol = Color3.fromRGB(90, 55, 30)

    -- Table
    local top = makePart(model, "Table", Vector3.new(3.8, 0.2, 2.2), Vector3.zero, Color3.fromRGB(160, 115, 65), Enum.Material.Wood)
    -- Table edge
    local tedge = makePart(model, "TableEdge", Vector3.new(3.9, 0.06, 2.3), Vector3.new(0, -0.08, 0), Color3.fromRGB(130, 90, 45), Enum.Material.Wood)
    tedge.CanCollide = false
    -- Table pedestal (central leg)
    makePart(model, "Pedestal", Vector3.new(0.6, 2.4, 0.6), Vector3.new(0, -1.3, 0), Color3.fromRGB(160, 160, 165), Enum.Material.Metal, Enum.PartType.Cylinder)
    -- Pedestal base
    makePart(model, "PedBase", Vector3.new(1.8, 0.15, 1.8), Vector3.new(0, -2.55, 0), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)

    -- Bench helper
    local function makeBench(prefix, zSeat, zBack)
        -- Seat base (wood frame)
        makePart(model, prefix .. "Frame", Vector3.new(4, 1.2, 2), Vector3.new(0, -1.0, zSeat), woodCol, Enum.Material.Wood)
        -- Seat cushion (padded top)
        makePart(model, prefix .. "Cushion", Vector3.new(3.8, 0.4, 1.8), Vector3.new(0, -0.2, zSeat), boothRed, Enum.Material.Fabric)
        -- Back cushion (tall padded)
        makePart(model, prefix .. "Back", Vector3.new(3.8, 2.5, 0.5), Vector3.new(0, 0.8, zBack), boothRed, Enum.Material.Fabric)
        -- Back top cap (darker accent)
        local cap = makePart(model, prefix .. "Cap", Vector3.new(3.8, 0.15, 0.55), Vector3.new(0, 2.1, zBack), boothRedDark, Enum.Material.Fabric)
        cap.CanCollide = false
        -- Stitching line (decorative thin strip)
        local stitch = makePart(model, prefix .. "Stitch", Vector3.new(3.6, 0.04, 0.04), Vector3.new(0, 0.8, zBack - math.sign(zBack) * 0.27), Color3.fromRGB(200, 60, 60), Enum.Material.SmoothPlastic)
        stitch.CanCollide = false
    end

    makeBench("B1", 2.8, 3.6)
    makeBench("B2", -2.8, -3.6)

    -- Side divider panels (wood)
    makePart(model, "DivL", Vector3.new(0.2, 3.2, 8), Vector3.new(-2.1, 0.2, 0), woodCol, Enum.Material.Wood)
    makePart(model, "DivR", Vector3.new(0.2, 3.2, 8), Vector3.new(2.1, 0.2, 0), woodCol, Enum.Material.Wood)

    -- Seat objects for 2 customers (one per bench)
    local seat1 = Instance.new("Seat")
    seat1.Name = "Seat1"
    seat1.Size = Vector3.new(3.6, 0.2, 1.6)
    seat1.Position = Vector3.new(0, -0.2, 2.8)
    seat1.Anchored = true
    seat1.Transparency = 1
    seat1.CanCollide = false
    seat1.Parent = model

    local seat2 = Instance.new("Seat")
    seat2.Name = "Seat2"
    seat2.Size = Vector3.new(3.6, 0.2, 1.6)
    seat2.Position = Vector3.new(0, -0.2, -2.8)
    seat2.Anchored = true
    seat2.Transparency = 1
    seat2.CanCollide = false
    seat2.Parent = model

    model.PrimaryPart = top
    return model, 3.5
end

-- Neon Sign: thin glowing rectangle with text
builders["neon_sign"] = function()
    local model = Instance.new("Model")
    model.Name = "neon_sign"
    -- Back plate
    local plate = makePart(model, "BackPlate", Vector3.new(8, 3, 0.3), Vector3.zero, Color3.fromRGB(30, 30, 35), Enum.Material.Metal)
    -- Neon letters (glowing stripe)
    makePart(model, "NeonStrip1", Vector3.new(6, 0.4, 0.15), Vector3.new(0, 0.5, -0.2), Color3.fromRGB(255, 50, 100), Enum.Material.Neon)
    makePart(model, "NeonStrip2", Vector3.new(4, 0.4, 0.15), Vector3.new(0, -0.3, -0.2), Color3.fromRGB(255, 200, 50), Enum.Material.Neon)
    -- Border glow
    makePart(model, "BorderTop", Vector3.new(8, 0.2, 0.15), Vector3.new(0, 1.4, -0.2), Color3.fromRGB(100, 100, 255), Enum.Material.Neon)
    makePart(model, "BorderBot", Vector3.new(8, 0.2, 0.15), Vector3.new(0, -1.4, -0.2), Color3.fromRGB(100, 100, 255), Enum.Material.Neon)
    model.PrimaryPart = plate
    return model, 4
end

-- Jukebox: rounded body with neon accents
builders["jukebox"] = function()
    local model = Instance.new("Model")
    model.Name = "jukebox"
    local body = makePart(model, "Body", Vector3.new(3, 5, 2.5), Vector3.zero, Color3.fromRGB(120, 60, 30), Enum.Material.Wood)
    -- Dome top (cylinder)
    makePart(model, "Dome", Vector3.new(2.5, 1.2, 2.5), Vector3.new(0, 3, 0), Color3.fromRGB(140, 70, 35), Enum.Material.Wood, Enum.PartType.Cylinder)
    -- Display window
    makePart(model, "Window", Vector3.new(2.2, 2, 0.1), Vector3.new(0, 0.5, -1.3), Color3.fromRGB(100, 140, 180), Enum.Material.Glass)
    -- Neon accents
    makePart(model, "Neon1", Vector3.new(2.8, 0.2, 0.1), Vector3.new(0, 1.8, -1.3), Color3.fromRGB(255, 100, 200), Enum.Material.Neon)
    makePart(model, "Neon2", Vector3.new(2.8, 0.2, 0.1), Vector3.new(0, -0.8, -1.3), Color3.fromRGB(100, 200, 255), Enum.Material.Neon)
    -- Buttons
    makePart(model, "ButtonPad", Vector3.new(1.5, 0.8, 0.15), Vector3.new(0, -1.5, -1.3), Color3.fromRGB(50, 50, 55), Enum.Material.SmoothPlastic)
    model.PrimaryPart = body
    return model, 5.5
end

-- Fountain: cylindrical base with water
builders["fountain"] = function()
    local model = Instance.new("Model")
    model.Name = "fountain"
    -- Base pool
    local base = makePart(model, "Pool", Vector3.new(6, 1.5, 6), Vector3.zero, Color3.fromRGB(180, 175, 170), Enum.Material.Marble, Enum.PartType.Cylinder)
    -- Water
    makePart(model, "Water", Vector3.new(5, 1, 5), Vector3.new(0, 0.3, 0), Color3.fromRGB(80, 150, 220), Enum.Material.Glass, Enum.PartType.Cylinder)
    -- Center column
    makePart(model, "Column", Vector3.new(1, 4, 1), Vector3.new(0, 2.5, 0), Color3.fromRGB(200, 195, 190), Enum.Material.Marble, Enum.PartType.Cylinder)
    -- Top bowl
    makePart(model, "TopBowl", Vector3.new(2.5, 0.8, 2.5), Vector3.new(0, 4.5, 0), Color3.fromRGB(190, 185, 180), Enum.Material.Marble, Enum.PartType.Cylinder)
    model.PrimaryPart = base
    return model, 5.5
end

-- VIP Area: fancy table + velvet rope posts
builders["vip_area"] = function()
    local model = Instance.new("Model")
    model.Name = "vip_area"
    -- Platform
    local platform = makePart(model, "Platform", Vector3.new(8, 0.5, 6), Vector3.zero, Color3.fromRGB(60, 20, 20), Enum.Material.Carpet)
    -- Fancy table
    makePart(model, "Table", Vector3.new(4, 0.3, 3), Vector3.new(0, 1.5, 0), Color3.fromRGB(50, 35, 25), Enum.Material.Wood)
    makePart(model, "TableLeg", Vector3.new(0.8, 2.4, 0.8), Vector3.new(0, 0.4, 0), Color3.fromRGB(200, 170, 50), Enum.Material.Metal)
    -- Rope posts (4 corners)
    for _, pos in ipairs({{-4, 1.5, -3}, {4, 1.5, -3}, {-4, 1.5, 3}, {4, 1.5, 3}}) do
        makePart(model, "Post", Vector3.new(0.4, 3, 0.4), Vector3.new(pos[1], pos[2], pos[3]), Color3.fromRGB(200, 170, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
        makePart(model, "PostTop", Vector3.new(0.6, 0.3, 0.6), Vector3.new(pos[1], pos[2] + 1.5, pos[3]), Color3.fromRGB(220, 190, 60), Enum.Material.Metal, Enum.PartType.Ball)
    end
    -- Ropes (horizontal bars between posts)
    makePart(model, "Rope1", Vector3.new(8, 0.2, 0.2), Vector3.new(0, 2.5, -3), Color3.fromRGB(180, 30, 30), Enum.Material.Fabric)
    makePart(model, "Rope2", Vector3.new(8, 0.2, 0.2), Vector3.new(0, 2.5, 3), Color3.fromRGB(180, 30, 30), Enum.Material.Fabric)
    model.PrimaryPart = platform
    return model, 4
end

-- Aquarium: glass box with blue interior and fish-like shapes
builders["aquarium"] = function()
    local model = Instance.new("Model")
    model.Name = "aquarium"
    -- Glass tank
    local tank = makePart(model, "Tank", Vector3.new(6, 4, 3), Vector3.zero, Color3.fromRGB(140, 200, 230), Enum.Material.Glass)
    tank.Transparency = 0.5
    -- Water inside
    makePart(model, "Water", Vector3.new(5.6, 3.4, 2.6), Vector3.new(0, -0.2, 0), Color3.fromRGB(50, 120, 180), Enum.Material.Glass)
    -- Stand
    makePart(model, "Stand", Vector3.new(6, 2, 3), Vector3.new(0, -3, 0), Color3.fromRGB(50, 45, 40), Enum.Material.Wood)
    -- Decorative fish (small neon parts)
    makePart(model, "Fish1", Vector3.new(0.6, 0.3, 0.2), Vector3.new(-1, 0.5, 0), Color3.fromRGB(255, 150, 50), Enum.Material.Neon)
    makePart(model, "Fish2", Vector3.new(0.5, 0.25, 0.2), Vector3.new(1.5, -0.3, 0.5), Color3.fromRGB(50, 200, 255), Enum.Material.Neon)
    makePart(model, "Fish3", Vector3.new(0.7, 0.3, 0.2), Vector3.new(0, 0, -0.5), Color3.fromRGB(255, 80, 80), Enum.Material.Neon)
    -- Gravel at bottom
    makePart(model, "Gravel", Vector3.new(5.4, 0.4, 2.4), Vector3.new(0, -1.7, 0), Color3.fromRGB(160, 140, 100), Enum.Material.Pebble)
    model.PrimaryPart = tank
    return model, 5
end

-- ============================================================
-- TIER 4 BUILDERS
-- ============================================================

-- Chandelier: hanging light fixture
builders["chandelier"] = function()
    local model = Instance.new("Model")
    model.Name = "chandelier"
    -- Center hub
    local hub = makePart(model, "Hub", Vector3.new(1.5, 1.5, 1.5), Vector3.zero, Color3.fromRGB(220, 190, 60), Enum.Material.Metal, Enum.PartType.Ball)
    -- Chain/rod going up
    makePart(model, "Chain", Vector3.new(0.3, 5, 0.3), Vector3.new(0, 3, 0), Color3.fromRGB(200, 170, 50), Enum.Material.Metal)
    -- Arms with lights (4 directions)
    for _, dir in ipairs({{1,0}, {-1,0}, {0,1}, {0,-1}}) do
        local x, z = dir[1] * 2.5, dir[2] * 2.5
        makePart(model, "Arm", Vector3.new(math.abs(dir[1]) * 5 + math.abs(dir[2]) * 0.3, 0.3, math.abs(dir[2]) * 5 + math.abs(dir[1]) * 0.3), Vector3.new(x / 2, 0, z / 2), Color3.fromRGB(200, 170, 50), Enum.Material.Metal)
        makePart(model, "Light", Vector3.new(1, 0.8, 1), Vector3.new(x, -0.5, z), Color3.fromRGB(255, 240, 180), Enum.Material.Neon, Enum.PartType.Ball)
    end
    -- Ceiling plate
    makePart(model, "CeilingPlate", Vector3.new(2, 0.3, 2), Vector3.new(0, 5.5, 0), Color3.fromRGB(200, 170, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
    model.PrimaryPart = hub
    return model, 3
end

-- Second Floor: platform with stairs
builders["second_floor"] = function()
    local model = Instance.new("Model")
    model.Name = "second_floor"
    -- Main platform
    local platform = makePart(model, "Floor", Vector3.new(14, 0.5, 10), Vector3.zero, Color3.fromRGB(180, 145, 100), Enum.Material.Wood)
    -- Railing (front)
    makePart(model, "RailFront", Vector3.new(14, 3, 0.3), Vector3.new(0, 1.75, -5), Color3.fromRGB(200, 170, 50), Enum.Material.Metal)
    -- Railing (sides)    
    makePart(model, "RailLeft", Vector3.new(0.3, 3, 10), Vector3.new(-7, 1.75, 0), Color3.fromRGB(200, 170, 50), Enum.Material.Metal)
    makePart(model, "RailRight", Vector3.new(0.3, 3, 10), Vector3.new(7, 1.75, 0), Color3.fromRGB(200, 170, 50), Enum.Material.Metal)
    -- Stairs (6 steps)
    for i = 0, 5 do
        makePart(model, "Step" .. i, Vector3.new(4, 0.4, 1.5), Vector3.new(7, -5 + i * 1, -4 + i * 1.5), Color3.fromRGB(160, 125, 80), Enum.Material.Wood)
    end
    -- Support pillars
    makePart(model, "Pillar1", Vector3.new(0.6, 8, 0.6), Vector3.new(-6.5, -3.75, -4.5), Color3.fromRGB(200, 195, 190), Enum.Material.Concrete)
    makePart(model, "Pillar2", Vector3.new(0.6, 8, 0.6), Vector3.new(6.5, -3.75, -4.5), Color3.fromRGB(200, 195, 190), Enum.Material.Concrete)
    model.PrimaryPart = platform
    return model, 6
end

-- Rooftop Dining: glass platform + railing + tables
builders["rooftop_dining"] = function()
    local model = Instance.new("Model")
    model.Name = "rooftop_dining"
    -- Glass floor
    local floor = makePart(model, "Floor", Vector3.new(12, 0.3, 10), Vector3.zero, Color3.fromRGB(180, 200, 180), Enum.Material.SmoothPlastic)
    -- Railing all around
    makePart(model, "RailFront", Vector3.new(12, 2.5, 0.2), Vector3.new(0, 1.4, -5), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
    makePart(model, "RailBack", Vector3.new(12, 2.5, 0.2), Vector3.new(0, 1.4, 5), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
    makePart(model, "RailLeft", Vector3.new(0.2, 2.5, 10), Vector3.new(-6, 1.4, 0), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
    makePart(model, "RailRight", Vector3.new(0.2, 2.5, 10), Vector3.new(6, 1.4, 0), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
    -- Umbrella table 1
    makePart(model, "Table1", Vector3.new(3, 0.2, 3), Vector3.new(-2.5, 1.1, 0), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
    makePart(model, "Umbrella1", Vector3.new(4, 0.15, 4), Vector3.new(-2.5, 4, 0), Color3.fromRGB(255, 80, 80), Enum.Material.Fabric)
    makePart(model, "Pole1", Vector3.new(0.2, 3, 0.2), Vector3.new(-2.5, 2.5, 0), Color3.fromRGB(140, 140, 145), Enum.Material.Metal)
    -- Umbrella table 2
    makePart(model, "Table2", Vector3.new(3, 0.2, 3), Vector3.new(2.5, 1.1, 0), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
    makePart(model, "Umbrella2", Vector3.new(4, 0.15, 4), Vector3.new(2.5, 4, 0), Color3.fromRGB(80, 80, 255), Enum.Material.Fabric)
    makePart(model, "Pole2", Vector3.new(0.2, 3, 0.2), Vector3.new(2.5, 2.5, 0), Color3.fromRGB(140, 140, 145), Enum.Material.Metal)
    -- String lights
    makePart(model, "Lights", Vector3.new(11, 0.15, 0.15), Vector3.new(0, 3, 0), Color3.fromRGB(255, 240, 150), Enum.Material.Neon)
    model.PrimaryPart = floor
    return model, 5
end

-- Drive-Through: window + sign + lane markings
builders["drive_through"] = function()
    local model = Instance.new("Model")
    model.Name = "drive_through"
    -- Service window wall
    local wall = makePart(model, "Wall", Vector3.new(6, 8, 1), Vector3.zero, Color3.fromRGB(200, 170, 130), Enum.Material.Brick)
    -- Window opening
    makePart(model, "Window", Vector3.new(3, 3, 0.15), Vector3.new(0, 0.5, -0.55), Color3.fromRGB(120, 180, 220), Enum.Material.Glass)
    -- Window shelf
    makePart(model, "Shelf", Vector3.new(3.5, 0.3, 1.5), Vector3.new(0, -1, -1), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    -- Menu sign above
    makePart(model, "MenuSign", Vector3.new(5, 3, 0.3), Vector3.new(0, 5.5, -2), Color3.fromRGB(40, 40, 45), Enum.Material.SmoothPlastic)
    makePart(model, "MenuGlow", Vector3.new(4.5, 2.5, 0.1), Vector3.new(0, 5.5, -2.2), Color3.fromRGB(255, 255, 200), Enum.Material.Neon)
    -- Lane (road strip)
    makePart(model, "Lane", Vector3.new(6, 0.1, 16), Vector3.new(0, -4, -9), Color3.fromRGB(60, 60, 65), Enum.Material.Asphalt)
    -- Lane stripes
    makePart(model, "Stripe1", Vector3.new(0.3, 0.12, 2), Vector3.new(0, -3.9, -4), Color3.fromRGB(255, 255, 50), Enum.Material.Neon)
    makePart(model, "Stripe2", Vector3.new(0.3, 0.12, 2), Vector3.new(0, -3.9, -10), Color3.fromRGB(255, 255, 50), Enum.Material.Neon)
    makePart(model, "Stripe3", Vector3.new(0.3, 0.12, 2), Vector3.new(0, -3.9, -16), Color3.fromRGB(255, 255, 50), Enum.Material.Neon)
    -- Speaker post
    makePart(model, "SpeakerPost", Vector3.new(0.4, 4, 0.4), Vector3.new(-3.5, -2, -14), Color3.fromRGB(100, 100, 105), Enum.Material.Metal)
    makePart(model, "Speaker", Vector3.new(1.5, 2, 0.5), Vector3.new(-3.5, 0.5, -14), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
    model.PrimaryPart = wall
    return model, 7
end

-- ============================================================
-- PUBLIC API
-- ============================================================

function ModelBuilder.build(equipmentId)
    -- 1) Check for Toolbox model (MeshModelConfig)
    local toolboxModel, toolboxHeight = loadToolboxModel(equipmentId)
    if toolboxModel then
        return toolboxModel, toolboxHeight
    end

    -- 2) Check for custom .rbxm model in ReplicatedStorage.Models
    if customModelsFolder then
        local customModel = customModelsFolder:FindFirstChild(equipmentId)
        if customModel and customModel:IsA("Model") then
            local clone = customModel:Clone()
            clone.Name = equipmentId
            -- Determine label height from model bounding box
            local cf, size = clone:GetBoundingBox()
            local labelHeight = size.Y + 1
            -- Ensure PrimaryPart is set
            if not clone.PrimaryPart then
                for _, p in ipairs(clone:GetDescendants()) do
                    if p:IsA("BasePart") then
                        clone.PrimaryPart = p
                        break
                    end
                end
            end
            return clone, labelHeight
        end
    end

    -- 3) Use procedural Part builder
    local builder = builders[equipmentId]
    if not builder then
        -- Fallback: generic cube
        local model = Instance.new("Model")
        model.Name = equipmentId
        local part = makePart(model, "Main", Vector3.new(4, 4, 4), Vector3.zero, Color3.fromRGB(200, 200, 200), Enum.Material.SmoothPlastic)
        model.PrimaryPart = part
        return model, 4
    end
    return builder()
end

function ModelBuilder.buildAt(equipmentId, equipName, position)
    local model, labelHeight = ModelBuilder.build(equipmentId)
    
    -- Move model to target position using PivotTo (handles welds/joints properly)
    local targetPos = position + Vector3.new(0, labelHeight / 2 + 0.5, 0)
    model:PivotTo(CFrame.new(targetPos))
    
    addLabel(model, equipName, labelHeight)
    return model
end

return ModelBuilder
