local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local RemoteEvent = ReplicatedStorage:WaitForChild("RemoteEvent")
local ClientDataStorage = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ClientDataStorage_Module"))

-- === STATE ===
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
local smartBTZoneIdx = 6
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

-- === THEME (OLED Black + Gemini Dark) ===
local THEME = {
    WindowBg          = Color3.fromRGB(7, 7, 9),
    SidebarBg         = Color3.fromRGB(4, 4, 6),
    HeaderBg          = Color3.fromRGB(10, 10, 13),
    CardBg            = Color3.fromRGB(15, 15, 19),
    CardHover         = Color3.fromRGB(22, 23, 29),
    SurfaceActive     = Color3.fromRGB(20, 24, 34),
    InputBg           = Color3.fromRGB(8, 8, 11),
    Border            = Color3.new(1, 1, 1),
    BorderAlpha       = 0.87,
    BorderSoft        = Color3.new(1, 1, 1),
    BorderSoftAlpha   = 0.93,
    ScrollBar         = Color3.fromRGB(52, 55, 68),
    Accent            = Color3.fromRGB(106, 154, 255),
    AccentBright      = Color3.fromRGB(138, 180, 248),
    AccentViolet      = Color3.fromRGB(168, 118, 255),
    AccentDeep        = Color3.fromRGB(18, 25, 42),
    AccentBorder      = Color3.fromRGB(38, 56, 92),
    Success           = Color3.fromRGB(52, 168, 114),
    SuccessTintBg     = Color3.fromRGB(14, 28, 22),
    SuccessTintBorder = Color3.fromRGB(32, 68, 50),
    SuccessText       = Color3.fromRGB(116, 224, 166),
    Warning           = Color3.fromRGB(178, 96, 34),
    WarningBorder     = Color3.fromRGB(224, 130, 56),
    Danger            = Color3.fromRGB(218, 76, 86),
    DangerTintBg      = Color3.fromRGB(26, 15, 18),
    DangerTintBorder  = Color3.fromRGB(62, 32, 38),
    DangerText        = Color3.fromRGB(238, 124, 130),
    Purple            = Color3.fromRGB(126, 68, 204),
    PurpleBorder      = Color3.fromRGB(172, 122, 248),
    AccentZone        = Color3.fromRGB(54, 108, 218),
    AccentZoneBorder  = Color3.fromRGB(108, 158, 255),
    TextPrimary       = Color3.fromRGB(236, 239, 245),
    TextSecondary     = Color3.fromRGB(150, 156, 170),
    TextMuted         = Color3.fromRGB(96, 102, 116),
    TrackOff          = Color3.fromRGB(34, 36, 44),
    KnobOff           = Color3.fromRGB(176, 182, 196),
    KnobOn            = Color3.fromRGB(255, 255, 255),
}

local function addGeminiGradient(inst, rotation)
    local g = Instance.new("UIGradient")
    g.Rotation = rotation or 0
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, THEME.Accent),
        ColorSequenceKeypoint.new(1, THEME.AccentViolet),
    })
    g.Parent = inst
    return g
end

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

-- === ZONE DATA ===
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

-- === ROLLING 30S STAT TRACKER ===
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

-- === UI CLEANUP & SETUP ===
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
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = pGui

local function tween(obj, props, dur)
    TweenService:Create(obj, TweenInfo.new(dur or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function addCorner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = inst
    return c
end

local function addStroke(inst, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    local col = color or THEME.Border
    s.Color = col
    s.Thickness = thickness or 1
    if transparency ~= nil then
        s.Transparency = transparency
    elseif col == THEME.Border then
        s.Transparency = THEME.BorderAlpha
    elseif col == THEME.BorderSoft then
        s.Transparency = THEME.BorderSoftAlpha
    else
        s.Transparency = 0
    end
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
    return s
end

local function addPad(inst, t, r, b, l)
    local p = Instance.new("UIPadding")
    p.PaddingTop = UDim.new(0, t or 8)
    p.PaddingRight = UDim.new(0, r or t or 8)
    p.PaddingBottom = UDim.new(0, b or t or 8)
    p.PaddingLeft = UDim.new(0, l or r or t or 8)
    p.Parent = inst
    return p
end

-- Root wrapper (snapped to exact integer screen coordinates to prevent 0.5px Windows viewport blur)
local WIN_W, WIN_H = 640, 480
local Root = Instance.new("Frame")
Root.Name = "MainRoot"
Root.AnchorPoint = Vector2.new(0, 0)
Root.Size = UDim2.fromOffset(WIN_W, WIN_H)
do
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
    Root.Position = UDim2.fromOffset(math.floor((vp.X - WIN_W) / 2), math.floor((vp.Y - WIN_H) / 2))
end
Root.BackgroundTransparency = 1
Root.Parent = ScreenGui

local function makeShadowLayer(pad, radius, trans)
    local sh = Instance.new("Frame")
    sh.Size = UDim2.new(1, pad * 2, 1, pad * 2)
    sh.Position = UDim2.fromOffset(-pad, -pad)
    sh.BackgroundColor3 = Color3.new(0, 0, 0)
    sh.BackgroundTransparency = trans
    sh.BorderSizePixel = 0
    sh.ZIndex = 1
    sh.Parent = Root
    addCorner(sh, radius)
end
makeShadowLayer(4, 13, 0.72)
makeShadowLayer(10, 18, 0.88)

-- Main Window (Master-Detail Sidebar layout)
local Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.new(1, 0, 1, 0)
Window.BackgroundColor3 = THEME.WindowBg
Window.BackgroundTransparency = 0
Window.BorderSizePixel = 0
Window.ClipsDescendants = false
Window.ZIndex = 2
Window.Parent = Root
addCorner(Window, 10)
addStroke(Window, THEME.Border, 1, THEME.BorderAlpha)

local winGrad = Instance.new("UIGradient")
winGrad.Rotation = 135
winGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(11, 11, 14)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 5, 7)),
})
winGrad.Parent = Window

