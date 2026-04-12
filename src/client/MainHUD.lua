--[[
    MainHUD - GUI creation and management
    Place in: StarterPlayer > StarterPlayerScripts > Client (ModuleScript)
    
    Creates the on-screen HUD: money display, rebirth counter,
    notifications, and income popups.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local MainHUD = {}

local screenGui
local moneyLabel
local rebirthLabel
local notificationFrame
local codeInputBox

-- ============================================================
-- HELPERS
-- ============================================================

local function formatMoney(amount)
    local formatted = tostring(math.floor(amount))
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return "$" .. formatted
end

-- ============================================================
-- INIT
-- ============================================================

function MainHUD.init()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "RestaurantTycoonHUD"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui

    -- ==============================
    -- TOP BAR (Money & Rebirths)
    -- ==============================

    local topBar = Instance.new("Frame")
    topBar.Name = "TopBar"
    topBar.Size = UDim2.new(0, 300, 0, 70)
    topBar.Position = UDim2.new(0.5, -150, 0, 10)
    topBar.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
    topBar.BackgroundTransparency = 0.15
    topBar.BorderSizePixel = 0
    topBar.Parent = screenGui

    local topCorner = Instance.new("UICorner")
    topCorner.CornerRadius = UDim.new(0, 12)
    topCorner.Parent = topBar

    local topStroke = Instance.new("UIStroke")
    topStroke.Color = Color3.fromRGB(255, 200, 50)
    topStroke.Thickness = 2
    topStroke.Parent = topBar

    -- Money icon
    local moneyIcon = Instance.new("TextLabel")
    moneyIcon.Name = "MoneyIcon"
    moneyIcon.Size = UDim2.new(0, 35, 0, 35)
    moneyIcon.Position = UDim2.new(0, 10, 0, 5)
    moneyIcon.BackgroundTransparency = 1
    moneyIcon.Text = "💰"
    moneyIcon.TextSize = 24
    moneyIcon.Parent = topBar

    -- Money amount
    moneyLabel = Instance.new("TextLabel")
    moneyLabel.Name = "MoneyLabel"
    moneyLabel.Size = UDim2.new(1, -55, 0, 35)
    moneyLabel.Position = UDim2.new(0, 50, 0, 5)
    moneyLabel.BackgroundTransparency = 1
    moneyLabel.Text = "$0"
    moneyLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
    moneyLabel.TextScaled = true
    moneyLabel.Font = Enum.Font.GothamBold
    moneyLabel.TextXAlignment = Enum.TextXAlignment.Left
    moneyLabel.Parent = topBar

    -- Rebirth icon
    local rebirthIcon = Instance.new("TextLabel")
    rebirthIcon.Name = "RebirthIcon"
    rebirthIcon.Size = UDim2.new(0, 30, 0, 25)
    rebirthIcon.Position = UDim2.new(0, 12, 0, 42)
    rebirthIcon.BackgroundTransparency = 1
    rebirthIcon.Text = "⭐"
    rebirthIcon.TextSize = 18
    rebirthIcon.Parent = topBar

    -- Rebirth count
    rebirthLabel = Instance.new("TextLabel")
    rebirthLabel.Name = "RebirthLabel"
    rebirthLabel.Size = UDim2.new(1, -55, 0, 25)
    rebirthLabel.Position = UDim2.new(0, 50, 0, 42)
    rebirthLabel.BackgroundTransparency = 1
    rebirthLabel.Text = "Rebirths: 0"
    rebirthLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
    rebirthLabel.TextScaled = true
    rebirthLabel.Font = Enum.Font.Gotham
    rebirthLabel.TextXAlignment = Enum.TextXAlignment.Left
    rebirthLabel.Parent = topBar

    -- ==============================
    -- NOTIFICATION AREA
    -- ==============================

    notificationFrame = Instance.new("Frame")
    notificationFrame.Name = "Notifications"
    notificationFrame.Size = UDim2.new(0, 350, 0, 200)
    notificationFrame.Position = UDim2.new(0.5, -175, 0, 90)
    notificationFrame.BackgroundTransparency = 1
    notificationFrame.Parent = screenGui

    local listLayout = Instance.new("UIListLayout")
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Padding = UDim.new(0, 4)
    listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    listLayout.Parent = notificationFrame

    -- ==============================
    -- REBIRTH BUTTON (bottom-right)
    -- ==============================

    local rebirthBtn = Instance.new("TextButton")
    rebirthBtn.Name = "RebirthButton"
    rebirthBtn.Size = UDim2.new(0, 140, 0, 45)
    rebirthBtn.Position = UDim2.new(1, -155, 1, -60)
    rebirthBtn.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
    rebirthBtn.TextColor3 = Color3.new(1, 1, 1)
    rebirthBtn.Text = "⭐ REBIRTH"
    rebirthBtn.TextScaled = true
    rebirthBtn.Font = Enum.Font.GothamBold
    rebirthBtn.BorderSizePixel = 0
    rebirthBtn.Parent = screenGui

    local rebirthCorner = Instance.new("UICorner")
    rebirthCorner.CornerRadius = UDim.new(0, 10)
    rebirthCorner.Parent = rebirthBtn

    local rebirthStroke = Instance.new("UIStroke")
    rebirthStroke.Color = Color3.fromRGB(200, 140, 0)
    rebirthStroke.Thickness = 2
    rebirthStroke.Parent = rebirthBtn

    -- Fire rebirth request (with confirmation)
    rebirthBtn.MouseButton1Click:Connect(function()
        MainHUD.showRebirthConfirmation()
    end)

    -- ==============================
    -- SHOP BUTTON (bottom-right, above rebirth)
    -- ==============================

    local shopBtn = Instance.new("TextButton")
    shopBtn.Name = "ShopButton"
    shopBtn.Size = UDim2.new(0, 140, 0, 45)
    shopBtn.Position = UDim2.new(1, -155, 1, -115)
    shopBtn.BackgroundColor3 = Color3.fromRGB(255, 140, 50)
    shopBtn.TextColor3 = Color3.new(1, 1, 1)
    shopBtn.Text = "🏪 SHOP"
    shopBtn.TextScaled = true
    shopBtn.Font = Enum.Font.GothamBold
    shopBtn.BorderSizePixel = 0
    shopBtn.Parent = screenGui

    local shopCorner = Instance.new("UICorner")
    shopCorner.CornerRadius = UDim.new(0, 10)
    shopCorner.Parent = shopBtn

    local shopStroke = Instance.new("UIStroke")
    shopStroke.Color = Color3.fromRGB(200, 100, 30)
    shopStroke.Thickness = 2
    shopStroke.Parent = shopBtn

    -- ShopHUD toggle is connected externally via MainHUD.connectShopButton

    -- ==============================
    -- CODES BUTTON (bottom-right, above shop)
    -- ==============================

    local codesBtn = Instance.new("TextButton")
    codesBtn.Name = "CodesButton"
    codesBtn.Size = UDim2.new(0, 140, 0, 45)
    codesBtn.Position = UDim2.new(1, -155, 1, -170)
    codesBtn.BackgroundColor3 = Color3.fromRGB(80, 160, 255)
    codesBtn.TextColor3 = Color3.new(1, 1, 1)
    codesBtn.Text = "🎁 CODES"
    codesBtn.TextScaled = true
    codesBtn.Font = Enum.Font.GothamBold
    codesBtn.BorderSizePixel = 0
    codesBtn.Parent = screenGui

    local codesCorner = Instance.new("UICorner")
    codesCorner.CornerRadius = UDim.new(0, 10)
    codesCorner.Parent = codesBtn

    local codesStroke = Instance.new("UIStroke")
    codesStroke.Color = Color3.fromRGB(50, 120, 200)
    codesStroke.Thickness = 2
    codesStroke.Parent = codesBtn

    -- ==============================
    -- CODE INPUT PANEL (hidden by default)
    -- ==============================

    local codePanel = Instance.new("Frame")
    codePanel.Name = "CodePanel"
    codePanel.Size = UDim2.new(0, 280, 0, 130)
    codePanel.Position = UDim2.new(0.5, -140, 0.5, -65)
    codePanel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
    codePanel.BackgroundTransparency = 0.05
    codePanel.BorderSizePixel = 0
    codePanel.Visible = false
    codePanel.Parent = screenGui

    local codePanelCorner = Instance.new("UICorner")
    codePanelCorner.CornerRadius = UDim.new(0, 12)
    codePanelCorner.Parent = codePanel

    local codePanelStroke = Instance.new("UIStroke")
    codePanelStroke.Color = Color3.fromRGB(80, 160, 255)
    codePanelStroke.Thickness = 2
    codePanelStroke.Parent = codePanel

    local codeTitle = Instance.new("TextLabel")
    codeTitle.Size = UDim2.new(1, 0, 0, 30)
    codeTitle.BackgroundTransparency = 1
    codeTitle.TextColor3 = Color3.new(1, 1, 1)
    codeTitle.Text = "🎁 Enter Code"
    codeTitle.TextScaled = true
    codeTitle.Font = Enum.Font.GothamBold
    codeTitle.Parent = codePanel

    codeInputBox = Instance.new("TextBox")
    codeInputBox.Name = "CodeInput"
    codeInputBox.Size = UDim2.new(1, -20, 0, 35)
    codeInputBox.Position = UDim2.new(0, 10, 0, 35)
    codeInputBox.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    codeInputBox.TextColor3 = Color3.new(1, 1, 1)
    codeInputBox.PlaceholderText = "Type code here..."
    codeInputBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
    codeInputBox.Text = ""
    codeInputBox.TextScaled = true
    codeInputBox.Font = Enum.Font.Gotham
    codeInputBox.ClearTextOnFocus = true
    codeInputBox.Parent = codePanel

    local inputCorner = Instance.new("UICorner")
    inputCorner.CornerRadius = UDim.new(0, 6)
    inputCorner.Parent = codeInputBox

    local redeemBtn = Instance.new("TextButton")
    redeemBtn.Name = "RedeemButton"
    redeemBtn.Size = UDim2.new(0.5, -15, 0, 35)
    redeemBtn.Position = UDim2.new(0, 10, 0, 80)
    redeemBtn.BackgroundColor3 = Color3.fromRGB(80, 200, 80)
    redeemBtn.TextColor3 = Color3.new(1, 1, 1)
    redeemBtn.Text = "Redeem"
    redeemBtn.TextScaled = true
    redeemBtn.Font = Enum.Font.GothamBold
    redeemBtn.BorderSizePixel = 0
    redeemBtn.Parent = codePanel

    local redeemCorner = Instance.new("UICorner")
    redeemCorner.CornerRadius = UDim.new(0, 6)
    redeemCorner.Parent = redeemBtn

    local closeCodeBtn = Instance.new("TextButton")
    closeCodeBtn.Name = "CloseButton"
    closeCodeBtn.Size = UDim2.new(0.5, -15, 0, 35)
    closeCodeBtn.Position = UDim2.new(0.5, 5, 0, 80)
    closeCodeBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    closeCodeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeCodeBtn.Text = "Close"
    closeCodeBtn.TextScaled = true
    closeCodeBtn.Font = Enum.Font.GothamBold
    closeCodeBtn.BorderSizePixel = 0
    closeCodeBtn.Parent = codePanel

    local closeCodeCorner = Instance.new("UICorner")
    closeCodeCorner.CornerRadius = UDim.new(0, 6)
    closeCodeCorner.Parent = closeCodeBtn

    codesBtn.MouseButton1Click:Connect(function()
        codePanel.Visible = not codePanel.Visible
    end)

    closeCodeBtn.MouseButton1Click:Connect(function()
        codePanel.Visible = false
    end)

    redeemBtn.MouseButton1Click:Connect(function()
        local code = codeInputBox.Text
        if code == "" then return end
        local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
        if Remotes then
            local remote = Remotes:FindFirstChild("RedeemCode")
            if remote then
                remote:FireServer(code)
            end
        end
        codeInputBox.Text = ""
        codePanel.Visible = false
    end)

    -- ==============================
    -- STATS BUTTON (bottom-right, above codes)
    -- ==============================

    local statsBtn = Instance.new("TextButton")
    statsBtn.Name = "StatsButton"
    statsBtn.Size = UDim2.new(0, 140, 0, 45)
    statsBtn.Position = UDim2.new(1, -155, 1, -225)
    statsBtn.BackgroundColor3 = Color3.fromRGB(160, 80, 255)
    statsBtn.TextColor3 = Color3.new(1, 1, 1)
    statsBtn.Text = "📊 STATS"
    statsBtn.TextScaled = true
    statsBtn.Font = Enum.Font.GothamBold
    statsBtn.BorderSizePixel = 0
    statsBtn.Parent = screenGui

    local statsCorner = Instance.new("UICorner")
    statsCorner.CornerRadius = UDim.new(0, 10)
    statsCorner.Parent = statsBtn

    local statsStroke = Instance.new("UIStroke")
    statsStroke.Color = Color3.fromRGB(120, 50, 200)
    statsStroke.Thickness = 2
    statsStroke.Parent = statsBtn

    statsBtn.MouseButton1Click:Connect(function()
        local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
        if Remotes then
            local remote = Remotes:FindFirstChild("RequestStats")
            if remote then
                remote:FireServer()
            end
        end
    end)

    -- ==============================
    -- BUTTON HOVER EFFECTS
    -- ==============================
    local function addHoverEffect(button)
        local origSize = button.Size
        local hoverSize = UDim2.new(
            origSize.X.Scale, origSize.X.Offset + 8,
            origSize.Y.Scale, origSize.Y.Offset + 6
        )
        local strokeObj = button:FindFirstChildOfClass("UIStroke")

        button.MouseEnter:Connect(function()
            TweenService:Create(button, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = hoverSize,
            }):Play()
            if strokeObj then
                TweenService:Create(strokeObj, TweenInfo.new(0.15), { Thickness = 3 }):Play()
            end
        end)

        button.MouseLeave:Connect(function()
            TweenService:Create(button, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = origSize,
            }):Play()
            if strokeObj then
                TweenService:Create(strokeObj, TweenInfo.new(0.15), { Thickness = 2 }):Play()
            end
        end)
    end

    addHoverEffect(rebirthBtn)
    addHoverEffect(shopBtn)
    addHoverEffect(codesBtn)
    addHoverEffect(statsBtn)
