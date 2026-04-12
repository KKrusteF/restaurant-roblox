--[[
    TycoonConfig - Central configuration for Restaurant Tycoon
    Place in: ReplicatedStorage > Modules
]]

local TycoonConfig = {}

-- ==========================================================
-- WORLD SETTINGS
-- ==========================================================

TycoonConfig.MAX_PLOTS = 8
TycoonConfig.PLOT_SIZE = 60
TycoonConfig.PLOT_SPACING = 80
TycoonConfig.PLOTS_PER_ROW = 4

-- ==========================================================
-- TIMING
-- ==========================================================

TycoonConfig.INCOME_TICK = 5          -- seconds between income payouts
TycoonConfig.AUTO_SAVE_INTERVAL = 60  -- seconds between auto-saves

-- ==========================================================
-- VISUAL
-- ==========================================================

TycoonConfig.TierColors = {
    [1] = Color3.fromRGB(75, 200, 75),     -- Green
    [2] = Color3.fromRGB(75, 130, 255),    -- Blue
    [3] = Color3.fromRGB(180, 75, 255),    -- Purple
    [4] = Color3.fromRGB(255, 200, 50),    -- Gold
}

TycoonConfig.EquipmentVisuals = {
    [1] = { size = Vector3.new(4, 4, 4), color = Color3.fromRGB(180, 120, 60) },
    [2] = { size = Vector3.new(5, 5, 5), color = Color3.fromRGB(100, 140, 180) },
    [3] = { size = Vector3.new(5, 6, 5), color = Color3.fromRGB(160, 100, 200) },
    [4] = { size = Vector3.new(8, 8, 8), color = Color3.fromRGB(200, 180, 50) },
}

-- ==========================================================
-- EQUIPMENT DEFINITIONS
-- { id, name, price, income per tick, tier }
-- Order is assigned automatically (index in array)
-- ==========================================================

-- Categories: Kitchen, Dining, Staff, Decor, Upgrades
-- modelSize: {columns, rows} in the equipment grid

TycoonConfig.Equipment = {
    -- Tier 1: Basic Kitchen ($0 - $2,000)
    { id = "counter",        name = "Counter",         price = 0,      income = 5,   tier = 1, category = "Kitchen",  modelSize = {1, 1} },
    { id = "cash_register",  name = "Cash Register",   price = 500,    income = 10,  tier = 1, category = "Staff",    modelSize = {1, 1} },
    { id = "small_table_1",  name = "Small Table",     price = 750,    income = 8,   tier = 1, category = "Dining",   modelSize = {1, 1} },
    { id = "stove",          name = "Stove",           price = 1000,   income = 15,  tier = 1, category = "Kitchen",  modelSize = {1, 1} },
    { id = "fridge",         name = "Refrigerator",    price = 1500,   income = 12,  tier = 1, category = "Kitchen",  modelSize = {1, 1} },
    { id = "sink",           name = "Sink",            price = 1800,   income = 10,  tier = 1, category = "Kitchen",  modelSize = {1, 1} },
    { id = "small_table_2",  name = "Small Table 2",   price = 2000,   income = 8,   tier = 1, category = "Dining",   modelSize = {1, 1} },
    { id = "sandwich_station", name = "Sandwich Station", price = 2200, income = 12,  tier = 1, category = "Kitchen",  modelSize = {1, 1} },
    { id = "salad_bar",     name = "Salad Bar",       price = 2500,   income = 11,  tier = 1, category = "Kitchen",  modelSize = {1, 1} },

    -- Tier 2: Expanded ($3,000 - $15,000)
    { id = "oven",           name = "Oven",            price = 3000,   income = 20,  tier = 2, category = "Kitchen",  modelSize = {1, 1} },
    { id = "grill",          name = "Grill",           price = 4500,   income = 25,  tier = 2, category = "Kitchen",  modelSize = {1, 1} },
    { id = "fryer",          name = "Deep Fryer",      price = 6000,   income = 30,  tier = 2, category = "Kitchen",  modelSize = {1, 1} },
    { id = "table_set_1",    name = "Dining Set",      price = 7500,   income = 22,  tier = 2, category = "Dining",   modelSize = {2, 1} },
    { id = "drinks_machine", name = "Drinks Machine",  price = 9000,   income = 28,  tier = 2, category = "Kitchen",  modelSize = {1, 1} },
    { id = "prep_station",   name = "Prep Station",    price = 11000,  income = 35,  tier = 2, category = "Kitchen",  modelSize = {1, 1} },
    { id = "freezer",        name = "Walk-in Freezer", price = 13000,  income = 38,  tier = 2, category = "Kitchen",  modelSize = {2, 1} },
    { id = "dishwasher",     name = "Dishwasher",      price = 15000,  income = 40,  tier = 2, category = "Kitchen",  modelSize = {1, 1} },

    -- Tier 3: Decorations & Dining ($20,000 - $100,000)
    { id = "booth_seats",    name = "Booth Seating",   price = 20000,  income = 45,  tier = 3, category = "Dining",   modelSize = {2, 1} },
    { id = "neon_sign",      name = "Neon Sign",       price = 30000,  income = 50,  tier = 3, category = "Decor",    modelSize = {2, 1} },
    { id = "jukebox",        name = "Jukebox",         price = 45000,  income = 55,  tier = 3, category = "Decor",    modelSize = {1, 1} },
    { id = "fountain",       name = "Fountain",        price = 65000,  income = 65,  tier = 3, category = "Decor",    modelSize = {2, 1} },
    { id = "vip_area",       name = "VIP Area",        price = 85000,  income = 80,  tier = 3, category = "Dining",   modelSize = {2, 2} },
    { id = "aquarium",       name = "Aquarium",        price = 100000, income = 90,  tier = 3, category = "Decor",    modelSize = {2, 1} },

    -- Tier 4: Expansion ($150,000+)
    { id = "chandelier",     name = "Chandelier",      price = 150000, income = 110, tier = 4, category = "Decor",    modelSize = {1, 1} },
    { id = "second_floor",   name = "Second Floor",    price = 250000, income = 150, tier = 4, category = "Upgrades", modelSize = {2, 2} },
    { id = "rooftop_dining", name = "Rooftop Dining",  price = 400000, income = 200, tier = 4, category = "Upgrades", modelSize = {2, 2} },
    { id = "drive_through",  name = "Drive-Through",   price = 600000, income = 300, tier = 4, category = "Upgrades", modelSize = {2, 2} },
}

