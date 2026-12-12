local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local RemoteEvent = ReplicatedStorage:WaitForChild("RemoteEvent")
local ClientDataStorage = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ClientDataStorage_Module"))

local waypoints = {}
local autoTP = false
local autoFly = false
local autoRespawn = true
local tpBackOnRespawn = false
local antiIdle = true
local autoMS = true
local autoJF = true
local autoMed = false
local autoBestWeight = true
local autoHitNPC = false
local tpToNPC = false
local npcMaxRange = 80
local smartBTFarm = false
local smartFarmState = "BT" -- "BT" | "BULLY"
local smartBTZones = {
    { label = "100 Water",     part = "Water" },
    { label = "10K Fire",      part = "FirePart" },
    { label = "100K Ice",      part = "IcePart" },
    { label = "1M Tornado",    part = "TornadoTouchPart" },
    { label = "10M Lava",      part = "LavaPart" },
    { label = "1B GreenFire",  part = "GreenFirePart" },
    { label = "100B Acid",     part = "AcidPart" },
    { label = "10T Lava2",     part = "LavaPart2" },
}
local smartBTZoneIdx = 6 -- default 1B GreenFire
local smartFarmMobs = {
    { label = "City Bully", spawnKey = "1" },
}
local smartFarmMobIdx = 1
local smartEscapePct = 15
local smartEscapePresets = { 10, 15, 20, 25, 30, 40, 50 }
local autoQuestClaim = false
local autoMainQuest = false
local activeZoneStat = nil -- nil | "BT" | "FS" | "PS"
local zoneGeneration = 0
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

-- Zone definitions (matching Workspace.Map.Training_Collisions)
local zoneData = {
    BT = {
        folder = "BodyToughness",
        stat = "BodyToughness",
        zones = {
            { name = "Water",            req = 100,  mqReq = 0 },
            { name = "FirePart",         req = 1e4,  mqReq = 0 },
            { name = "IcePart",          req = 1e5,  mqReq = 0 },
            { name = "TornadoTouchPart", req = 1e6,  mqReq = 0 },
            { name = "LavaPart",         req = 1e7,  mqReq = 0 },
            { name = "GreenFirePart",    req = 1e9,  mqReq = 0 },
            { name = "AcidPart",         req = 1e11, mqReq = 0 },
            { name = "LavaPart2",        req = 1e13, mqReq = 0 },
        },
    },
    FS = {
        folder = "FistStrength",
        stat = "FistStrength",
        zones = {
            { name = "TrainingArea_2", req = 0,    mqReq = 4 },
            { name = "TrainingArea_3", req = 0,    mqReq = 10 },
            { name = "TrainingArea_4", req = 1e9,  mqReq = 10 },
            { name = "TrainingArea_5", req = 1e11, mqReq = 10 },
            { name = "TrainingArea_6", req = 1e13, mqReq = 10 },
        },
    },
    PS = {
        folder = "PsychicPower",
        stat = "PsychicPower",
        zones = {
            { name = "TrainingArea_3",  req = 1e6,    mqReq = 10 },
            { name = "TrainingArea_4",  req = 1e9,    mqReq = 10 },
            { name = "TrainingArea_5",  req = 1e12,   mqReq = 10 },
            { name = "TrainingArea_6",  req = 1e15,   mqReq = 10 },
            { name = "TrainingArea_7",  req = 1e17,   mqReq = 1 },
            { name = "TrainingArea_8",  req = 1e19,   mqReq = 1 },
            { name = "TrainingArea_9",  req = 1e21,   mqReq = 1 },
            { name = "TrainingArea_10", req = 2.5e23, mqReq = 1 },
            { name = "TrainingArea_11", req = 6e25,   mqReq = 1 },
            { name = "TrainingArea_12", req = 1.5e28, mqReq = 1 },
        },
    },
}

local function findZonePart(folderName, partRef)
    if not partRef then return nil end
    if typeof(partRef) == "Instance" and partRef:IsA("BasePart") then
        return partRef
    end
    if type(partRef) ~= "string" then return nil end
    local map = workspace:FindFirstChild("Map")
    local col = map and map:FindFirstChild("Training_Collisions")
    local folder = col and col:FindFirstChild(folderName)
    if folder and folder:FindFirstChild(partRef) then
        return folder[partRef]
    end
    local ta = map and map:FindFirstChild("TrainingArea")
    if ta and ta:FindFirstChild(partRef) then
        return ta[partRef]
    end
    return nil
end

local function getBestZone(shortKey, data)
    local cfg = zoneData[shortKey]
    if not (cfg and data) then return nil, nil end

    local statVal = data[cfg.stat] or 0
    local mqNo = (data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0

    local best = nil
    local nextZone = nil
    for i, entry in ipairs(cfg.zones) do
        local part = findZonePart(cfg.folder, entry.name)
        if part then
            if statVal >= entry.req and mqNo >= entry.mqReq then
                best = { idx = i, name = entry.name, part = part, req = entry.req, mqReq = entry.mqReq }
            elseif not nextZone then
                nextZone = { idx = i, name = entry.name, part = part, req = entry.req, mqReq = entry.mqReq }
            end
        end
    end
    return best, nextZone
end

-- Rolling 30s rate tracker
local statSamples = { BT = {}, FS = {}, PS = {}, MS = {}, JF = {}, TOK = {} }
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

local FULL_SIZE = UDim2.new(0, 325, 0, 560)

local Frame = Instance.new("Frame")
Frame.Size = FULL_SIZE
Frame.Position = UDim2.new(0, 24, 0.5, -280)
Frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
Frame.BorderSizePixel = 0
Frame.ClipsDescendants = true
Frame.Active = true
Frame.Draggable = false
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

-- Header (drag window from Header only so button clicks never get swallowed)
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 40)
Header.BackgroundColor3 = Color3.fromRGB(26, 29, 37)
Header.BorderSizePixel = 0
Header.Active = true
Header.Parent = Frame
addCorner(Header, 12)