end

-- ============================================================
-- PUBLIC API
-- ============================================================

function MainHUD.updateMoney(amount)
    if moneyLabel then
        moneyLabel.Text = formatMoney(amount)
    end
end

function MainHUD.updateRebirths(level)
    if rebirthLabel then
        rebirthLabel.Text = "Rebirths: " .. tostring(level)
    end
end

function MainHUD.showNotification(message, color)
    if not notificationFrame then return end
    color = color or Color3.new(1, 1, 1)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 0, 30)
    label.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
    label.BackgroundTransparency = 0.3
    label.TextColor3 = color
    label.Text = message
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.TextTransparency = 0
    label.Parent = notificationFrame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = label

    -- Fade out after 3 seconds
    task.delay(3, function()
        if not label.Parent then return end
        local fadeOut = TweenService:Create(label, TweenInfo.new(0.5), {
            TextTransparency = 1,
            BackgroundTransparency = 1,
        })
        fadeOut:Play()
        fadeOut.Completed:Connect(function()
            label:Destroy()
        end)
    end)
end

function MainHUD.showIncomePop(amount)
    if not screenGui then return end

    local popLabel = Instance.new("TextLabel")
    popLabel.Size = UDim2.new(0, 150, 0, 30)
    popLabel.Position = UDim2.new(
        0.5, -75 + math.random(-30, 30),
        0.35, math.random(-10, 10)
    )
    popLabel.BackgroundTransparency = 1
    popLabel.Text = "+$" .. tostring(amount)
    popLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
    popLabel.TextStrokeTransparency = 0.5
    popLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
    popLabel.TextScaled = true
    popLabel.Font = Enum.Font.GothamBold
    popLabel.Parent = screenGui

    -- Float up and fade
    local floatUp = TweenService:Create(popLabel, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = popLabel.Position + UDim2.new(0, 0, -0.05, 0),
        TextTransparency = 1,
        TextStrokeTransparency = 1,
    })
    floatUp:Play()
    floatUp.Completed:Connect(function()
        popLabel:Destroy()
    end)
