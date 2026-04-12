--[[
    MeshModelConfig - Maps equipment IDs to Roblox Toolbox asset IDs
    Place in: ReplicatedStorage > Modules
    
    How to use:
    1. Open Roblox Studio → Toolbox → search for equipment (e.g. "restaurant stove")
    2. Find a free model you like → click it → copy the Asset ID from the URL
    3. Paste the ID into the assetId field below for that equipment
    4. Adjust targetSize (bounding box), rotation (Y degrees), seatOffsets if needed
    5. Test in Studio — model loads automatically, falls back to Parts on failure
    
    Fields:
      assetId      = Roblox asset ID (number). 0 = skip, use procedural Part builder
      targetSize   = Vector3 bounding box the model should be scaled to fit
      rotation     = Y-axis rotation in degrees (default 0)
      seatOffsets  = table of Vector3 offsets for Seat objects (dining items only)
      promptPart   = name of part to attach ProximityPrompt to (nil = PrimaryPart)
      childName    = name of specific child to extract from a multi-model pack asset
                     (case-insensitive, supports partial match). nil = use first Model child
]]

local MeshModelConfig = {}

-- Kitchen pack asset: contains multiple kitchen objects in one download
-- Used by fridge, sink, oven, grill, fryer, dishwasher, freezer, sandwich_station, salad_bar
local KITCHEN_PACK = 97612024203708

MeshModelConfig.Models = {

    -- ============================================================
    -- TIER 1: Basic Kitchen & Dining ($0 - $2,500)
    -- ============================================================

    counter = {
        assetId    = 122856067921981,  -- Basic Counter
        targetSize = Vector3.new(6, 2.5, 2.7),
        rotation   = 0,
        -- Alternatives:
        -- 96483152956686  (Chinese restaurant counter)
    },
    cash_register = {
        assetId    = 81478342418484,   -- Cashier
        targetSize = Vector3.new(3, 2.7, 2.8),
        rotation   = 0,
    },
    small_table_1 = {
        assetId    = 133738079979106,  -- Cafe Table Chair Restaurant Seating
        targetSize = Vector3.new(4, 3.2, 5.5),
        rotation   = 0,
        seatOffsets = { Vector3.new(0, 0, -2) },
    },
    stove = {
        assetId    = 103826508234001,  -- Cook Stove Kitchen Utensil Food Restaurant RP
        targetSize = Vector3.new(4.5, 3.5, 3),
        rotation   = 0,
    },
    fridge = {
        assetId    = KITCHEN_PACK,
        childName  = "Fridge",
        targetSize = Vector3.new(3.5, 6, 3),
        rotation   = 0,
    },
    sink = {
        assetId    = KITCHEN_PACK,
        childName  = "Sink",
        targetSize = Vector3.new(4, 2.4, 3),
        rotation   = 0,
    },
    small_table_2 = {
        assetId    = 0,
        targetSize = Vector3.new(4, 2.5, 3.5),
        rotation   = 0,
        seatOffsets = { Vector3.new(0, 0, -1.5) },
    },
    sandwich_station = {
        assetId    = KITCHEN_PACK,
        childName  = "Sandwich",
        targetSize = Vector3.new(6, 3.2, 3.5),
        rotation   = 0,
    },
    salad_bar = {
        assetId    = KITCHEN_PACK,
        childName  = "Salad",
        targetSize = Vector3.new(6, 4.5, 3.5),
        rotation   = 0,
    },

    -- ============================================================
    -- TIER 2: Expanded ($3,000 - $15,000)
    -- ============================================================

    oven = {
        assetId    = KITCHEN_PACK,
        childName  = "Oven",
        targetSize = Vector3.new(4, 4, 3.5),
        rotation   = 0,
    },
    grill = {
        assetId    = KITCHEN_PACK,
        childName  = "Grill",
        targetSize = Vector3.new(5, 3, 3),
        rotation   = 0,
    },
    fryer = {
        assetId    = KITCHEN_PACK,
        childName  = "Fryer",
        targetSize = Vector3.new(3.5, 3.2, 2.5),
        rotation   = 0,
    },
    table_set_1 = {
        assetId    = 0,
        targetSize = Vector3.new(5, 3, 4.5),
        rotation   = 0,
        seatOffsets = { Vector3.new(-2, 0, 0), Vector3.new(2, 0, 0) },
    },
    drinks_machine = {
        assetId    = 0,
        targetSize = Vector3.new(3, 5, 2.5),
        rotation   = 0,
    },
    prep_station = {
        assetId    = 113365833954344,  -- Kitchen Counter
        targetSize = Vector3.new(5, 3.6, 3),
        rotation   = 0,
    },
    freezer = {
        assetId    = KITCHEN_PACK,
        childName  = "Freezer",
        targetSize = Vector3.new(6, 7, 5),
        rotation   = 0,
    },
    dishwasher = {
        assetId    = KITCHEN_PACK,
        childName  = "Dishwasher",
        targetSize = Vector3.new(3, 3, 3),
        rotation   = 0,
    },

    -- ============================================================
    -- TIER 3: Decorations & Premium Dining ($20,000 - $100,000)
    -- ============================================================

    booth_seats = {
        assetId    = 121573209276675,  -- Retro Diner Booth
        targetSize = Vector3.new(4, 3.5, 5.5),
        rotation   = 0,
        seatOffsets = { Vector3.new(0, 0, -2), Vector3.new(0, 0, 2) },
    },
    neon_sign = {
        assetId    = 140599568592897,  -- Burger King Fast Food Restaurant Neon Sign
        targetSize = Vector3.new(8, 3, 0.5),
        rotation   = 0,
    },
    jukebox = {
        assetId    = 115919285098564,  -- Retro Table Large Vintage Build jukebox
        targetSize = Vector3.new(3, 5.5, 2.5),
        rotation   = 0,
    },
    fountain = {
        assetId    = 0,
        targetSize = Vector3.new(6, 5.5, 6),
        rotation   = 0,
    },
    vip_area = {
        assetId    = 0,
        targetSize = Vector3.new(8, 3, 6),
        rotation   = 0,
        seatOffsets = { Vector3.new(-2, 0, 0), Vector3.new(2, 0, 0), Vector3.new(0, 0, -2) },
    },
    aquarium = {
        assetId    = 126570906015820,  -- RECTANGLE FISH TANK Colorful Decor RP Aquarium
        targetSize = Vector3.new(6, 5, 3),
        rotation   = 0,
    },

    -- ============================================================
    -- TIER 4: Expansion ($150,000+)
    -- ============================================================

    chandelier = {
        assetId    = 0,
        targetSize = Vector3.new(5, 8, 5),
        rotation   = 0,
    },
    second_floor = {
        assetId    = 0,
        targetSize = Vector3.new(14, 8.5, 10),
        rotation   = 0,
    },
    rooftop_dining = {
        assetId    = 0,
        targetSize = Vector3.new(12, 5.5, 10),
        rotation   = 0,
    },
    drive_through = {
        assetId    = 0,
        targetSize = Vector3.new(6, 8, 17),
        rotation   = 0,
    },
}

return MeshModelConfig