-- Table IDs that count as seating for customers
TycoonConfig.TableEquipment = {
    small_table_1 = 1,   -- seats 1 customer
    small_table_2 = 1,
    table_set_1 = 2,     -- seats 2 customers
    booth_seats = 2,
    vip_area = 3,        -- seats 3 customers
}

-- Assign order and build lookup
TycoonConfig.EquipmentById = {}
for i, equip in ipairs(TycoonConfig.Equipment) do
    equip.order = i
    TycoonConfig.EquipmentById[equip.id] = equip
end

-- ==========================================================
-- POSITION HELPERS
-- ==========================================================

-- Equipment placement: kitchen in back (Z > 0), dining in front (Z < 0)
-- Decor along walls, upgrades in special positions
-- Plot is 60x60 studs, centered. X range: -30..30, Z range: -30..30
-- Kitchen zone: Z = 6..24   Dining zone: Z = -24..-6
local equipmentOffsets = {
    -- === TIER 1 ===
    -- Kitchen row (back, Z = 20)
    [1]  = Vector3.new(-20, 0,  20),  -- counter
    [2]  = Vector3.new(-10, 0,  20),  -- cash_register
    [4]  = Vector3.new(  0, 0,  20),  -- stove
    [5]  = Vector3.new( 10, 0,  20),  -- fridge

    -- Kitchen row 2 (Z = 12)
    [6]  = Vector3.new(-20, 0,  12),  -- sink
    [8]  = Vector3.new(-10, 0,  12),  -- sandwich_station
    [9]  = Vector3.new(  0, 0,  12),  -- salad_bar

    -- Dining (front, Z = -12 and -20)
    [3]  = Vector3.new(-12, 0, -12),  -- small_table_1
    [7]  = Vector3.new( 12, 0, -12),  -- small_table_2

    -- === TIER 2 ===
    -- Kitchen row 3 (Z = 20, right side)
    [10] = Vector3.new( 20, 0,  20),  -- oven
    [11] = Vector3.new( 20, 0,  12),  -- grill
    [12] = Vector3.new( 10, 0,  12),  -- fryer

    -- Kitchen row 4 (Z = 6)
    [14] = Vector3.new(-20, 0,  6),   -- drinks_machine
    [15] = Vector3.new(-10, 0,  6),   -- prep_station
    [16] = Vector3.new(  4, 0,  6),   -- freezer (2x1)
    [17] = Vector3.new( 18, 0,  6),   -- dishwasher

    -- Dining (front)
    [13] = Vector3.new(  0, 0, -20),  -- table_set_1 (2x1)

    -- === TIER 3 ===
    -- Dining
    [18] = Vector3.new(-14, 0, -20),  -- booth_seats (2x1)
    [22] = Vector3.new( 14, 0, -20),  -- vip_area (2x2)

    -- Decor along walls
    [19] = Vector3.new(  0, 8,  28),  -- neon_sign (2x1) — on back wall
    [20] = Vector3.new(-24, 0,  -4),  -- jukebox (1x1) — left wall
    [21] = Vector3.new( 24, 0,  -4),  -- fountain (2x1) — right wall area
    [23] = Vector3.new( 24, 0, -14),  -- aquarium (2x1) — right wall

    -- === TIER 4 ===
    [24] = Vector3.new(  0, 13,  0),  -- chandelier (1x1) — hung from ceiling
    [25] = Vector3.new(  0, 8,   0),  -- second_floor (2x2) — elevated platform
    [26] = Vector3.new(  0, 16,  0),  -- rooftop_dining (2x2) — above 2nd floor
    [27] = Vector3.new(  0, 0, -35),  -- drive_through (2x2) — outside front
}

