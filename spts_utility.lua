local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local RemoteEvent = ReplicatedStorage:WaitForChild("RemoteEvent")

local waypoints = {}
local autoTP = false
local autoFly = true
local autoRespawn = true
local tpBackOnRespawn = true
local antiIdle = true
local autoMS = false
local autoJF = false
local autoMed = false
local autoBestWeight = false
local quickSphere = false
local quickBullet = false
local autoQuestClaim = false
local activeZoneStat = nil -- nil | "BT" | "FS" | "PS"
local minimized = false
local lastDeathCFrame = nil

local TP_DELAY = 1.5
local TRAIN_DELAY = 0.2
local SKILL_DELAY = 0.12

local weightThresholds = {
    { tier = 1, name = "100 LB",   req = 100 },
    { tier = 2, name = "1 TON",    req = 1000 },
    { tier = 3, name = "10 TON",   req = 10000 },
    { tier = 4, name = "100 TON",  req = 100000 },
    { tier = 5, name = "1K TON",   req = 250000 },
    { tier = 6, name = "10K TON",  req = 1000000 },
    { tier = 7, name = "100K TON", req = 5000000 },
    { tier = 8, name = "1M TON",   req = 25000000 },
    { tier = 9, name = "10M TON",  req = 100000000 },
}

local suffixes = {
    {"Oc", 1e27}, {"Sp", 1e24}, {"Sx", 1e21},
    {"Qi", 1e18}, {"Qa", 1e15}, {"T", 1e12},
    {"B",  1e9},  {"M",  1e6},  {"K", 1e3},
}

local function fmtNum(n)
    if not n or n <= 0 then return "0" end
    for _, s in ipairs(suffixes) do
        if n >= s[2] then
            return string.format("%.2f%s", n / s[2], s[1])
        end
    end
    return tostring(math.floor(n))
end

local function parseNum(str)
    if not str then return nil end
    str = str:gsub("%s+", "")
    for _, s in ipairs(suffixes) do
        local num = str:match("^([%d%.]+)" .. s[1] .. "$") or str:match("^([%d%.]+)" .. s[1]:lower() .. "$")
        if num and tonumber(num) then
            return tonumber(num) * s[2]
        end
    end
    return tonumber(str)
end

local function fmtTime(secs)
    if not secs or secs ~= secs then return "---" end
    if secs <= 0 then return "Ready!" end
    if secs == math.huge then return "---" end
    if secs > 86400 * 30 then return ">30d" end
    if secs > 86400 then return string.format("%.1fd", secs / 86400) end
    if secs > 3600 then return string.format("%.1fh", secs / 3600) end
    if secs > 60 then return string.format("%.1fm", secs / 60) end
    return string.format("%.0fs", secs)
end

-- Load training zones from Workspace.Map.Training_WarnBbGuis
local zoneFolderMap = { BT = "BodyToughness", FS = "FistStrength", PS = "PsychicPower" }
local zoneCache = { BT = {}, FS = {}, PS = {} }

local function loadZones()
    local map = workspace:FindFirstChild("Map")
    local warnFolder = map and map:FindFirstChild("Training_WarnBbGuis")
    if not warnFolder then return end

    for shortKey, folderName in pairs(zoneFolderMap) do
        local list = {}
        local folder = warnFolder:FindFirstChild(folderName)
        if folder then
            for _, part in ipairs(folder:GetChildren()) do
                if part:IsA("BasePart") then
                    local lbl = part:FindFirstChildWhichIsA("TextLabel", true)
                    local raw = lbl and lbl.Text:match("Require%s*:%s*([%d%.]+%a*)%+")
                    local req = parseNum(raw) or 0
                    table.insert(list, {
                        name = part.Name,
                        part = part,
                        req = req,
                    })
                end
            end
            table.sort(list, function(a, b) return a.req < b.req end)
        end
        zoneCache[shortKey] = list
    end
end
loadZones()

-- Rolling 30s rate tracker
local statSamples = { BT = {}, FS = {}, PS = {}, MS = {}, JF = {} }
local function recordStat(key, val)
    local tbl = statSamples[key]
    local now = tick()
    table.insert(tbl, { t = now, v = val })
    while tbl[1] and (now - tbl[1].t) > 30 do
        table.remove(tbl, 1)
    end
end

