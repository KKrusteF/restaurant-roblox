--[[
    InteractionHUD - Client-side cooking/serving UI
    Place in: StarterPlayer > StarterPlayerScripts > Client (ModuleScript)
    
    Shows cooking progress bars, active customer orders,
    and serve bonus popups.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local FoodMenu = require(Modules.FoodMenu)

local InteractionHUD = {}

local screenGui
local cookingFrame
local ordersFrame
local activeCookBars = {} -- [equipmentId] = frame

-- ============================================================
-- INIT
-- ============================================================

function InteractionHUD.init()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "InteractionHUD"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui

    -- ==============================
    -- COOKING PROGRESS (bottom-left)
    -- ==============================
    cookingFrame = Instance.new("Frame")
    cookingFrame.Name = "CookingBars"
    cookingFrame.Size = UDim2.new(0, 220, 0, 200)
    cookingFrame.Position = UDim2.new(0, 15, 1, -215)
    cookingFrame.BackgroundTransparency = 1
    cookingFrame.Parent = screenGui

    local cookLayout = Instance.new("UIListLayout")
    cookLayout.SortOrder = Enum.SortOrder.LayoutOrder
    cookLayout.Padding = UDim.new(0, 5)
    cookLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    cookLayout.Parent = cookingFrame

    -- ==============================
    -- ACTIVE ORDERS (left side)
    -- ==============================
    ordersFrame = Instance.new("Frame")
    ordersFrame.Name = "ActiveOrders"
    ordersFrame.Size = UDim2.new(0, 180, 0, 300)
    ordersFrame.Position = UDim2.new(0, 15, 0.5, -150)
    ordersFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
    ordersFrame.BackgroundTransparency = 0.2
    ordersFrame.BorderSizePixel = 0
    ordersFrame.Visible = false
    ordersFrame.Parent = screenGui

    local ordersCorner = Instance.new("UICorner")
    ordersCorner.CornerRadius = UDim.new(0, 10)
    ordersCorner.Parent = ordersFrame

    local ordersStroke = Instance.new("UIStroke")
    ordersStroke.Color = Color3.fromRGB(255, 150, 50)
    ordersStroke.Thickness = 2
    ordersStroke.Parent = ordersFrame

    -- Title
    local ordersTitle = Instance.new("TextLabel")
    ordersTitle.Name = "Title"
    ordersTitle.Size = UDim2.new(1, 0, 0, 30)
    ordersTitle.BackgroundColor3 = Color3.fromRGB(255, 150, 50)
    ordersTitle.BackgroundTransparency = 0.3
    ordersTitle.TextColor3 = Color3.new(1, 1, 1)
    ordersTitle.Text = "🍽️ Orders"
    ordersTitle.TextScaled = true
    ordersTitle.Font = Enum.Font.GothamBold
    ordersTitle.Parent = ordersFrame

    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 10)
    titleCorner.Parent = ordersTitle

    -- Orders list area
    local ordersList = Instance.new("ScrollingFrame")
    ordersList.Name = "OrdersList"
    ordersList.Size = UDim2.new(1, -10, 1, -40)
    ordersList.Position = UDim2.new(0, 5, 0, 35)
    ordersList.BackgroundTransparency = 1
    ordersList.ScrollBarThickness = 3
    ordersList.AutomaticCanvasSize = Enum.AutomaticSize.Y
    ordersList.Parent = ordersFrame

    local ordersListLayout = Instance.new("UIListLayout")
    ordersListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    ordersListLayout.Padding = UDim.new(0, 4)
    ordersListLayout.Parent = ordersList
end

-- ============================================================
-- COOKING BARS
-- ============================================================

function InteractionHUD.showCookingBar(equipmentId, foodName, cookTime)
    -- Remove existing bar for this equipment
    InteractionHUD.removeCookingBar(equipmentId)

    local container = Instance.new("Frame")
    container.Name = "Cook_" .. equipmentId
    container.Size = UDim2.new(1, 0, 0, 35)
    container.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
    container.BackgroundTransparency = 0.2
    container.BorderSizePixel = 0
    container.Parent = cookingFrame

    local containerCorner = Instance.new("UICorner")
    containerCorner.CornerRadius = UDim.new(0, 6)
    containerCorner.Parent = container

    -- Food label
    local label = Instance.new("TextLabel")
    label.Name = "Label"
    label.Size = UDim2.new(1, -10, 0, 15)
    label.Position = UDim2.new(0, 5, 0, 2)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.Text = "🔥 " .. foodName
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = container

    -- Progress bar background
    local barBg = Instance.new("Frame")
    barBg.Name = "BarBG"
    barBg.Size = UDim2.new(1, -10, 0, 10)
    barBg.Position = UDim2.new(0, 5, 0, 20)
    barBg.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
    barBg.BorderSizePixel = 0
    barBg.Parent = container

    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(0, 4)
    barCorner.Parent = barBg

    -- Progress bar fill
    local barFill = Instance.new("Frame")
    barFill.Name = "Fill"
    barFill.Size = UDim2.new(0, 0, 1, 0)
    barFill.BackgroundColor3 = Color3.fromRGB(255, 160, 30)
    barFill.BorderSizePixel = 0
    barFill.Parent = barBg

    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(0, 4)
    fillCorner.Parent = barFill

    -- Glow stroke around bar during cooking
    local barGlow = Instance.new("UIStroke")
    barGlow.Color = Color3.fromRGB(255, 180, 50)
    barGlow.Thickness = 1.5
    barGlow.Transparency = 0.4
    barGlow.Parent = barBg

    -- Animate fill with color transition (orange -> green)
    local tween = TweenService:Create(barFill,
        TweenInfo.new(cookTime, Enum.EasingStyle.Linear),
        { Size = UDim2.new(1, 0, 1, 0) }
    )
    tween:Play()

    -- Color gradient animation: orange → yellow → green
    task.spawn(function()
        local startTime = tick()
        while barFill and barFill.Parent do
            local elapsed = tick() - startTime
            local pct = math.clamp(elapsed / cookTime, 0, 1)
            -- Lerp from orange (255,160,30) to green (80,200,80)
            local r = 255 + (80 - 255) * pct
            local g = 160 + (200 - 160) * pct
            local b = 30 + (80 - 30) * pct
            barFill.BackgroundColor3 = Color3.fromRGB(r, g, b)
            barGlow.Color = Color3.fromRGB(r, g, b)
            if pct >= 1 then break end
            task.wait(0.1)
        end
    end)

    activeCookBars[equipmentId] = container
end

function InteractionHUD.removeCookingBar(equipmentId)
    if activeCookBars[equipmentId] then
        activeCookBars[equipmentId]:Destroy()
        activeCookBars[equipmentId] = nil
    end
end

function InteractionHUD.cookComplete(equipmentId, foodName)
    InteractionHUD.removeCookingBar(equipmentId)

    -- Quick flash notification with scale pop animation
    local flash = Instance.new("Frame")
    flash.Name = "CookDone"
    flash.Size = UDim2.new(1, 0, 0, 30)
    flash.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
    flash.BackgroundTransparency = 0.2
    flash.BorderSizePixel = 0
    flash.AnchorPoint = Vector2.new(0.5, 0.5)
    flash.Position = UDim2.new(0.5, 0, 0.5, 0)
    flash.Parent = cookingFrame

    local flashCorner = Instance.new("UICorner")
    flashCorner.CornerRadius = UDim.new(0, 6)
    flashCorner.Parent = flash

    local flashGlow = Instance.new("UIStroke")
    flashGlow.Color = Color3.fromRGB(100, 255, 100)
    flashGlow.Thickness = 2
    flashGlow.Parent = flash

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.Text = "✅ " .. foodName .. " Ready!"
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = flash

    -- Pop-in scale animation
    flash.Size = UDim2.new(0.6, 0, 0, 20)
    local popTween = TweenService:Create(flash,
        TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        { Size = UDim2.new(1, 0, 0, 35) }
    )
    popTween:Play()

    task.delay(3, function()
        if flash and flash.Parent then
            local fadeTween = TweenService:Create(flash,
                TweenInfo.new(0.5, Enum.EasingStyle.Quad),
                { BackgroundTransparency = 1, Size = UDim2.new(0.8, 0, 0, 25) }
            )
            fadeTween:Play()
            fadeTween.Completed:Connect(function()
                if flash and flash.Parent then flash:Destroy() end
            end)
        end
    end)
end

-- ============================================================
-- ORDERS LIST
-- ============================================================

function InteractionHUD.addOrder(seatKey, foodId, foodName)
    if not ordersFrame then return end
    ordersFrame.Visible = true

    local ordersList = ordersFrame:FindFirstChild("OrdersList")
    if not ordersList then return end

    local food = FoodMenu.ById[foodId]
    local color = (food and food.color) or Color3.fromRGB(200, 150, 50)

    local entry = Instance.new("Frame")
    entry.Name = "Order_" .. seatKey
    entry.Size = UDim2.new(1, 0, 0, 28)
    entry.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    entry.BackgroundTransparency = 0.3
    entry.BorderSizePixel = 0
    entry.Parent = ordersList

    local entryCorner = Instance.new("UICorner")
    entryCorner.CornerRadius = UDim.new(0, 4)
    entryCorner.Parent = entry

    -- Color dot
    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 14, 0, 14)
    dot.Position = UDim2.new(0, 6, 0.5, -7)
    dot.BackgroundColor3 = color
    dot.Parent = entry

    local dotCorner = Instance.new("UICorner")
    dotCorner.CornerRadius = UDim.new(1, 0)
    dotCorner.Parent = dot

    -- Food name
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(1, -30, 1, 0)
    nameLabel.Position = UDim2.new(0, 26, 0, 0)
    nameLabel.BackgroundTransparency = 1
    nameLabel.TextColor3 = Color3.new(1, 1, 1)
    nameLabel.Text = foodName
    nameLabel.TextScaled = true
    nameLabel.Font = Enum.Font.Gotham
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Parent = entry
end

