--[[
    TutorialHUD - Onboarding guide for new players
    Place in: StarterPlayer > StarterPlayerScripts > Client (ModuleScript)
    
    Shows step-by-step arrows/hints guiding new players through
    their first actions: claim plot, buy counter, cook, buy table, serve.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TutorialHUD = {}

local screenGui
local tutorialFrame
local arrowLabel
local hintLabel
local currentStep = 0
local completed = false

local STEPS = {
    {
        hint = "👆 Walk to a green orb and claim your restaurant plot!",
        trigger = "plot_claimed",
    },
    {
        hint = "🛒 Buy the Counter for FREE! Look for the glowing button.",
        trigger = "equipment_bought",
    },
    {
        hint = "🔥 Walk to the Counter and cook some Coffee!",
        trigger = "food_cooked",
    },
    {
        hint = "🪑 Buy a Small Table so customers can visit!",
        trigger = "table_bought",
    },
    {
        hint = "🍽️ Cook food and serve customers to earn bonus cash!",
        trigger = "customer_served",
    },
}

function TutorialHUD.init()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TutorialHUD"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder = 10
    screenGui.Parent = playerGui

    tutorialFrame = Instance.new("Frame")
    tutorialFrame.Name = "TutorialFrame"
    tutorialFrame.Size = UDim2.new(0, 400, 0, 60)
    tutorialFrame.Position = UDim2.new(0.5, -200, 1, -140)
    tutorialFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 35)
    tutorialFrame.BackgroundTransparency = 0.1
    tutorialFrame.BorderSizePixel = 0
    tutorialFrame.Visible = false
    tutorialFrame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = tutorialFrame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(100, 200, 255)
    stroke.Thickness = 2
    stroke.Parent = tutorialFrame

    -- Pulsing arrow
    arrowLabel = Instance.new("TextLabel")
    arrowLabel.Name = "Arrow"
    arrowLabel.Size = UDim2.new(0, 40, 1, 0)
    arrowLabel.Position = UDim2.new(0, 5, 0, 0)
    arrowLabel.BackgroundTransparency = 1
    arrowLabel.Text = "➡️"
    arrowLabel.TextSize = 28
    arrowLabel.Parent = tutorialFrame

    -- Hint text
    hintLabel = Instance.new("TextLabel")
    hintLabel.Name = "Hint"
    hintLabel.Size = UDim2.new(1, -55, 1, 0)
    hintLabel.Position = UDim2.new(0, 50, 0, 0)
    hintLabel.BackgroundTransparency = 1
    hintLabel.TextColor3 = Color3.fromRGB(200, 230, 255)
    hintLabel.Text = ""
    hintLabel.TextScaled = true
    hintLabel.Font = Enum.Font.GothamBold
    hintLabel.TextXAlignment = Enum.TextXAlignment.Left
    hintLabel.TextWrapped = true
    hintLabel.Parent = tutorialFrame

    -- Step counter
    local stepLabel = Instance.new("TextLabel")
    stepLabel.Name = "StepCounter"
    stepLabel.Size = UDim2.new(0, 60, 0, 20)
    stepLabel.Position = UDim2.new(1, -65, 0, -22)
    stepLabel.BackgroundColor3 = Color3.fromRGB(100, 200, 255)
    stepLabel.BackgroundTransparency = 0.3
    stepLabel.TextColor3 = Color3.new(1, 1, 1)
    stepLabel.Text = ""
    stepLabel.TextScaled = true
    stepLabel.Font = Enum.Font.GothamBold
    stepLabel.Parent = tutorialFrame

    local stepCorner = Instance.new("UICorner")
    stepCorner.CornerRadius = UDim.new(0, 6)
    stepCorner.Parent = stepLabel

    -- Start pulsing animation
    task.spawn(function()
        while screenGui and screenGui.Parent do
            if arrowLabel and arrowLabel.Parent then
                local pulse = TweenService:Create(arrowLabel,
                    TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true),
                    { TextTransparency = 0.5 }
                )
                pulse:Play()
                pulse.Completed:Wait()
            end
            task.wait(0.1)
        end
    end)
end

function TutorialHUD.start(hasEquipment)
    if hasEquipment then
        -- Player already has progress, skip tutorial
        completed = true
        return
    end
    currentStep = 1
    TutorialHUD.showStep()
end

function TutorialHUD.showStep()
    if completed or currentStep < 1 or currentStep > #STEPS then
        if tutorialFrame then
            tutorialFrame.Visible = false
        end
        return
    end

    local step = STEPS[currentStep]
    if tutorialFrame then
        tutorialFrame.Visible = true
        hintLabel.Text = step.hint
        local stepCounter = tutorialFrame:FindFirstChild("StepCounter")
        if stepCounter then
            stepCounter.Text = currentStep .. "/" .. #STEPS
        end

        -- Slide in animation
        tutorialFrame.Position = UDim2.new(0.5, -200, 1, 0)
        TweenService:Create(tutorialFrame,
            TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Position = UDim2.new(0.5, -200, 1, -140) }
        ):Play()
    end
end

function TutorialHUD.onEvent(eventName)
    if completed then return end
    if currentStep < 1 or currentStep > #STEPS then return end

    local step = STEPS[currentStep]
    if step.trigger == eventName then
        -- Step complete — flash green briefly
        if tutorialFrame then
            local oldColor = tutorialFrame.BackgroundColor3
            tutorialFrame.BackgroundColor3 = Color3.fromRGB(30, 120, 50)
            task.delay(0.5, function()
                if tutorialFrame and tutorialFrame.Parent then
                    tutorialFrame.BackgroundColor3 = oldColor
                end
            end)
        end

        currentStep = currentStep + 1
        if currentStep > #STEPS then
            -- Tutorial complete!
            completed = true
            if tutorialFrame then
                hintLabel.Text = "✅ Tutorial complete! You're a restaurant pro!"
                local stepCounter = tutorialFrame:FindFirstChild("StepCounter")
                if stepCounter then stepCounter.Text = "Done!" end

                task.delay(4, function()
                    if tutorialFrame and tutorialFrame.Parent then
                        local slideOut = TweenService:Create(tutorialFrame,
                            TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In),
                            { Position = UDim2.new(0.5, -200, 1, 0) }
                        )
                        slideOut:Play()
                        slideOut.Completed:Connect(function()
                            if tutorialFrame then tutorialFrame.Visible = false end
                        end)
                    end
                end)
            end
        else
            task.delay(1, function()
                TutorialHUD.showStep()
            end)
        end
    end
end

function TutorialHUD.isCompleted()
    return completed
end

return TutorialHUD