local function getRate(key)
    local tbl = statSamples[key]
    if #tbl < 2 then return 0 end
    local dt = tbl[#tbl].t - tbl[1].t
    if dt < 1 then return 0 end
    return math.max(0, (tbl[#tbl].v - tbl[1].v) / dt)
end

-- Clean up old UI
local pGui = LocalPlayer:WaitForChild("PlayerGui")
local old = pGui:FindFirstChild("WaypointUI")
if old then old:Destroy() end

local connections = {}
local function track(conn)
    table.insert(connections, conn)
    return conn
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaypointUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = pGui

local function addCorner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = inst
end

local function addStroke(inst, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(55, 58, 70)
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
end

local FULL_SIZE = UDim2.new(0, 320, 0, 490)
local MINI_SIZE = UDim2.new(0, 320, 0, 40)

local Frame = Instance.new("Frame")
Frame.Size = FULL_SIZE
Frame.Position = UDim2.new(0, 24, 0.5, -245)
Frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
Frame.BorderSizePixel = 0
Frame.ClipsDescendants = true
Frame.Active = true
Frame.Draggable = true
Frame.Parent = ScreenGui
addCorner(Frame, 12)
addStroke(Frame, Color3.fromRGB(50, 54, 68), 1)

-- RightShift hides/shows the menu completely while keeping everything running
track(UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        Frame.Visible = not Frame.Visible
    end
end))

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 40)
Header.BackgroundColor3 = Color3.fromRGB(26, 29, 37)
Header.BorderSizePixel = 0
Header.Parent = Frame
addCorner(Header, 12)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -80, 1, 0)
Title.Position = UDim2.new(0, 14, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "SPTS Utility [RShift]"
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.TextColor3 = Color3.fromRGB(235, 238, 245)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.Parent = Header

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 26, 0, 24)
MinBtn.Position = UDim2.new(1, -62, 0.5, -12)
MinBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 60)
MinBtn.Text = "–"
MinBtn.TextColor3 = Color3.fromRGB(220, 224, 235)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 14
MinBtn.Parent = Header
addCorner(MinBtn, 6)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 26, 0, 24)
CloseBtn.Position = UDim2.new(1, -32, 0.5, -12)
CloseBtn.BackgroundColor3 = Color3.fromRGB(55, 34, 38)
CloseBtn.Text = "×"
CloseBtn.TextColor3 = Color3.fromRGB(235, 110, 110)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.Parent = Header
addCorner(CloseBtn, 6)

-- Tabs Bar (3 tabs)
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 30)
TabBar.Position = UDim2.new(0, 10, 0, 46)
TabBar.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
TabBar.BorderSizePixel = 0
TabBar.Parent = Frame
addCorner(TabBar, 8)

local function makeTabBtn(text, idx)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1 / 3, -4, 1, -4)
    b.Position = UDim2.new((idx - 1) / 3, 2, 0, 2)
    b.BackgroundColor3 = idx == 1 and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(15, 17, 22)
    b.Text = text
    b.TextColor3 = idx == 1 and Color3.new(1, 1, 1) or Color3.fromRGB(180, 185, 200)
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 11
    b.Parent = TabBar
    addCorner(b, 6)
    return b
end

local WPTabBtn = makeTabBtn("Waypoints", 1)
local TrainTabBtn = makeTabBtn("Train / Zone", 2)
local StatsTabBtn = makeTabBtn("Stats & ETA", 3)

local function makePage()
    local p = Instance.new("Frame")
    p.Size = UDim2.new(1, -20, 1, -90)
    p.Position = UDim2.new(0, 10, 0, 82)
    p.BackgroundTransparency = 1
    p.Visible = false
    p.Parent = Frame
    return p
end

local WPPage = makePage()
WPPage.Visible = true
local TrainPage = makePage()
local StatsPage = makePage()

local function selectTab(activeBtn)
    for _, pair in ipairs({{WPTabBtn, WPPage}, {TrainTabBtn, TrainPage}, {StatsTabBtn, StatsPage}}) do
        local isSel = pair[1] == activeBtn
        pair[2].Visible = isSel
        pair[1].BackgroundColor3 = isSel and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(15, 17, 22)
        pair[1].TextColor3 = isSel and Color3.new(1, 1, 1) or Color3.fromRGB(180, 185, 200)
    end
end

WPTabBtn.MouseButton1Click:Connect(function() selectTab(WPTabBtn) end)
TrainTabBtn.MouseButton1Click:Connect(function() selectTab(TrainTabBtn) end)
StatsTabBtn.MouseButton1Click:Connect(function() selectTab(StatsTabBtn) end)

MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    Frame.Size = minimized and MINI_SIZE or FULL_SIZE
    MinBtn.Text = minimized and "+" or "–"
end)

CloseBtn.MouseButton1Click:Connect(function()
    autoTP = false
    autoMS = false
    autoJF = false
    autoMed = false
    autoBestWeight = false
    autoRespawn = false
    quickSphere = false
    quickBullet = false
    autoQuestClaim = false
    activeZoneStat = nil
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    ScreenGui:Destroy()
end)

local function makeBtn(parent, size, pos, text, bg)
    local b = Instance.new("TextButton")
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = bg
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 11
    b.Parent = parent
    addCorner(b, 8)
    return b
end

