--[[
    ModelBuilder - Creates recognizable 3D restaurant models from Parts
    Place in: ServerScriptService > Server (ModuleScript)
    
    Each equipment item gets a unique multi-part model built from
    basic Roblox Parts (blocks, cylinders, wedges). No external assets needed.
]]

local ModelBuilder = {}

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
-- TIER 1 BUILDERS
-- ============================================================

local builders = {}

-- Counter: brown countertop with front panel
builders["counter"] = function()
    local model = Instance.new("Model")
    model.Name = "counter"
    -- Countertop
    local top = makePart(model, "Top", Vector3.new(6, 0.5, 3), Vector3.zero, Color3.fromRGB(160, 110, 60), Enum.Material.Wood)
    -- Front panel
    makePart(model, "Front", Vector3.new(6, 3, 0.4), Vector3.new(0, -1.75, -1.3), Color3.fromRGB(140, 95, 50), Enum.Material.Wood)
    -- Legs
    makePart(model, "LegFL", Vector3.new(0.4, 3, 0.4), Vector3.new(-2.5, -1.75, 1), Color3.fromRGB(120, 80, 40), Enum.Material.Wood)
    makePart(model, "LegFR", Vector3.new(0.4, 3, 0.4), Vector3.new(2.5, -1.75, 1), Color3.fromRGB(120, 80, 40), Enum.Material.Wood)
    model.PrimaryPart = top
    return model, 3.5
end

-- Cash Register: box with screen + buttons
builders["cash_register"] = function()
    local model = Instance.new("Model")
    model.Name = "cash_register"
    -- Base/drawer
    local base = makePart(model, "Base", Vector3.new(3, 1.5, 2.5), Vector3.zero, Color3.fromRGB(80, 80, 90), Enum.Material.Metal)
    -- Screen (tilted look via thin part)
    makePart(model, "Screen", Vector3.new(2.2, 1.8, 0.2), Vector3.new(0, 1.5, -0.4), Color3.fromRGB(40, 40, 40), Enum.Material.Glass)
    -- Screen glow
    makePart(model, "Display", Vector3.new(1.8, 1.2, 0.1), Vector3.new(0, 1.5, -0.55), Color3.fromRGB(60, 200, 80), Enum.Material.Neon)
    -- Button pad
    makePart(model, "Buttons", Vector3.new(2, 0.15, 1.2), Vector3.new(0, 0.85, 0.4), Color3.fromRGB(60, 60, 65), Enum.Material.SmoothPlastic)
    model.PrimaryPart = base
    return model, 3
end

-- Small Table: flat top + 4 legs + 2 chairs
builders["small_table_1"] = function()
    local model = Instance.new("Model")
    model.Name = "small_table_1"
    local top = makePart(model, "Top", Vector3.new(4, 0.3, 4), Vector3.zero, Color3.fromRGB(180, 140, 90), Enum.Material.Wood)
    -- Legs
    for _, pos in ipairs({{-1.5, -1.65, -1.5}, {1.5, -1.65, -1.5}, {-1.5, -1.65, 1.5}, {1.5, -1.65, 1.5}}) do
        makePart(model, "Leg", Vector3.new(0.3, 3, 0.3), Vector3.new(pos[1], pos[2], pos[3]), Color3.fromRGB(140, 100, 60), Enum.Material.Wood)
    end
    -- Chair 1 (seat + back)
    makePart(model, "Chair1Seat", Vector3.new(2, 0.3, 2), Vector3.new(0, -1, 3.5), Color3.fromRGB(180, 60, 40), Enum.Material.Wood)
    makePart(model, "Chair1Back", Vector3.new(2, 2, 0.3), Vector3.new(0, 0.5, 4.35), Color3.fromRGB(180, 60, 40), Enum.Material.Wood)
    -- Chair 2
    makePart(model, "Chair2Seat", Vector3.new(2, 0.3, 2), Vector3.new(0, -1, -3.5), Color3.fromRGB(180, 60, 40), Enum.Material.Wood)
    makePart(model, "Chair2Back", Vector3.new(2, 2, 0.3), Vector3.new(0, 0.5, -4.35), Color3.fromRGB(180, 60, 40), Enum.Material.Wood)
    model.PrimaryPart = top
    return model, 3.5
end