-- RightShift hides/shows cleanly while keeping everything running
track(UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        Root.Visible = not Root.Visible
    end
end))

-- Header Bar (1px inset + concentric corner + bottom mask, integer 48px height)
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, -2, 0, 48)
Header.Position = UDim2.new(0, 1, 0, 1)
Header.BackgroundColor3 = THEME.HeaderBg
Header.BackgroundTransparency = 0
Header.BorderSizePixel = 0
Header.Active = true
Header.Parent = Window
addCorner(Header, 9)

local HeaderMask = Instance.new("Frame")
HeaderMask.Size = UDim2.new(1, 0, 0, 10)
HeaderMask.Position = UDim2.new(0, 0, 1, -10)
HeaderMask.BackgroundColor3 = THEME.HeaderBg
HeaderMask.BorderSizePixel = 0
HeaderMask.ZIndex = 1
HeaderMask.Parent = Header

local HeaderLine = Instance.new("Frame")
HeaderLine.Size = UDim2.new(1, 0, 0, 1)
HeaderLine.Position = UDim2.new(0, 0, 1, -1)
HeaderLine.BackgroundColor3 = Color3.new(1, 1, 1)
HeaderLine.BackgroundTransparency = 0.92
HeaderLine.BorderSizePixel = 0
HeaderLine.ZIndex = 3
HeaderLine.Parent = Header

do
    local draggingWin, dragStart, startPos = false, nil, nil
    Header.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingWin = true
            dragStart = inp.Position
            startPos = Root.Position
        end
    end)
    track(UserInputService.InputChanged:Connect(function(inp)
        if draggingWin and inp.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = inp.Position - dragStart
            Root.Position = UDim2.fromOffset(
                startPos.X.Offset + math.floor(delta.X + 0.5),
                startPos.Y.Offset + math.floor(delta.Y + 0.5)
            )
        end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if draggingWin and inp.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingWin = false
        end
    end))
end

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(0, 140, 1, 0)
TitleLbl.Position = UDim2.new(0, 18, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "SPTS Utility"
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.TextColor3 = THEME.TextPrimary
TitleLbl.Font = Enum.Font.BuilderSansBold
TitleLbl.TextSize = 16
TitleLbl.ZIndex = 2
TitleLbl.Parent = Header

local VersionBadge = Instance.new("TextLabel")
VersionBadge.Size = UDim2.new(0, 44, 0, 22)
VersionBadge.Position = UDim2.new(0, 120, 0.5, -11)
VersionBadge.BackgroundColor3 = THEME.AccentDeep
VersionBadge.Text = "v3.0"
VersionBadge.TextColor3 = THEME.AccentBright
VersionBadge.Font = Enum.Font.BuilderSansBold
VersionBadge.TextSize = 11
VersionBadge.ZIndex = 2
VersionBadge.Parent = Header
addCorner(VersionBadge, 6)
addStroke(VersionBadge, THEME.AccentBorder, 1, 0)

local KeybindHint = Instance.new("TextLabel")
KeybindHint.Size = UDim2.new(0, 140, 1, 0)
KeybindHint.Position = UDim2.new(1, -186, 0, 0)
KeybindHint.BackgroundTransparency = 1
KeybindHint.Text = "RShift to toggle"
KeybindHint.TextXAlignment = Enum.TextXAlignment.Right
KeybindHint.TextColor3 = THEME.TextMuted
KeybindHint.Font = Enum.Font.BuilderSans
KeybindHint.TextSize = 12
KeybindHint.ZIndex = 2
KeybindHint.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -38, 0.5, -14)
CloseBtn.BackgroundColor3 = THEME.CardBg
CloseBtn.Text = "×"
CloseBtn.TextColor3 = THEME.DangerText
CloseBtn.Font = Enum.Font.BuilderSansBold
CloseBtn.TextSize = 16
CloseBtn.AutoButtonColor = false
CloseBtn.ZIndex = 2
CloseBtn.Parent = Header
addCorner(CloseBtn, 7)
addStroke(CloseBtn, THEME.Border, 1)

CloseBtn.MouseEnter:Connect(function() tween(CloseBtn, { BackgroundColor3 = Color3.fromRGB(172, 44, 54), TextColor3 = Color3.new(1, 1, 1) }) end)
CloseBtn.MouseLeave:Connect(function() tween(CloseBtn, { BackgroundColor3 = THEME.CardBg, TextColor3 = THEME.DangerText }) end)

-- Body: Left Sidebar + Right Content Area
local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, 0, 1, -49)
Body.Position = UDim2.new(0, 0, 0, 49)
Body.BackgroundTransparency = 1
Body.Parent = Window

local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 159, 1, -1)
Sidebar.Position = UDim2.new(0, 1, 0, 0)
Sidebar.BackgroundColor3 = THEME.SidebarBg
Sidebar.BackgroundTransparency = 0
Sidebar.BorderSizePixel = 0
Sidebar.Parent = Body
addCorner(Sidebar, 9)

local SideTopMask = Instance.new("Frame")
SideTopMask.Size = UDim2.new(1, 0, 0, 10)
SideTopMask.Position = UDim2.new(0, 0, 0, 0)
SideTopMask.BackgroundColor3 = THEME.SidebarBg
SideTopMask.BorderSizePixel = 0
SideTopMask.ZIndex = 1
SideTopMask.Parent = Sidebar