-- === WAYPOINTS PAGE ===
local AddBtn = makeBtn(WPPage, UDim2.new(0.32, 0, 0, 28), UDim2.new(0, 0, 0, 0), "+ Add", Color3.fromRGB(46, 160, 95))
local ClearBtn = makeBtn(WPPage, UDim2.new(0.28, 0, 0, 28), UDim2.new(0.34, 0, 0, 0), "Clear", Color3.fromRGB(45, 48, 60))
ClearBtn.TextColor3 = Color3.fromRGB(220, 110, 110)
local AutoBtn = makeBtn(WPPage, UDim2.new(0.36, 0, 0, 28), UDim2.new(0.64, 0, 0, 0), "Auto TP: OFF", Color3.fromRGB(42, 46, 58))

local FlyBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0, 0, 0, 34), "Auto Fly: ON", Color3.fromRGB(56, 120, 220))
local RespawnBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0.51, 0, 0, 34), "Respawn: ON", Color3.fromRGB(56, 120, 220))

local TPBackBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0, 0, 0, 68), "TP Back: ON", Color3.fromRGB(56, 120, 220))
local IdleBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0.51, 0, 0, 68), "Anti-Idle: ON", Color3.fromRGB(56, 120, 220))

local List = Instance.new("ScrollingFrame")
List.Size = UDim2.new(1, 0, 1, -104)
List.Position = UDim2.new(0, 0, 0, 104)
List.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
List.BorderSizePixel = 0
List.AutomaticCanvasSize = Enum.AutomaticSize.Y
List.CanvasSize = UDim2.new(0, 0, 0, 0)
List.ScrollBarThickness = 4
List.ScrollBarImageColor3 = Color3.fromRGB(80, 85, 105)
List.Parent = WPPage
addCorner(List, 8)
addStroke(List, Color3.fromRGB(38, 41, 52), 1)

local Padding = Instance.new("UIPadding")
Padding.PaddingTop = UDim.new(0, 6)
Padding.PaddingBottom = UDim.new(0, 6)
Padding.PaddingLeft = UDim.new(0, 6)
Padding.PaddingRight = UDim.new(0, 6)
Padding.Parent = List

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 6)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = List

-- === TRAIN / ZONE PAGE ===
local MSBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 30), UDim2.new(0, 0, 0, 0), "Auto MS: OFF", Color3.fromRGB(42, 46, 58))
local JFBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 30), UDim2.new(0.51, 0, 0, 0), "Auto JF: OFF", Color3.fromRGB(42, 46, 58))
local MedBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 30), UDim2.new(0, 0, 0, 36), "Meditate: OFF", Color3.fromRGB(42, 46, 58))
local WeightBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 30), UDim2.new(0.51, 0, 0, 36), "Best Weight: OFF", Color3.fromRGB(42, 46, 58))

local SphereBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 30), UDim2.new(0, 0, 0, 72), "Quick Sphere: OFF", Color3.fromRGB(42, 46, 58))
local BulletBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 30), UDim2.new(0.51, 0, 0, 72), "Quick Bullet: OFF", Color3.fromRGB(42, 46, 58))

local QuestClaimBtn = makeBtn(TrainPage, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0, 108), "Auto Claim Quests: OFF", Color3.fromRGB(42, 46, 58))

-- Auto Zone selector row
local ZoneBTBtn = makeBtn(TrainPage, UDim2.new(0.32, 0, 0, 30), UDim2.new(0, 0, 0, 146), "Zone BT: OFF", Color3.fromRGB(42, 46, 58))
local ZoneFSBtn = makeBtn(TrainPage, UDim2.new(0.32, 0, 0, 30), UDim2.new(0.34, 0, 0, 146), "Zone FS: OFF", Color3.fromRGB(42, 46, 58))
local ZonePSBtn = makeBtn(TrainPage, UDim2.new(0.32, 0, 0, 30), UDim2.new(0.68, 0, 0, 146), "Zone PS: OFF", Color3.fromRGB(42, 46, 58))

local TrainStatsBox = Instance.new("TextLabel")
TrainStatsBox.Size = UDim2.new(1, 0, 1, -184)
TrainStatsBox.Position = UDim2.new(0, 0, 0, 184)
TrainStatsBox.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
TrainStatsBox.Text = "MS: --  |  JF: --\nWeight: --  |  Next: ---\nZone: OFF"
TrainStatsBox.TextColor3 = Color3.fromRGB(185, 192, 210)
TrainStatsBox.Font = Enum.Font.Gotham
TrainStatsBox.TextSize = 11
TrainStatsBox.Parent = TrainPage
addCorner(TrainStatsBox, 8)
addStroke(TrainStatsBox, Color3.fromRGB(38, 41, 52), 1)

-- === STATS & ETA PAGE ===
local StatsCard = Instance.new("Frame")
StatsCard.Size = UDim2.new(1, 0, 0, 175)
StatsCard.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
StatsCard.BorderSizePixel = 0
StatsCard.Parent = StatsPage
addCorner(StatsCard, 8)
addStroke(StatsCard, Color3.fromRGB(38, 41, 52), 1)

local function makeStatRow(y, color)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -16, 0, 22)
    l.Position = UDim2.new(0, 8, 0, y)
    l.BackgroundTransparency = 1
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3 = color
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 11
    l.Text = "..."
    l.Parent = StatsCard
    return l