do
    local draggingWin, dragStart, startPos = false, nil, nil
    Header.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingWin = true
            dragStart = inp.Position
            startPos = Frame.Position
        end
    end)
    track(UserInputService.InputChanged:Connect(function(inp)
        if draggingWin and inp.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = inp.Position - dragStart
            Frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if draggingWin and inp.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingWin = false
        end
    end))
end

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -50, 1, 0)
Title.Position = UDim2.new(0, 14, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "SPTS Utility v2.10 [RShift]"
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.TextColor3 = Color3.fromRGB(235, 238, 245)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.Parent = Header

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
local TrainTabBtn = makeTabBtn("Train / Quest", 2)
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

CloseBtn.Activated:Connect(function()
    autoTP = false
    autoMS = false
    autoJF = false
    autoMed = false
    autoBestWeight = false
    autoRespawn = false
    autoHitNPC = false
    tpToNPC = false
    smartBTFarm = false
    autoQuestClaim = false
    autoMainQuest = false
    activeZoneStat = nil
    pcall(clearZonePlatform)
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

local FlyBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0, 0, 0, 34), "Auto Fly: OFF", Color3.fromRGB(42, 46, 58))
local RespawnBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0.51, 0, 0, 34), "Respawn: ON", Color3.fromRGB(56, 120, 220))

local TPBackBtn = makeBtn(WPPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0, 0, 0, 68), "TP Back: OFF", Color3.fromRGB(42, 46, 58))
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

-- === TRAIN / QUEST PAGE ===
local MSBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0, 0, 0, 0), "Auto MS: ON", Color3.fromRGB(46, 160, 95))
local JFBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0.51, 0, 0, 0), "Auto JF: ON", Color3.fromRGB(46, 160, 95))
local MedBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0, 0, 0, 34), "Meditate: OFF", Color3.fromRGB(42, 46, 58))
local WeightBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 28), UDim2.new(0.51, 0, 0, 34), "Best Weight: ON", Color3.fromRGB(56, 120, 220))

local HitNPCBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 26), UDim2.new(0, 0, 0, 68), "Auto Hit: OFF", Color3.fromRGB(42, 46, 58))
local TPNPCBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 26), UDim2.new(0.51, 0, 0, 68), "TP: OFF", Color3.fromRGB(42, 46, 58))

-- NPC Range Slider (15 - 600 studs)
local SliderWrap = Instance.new("Frame")
SliderWrap.Size = UDim2.new(1, 0, 0, 26)
SliderWrap.Position = UDim2.new(0, 0, 0, 98)
SliderWrap.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
SliderWrap.BorderSizePixel = 0
SliderWrap.Parent = TrainPage
addCorner(SliderWrap, 6)
addStroke(SliderWrap, Color3.fromRGB(38, 41, 52), 1)

local SliderLbl = Instance.new("TextButton")
SliderLbl.Size = UDim2.new(0, 96, 1, 0)
SliderLbl.Position = UDim2.new(0, 8, 0, 0)
SliderLbl.BackgroundTransparency = 1
SliderLbl.Text = "Range: 80"
SliderLbl.TextXAlignment = Enum.TextXAlignment.Left
SliderLbl.TextColor3 = Color3.fromRGB(200, 206, 220)
SliderLbl.Font = Enum.Font.GothamSemibold
SliderLbl.TextSize = 11
SliderLbl.Parent = SliderWrap

local RangeInput = Instance.new("TextBox")
RangeInput.Size = UDim2.new(0, 88, 0, 20)
RangeInput.Position = UDim2.new(0, 6, 0.5, -10)
RangeInput.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
RangeInput.Text = "80"
RangeInput.PlaceholderText = "num / inf"
RangeInput.TextColor3 = Color3.new(1, 1, 1)
RangeInput.Font = Enum.Font.GothamSemibold
RangeInput.TextSize = 11
RangeInput.Visible = false
RangeInput.ClearTextOnFocus = true
RangeInput.Parent = SliderWrap
addCorner(RangeInput, 4)

local SliderTrack = Instance.new("Frame")
SliderTrack.Size = UDim2.new(1, -116, 0, 6)
SliderTrack.Position = UDim2.new(0, 104, 0.5, -3)
SliderTrack.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
SliderTrack.BorderSizePixel = 0
SliderTrack.Parent = SliderWrap
addCorner(SliderTrack, 3)