local SideBRMask = Instance.new("Frame")
SideBRMask.Size = UDim2.new(0, 10, 0, 10)
SideBRMask.Position = UDim2.new(1, -10, 1, -10)
SideBRMask.BackgroundColor3 = THEME.SidebarBg
SideBRMask.BorderSizePixel = 0
SideBRMask.ZIndex = 1
SideBRMask.Parent = Sidebar

local SideBorder = Instance.new("Frame")
SideBorder.Size = UDim2.new(0, 1, 1, 0)
SideBorder.Position = UDim2.new(1, -1, 0, 0)
SideBorder.BackgroundColor3 = Color3.new(1, 1, 1)
SideBorder.BackgroundTransparency = 0.92
SideBorder.BorderSizePixel = 0
SideBorder.ZIndex = 2
SideBorder.Parent = Sidebar

local SideList = Instance.new("Frame")
SideList.Size = UDim2.new(1, 0, 1, -50)
SideList.BackgroundTransparency = 1
SideList.ZIndex = 2
SideList.Parent = Sidebar
addPad(SideList, 12, 10, 10, 10)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 6)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = SideList

local SideFooter = Instance.new("TextLabel")
SideFooter.Size = UDim2.new(1, -20, 0, 30)
SideFooter.Position = UDim2.new(0, 10, 1, -40)
SideFooter.BackgroundColor3 = THEME.CardBg
SideFooter.Text = "MQ #-- | Idle"
SideFooter.TextColor3 = THEME.TextSecondary
SideFooter.Font = Enum.Font.BuilderSansMedium
SideFooter.TextSize = 11
SideFooter.TextTruncate = Enum.TextTruncate.AtEnd
SideFooter.ZIndex = 2
SideFooter.Parent = Sidebar
addCorner(SideFooter, 6)
addStroke(SideFooter, THEME.BorderSoft, 1)

local ContentArea = Instance.new("Frame")
ContentArea.Size = UDim2.new(1, -161, 1, -1)
ContentArea.Position = UDim2.new(0, 160, 0, 0)
ContentArea.BackgroundTransparency = 1
ContentArea.Parent = Body

-- === COMPONENT FACTORY ===
local tabs = {}
local activeTab = nil

local function selectTab(tabObj)
    activeTab = tabObj
    for _, t in ipairs(tabs) do
        local isSel = (t == tabObj)
        t.page.Visible = isSel
        tween(t.btn, {
            BackgroundColor3 = isSel and THEME.SurfaceActive or THEME.SidebarBg,
            BackgroundTransparency = isSel and 0 or 1,
        }, 0.14)
        tween(t.label, { TextColor3 = isSel and THEME.TextPrimary or THEME.TextSecondary }, 0.14)
        tween(t.indicator, { BackgroundTransparency = isSel and 0 or 1 }, 0.14)
    end
end

local function createTab(name, order)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 36)
    btn.BackgroundColor3 = THEME.SidebarBg
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = order
    btn.Parent = SideList
    addCorner(btn, 8)

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 3, 0, 20)
    indicator.Position = UDim2.new(0, 4, 0.5, -10)
    indicator.BackgroundColor3 = Color3.new(1, 1, 1)
    indicator.BackgroundTransparency = 1
    indicator.BorderSizePixel = 0
    indicator.Parent = btn
    addCorner(indicator, 2)
    addGeminiGradient(indicator, 90)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -18, 1, 0)
    lbl.Position = UDim2.new(0, 14, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = THEME.TextSecondary
    lbl.Font = Enum.Font.BuilderSansMedium
    lbl.TextSize = 13
    lbl.Parent = btn

    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = THEME.ScrollBar
    page.Visible = false
    page.Parent = ContentArea
    addPad(page, 14, 14, 16, 15)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page

    local tabObj = { btn = btn, label = lbl, indicator = indicator, page = page }
    table.insert(tabs, tabObj)

    btn.Activated:Connect(function() selectTab(tabObj) end)
    btn.MouseEnter:Connect(function()
        if activeTab ~= tabObj then
            tween(btn, { BackgroundColor3 = THEME.CardBg, BackgroundTransparency = 0 })
        end
    end)
    btn.MouseLeave:Connect(function()
        if activeTab ~= tabObj then
            tween(btn, { BackgroundTransparency = 1 })
        end
    end)

    return page
end

local function addSectionHeader(parent, title, order)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 20)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(title)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = THEME.TextMuted
    lbl.Font = Enum.Font.BuilderSansBold
    lbl.TextSize = 11
    lbl.LayoutOrder = order
    lbl.Parent = parent
    return lbl
end

local function createCard(parent, height, order)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, height)
    card.BackgroundColor3 = THEME.CardBg
    card.BorderSizePixel = 0
    card.LayoutOrder = order
    card.Parent = parent
    addCorner(card, 9)
    addStroke(card, THEME.BorderSoft, 1)
    return card
end