end

local btRow = makeStatRow(8, Color3.fromRGB(255, 160, 80))
local fsRow = makeStatRow(32, Color3.fromRGB(110, 185, 255))
local psRow = makeStatRow(56, Color3.fromRGB(200, 125, 255))
local msRow = makeStatRow(80, Color3.fromRGB(100, 220, 190))
local jfRow = makeStatRow(104, Color3.fromRGB(110, 225, 120))
local weightRow = makeStatRow(128, Color3.fromRGB(215, 225, 120))
local hpRow = makeStatRow(150, Color3.fromRGB(185, 192, 210))

-- Custom Goal ETA Calculator
local CalcCard = Instance.new("Frame")
CalcCard.Size = UDim2.new(1, 0, 1, -183)
CalcCard.Position = UDim2.new(0, 0, 0, 183)
CalcCard.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
CalcCard.BorderSizePixel = 0
CalcCard.Parent = StatsPage
addCorner(CalcCard, 8)
addStroke(CalcCard, Color3.fromRGB(38, 41, 52), 1)

local CalcTitle = Instance.new("TextLabel")
CalcTitle.Size = UDim2.new(1, -16, 0, 22)
CalcTitle.Position = UDim2.new(0, 8, 0, 6)
CalcTitle.BackgroundTransparency = 1
CalcTitle.TextXAlignment = Enum.TextXAlignment.Left
CalcTitle.Text = "Goal ETA Calculator"
CalcTitle.TextColor3 = Color3.fromRGB(230, 234, 245)
CalcTitle.Font = Enum.Font.GothamBold
CalcTitle.TextSize = 12
CalcTitle.Parent = CalcCard

local statKeys = {"MS", "JF", "BT", "FS", "PS"}
local selectedStatIdx = 1

local StatCycleBtn = makeBtn(CalcCard, UDim2.new(0.32, 0, 0, 28), UDim2.new(0, 8, 0, 32), "Stat: MS", Color3.fromRGB(45, 48, 60))

local GoalBox = Instance.new("TextBox")
GoalBox.Size = UDim2.new(0.62, -16, 0, 28)
GoalBox.Position = UDim2.new(0.34, 4, 0, 32)
GoalBox.BackgroundColor3 = Color3.fromRGB(26, 29, 37)
GoalBox.Text = "250K"
GoalBox.PlaceholderText = "Goal (e.g. 1M, 100M)"
GoalBox.TextColor3 = Color3.new(1, 1, 1)
GoalBox.Font = Enum.Font.Gotham
GoalBox.TextSize = 12
GoalBox.ClearTextOnFocus = false
GoalBox.Parent = CalcCard
addCorner(GoalBox, 6)
addStroke(GoalBox, Color3.fromRGB(50, 54, 68), 1)

local CalcOutput = Instance.new("TextLabel")
CalcOutput.Size = UDim2.new(1, -16, 1, -70)
CalcOutput.Position = UDim2.new(0, 8, 0, 66)
CalcOutput.BackgroundTransparency = 1
CalcOutput.TextXAlignment = Enum.TextXAlignment.Left
CalcOutput.TextYAlignment = Enum.TextYAlignment.Top
CalcOutput.TextColor3 = Color3.fromRGB(130, 220, 255)
CalcOutput.Font = Enum.Font.Gotham
CalcOutput.TextSize = 11
CalcOutput.Text = "Progress: --\nRemaining: --\nETA: ---"
CalcOutput.Parent = CalcCard