end

function MainHUD.showDailyReward(reward, streak)
    if not screenGui then return end

    local overlay = Instance.new("Frame")
    overlay.Name = "DailyRewardOverlay"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    overlay.BackgroundTransparency = 0.5
    overlay.Parent = screenGui

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 320, 0, 220)
    panel.Position = UDim2.new(0.5, -160, 0.5, -110)
    panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
    panel.BackgroundTransparency = 0.05
    panel.BorderSizePixel = 0
    panel.Parent = overlay

    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 14)
    panelCorner.Parent = panel

    local panelStroke = Instance.new("UIStroke")
    panelStroke.Color = Color3.fromRGB(255, 200, 50)
    panelStroke.Thickness = 3
    panelStroke.Parent = panel

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 40)
    title.Position = UDim2.new(0, 0, 0, 10)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 215, 0)
    title.Text = "🎉 Daily Reward!"
    title.TextScaled = true
    title.Font = Enum.Font.GothamBold
    title.Parent = panel

    local streakLabel = Instance.new("TextLabel")
    streakLabel.Size = UDim2.new(1, 0, 0, 30)
    streakLabel.Position = UDim2.new(0, 0, 0, 55)
    streakLabel.BackgroundTransparency = 1
    streakLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    streakLabel.Text = "🔥 Day " .. tostring(streak) .. " Streak"
    streakLabel.TextScaled = true
    streakLabel.Font = Enum.Font.Gotham
    streakLabel.Parent = panel

    local rewardLabel = Instance.new("TextLabel")
    rewardLabel.Size = UDim2.new(1, 0, 0, 50)
    rewardLabel.Position = UDim2.new(0, 0, 0, 90)
    rewardLabel.BackgroundTransparency = 1
    rewardLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
    rewardLabel.Text = "+$" .. tostring(reward)
    rewardLabel.TextScaled = true
    rewardLabel.Font = Enum.Font.GothamBold
    rewardLabel.Parent = panel

    local claimBtn = Instance.new("TextButton")
    claimBtn.Size = UDim2.new(0.6, 0, 0, 40)
    claimBtn.Position = UDim2.new(0.2, 0, 0, 155)
    claimBtn.BackgroundColor3 = Color3.fromRGB(255, 200, 50)
    claimBtn.TextColor3 = Color3.fromRGB(30, 30, 30)
    claimBtn.Text = "Awesome!"
    claimBtn.TextScaled = true
    claimBtn.Font = Enum.Font.GothamBold
    claimBtn.BorderSizePixel = 0
    claimBtn.Parent = panel

    local claimCorner = Instance.new("UICorner")
    claimCorner.CornerRadius = UDim.new(0, 8)
    claimCorner.Parent = claimBtn

    claimBtn.MouseButton1Click:Connect(function()
        overlay:Destroy()
    end)

    -- Auto-dismiss after 8 seconds
    task.delay(8, function()
        if overlay and overlay.Parent then
            overlay:Destroy()
        end
    end)