local function createToggle(parent, title, desc, defaultVal, order, onChanged)
    local card = Instance.new("TextButton")
    card.Size = UDim2.new(1, 0, 0, desc and 54 or 42)
    card.BackgroundColor3 = THEME.CardBg
    card.Text = ""
    card.AutoButtonColor = false
    card.LayoutOrder = order
    card.Parent = parent
    addCorner(card, 9)
    addStroke(card, THEME.BorderSoft, 1)

    local tLbl = Instance.new("TextLabel")
    tLbl.Size = UDim2.new(1, -68, 0, 20)
    tLbl.Position = UDim2.new(0, 14, 0, desc and 8 or 11)
    tLbl.BackgroundTransparency = 1
    tLbl.Text = title
    tLbl.TextXAlignment = Enum.TextXAlignment.Left
    tLbl.TextColor3 = THEME.TextPrimary
    tLbl.Font = Enum.Font.BuilderSansMedium
    tLbl.TextSize = 13
    tLbl.Parent = card

    if desc then
        local dLbl = Instance.new("TextLabel")
        dLbl.Size = UDim2.new(1, -68, 0, 16)
        dLbl.Position = UDim2.new(0, 14, 0, 28)
        dLbl.BackgroundTransparency = 1
        dLbl.Text = desc
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.TextColor3 = THEME.TextSecondary
        dLbl.Font = Enum.Font.BuilderSans
        dLbl.TextSize = 12
        dLbl.Parent = card
    end

    local trackBg = Instance.new("Frame")
    trackBg.Size = UDim2.new(0, 40, 0, 22)
    trackBg.Position = UDim2.new(1, -54, 0.5, -11)
    trackBg.BackgroundColor3 = defaultVal and THEME.Accent or THEME.TrackOff
    trackBg.BorderSizePixel = 0
    trackBg.Parent = card
    addCorner(trackBg, 11)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = defaultVal and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
    knob.BackgroundColor3 = defaultVal and THEME.KnobOn or THEME.KnobOff
    knob.BorderSizePixel = 0
    knob.Parent = trackBg
    addCorner(knob, 8)

    local state = defaultVal
    local function setVisual(val)
        state = val
        tween(trackBg, { BackgroundColor3 = val and THEME.Accent or THEME.TrackOff }, 0.15)
        tween(knob, {
            Position = val and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
            BackgroundColor3 = val and THEME.KnobOn or THEME.KnobOff,
        }, 0.15)
    end

    card.MouseEnter:Connect(function() tween(card, { BackgroundColor3 = THEME.CardHover }, 0.12) end)
    card.MouseLeave:Connect(function() tween(card, { BackgroundColor3 = THEME.CardBg }, 0.12) end)
    card.Activated:Connect(function()
        setVisual(not state)
        onChanged(state)
    end)

    return { set = setVisual, card = card }
end

local function createActionBtn(parent, size, pos, text, color, callback)
    local b = Instance.new("TextButton")
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = color or THEME.CardHover
    b.Text = text
    b.TextColor3 = THEME.TextPrimary
    b.Font = Enum.Font.BuilderSansMedium
    b.TextSize = 12
    b.AutoButtonColor = false
    b.Parent = parent
    addCorner(b, 8)
    addStroke(b, THEME.Border, 1)

    b:SetAttribute("BaseColor", b.BackgroundColor3)
    b.MouseEnter:Connect(function()
        local base = b:GetAttribute("BaseColor") or THEME.CardHover
        tween(b, { BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.08) }, 0.1)
    end)
    b.MouseLeave:Connect(function()
        local base = b:GetAttribute("BaseColor") or THEME.CardHover
        tween(b, { BackgroundColor3 = base }, 0.1)
    end)
    if callback then
        b.Activated:Connect(callback)
    end
    return b
end

-- === FORWARD DECLARATIONS FOR UI CALLBACKS ===
local equipBestWeight, applyMeditation, stopActiveZoneTools

-- === BUILD 5 TABS ===
local pageWaypoints = createTab("Waypoints", 1)
local pageTraining  = createTab("Training", 2)
local pageZones     = createTab("Zones & Farm", 3)
local pageCombat    = createTab("Combat", 4)
local pageStats     = createTab("Stats & ETA", 5)

selectTab(tabs[1])

-- === TAB 1: WAYPOINTS ===
addSectionHeader(pageWaypoints, "Waypoint Controls", 1)

local wpActionRow = Instance.new("Frame")
wpActionRow.Size = UDim2.new(1, 0, 0, 34)
wpActionRow.BackgroundTransparency = 1
wpActionRow.LayoutOrder = 2
wpActionRow.Parent = pageWaypoints

local wpListFrame = createCard(pageWaypoints, 168, 3)
wpListFrame.ClipsDescendants = true
local wpScroll = Instance.new("ScrollingFrame")
wpScroll.Size = UDim2.new(1, 0, 1, 0)
wpScroll.BackgroundTransparency = 1
wpScroll.BorderSizePixel = 0
wpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
wpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
wpScroll.ScrollBarThickness = 4
wpScroll.ScrollBarImageColor3 = THEME.ScrollBar
wpScroll.Parent = wpListFrame
addPad(wpScroll, 6, 6, 6, 6)

local wpScrollLayout = Instance.new("UIListLayout")
wpScrollLayout.Padding = UDim.new(0, 5)
wpScrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
wpScrollLayout.Parent = wpScroll

addSectionHeader(pageWaypoints, "Movement & Survival", 4)
createToggle(pageWaypoints, "Auto Cycle Waypoints", "Automatically teleport through saved points", autoTP, 5, function(v) autoTP = v end)
createToggle(pageWaypoints, "Auto Fly on Teleport", "Engage built-in flight when teleporting", autoFly, 6, function(v) autoFly = v end)
createToggle(pageWaypoints, "Auto Respawn", "Press Play automatically on IntroGui after death", autoRespawn, 7, function(v) autoRespawn = v end)
createToggle(pageWaypoints, "Teleport Back on Death", "Return to death spot after respawning", tpBackOnRespawn, 8, function(v) tpBackOnRespawn = v end)
createToggle(pageWaypoints, "Anti-Idle Protection", "Prevent 20-minute Roblox AFK kick", antiIdle, 9, function(v) antiIdle = v end)