local SliderFill = Instance.new("Frame")
SliderFill.Size = UDim2.new((80 - 15) / (600 - 15), 0, 1, 0)
SliderFill.BackgroundColor3 = Color3.fromRGB(200, 75, 75)
SliderFill.BorderSizePixel = 0
SliderFill.Parent = SliderTrack
addCorner(SliderFill, 3)

local SliderKnob = Instance.new("TextButton")
SliderKnob.Size = UDim2.new(0, 14, 0, 14)
SliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
SliderKnob.Position = UDim2.new((80 - 15) / (600 - 15), 0, 0.5, 0)
SliderKnob.BackgroundColor3 = Color3.new(1, 1, 1)
SliderKnob.Text = ""
SliderKnob.Parent = SliderTrack
addCorner(SliderKnob, 7)

local MainQuestBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 26), UDim2.new(0, 0, 0, 130), "MainQuest: OFF", Color3.fromRGB(42, 46, 58))
local QuestClaimBtn = makeBtn(TrainPage, UDim2.new(0.49, 0, 0, 26), UDim2.new(0.51, 0, 0, 130), "Auto Claim: OFF", Color3.fromRGB(42, 46, 58))

local ZoneBTBtn = makeBtn(TrainPage, UDim2.new(0.32, 0, 0, 26), UDim2.new(0, 0, 0, 162), "Zone BT: OFF", Color3.fromRGB(42, 46, 58))
local ZoneFSBtn = makeBtn(TrainPage, UDim2.new(0.32, 0, 0, 26), UDim2.new(0.34, 0, 0, 162), "Zone FS: OFF", Color3.fromRGB(42, 46, 58))
local ZonePSBtn = makeBtn(TrainPage, UDim2.new(0.32, 0, 0, 26), UDim2.new(0.68, 0, 0, 162), "Zone PS: OFF", Color3.fromRGB(42, 46, 58))

local SmartBTBtn = makeBtn(TrainPage, UDim2.new(0.55, 0, 0, 26), UDim2.new(0, 0, 0, 194), "BT+Mob Farm: OFF", Color3.fromRGB(42, 46, 58))
local EscapePctBtn = makeBtn(TrainPage, UDim2.new(0.43, 0, 0, 26), UDim2.new(0.57, 0, 0, 194), "Esc: 15%", Color3.fromRGB(45, 48, 60))

local EscapeInput = Instance.new("TextBox")
EscapeInput.Size = UDim2.new(0.43, 0, 0, 26)
EscapeInput.Position = UDim2.new(0.57, 0, 0, 194)
EscapeInput.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
EscapeInput.Text = "15"
EscapeInput.PlaceholderText = "HP %"
EscapeInput.TextColor3 = Color3.new(1, 1, 1)
EscapeInput.Font = Enum.Font.GothamSemibold
EscapeInput.TextSize = 11
EscapeInput.Visible = false
EscapeInput.ClearTextOnFocus = true
EscapeInput.Parent = TrainPage
addCorner(EscapeInput, 8)

local SmartBTZoneBtn = makeBtn(TrainPage, UDim2.new(0.55, 0, 0, 24), UDim2.new(0, 0, 0, 224), "BT: 1B GreenFire", Color3.fromRGB(45, 48, 60))
local SmartMobBtn = makeBtn(TrainPage, UDim2.new(0.43, 0, 0, 24), UDim2.new(0.57, 0, 0, 224), "Mob: City Bully", Color3.fromRGB(45, 48, 60))

local TrainStatsBox = Instance.new("TextLabel")
TrainStatsBox.Size = UDim2.new(1, 0, 1, -256)
TrainStatsBox.Position = UDim2.new(0, 0, 0, 256)
TrainStatsBox.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
TrainStatsBox.Text = "MS: --  |  JF: --\nWeight: --  |  Next: ---\nZone: OFF | Quest: --"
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

local statKeys = {"MS", "JF", "BT", "FS", "PS", "TOK"}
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

local function isInsidePart(pos, part)
    local localPos = part.CFrame:PointToObjectSpace(pos)
    local half = part.Size / 2
    return math.abs(localPos.X) <= (half.X + 2)
        and math.abs(localPos.Y) <= (half.Y + 6)
        and math.abs(localPos.Z) <= (half.Z + 2)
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

local function equipToolByName(toolName, activate)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if not (char and hum and hum.Health > 0) then return false end

    local tool = char:FindFirstChild(toolName) or (bp and bp:FindFirstChild(toolName))
    if tool and tool:IsA("Tool") then
        if tool.Parent ~= char then
            hum:EquipTool(tool)
            task.wait(0.1)
        end
        if activate then
            pcall(function() tool:Activate() end)
        end
        return true
    end
    return false
end

local function applyMeditation(active)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hum and hum.Health > 0) then return end

    if active then
        equipToolByName("Meditate", false)
        RemoteEvent:FireServer({ "Meditation_Request", true })
    else
        RemoteEvent:FireServer({ "Meditation_Request", false })
        if char:FindFirstChild("Meditate") then
            hum:UnequipTools()
        end
    end
end