end

function MainHUD.showStats(stats)
    if not screenGui then return end

    -- Remove existing stats panel
    local existing = screenGui:FindFirstChild("StatsOverlay")
    if existing then existing:Destroy() end

    local overlay = Instance.new("Frame")
    overlay.Name = "StatsOverlay"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    overlay.BackgroundTransparency = 0.5
    overlay.Parent = screenGui

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 320, 0, 300)
    panel.Position = UDim2.new(0.5, -160, 0.5, -150)
    panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
    panel.BackgroundTransparency = 0.05
    panel.BorderSizePixel = 0
    panel.Parent = overlay

    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 14)
    panelCorner.Parent = panel

    local panelStroke = Instance.new("UIStroke")
    panelStroke.Color = Color3.fromRGB(160, 80, 255)
    panelStroke.Thickness = 3
    panelStroke.Parent = panel

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 35)
    title.Position = UDim2.new(0, 0, 0, 8)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(200, 150, 255)
    title.Text = "📊 Your Stats"
    title.TextScaled = true
    title.Font = Enum.Font.GothamBold
    title.Parent = panel

    local statLines = {
        { label = "💰 Total Earned", value = "$" .. tostring(stats.totalEarned) },
        { label = "🍽️ Customers Served", value = tostring(stats.customersServed) },
        { label = "🏗️ Equipment", value = stats.equipmentOwned .. " / " .. stats.equipmentTotal },
        { label = "⭐ Rebirths", value = tostring(stats.rebirths) },
        { label = "🔥 Login Streak", value = tostring(stats.loginStreak) .. " days" },
    }

    for i, stat in ipairs(statLines) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -20, 0, 32)
        row.Position = UDim2.new(0, 10, 0, 45 + (i - 1) * 38)
        row.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
        row.BackgroundTransparency = 0.3
        row.BorderSizePixel = 0
        row.Parent = panel

        local rowCorner = Instance.new("UICorner")
        rowCorner.CornerRadius = UDim.new(0, 6)
        rowCorner.Parent = row

        local labelText = Instance.new("TextLabel")
        labelText.Size = UDim2.new(0.6, 0, 1, 0)
        labelText.Position = UDim2.new(0, 8, 0, 0)
        labelText.BackgroundTransparency = 1
        labelText.TextColor3 = Color3.fromRGB(200, 200, 200)
        labelText.Text = stat.label
        labelText.TextScaled = true
        labelText.Font = Enum.Font.Gotham
        labelText.TextXAlignment = Enum.TextXAlignment.Left
        labelText.Parent = row

        local valueText = Instance.new("TextLabel")
        valueText.Size = UDim2.new(0.4, -8, 1, 0)
        valueText.Position = UDim2.new(0.6, 0, 0, 0)
        valueText.BackgroundTransparency = 1
        valueText.TextColor3 = Color3.new(1, 1, 1)
        valueText.Text = stat.value
        valueText.TextScaled = true
        valueText.Font = Enum.Font.GothamBold
        valueText.TextXAlignment = Enum.TextXAlignment.Right
        valueText.Parent = row
    end

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0.5, 0, 0, 35)
    closeBtn.Position = UDim2.new(0.25, 0, 0, 250)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeBtn.Text = "Close"
    closeBtn.TextScaled = true
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.BorderSizePixel = 0
    closeBtn.Parent = panel

    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(0, 8)
    closeCorner.Parent = closeBtn

    closeBtn.MouseButton1Click:Connect(function()
        overlay:Destroy()
    end)