StatCycleBtn.MouseButton1Click:Connect(function()
    selectedStatIdx = (selectedStatIdx % #statKeys) + 1
    StatCycleBtn.Text = "Stat: " .. statKeys[selectedStatIdx]
end)

-- === GAME HELPERS ===
local function getMainEnv()
    local ps = LocalPlayer:FindFirstChild("PlayerScripts")
    local ls = ps and ps:FindFirstChild("LocalScript")
    if ls and getsenv then
        local ok, env = pcall(getsenv, ls)
        if ok then return env end
    end
    return nil
end

local function getTargetWeightTier(data)
    if not data then return 0, nil end
    local minStat = math.min(data.MovementSpeed or 0, data.JumpForce or 0)
    local bestTier = 0
    local nextWeight = weightThresholds[1]
    for i, w in ipairs(weightThresholds) do
        if minStat >= w.req then
            bestTier = w.tier
            nextWeight = weightThresholds[i + 1]
        end
    end
    return bestTier, nextWeight
end

local function equipBestWeight()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local env = getMainEnv()
    local data = env and env._G and env._G.ClientPlrData
    if not (char and hum and hum.Health > 0 and data) then return end

    local bestTier = getTargetWeightTier(data)
    local hasWeightObj = char:FindFirstChild("SPTS_Weight") ~= nil
    if (data.EquippedWeight or 0) ~= bestTier or (bestTier > 0 and not hasWeightObj) then
        RemoteEvent:FireServer({ "EquipWeight_Request", bestTier })
    end
end

local function applyMeditation(active)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if not (char and hum and hum.Health > 0) then return end

    if active then
        local tool = char:FindFirstChild("Meditate") or (bp and bp:FindFirstChild("Meditate"))
        if tool and tool:IsA("Tool") then
            if tool.Parent ~= char then
                hum:EquipTool(tool)
                task.wait(0.1)
            end
            pcall(function() tool:Activate() end)
        end
        RemoteEvent:FireServer({ "Meditation_Request", true })
    else
        RemoteEvent:FireServer({ "Meditation_Request", false })
        local equipped = char:FindFirstChild("Meditate")
        if equipped then
            hum:UnequipTools()
        end
    end
end

local function enableBuiltInFlight()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root and hum.Health > 0) then return end

    local env = getMainEnv()
    if env then
        if env.Flying and root:FindFirstChild("FlyBodyVel") then return end
        local data = env._G and env._G.ClientPlrData
        if data and data.JumpForce >= 10000 and data.PsychicPower >= 50 and type(env.FlyFunc) == "function" then
            env.CanFly = false
            env.Flying = true
            if env._G then env._G.Flying = true end
            hum:SetStateEnabled(5, false)
            hum:SetStateEnabled(7, false)
            hum:SetStateEnabled(8, false)
            pcall(function()
                if env.PlayAnim and env.AnimStorage then
                    env.PlayAnim(env.AnimStorage:WaitForChild("FlyIdleAnim"))
                end
            end)
            RemoteEvent:FireServer({ "Update_Flying_Status", true })
            task.spawn(env.FlyFunc)
        end
    end
end

local function tpTo(cf)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then
        root.Anchored = false
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = cf
        if autoFly then
            enableBuiltInFlight()
        end
    end
end

local function getBestZone(shortKey, statVal)
    local zones = zoneCache[shortKey] or {}
    local best = nil
    local nextZone = zones[1]
    for i, z in ipairs(zones) do
        if statVal >= z.req then
            best = z
            nextZone = zones[i + 1]
        end
    end
    return best, nextZone
end

local function claimCompletedQuests(data)
    if not (data and data.QuestData) then return 0 end
    local ok, clientDataMod = pcall(function()
        return require(ReplicatedStorage.Modules.ClientDataStorage_Module)
    end)
    if not (ok and clientDataMod and clientDataMod.DailyandWeekliQuest_INFO) then return 0 end

    local claimed = 0
    for key, info in pairs(clientDataMod.DailyandWeekliQuest_INFO) do
        if info.DailyQuest and data.QuestData.DailyQuest and data.QuestData.DailyQuest[key] then
            local q = data.QuestData.DailyQuest[key]
            if not q.Claim and (q.Progress or 0) >= (info.req or math.huge) then
                RemoteEvent:FireServer({ "DLQ", key, "Claim" })
                q.Claim = true
                claimed += 1
            end
        elseif info.WeeklyQuest and data.QuestData.WeeklyQuest and data.QuestData.WeeklyQuest[key] then
            local q = data.QuestData.WeeklyQuest[key]
            if not q.Claim and (q.Progress or 0) >= (info.req or math.huge) then
                RemoteEvent:FireServer({ "WLQ", key, "Claim" })
                q.Claim = true
                claimed += 1
            end
        end
    end
    return claimed
end

local function fireButton(btn)
    for _, sigName in ipairs({"MouseButton1Click", "Activated"}) do
        local ok, conns = pcall(getconnections, btn[sigName])
        if ok and conns then
            for _, conn in ipairs(conns) do
                pcall(function() conn:Fire() end)
            end
        end
    end
end

local function refreshList()
    for _, child in ipairs(List:GetChildren()) do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end

    for i, wp in ipairs(waypoints) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 32)
        row.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
        row.BorderSizePixel = 0
        row.LayoutOrder = i
        row.Parent = List
        addCorner(row, 6)

        local tpBtn = Instance.new("TextButton")
        tpBtn.Size = UDim2.new(1, -36, 1, 0)
        tpBtn.BackgroundTransparency = 1
        tpBtn.Text = string.format("  Waypoint %d  (%.0f, %.0f, %.0f)", i, wp.Position.X, wp.Position.Y, wp.Position.Z)
        tpBtn.TextXAlignment = Enum.TextXAlignment.Left
        tpBtn.TextColor3 = Color3.fromRGB(230, 234, 242)
        tpBtn.Font = Enum.Font.Gotham
        tpBtn.TextSize = 12
        tpBtn.Parent = row
        tpBtn.MouseButton1Click:Connect(function()
            tpTo(wp)
        end)

        local delBtn = Instance.new("TextButton")
        delBtn.Size = UDim2.new(0, 24, 0, 24)
        delBtn.Position = UDim2.new(1, -28, 0.5, -12)
        delBtn.BackgroundColor3 = Color3.fromRGB(48, 32, 36)
        delBtn.Text = "×"
        delBtn.TextColor3 = Color3.fromRGB(235, 100, 100)
        delBtn.Font = Enum.Font.GothamBold
        delBtn.TextSize = 14
        delBtn.Parent = row
        addCorner(delBtn, 5)
        delBtn.MouseButton1Click:Connect(function()
            table.remove(waypoints, i)
            refreshList()
        end)
    end