-- === TAB 2: TRAINING ===
addSectionHeader(pageTraining, "Stat Automation", 1)
createToggle(pageTraining, "Auto Movement Speed", "Fires Add_MS_Request continuously", autoMS, 2, function(v) autoMS = v end)
createToggle(pageTraining, "Auto Jump Force", "Fires Add_JF_Request continuously", autoJF, 3, function(v) autoJF = v end)
local medToggle = createToggle(pageTraining, "Auto Meditate (Psychic)", "Equips Meditate and syncs Meditation_Request", autoMed, 4, function(v)
    autoMed = v
    task.spawn(applyMeditation, v)
end)
createToggle(pageTraining, "Auto Best Weight", "Equips heaviest weight matching your MS & JF", autoBestWeight, 5, function(v)
    autoBestWeight = v
    if v then task.spawn(equipBestWeight) end
end)

addSectionHeader(pageTraining, "Live Training Summary", 6)
local trainSummaryCard = createCard(pageTraining, 86, 7)
addPad(trainSummaryCard, 12, 14, 12, 14)
local TrainStatsBox = Instance.new("TextLabel")
TrainStatsBox.Size = UDim2.new(1, 0, 1, 0)
TrainStatsBox.BackgroundTransparency = 1
TrainStatsBox.Text = "MS: -- (+--/s)  |  JF: -- (+--/s)\nWeight: Tier --/--  |  Next: ---"
TrainStatsBox.TextXAlignment = Enum.TextXAlignment.Left
TrainStatsBox.TextYAlignment = Enum.TextYAlignment.Top
TrainStatsBox.TextColor3 = THEME.TextSecondary
TrainStatsBox.Font = Enum.Font.BuilderSansMedium
TrainStatsBox.TextSize = 12
TrainStatsBox.Parent = trainSummaryCard

-- === TAB 3: ZONES & FARM ===
addSectionHeader(pageZones, "Quests", 1)
createToggle(pageZones, "Auto Main Quest", "Auto trains required stats, kills Bullies & turns in", autoMainQuest, 2, function(v)
    autoMainQuest = v
    if not v then
        stopActiveZoneTools("PS")
        stopActiveZoneTools("FS")
        stopActiveZoneTools("BT")
    end
end)
createToggle(pageZones, "Auto Claim Quests", "Claims finished Daily, Weekly & Main quests", autoQuestClaim, 3, function(v) autoQuestClaim = v end)

addSectionHeader(pageZones, "Training Zone Lock", 4)
local zoneBarCard = createCard(pageZones, 46, 5)
addPad(zoneBarCard, 7, 12, 7, 12)
local zoneBtnRow = Instance.new("Frame")
zoneBtnRow.Size = UDim2.new(1, 0, 1, 0)
zoneBtnRow.BackgroundTransparency = 1
zoneBtnRow.Parent = zoneBarCard

local ZoneBTBtn = createActionBtn(zoneBtnRow, UDim2.new(0, 138, 1, 0), UDim2.new(0, 0, 0, 0), "Zone BT: OFF", THEME.CardHover)
local ZoneFSBtn = createActionBtn(zoneBtnRow, UDim2.new(0, 138, 1, 0), UDim2.new(0, 144, 0, 0), "Zone FS: OFF", THEME.CardHover)
local ZonePSBtn = createActionBtn(zoneBtnRow, UDim2.new(0, 138, 1, 0), UDim2.new(0, 288, 0, 0), "Zone PS: OFF", THEME.CardHover)

addSectionHeader(pageZones, "BT + Mob Safe Farm", 6)
createToggle(pageZones, "BT + Mob Farm", "Trains BT until Escape HP%, then farms mobs to 100%", smartBTFarm, 7, function(v)
    smartBTFarm = v
    smartFarmState = "BT"
end)

local farmConfigCard = createCard(pageZones, 84, 8)
addPad(farmConfigCard, 10, 10, 10, 10)

local SmartBTZoneBtn = createActionBtn(farmConfigCard, UDim2.new(0, 260, 0, 30), UDim2.new(0, 0, 0, 0), "BT: 1B GreenFire", THEME.CardHover)
local EscapePctBtn = createActionBtn(farmConfigCard, UDim2.new(1, -268, 0, 30), UDim2.new(0, 268, 0, 0), "Esc: 15% (dbl-click)", THEME.CardHover)
local EscapeInput = Instance.new("TextBox")
EscapeInput.Size = UDim2.new(1, -268, 0, 30)
EscapeInput.Position = UDim2.new(0, 268, 0, 0)
EscapeInput.BackgroundColor3 = THEME.InputBg
EscapeInput.Text = "15"
EscapeInput.PlaceholderText = "HP %"
EscapeInput.TextColor3 = THEME.TextPrimary
EscapeInput.Font = Enum.Font.BuilderSansMedium
EscapeInput.TextSize = 12
EscapeInput.Visible = false
EscapeInput.ClearTextOnFocus = true
EscapeInput.Parent = farmConfigCard
addCorner(EscapeInput, 8)
addStroke(EscapeInput, THEME.Accent, 1, 0)

local SmartMobBtn = createActionBtn(farmConfigCard, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0, 34), "Target Mob: City Bully", THEME.CardHover)

local zoneStatusCard = createCard(pageZones, 72, 9)
addPad(zoneStatusCard, 10, 14, 10, 14)
local ZoneStatusLbl = Instance.new("TextLabel")
ZoneStatusLbl.Size = UDim2.new(1, 0, 1, 0)
ZoneStatusLbl.BackgroundTransparency = 1
ZoneStatusLbl.Text = "Zone: OFF\nMainQuest: --"
ZoneStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
ZoneStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
ZoneStatusLbl.TextWrapped = true
ZoneStatusLbl.TextColor3 = THEME.TextSecondary
ZoneStatusLbl.Font = Enum.Font.BuilderSansMedium
ZoneStatusLbl.TextSize = 12
ZoneStatusLbl.Parent = zoneStatusCard