-- Stove: gray box with 4 burner cylinders on top
builders["stove"] = function()
    local model = Instance.new("Model")
    model.Name = "stove"
    local body = makePart(model, "Body", Vector3.new(4, 3.5, 3), Vector3.zero, Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    -- Burners
    for _, pos in ipairs({{-0.8, 1.85, -0.6}, {0.8, 1.85, -0.6}, {-0.8, 1.85, 0.6}, {0.8, 1.85, 0.6}}) do
        makePart(model, "Burner", Vector3.new(1.2, 0.15, 1.2), Vector3.new(pos[1], pos[2], pos[3]), Color3.fromRGB(30, 30, 30), Enum.Material.Metal, Enum.PartType.Cylinder)
    end
    -- Oven door
    makePart(model, "Door", Vector3.new(3.2, 1.5, 0.15), Vector3.new(0, -0.5, -1.55), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
    -- Handle
    makePart(model, "Handle", Vector3.new(2, 0.15, 0.15), Vector3.new(0, 0.35, -1.6), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
    model.PrimaryPart = body
    return model, 4
end

-- Refrigerator: tall white box with handle
builders["fridge"] = function()
    local model = Instance.new("Model")
    model.Name = "fridge"
    local body = makePart(model, "Body", Vector3.new(3.5, 6, 3), Vector3.zero, Color3.fromRGB(240, 240, 245), Enum.Material.SmoothPlastic)
    -- Door line
    makePart(model, "DoorLine", Vector3.new(0.05, 5.5, 2.6), Vector3.new(0, 0, -1.53), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
    -- Handle
    makePart(model, "Handle", Vector3.new(0.2, 2, 0.2), Vector3.new(0.8, 0.5, -1.6), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
    -- Top freezer door
    makePart(model, "FreezerLine", Vector3.new(3, 0.05, 2.6), Vector3.new(0, 1.5, -1.53), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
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

-- Small Table 2: round look (octagonal approx)
builders["small_table_2"] = function()
    local model = Instance.new("Model")
    model.Name = "small_table_2"
    local top = makePart(model, "Top", Vector3.new(4, 0.3, 4), Vector3.zero, Color3.fromRGB(200, 160, 100), Enum.Material.Wood)
    -- Center pedestal
    makePart(model, "Pedestal", Vector3.new(1.5, 2.8, 1.5), Vector3.new(0, -1.55, 0), Color3.fromRGB(150, 110, 60), Enum.Material.Wood, Enum.PartType.Cylinder)
    -- Base plate
    makePart(model, "BasePlate", Vector3.new(3, 0.3, 3), Vector3.new(0, -3, 0), Color3.fromRGB(150, 110, 60), Enum.Material.Wood)
    -- Chairs
    makePart(model, "Chair1", Vector3.new(1.8, 0.3, 1.8), Vector3.new(3, -1, 0), Color3.fromRGB(60, 120, 180), Enum.Material.Fabric)
    makePart(model, "Chair1Back", Vector3.new(1.8, 2, 0.3), Vector3.new(3.8, 0.5, 0), Color3.fromRGB(60, 120, 180), Enum.Material.Fabric)
    makePart(model, "Chair2", Vector3.new(1.8, 0.3, 1.8), Vector3.new(-3, -1, 0), Color3.fromRGB(60, 120, 180), Enum.Material.Fabric)
    makePart(model, "Chair2Back", Vector3.new(1.8, 2, 0.3), Vector3.new(-3.8, 0.5, 0), Color3.fromRGB(60, 120, 180), Enum.Material.Fabric)
    model.PrimaryPart = top
    return model, 3.5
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

-- Dining Set: large table with 4 chairs
builders["table_set_1"] = function()
    local model = Instance.new("Model")
    model.Name = "table_set_1"
    local top = makePart(model, "Top", Vector3.new(5, 0.3, 4), Vector3.zero, Color3.fromRGB(165, 120, 70), Enum.Material.Wood)
    -- 4 table legs
    for _, pos in ipairs({{-2, -1.65, -1.5}, {2, -1.65, -1.5}, {-2, -1.65, 1.5}, {2, -1.65, 1.5}}) do
        makePart(model, "Leg", Vector3.new(0.3, 3, 0.3), Vector3.new(pos[1], pos[2], pos[3]), Color3.fromRGB(130, 90, 50), Enum.Material.Wood)
    end
    -- 4 chairs around table
    local chairColor = Color3.fromRGB(140, 50, 50)
    local chairPositions = {{0, -1, 3.5, 0, 0.5, 4.35}, {0, -1, -3.5, 0, 0.5, -4.35}, {3.5, -1, 0, 4.35, 0.5, 0}, {-3.5, -1, 0, -4.35, 0.5, 0}}
    for i, cp in ipairs(chairPositions) do
        makePart(model, "Seat" .. i, Vector3.new(1.8, 0.3, 1.8), Vector3.new(cp[1], cp[2], cp[3]), chairColor, Enum.Material.Fabric)
        if i <= 2 then
            makePart(model, "Back" .. i, Vector3.new(1.8, 2, 0.3), Vector3.new(cp[4], cp[5], cp[6]), chairColor, Enum.Material.Fabric)
        else
            makePart(model, "Back" .. i, Vector3.new(0.3, 2, 1.8), Vector3.new(cp[4], cp[5], cp[6]), chairColor, Enum.Material.Fabric)
        end
    end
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

-- Booth Seating: two benches facing each other + table between
builders["booth_seats"] = function()
    local model = Instance.new("Model")
    model.Name = "booth_seats"
    -- Table
    local top = makePart(model, "Table", Vector3.new(4, 0.3, 2.5), Vector3.zero, Color3.fromRGB(160, 115, 65), Enum.Material.Wood)
    -- Table leg
    makePart(model, "Pedestal", Vector3.new(1, 2.6, 1), Vector3.new(0, -1.45, 0), Color3.fromRGB(140, 100, 50), Enum.Material.Metal)
    -- Bench 1 (red cushion)
    makePart(model, "Bench1Seat", Vector3.new(4, 1.5, 2), Vector3.new(0, -0.8, 3), Color3.fromRGB(180, 30, 30), Enum.Material.Fabric)
    makePart(model, "Bench1Back", Vector3.new(4, 3, 0.5), Vector3.new(0, 0.7, 3.75), Color3.fromRGB(180, 30, 30), Enum.Material.Fabric)
    -- Bench 2
    makePart(model, "Bench2Seat", Vector3.new(4, 1.5, 2), Vector3.new(0, -0.8, -3), Color3.fromRGB(180, 30, 30), Enum.Material.Fabric)
    makePart(model, "Bench2Back", Vector3.new(4, 3, 0.5), Vector3.new(0, 0.7, -3.75), Color3.fromRGB(180, 30, 30), Enum.Material.Fabric)
    model.PrimaryPart = top
    return model, 4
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
    
    -- Move model to position
    if model.PrimaryPart then
        local offset = model.PrimaryPart.Position
        for _, part in ipairs(model:GetDescendants()) do
            if part:IsA("BasePart") then
                part.Position = part.Position - offset + position + Vector3.new(0, labelHeight / 2 + 0.5, 0)
            end
        end
    end
    
    addLabel(model, equipName, labelHeight)
    return model
end

return ModelBuilder
