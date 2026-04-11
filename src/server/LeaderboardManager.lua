--[[
    LeaderboardManager - Global leaderboard using OrderedDataStore
    Place in: ServerScriptService > Server (ModuleScript)
    
    Tracks top players by total earnings.
    Creates an in-game SurfaceGui billboard at world origin.
    Updates every 60 seconds.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes -- set in init()

local LeaderboardManager = {}

local LEADERBOARD_KEY = "TotalEarned_v1"
local UPDATE_INTERVAL = 60
local MAX_ENTRIES = 10

local orderedStore
local leaderboardPart
local leaderboardSurface

-- ============================================================
-- VISUAL BILLBOARD
-- ============================================================

local function createBillboard()
    -- Create a hovering billboard part near spawn
    leaderboardPart = Instance.new("Part")
    leaderboardPart.Name = "LeaderboardBoard"
    leaderboardPart.Size = Vector3.new(14, 10, 1)
    leaderboardPart.Position = Vector3.new(0, 12, -40)
    leaderboardPart.Anchored = true
    leaderboardPart.CanCollide = false
    leaderboardPart.Material = Enum.Material.SmoothPlastic
    leaderboardPart.Color = Color3.fromRGB(25, 25, 40)
    leaderboardPart.Parent = workspace

    -- Gold frame
    local frame = Instance.new("Part")
    frame.Name = "Frame"
    frame.Size = Vector3.new(14.4, 10.4, 0.3)
    frame.Position = leaderboardPart.Position + Vector3.new(0, 0, 0.3)
    frame.Anchored = true
    frame.CanCollide = false
    frame.Material = Enum.Material.SmoothPlastic
    frame.Color = Color3.fromRGB(200, 160, 50)
    frame.Parent = leaderboardPart

    -- SurfaceGui on the front face
    leaderboardSurface = Instance.new("SurfaceGui")
    leaderboardSurface.Name = "LeaderboardSurface"
    leaderboardSurface.Face = Enum.NormalId.Back
    leaderboardSurface.CanvasSize = Vector2.new(700, 500)
    leaderboardSurface.Parent = leaderboardPart

    -- Title
    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Size = UDim2.new(1, 0, 0, 60)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 215, 0)
    title.Text = "🏆 TOP EARNERS 🏆"
    title.TextScaled = true
    title.Font = Enum.Font.GothamBold
    title.Parent = leaderboardSurface

    -- Entries container
    local container = Instance.new("Frame")
    container.Name = "Entries"
    container.Size = UDim2.new(1, -20, 1, -70)
    container.Position = UDim2.new(0, 10, 0, 65)
    container.BackgroundTransparency = 1
    container.Parent = leaderboardSurface

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 3)
    layout.Parent = container

    -- Create empty rows
    for i = 1, MAX_ENTRIES do
        local row = Instance.new("Frame")
        row.Name = "Row_" .. i
        row.Size = UDim2.new(1, 0, 0, 38)
        row.LayoutOrder = i
        row.BackgroundColor3 = (i <= 3) and Color3.fromRGB(50, 40, 20) or Color3.fromRGB(35, 35, 50)
        row.BackgroundTransparency = 0.3
        row.Parent = container

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = row

        local rankLabel = Instance.new("TextLabel")
        rankLabel.Name = "Rank"
        rankLabel.Size = UDim2.new(0, 50, 1, 0)
        rankLabel.BackgroundTransparency = 1
        rankLabel.TextColor3 = (i == 1) and Color3.fromRGB(255, 215, 0) or
            (i == 2) and Color3.fromRGB(200, 200, 210) or
            (i == 3) and Color3.fromRGB(205, 127, 50) or Color3.fromRGB(180, 180, 180)
        rankLabel.Text = "#" .. i
        rankLabel.TextScaled = true
        rankLabel.Font = Enum.Font.GothamBold
        rankLabel.Parent = row

        local nameLabel = Instance.new("TextLabel")
        nameLabel.Name = "PlayerName"
        nameLabel.Size = UDim2.new(0.55, 0, 1, 0)
        nameLabel.Position = UDim2.new(0, 55, 0, 0)
        nameLabel.BackgroundTransparency = 1
        nameLabel.TextColor3 = Color3.new(1, 1, 1)
        nameLabel.Text = "---"
        nameLabel.TextScaled = true
        nameLabel.Font = Enum.Font.Gotham
        nameLabel.TextXAlignment = Enum.TextXAlignment.Left
        nameLabel.Parent = row

        local scoreLabel = Instance.new("TextLabel")
        scoreLabel.Name = "Score"
        scoreLabel.Size = UDim2.new(0.3, -10, 1, 0)
        scoreLabel.Position = UDim2.new(0.7, 0, 0, 0)
        scoreLabel.BackgroundTransparency = 1
        scoreLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
        scoreLabel.Text = "$0"
        scoreLabel.TextScaled = true
        scoreLabel.Font = Enum.Font.GothamBold
        scoreLabel.TextXAlignment = Enum.TextXAlignment.Right
        scoreLabel.Parent = row
    end