local lastTalkTick = 0
local function talkToSathopian()
    if tick() - lastTalkTick < 3 then return end
    lastTalkTick = tick()
    local map = workspace:FindFirstChild("Map")
    local qnpc = map and map:FindFirstChild("QuestNPC")
    local sath = qnpc and qnpc:FindFirstChild("Sathopian")
    local sathRoot = sath and (sath:FindFirstChild("HumanoidRootPart") or sath:FindFirstChildWhichIsA("BasePart"))
    if sathRoot then
        tpTo(sathRoot.CFrame * CFrame.new(0, 0, 4))
        task.wait(0.25)
    end
    RemoteEvent:FireServer({ "QuestTalkStart" })
    task.wait(0.25)
    RemoteEvent:FireServer({ "QuestTalkEnd", "Sath" })
    local msgFrame = pGui:FindFirstChild("ScreenGui") and pGui.ScreenGui:FindFirstChild("QuestMsgFrame")
    if msgFrame then
        msgFrame.Visible = false
    end
end

local function claimCompletedQuests(data)
    if not (data and data.QuestData) then return 0 end
    local infoTbl = ClientDataStorage.DailyandWeekliQuest_INFO
    if not infoTbl then return 0 end

    local claimed = 0
    for _, catTbl in pairs(infoTbl) do
        if type(catTbl) == "table" then
            if catTbl.DailyQuest and data.QuestData.DailyQuest then
                for key, info in pairs(catTbl.DailyQuest) do
                    local q = data.QuestData.DailyQuest[key]
                    if q and not q.Claim and (q.Progress or 0) >= (info.req or math.huge) then
                        RemoteEvent:FireServer({ "DLQ", key, "Claim" })
                        q.Claim = true
                        claimed += 1
                    end
                end
            end
            if catTbl.WeeklyQuest and data.QuestData.WeeklyQuest then
                for key, info in pairs(catTbl.WeeklyQuest) do
                    local q = data.QuestData.WeeklyQuest[key]
                    if q and not q.Claim and (q.Progress or 0) >= (info.req or math.huge) then
                        RemoteEvent:FireServer({ "WLQ", key, "Claim" })
                        q.Claim = true
                        claimed += 1
                    end
                end
            end
        end
    end

    -- Also auto-turn-in MainQuest if Done
    local mq = data.QuestData.MainQuest
    if mq and mq.Done then
        task.spawn(talkToSathopian)
    end
    return claimed
end

local function getMainQuestStatus(data)
    local mq = data and data.QuestData and data.QuestData.MainQuest
    if not mq then return nil, nil end
    if mq.Done then
        return mq.No, { done = true }
    end

    -- Read active requirements directly from visible MainQuestFrame entries
    local sg = pGui:FindFirstChild("ScreenGui")
    local mf = sg and sg:FindFirstChild("MainQuestFrame")
    if mf then
        local firstTask = nil
        for _, d in ipairs(mf:GetDescendants()) do
            if d:IsA("TextLabel") and d.Name == "QuestTxt" and d.Parent and d.Parent:IsA("GuiObject") and d.Parent.Visible then
                local pLbl = d.Parent:FindFirstChild("ProgTxt")
                if pLbl then
                    local qText = d.Text
                    local curStr, reqStr = pLbl.Text:match("^%s*([^/]+)%s*/%s*([^%s]+)%s*$")
                    local curVal = parseNum(curStr) or 0
                    local reqVal = parseNum(reqStr) or 0
                    if reqVal > 0 and curVal < reqVal then
                        local stat = nil
                        if qText:find("Body Toughness") then stat = "BodyToughness"
                        elseif qText:find("Fist Strength") then stat = "FistStrength"
                        elseif qText:find("Psychic Power") then stat = "PsychicPower"
                        elseif qText:find("Movement Speed") then stat = "MovementSpeed"
                        elseif qText:find("Jump Force") then stat = "JumpForce"
                        end
                        local taskInfo = { stat = stat, label = qText, cur = curVal, req = reqVal, prog = pLbl.Text }
                        if stat then
                            return mq.No, taskInfo
                        elseif not firstTask then
                            firstTask = taskInfo
                        end
                    end
                end
            end
        end
        if firstTask then
            return mq.No, firstTask
        end
    end

    return mq.No, nil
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

HitNPCBtn.MouseButton1Click:Connect(function()
    autoHitNPC = not autoHitNPC
    HitNPCBtn.Text = autoHitNPC and "Auto Hit: ON" or "Auto Hit: OFF"
    HitNPCBtn.BackgroundColor3 = autoHitNPC and Color3.fromRGB(200, 75, 75) or Color3.fromRGB(42, 46, 58)
end)

TPNPCBtn.MouseButton1Click:Connect(function()
    tpToNPC = not tpToNPC
    TPNPCBtn.Text = tpToNPC and "TP: ON" or "TP: OFF"
    TPNPCBtn.BackgroundColor3 = tpToNPC and Color3.fromRGB(200, 110, 45) or Color3.fromRGB(42, 46, 58)
end)

local draggingSlider = false
local function setRangeDisplay(val)
    npcMaxRange = val
    if val == math.huge then
        SliderFill.Size = UDim2.new(1, 0, 1, 0)
        SliderKnob.Position = UDim2.new(1, 0, 0.5, 0)
        SliderLbl.Text = "Range: Inf"
    else
        local rel = math.clamp((val - 15) / (600 - 15), 0, 1)
        SliderFill.Size = UDim2.new(rel, 0, 1, 0)
        SliderKnob.Position = UDim2.new(rel, 0, 0.5, 0)
        SliderLbl.Text = "Range: " .. tostring(val)
    end