function InteractionHUD.removeOrder(seatKey)
    if not ordersFrame then return end
    local ordersList = ordersFrame:FindFirstChild("OrdersList")
    if not ordersList then return end

    local entry = ordersList:FindFirstChild("Order_" .. seatKey)
    if entry then entry:Destroy() end

    -- Hide orders panel if empty
    if #ordersList:GetChildren() <= 1 then -- UIListLayout is always there
        ordersFrame.Visible = false
    end
end

-- ============================================================
-- SERVE POPUP
-- ============================================================

function InteractionHUD.showServePopup(foodName, earnings)
    if not screenGui then return end

    local popup = Instance.new("TextLabel")
    popup.Size = UDim2.new(0, 250, 0, 40)
    popup.Position = UDim2.new(0.5, -125, 0.6, 0)
    popup.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
    popup.BackgroundTransparency = 0.2
    popup.TextColor3 = Color3.new(1, 1, 1)
    popup.Text = "🍽️ Served " .. foodName .. "! +$" .. tostring(earnings)
    popup.TextScaled = true
    popup.Font = Enum.Font.GothamBold
    popup.Parent = screenGui

    local popCorner = Instance.new("UICorner")
    popCorner.CornerRadius = UDim.new(0, 8)
    popCorner.Parent = popup

    -- Animate up and fade
    local tween = TweenService:Create(popup,
        TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {
            Position = UDim2.new(0.5, -125, 0.5, 0),
            BackgroundTransparency = 1,
            TextTransparency = 1,
        }
    )
    tween:Play()
    tween.Completed:Connect(function()
        popup:Destroy()
    end)
end

return InteractionHUD