end

-- === BUTTON CONNECTIONS ===
AddBtn.MouseButton1Click:Connect(function()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        table.insert(waypoints, root.CFrame)
        refreshList()
    end
end)

ClearBtn.MouseButton1Click:Connect(function()
    table.clear(waypoints)
    refreshList()
end)

AutoBtn.MouseButton1Click:Connect(function()
    autoTP = not autoTP
    AutoBtn.Text = autoTP and "Auto TP: ON" or "Auto TP: OFF"
    AutoBtn.BackgroundColor3 = autoTP and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
end)

FlyBtn.MouseButton1Click:Connect(function()
    autoFly = not autoFly
    FlyBtn.Text = autoFly and "Auto Fly: ON" or "Auto Fly: OFF"
    FlyBtn.BackgroundColor3 = autoFly and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
end)

RespawnBtn.MouseButton1Click:Connect(function()
    autoRespawn = not autoRespawn
    RespawnBtn.Text = autoRespawn and "Respawn: ON" or "Respawn: OFF"
    RespawnBtn.BackgroundColor3 = autoRespawn and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
end)

TPBackBtn.MouseButton1Click:Connect(function()
    tpBackOnRespawn = not tpBackOnRespawn
    TPBackBtn.Text = tpBackOnRespawn and "TP Back: ON" or "TP Back: OFF"
    TPBackBtn.BackgroundColor3 = tpBackOnRespawn and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
end)

IdleBtn.MouseButton1Click:Connect(function()
    antiIdle = not antiIdle
    IdleBtn.Text = antiIdle and "Anti-Idle: ON" or "Anti-Idle: OFF"
    IdleBtn.BackgroundColor3 = antiIdle and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
end)

MSBtn.MouseButton1Click:Connect(function()
    autoMS = not autoMS
    MSBtn.Text = autoMS and "Auto MS: ON" or "Auto MS: OFF"
    MSBtn.BackgroundColor3 = autoMS and Color3.fromRGB(46, 160, 95) or Color3.fromRGB(42, 46, 58)
end)

JFBtn.MouseButton1Click:Connect(function()
    autoJF = not autoJF
    JFBtn.Text = autoJF and "Auto JF: ON" or "Auto JF: OFF"
    JFBtn.BackgroundColor3 = autoJF and Color3.fromRGB(46, 160, 95) or Color3.fromRGB(42, 46, 58)
end)

MedBtn.MouseButton1Click:Connect(function()
    autoMed = not autoMed
    MedBtn.Text = autoMed and "Meditate: ON" or "Meditate: OFF"
    MedBtn.BackgroundColor3 = autoMed and Color3.fromRGB(130, 70, 200) or Color3.fromRGB(42, 46, 58)
    task.spawn(applyMeditation, autoMed)
end)

WeightBtn.MouseButton1Click:Connect(function()
    autoBestWeight = not autoBestWeight
    WeightBtn.Text = autoBestWeight and "Best Weight: ON" or "Best Weight: OFF"
    WeightBtn.BackgroundColor3 = autoBestWeight and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
    if autoBestWeight then
        task.spawn(equipBestWeight)
    end
end)

SphereBtn.MouseButton1Click:Connect(function()
    quickSphere = not quickSphere
    SphereBtn.Text = quickSphere and "Quick Sphere: ON" or "Quick Sphere: OFF"
    SphereBtn.BackgroundColor3 = quickSphere and Color3.fromRGB(200, 120, 40) or Color3.fromRGB(42, 46, 58)
end)

BulletBtn.MouseButton1Click:Connect(function()
    quickBullet = not quickBullet
    BulletBtn.Text = quickBullet and "Quick Bullet: ON" or "Quick Bullet: OFF"
    BulletBtn.BackgroundColor3 = quickBullet and Color3.fromRGB(200, 120, 40) or Color3.fromRGB(42, 46, 58)
end)

QuestClaimBtn.MouseButton1Click:Connect(function()
    autoQuestClaim = not autoQuestClaim
    QuestClaimBtn.Text = autoQuestClaim and "Auto Claim Quests: ON" or "Auto Claim Quests: OFF"
    QuestClaimBtn.BackgroundColor3 = autoQuestClaim and Color3.fromRGB(46, 160, 95) or Color3.fromRGB(42, 46, 58)
end)

