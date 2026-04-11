--[[
    DataTemplate - Default player data structure
    Place in: ReplicatedStorage > Modules
    
    When adding new fields, bump dataVersion.
    The DataStoreHandler will auto-fill missing fields on load.
]]

local DataTemplate = {
    dataVersion = 3,
    money = 100,            -- Starting cash
    rebirths = 0,
    ownedEquipment = {},    -- { "counter", "stove", ... }
    totalEarned = 0,
    lastLogin = 0,          -- os.time()
    loginStreak = 0,
    redeemedCodes = {},     -- { "LAUNCH2024", ... }
    customersServed = 0,
    hiredStaff = {},        -- { "counter", "stove", ... } (auto-cook)
    achievements = {},      -- { "first_equipment", "ten_customers", ... }
}

return DataTemplate