-- === TAB 4: COMBAT ===
addSectionHeader(pageCombat, "Auto Target & Attack", 1)
createToggle(pageCombat, "Auto Hit NPCs", "Fires skills (and Fist Training in melee) at nearest low-HP mob", autoHitNPC, 2, function(v) autoHitNPC = v end)
createToggle(pageCombat, "TP Behind NPC", "Teleports behind & slightly above target while attacking", tpToNPC, 3, function(v) tpToNPC = v end)

addSectionHeader(pageCombat, "Targeting Range", 4)
local sliderCard = createCard(pageCombat, 68, 5)
addPad(sliderCard, 10, 14, 10, 14)

local SliderLbl = Instance.new("TextButton")
SliderLbl.Size = UDim2.new(1, 0, 0, 22)
SliderLbl.BackgroundTransparency = 1
SliderLbl.Text = "Range: 80 studs  (double-click to edit)"
SliderLbl.TextXAlignment = Enum.TextXAlignment.Left
SliderLbl.TextColor3 = THEME.TextPrimary
SliderLbl.Font = Enum.Font.BuilderSansMedium
SliderLbl.TextSize = 12
SliderLbl.Parent = sliderCard

local RangeInput = Instance.new("TextBox")
RangeInput.Size = UDim2.new(0, 140, 0, 24)
RangeInput.Position = UDim2.new(0, 0, 0, 0)
RangeInput.BackgroundColor3 = THEME.InputBg
RangeInput.Text = "80"
RangeInput.PlaceholderText = "studs or inf"
RangeInput.TextColor3 = THEME.TextPrimary
RangeInput.Font = Enum.Font.BuilderSansMedium
RangeInput.TextSize = 12
RangeInput.Visible = false
RangeInput.ClearTextOnFocus = true
RangeInput.Parent = sliderCard
addCorner(RangeInput, 6)
addStroke(RangeInput, THEME.Accent, 1, 0)

local SliderTrack = Instance.new("Frame")
SliderTrack.Size = UDim2.new(1, 0, 0, 8)
SliderTrack.Position = UDim2.new(0, 0, 0, 34)
SliderTrack.BackgroundColor3 = THEME.TrackOff
SliderTrack.BorderSizePixel = 0
SliderTrack.Parent = sliderCard
addCorner(SliderTrack, 4)

local SliderFill = Instance.new("Frame")
SliderFill.Size = UDim2.new((80 - 15) / (600 - 15), 0, 1, 0)
SliderFill.BackgroundColor3 = Color3.new(1, 1, 1)
SliderFill.BorderSizePixel = 0
SliderFill.Parent = SliderTrack
addCorner(SliderFill, 4)
addGeminiGradient(SliderFill, 0)

local SliderKnob = Instance.new("TextButton")
SliderKnob.Size = UDim2.new(0, 16, 0, 16)
SliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
SliderKnob.Position = UDim2.new((80 - 15) / (600 - 15), 0, 0.5, 0)
SliderKnob.BackgroundColor3 = Color3.new(1, 1, 1)
SliderKnob.Text = ""
SliderKnob.AutoButtonColor = false
SliderKnob.Parent = SliderTrack
addCorner(SliderKnob, 8)
addStroke(SliderKnob, THEME.Accent, 1, 0)

-- === TAB 5: STATS & ETA ===
addSectionHeader(pageStats, "Live Stats & Gain Rates", 1)
local statsCard = createCard(pageStats, 214, 2)
addPad(statsCard, 12, 14, 12, 14)

local function makeStatRow(y, col)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, 20)
    l.Position = UDim2.new(0, 0, 0, y)
    l.BackgroundTransparency = 1
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3 = col
    l.Font = Enum.Font.BuilderSansMedium
    l.TextSize = 13
    l.Text = "..."
    l.Parent = statsCard
    return l
end

local btRow     = makeStatRow(0,   Color3.fromRGB(246, 173, 122))
local fsRow     = makeStatRow(24,  THEME.AccentBright)
local psRow     = makeStatRow(48,  Color3.fromRGB(197, 152, 252))
local msRow     = makeStatRow(72,  Color3.fromRGB(114, 214, 204))
local jfRow     = makeStatRow(96,  Color3.fromRGB(129, 209, 150))
local tokRow    = makeStatRow(120, Color3.fromRGB(244, 208, 118))
local weightRow = makeStatRow(144, Color3.fromRGB(184, 191, 208))
local hpRow     = makeStatRow(168, Color3.fromRGB(240, 134, 138))

addSectionHeader(pageStats, "Goal ETA Calculator", 3)
local calcCard = createCard(pageStats, 136, 4)
addPad(calcCard, 12, 12, 12, 12)

local statKeys = {"MS", "JF", "BT", "FS", "PS", "TOK"}
local selectedStatIdx = 1

local StatCycleBtn = createActionBtn(calcCard, UDim2.new(0, 130, 0, 32), UDim2.new(0, 0, 0, 0), "Stat: MS", THEME.CardHover)

local GoalBox = Instance.new("TextBox")
GoalBox.Size = UDim2.new(1, -138, 0, 32)
GoalBox.Position = UDim2.new(0, 138, 0, 0)
GoalBox.BackgroundColor3 = THEME.InputBg
GoalBox.Text = "250K"
GoalBox.PlaceholderText = "Target (e.g. 1M, 100M)"
GoalBox.TextColor3 = THEME.TextPrimary
GoalBox.Font = Enum.Font.BuilderSansMedium
GoalBox.TextSize = 13
GoalBox.ClearTextOnFocus = false
GoalBox.Parent = calcCard
addCorner(GoalBox, 8)
addStroke(GoalBox, THEME.Border, 1)