end

-- ============================================================
-- REBIRTH CONFIRMATION
-- ============================================================

function MainHUD.showRebirthConfirmation()
    if not screenGui then return end

    local Modules = ReplicatedStorage:WaitForChild("Modules")
    local TycoonConfig = require(Modules:WaitForChild("TycoonConfig"))

    local leaderstats = player:FindFirstChild("leaderstats")
    local currentRebirths = 0
    local currentMoney = 0
    if leaderstats then
        local r = leaderstats:FindFirstChild("Rebirths")
        local m = leaderstats:FindFirstChild("Money")
        if r then currentRebirths = r.Value end
        if m then currentMoney = m.Value end
    end

    local nextRebirth = currentRebirths + 1
    local cost = TycoonConfig.getRebirthCost(nextRebirth)
    local currentMult = TycoonConfig.getRebirthMultiplier(currentRebirths)
    local nextMult = TycoonConfig.getRebirthMultiplier(nextRebirth)

    -- Remove existing
    local existing = screenGui:FindFirstChild("RebirthConfirmOverlay")
    if existing then existing:Destroy() end

    local overlay = Instance.new("Frame")
    overlay.Name = "RebirthConfirmOverlay"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    overlay.BackgroundTransparency = 0.5
    overlay.Parent = screenGui

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 340, 0, 280)
    panel.Position = UDim2.new(0.5, -170, 0.5, -140)
    panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
    panel.BackgroundTransparency = 0.05
    panel.BorderSizePixel = 0
    panel.Parent = overlay

    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 14)
    panelCorner.Parent = panel

    local panelStroke = Instance.new("UIStroke")
    panelStroke.Color = Color3.fromRGB(255, 180, 0)
    panelStroke.Thickness = 3
    panelStroke.Parent = panel

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 35)
    title.Position = UDim2.new(0, 0, 0, 8)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 215, 0)
    title.Text = "⭐ Rebirth Confirmation"
    title.TextScaled = true
    title.Font = Enum.Font.GothamBold
    title.Parent = panel

    local infoLines = {
        { text = "Current: Rebirth " .. currentRebirths .. " (" .. currentMult .. "x)", color = Color3.fromRGB(200, 200, 200) },
        { text = "Next: Rebirth " .. nextRebirth .. " (" .. nextMult .. "x)", color = Color3.fromRGB(100, 255, 100) },
        { text = "Cost: $" .. tostring(cost), color = Color3.fromRGB(255, 220, 100) },
        { text = "⚠ All equipment will be RESET!", color = Color3.fromRGB(255, 100, 100) },
        { text = "⚠ Money resets to $100", color = Color3.fromRGB(255, 100, 100) },
    }

    for i, info in ipairs(infoLines) do
        local line = Instance.new("TextLabel")
        line.Size = UDim2.new(1, -20, 0, 22)
        line.Position = UDim2.new(0, 10, 0, 45 + (i - 1) * 28)
        line.BackgroundTransparency = 1
        line.TextColor3 = info.color
        line.Text = info.text
        line.TextScaled = true
        line.Font = Enum.Font.Gotham
        line.TextXAlignment = Enum.TextXAlignment.Left
        line.Parent = panel
    end

    local confirmBtn = Instance.new("TextButton")
    confirmBtn.Size = UDim2.new(0.42, 0, 0, 40)
    confirmBtn.Position = UDim2.new(0.05, 0, 0, 225)
    confirmBtn.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
    confirmBtn.TextColor3 = Color3.fromRGB(30, 30, 30)
    confirmBtn.Text = "⭐ REBIRTH"
    confirmBtn.TextScaled = true
    confirmBtn.Font = Enum.Font.GothamBold
    confirmBtn.BorderSizePixel = 0
    confirmBtn.Parent = panel

    local confirmCorner = Instance.new("UICorner")
    confirmCorner.CornerRadius = UDim.new(0, 8)
    confirmCorner.Parent = confirmBtn

    local cancelBtn = Instance.new("TextButton")
    cancelBtn.Size = UDim2.new(0.42, 0, 0, 40)
    cancelBtn.Position = UDim2.new(0.53, 0, 0, 225)
    cancelBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    cancelBtn.TextColor3 = Color3.new(1, 1, 1)
    cancelBtn.Text = "Cancel"
    cancelBtn.TextScaled = true
    cancelBtn.Font = Enum.Font.GothamBold
    cancelBtn.BorderSizePixel = 0
    cancelBtn.Parent = panel

    local cancelCorner = Instance.new("UICorner")
    cancelCorner.CornerRadius = UDim.new(0, 8)
    cancelCorner.Parent = cancelBtn

    confirmBtn.MouseButton1Click:Connect(function()
        local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
        if Remotes then
            local remote = Remotes:FindFirstChild("RequestRebirth")
            if remote then
                remote:FireServer()
            end
        end
        overlay:Destroy()
    end)

    cancelBtn.MouseButton1Click:Connect(function()
        overlay:Destroy()
    end)