end

local function formatMoney(amount)
    if amount >= 1e6 then
        return string.format("$%.1fM", amount / 1e6)
    elseif amount >= 1e3 then
        return string.format("$%.1fK", amount / 1e3)
    end
    return "$" .. tostring(amount)
end

local function updateBillboard(entries)
    if not leaderboardSurface then return end
    local container = leaderboardSurface:FindFirstChild("Entries")
    if not container then return end

    for i = 1, MAX_ENTRIES do
        local row = container:FindFirstChild("Row_" .. i)
        if not row then continue end

        local entry = entries[i]
        local nameLabel = row:FindFirstChild("PlayerName")
        local scoreLabel = row:FindFirstChild("Score")

        if entry then
            if nameLabel then nameLabel.Text = entry.name end
            if scoreLabel then scoreLabel.Text = formatMoney(entry.score) end
        else
            if nameLabel then nameLabel.Text = "---" end
            if scoreLabel then scoreLabel.Text = "$0" end
        end
    end
end

-- ============================================================
-- DATA STORE OPERATIONS
-- ============================================================

local function fetchLeaderboard()
    if not orderedStore then return {} end

    local success, pages = pcall(function()
        return orderedStore:GetSortedAsync(false, MAX_ENTRIES)
    end)

    if not success or not pages then return {} end

    local entries = {}
    local data = pages:GetCurrentPage()
    for rank, entry in ipairs(data) do
        -- entry.key is the userId as string
        local userId = tonumber(entry.key)
        local playerName = "Player"
        if userId then
            local s, name = pcall(function()
                return Players:GetNameFromUserIdAsync(userId)
            end)
            if s and name then
                playerName = name
            end
        end
        table.insert(entries, {
            rank = rank,
            name = playerName,
            score = entry.value,
        })
    end
    return entries
end

function LeaderboardManager.updatePlayerScore(player)
    if not orderedStore then return end

    local DataStoreHandler = require(script.Parent.DataStoreHandler)
    local data = DataStoreHandler.getData(player)
    if not data then return end

    local totalEarned = data.totalEarned or 0
    if totalEarned <= 0 then return end

    pcall(function()
        orderedStore:SetAsync(tostring(player.UserId), totalEarned)
    end)
end

-- ============================================================
-- PUBLIC API
-- ============================================================

function LeaderboardManager.init()
    Remotes = ReplicatedStorage:WaitForChild("Remotes")

    local success, store = pcall(function()
        return DataStoreService:GetOrderedDataStore(LEADERBOARD_KEY)
    end)
    if success then
        orderedStore = store
    else
        warn("[LeaderboardManager] Failed to get OrderedDataStore: " .. tostring(store))
    end

    createBillboard()

    -- Update loop
    task.spawn(function()
        while true do
            -- Update all online player scores
            for _, player in ipairs(Players:GetPlayers()) do
                task.spawn(function()
                    LeaderboardManager.updatePlayerScore(player)
                end)
            end

            -- Fetch and display
            task.wait(2) -- Small delay to let scores write
            local entries = fetchLeaderboard()
            updateBillboard(entries)

            task.wait(UPDATE_INTERVAL)
        end
    end)
end

function LeaderboardManager.getTopPlayers(player)
    local entries = fetchLeaderboard()
    Remotes.LeaderboardData:FireClient(player, entries)
end

return LeaderboardManager