local CalcOutput = Instance.new("TextLabel")
CalcOutput.Size = UDim2.new(1, 0, 0, 68)
CalcOutput.Position = UDim2.new(0, 0, 0, 44)
CalcOutput.BackgroundTransparency = 1
CalcOutput.TextXAlignment = Enum.TextXAlignment.Left
CalcOutput.TextYAlignment = Enum.TextYAlignment.Top
CalcOutput.TextColor3 = THEME.AccentBright
CalcOutput.Font = Enum.Font.BuilderSansMedium
CalcOutput.TextSize = 12
CalcOutput.Text = "Progress: --\nRemaining: --\nETA: ---"
CalcOutput.Parent = calcCard

StatCycleBtn.Activated:Connect(function()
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

equipBestWeight = function()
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

applyMeditation = function(active)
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

stopActiveZoneTools = function(prevZone)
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

-- === WAYPOINT LIST LOGIC ===
local function refreshList()
    for _, child in ipairs(wpScroll:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    for i, wp in ipairs(waypoints) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 32)
        row.BackgroundColor3 = THEME.HeaderBg
        row.BorderSizePixel = 0
        row.LayoutOrder = i
        row.Parent = wpScroll
        addCorner(row, 6)
        addStroke(row, THEME.BorderSoft, 1)

        local tpBtn = Instance.new("TextButton")
        tpBtn.Size = UDim2.new(1, -36, 1, 0)
        tpBtn.BackgroundTransparency = 1
        tpBtn.Text = string.format("  #%d  (%.0f, %.0f, %.0f)", i, wp.Position.X, wp.Position.Y, wp.Position.Z)
        tpBtn.TextXAlignment = Enum.TextXAlignment.Left
        tpBtn.TextColor3 = THEME.TextPrimary
        tpBtn.Font = Enum.Font.BuilderSansMedium
        tpBtn.TextSize = 12
        tpBtn.Parent = row
        tpBtn.Activated:Connect(function() tpTo(wp) end)

        local delBtn = createActionBtn(row, UDim2.new(0, 24, 0, 24), UDim2.new(1, -28, 0.5, -12), "×", THEME.DangerTintBg, function()
            table.remove(waypoints, i)
            refreshList()
        end)
        delBtn.TextColor3 = THEME.DangerText
        local delStroke = delBtn:FindFirstChildOfClass("UIStroke")
        if delStroke then
            delStroke.Color = THEME.DangerTintBorder
            delStroke.Transparency = 0
        end
    end
end

local addWpBtn = createActionBtn(wpActionRow, UDim2.new(0.5, -4, 1, 0), UDim2.new(0, 0, 0, 0), "+ Add Position", THEME.SuccessTintBg, function()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        table.insert(waypoints, root.CFrame)
        refreshList()
    end
end)
addWpBtn.TextColor3 = THEME.SuccessText
local addWpStroke = addWpBtn:FindFirstChildOfClass("UIStroke")
if addWpStroke then
    addWpStroke.Color = THEME.SuccessTintBorder
    addWpStroke.Transparency = 0
end

local clearAllBtn = createActionBtn(wpActionRow, UDim2.new(0.5, -4, 1, 0), UDim2.new(0.5, 4, 0, 0), "Clear All", THEME.DangerTintBg, function()
    table.clear(waypoints)
    refreshList()
end)
clearAllBtn.TextColor3 = THEME.DangerText
local clearStroke = clearAllBtn:FindFirstChildOfClass("UIStroke")
if clearStroke then
    clearStroke.Color = THEME.DangerTintBorder
    clearStroke.Transparency = 0
end

-- === CLOSE BUTTON ===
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

-- === ZONE BUTTONS & SLIDERS ===
local function styleZoneBtn(btn, key, activeBg, activeStroke)
    local isOn = (activeZoneStat == key)
    local bg = isOn and activeBg or THEME.CardHover
    local border = isOn and activeStroke or THEME.Border
    btn.Text = "Zone " .. key .. ": " .. (isOn and "ON" or "OFF")
    btn:SetAttribute("BaseColor", bg)
    tween(btn, {
        BackgroundColor3 = bg,
        TextColor3 = isOn and THEME.TextPrimary or THEME.TextSecondary,
    }, 0.12)
    local st = btn:FindFirstChildOfClass("UIStroke")
    if st then
        st.Color = border
        st.Transparency = isOn and 0 or THEME.BorderAlpha
    end
end

local function refreshZoneButtons()
    styleZoneBtn(ZoneBTBtn, "BT", THEME.Warning, THEME.WarningBorder)
    styleZoneBtn(ZoneFSBtn, "FS", THEME.AccentZone, THEME.AccentZoneBorder)
    styleZoneBtn(ZonePSBtn, "PS", THEME.Purple, THEME.PurpleBorder)
end
refreshZoneButtons()

local function toggleZone(key)
    local prev = activeZoneStat
    if activeZoneStat == key then
        activeZoneStat = nil
    else
        activeZoneStat = key
    end
    refreshZoneButtons()
    zoneGeneration += 1
    if prev and prev ~= activeZoneStat then stopActiveZoneTools(prev) end
    if not activeZoneStat then clearZonePlatform() end
end

ZoneBTBtn.Activated:Connect(function() toggleZone("BT") end)
ZoneFSBtn.Activated:Connect(function() toggleZone("FS") end)
ZonePSBtn.Activated:Connect(function() toggleZone("PS") end)

SmartBTZoneBtn.Activated:Connect(function()
    smartBTZoneIdx = (smartBTZoneIdx % #smartBTZones) + 1
    SmartBTZoneBtn.Text = "BT: " .. smartBTZones[smartBTZoneIdx].label
end)

SmartMobBtn.Activated:Connect(function()
    smartFarmMobIdx = (smartFarmMobIdx % #smartFarmMobs) + 1
    SmartMobBtn.Text = "Target Mob: " .. smartFarmMobs[smartFarmMobIdx].label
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
        EscapePctBtn.Text = "Esc: " .. tostring(smartEscapePct) .. "% (dbl-click)"
    end
    lastEscClick = now
end)

EscapeInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        local num = tonumber((EscapeInput.Text or ""):gsub("[^%d%.]", ""))
        if num then
            smartEscapePct = math.clamp(math.floor(num), 1, 95)
            EscapePctBtn.Text = "Esc: " .. tostring(smartEscapePct) .. "% (dbl-click)"
        end
    end
    EscapeInput.Visible = false
    EscapePctBtn.Visible = true
end)

-- Range Slider & Double-Click Input
local draggingSlider = false
local function setRangeDisplay(val)
    npcMaxRange = val
    if val == math.huge then
        SliderFill.Size = UDim2.new(1, 0, 1, 0)
        SliderKnob.Position = UDim2.new(1, 0, 0.5, 0)
        SliderLbl.Text = "Range: Inf  (double-click to edit)"
    else
        local rel = math.clamp((val - 15) / (600 - 15), 0, 1)
        SliderFill.Size = UDim2.new(rel, 0, 1, 0)
        SliderKnob.Position = UDim2.new(rel, 0, 0.5, 0)
        SliderLbl.Text = "Range: " .. tostring(val) .. " studs  (double-click to edit)"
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
SliderLbl.Activated:Connect(function()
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
    if inp.UserInputType == Enum.UserInputType.MouseButton1 then draggingSlider = true end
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
                    tpTo(CFrame.new((targetRoot.CFrame * CFrame.new(0, 5.5, 4.5)).Position, targetRoot.Position))
                end
                local pos = targetRoot.Position
                RemoteEvent:FireServer({ "Skill_SpherePunch", pos })
                hand = (hand == "Right") and "Left" or "Right"
                RemoteEvent:FireServer({ "Skill_BulletPunch", hand, pos })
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

            -- Auto Zone logic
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
                    zoneStatus = string.format("Zone (%s): %s  |  Next: %s", desiredZone, bestZ.name, nextTxt)
                else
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
                    zoneStatus = string.format("Zone (%s): Starter Tool  |  Next: %s", desiredZone, nextTxt)
                end
            elseif smartBTFarm then
                zoneStatus = "Farm: " .. smartBTZones[smartBTZoneIdx].label .. " (" .. smartFarmState .. ")"
            else
                clearZonePlatform()
            end

            if (autoMed or mqMed) and char and hum and hum.Health > 0 and not char:FindFirstChild("Meditate") then
                task.spawn(applyMeditation, true)
            end

            -- Update UI readouts
            TrainStatsBox.Text = string.format(
                "MS: %s (+%s/s)   |   JF: %s (+%s/s)\nWeight: Tier %d / %d   |   Next Tier: %s\nActive Meditate: %s",
                fmtNum(ms), fmtNum(msRate),
                fmtNum(jf), fmtNum(jfRate),
                data.EquippedWeight or 0, targetTier,
                nextWeightETA,
                (autoMed or mqMed) and "ON" or "OFF"
            )
            ZoneStatusLbl.Text = zoneStatus .. "\n" .. mqStatus
            SideFooter.Text = mqNo and ("MQ #" .. tostring(mqNo) .. (desiredZone and (" | " .. desiredZone) or "")) or "SPTS Utility"

            btRow.Text     = string.format("Body Toughness:  %s   (+%s/s)", fmtNum(bt), fmtNum(btRate))
            fsRow.Text     = string.format("Fist Strength:   %s   (+%s/s)", fmtNum(fs), fmtNum(fsRate))
            psRow.Text     = string.format("Psychic Power:   %s   (+%s/s)", fmtNum(ps), fmtNum(psRate))
            msRow.Text     = string.format("Movement Speed:  %s   (+%s/s)", fmtNum(ms), fmtNum(msRate))
            jfRow.Text     = string.format("Jump Force:      %s   (+%s/s)", fmtNum(jf), fmtNum(jfRate))
            tokRow.Text    = string.format("Tokens:          %s   (+%s/s)", fmtNum(tok), fmtNum(tokRate))
            weightRow.Text = string.format("Equipped Weight: Tier %d / %d", data.EquippedWeight or 0, targetTier)

            if hum and hum.MaxHealth > 0 then
                hpRow.Text = string.format("Health:          %d%% (%s / %s)", math.floor((hum.Health / hum.MaxHealth) * 100), fmtNum(hum.Health), fmtNum(hum.MaxHealth))
            else
                hpRow.Text = "Health:          dead"
            end

            -- Goal ETA Calculator
            local statKey = statKeys[selectedStatIdx]
            local allStats = {
                MS  = { val = ms,  rate = msRate },
                JF  = { val = jf,  rate = jfRate },
                BT  = { val = bt,  rate = btRate },
                FS  = { val = fs,  rate = fsRate },
                PS  = { val = ps,  rate = psRate },
                TOK = { val = tok, rate = tokRate },
            }
            local cur = allStats[statKey]
            local goalVal = parseNum(GoalBox.Text)
            if goalVal and goalVal > 0 then
                local rem = math.max(0, goalVal - cur.val)
                local pct = math.min(100, (cur.val / goalVal) * 100)
                local eta = rem == 0 and 0 or (cur.rate > 0 and (rem / cur.rate) or math.huge)
                CalcOutput.Text = string.format(
                    "Progress: %.2f%%  (%s / %s)\nRemaining: %s\nEstimated ETA: %s",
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