local function refreshZoneButtons()
    ZoneBTBtn.Text = activeZoneStat == "BT" and "Zone BT: ON" or "Zone BT: OFF"
    ZoneBTBtn.BackgroundColor3 = activeZoneStat == "BT" and Color3.fromRGB(200, 110, 45) or Color3.fromRGB(42, 46, 58)
    ZoneFSBtn.Text = activeZoneStat == "FS" and "Zone FS: ON" or "Zone FS: OFF"
    ZoneFSBtn.BackgroundColor3 = activeZoneStat == "FS" and Color3.fromRGB(56, 120, 220) or Color3.fromRGB(42, 46, 58)
    ZonePSBtn.Text = activeZoneStat == "PS" and "Zone PS: ON" or "Zone PS: OFF"
    ZonePSBtn.BackgroundColor3 = activeZoneStat == "PS" and Color3.fromRGB(130, 70, 200) or Color3.fromRGB(42, 46, 58)
end

ZoneBTBtn.MouseButton1Click:Connect(function()
    activeZoneStat = (activeZoneStat == "BT") and nil or "BT"
    refreshZoneButtons()
end)

ZoneFSBtn.MouseButton1Click:Connect(function()
    activeZoneStat = (activeZoneStat == "FS") and nil or "FS"
    refreshZoneButtons()
end)

ZonePSBtn.MouseButton1Click:Connect(function()
    activeZoneStat = (activeZoneStat == "PS") and nil or "PS"
    refreshZoneButtons()
end)

-- === CHARACTER / ANTI-IDLE HOOKS ===
local function hookCharacter(char)
    local hum = char:WaitForChild("Humanoid", 5)
    if hum then
        track(hum.Died:Connect(function()
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                lastDeathCFrame = root.CFrame
            end
        end))
    end
end

if LocalPlayer.Character then
    hookCharacter(LocalPlayer.Character)
end

track(LocalPlayer.CharacterAdded:Connect(function(char)
    if not ScreenGui.Parent then return end
    hookCharacter(char)
    task.wait(1.2)
    if autoRespawn and tpBackOnRespawn and lastDeathCFrame and not autoTP and not activeZoneStat then
        tpTo(lastDeathCFrame)
        lastDeathCFrame = nil
    end
    if autoBestWeight then
        equipBestWeight()
    end
    if autoMed then
        applyMeditation(true)
    end
end))

track(LocalPlayer.Idled:Connect(function()
    if antiIdle then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end))

-- === LOOPS ===
-- Auto TP loop
task.spawn(function()
    while ScreenGui.Parent do
        if autoTP and #waypoints > 0 then
            for _, wp in ipairs(waypoints) do
                if not autoTP or not ScreenGui.Parent then break end
                tpTo(wp)
                task.wait(TP_DELAY)
            end
        else
            task.wait(0.2)
        end
    end
end)

-- Auto Respawn loop
task.spawn(function()
    while ScreenGui.Parent do
        if autoRespawn then
            local intro = pGui:FindFirstChild("IntroGui")
            local playBtn = intro and intro:FindFirstChild("PlayBtn")
            if intro and intro.Enabled and playBtn and playBtn.Visible then
                fireButton(playBtn)
                RemoteEvent:FireServer({ "Respawn" })
                task.wait(1.5)
            else
                task.wait(0.4)
            end
        else
            task.wait(0.5)
        end
    end
end)

-- Auto Train (MS / JF) loop
task.spawn(function()
    while ScreenGui.Parent do
        if autoMS then
            RemoteEvent:FireServer({ "Add_MS_Request" })
        end
        if autoJF then
            RemoteEvent:FireServer({ "Add_JF_Request" })
        end
        task.wait(TRAIN_DELAY)
    end
end)

-- Quick-Fire Skills loop
task.spawn(function()
    local hand = "Right"
    while ScreenGui.Parent do
        if quickSphere or quickBullet then
            local targetPos = Mouse.Hit and Mouse.Hit.Position
            if not targetPos then
                local cam = workspace.CurrentCamera
                if cam then
                    targetPos = cam.CFrame.Position + cam.CFrame.LookVector * 200
                end
            end
            if targetPos then
                if quickSphere then
                    RemoteEvent:FireServer({ "Skill_SpherePunch", targetPos })
                end
                if quickBullet then
                    hand = (hand == "Right") and "Left" or "Right"
                    RemoteEvent:FireServer({ "Skill_BulletPunch", hand, targetPos })
                end
            end
            task.wait(SKILL_DELAY)
        else
            task.wait(0.2)
        end
    end
end)