function TycoonConfig.getEquipmentOffset(order)
    return equipmentOffsets[order] or Vector3.new(0, 0, 0)
end

-- Purchase buttons: line along the left side of plot
function TycoonConfig.getButtonOffset(order)
    local total = #TycoonConfig.Equipment
    local spacing = math.min(50 / math.max(total - 1, 1), 3)
    return Vector3.new(-35, 0, -25 + (order - 1) * spacing)
end

-- ==========================================================
-- REBIRTH
-- ==========================================================

TycoonConfig.Rebirth = {
    costs = {
        [1] = 0,
        [2] = 1000000,
        [3] = 5000000,
        [4] = 10000000,
        [5] = 50000000,
    },
}

function TycoonConfig.getRebirthCost(level)
    if level <= 0 then return 0 end
    if TycoonConfig.Rebirth.costs[level] then
        return TycoonConfig.Rebirth.costs[level]
    end
    return math.floor(50000000 * (2 ^ (level - 5)))
end

function TycoonConfig.getRebirthMultiplier(rebirthLevel)
    return 1 + (rebirthLevel * 0.5)
end

function TycoonConfig.isTycoonComplete(ownedEquipment)
    local ownedSet = {}
    for _, id in ipairs(ownedEquipment) do
        ownedSet[id] = true
    end
    for _, equip in ipairs(TycoonConfig.Equipment) do
        if not ownedSet[equip.id] then
            return false
        end
    end
    return true
end

-- ==========================================================
-- DAILY REWARDS
-- ==========================================================

TycoonConfig.DailyRewards = {
    [1] = 500,
    [2] = 1000,
    [3] = 2000,
    [4] = 3500,
    [5] = 5000,
    [6] = 7500,
    [7] = 15000,
}

-- ==========================================================
-- PROMO CODES
-- ==========================================================

TycoonConfig.PromoCodes = {
    LAUNCH2024 = { reward = 5000, description = "Launch bonus!" },
    TASTY = { reward = 2500, description = "Tasty bonus!" },
    VIP = { reward = 10000, description = "VIP reward!" },
    CHEF = { reward = 3000, description = "Chef bonus!" },
}

function TycoonConfig.getMaxCustomers(ownedEquipment)
    local total = 0
    for _, id in ipairs(ownedEquipment) do
        if TycoonConfig.TableEquipment[id] then
            total = total + TycoonConfig.TableEquipment[id]
        end
    end
    return total
end

function TycoonConfig.getDailyReward(streak)
    local day = ((streak - 1) % 7) + 1
    return TycoonConfig.DailyRewards[day] or 500
end

return TycoonConfig
