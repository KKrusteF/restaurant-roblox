--[[
    ShopHUD - Equipment browse & purchase interface
    Place in: StarterPlayer > StarterPlayerScripts > Client (ModuleScript)
    
    Grid view of all equipment sorted by category with
    owned / affordable / locked styling. Purchase button fires remote.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TycoonConfig = require(Modules:WaitForChild("TycoonConfig"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ShopHUD = {}

local screenGui
local mainFrame
local contentFrame
local isOpen = false

local CATEGORIES = { "Kitchen", "Dining", "Decor", "Upgrades" }
local CATEGORY_COLORS = {
    Kitchen  = Color3.fromRGB(220, 80, 60),
    Dining   = Color3.fromRGB(60, 160, 220),
    Decor    = Color3.fromRGB(100, 200, 100),
    Upgrades = Color3.fromRGB(200, 160, 60),
}

local function formatMoney(amount)
    if amount >= 1e6 then
        return string.format("$%.1fM", amount / 1e6)
    elseif amount >= 1e3 then
        return string.format("$%.1fK", amount / 1e3)
    end
    return "$" .. tostring(amount)
end

function ShopHUD.init()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ShopHUD"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder = 15
    screenGui.Parent = playerGui

    -- Backdrop
    local backdrop = Instance.new("Frame")
    backdrop.Name = "Backdrop"
    backdrop.Size = UDim2.new(1, 0, 1, 0)
    backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
    backdrop.BackgroundTransparency = 0.5
    backdrop.BorderSizePixel = 0
    backdrop.Visible = false
    backdrop.Parent = screenGui

    backdrop.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or
           input.UserInputType == Enum.UserInputType.Touch then
            ShopHUD.close()
        end
    end)

    -- Main panel
    mainFrame = Instance.new("Frame")
    mainFrame.Name = "ShopPanel"
    mainFrame.Size = UDim2.new(0, 520, 0, 450)
    mainFrame.Position = UDim2.new(0.5, -260, 0.5, -225)
    mainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
    mainFrame.BorderSizePixel = 0
    mainFrame.Visible = false
    mainFrame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = mainFrame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 200, 50)
    stroke.Thickness = 2
    stroke.Parent = mainFrame

    -- Title
    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Size = UDim2.new(1, -50, 0, 40)
    title.Position = UDim2.new(0, 15, 0, 5)
    title.BackgroundTransparency = 1
    title.Text = "🏪 Equipment Shop"
    title.TextColor3 = Color3.fromRGB(255, 220, 100)
    title.TextSize = 22
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = mainFrame

    -- Close button
    local closeBtn = Instance.new("TextButton")
    closeBtn.Name = "Close"
    closeBtn.Size = UDim2.new(0, 32, 0, 32)
    closeBtn.Position = UDim2.new(1, -40, 0, 8)
    closeBtn.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeBtn.Text = "X"
    closeBtn.TextSize = 18
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.Parent = mainFrame

    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(0, 8)
    closeCorner.Parent = closeBtn

    closeBtn.MouseButton1Click:Connect(function()
        ShopHUD.close()
    end)

    -- Category tabs
    local tabBar = Instance.new("Frame")
    tabBar.Name = "TabBar"
    tabBar.Size = UDim2.new(1, -20, 0, 32)
    tabBar.Position = UDim2.new(0, 10, 0, 48)
    tabBar.BackgroundTransparency = 1
    tabBar.Parent = mainFrame

    local tabLayout = Instance.new("UIListLayout")
    tabLayout.FillDirection = Enum.FillDirection.Horizontal
    tabLayout.Padding = UDim.new(0, 6)
    tabLayout.Parent = tabBar

    for _, cat in ipairs(CATEGORIES) do
        local tab = Instance.new("TextButton")
        tab.Name = "Tab_" .. cat
        tab.Size = UDim2.new(0, 115, 0, 30)
        tab.BackgroundColor3 = CATEGORY_COLORS[cat] or Color3.fromRGB(80, 80, 80)
        tab.BackgroundTransparency = 0.5
        tab.TextColor3 = Color3.new(1, 1, 1)
        tab.Text = cat
        tab.TextSize = 14
        tab.Font = Enum.Font.GothamBold
        tab.Parent = tabBar

        local tc = Instance.new("UICorner")
        tc.CornerRadius = UDim.new(0, 8)
        tc.Parent = tab

        tab.MouseButton1Click:Connect(function()
            ShopHUD.showCategory(cat)
        end)
    end

    -- Scrolling content area
    contentFrame = Instance.new("ScrollingFrame")
    contentFrame.Name = "Content"
    contentFrame.Size = UDim2.new(1, -20, 1, -95)
    contentFrame.Position = UDim2.new(0, 10, 0, 88)
    contentFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 30)
    contentFrame.BackgroundTransparency = 0.3
    contentFrame.BorderSizePixel = 0
    contentFrame.ScrollBarThickness = 6
    contentFrame.ScrollBarImageColor3 = Color3.fromRGB(255, 200, 50)
    contentFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    contentFrame.Parent = mainFrame

    local contentCorner = Instance.new("UICorner")
    contentCorner.CornerRadius = UDim.new(0, 8)
    contentCorner.Parent = contentFrame

    local gridLayout = Instance.new("UIGridLayout")
    gridLayout.Name = "Grid"
    gridLayout.CellSize = UDim2.new(0, 230, 0, 80)
    gridLayout.CellPadding = UDim2.new(0, 8, 0, 8)
    gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
    gridLayout.Parent = contentFrame

    local gridPadding = Instance.new("UIPadding")
    gridPadding.PaddingTop = UDim.new(0, 6)
    gridPadding.PaddingLeft = UDim.new(0, 6)
    gridPadding.Parent = contentFrame
end

function ShopHUD.open()
    if isOpen then return end
    isOpen = true

    local backdrop = screenGui:FindFirstChild("Backdrop")
    if backdrop then backdrop.Visible = true end
    mainFrame.Visible = true
    mainFrame.Size = UDim2.new(0, 0, 0, 0)
    mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    TweenService:Create(mainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 520, 0, 450),
        Position = UDim2.new(0.5, -260, 0.5, -225),
    }):Play()

    ShopHUD.showCategory("Kitchen")