-- Live Stats, Gain Rates, ETA, Auto Zone + Auto Quest Claim loop
task.spawn(function()
    local ticks = 0
    while ScreenGui.Parent do
        local env = getMainEnv()
        local data = env and env._G and env._G.ClientPlrData
        if data then
            local bt = data.BodyToughness or 0
            local fs = data.FistStrength or 0
            local ps = data.PsychicPower or 0
            local ms = data.MovementSpeed or 0
            local jf = data.JumpForce or 0

            recordStat("BT", bt)
            recordStat("FS", fs)
            recordStat("PS", ps)
            recordStat("MS", ms)
            recordStat("JF", jf)

            local btRate = getRate("BT")
            local fsRate = getRate("FS")
            local psRate = getRate("PS")
            local msRate = getRate("MS")
            local jfRate = getRate("JF")

            local targetTier, nextWeight = getTargetWeightTier(data)
            local nextWeightETA = "MAXED"
            if nextWeight then
                local msRem = math.max(0, nextWeight.req - ms)
                local jfRem = math.max(0, nextWeight.req - jf)
                local etaMS = msRem == 0 and 0 or (msRate > 0 and (msRem / msRate) or math.huge)
                local etaJF = jfRem == 0 and 0 or (jfRate > 0 and (jfRem / jfRate) or math.huge)
                nextWeightETA = fmtTime(math.max(etaMS, etaJF)) .. " (" .. nextWeight.name .. ")"
            end

            -- Auto Zone logic
            local zoneStatus = "Zone: OFF"
            if activeZoneStat then
                local statMap = {
                    BT = { val = bt, rate = btRate },
                    FS = { val = fs, rate = fsRate },
                    PS = { val = ps, rate = psRate },
                }
                local s = statMap[activeZoneStat]
                local bestZ, nextZ = getBestZone(activeZoneStat, s.val)
                if bestZ and bestZ.part and bestZ.part.Parent then
                    local char = LocalPlayer.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if root and hum and hum.Health > 0 then
                        if (root.Position - bestZ.part.Position).Magnitude > 12 then
                            tpTo(CFrame.new(bestZ.part.Position + Vector3.new(0, 3, 0)))
                        end
                    end
                    local nextTxt = "MAXED"
                    if nextZ then
                        local rem = math.max(0, nextZ.req - s.val)
                        local eta = rem == 0 and 0 or (s.rate > 0 and (rem / s.rate) or math.huge)
                        nextTxt = string.format("%s (%s)", fmtNum(nextZ.req), fmtTime(eta))
                    end
                    zoneStatus = string.format("Zone (%s): %s\nNext Zone: %s", activeZoneStat, bestZ.name, nextTxt)
                else
                    zoneStatus = string.format("Zone (%s): Need %s", activeZoneStat, nextZ and fmtNum(nextZ.req) or "---")
                end
            end

            TrainStatsBox.Text = string.format(
                "MS: %s (+%s/s) | JF: %s (+%s/s)\nWeight: Tier %d/%d | Next: %s\n%s",
                fmtNum(ms), fmtNum(msRate),
                fmtNum(jf), fmtNum(jfRate),
                data.EquippedWeight or 0, targetTier,
                nextWeightETA,
                zoneStatus
            )

            -- Stats & ETA tab rows
            btRow.Text = string.format("BT: %s   (+%s/s)", fmtNum(bt), fmtNum(btRate))
            fsRow.Text = string.format("FS: %s   (+%s/s)", fmtNum(fs), fmtNum(fsRate))
            psRow.Text = string.format("PS: %s   (+%s/s)", fmtNum(ps), fmtNum(psRate))
            msRow.Text = string.format("MS: %s   (+%s/s)", fmtNum(ms), fmtNum(msRate))
            jfRow.Text = string.format("JF: %s   (+%s/s)", fmtNum(jf), fmtNum(jfRate))
            weightRow.Text = string.format("Weight: Tier %d/%d   |   Tokens: %s", data.EquippedWeight or 0, targetTier, fmtNum(data.Token or 0))

            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.MaxHealth > 0 then
                hpRow.Text = string.format("HP: %d%% (%s / %s)", math.floor((hum.Health / hum.MaxHealth) * 100), fmtNum(hum.Health), fmtNum(hum.MaxHealth))
            else
                hpRow.Text = "HP: dead"
            end

            -- Goal ETA Calculator
            local statKey = statKeys[selectedStatIdx]
            local allStats = {
                MS = { val = ms, rate = msRate },
                JF = { val = jf, rate = jfRate },
                BT = { val = bt, rate = btRate },
                FS = { val = fs, rate = fsRate },
                PS = { val = ps, rate = psRate },
            }
            local cur = allStats[statKey]
            local goalVal = parseNum(GoalBox.Text)
            if goalVal and goalVal > 0 then
                local rem = math.max(0, goalVal - cur.val)
                local pct = math.min(100, (cur.val / goalVal) * 100)
                local eta = rem == 0 and 0 or (cur.rate > 0 and (rem / cur.rate) or math.huge)
                CalcOutput.Text = string.format(
                    "Progress: %.2f%% (%s / %s)\nRemaining: %s\nETA: %s",
                    pct, fmtNum(cur.val), fmtNum(goalVal), fmtNum(rem), fmtTime(eta)
                )
            else
                CalcOutput.Text = "Enter a valid target (e.g. 250K, 5M, 100M)"
            end

            ticks += 1
            if autoBestWeight and ticks % 2 == 0 then
                equipBestWeight()
            end
            if autoQuestClaim and ticks % 3 == 0 then
                claimCompletedQuests(data)
            end
        end
        task.wait(1)
    end
end)