end

-- ============================================================
-- SHOP BUTTON CONNECTOR
-- ============================================================

function MainHUD.connectShopButton(callback)
    if not screenGui then return end
    local shopBtn = screenGui:FindFirstChild("ShopButton")
    if shopBtn then
        shopBtn.MouseButton1Click:Connect(callback)
    end
end

-- ============================================================
-- REBIRTH CELEBRATION
-- ============================================================

function MainHUD.showRebirthCelebration(level, multiplier)
    if not screenGui then return end

    -- Remove existing
    local existing = screenGui:FindFirstChild("RebirthCelebration")
    if existing then existing:Destroy() end

    local overlay = Instance.new("Frame")
    overlay.Name = "RebirthCelebration"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.fromRGB(40, 30, 0)
    overlay.BackgroundTransparency = 0.4
    overlay.BorderSizePixel = 0
    overlay.Parent = screenGui

    -- Screen flash (white → fade)
    local flash = Instance.new("Frame")
    flash.Size = UDim2.new(1, 0, 1, 0)
    flash.BackgroundColor3 = Color3.new(1, 1, 1)
    flash.BackgroundTransparency = 0
    flash.BorderSizePixel = 0
    flash.Parent = overlay

    TweenService:Create(flash, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
        BackgroundTransparency = 1,
    }):Play()

    -- Title: "⭐ REBIRTH X!"
    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Size = UDim2.new(0.6, 0, 0, 70)
    title.Position = UDim2.new(0.2, 0, 0.3, 0)
    title.AnchorPoint = Vector2.new(0, 0.5)
    title.BackgroundTransparency = 1
    title.Text = "⭐ REBIRTH " .. tostring(level) .. "!"
    title.TextColor3 = Color3.fromRGB(255, 215, 0)
    title.TextScaled = true
    title.Font = Enum.Font.FredokaOne
    title.TextStrokeTransparency = 0.3
    title.TextStrokeColor3 = Color3.fromRGB(120, 80, 0)
    title.Parent = overlay

    -- Scale-pop animation
    title.Size = UDim2.new(0.3, 0, 0, 35)
    title.Position = UDim2.new(0.35, 0, 0.3, 0)
    TweenService:Create(title, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0.7, 0, 0, 80),
        Position = UDim2.new(0.15, 0, 0.3, 0),
    }):Play()

    -- Subtitle: multiplier
    local subtitle = Instance.new("TextLabel")
    subtitle.Size = UDim2.new(0.5, 0, 0, 35)
    subtitle.Position = UDim2.new(0.25, 0, 0.42, 0)
    subtitle.BackgroundTransparency = 1
    subtitle.Text = "Income multiplier: " .. tostring(multiplier) .. "x"
    subtitle.TextColor3 = Color3.fromRGB(255, 240, 180)
    subtitle.TextScaled = true
    subtitle.Font = Enum.Font.GothamBold
    subtitle.TextTransparency = 1
    subtitle.Parent = overlay

    -- Fade in subtitle after title pop
    task.delay(0.4, function()
        if subtitle and subtitle.Parent then
            TweenService:Create(subtitle, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
        end
    end)

    -- Falling gold confetti
    task.spawn(function()
        for i = 1, 25 do
            local star = Instance.new("TextLabel")
            star.Size = UDim2.new(0, math.random(16, 28), 0, math.random(16, 28))
            star.Position = UDim2.new(math.random() * 0.9 + 0.05, 0, -0.05, 0)
            star.BackgroundTransparency = 1
            star.Text = (i % 3 == 0) and "✦" or ((i % 3 == 1) and "⭐" or "★")
            star.TextColor3 = Color3.fromRGB(255, 200 + math.random(0, 55), math.random(0, 80))
            star.TextScaled = true
            star.Rotation = math.random(-30, 30)
            star.Parent = overlay

            TweenService:Create(star, TweenInfo.new(2 + math.random() * 1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Position = UDim2.new(star.Position.X.Scale + (math.random() - 0.5) * 0.1, 0, 1.1, 0),
                TextTransparency = 0.8,
                Rotation = star.Rotation + math.random(-60, 60),
            }):Play()

            if i % 5 == 0 then task.wait(0.05) end
        end
    end)

    -- Auto-dismiss after 4 seconds
    task.delay(4, function()
        if overlay and overlay.Parent then
            local fade = TweenService:Create(overlay, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
            fade:Play()
            -- Fade all children
            for _, child in ipairs(overlay:GetChildren()) do
                if child:IsA("TextLabel") then
                    TweenService:Create(child, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
                elseif child:IsA("Frame") then
                    TweenService:Create(child, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
                end
            end
            task.delay(0.7, function()
                if overlay and overlay.Parent then overlay:Destroy() end
            end)
        end
    end)
end

-- ============================================================
-- ACHIEVEMENT POPUP
-- ============================================================

function MainHUD.showAchievementPopup(achievement)
    if not screenGui then return end

    local panel = Instance.new("Frame")
    panel.Name = "AchievementPopup"
    panel.Size = UDim2.new(0, 300, 0, 90)
    panel.Position = UDim2.new(1, 20, 0.3, 0)
    panel.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
    panel.BackgroundTransparency = 0.05
    panel.BorderSizePixel = 0
    panel.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = panel

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 200, 50)
    stroke.Thickness = 2
    stroke.Parent = panel

    -- Gold pulse on stroke
    local pulseTween = TweenService:Create(stroke,
        TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Thickness = 3.5 }
    )
    pulseTween:Play()

    -- Icon (left side)
    local iconLabel = Instance.new("TextLabel")
    iconLabel.Size = UDim2.new(0, 55, 0, 55)
    iconLabel.Position = UDim2.new(0, 10, 0.5, -27)
    iconLabel.BackgroundTransparency = 1
    iconLabel.Text = achievement.icon or "🏆"
    iconLabel.TextScaled = true
    iconLabel.Parent = panel

    -- Achievement name
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(1, -80, 0, 24)
    nameLabel.Position = UDim2.new(0, 70, 0, 10)
    nameLabel.BackgroundTransparency = 1
    nameLabel.Text = achievement.name or "Achievement"
    nameLabel.TextColor3 = Color3.fromRGB(255, 220, 100)
    nameLabel.TextScaled = true
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Parent = panel

    -- Description
    local descLabel = Instance.new("TextLabel")
    descLabel.Size = UDim2.new(1, -80, 0, 18)
    descLabel.Position = UDim2.new(0, 70, 0, 36)
    descLabel.BackgroundTransparency = 1
    descLabel.Text = achievement.description or ""
    descLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
    descLabel.TextScaled = true
    descLabel.Font = Enum.Font.Gotham
    descLabel.TextXAlignment = Enum.TextXAlignment.Left
    descLabel.Parent = panel

    -- Reward (if > 0)
    if achievement.reward and achievement.reward > 0 then
        local rewardLabel = Instance.new("TextLabel")
        rewardLabel.Size = UDim2.new(1, -80, 0, 18)
        rewardLabel.Position = UDim2.new(0, 70, 0, 56)
        rewardLabel.BackgroundTransparency = 1
        rewardLabel.Text = "+$" .. tostring(achievement.reward)
        rewardLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
        rewardLabel.TextScaled = true
        rewardLabel.Font = Enum.Font.GothamBold
        rewardLabel.TextXAlignment = Enum.TextXAlignment.Left
        rewardLabel.Parent = panel
    end

    -- Slide in from right
    TweenService:Create(panel, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(1, -320, 0.3, 0),
    }):Play()

    -- Auto-dismiss after 5 seconds
    task.delay(5, function()
        if panel and panel.Parent then
            pulseTween:Cancel()
            local slideOut = TweenService:Create(panel,
                TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In),
                { Position = UDim2.new(1, 20, 0.3, 0) }
            )
            slideOut:Play()
            slideOut.Completed:Connect(function()
                if panel and panel.Parent then panel:Destroy() end
            end)
        end
    end)