end

function ShopHUD.close()
    if not isOpen then return end
    isOpen = false

    local backdrop = screenGui:FindFirstChild("Backdrop")
    if backdrop then backdrop.Visible = false end

    local tween = TweenService:Create(mainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
        Size = UDim2.new(0, 0, 0, 0),
        Position = UDim2.new(0.5, 0, 0.5, 0),
    })
    tween:Play()
    tween.Completed:Connect(function()
        mainFrame.Visible = false
    end)
end

function ShopHUD.toggle()
    if isOpen then
        ShopHUD.close()
    else
        ShopHUD.open()
    end
end

function ShopHUD.showCategory(category)
    -- Highlight active tab
    local tabBar = mainFrame:FindFirstChild("TabBar")
    if tabBar then
        for _, tab in ipairs(tabBar:GetChildren()) do
            if tab:IsA("TextButton") then
                local cat = string.gsub(tab.Name, "Tab_", "")
                tab.BackgroundTransparency = (cat == category) and 0.1 or 0.6
            end
        end
    end

    -- Clear content
    for _, child in ipairs(contentFrame:GetChildren()) do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end

    -- Get player money
    local money = 0
    local leaderstats = player:FindFirstChild("leaderstats")
    if leaderstats then
        local moneyVal = leaderstats:FindFirstChild("Money")
        if moneyVal then money = moneyVal.Value end
    end

    -- Get owned equipment
    local ownedSet = {}
    local ownedFolder = player:FindFirstChild("OwnedEquipment")
    if ownedFolder then
        for _, v in ipairs(ownedFolder:GetChildren()) do
            ownedSet[v.Name] = true
        end
    end

    -- Filter equipment by category
    local items = {}
    for _, eq in ipairs(TycoonConfig.Equipment) do
        if eq.category == category then
            table.insert(items, eq)
        end
    end

    -- Sort by price
    table.sort(items, function(a, b) return a.price < b.price end)

    for i, eq in ipairs(items) do
        local owned = ownedSet[eq.id] or false
        local canAfford = money >= eq.price

        local card = Instance.new("Frame")
        card.Name = "Card_" .. eq.id
        card.LayoutOrder = i
        card.BackgroundColor3 = owned and Color3.fromRGB(30, 80, 40) or
            (canAfford and Color3.fromRGB(35, 35, 55) or Color3.fromRGB(50, 30, 30))
        card.BorderSizePixel = 0
        card.Parent = contentFrame

        local cardCorner = Instance.new("UICorner")
        cardCorner.CornerRadius = UDim.new(0, 8)
        cardCorner.Parent = card

        local cardStroke = Instance.new("UIStroke")
        cardStroke.Color = owned and Color3.fromRGB(80, 200, 80) or
            (canAfford and Color3.fromRGB(255, 200, 50) or Color3.fromRGB(100, 50, 50))
        cardStroke.Thickness = 1
        cardStroke.Parent = card

        -- Equipment name
        local nameLabel = Instance.new("TextLabel")
        nameLabel.Size = UDim2.new(1, -10, 0, 22)
        nameLabel.Position = UDim2.new(0, 8, 0, 5)
        nameLabel.BackgroundTransparency = 1
        nameLabel.Text = eq.name
        nameLabel.TextColor3 = Color3.new(1, 1, 1)
        nameLabel.TextSize = 14
        nameLabel.Font = Enum.Font.GothamBold
        nameLabel.TextXAlignment = Enum.TextXAlignment.Left
        nameLabel.Parent = card

        -- Tier badge
        local tierLabel = Instance.new("TextLabel")
        tierLabel.Size = UDim2.new(0, 40, 0, 16)
        tierLabel.Position = UDim2.new(1, -50, 0, 6)
        tierLabel.BackgroundColor3 = CATEGORY_COLORS[category] or Color3.fromRGB(80, 80, 80)
        tierLabel.BackgroundTransparency = 0.4
        tierLabel.TextColor3 = Color3.new(1, 1, 1)
        tierLabel.Text = "T" .. eq.tier
        tierLabel.TextSize = 11
        tierLabel.Font = Enum.Font.GothamBold
        tierLabel.Parent = card

        local tierCorner = Instance.new("UICorner")
        tierCorner.CornerRadius = UDim.new(0, 4)
        tierCorner.Parent = tierLabel

        -- Price / status
        local statusLabel = Instance.new("TextLabel")
        statusLabel.Size = UDim2.new(0.5, -5, 0, 18)
        statusLabel.Position = UDim2.new(0, 8, 0, 30)
        statusLabel.BackgroundTransparency = 1
        statusLabel.TextSize = 12
        statusLabel.Font = Enum.Font.Gotham
        statusLabel.TextXAlignment = Enum.TextXAlignment.Left
        statusLabel.Parent = card

        if owned then
            statusLabel.Text = "✅ Owned"
            statusLabel.TextColor3 = Color3.fromRGB(100, 220, 100)
        else
            statusLabel.Text = formatMoney(eq.price)
            statusLabel.TextColor3 = canAfford and Color3.fromRGB(255, 220, 100) or Color3.fromRGB(200, 80, 80)
        end

        -- Income info
        local incomeLabel = Instance.new("TextLabel")
        incomeLabel.Size = UDim2.new(0.5, -5, 0, 18)
        incomeLabel.Position = UDim2.new(0, 8, 0, 50)
        incomeLabel.BackgroundTransparency = 1
        incomeLabel.Text = "💰 " .. formatMoney(eq.income) .. "/tick"
        incomeLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
        incomeLabel.TextSize = 11
        incomeLabel.Font = Enum.Font.Gotham
        incomeLabel.TextXAlignment = Enum.TextXAlignment.Left
        incomeLabel.Parent = card

        -- Buy button (if not owned)
        if not owned then
            local buyBtn = Instance.new("TextButton")
            buyBtn.Name = "Buy"
            buyBtn.Size = UDim2.new(0, 70, 0, 28)
            buyBtn.Position = UDim2.new(1, -80, 1, -36)
            buyBtn.BackgroundColor3 = canAfford and Color3.fromRGB(50, 180, 80) or Color3.fromRGB(80, 80, 80)
            buyBtn.TextColor3 = Color3.new(1, 1, 1)
            buyBtn.Text = canAfford and "Buy" or "Locked"
            buyBtn.TextSize = 13
            buyBtn.Font = Enum.Font.GothamBold
            buyBtn.AutoButtonColor = canAfford
            buyBtn.Parent = card

            local btnCorner = Instance.new("UICorner")
            btnCorner.CornerRadius = UDim.new(0, 6)
            btnCorner.Parent = buyBtn

            if canAfford then
                buyBtn.MouseButton1Click:Connect(function()
                    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
                    if remotes then
                        local remote = remotes:FindFirstChild("PurchaseEquipment")
                        if remote then
                            remote:FireServer(eq.id)
                            -- Refresh after short delay
                            task.delay(0.5, function()
                                if isOpen then
                                    ShopHUD.showCategory(category)
                                end
                            end)
                        end
                    end
                end)
            end
        end
    end

    -- Update canvas size
    local grid = contentFrame:FindFirstChild("Grid")
    if grid then
        contentFrame.CanvasSize = UDim2.new(0, 0, 0, grid.AbsoluteContentSize.Y + 20)
    end
end

function ShopHUD.isShopOpen()
    return isOpen
end

return ShopHUD
