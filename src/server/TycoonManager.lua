--[[
    TycoonManager - Core tycoon logic
    Place in: ServerScriptService > Server (ModuleScript)
    
    Handles: world creation, plot claiming, equipment purchasing,
    button visibility, equipment spawning, rebirth, cleanup.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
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

    local PS = TycoonConfig.PLOT_SIZE
    local half = PS / 2
    local wallH = 14
    local wallT = 1

    -- Helper to add anchored part
    local function makePart(name, props)
        local p = Instance.new("Part")
        p.Name = name
        p.Anchored = true
        for k, v in pairs(props) do
            p[k] = v
        end
        p.Parent = plot
        return p
    end

    -- ========================================
    -- FLOOR: Kitchen (back 40%) + Dining (front 60%)
    -- ========================================
    local kitchenDepth = PS * 0.4  -- 24 studs
    local diningDepth  = PS * 0.6  -- 36 studs
    local dividerZ = half - kitchenDepth  -- Z boundary between zones

    -- Dining floor (front 60%) – warm wood planks
    makePart("DiningFloor", {
        Size = Vector3.new(PS, 1, diningDepth),
        Position = position + Vector3.new(0, 0, -half + diningDepth / 2),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(160, 110, 60),
    })

    -- Kitchen floor (back 40%) – dark tile checkerboard via two alternating strips
    local tileSize = 4
    local tileRows = math.floor(kitchenDepth / tileSize)
    local tileCols = math.floor(PS / tileSize)
    local tileColor1 = Color3.fromRGB(80, 75, 70)
    local tileColor2 = Color3.fromRGB(100, 95, 88)
    for row = 0, tileRows - 1 do
        for col = 0, tileCols - 1 do
            local color = ((row + col) % 2 == 0) and tileColor1 or tileColor2
            makePart("KitchenTile", {
                Size = Vector3.new(tileSize, 1, tileSize),
                Position = position + Vector3.new(
                    -half + tileSize / 2 + col * tileSize,
                    0,
                    dividerZ + tileSize / 2 + row * tileSize
                ),
                Material = Enum.Material.SmoothPlastic,
                Color = color,
            })
        end
    end

    -- Gold divider strip between zones
    makePart("ZoneDivider", {
        Size = Vector3.new(PS, 1.05, 0.5),
        Position = position + Vector3.new(0, 0, dividerZ),
        Material = Enum.Material.Neon,
        Color = Color3.fromRGB(200, 170, 50),
    })

    -- Invisible base for position reference (used by equipment placement)
    local base = Instance.new("Part")
    base.Name = "Base"
    base.Size = Vector3.new(PS, 1, PS)
    base.Position = position
    base.Anchored = true
    base.Transparency = 1
    base.CanCollide = false
    base.Parent = plot

    -- ========================================
    -- WALLS – Cozy/Classic style
    -- ========================================

    -- Back wall: lower brick accent + upper plaster
    makePart("BackWallBrick", {
        Size = Vector3.new(PS, wallH * 0.45, wallT),
        Position = position + Vector3.new(0, wallH * 0.45 / 2, half),
        Material = Enum.Material.Brick,
        Color = Color3.fromRGB(140, 70, 45),
    })
    makePart("BackWallPlaster", {
        Size = Vector3.new(PS, wallH * 0.55, wallT),
        Position = position + Vector3.new(0, wallH * 0.45 + wallH * 0.55 / 2, half),
        Material = Enum.Material.SmoothPlastic,
        Color = Color3.fromRGB(240, 230, 210),
    })

    -- Side walls: wainscoting (lower 1/3 dark wood + upper 2/3 cream plaster)
    local wainH = wallH / 3
    local upperH = wallH - wainH

    for _, side in ipairs({"Left", "Right"}) do
        local xSign = (side == "Left") and -1 or 1
        local xPos = xSign * half

        -- Lower wood panel
        makePart(side .. "WallWood", {
            Size = Vector3.new(wallT, wainH, PS),
            Position = position + Vector3.new(xPos, wainH / 2, 0),
            Material = Enum.Material.Wood,
            Color = Color3.fromRGB(100, 65, 35),
        })
        -- Thin trim rail between wood and plaster
        makePart(side .. "WallTrim", {
            Size = Vector3.new(wallT + 0.2, 0.4, PS),
            Position = position + Vector3.new(xPos, wainH + 0.2, 0),
            Material = Enum.Material.SmoothPlastic,
            Color = Color3.fromRGB(180, 150, 100),
        })
        -- Upper plaster
        makePart(side .. "WallPlaster", {
            Size = Vector3.new(wallT, upperH, PS),
            Position = position + Vector3.new(xPos, wainH + upperH / 2, 0),
            Material = Enum.Material.SmoothPlastic,
            Color = Color3.fromRGB(240, 230, 210),
        })
    end

    -- ========================================
    -- FRONT ENTRANCE – Wooden archway
    -- ========================================
    local archW = 12
    local archH = 10
    local archT = 1.5

    -- Left entrance pillar
    makePart("EntrancePillarL", {
        Size = Vector3.new(archT, archH, archT),
        Position = position + Vector3.new(-archW / 2, archH / 2, -half),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(110, 70, 40),
    })
    -- Right entrance pillar
    makePart("EntrancePillarR", {
        Size = Vector3.new(archT, archH, archT),
        Position = position + Vector3.new(archW / 2, archH / 2, -half),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(110, 70, 40),
    })
    -- Top beam
    makePart("EntranceBeam", {
        Size = Vector3.new(archW + archT, archT, archT),
        Position = position + Vector3.new(0, archH + archT / 2, -half),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(110, 70, 40),
    })

    -- ========================================
    -- CEILING with warm lighting
    -- ========================================
    local ceiling = makePart("Ceiling", {
        Size = Vector3.new(PS, 0.5, PS),
        Position = position + Vector3.new(0, wallH, 0),
        Material = Enum.Material.SmoothPlastic,
        Color = Color3.fromRGB(235, 225, 205),
        Transparency = 0,
    })

    -- Recessed light panels (warm glow rectangles in ceiling)
    local lightPositions = {
        Vector3.new(-12, wallH - 0.1, -10),
        Vector3.new( 12, wallH - 0.1, -10),
        Vector3.new(-12, wallH - 0.1,  10),
        Vector3.new( 12, wallH - 0.1,  10),
        Vector3.new(  0, wallH - 0.1,   0),
    }
    for i, lp in ipairs(lightPositions) do
        local panel = makePart("LightPanel_" .. i, {
            Size = Vector3.new(6, 0.3, 4),
            Position = position + lp,
            Material = Enum.Material.Neon,
            Color = Color3.fromRGB(255, 235, 180),
        })
        local light = Instance.new("PointLight")
        light.Brightness = 1.2
        light.Range = 28
        light.Color = Color3.fromRGB(255, 230, 175)
        light.Parent = panel
    end

    -- ========================================
    -- DECORATIONS
    -- ========================================

    -- Menu board on back wall (dark rectangle)
    local menuBoard = makePart("MenuBoard", {
        Size = Vector3.new(10, 5, 0.3),
        Position = position + Vector3.new(0, wallH * 0.7, half - 0.7),
        Material = Enum.Material.SmoothPlastic,
        Color = Color3.fromRGB(40, 35, 30),
    })
    local menuGui = Instance.new("SurfaceGui")
    menuGui.Face = Enum.NormalId.Back
    menuGui.Parent = menuBoard
    local menuText = Instance.new("TextLabel")
    menuText.Size = UDim2.new(1, 0, 0.3, 0)
    menuText.Position = UDim2.new(0, 0, 0.05, 0)
    menuText.BackgroundTransparency = 1
    menuText.Text = "~ MENU ~"
    menuText.TextColor3 = Color3.fromRGB(255, 230, 150)
    menuText.TextScaled = true
    menuText.Font = Enum.Font.GothamBold
    menuText.Parent = menuGui

    -- Picture frames on side walls
    local framePositions = {
        {side = "Left",  x = -half + 0.7, z = -8,  face = Enum.NormalId.Right},
        {side = "Left",  x = -half + 0.7, z =  8,  face = Enum.NormalId.Right},
        {side = "Right", x =  half - 0.7, z = -8,  face = Enum.NormalId.Left},
        {side = "Right", x =  half - 0.7, z =  8,  face = Enum.NormalId.Left},
    }
    local frameColors = {
        Color3.fromRGB(180, 60, 50),
        Color3.fromRGB(60, 120, 80),
        Color3.fromRGB(70, 90, 150),
        Color3.fromRGB(180, 140, 50),
    }
    for i, fp in ipairs(framePositions) do
        -- Frame border
        local sizeX = (fp.side == "Left" or fp.side == "Right") and 0.3 or 4
        local sizeZ = (fp.side == "Left" or fp.side == "Right") and 4 or 0.3
        makePart("Frame_" .. i, {
            Size = Vector3.new(sizeX, 3.5, sizeZ),
            Position = position + Vector3.new(fp.x, wallH * 0.55, fp.z),
            Material = Enum.Material.Wood,
            Color = Color3.fromRGB(90, 55, 30),
        })
        -- Inner canvas (inset slightly)
        local inX = fp.x + ((fp.side == "Left") and 0.05 or -0.05)
        local inSizeX = (fp.side == "Left" or fp.side == "Right") and 0.15 or 3
        local inSizeZ = (fp.side == "Left" or fp.side == "Right") and 3 or 0.15
        makePart("FrameCanvas_" .. i, {
            Size = Vector3.new(inSizeX, 2.5, inSizeZ),
            Position = position + Vector3.new(inX, wallH * 0.55, fp.z),
            Material = Enum.Material.SmoothPlastic,
            Color = frameColors[i],
        })
    end

    -- Welcome mat at entrance
    makePart("WelcomeMat", {
        Size = Vector3.new(8, 0.1, 4),
        Position = position + Vector3.new(0, 0.55, -half + 2),
        Material = Enum.Material.Fabric,
        Color = Color3.fromRGB(140, 50, 40),
    })

    -- Potted plants in corners
    for _, corner in ipairs({{-1, -1}, {1, -1}}) do
        local cx = corner[1] * (half - 2)
        local cz = corner[2] * (half - 2)
        -- Pot
        makePart("PlantPot", {
            Size = Vector3.new(2, 2.5, 2),
            Position = position + Vector3.new(cx, 1.75, cz),
            Material = Enum.Material.SmoothPlastic,
            Color = Color3.fromRGB(130, 75, 40),
            Shape = Enum.PartType.Cylinder,
        })
        -- Foliage
        makePart("PlantLeaves", {
            Size = Vector3.new(3, 3, 3),
            Position = position + Vector3.new(cx, 4.5, cz),
            Material = Enum.Material.Grass,
            Color = Color3.fromRGB(50, 130, 50),
            Shape = Enum.PartType.Ball,
        })
    end

    -- ========================================
    -- CLAIM BUTTON (green glowing sphere outside)
    -- ========================================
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
    local floorPos = Vector3.new(centerX, 0.5, -20)

    -- Helper
    local function makeLobbyPart(name, props)
        local p = Instance.new("Part")
        p.Name = name
        p.Anchored = true
        for k, v in pairs(props) do p[k] = v end
        p.Parent = lobby
        return p
    end

    -- ========================================
    -- PLAZA FLOOR – warm cobblestone with marble center
    -- ========================================
    local floor = makeLobbyPart("Floor", {
        Size = Vector3.new(100, 1, 80),
        Position = floorPos,
        Material = Enum.Material.Cobblestone,
        Color = Color3.fromRGB(175, 160, 140),
    })

    -- Decorative marble center circle (two overlapping parts)
    makeLobbyPart("MarbleCenter1", {
        Size = Vector3.new(24, 1.05, 24),
        Position = floorPos + Vector3.new(0, 0.025, 0),
        Material = Enum.Material.Marble,
        Color = Color3.fromRGB(235, 230, 220),
        Shape = Enum.PartType.Cylinder,
    })
    makeLobbyPart("MarbleCenterRing", {
        Size = Vector3.new(26, 1.06, 26),
        Position = floorPos + Vector3.new(0, 0.02, 0),
        Material = Enum.Material.Marble,
        Color = Color3.fromRGB(200, 190, 170),
        Shape = Enum.PartType.Cylinder,
    })

    -- Spawn (hidden under marble center)
    local spawn = Instance.new("SpawnLocation")
    spawn.Name = "LobbySpawn"
    spawn.Size = Vector3.new(10, 1, 10)
    spawn.Position = floorPos + Vector3.new(0, 0.5, 0)
    spawn.Anchored = true
    spawn.Transparency = 1
    spawn.Parent = lobby

    -- ========================================
    -- CONNECTING WALKWAYS
    -- ========================================
    local walkwayW = TycoonConfig.PLOTS_PER_ROW * TycoonConfig.PLOT_SPACING + 40
    makeLobbyPart("Walkway", {
        Size = Vector3.new(walkwayW, 0.6, 120),
        Position = Vector3.new(centerX, -0.1, 50),
        Material = Enum.Material.Cobblestone,
        Color = Color3.fromRGB(160, 155, 145),
    })
    makeLobbyPart("Walkway2", {
        Size = Vector3.new(walkwayW, 0.6, 40),
        Position = Vector3.new(centerX, -0.1, 140),
        Material = Enum.Material.Cobblestone,
        Color = Color3.fromRGB(160, 155, 145),
    })

    -- ========================================
    -- WOODEN ARCH WELCOME SIGN
    -- ========================================
    local signY = 12
    local signZ = floorPos.Z - 35

    -- Left post
    makeLobbyPart("SignPostL", {
        Size = Vector3.new(2, signY, 2),
        Position = Vector3.new(centerX - 13, signY / 2, signZ),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(110, 70, 40),
    })
    -- Right post
    makeLobbyPart("SignPostR", {
        Size = Vector3.new(2, signY, 2),
        Position = Vector3.new(centerX + 13, signY / 2, signZ),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(110, 70, 40),
    })
    -- Cross beam
    makeLobbyPart("SignBeam", {
        Size = Vector3.new(28, 2, 2),
        Position = Vector3.new(centerX, signY + 1, signZ),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(110, 70, 40),
    })
    -- Sign board
    local signBoard = makeLobbyPart("WelcomeSign", {
        Size = Vector3.new(22, 6, 0.6),
        Position = Vector3.new(centerX, signY + 1, signZ - 1.2),
        Material = Enum.Material.Wood,
        Color = Color3.fromRGB(80, 50, 30),
    })

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.Parent = signBoard

    local titleText = Instance.new("TextLabel")
    titleText.Size = UDim2.new(1, 0, 0.65, 0)
    titleText.Position = UDim2.new(0, 0, 0.05, 0)
    titleText.BackgroundTransparency = 1
    titleText.Text = "RESTAURANT TYCOON"
    titleText.TextColor3 = Color3.fromRGB(255, 230, 150)
    titleText.TextScaled = true
    titleText.Font = Enum.Font.FredokaOne
    titleText.Parent = gui

    local subText = Instance.new("TextLabel")
    subText.Size = UDim2.new(1, 0, 0.3, 0)
    subText.Position = UDim2.new(0, 0, 0.65, 0)
    subText.BackgroundTransparency = 1
    subText.Text = "~ Build Your Dream Restaurant ~"
    subText.TextColor3 = Color3.fromRGB(220, 200, 160)
    subText.TextScaled = true
    subText.Font = Enum.Font.Gotham
    subText.Parent = gui

    -- ========================================
    -- CENTRAL FOUNTAIN
    -- ========================================
    -- Basin (marble cylinder)
    local basin = makeLobbyPart("FountainBasin", {
        Size = Vector3.new(10, 3, 10),
        Position = floorPos + Vector3.new(0, 2, 0),
        Material = Enum.Material.Marble,
        Color = Color3.fromRGB(210, 205, 195),
        Shape = Enum.PartType.Cylinder,
    })
    -- Water fill (glass inside basin)
    makeLobbyPart("FountainWater", {
        Size = Vector3.new(8.5, 2, 8.5),
        Position = floorPos + Vector3.new(0, 2.2, 0),
        Material = Enum.Material.Glass,
        Color = Color3.fromRGB(100, 160, 220),
        Transparency = 0.4,
        Shape = Enum.PartType.Cylinder,
    })
    -- Center pillar
    local pillar = makeLobbyPart("FountainPillar", {
        Size = Vector3.new(1.5, 6, 1.5),
        Position = floorPos + Vector3.new(0, 4.5, 0),
        Material = Enum.Material.Marble,
        Color = Color3.fromRGB(220, 215, 205),
    })
    -- Water particle emitter
    local waterParticle = Instance.new("ParticleEmitter")
    waterParticle.Color = ColorSequence.new(Color3.fromRGB(150, 200, 255))
    waterParticle.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 0.1),
    })
    waterParticle.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 0.8),
    })
    waterParticle.Lifetime = NumberRange.new(0.8, 1.5)
    waterParticle.Rate = 25
    waterParticle.Speed = NumberRange.new(3, 6)
    waterParticle.SpreadAngle = Vector2.new(25, 25)
    waterParticle.LightEmission = 0.2
    waterParticle.Parent = pillar

    -- ========================================
    -- LAMP POSTS (4 around the plaza)
    -- ========================================
    local lampOffsets = {
        Vector3.new(-20, 0, -15),
        Vector3.new( 20, 0, -15),
        Vector3.new(-20, 0,  15),
        Vector3.new( 20, 0,  15),
    }
    for i, offset in ipairs(lampOffsets) do
        -- Pole
        makeLobbyPart("LampPole_" .. i, {
            Size = Vector3.new(0.8, 10, 0.8),
            Position = floorPos + offset + Vector3.new(0, 5.5, 0),
            Material = Enum.Material.Metal,
            Color = Color3.fromRGB(60, 55, 50),
        })
        -- Lamp head
        local lampHead = makeLobbyPart("LampHead_" .. i, {
            Size = Vector3.new(2.5, 2.5, 2.5),
            Position = floorPos + offset + Vector3.new(0, 11.5, 0),
            Material = Enum.Material.Neon,
            Color = Color3.fromRGB(255, 230, 170),
            Shape = Enum.PartType.Ball,
        })
        local light = Instance.new("PointLight")
        light.Brightness = 1
        light.Range = 30
        light.Color = Color3.fromRGB(255, 225, 170)
        light.Parent = lampHead
    end

    -- ========================================
    -- BENCHES (2 flanking fountain)
    -- ========================================
    for _, side in ipairs({-1, 1}) do
        local bx = side * 10
        -- Seat plank
        makeLobbyPart("BenchSeat_" .. (side == -1 and "L" or "R"), {
            Size = Vector3.new(6, 0.5, 2),
            Position = floorPos + Vector3.new(bx, 2.5, 0),
            Material = Enum.Material.Wood,
            Color = Color3.fromRGB(130, 80, 40),
        })
        -- Back rest
        makeLobbyPart("BenchBack_" .. (side == -1 and "L" or "R"), {
            Size = Vector3.new(6, 2, 0.4),
            Position = floorPos + Vector3.new(bx, 3.5, -0.8),
            Material = Enum.Material.Wood,
            Color = Color3.fromRGB(130, 80, 40),
        })
        -- Legs
        for _, lx in ipairs({-2.5, 2.5}) do
            makeLobbyPart("BenchLeg", {
                Size = Vector3.new(0.4, 1.5, 1.5),
                Position = floorPos + Vector3.new(bx + lx, 1.5, 0),
                Material = Enum.Material.Metal,
                Color = Color3.fromRGB(60, 55, 50),
            })
        end
    end

    -- ========================================
    -- TREES (Toolbox mesh models)
    -- ========================================
    local treeAssets = {
        580221169,     -- Classic tree
        3725991689,    -- Sakura tree
        12196680826,   -- Forest tree
    }

    -- Helper: load, sanitize, scale and place a Toolbox tree model
    local function placeTree(assetId, position, scale)
        local ok, asset = pcall(function()
            return InsertService:LoadAsset(assetId)
        end)
        if not ok or not asset then
            warn("[Lobby] Failed to load tree asset " .. assetId)
            -- Fallback: simple Part tree
            makeLobbyPart("TreeTrunk", {
                Size = Vector3.new(1, 5, 1),
                Position = position + Vector3.new(0, 3, 0),
                Material = Enum.Material.Wood,
                Color = Color3.fromRGB(90, 60, 30),
            })
            makeLobbyPart("TreeCanopy", {
                Size = Vector3.new(5, 5, 5),
                Position = position + Vector3.new(0, 7, 0),
                Material = Enum.Material.Grass,
                Color = Color3.fromRGB(50, 130, 50),
                Shape = Enum.PartType.Ball,
            })
            return
        end
        -- Extract model from wrapper
        local treeModel = nil
        for _, child in ipairs(asset:GetChildren()) do
            if child:IsA("Model") or child:IsA("BasePart") then
                treeModel = child
                break
            end
        end
        if not treeModel then
            asset:Destroy()
            return
        end
        -- Strip scripts for security
        for _, desc in ipairs(treeModel:GetDescendants()) do
            if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("ModuleScript") then
                desc:Destroy()
            end
        end
        -- Ensure PrimaryPart
        if treeModel:IsA("Model") and not treeModel.PrimaryPart then
            for _, p in ipairs(treeModel:GetDescendants()) do
                if p:IsA("BasePart") then
                    treeModel.PrimaryPart = p
                    break
                end
            end
        end
        -- Wrap BasePart if needed
        if treeModel:IsA("BasePart") and not treeModel:IsA("Model") then
            local wrapper = Instance.new("Model")
            wrapper.Name = "Tree"
            treeModel.Parent = wrapper
            wrapper.PrimaryPart = treeModel
            treeModel = wrapper
        end
        -- Scale
        if scale and scale ~= 1 then
            local currentScale = treeModel:GetScale()
            treeModel:ScaleTo(currentScale * scale)
        end
        -- Position
        treeModel:PivotTo(CFrame.new(position))
        treeModel.Parent = lobby
        asset:Destroy()
    end

    -- Place trees around the lobby
    -- 2 sakura trees flanking the fountain
    placeTree(treeAssets[2], floorPos + Vector3.new(-14, 0.5, 0), 0.8)
    placeTree(treeAssets[2], floorPos + Vector3.new( 14, 0.5, 0), 0.8)
    -- 2 classic trees at walkway entrances
    placeTree(treeAssets[1], floorPos + Vector3.new(-5, 0.5, -30), 1.0)
    placeTree(treeAssets[1], floorPos + Vector3.new( 5, 0.5, -30), 1.0)
    -- 2 forest trees at the back
    placeTree(treeAssets[3], floorPos + Vector3.new(-18, 0.5, 25), 0.6)
    placeTree(treeAssets[3], floorPos + Vector3.new( 18, 0.5, 25), 0.6)

    -- ========================================
    -- AMBIENT SOUND
    -- ========================================
    local ambient = Instance.new("Sound")
    ambient.Name = "LobbyAmbience"
    ambient.SoundId = "rbxassetid://1839245795"
    ambient.Volume = 0.15
    ambient.Looped = true
    ambient.Parent = floor
    ambient:Play()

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
    prompt.KeyboardKeyCode = Enum.KeyCode.F
    prompt:SetAttribute("EquipmentId", equipData.id)
    prompt:SetAttribute("FoodIndex", 1)
    prompt.Parent = primary

    prompt.Triggered:Connect(function(triggerPlayer)
        if triggerPlayer.UserId ~= player.UserId then return end
        TycoonManager.handleCook(triggerPlayer, equipData.id)
    end)

    -- Add food cycle prompt (only if equipment has multiple foods)
    if #foods > 1 then
        local cyclePrompt = Instance.new("ProximityPrompt")
        cyclePrompt.Name = "CyclePrompt"
        cyclePrompt.ActionText = "Switch Food ▶"
        cyclePrompt.ObjectText = ""
        cyclePrompt.HoldDuration = 0
        cyclePrompt.MaxActivationDistance = 8
        cyclePrompt.RequiresLineOfSight = false
        cyclePrompt.KeyboardKeyCode = Enum.KeyCode.E
        cyclePrompt.UIOffset = Vector2.new(0, 40)
        cyclePrompt.Parent = primary

        cyclePrompt.Triggered:Connect(function(triggerPlayer)
            if triggerPlayer.UserId ~= player.UserId then return end
            TycoonManager.handleCycleCook(triggerPlayer, equipData.id)
        end)
    end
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

    -- Visual feedback – brighten the dining floor slightly when claimed
    local base = plot:FindFirstChild("Base")
    local diningFloor = plot:FindFirstChild("DiningFloor")
    if diningFloor then
        diningFloor.Color = Color3.fromRGB(175, 125, 70)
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

    -- Restaurant ambience sound (spatial, looped)
    if base then
        local ambience = Instance.new("Sound")
        ambience.Name = "RestaurantAmbience"
        ambience.SoundId = "rbxassetid://1839245795"
        ambience.Volume = 0.15
        ambience.Looped = true
        ambience.RollOffMaxDistance = 80
        ambience.Parent = base
        ambience:Play()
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
    DataStoreHandler.markDirty(player)

    -- Spawn equipment
    local base = plot:FindFirstChild("Base")
    if base then
        local offset = TycoonConfig.getEquipmentOffset(equipData.order)
        local model = createEquipmentModel(equipData, base.Position + offset)
        model.Parent = plot.Equipment
        addCookingPrompt(model, equipData, player)

        -- Purchase celebration effect
        if model.PrimaryPart then
            local celebParticle = Instance.new("ParticleEmitter")
            celebParticle.Name = "CelebrationBurst"
            celebParticle.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 215, 0)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 180, 50)),
            })
            celebParticle.Size = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.4),
                NumberSequenceKeypoint.new(1, 0),
            })
            celebParticle.Lifetime = NumberRange.new(0.6, 1.2)
            celebParticle.Speed = NumberRange.new(8, 15)
            celebParticle.SpreadAngle = Vector2.new(180, 180)
            celebParticle.LightEmission = 1
            celebParticle.Rate = 0
            celebParticle.Parent = model.PrimaryPart
            celebParticle:Emit(40)

            local celebSound = Instance.new("Sound")
            celebSound.SoundId = "rbxassetid://5765424583"
            celebSound.Volume = 0.6
            celebSound.Parent = model.PrimaryPart
            celebSound:Play()

            task.delay(2, function()
                if celebParticle and celebParticle.Parent then celebParticle:Destroy() end
                if celebSound and celebSound.Parent then celebSound:Destroy() end
            end)
        end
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
    DataStoreHandler.markDirty(player)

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

    -- Restore dining floor color
    local diningFloor = plot:FindFirstChild("DiningFloor")
    if diningFloor then
        diningFloor.Color = Color3.fromRGB(160, 110, 60)
    end

    -- Recreate claim button
    local base = plot:FindFirstChild("Base")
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

    -- Visual: show food on top of equipment
    local cookVisual
    local foodModelsFolder = ReplicatedStorage:FindFirstChild("FoodModels")
    local customFoodModel = foodModelsFolder and foodModelsFolder:FindFirstChild(food.id)

    if customFoodModel and customFoodModel:IsA("Model") then
        -- Use custom .rbxm model
        cookVisual = customFoodModel:Clone()
        cookVisual.Name = "CookingFood"
        -- Position it above equipment
        if cookVisual.PrimaryPart then
            local cf = cookVisual:GetBoundingBox()
            cookVisual:PivotTo(CFrame.new(equipment.PrimaryPart.Position + Vector3.new(0, 3, 0)))
        else
            -- No PrimaryPart - set all parts manually
            for _, p in ipairs(cookVisual:GetDescendants()) do
                if p:IsA("BasePart") then
                    cookVisual.PrimaryPart = p
                    cookVisual:PivotTo(CFrame.new(equipment.PrimaryPart.Position + Vector3.new(0, 3, 0)))
                    break
                end
            end
        end
        -- Anchor everything and disable collision
        for _, p in ipairs(cookVisual:GetDescendants()) do
            if p:IsA("BasePart") then
                p.Anchored = true
                p.CanCollide = false
            end
        end
        cookVisual.Parent = equipment
    else
        -- Fallback: colored block
        local part = Instance.new("Part")
        part.Name = "CookingFood"
        part.Size = Vector3.new(1.5, 0.8, 1.5)
        part.Position = equipment.PrimaryPart.Position + Vector3.new(0, 3, 0)
        part.Anchored = true
        part.Material = Enum.Material.SmoothPlastic
        part.Color = food.color
        part.CanCollide = false
        part.Parent = equipment
        cookVisual = part
    end

    -- Disable cook prompt while cooking
    if prompt then prompt.Enabled = false end

    -- Disable cycle prompt while cooking
    local cyclePrompt = equipment.PrimaryPart:FindFirstChild("CyclePrompt")
    if cyclePrompt then cyclePrompt.Enabled = false end

    -- Cooking particle effects based on equipment type
    local cookingParticle = nil
    local particleParent = equipment.PrimaryPart

    if equipmentId == "stove" or equipmentId == "grill" then
        -- Fire/heat sparks
        cookingParticle = Instance.new("ParticleEmitter")
        cookingParticle.Name = "CookingEffect"
        cookingParticle.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 160, 30)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 80, 20)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 50, 10)),
        })
        cookingParticle.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.3),
            NumberSequenceKeypoint.new(1, 0),
        })
        cookingParticle.Lifetime = NumberRange.new(0.5, 1.2)
        cookingParticle.Rate = 15
        cookingParticle.Speed = NumberRange.new(2, 5)
        cookingParticle.SpreadAngle = Vector2.new(20, 20)
        cookingParticle.LightEmission = 0.8
        cookingParticle.Parent = particleParent

    elseif equipmentId == "fryer" then
        -- Steam / bubbles
        cookingParticle = Instance.new("ParticleEmitter")
        cookingParticle.Name = "CookingEffect"
        cookingParticle.Color = ColorSequence.new(Color3.fromRGB(230, 230, 240))
        cookingParticle.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.2),
            NumberSequenceKeypoint.new(0.5, 0.5),
            NumberSequenceKeypoint.new(1, 0.1),
        })
        cookingParticle.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.3),
            NumberSequenceKeypoint.new(1, 1),
        })
        cookingParticle.Lifetime = NumberRange.new(0.8, 1.5)
        cookingParticle.Rate = 20
        cookingParticle.Speed = NumberRange.new(1, 3)
        cookingParticle.SpreadAngle = Vector2.new(30, 30)
        cookingParticle.LightEmission = 0.3
        cookingParticle.Parent = particleParent

    elseif equipmentId == "oven" then
        -- Warm glow (slow orange particles)
        cookingParticle = Instance.new("ParticleEmitter")
        cookingParticle.Name = "CookingEffect"
        cookingParticle.Color = ColorSequence.new(Color3.fromRGB(255, 180, 60))
        cookingParticle.Size = NumberSequence.new(0.4)
        cookingParticle.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5),
            NumberSequenceKeypoint.new(1, 1),
        })
        cookingParticle.Lifetime = NumberRange.new(1, 2)
        cookingParticle.Rate = 8
        cookingParticle.Speed = NumberRange.new(0.5, 1.5)
        cookingParticle.LightEmission = 0.6
        cookingParticle.Parent = particleParent

    else
        -- Generic sparkle for counter, sandwich_station, salad_bar, etc.
        cookingParticle = Instance.new("ParticleEmitter")
        cookingParticle.Name = "CookingEffect"
        cookingParticle.Color = ColorSequence.new(Color3.fromRGB(255, 255, 200))
        cookingParticle.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.15),
            NumberSequenceKeypoint.new(1, 0),
        })
        cookingParticle.Lifetime = NumberRange.new(0.4, 0.8)
        cookingParticle.Rate = 10
        cookingParticle.Speed = NumberRange.new(1, 2)
        cookingParticle.SpreadAngle = Vector2.new(40, 40)
        cookingParticle.LightEmission = 0.5
        cookingParticle.Parent = particleParent
    end

    -- Cooking timer
    task.spawn(function()
        task.wait(food.cookTime)

        -- Check still valid
        if not cookingState[userId] or not cookingState[userId][equipmentId] then
            if cookVisual and cookVisual.Parent then cookVisual:Destroy() end
            if cookingParticle and cookingParticle.Parent then cookingParticle:Destroy() end
            return
        end

        -- Stop cooking particles
        if cookingParticle and cookingParticle.Parent then
            cookingParticle:Destroy()
        end

        -- Cooking complete - change visual to show ready
        if cookVisual and cookVisual.Parent then
            if cookVisual:IsA("Model") then
                for _, p in ipairs(cookVisual:GetDescendants()) do
                    if p:IsA("BasePart") then
                        p.Material = Enum.Material.Neon
                    end
                end
            elseif cookVisual:IsA("BasePart") then
                cookVisual.Material = Enum.Material.Neon
            end
        end

        -- Completion sparkle burst
        if equipment and equipment.PrimaryPart then
            local completionBurst = Instance.new("ParticleEmitter")
            completionBurst.Name = "CompletionBurst"
            completionBurst.Color = ColorSequence.new(Color3.fromRGB(100, 255, 100))
            completionBurst.Size = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.5),
                NumberSequenceKeypoint.new(1, 0),
            })
            completionBurst.Lifetime = NumberRange.new(0.5, 1)
            completionBurst.Speed = NumberRange.new(5, 10)
            completionBurst.SpreadAngle = Vector2.new(180, 180)
            completionBurst.LightEmission = 1
            completionBurst.Rate = 0  -- emit via :Emit()
            completionBurst.Parent = equipment.PrimaryPart
            completionBurst:Emit(25)

            -- Play ding sound
            local ding = Instance.new("Sound")
            ding.SoundId = "rbxassetid://6042053626" -- short bell ding
            ding.Volume = 0.5
            ding.Parent = equipment.PrimaryPart
            ding:Play()

            -- Cleanup burst after it fades
            task.delay(1.5, function()
                if completionBurst and completionBurst.Parent then completionBurst:Destroy() end
                if ding and ding.Parent then ding:Destroy() end
            end)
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
                -- Re-enable cycle prompt
                local cycleP = equipment.PrimaryPart:FindFirstChild("CyclePrompt")
                if cycleP then cycleP.Enabled = true end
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