end

-- ============================================================
-- RUSH HOUR EFFECTS
-- ============================================================

local rushOverlay = nil

function MainHUD.showRushHour(duration)
    if not screenGui then return end

    -- Clean up any existing
    MainHUD.endRushHour()

    -- Fullscreen overlay with orange pulsing border
    rushOverlay = Instance.new("Frame")
    rushOverlay.Name = "RushOverlay"
    rushOverlay.Size = UDim2.new(1, 0, 1, 0)
    rushOverlay.BackgroundTransparency = 1
    rushOverlay.BorderSizePixel = 0
    rushOverlay.Parent = screenGui

    local borderStroke = Instance.new("UIStroke")
    borderStroke.Name = "RushBorder"
    borderStroke.Color = Color3.fromRGB(255, 120, 30)
    borderStroke.Thickness = 3
    borderStroke.Transparency = 0
    borderStroke.Parent = rushOverlay

    -- Pulse the border
    TweenService:Create(borderStroke,
        TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Transparency = 0.7 }
    ):Play()

    -- Banner at top
    local banner = Instance.new("Frame")
    banner.Name = "RushBanner"
    banner.Size = UDim2.new(0, 360, 0, 48)
    banner.Position = UDim2.new(0.5, -180, 0, -60)
    banner.BackgroundColor3 = Color3.fromRGB(255, 100, 20)
    banner.BackgroundTransparency = 0.1
    banner.BorderSizePixel = 0
    banner.Parent = rushOverlay

    local bannerCorner = Instance.new("UICorner")
    bannerCorner.CornerRadius = UDim.new(0, 10)
    bannerCorner.Parent = banner

    local bannerStroke = Instance.new("UIStroke")
    bannerStroke.Color = Color3.fromRGB(255, 200, 50)
    bannerStroke.Thickness = 2
    bannerStroke.Parent = banner

    local bannerText = Instance.new("TextLabel")
    bannerText.Size = UDim2.new(1, 0, 1, 0)
    bannerText.BackgroundTransparency = 1
    bannerText.Text = "🍽️ LUNCH RUSH! Double Customers!"
    bannerText.TextColor3 = Color3.new(1, 1, 1)
    bannerText.TextScaled = true
    bannerText.Font = Enum.Font.GothamBold
    bannerText.Parent = banner

    -- Drop banner in
    TweenService:Create(banner, TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, -180, 0, 85),
    }):Play()

    -- Timer bar beneath banner
    local timerBg = Instance.new("Frame")
    timerBg.Name = "TimerBG"
    timerBg.Size = UDim2.new(0, 340, 0, 6)
    timerBg.Position = UDim2.new(0.5, -170, 0, 138)
    timerBg.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    timerBg.BorderSizePixel = 0
    timerBg.Parent = rushOverlay

    local timerCorner = Instance.new("UICorner")
    timerCorner.CornerRadius = UDim.new(0, 3)
    timerCorner.Parent = timerBg

    local timerFill = Instance.new("Frame")
    timerFill.Name = "Fill"
    timerFill.Size = UDim2.new(1, 0, 1, 0)
    timerFill.BackgroundColor3 = Color3.fromRGB(80, 220, 80)
    timerFill.BorderSizePixel = 0
    timerFill.Parent = timerBg

    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(0, 3)
    fillCorner.Parent = timerFill

    -- Countdown shrink
    task.spawn(function()
        local startTime = tick()
        while timerFill and timerFill.Parent and rushOverlay and rushOverlay.Parent do
            local elapsed = tick() - startTime
            local pct = math.clamp(1 - elapsed / duration, 0, 1)
            timerFill.Size = UDim2.new(pct, 0, 1, 0)

            if pct > 0.5 then
                timerFill.BackgroundColor3 = Color3.fromRGB(80, 220, 80)
            elseif pct > 0.25 then
                timerFill.BackgroundColor3 = Color3.fromRGB(220, 200, 50)
            else
                timerFill.BackgroundColor3 = Color3.fromRGB(220, 60, 50)
            end

            if pct <= 0 then break end
            task.wait(0.3)
        end
    end)
end

function MainHUD.endRushHour()
    if not rushOverlay or not rushOverlay.Parent then
        rushOverlay = nil
        return
    end

    -- Slide banner up
    local banner = rushOverlay:FindFirstChild("RushBanner")
    if banner then
        TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
            Position = UDim2.new(0.5, -180, 0, -60),
        }):Play()
    end

    -- Fade border
    local borderStroke = rushOverlay:FindFirstChildOfClass("UIStroke")
    if borderStroke then
        TweenService:Create(borderStroke, TweenInfo.new(0.5), { Transparency = 1 }):Play()
    end

    -- Timer bar fade
    local timerBg = rushOverlay:FindFirstChild("TimerBG")
    if timerBg then
        TweenService:Create(timerBg, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
    end

    task.delay(0.6, function()
        if rushOverlay and rushOverlay.Parent then
            rushOverlay:Destroy()
        end
        rushOverlay = nil
    end)
end

return MainHUD