end

local function updateSlider(inputX)
    local rel = math.clamp((inputX - SliderTrack.AbsolutePosition.X) / math.max(1, SliderTrack.AbsoluteSize.X), 0, 1)
    if rel >= 0.99 then
        setRangeDisplay(math.huge)
    else
        setRangeDisplay(math.floor(15 + rel * (600 - 15)))
    end
end

local lastRangeClick = 0
SliderLbl.MouseButton1Click:Connect(function()
    local now = tick()
    if now - lastRangeClick <= 0.45 then
        RangeInput.Text = npcMaxRange == math.huge and "inf" or tostring(npcMaxRange)
        RangeInput.Visible = true
        SliderLbl.Visible = false
        RangeInput:CaptureFocus()
    end
    lastRangeClick = now
end)

RangeInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        local txt = string.lower((RangeInput.Text or ""):gsub("%s+", ""))
        if txt == "inf" or txt == "infinite" or txt == "max" then
            setRangeDisplay(math.huge)
        else
            local num = tonumber(txt)
            if num and num > 0 then
                setRangeDisplay(math.floor(num))
            end
        end
    end
    RangeInput.Visible = false
    SliderLbl.Visible = true
end)

SliderKnob.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSlider = true
    end
end)

SliderTrack.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSlider = true
        updateSlider(inp.Position.X)
    end
end)

track(UserInputService.InputChanged:Connect(function(inp)
    if draggingSlider and inp.UserInputType == Enum.UserInputType.MouseMovement then
        updateSlider(inp.Position.X)
    end
end))

track(UserInputService.InputEnded:Connect(function(inp)
    if draggingSlider and inp.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSlider = false
    end
end))

local zonePlatform = nil
local function clearZonePlatform()
    if zonePlatform and zonePlatform.Parent then
        zonePlatform:Destroy()
    end
    zonePlatform = nil
end

local function ensureAirPlatform(part)
    if not part then return end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local excl = { LocalPlayer.Character }
    if zonePlatform then table.insert(excl, zonePlatform) end
    params.FilterDescendantsInstances = excl
    local hit = workspace:Raycast(part.Position, Vector3.new(0, -12, 0), params)
    if hit then
        clearZonePlatform()
    else
        if not (zonePlatform and zonePlatform.Parent) then
            zonePlatform = Instance.new("Part")
            zonePlatform.Name = "SPTSZonePlatform"
            zonePlatform.Anchored = true
            zonePlatform.CanCollide = true
            zonePlatform.Transparency = 1
            zonePlatform.Size = Vector3.new(14, 1, 14)
            zonePlatform.Parent = workspace
        end
        zonePlatform.Position = part.Position - Vector3.new(0, 3.5, 0)
    end
end

local function stopActiveZoneTools(prevZone)
    zoneGeneration += 1
    clearZonePlatform()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hum) then return end
    if prevZone == "PS" and not autoMed then
        task.spawn(applyMeditation, false)
    elseif prevZone == "FS" and char:FindFirstChild("Fist Training") then
        hum:UnequipTools()
    elseif prevZone == "BT" and char:FindFirstChild("Push Up") then
        hum:UnequipTools()
    end
end

MainQuestBtn.Activated:Connect(function()
    autoMainQuest = not autoMainQuest
    MainQuestBtn.Text = autoMainQuest and "MainQuest: ON" or "MainQuest: OFF"
    MainQuestBtn.BackgroundColor3 = autoMainQuest and Color3.fromRGB(46, 160, 95) or Color3.fromRGB(42, 46, 58)
    if not autoMainQuest then
        stopActiveZoneTools("PS")
        stopActiveZoneTools("FS")
    end
end)

