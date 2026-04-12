--[[
    FoodMenu - Food item definitions for cooking/serving system
    Place in: ReplicatedStorage > Modules (ModuleScript)
    
    Each food has: name, required equipment, cook time, sell price, color.
    Players cook food on equipment, then serve to customers for bonus income.
]]

local FoodMenu = {}

FoodMenu.Items = {
    -- Basic foods (Tier 1 equipment)
    {
        id = "coffee",
        name = "Coffee",
        requiredEquipment = "counter",
        cookTime = 3,
        sellPrice = 8,
        color = Color3.fromRGB(100, 60, 30),
    },
    {
        id = "sandwich",
        name = "Sandwich",
        requiredEquipment = "sandwich_station",
        cookTime = 4,
        sellPrice = 12,
        color = Color3.fromRGB(210, 180, 100),
    },
    {
        id = "soup",
        name = "Soup",
        requiredEquipment = "stove",
        cookTime = 6,
        sellPrice = 15,
        color = Color3.fromRGB(200, 120, 40),
    },
    {
        id = "salad",
        name = "Salad",
        requiredEquipment = "salad_bar",
        cookTime = 3,
        sellPrice = 10,
        color = Color3.fromRGB(80, 180, 60),
    },

    -- Tier 2 equipment foods
    {
        id = "pizza",
        name = "Pizza",
        requiredEquipment = "oven",
        cookTime = 8,
        sellPrice = 25,
        color = Color3.fromRGB(230, 160, 50),
    },
    {
        id = "burger",
        name = "Burger",
        requiredEquipment = "grill",
        cookTime = 5,
        sellPrice = 20,
        color = Color3.fromRGB(160, 100, 40),
    },
    {
        id = "steak",
        name = "Steak",
        requiredEquipment = "grill",
        cookTime = 10,
        sellPrice = 40,
        color = Color3.fromRGB(140, 60, 50),
    },
    {
        id = "fries",
        name = "Fries",
        requiredEquipment = "fryer",
        cookTime = 4,
        sellPrice = 10,
        color = Color3.fromRGB(240, 210, 80),
    },
    {
        id = "chicken_wings",
        name = "Chicken Wings",
        requiredEquipment = "fryer",
        cookTime = 7,
        sellPrice = 22,
        color = Color3.fromRGB(200, 140, 60),
    },
    {
        id = "soda",
        name = "Soda",
        requiredEquipment = "drinks_machine",
        cookTime = 2,
        sellPrice = 6,
        color = Color3.fromRGB(180, 50, 50),
    },
    {
        id = "smoothie",
        name = "Smoothie",
        requiredEquipment = "drinks_machine",
        cookTime = 4,
        sellPrice = 14,
        color = Color3.fromRGB(200, 100, 180),
    },
    {
        id = "bread",
        name = "Fresh Bread",
        requiredEquipment = "oven",
        cookTime = 6,
        sellPrice = 12,
        color = Color3.fromRGB(200, 170, 100),
    },

    -- New station foods
    {
        id = "panini",
        name = "Panini",
        requiredEquipment = "sandwich_station",
        cookTime = 5,
        sellPrice = 15,
        color = Color3.fromRGB(190, 150, 70),
    },
    {
        id = "fruit_bowl",
        name = "Fruit Bowl",
        requiredEquipment = "salad_bar",
        cookTime = 3,
        sellPrice = 13,
        color = Color3.fromRGB(230, 100, 140),
    },
}

-- Build lookup by id
FoodMenu.ById = {}
for _, food in ipairs(FoodMenu.Items) do
    FoodMenu.ById[food.id] = food
end

-- Build lookup by required equipment
FoodMenu.ByEquipment = {}
for _, food in ipairs(FoodMenu.Items) do
    if not FoodMenu.ByEquipment[food.requiredEquipment] then
        FoodMenu.ByEquipment[food.requiredEquipment] = {}
    end
    table.insert(FoodMenu.ByEquipment[food.requiredEquipment], food)
end

-- Get random food for a customer based on available equipment
function FoodMenu.getRandomOrder(ownedEquipment)
    local available = {}
    local ownedSet = {}
    for _, id in ipairs(ownedEquipment) do
        ownedSet[id] = true
    end

    for _, food in ipairs(FoodMenu.Items) do
        if ownedSet[food.requiredEquipment] then
            table.insert(available, food)
        end
    end

    if #available == 0 then return nil end
    return available[math.random(1, #available)]
end

-- Equipment ids that can cook
FoodMenu.CookableEquipment = {}
for equipId, _ in pairs(FoodMenu.ByEquipment) do
    FoodMenu.CookableEquipment[equipId] = true
end

return FoodMenu