QuestClaimBtn.Activated:Connect(function()
    autoQuestClaim = not autoQuestClaim
    QuestClaimBtn.Text = autoQuestClaim and "Auto Claim: ON" or "Auto Claim: OFF"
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

ZoneBTBtn.Activated:Connect(function()
    local prev = activeZoneStat
    if activeZoneStat == "BT" then
        activeZoneStat = nil
    else
        activeZoneStat = "BT"
    end
    refreshZoneButtons()
    zoneGeneration += 1
    if prev and prev ~= activeZoneStat then stopActiveZoneTools(prev) end
    if not activeZoneStat then clearZonePlatform() end
end)

ZoneFSBtn.Activated:Connect(function()
    local prev = activeZoneStat
    if activeZoneStat == "FS" then
        activeZoneStat = nil
    else
        activeZoneStat = "FS"
    end
    refreshZoneButtons()
    zoneGeneration += 1
    if prev and prev ~= activeZoneStat then stopActiveZoneTools(prev) end
    if not activeZoneStat then clearZonePlatform() end
end)

ZonePSBtn.Activated:Connect(function()
    local prev = activeZoneStat
    if activeZoneStat == "PS" then
        activeZoneStat = nil
    else
        activeZoneStat = "PS"
    end
    refreshZoneButtons()
    zoneGeneration += 1
    if prev and prev ~= activeZoneStat then stopActiveZoneTools(prev) end
    if not activeZoneStat then clearZonePlatform() end
end)

SmartBTBtn.Activated:Connect(function()
    smartBTFarm = not smartBTFarm
    smartFarmState = "BT"
    SmartBTBtn.Text = smartBTFarm and "BT+Mob Farm: ON" or "BT+Mob Farm: OFF"
    SmartBTBtn.BackgroundColor3 = smartBTFarm and Color3.fromRGB(200, 110, 45) or Color3.fromRGB(42, 46, 58)
end)

SmartBTZoneBtn.Activated:Connect(function()
    smartBTZoneIdx = (smartBTZoneIdx % #smartBTZones) + 1
    SmartBTZoneBtn.Text = "BT: " .. smartBTZones[smartBTZoneIdx].label
end)

SmartMobBtn.Activated:Connect(function()
    smartFarmMobIdx = (smartFarmMobIdx % #smartFarmMobs) + 1
    SmartMobBtn.Text = "Mob: " .. smartFarmMobs[smartFarmMobIdx].label
end)

local lastEscClick = 0
EscapePctBtn.Activated:Connect(function()
    local now = tick()
    if now - lastEscClick <= 0.45 then
        EscapeInput.Text = tostring(smartEscapePct)
        EscapeInput.Visible = true
        EscapePctBtn.Visible = false
        EscapeInput:CaptureFocus()
    else
        local curIdx = 1
        for i, v in ipairs(smartEscapePresets) do
            if v == smartEscapePct then curIdx = i break end
        end
        smartEscapePct = smartEscapePresets[(curIdx % #smartEscapePresets) + 1]
        EscapePctBtn.Text = "Esc: " .. tostring(smartEscapePct) .. "%"
    end
    lastEscClick = now
end)

EscapeInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        local num = tonumber((EscapeInput.Text or ""):gsub("[^%d%.]", ""))
        if num then
            smartEscapePct = math.clamp(math.floor(num), 1, 95)
            EscapePctBtn.Text = "Esc: " .. tostring(smartEscapePct) .. "%"
        end
    end
    EscapeInput.Visible = false
    EscapePctBtn.Visible = true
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
    -- Wait for LocalScript _G.Flying + Meditate tool to initialize
    local bp = LocalPlayer:WaitForChild("Backpack", 5)
    if bp then bp:WaitForChild("Meditate", 5) end
    task.wait(1.2)
    if autoRespawn and tpBackOnRespawn and lastDeathCFrame and not autoTP and not activeZoneStat and not autoMainQuest then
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
local mqTrainMS, mqTrainJF = false, false
task.spawn(function()
    while ScreenGui.Parent do
        if autoMS or mqTrainMS then
            RemoteEvent:FireServer({ "Add_MS_Request" })
        end
        if autoJF or mqTrainJF then
            RemoteEvent:FireServer({ "Add_JF_Request" })
        end
        task.wait(TRAIN_DELAY)
    end
end)

-- Auto Hit NPCs + Early-Game Safe Bully Killer
local mqKillBully = false
local function getNearestMonster(maxRange, preferType)
    local monsters = workspace:FindFirstChild("Monsters")
    local char = LocalPlayer.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    if not (monsters and myRoot) then return nil, nil end

    local bestRoot, bestDist, bestHP = nil, maxRange or math.huge, math.huge
    for _, m in ipairs(monsters:GetChildren()) do
        if not preferType or m.Name == preferType then
            local hum = m:FindFirstChildOfClass("Humanoid")
            local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
            if hum and hum.Health > 0 and root then
                local d = (root.Position - myRoot.Position).Magnitude
                if d <= (maxRange or math.huge) then
                    -- Prefer lowest HP (to finish weakened enemies fast), tie-break by distance
                    if hum.Health < bestHP - 1 or (math.abs(hum.Health - bestHP) <= 1 and d < bestDist) then
                        bestHP = hum.Health
                        bestDist = d
                        bestRoot = root
                    end
                end
            end
        end
    end
    return bestRoot, bestDist
end

local mqHealingWait = false
task.spawn(function()
    local hand = "Right"
    while ScreenGui.Parent do
        if autoHitNPC or mqKillBully or (smartBTFarm and smartFarmState == "BULLY") then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local myRoot = char and char:FindFirstChild("HumanoidRootPart")

            if mqKillBully and hum and hum.MaxHealth > 0 and hum.Health > 0 then
                local hpPct = hum.Health / hum.MaxHealth
                if hpPct <= 0.25 then
                    mqHealingWait = true
                elseif hpPct >= 0.85 then
                    mqHealingWait = false
                end
                if mqHealingWait and myRoot then
                    -- Retreat safely up in the air to regen before finishing the bully
                    if myRoot.Position.Y < 450 then
                        tpTo(CFrame.new(myRoot.Position.X, 460, myRoot.Position.Z))
                    end
                    myRoot.Anchored = true
                    task.wait(0.25)
                    continue
                elseif myRoot and myRoot.Anchored then
                    myRoot.Anchored = false
                end
            else
                mqHealingWait = false
                if myRoot and myRoot.Anchored then myRoot.Anchored = false end
            end

            local range = (mqKillBully or (smartBTFarm and smartFarmState == "BULLY")) and math.huge or npcMaxRange
            local preferType = mqKillBully and "1" or nil
            local targetRoot, dist = getNearestMonster(range, preferType)
            if targetRoot then
                if (tpToNPC or mqKillBully) and dist and dist > 6 then
                    -- Position behind & slightly above enemy so their melee swings miss more often
                    tpTo(CFrame.new((targetRoot.CFrame * CFrame.new(0, 5.5, 4.5)).Position, targetRoot.Position))
                end
                local pos = targetRoot.Position
                RemoteEvent:FireServer({ "Skill_SpherePunch", pos })
                hand = (hand == "Right") and "Left" or "Right"
                RemoteEvent:FireServer({ "Skill_BulletPunch", hand, pos })
                -- Also punch with Fist Training for early-game accounts without ranged skills
                if myRoot and (pos - myRoot.Position).Magnitude <= 16 then
                    equipToolByName("Fist Training", true)
                end
            end
            task.wait(SKILL_DELAY)
        else
            mqHealingWait = false
            task.wait(0.2)
        end
    end
end)

-- Fast Configurable BT + Mob Farm loop (checks HP every 0.15s)
local function getMobAreaCFrame(spawnKey)
    local ms = workspace:FindFirstChild("MonsterSpawns")
    local sFolder = ms and ms:FindFirstChild(spawnKey or "1")
    if sFolder then
        local sum, count = Vector3.zero, 0
        for _, c in ipairs(sFolder:GetChildren()) do
            if c:IsA("BasePart") then
                sum += c.Position
                count += 1
            end
        end
        if count > 0 then
            return CFrame.new((sum / count) + Vector3.new(0, 6, 0))
        end
    end
    return CFrame.new(550, 252, 600)
end

task.spawn(function()
    while ScreenGui.Parent do
        if smartBTFarm then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 and hum.MaxHealth > 0 then
                local hpPct = hum.Health / hum.MaxHealth
                local mobCfg = smartFarmMobs[smartFarmMobIdx]
                local btCfg = smartBTZones[smartBTZoneIdx]
                if smartFarmState == "BT" and hpPct <= (smartEscapePct / 100) then
                    smartFarmState = "BULLY"
                    tpTo(getMobAreaCFrame(mobCfg.spawnKey))
                elseif smartFarmState == "BULLY" and hpPct >= 0.99 then
                    smartFarmState = "BT"
                end

                if smartFarmState == "BT" then
                    local btPart = findZonePart("BodyToughness", btCfg.part)
                    if btPart and not isInsidePart(root.Position, btPart) then
                        tpTo(CFrame.new(btPart.Position + Vector3.new(0, 2, 0)))
                    end
                elseif smartFarmState == "BULLY" then
                    local mobCF = getMobAreaCFrame(mobCfg.spawnKey)
                    if (root.Position - mobCF.Position).Magnitude > 140 then
                        tpTo(mobCF)
                    end
                end
            end
            task.wait(0.15)
        else
            task.wait(0.3)
        end
    end
end)

-- Live Stats, Gain Rates, ETA, Auto Zone, Auto MainQuest + Auto Claim loop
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
            local tok = data.Token or 0

            recordStat("BT", bt)
            recordStat("FS", fs)
            recordStat("PS", ps)
            recordStat("MS", ms)
            recordStat("JF", jf)
            recordStat("TOK", tok)

            local btRate = getRate("BT")
            local fsRate = getRate("FS")
            local psRate = getRate("PS")
            local msRate = getRate("MS")
            local jfRate = getRate("JF")
            local tokRate = getRate("TOK")

            local targetTier, nextWeight = getTargetWeightTier(data)
            local nextWeightETA = "MAXED"
            if nextWeight then
                local msRem = math.max(0, nextWeight.req - ms)
                local jfRem = math.max(0, nextWeight.req - jf)
                local etaMS = msRem == 0 and 0 or (msRate > 0 and (msRem / msRate) or math.huge)
                local etaJF = jfRem == 0 and 0 or (jfRate > 0 and (jfRem / jfRate) or math.huge)
                nextWeightETA = fmtTime(math.max(etaMS, etaJF)) .. " (" .. nextWeight.name .. ")"
            end

            -- Auto MainQuest logic
            local mqNo, mqTask = getMainQuestStatus(data)
            local mqStatus = mqNo and ("MainQuest #" .. tostring(mqNo)) or "MainQuest: --"
            mqTrainMS, mqTrainJF = false, false
            mqKillBully = false
            local mqMed = false
            local desiredZone = activeZoneStat

            if autoMainQuest and mqTask then
                if mqTask.done then
                    mqStatus = "MainQuest #" .. tostring(mqNo) .. " -> Turning in!"
                    task.spawn(talkToSathopian)
                else
                    mqStatus = string.format("MQ #%d: %s (%s/%s)", mqNo, mqTask.stat or mqTask.label or "Task", fmtNum(mqTask.cur), fmtNum(mqTask.req))
                    if mqTask.stat == "MovementSpeed" then
                        mqTrainMS = true
                    elseif mqTask.stat == "JumpForce" then
                        mqTrainJF = true
                    elseif mqTask.stat == "BodyToughness" then
                        desiredZone = "BT"
                    elseif mqTask.stat == "FistStrength" then
                        desiredZone = "FS"
                    elseif mqTask.stat == "PsychicPower" then
                        desiredZone = "PS"
                        mqMed = true
                    elseif mqTask.label and mqTask.label:find("Defeat") then
                        mqKillBully = true
                    end
                end
            end

            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")

            -- Auto Zone logic (runs for manual Zone toggle OR Auto MainQuest, unless smartBTFarm owns BT)
            local zoneStatus = "Zone: OFF"
            if desiredZone and not (smartBTFarm and desiredZone == "BT") then
                local bestZ, nextZ = getBestZone(desiredZone, data)
                local myGen = zoneGeneration
                if bestZ and bestZ.part and bestZ.part.Parent then
                    if root and hum and hum.Health > 0 and not isInsidePart(root.Position, bestZ.part) then
                        if char:FindFirstChild("Meditate") then
                            hum:UnequipTools()
                            task.wait(0.05)
                        end
                        ensureAirPlatform(bestZ.part)
                        tpTo(CFrame.new(bestZ.part.Position + Vector3.new(0, 2, 0)))
                    end
                    -- Auto-equip matching training tool for the active zone
                    if char and hum and hum.Health > 0 then
                        if desiredZone == "FS" then
                            task.spawn(function()
                                if zoneGeneration == myGen then equipToolByName("Fist Training", true) end
                            end)
                        elseif desiredZone == "PS" and not char:FindFirstChild("Meditate") then
                            task.spawn(function()
                                if zoneGeneration == myGen then applyMeditation(true) end
                            end)
                        end
                    end
                    local statRate = desiredZone == "BT" and btRate or desiredZone == "FS" and fsRate or psRate
                    local curVal = desiredZone == "BT" and bt or desiredZone == "FS" and fs or ps
                    local nextTxt = "MAXED"
                    if nextZ then
                        local rem = math.max(0, nextZ.req - curVal)
                        local eta = rem == 0 and 0 or (statRate > 0 and (rem / statRate) or math.huge)
                        nextTxt = nextZ.req > 0 and string.format("%s (%s)", fmtNum(nextZ.req), fmtTime(eta)) or ("MQ #" .. tostring(nextZ.mqReq))
                    end
                    zoneStatus = string.format("Zone (%s): %s | Next: %s", desiredZone, bestZ.name, nextTxt)
                else
                    -- No zone unlocked yet: train anywhere using starter tools (Fist Training / Push Up / Meditate)
                    clearZonePlatform()
                    if char and hum and hum.Health > 0 then
                        if desiredZone == "FS" then
                            task.spawn(function()
                                if zoneGeneration == myGen then equipToolByName("Fist Training", true) end
                            end)
                        elseif desiredZone == "BT" then
                            task.spawn(function()
                                if zoneGeneration == myGen then equipToolByName("Push Up", true) end
                            end)
                        elseif desiredZone == "PS" and not char:FindFirstChild("Meditate") then
                            task.spawn(function()
                                if zoneGeneration == myGen then applyMeditation(true) end
                            end)
                        end
                    end
                    local nextTxt = nextZ and (nextZ.req > 0 and fmtNum(nextZ.req) or ("MQ #" .. tostring(nextZ.mqReq))) or "Unlocked"
                    zoneStatus = string.format("Zone (%s): Starter Tool | Next: %s", desiredZone, nextTxt)
                end
            elseif smartBTFarm then
                zoneStatus = "Zone: " .. smartBTZones[smartBTZoneIdx].label .. " (" .. smartFarmState .. ")"
            else
                clearZonePlatform()
            end

            if (autoMed or mqMed) and char and hum and hum.Health > 0 and not char:FindFirstChild("Meditate") then
                task.spawn(applyMeditation, true)
            end

            TrainStatsBox.Text = string.format(
                "MS: %s (+%s/s) | JF: %s (+%s/s)\nWeight: Tier %d/%d | Next: %s\n%s\n%s",
                fmtNum(ms), fmtNum(msRate),
                fmtNum(jf), fmtNum(jfRate),
                data.EquippedWeight or 0, targetTier,
                nextWeightETA,
                zoneStatus,
                mqStatus
            )

            -- Stats & ETA tab rows
            btRow.Text = string.format("BT: %s   (+%s/s)", fmtNum(bt), fmtNum(btRate))
            fsRow.Text = string.format("FS: %s   (+%s/s)", fmtNum(fs), fmtNum(fsRate))
            psRow.Text = string.format("PS: %s   (+%s/s)", fmtNum(ps), fmtNum(psRate))
            msRow.Text = string.format("MS: %s   (+%s/s)", fmtNum(ms), fmtNum(msRate))
            jfRow.Text = string.format("JF: %s   (+%s/s)", fmtNum(jf), fmtNum(jfRate))
            weightRow.Text = string.format("Weight: T%d/%d  |  Tokens: %s (+%s/s)", data.EquippedWeight or 0, targetTier, fmtNum(tok), fmtNum(tokRate))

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
                TOK = { val = tok, rate = tokRate },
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
            if autoBestWeight and ticks % 2 == 1 then
                equipBestWeight()
            end
            if autoQuestClaim and ticks % 3 == 0 then
                claimCompletedQuests(data)
            end
        end
        task.wait(1)
    end
end)
