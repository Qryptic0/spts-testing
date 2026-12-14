local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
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
    { label = "Gangster",   spawnKey = "2" },
    { label = "Crusher",    spawnKey = "3" },
    { label = "Scarface",   spawnKey = "4" },
    { label = "The Bolt",   spawnKey = "5" },
    { label = "Primal",     spawnKey = "6" },
    { label = "Rogue",      spawnKey = "7" },
    { label = "Slayer",     spawnKey = "8" },
    { label = "Champion",   spawnKey = "9" },
    { label = "Overlord",   spawnKey = "10" },
}
local smartFarmMobIdx = 1
local smartEscapePct = 15
local smartEscapePresets = { 10, 15, 20, 25, 30, 40, 50 }

local autoQuestClaim = false
local autoMainQuest = false
local activeZoneStat = nil -- nil | "BT" | "FS" | "PS"
local zoneGeneration = 0
local lastDeathCFrame = nil

local revealInvis = false
local playerESP = false
local espChams = false
local espRangeOptions = {
    { label = "500 studs",  val = 500 },
    { label = "1000 studs", val = 1000 },
    { label = "1500 studs", val = 1500 },
    { label = "3000 studs", val = 3000 },
    { label = "Inf",        val = math.huge },
}
local espRangeIdx = 3
local espMaxDist = espRangeOptions[espRangeIdx].val
local fullbright = false
local noFogBlur = false
local unlockZoom = false
local ctrlClickTP = false
local noclip = false
local targetPlayer = nil
local spectateTarget = false
local selectedMapLocIdx = 1

local mapLocationOptions = {
    { label = "Sathopian (Main Quest)", kind = "quest",    name = "Sathopian",          offset = CFrame.new(0, 1, -5), fallback = CFrame.new(493, 250, 896) },
    { label = "Shard Collector",        kind = "quest",    name = "Shard Collector",    offset = CFrame.new(0, 1, -5), fallback = CFrame.new(122, 272, 890) },
    { label = "ShopKeeper",             kind = "quest",    name = "ShopKeeper",         offset = CFrame.new(0, 1, -5), fallback = CFrame.new(69, 272, 728) },
    { label = "FrostWraith (NPC)",      kind = "special",  name = "FrostWraith",        offset = CFrame.new(0, 1, -6), fallback = CFrame.new(-130, 252, 533) },
    { label = "DemonBroker (NPC)",      kind = "special",  name = "DemonBroker",        offset = CFrame.new(0, 1, -6), fallback = CFrame.new(118, 254, 1235) },
    { label = "Main SafeZone (City)",   kind = "mapDeco",  name = "SafeZoneEffectPart", yOff = 5,                      fallback = CFrame.new(445, 251, 882) },
    { label = "Sky Spawn Platform",     kind = "mapChild", name = "SpawnLocation",      yOff = 5,                      fallback = CFrame.new(342, 1780, 855) },
    { label = "AFK MS Pad",             kind = "mapChild", name = "AFK_MS",             yOff = 5,                      fallback = CFrame.new(-526, 256, 1451) },
    { label = "AFK JF Pad",             kind = "mapChild", name = "AFK_JS",             yOff = 5,                      fallback = CFrame.new(-544, 256, 1485) },
    { label = "Water Walk Ocean",       kind = "mapDeco",  name = "WaterWalkFloor",     yOff = 5,                      fallback = CFrame.new(165, 237, -1014) },
    { label = "High Respawn Platform",  kind = "respawn",  name = "1",                  yOff = 5,                      fallback = CFrame.new(-2291, 1217, 1070) },
}

local TP_DELAY = 1.5
local TRAIN_DELAY = 0.2
local SKILL_DELAY = 0.12

-- === THEME (Obsidian / Tekkit Dark Glass) ===
local THEME = {
    ShellBg           = Color3.fromRGB(14, 15, 17),
    PanelBg           = Color3.fromRGB(19, 20, 23),
    GroupBg           = Color3.fromRGB(27, 28, 32),
    RowHover          = Color3.fromRGB(34, 36, 41),
    PillBg            = Color3.fromRGB(38, 40, 46),
    PillHover         = Color3.fromRGB(48, 50, 58),
    InputBg           = Color3.fromRGB(17, 18, 21),
    Border            = Color3.new(1, 1, 1),
    BorderAlpha       = 0.89,
    BorderSoft        = Color3.new(1, 1, 1),
    BorderSoftAlpha   = 0.93,
    DividerAlpha      = 0.93,
    ScrollBar         = Color3.fromRGB(64, 67, 76),
    ToggleOn          = Color3.fromRGB(48, 205, 102),
    ToggleOff         = Color3.fromRGB(68, 70, 76),
    KnobColor         = Color3.new(1, 1, 1),
    SliderBlue        = Color3.fromRGB(58, 130, 246),
    AccentBright      = Color3.fromRGB(130, 178, 255),
    SuccessTintBg     = Color3.fromRGB(22, 42, 31),
    SuccessTintBorder = Color3.fromRGB(48, 110, 76),
    SuccessText       = Color3.fromRGB(116, 226, 162),
    Warning           = Color3.fromRGB(184, 102, 36),
    WarningBorder     = Color3.fromRGB(226, 138, 62),
    DangerTintBg      = Color3.fromRGB(44, 24, 28),
    DangerTintBorder  = Color3.fromRGB(108, 48, 56),
    DangerText        = Color3.fromRGB(240, 128, 134),
    Purple            = Color3.fromRGB(128, 72, 204),
    PurpleBorder      = Color3.fromRGB(174, 126, 248),
    AccentZone        = Color3.fromRGB(54, 114, 224),
    AccentZoneBorder  = Color3.fromRGB(110, 162, 255),
    TextPrimary       = Color3.fromRGB(242, 243, 245),
    TextSecondary     = Color3.fromRGB(154, 159, 169),
    TextMuted         = Color3.fromRGB(110, 114, 124),
}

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
local oldCam = workspace.CurrentCamera
local oldHLFolder = oldCam and oldCam:FindFirstChild("SPTS_ESPHolder")
if oldHLFolder then oldHLFolder:Destroy() end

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
local WIN_W, WIN_H = 660, 500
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
makeShadowLayer(5, 16, 0.74)
makeShadowLayer(12, 22, 0.90)

-- Translucent Dark Glass Outer Shell (all 4 corners cleanly rounded on one frame)
local Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.new(1, 0, 1, 0)
Window.BackgroundColor3 = THEME.ShellBg
Window.BackgroundTransparency = 0.14
Window.BorderSizePixel = 0
Window.ClipsDescendants = false
Window.ZIndex = 2
Window.Parent = Root
addCorner(Window, 12)
addStroke(Window, THEME.Border, 1, THEME.BorderAlpha)

-- Floating Dropdown Overlay (renders above ScrollingFrames without clipping)
local DropdownBackdrop = Instance.new("TextButton")
DropdownBackdrop.Name = "DropdownBackdrop"
DropdownBackdrop.Size = UDim2.new(1, 0, 1, 0)
DropdownBackdrop.BackgroundTransparency = 1
DropdownBackdrop.Text = ""
DropdownBackdrop.ZIndex = 20
DropdownBackdrop.Visible = false
DropdownBackdrop.Parent = ScreenGui

local DropdownPanel = Instance.new("Frame")
DropdownPanel.Name = "DropdownPanel"
DropdownPanel.BackgroundColor3 = THEME.GroupBg
DropdownPanel.BorderSizePixel = 0
DropdownPanel.ZIndex = 21
DropdownPanel.Visible = false
DropdownPanel.Parent = ScreenGui
addCorner(DropdownPanel, 8)
addStroke(DropdownPanel, THEME.Border, 1, THEME.BorderAlpha)

local DropdownScroll = Instance.new("ScrollingFrame")
DropdownScroll.Size = UDim2.new(1, 0, 1, 0)
DropdownScroll.BackgroundTransparency = 1
DropdownScroll.BorderSizePixel = 0
DropdownScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
DropdownScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
DropdownScroll.ScrollBarThickness = 3
DropdownScroll.ScrollBarImageColor3 = THEME.ScrollBar
DropdownScroll.ZIndex = 22
DropdownScroll.Parent = DropdownPanel
addPad(DropdownScroll, 5, 5, 5, 5)

local DropdownLayout = Instance.new("UIListLayout")
DropdownLayout.Padding = UDim.new(0, 2)
DropdownLayout.SortOrder = Enum.SortOrder.LayoutOrder
DropdownLayout.Parent = DropdownScroll

local activeDropdownBtn = nil
local function closeDropdown()
    DropdownBackdrop.Visible = false
    DropdownPanel.Visible = false
    activeDropdownBtn = nil
end

DropdownBackdrop.Activated:Connect(closeDropdown)

local function openDropdown(anchorBtn, options, isSelectedFn, onSelect, minWidth)
    if activeDropdownBtn == anchorBtn and DropdownPanel.Visible then
        closeDropdown()
        return
    end
    activeDropdownBtn = anchorBtn

    for _, c in ipairs(DropdownScroll:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end

    for i, opt in ipairs(options) do
        local labelText = type(opt) == "table" and opt.label or tostring(opt)
        local isSel = isSelectedFn and isSelectedFn(i, opt) or false

        local itemBtn = Instance.new("TextButton")
        itemBtn.Size = UDim2.new(1, 0, 0, 28)
        itemBtn.BackgroundColor3 = isSel and THEME.PillBg or THEME.GroupBg
        itemBtn.BackgroundTransparency = isSel and 0.15 or 1
        itemBtn.Text = labelText
        itemBtn.TextXAlignment = Enum.TextXAlignment.Left
        itemBtn.TextColor3 = isSel and THEME.TextPrimary or THEME.TextSecondary
        itemBtn.Font = Enum.Font.BuilderSansMedium
        itemBtn.TextSize = 12
        itemBtn.AutoButtonColor = false
        itemBtn.LayoutOrder = i
        itemBtn.ZIndex = 23
        itemBtn.Parent = DropdownScroll
        addCorner(itemBtn, 6)
        addPad(itemBtn, 0, 20, 0, 10)

        if isSel then
            local dot = Instance.new("Frame")
            dot.Size = UDim2.new(0, 6, 0, 6)
            dot.Position = UDim2.new(1, 6, 0.5, -3)
            dot.BackgroundColor3 = THEME.ToggleOn
            dot.BorderSizePixel = 0
            dot.ZIndex = 24
            dot.Parent = itemBtn
            addCorner(dot, 3)
        end

        itemBtn.MouseEnter:Connect(function()
            tween(itemBtn, { BackgroundColor3 = THEME.RowHover, BackgroundTransparency = 0.1, TextColor3 = THEME.TextPrimary }, 0.08)
        end)
        itemBtn.MouseLeave:Connect(function()
            tween(itemBtn, {
                BackgroundColor3 = isSel and THEME.PillBg or THEME.GroupBg,
                BackgroundTransparency = isSel and 0.15 or 1,
                TextColor3 = isSel and THEME.TextPrimary or THEME.TextSecondary,
            }, 0.08)
        end)
        itemBtn.Activated:Connect(function()
            closeDropdown()
            onSelect(i, opt)
        end)
    end

    local rowH, gap = 28, 2
    local contentH = (#options * rowH) + (math.max(0, #options - 1) * gap) + 10
    local menuH = math.min(contentH, 210)
    local menuW = math.max(anchorBtn.AbsoluteSize.X, minWidth or 154)

    local guiPos = ScreenGui.AbsolutePosition
    local guiSize = ScreenGui.AbsoluteSize
    local ax = anchorBtn.AbsolutePosition.X + anchorBtn.AbsoluteSize.X - menuW
    local ay = anchorBtn.AbsolutePosition.Y + anchorBtn.AbsoluteSize.Y + 4

    local winBottom = Root.AbsolutePosition.Y + Root.AbsoluteSize.Y - 8
    local maxBottom = math.min(winBottom, guiPos.Y + guiSize.Y - 8)
    if ay + menuH > maxBottom and (anchorBtn.AbsolutePosition.Y - menuH - 4) >= guiPos.Y + 4 then
        ay = anchorBtn.AbsolutePosition.Y - menuH - 4
    end
    ax = math.clamp(ax, guiPos.X + 4, guiPos.X + guiSize.X - menuW - 4)

    DropdownScroll.CanvasPosition = Vector2.zero
    DropdownPanel.Size = UDim2.fromOffset(math.floor(menuW), math.floor(menuH))
    DropdownPanel.Position = UDim2.fromOffset(math.floor(ax - guiPos.X), math.floor(ay - guiPos.Y))
    DropdownBackdrop.Visible = true
    DropdownPanel.Visible = true
end

-- RightShift hides/shows cleanly while keeping everything running
track(UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        closeDropdown()
        Root.Visible = not Root.Visible
    end
end))

-- Header Bar (transparent over shell)
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 52)
Header.Position = UDim2.new(0, 0, 0, 0)
Header.BackgroundTransparency = 1
Header.Active = true
Header.Parent = Window

do
    local draggingWin, dragStart, startPos = false, nil, nil
    Header.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            closeDropdown()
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

local BrandGlyph = Instance.new("TextLabel")
BrandGlyph.Size = UDim2.new(0, 28, 0, 32)
BrandGlyph.Position = UDim2.new(0, 14, 0.5, -16)
BrandGlyph.BackgroundTransparency = 1
BrandGlyph.Text = "S"
BrandGlyph.TextColor3 = THEME.TextSecondary
BrandGlyph.Font = Enum.Font.Merriweather
BrandGlyph.TextSize = 20
BrandGlyph.Parent = Header

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(0, 150, 0, 18)
TitleLbl.Position = UDim2.new(0, 48, 0, 10)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "SPTS Utility"
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.TextColor3 = THEME.TextPrimary
TitleLbl.Font = Enum.Font.BuilderSansBold
TitleLbl.TextSize = 14
TitleLbl.Parent = Header

local SubLbl = Instance.new("TextLabel")
SubLbl.Size = UDim2.new(0, 170, 0, 14)
SubLbl.Position = UDim2.new(0, 48, 0, 28)
SubLbl.BackgroundTransparency = 1
SubLbl.Text = "SPTS  |  RShift to hide"
SubLbl.TextXAlignment = Enum.TextXAlignment.Left
SubLbl.TextColor3 = THEME.TextMuted
SubLbl.Font = Enum.Font.BuilderSans
SubLbl.TextSize = 11
SubLbl.Parent = Header

local VersionBadge = Instance.new("TextLabel")
VersionBadge.Size = UDim2.new(0, 44, 0, 22)
VersionBadge.Position = UDim2.new(0, 174, 0.5, -11)
VersionBadge.BackgroundColor3 = THEME.GroupBg
VersionBadge.BackgroundTransparency = 0.15
VersionBadge.Text = "v3.0"
VersionBadge.TextColor3 = THEME.TextPrimary
VersionBadge.Font = Enum.Font.BuilderSansMedium
VersionBadge.TextSize = 11
VersionBadge.Parent = Header
addCorner(VersionBadge, 6)
addStroke(VersionBadge, THEME.BorderSoft, 1)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -40, 0.5, -15)
CloseBtn.BackgroundColor3 = THEME.PillBg
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "×"
CloseBtn.TextColor3 = THEME.TextSecondary
CloseBtn.Font = Enum.Font.BuilderSansMedium
CloseBtn.TextSize = 18
CloseBtn.AutoButtonColor = false
CloseBtn.Parent = Header
addCorner(CloseBtn, 7)

CloseBtn.MouseEnter:Connect(function() tween(CloseBtn, { BackgroundTransparency = 0.25, TextColor3 = THEME.DangerText }) end)
CloseBtn.MouseLeave:Connect(function() tween(CloseBtn, { BackgroundTransparency = 1, TextColor3 = THEME.TextSecondary }) end)

-- Left Sidebar (transparent over translucent shell)
local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 154, 1, -52)
Sidebar.Position = UDim2.new(0, 0, 0, 52)
Sidebar.BackgroundTransparency = 1
Sidebar.Parent = Window

local SideList = Instance.new("Frame")
SideList.Size = UDim2.new(1, 0, 1, -48)
SideList.BackgroundTransparency = 1
SideList.Parent = Sidebar
addPad(SideList, 6, 10, 8, 12)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 4)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = SideList

local SideFooter = Instance.new("TextLabel")
SideFooter.Size = UDim2.new(1, -22, 0, 28)
SideFooter.Position = UDim2.new(0, 12, 1, -38)
SideFooter.BackgroundColor3 = THEME.GroupBg
SideFooter.BackgroundTransparency = 0.35
SideFooter.Text = "MQ #-- | Idle"
SideFooter.TextColor3 = THEME.TextSecondary
SideFooter.Font = Enum.Font.BuilderSansMedium
SideFooter.TextSize = 11
SideFooter.TextTruncate = Enum.TextTruncate.AtEnd
SideFooter.Parent = Sidebar
addCorner(SideFooter, 7)
addStroke(SideFooter, THEME.BorderSoft, 1)

-- Right Rounded Content Sheet
local ContentArea = Instance.new("Frame")
ContentArea.Size = UDim2.new(1, -164, 1, -60)
ContentArea.Position = UDim2.new(0, 156, 0, 52)
ContentArea.BackgroundColor3 = THEME.PanelBg
ContentArea.BackgroundTransparency = 0.03
ContentArea.BorderSizePixel = 0
ContentArea.Parent = Window
addCorner(ContentArea, 10)
addStroke(ContentArea, THEME.BorderSoft, 1)

-- === COMPONENT FACTORY ===
local tabs = {}
local activeTab = nil

local function addNavCategory(title, order)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 24)
    f.BackgroundTransparency = 1
    f.LayoutOrder = order
    f.Parent = SideList

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -18, 1, 0)
    lbl.Position = UDim2.new(0, 6, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = THEME.TextMuted
    lbl.Font = Enum.Font.BuilderSansMedium
    lbl.TextSize = 12
    lbl.Parent = f

    local chev = Instance.new("TextLabel")
    chev.Size = UDim2.new(0, 14, 1, 0)
    chev.Position = UDim2.new(1, -16, 0, 0)
    chev.BackgroundTransparency = 1
    chev.Text = "^"
    chev.TextColor3 = THEME.TextMuted
    chev.Font = Enum.Font.BuilderSansMedium
    chev.TextSize = 11
    chev.Parent = f
    return f
end

local function selectTab(tabObj)
    closeDropdown()
    activeTab = tabObj
    for _, t in ipairs(tabs) do
        local isSel = (t == tabObj)
        t.page.Visible = isSel
        tween(t.btn, {
            BackgroundColor3 = isSel and THEME.PillBg or THEME.ShellBg,
            BackgroundTransparency = isSel and 0.12 or 1,
        }, 0.14)
        tween(t.label, { TextColor3 = isSel and THEME.TextPrimary or THEME.TextSecondary }, 0.14)
        t.stroke.Transparency = isSel and THEME.BorderSoftAlpha or 1
    end
end

local function createTab(name, order)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = THEME.PillBg
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = order
    btn.Parent = SideList
    addCorner(btn, 7)
    local st = addStroke(btn, THEME.BorderSoft, 1, 1)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -16, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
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
    addPad(page, 12, 12, 12, 12)
    page:GetPropertyChangedSignal("CanvasPosition"):Connect(closeDropdown)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 12)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page

    local tabObj = { btn = btn, label = lbl, stroke = st, page = page }
    table.insert(tabs, tabObj)

    btn.Activated:Connect(function() selectTab(tabObj) end)
    btn.MouseEnter:Connect(function()
        if activeTab ~= tabObj then
            tween(btn, { BackgroundColor3 = THEME.RowHover, BackgroundTransparency = 0.45 })
        end
    end)
    btn.MouseLeave:Connect(function()
        if activeTab ~= tabObj then
            tween(btn, { BackgroundTransparency = 1 })
        end
    end)

    return page
end

local function createGroup(parent, order)
    local group = Instance.new("Frame")
    group.Size = UDim2.new(1, 0, 0, 0)
    group.AutomaticSize = Enum.AutomaticSize.Y
    group.BackgroundColor3 = THEME.GroupBg
    group.BorderSizePixel = 0
    group.LayoutOrder = order
    group.Parent = parent
    addCorner(group, 9)
    addStroke(group, THEME.BorderSoft, 1)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 0)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = group

    local itemCount = 0
    local function nextOrder(skipDivider)
        if itemCount > 0 and not skipDivider then
            itemCount += 1
            local divWrap = Instance.new("Frame")
            divWrap.Size = UDim2.new(1, 0, 0, 1)
            divWrap.BackgroundTransparency = 1
            divWrap.LayoutOrder = itemCount
            divWrap.Parent = group

            local div = Instance.new("Frame")
            div.Size = UDim2.new(1, -28, 0, 1)
            div.Position = UDim2.new(0, 14, 0, 0)
            div.BackgroundColor3 = Color3.new(1, 1, 1)
            div.BackgroundTransparency = THEME.DividerAlpha
            div.BorderSizePixel = 0
            div.Parent = divWrap
        end
        itemCount += 1
        return itemCount
    end

    local function makeRowBase(title, desc, rightPad, height)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, height or (desc and 58 or 44))
        row.BackgroundTransparency = 1
        row.LayoutOrder = nextOrder()
        row.Parent = group

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -(rightPad + 16), 0, 20)
        tLbl.Position = UDim2.new(0, 14, 0, desc and 10 or 12)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.TextColor3 = THEME.TextPrimary
        tLbl.Font = Enum.Font.BuilderSansBold
        tLbl.TextSize = 13
        tLbl.Parent = row

        if desc then
            local dLbl = Instance.new("TextLabel")
            dLbl.Size = UDim2.new(1, -(rightPad + 16), 0, 18)
            dLbl.Position = UDim2.new(0, 14, 0, 30)
            dLbl.BackgroundTransparency = 1
            dLbl.Text = desc
            dLbl.TextXAlignment = Enum.TextXAlignment.Left
            dLbl.TextColor3 = THEME.TextSecondary
            dLbl.Font = Enum.Font.BuilderSans
            dLbl.TextSize = 12
            dLbl.TextTruncate = Enum.TextTruncate.AtEnd
            dLbl.Parent = row
        end
        return row
    end

    return {
        frame = group,
        nextOrder = nextOrder,
        makeRowBase = makeRowBase,
    }
end

local function createPillBtn(parent, size, pos, text, bgColor, callback)
    local b = Instance.new("TextButton")
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = bgColor or THEME.PillBg
    b.Text = text
    b.TextColor3 = THEME.TextPrimary
    b.Font = Enum.Font.BuilderSansMedium
    b.TextSize = 12
    b.AutoButtonColor = false
    b.Parent = parent
    addCorner(b, 7)
    addStroke(b, THEME.BorderSoft, 1)

    b:SetAttribute("BaseColor", b.BackgroundColor3)
    b.MouseEnter:Connect(function()
        local base = b:GetAttribute("BaseColor") or THEME.PillBg
        tween(b, { BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.08) }, 0.1)
    end)
    b.MouseLeave:Connect(function()
        local base = b:GetAttribute("BaseColor") or THEME.PillBg
        tween(b, { BackgroundColor3 = base }, 0.1)
    end)
    if callback then
        b.Activated:Connect(callback)
    end
    return b
end

local function createDropdownPill(parent, size, pos, text, callback)
    local b = createPillBtn(parent, size, pos, text, THEME.PillBg, callback)
    b.TextXAlignment = Enum.TextXAlignment.Left
    addPad(b, 0, 22, 0, 10)

    local chevUp = Instance.new("TextLabel")
    chevUp.Size = UDim2.new(0, 12, 0, 10)
    chevUp.Position = UDim2.new(1, 4, 0, 5)
    chevUp.BackgroundTransparency = 1
    chevUp.Text = "^"
    chevUp.TextColor3 = THEME.TextSecondary
    chevUp.Font = Enum.Font.BuilderSansMedium
    chevUp.TextSize = 10
    chevUp.Parent = b

    local chevDn = Instance.new("TextLabel")
    chevDn.Size = UDim2.new(0, 12, 0, 10)
    chevDn.Position = UDim2.new(1, 4, 0, 13)
    chevDn.Rotation = 180
    chevDn.BackgroundTransparency = 1
    chevDn.Text = "^"
    chevDn.TextColor3 = THEME.TextSecondary
    chevDn.Font = Enum.Font.BuilderSansMedium
    chevDn.TextSize = 10
    chevDn.Parent = b
    return b
end

local function createToggle(groupObj, title, desc, defaultVal, onChanged)
    local row = groupObj.makeRowBase(title, desc, 72)

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, 0, 1, 0)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.Parent = row

    local trackBg = Instance.new("Frame")
    trackBg.Size = UDim2.new(0, 42, 0, 22)
    trackBg.Position = UDim2.new(1, -56, 0.5, -11)
    trackBg.BackgroundColor3 = defaultVal and THEME.ToggleOn or THEME.ToggleOff
    trackBg.BorderSizePixel = 0
    trackBg.Parent = row
    addCorner(trackBg, 11)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.Position = defaultVal and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = THEME.KnobColor
    knob.BorderSizePixel = 0
    knob.Parent = trackBg
    addCorner(knob, 9)

    local state = defaultVal
    local function setVisual(val)
        state = val
        tween(trackBg, { BackgroundColor3 = val and THEME.ToggleOn or THEME.ToggleOff }, 0.15)
        tween(knob, { Position = val and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9) }, 0.15)
    end

    hit.Activated:Connect(function()
        setVisual(not state)
        onChanged(state)
    end)

    return { set = setVisual, row = row }
end

-- === FORWARD DECLARATIONS FOR UI CALLBACKS ===
local equipBestWeight, applyMeditation, stopActiveZoneTools, stopSoulAttackNPC, tpTo
local setRevealInvis, setPlayerESP, setEspChams, refreshESP, refreshAllWatchedInvis, setFullbright, setNoFogBlur, setUnlockZoom, setCtrlClickTP, setNoclip, setSpectate, resolveMapLocCFrame, cleanupUtility

-- === SIDEBAR NAVIGATION & 6 TABS ===
addNavCategory("In-Game", 1)
local pageWaypoints = createTab("Waypoints", 2)
local pageTraining  = createTab("Training", 3)

addNavCategory("Farming", 4)
local pageZones     = createTab("Zones & Farm", 5)
local pageCombat    = createTab("Combat", 6)

addNavCategory("Monitor", 7)
local pageStats     = createTab("Stats & ETA", 8)
local pageUtility   = createTab("Utility", 9)

selectTab(tabs[1])

-- === TAB 1: WAYPOINTS ===
local wpGroup = createGroup(pageWaypoints, 1)
local wpHeaderRow = wpGroup.makeRowBase("Saved Waypoints", "Save coordinates and teleport anytime.", 156, 58)

local wpActionRow = Instance.new("Frame")
wpActionRow.Size = UDim2.new(0, 142, 0, 30)
wpActionRow.Position = UDim2.new(1, -156, 0.5, -15)
wpActionRow.BackgroundTransparency = 1
wpActionRow.Parent = wpHeaderRow

local wpScrollHost = Instance.new("Frame")
wpScrollHost.Size = UDim2.new(1, 0, 0, 162)
wpScrollHost.BackgroundTransparency = 1
wpScrollHost.LayoutOrder = wpGroup.nextOrder()
wpScrollHost.Parent = wpGroup.frame

local wpScroll = Instance.new("ScrollingFrame")
wpScroll.Size = UDim2.new(1, 0, 1, 0)
wpScroll.BackgroundTransparency = 1
wpScroll.BorderSizePixel = 0
wpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
wpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
wpScroll.ScrollBarThickness = 4
wpScroll.ScrollBarImageColor3 = THEME.ScrollBar
wpScroll.Parent = wpScrollHost
addPad(wpScroll, 8, 12, 10, 12)

local wpScrollLayout = Instance.new("UIListLayout")
wpScrollLayout.Padding = UDim.new(0, 6)
wpScrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
wpScrollLayout.Parent = wpScroll

local wpMoveGroup = createGroup(pageWaypoints, 2)
createToggle(wpMoveGroup, "Auto Cycle Waypoints", "Automatically teleport through saved points.", autoTP, function(v) autoTP = v end)
createToggle(wpMoveGroup, "Auto Fly on Teleport", "Engage built-in flight when teleporting.", autoFly, function(v) autoFly = v end)
createToggle(wpMoveGroup, "Auto Respawn", "Press Play automatically on IntroGui after death.", autoRespawn, function(v) autoRespawn = v end)
createToggle(wpMoveGroup, "Teleport Back on Death", "Return to death spot after respawning.", tpBackOnRespawn, function(v) tpBackOnRespawn = v end)
createToggle(wpMoveGroup, "Anti-Idle Protection", "Prevent 20-minute Roblox AFK kick.", antiIdle, function(v) antiIdle = v end)

-- === TAB 2: TRAINING ===
local trainAutoGroup = createGroup(pageTraining, 1)
createToggle(trainAutoGroup, "Auto Movement Speed", "Fires Add_MS_Request continuously.", autoMS, function(v) autoMS = v end)
createToggle(trainAutoGroup, "Auto Jump Force", "Fires Add_JF_Request continuously.", autoJF, function(v) autoJF = v end)
local medToggle = createToggle(trainAutoGroup, "Auto Meditate (Psychic)", "Equips Meditate and syncs Meditation_Request.", autoMed, function(v)
    autoMed = v
    task.spawn(applyMeditation, v)
end)
createToggle(trainAutoGroup, "Auto Best Weight", "Equips heaviest weight matching your MS & JF.", autoBestWeight, function(v)
    autoBestWeight = v
    if v then task.spawn(equipBestWeight) end
end)

local trainSummaryGroup = createGroup(pageTraining, 2)
trainSummaryGroup.makeRowBase("Live Training Summary", nil, 16, 40)
local trainReadoutWrap = Instance.new("Frame")
trainReadoutWrap.Size = UDim2.new(1, 0, 0, 0)
trainReadoutWrap.AutomaticSize = Enum.AutomaticSize.Y
trainReadoutWrap.BackgroundTransparency = 1
trainReadoutWrap.LayoutOrder = trainSummaryGroup.nextOrder()
trainReadoutWrap.Parent = trainSummaryGroup.frame
addPad(trainReadoutWrap, 10, 14, 12, 14)

local TrainStatsBox = Instance.new("TextLabel")
TrainStatsBox.Size = UDim2.new(1, 0, 0, 0)
TrainStatsBox.AutomaticSize = Enum.AutomaticSize.Y
TrainStatsBox.BackgroundTransparency = 1
TrainStatsBox.Text = "MS: -- (+--/s)  |  JF: -- (+--/s)\nWeight: Tier --/--  |  Next: ---"
TrainStatsBox.TextXAlignment = Enum.TextXAlignment.Left
TrainStatsBox.TextYAlignment = Enum.TextYAlignment.Top
TrainStatsBox.TextWrapped = true
TrainStatsBox.TextColor3 = THEME.TextSecondary
TrainStatsBox.Font = Enum.Font.BuilderSansMedium
TrainStatsBox.TextSize = 12
TrainStatsBox.Parent = trainReadoutWrap

-- === TAB 3: ZONES & FARM ===
local questGroup = createGroup(pageZones, 1)
createToggle(questGroup, "Auto Main Quest", "Auto trains required stats, kills Bullies & turns in.", autoMainQuest, function(v)
    autoMainQuest = v
    if not v then
        stopActiveZoneTools("PS")
        stopActiveZoneTools("FS")
        stopActiveZoneTools("BT")
    end
end)
createToggle(questGroup, "Auto Claim Quests", "Claims finished Daily, Weekly & Main quests.", autoQuestClaim, function(v) autoQuestClaim = v end)

local zoneGroup = createGroup(pageZones, 2)
local zoneRow = zoneGroup.makeRowBase("Training Zone Lock", "Lock and train your highest unlocked zone.", 192, 58)
local ZoneBTBtn = createPillBtn(zoneRow, UDim2.new(0, 56, 0, 30), UDim2.new(1, -194, 0.5, -15), "BT", THEME.PillBg)
local ZoneFSBtn = createPillBtn(zoneRow, UDim2.new(0, 56, 0, 30), UDim2.new(1, -132, 0.5, -15), "FS", THEME.PillBg)
local ZonePSBtn = createPillBtn(zoneRow, UDim2.new(0, 56, 0, 30), UDim2.new(1, -70, 0.5, -15), "PS", THEME.PillBg)

local zoneReadoutWrap = Instance.new("Frame")
zoneReadoutWrap.Size = UDim2.new(1, 0, 0, 0)
zoneReadoutWrap.AutomaticSize = Enum.AutomaticSize.Y
zoneReadoutWrap.BackgroundTransparency = 1
zoneReadoutWrap.LayoutOrder = zoneGroup.nextOrder()
zoneReadoutWrap.Parent = zoneGroup.frame
addPad(zoneReadoutWrap, 10, 14, 12, 14)

local ZoneStatusLbl = Instance.new("TextLabel")
ZoneStatusLbl.Size = UDim2.new(1, 0, 0, 0)
ZoneStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
ZoneStatusLbl.BackgroundTransparency = 1
ZoneStatusLbl.Text = "Zone: OFF\nMainQuest: --"
ZoneStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
ZoneStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
ZoneStatusLbl.TextWrapped = true
ZoneStatusLbl.TextColor3 = THEME.TextSecondary
ZoneStatusLbl.Font = Enum.Font.BuilderSansMedium
ZoneStatusLbl.TextSize = 12
ZoneStatusLbl.Parent = zoneReadoutWrap

local farmGroup = createGroup(pageZones, 3)
createToggle(farmGroup, "BT + Mob Farm", "Trains BT until Escape HP%, then farms mobs to 100%.", smartBTFarm, function(v)
    smartBTFarm = v
    smartFarmState = "BT"
end)

local btZoneRow = farmGroup.makeRowBase("BT Training Zone", "Which Body Toughness zone to farm in.", 164, 58)
local SmartBTZoneBtn = createDropdownPill(btZoneRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), "1B GreenFire")

local escRow = farmGroup.makeRowBase("Escape Health %", "Select preset HP% or choose Custom.", 144, 58)
local EscapePctBtn = createDropdownPill(escRow, UDim2.new(0, 124, 0, 30), UDim2.new(1, -138, 0.5, -15), "15%")
local EscapeInput = Instance.new("TextBox")
EscapeInput.Size = UDim2.new(0, 124, 0, 30)
EscapeInput.Position = UDim2.new(1, -138, 0.5, -15)
EscapeInput.BackgroundColor3 = THEME.InputBg
EscapeInput.Text = "15"
EscapeInput.PlaceholderText = "HP %"
EscapeInput.TextColor3 = THEME.TextPrimary
EscapeInput.Font = Enum.Font.BuilderSansMedium
EscapeInput.TextSize = 12
EscapeInput.Visible = false
EscapeInput.ClearTextOnFocus = true
EscapeInput.Parent = escRow
addCorner(EscapeInput, 7)
addStroke(EscapeInput, THEME.SliderBlue, 1, 0)

local mobRow = farmGroup.makeRowBase("Target Mob", "NPC area farmed while regenerating HP.", 164, 58)
local SmartMobBtn = createDropdownPill(mobRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), "City Bully")

-- === TAB 4: COMBAT ===
local combatGroup = createGroup(pageCombat, 1)
createToggle(combatGroup, "Auto Hit NPCs", "Fires skills and Fist Training at nearest low-HP mob.", autoHitNPC, function(v) autoHitNPC = v end)
createToggle(combatGroup, "TP Behind NPC", "Teleports behind & slightly above target while attacking.", tpToNPC, function(v) tpToNPC = v end)

local rangeRow = combatGroup.makeRowBase("Targeting Range", "Max distance to target mobs (double-click value for Inf).", 196, 58)

local SliderLbl = Instance.new("TextButton")
SliderLbl.Size = UDim2.new(0, 42, 0, 24)
SliderLbl.Position = UDim2.new(1, -184, 0.5, -12)
SliderLbl.BackgroundTransparency = 1
SliderLbl.Text = "80"
SliderLbl.TextXAlignment = Enum.TextXAlignment.Right
SliderLbl.TextColor3 = THEME.TextSecondary
SliderLbl.Font = Enum.Font.BuilderSansMedium
SliderLbl.TextSize = 12
SliderLbl.Parent = rangeRow

local RangeInput = Instance.new("TextBox")
RangeInput.Size = UDim2.new(0, 56, 0, 26)
RangeInput.Position = UDim2.new(1, -198, 0.5, -13)
RangeInput.BackgroundColor3 = THEME.InputBg
RangeInput.Text = "80"
RangeInput.PlaceholderText = "inf"
RangeInput.TextColor3 = THEME.TextPrimary
RangeInput.Font = Enum.Font.BuilderSansMedium
RangeInput.TextSize = 12
RangeInput.Visible = false
RangeInput.ClearTextOnFocus = true
RangeInput.Parent = rangeRow
addCorner(RangeInput, 6)
addStroke(RangeInput, THEME.SliderBlue, 1, 0)

local SliderTrack = Instance.new("Frame")
SliderTrack.Size = UDim2.new(0, 118, 0, 5)
SliderTrack.Position = UDim2.new(1, -132, 0.5, -2)
SliderTrack.BackgroundColor3 = THEME.ToggleOff
SliderTrack.BorderSizePixel = 0
SliderTrack.Parent = rangeRow
addCorner(SliderTrack, 3)

local SliderFill = Instance.new("Frame")
SliderFill.Size = UDim2.new((80 - 15) / (600 - 15), 0, 1, 0)
SliderFill.BackgroundColor3 = THEME.SliderBlue
SliderFill.BorderSizePixel = 0
SliderFill.Parent = SliderTrack
addCorner(SliderFill, 3)

local SliderKnob = Instance.new("TextButton")
SliderKnob.Size = UDim2.new(0, 14, 0, 14)
SliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
SliderKnob.Position = UDim2.new((80 - 15) / (600 - 15), 0, 0.5, 0)
SliderKnob.BackgroundColor3 = THEME.KnobColor
SliderKnob.Text = ""
SliderKnob.AutoButtonColor = false
SliderKnob.Parent = SliderTrack
addCorner(SliderKnob, 7)

-- === TAB 5: STATS & ETA ===
local statsGroup = createGroup(pageStats, 1)
statsGroup.makeRowBase("Live Stats & Gain Rates", nil, 16, 40)

local statsBody = Instance.new("Frame")
statsBody.Size = UDim2.new(1, 0, 0, 198)
statsBody.BackgroundTransparency = 1
statsBody.LayoutOrder = statsGroup.nextOrder()
statsBody.Parent = statsGroup.frame
addPad(statsBody, 10, 14, 12, 14)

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
    l.Parent = statsBody
    return l
end

local btRow     = makeStatRow(0,   Color3.fromRGB(246, 173, 122))
local fsRow     = makeStatRow(22,  THEME.AccentBright)
local psRow     = makeStatRow(44,  Color3.fromRGB(197, 152, 252))
local msRow     = makeStatRow(66,  Color3.fromRGB(114, 214, 204))
local jfRow     = makeStatRow(88,  Color3.fromRGB(129, 209, 150))
local tokRow    = makeStatRow(110, Color3.fromRGB(244, 208, 118))
local weightRow = makeStatRow(132, Color3.fromRGB(184, 191, 208))
local hpRow     = makeStatRow(154, Color3.fromRGB(240, 134, 138))

local calcGroup = createGroup(pageStats, 2)
local statKeys = {"MS", "JF", "BT", "FS", "PS", "TOK"}
local statOptions = {
    { key = "MS",  label = "Movement Speed (MS)" },
    { key = "JF",  label = "Jump Force (JF)" },
    { key = "BT",  label = "Body Toughness (BT)" },
    { key = "FS",  label = "Fist Strength (FS)" },
    { key = "PS",  label = "Psychic Power (PS)" },
    { key = "TOK", label = "Tokens (TOK)" },
}
local selectedStatIdx = 1

local statSelRow = calcGroup.makeRowBase("Target Stat", "Stat or Tokens to track in the Goal Calculator.", 152, 58)
local StatCycleBtn = createDropdownPill(statSelRow, UDim2.new(0, 132, 0, 30), UDim2.new(1, -146, 0.5, -15), "MS")

local goalValRow = calcGroup.makeRowBase("Goal Target", "Enter target value (e.g. 250K, 5M, 100M).", 152, 58)
local GoalBox = Instance.new("TextBox")
GoalBox.Size = UDim2.new(0, 132, 0, 30)
GoalBox.Position = UDim2.new(1, -146, 0.5, -15)
GoalBox.BackgroundColor3 = THEME.InputBg
GoalBox.Text = "250K"
GoalBox.PlaceholderText = "Target..."
GoalBox.TextXAlignment = Enum.TextXAlignment.Left
GoalBox.TextColor3 = THEME.TextPrimary
GoalBox.Font = Enum.Font.BuilderSansMedium
GoalBox.TextSize = 13
GoalBox.ClearTextOnFocus = false
GoalBox.Parent = goalValRow
addCorner(GoalBox, 7)
addStroke(GoalBox, THEME.BorderSoft, 1)
addPad(GoalBox, 0, 10, 0, 10)

local calcOutWrap = Instance.new("Frame")
calcOutWrap.Size = UDim2.new(1, 0, 0, 0)
calcOutWrap.AutomaticSize = Enum.AutomaticSize.Y
calcOutWrap.BackgroundTransparency = 1
calcOutWrap.LayoutOrder = calcGroup.nextOrder()
calcOutWrap.Parent = calcGroup.frame
addPad(calcOutWrap, 10, 14, 12, 14)

local CalcOutput = Instance.new("TextLabel")
CalcOutput.Size = UDim2.new(1, 0, 0, 0)
CalcOutput.AutomaticSize = Enum.AutomaticSize.Y
CalcOutput.BackgroundTransparency = 1
CalcOutput.TextXAlignment = Enum.TextXAlignment.Left
CalcOutput.TextYAlignment = Enum.TextYAlignment.Top
CalcOutput.TextWrapped = true
CalcOutput.TextColor3 = THEME.AccentBright
CalcOutput.Font = Enum.Font.BuilderSansMedium
CalcOutput.TextSize = 12
CalcOutput.Text = "Progress: --\nRemaining: --\nETA: ---"
CalcOutput.Parent = calcOutWrap

StatCycleBtn.Activated:Connect(function()
    openDropdown(
        StatCycleBtn,
        statOptions,
        function(i) return i == selectedStatIdx end,
        function(i, opt)
            selectedStatIdx = i
            StatCycleBtn.Text = opt.key
        end,
        178
    )
end)

-- === TAB 6: UTILITY ===
local TargetPlrBtn, refreshViewBtn
local function initUtilityTab()
local visGroup = createGroup(pageUtility, 1)
createToggle(visGroup, "Reveal Invisible Players", "Locally reveals players using T-invisibility without ESP.", revealInvis, function(v)
    setRevealInvis(v)
end)
createToggle(visGroup, "Player ESP", "Optimized name, status, HP bar & distance tags.", playerESP, function(v)
    setPlayerESP(v)
end)
createToggle(visGroup, "ESP Highlight (Chams)", "Independent see-through body outline on nearest 24 players.", espChams, function(v)
    setEspChams(v)
end)

local espRangeRow = visGroup.makeRowBase("ESP Distance", "Maximum distance to render Player ESP.", 152, 58)
local EspRangeBtn = createDropdownPill(espRangeRow, UDim2.new(0, 134, 0, 30), UDim2.new(1, -148, 0.5, -15), espRangeOptions[espRangeIdx].label)

EspRangeBtn.Activated:Connect(function()
    openDropdown(
        EspRangeBtn,
        espRangeOptions,
        function(i) return i == espRangeIdx end,
        function(i, opt)
            espRangeIdx = i
            espMaxDist = opt.val
            EspRangeBtn.Text = opt.label
            refreshESP()
        end,
        148
    )
end)

local miscGroup = createGroup(pageUtility, 2)
local tpPlrRow = miscGroup.makeRowBase("Target Player", "Pick a player to teleport or spectate.", 276, 58)
TargetPlrBtn = createDropdownPill(tpPlrRow, UDim2.new(0, 152, 0, 30), UDim2.new(1, -264, 0.5, -15), "Select...")
local TpPlrBtn = createPillBtn(tpPlrRow, UDim2.new(0, 44, 0, 30), UDim2.new(1, -106, 0.5, -15), "TP", THEME.PillBg)
local ViewPlrBtn = createPillBtn(tpPlrRow, UDim2.new(0, 48, 0, 30), UDim2.new(1, -56, 0.5, -15), "View", THEME.PillBg)

local mapLocRow = miscGroup.makeRowBase("Map Locations", "Teleport to NPCs, shops, safezone & landmarks.", 224, 58)
local MapLocBtn = createDropdownPill(mapLocRow, UDim2.new(0, 148, 0, 30), UDim2.new(1, -214, 0.5, -15), mapLocationOptions[selectedMapLocIdx].label)
local MapTpBtn = createPillBtn(mapLocRow, UDim2.new(0, 46, 0, 30), UDim2.new(1, -60, 0.5, -15), "TP", THEME.PillBg)

createToggle(miscGroup, "Fullbright", "Keeps dark caves and night lighting bright.", fullbright, function(v)
    setFullbright(v)
end)
createToggle(miscGroup, "Clear Fog & Blur", "Removes atmospheric haze, fog, blur & depth effects.", noFogBlur, function(v)
    setNoFogBlur(v)
end)
createToggle(miscGroup, "Unlock Max Zoom", "Extends camera zoom distance to 1500 studs across the map.", unlockZoom, function(v)
    setUnlockZoom(v)
end)
createToggle(miscGroup, "Ctrl + Click TP", "Hold Ctrl + Left Click anywhere in the world to teleport.", ctrlClickTP, function(v)
    setCtrlClickTP(v)
end)
createToggle(miscGroup, "Noclip", "Pass freely through walls, caves & map collisions.", noclip, function(v)
    setNoclip(v)
end)

MapLocBtn.Activated:Connect(function()
    openDropdown(
        MapLocBtn,
        mapLocationOptions,
        function(i) return i == selectedMapLocIdx end,
        function(i, opt)
            selectedMapLocIdx = i
            MapLocBtn.Text = opt.label
        end,
        196
    )
end)

MapTpBtn.Activated:Connect(function()
    local opt = mapLocationOptions[selectedMapLocIdx]
    if opt then
        local cf = resolveMapLocCFrame(opt)
        if cf then tpTo(cf) end
    end
end)

TargetPlrBtn.Activated:Connect(function()
    local opts = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            table.insert(opts, { label = plr.Name, plr = plr })
        end
    end
    table.sort(opts, function(a, b) return string.lower(a.label) < string.lower(b.label) end)
    if #opts == 0 then
        table.insert(opts, { label = "No other players", empty = true })
    end
    openDropdown(
        TargetPlrBtn,
        opts,
        function(_, opt) return opt.plr and opt.plr == targetPlayer end,
        function(_, opt)
            if opt.plr then
                targetPlayer = opt.plr
                TargetPlrBtn.Text = opt.label
                if spectateTarget then setSpectate(true) end
            end
        end,
        176
    )
end)

TpPlrBtn.Activated:Connect(function()
    if targetPlayer and targetPlayer.Parent and targetPlayer.Character then
        local root = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        if root then
            tpTo(root.CFrame * CFrame.new(0, 0, 4))
        end
    end
end)

refreshViewBtn = function()
    local bg = spectateTarget and THEME.AccentZone or THEME.PillBg
    local bd = spectateTarget and THEME.AccentZoneBorder or THEME.BorderSoft
    ViewPlrBtn:SetAttribute("BaseColor", bg)
    tween(ViewPlrBtn, {
        BackgroundColor3 = bg,
        TextColor3 = spectateTarget and THEME.TextPrimary or THEME.TextSecondary,
    }, 0.12)
    local st = ViewPlrBtn:FindFirstChildOfClass("UIStroke")
    if st then
        st.Color = bd
        st.Transparency = spectateTarget and 0 or THEME.BorderSoftAlpha
    end
end
refreshViewBtn()

ViewPlrBtn.Activated:Connect(function()
    if not spectateTarget and not (targetPlayer and targetPlayer.Parent) then return end
    setSpectate(not spectateTarget)
    refreshViewBtn()
end)
end
initUtilityTab()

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

tpTo = function(cf)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then
        hum.Sit = false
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
        row.BackgroundColor3 = THEME.InputBg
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

        local delBtn = createPillBtn(row, UDim2.new(0, 24, 0, 24), UDim2.new(1, -28, 0.5, -12), "×", THEME.DangerTintBg, function()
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

local addWpBtn = createPillBtn(wpActionRow, UDim2.new(0, 74, 0, 30), UDim2.new(0, 0, 0, 0), "+ Add", THEME.SuccessTintBg, function()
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

local clearAllBtn = createPillBtn(wpActionRow, UDim2.new(0, 62, 0, 30), UDim2.new(0, 80, 0, 0), "Clear", THEME.DangerTintBg, function()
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
    revealInvis = false
    playerESP = false
    fullbright = false
    spectateTarget = false
    pcall(clearZonePlatform)
    pcall(stopSoulAttackNPC)
    pcall(cleanupUtility)
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    ScreenGui:Destroy()
end)

-- === ZONE BUTTONS & SLIDERS ===
local function styleZoneBtn(btn, key, activeBg, activeStroke)
    local isOn = (activeZoneStat == key)
    local bg = isOn and activeBg or THEME.PillBg
    local border = isOn and activeStroke or THEME.BorderSoft
    btn.Text = key .. (isOn and ": ON" or "")
    btn:SetAttribute("BaseColor", bg)
    tween(btn, {
        BackgroundColor3 = bg,
        TextColor3 = isOn and THEME.TextPrimary or THEME.TextSecondary,
    }, 0.12)
    local st = btn:FindFirstChildOfClass("UIStroke")
    if st then
        st.Color = border
        st.Transparency = isOn and 0 or THEME.BorderSoftAlpha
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
    openDropdown(
        SmartBTZoneBtn,
        smartBTZones,
        function(i) return i == smartBTZoneIdx end,
        function(i, opt)
            smartBTZoneIdx = i
            SmartBTZoneBtn.Text = opt.label
        end,
        156
    )
end)

SmartMobBtn.Activated:Connect(function()
    openDropdown(
        SmartMobBtn,
        smartFarmMobs,
        function(i) return i == smartFarmMobIdx end,
        function(i, opt)
            smartFarmMobIdx = i
            SmartMobBtn.Text = opt.label
        end,
        156
    )
end)

local escapeMenuOptions = {}
for _, pct in ipairs(smartEscapePresets) do
    table.insert(escapeMenuOptions, { label = tostring(pct) .. "%", val = pct })
end
table.insert(escapeMenuOptions, { label = "Custom %...", custom = true })

EscapePctBtn.Activated:Connect(function()
    openDropdown(
        EscapePctBtn,
        escapeMenuOptions,
        function(_, opt) return not opt.custom and opt.val == smartEscapePct end,
        function(_, opt)
            if opt.custom then
                EscapeInput.Text = tostring(smartEscapePct)
                EscapeInput.Visible = true
                EscapePctBtn.Visible = false
                EscapeInput:CaptureFocus()
            else
                smartEscapePct = opt.val
                EscapePctBtn.Text = tostring(opt.val) .. "%"
            end
        end,
        138
    )
end)

EscapeInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        local num = tonumber((EscapeInput.Text or ""):gsub("[^%d%.]", ""))
        if num then
            smartEscapePct = math.clamp(math.floor(num), 1, 95)
            EscapePctBtn.Text = tostring(smartEscapePct) .. "%"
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
        SliderLbl.Text = "Inf"
    else
        local rel = math.clamp((val - 15) / (600 - 15), 0, 1)
        SliderFill.Size = UDim2.new(rel, 0, 1, 0)
        SliderKnob.Position = UDim2.new(rel, 0, 0.5, 0)
        SliderLbl.Text = tostring(val)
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
local lastSoulTarget = nil
local lastSoulTick = 0
stopSoulAttackNPC = function()
    if lastSoulTarget then
        lastSoulTarget = nil
        RemoteEvent:FireServer({ "Skill_SoulAttack_End" })
    end
end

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
                    stopSoulAttackNPC()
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

            local inSmartFarm = (smartBTFarm and smartFarmState == "BULLY")
            local range = (mqKillBully or inSmartFarm) and math.huge or npcMaxRange
            local preferType = mqKillBully and "1"
                or (inSmartFarm and smartFarmMobs[smartFarmMobIdx].spawnKey)
                or nil
            local targetRoot, dist = getNearestMonster(range, preferType)
            if targetRoot then
                if (tpToNPC or mqKillBully) and dist and dist > 6 then
                    tpTo(CFrame.new((targetRoot.CFrame * CFrame.new(0, 5.5, 4.5)).Position, targetRoot.Position))
                end
                local pos = targetRoot.Position
                RemoteEvent:FireServer({ "Skill_SpherePunch", pos })
                hand = (hand == "Right") and "Left" or "Right"
                RemoteEvent:FireServer({ "Skill_BulletPunch", hand, pos })

                local env = getMainEnv()
                local data = env and env._G and env._G.ClientPlrData
                local mqNo = (data and data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0
                local pp = (data and data.PsychicPower) or 0
                local actualDist = myRoot and (pos - myRoot.Position).Magnitude or math.huge
                if mqNo >= 12 and actualDist <= 500 and actualDist < (pp / 10000) then
                    local now = tick()
                    if targetRoot ~= lastSoulTarget or (now - lastSoulTick) >= 0.55 then
                        lastSoulTarget = targetRoot
                        lastSoulTick = now
                        RemoteEvent:FireServer({ "Skill_SoulAttack_NPC", targetRoot })
                    end
                else
                    stopSoulAttackNPC()
                end

                if actualDist <= 16 then
                    equipToolByName("Fist Training", true)
                end
            else
                stopSoulAttackNPC()
            end
            task.wait(SKILL_DELAY)
        else
            mqHealingWait = false
            stopSoulAttackNPC()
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

-- === UTILITY MODULE (REVEAL INVIS, OPTIMIZED ESP, WORLD & MAP TOOLS) ===
local function initUtilityModule()
local RunService = game:GetService("RunService")
local invisCharWatch = {} -- [char] = { plr = plr, conns = {} } (ONLY currently invisible chars)
local invisParts = {}     -- [inst] = { char = char, plr = plr, origTrans = num, origLTM = num, appliedTrans = num, connsChecked = bool, disabledConns = {} }
local invisCharFlags = {} -- [char] = true when character is confirmed invisible
local hadInvisAttr = {}   -- [char] = true if SPTS_Invisible attribute was seen
local ignoreTrans = {}
local visGen = 0

local SKIP_PART_NAMES = {
    HumanoidRootPart = true,
    Frame = true,
    RootPart = true,
    MainPart = true,
    Hitbox = true,
    Hurtbox = true,
}

local CORE_LIMBS = {
    UpperTorso = true, LowerTorso = true, Torso = true,
    LeftUpperArm = true, RightUpperArm = true, LeftArm = true, RightArm = true,
    LeftLowerArm = true, RightLowerArm = true, LeftHand = true, RightHand = true,
    LeftUpperLeg = true, RightUpperLeg = true, LeftLeg = true, RightLeg = true,
    LeftLowerLeg = true, RightLowerLeg = true, LeftFoot = true, RightFoot = true,
}

local function isVisualTargetPart(char, inst)
    if not (inst:IsA("BasePart") or inst:IsA("Decal") or inst:IsA("Texture")) then return false end
    if SKIP_PART_NAMES[inst.Name] then return false end

    local p = inst.Parent
    while p and p ~= char do
        local nm = p.Name
        if nm == "SPTS_Weight" or nm == "IsAura_Obj" or nm == "SPTS_FS_AURA" then
            return false
        end
        if nm:sub(1, 12) == "SPTS_InvAcc_" then
            return inst.Name ~= "Handle" and inst.Name ~= "Container"
        end
        if p:IsA("Accessory") then
            return true
        end
        p = p.Parent
    end

    if inst.Parent == char then
        return true
    end
    if inst:IsA("Decal") and inst.Parent and inst.Parent.Name == "Head" and inst.Parent.Parent == char then
        return true
    end
    local ot = inst:FindFirstChild("SPTS_OT")
    if ot and ot:IsA("NumberValue") then
        return true
    end
    return false
end

local function isCharCurrentlyInvis(plr, char)
    if plr and plr.Parent and plr:GetAttribute("SPTS_Invisible") ~= nil then
        if char then hadInvisAttr[char] = true end
        return true
    end
    if not (char and char.Parent) then return false end
    if hadInvisAttr[char] then
        return false
    end
    local ut = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    if ut and ut:IsA("BasePart") then
        local entry = invisParts[ut]
        local t = entry and entry.origTrans or ut.Transparency
        local l = entry and entry.origLTM or ut.LocalTransparencyModifier
        if t >= 0.95 or l >= 0.95 then
            return true
        end
    end
    return false
end

local function disableGameInvisConns(inst, storeList)
    if not getconnections then return end
    local existing = {}
    for _, c in ipairs(storeList) do existing[c] = true end
    local ok, conns = pcall(getconnections, inst:GetPropertyChangedSignal("Transparency"))
    if not ok or not conns then return end
    for _, cn in ipairs(conns) do
        local fn = cn.Function
        local src = fn and debug and debug.info and debug.info(fn, "s")
        if src and tostring(src):find("ClientRemoteController") then
            if not existing[cn] then
                table.insert(storeList, cn)
                existing[cn] = true
            end
            pcall(function() cn:Disable() end)
        end
    end
end

local function restorePartVisibility(inst, keepVisibleIfUninvis)
    local entry = invisParts[inst]
    if not entry then return end
    invisParts[inst] = nil
    if inst.Parent then
        ignoreTrans[inst] = true
        if keepVisibleIfUninvis then
            inst.LocalTransparencyModifier = 0
        else
            inst.Transparency = entry.origTrans
            inst.LocalTransparencyModifier = entry.origLTM
        end
        ignoreTrans[inst] = nil
    end
    if not keepVisibleIfUninvis then
        for _, cn in ipairs(entry.disabledConns) do
            pcall(function() cn:Enable() end)
        end
    end
end

local function getPartDesiredVisibility(inst, charInvis)
    if not charInvis then return nil, nil end
    if revealInvis then
        if inst:IsA("Texture") then
            if inst.Transparency < 0.95 and not invisParts[inst] then
                return nil, nil
            end
            return 0.35, 0
        end
        return 0.02, 0
    elseif espChams and inst:IsA("BasePart") then
        -- Highlight renders only when effective transparency < 0.99
        return 0.96, 0
    end
    return nil, nil
end

local function syncInvisPart(plr, char, inst)
    if ignoreTrans[inst] or not inst.Parent then return end
    if not revealInvis and not inst:IsA("BasePart") then
        if invisParts[inst] then
            restorePartVisibility(inst, not invisCharFlags[char])
        end
        return
    end
    if not isVisualTargetPart(char, inst) then return end

    local charInvis = invisCharFlags[char] == true
    local targetTrans, targetLTM = getPartDesiredVisibility(inst, charInvis)
    local existing = invisParts[inst]

    if targetTrans then
        if not existing then
            existing = {
                char = char,
                plr = plr,
                origTrans = inst.Transparency,
                origLTM = inst.LocalTransparencyModifier,
                connsChecked = false,
                disabledConns = {},
            }
            invisParts[inst] = existing
        else
            if inst.Transparency >= 0.98 then
                existing.origTrans = inst.Transparency
            end
            if inst.LocalTransparencyModifier >= 0.95 then
                existing.origLTM = inst.LocalTransparencyModifier
            end
        end
        if not existing.connsChecked and inst.Transparency >= 0.95 then
            disableGameInvisConns(inst, existing.disabledConns)
            existing.connsChecked = true
        end
        existing.appliedTrans = targetTrans
        if math.abs(inst.Transparency - targetTrans) > 0.002 or math.abs(inst.LocalTransparencyModifier - targetLTM) > 0.002 then
            ignoreTrans[inst] = true
            inst.Transparency = targetTrans
            inst.LocalTransparencyModifier = targetLTM
            ignoreTrans[inst] = nil
        end
    elseif existing then
        restorePartVisibility(inst, not charInvis)
    end
end

local function unwatchCharInvis(char, keepVisibleIfUninvis)
    local w = invisCharWatch[char]
    if w then
        for _, c in ipairs(w.conns) do
            pcall(function() c:Disconnect() end)
        end
        invisCharWatch[char] = nil
    end
    local toRestore = {}
    for inst, info in pairs(invisParts) do
        if info.char == char then
            table.insert(toRestore, inst)
        end
    end
    for _, inst in ipairs(toRestore) do
        restorePartVisibility(inst, keepVisibleIfUninvis == true)
    end
    invisCharFlags[char] = nil
    if not keepVisibleIfUninvis then
        hadInvisAttr[char] = nil
    end
end

local function applyCharVisibility(plr, char)
    if not (char and char.Parent) then return end
    local charInvis = isCharCurrentlyInvis(plr, char)
    invisCharFlags[char] = charInvis or nil
    if not charInvis then
        hadInvisAttr[char] = nil
        unwatchCharInvis(char, true)
        return
    end
    for _, d in ipairs(char:GetDescendants()) do
        syncInvisPart(plr, char, d)
    end
end

local function watchCharInvis(plr, char)
    if not char or not char.Parent or invisCharWatch[char] then return end
    if not (revealInvis or espChams) then return end
    if not isCharCurrentlyInvis(plr, char) then return end

    local conns = {}
    invisCharWatch[char] = { plr = plr, conns = conns }
    invisCharFlags[char] = true

    local watchedInsts = {}
    local function hookInst(d)
        if not revealInvis and d:IsA("Texture") then return end
        if d.Name == "SPTS_OT" and d.Parent then
            syncInvisPart(plr, char, d.Parent)
            return
        end
        if isVisualTargetPart(char, d) and not watchedInsts[d] then
            watchedInsts[d] = true
            syncInvisPart(plr, char, d)
            table.insert(conns, d:GetPropertyChangedSignal("Transparency"):Connect(function()
                if ignoreTrans[d] then return end
                local entry = invisParts[d]
                if CORE_LIMBS[d.Name] and d.Transparency < 0.9 and plr:GetAttribute("SPTS_Invisible") == nil
                    and (not entry or math.abs(d.Transparency - (entry.appliedTrans or -9)) > 0.01) then
                    hadInvisAttr[char] = true
                    unwatchCharInvis(char, true)
                    return
                end
                if d.Transparency >= 0.95 and entry then
                    entry.connsChecked = false
                end
                if invisCharFlags[char] then
                    syncInvisPart(plr, char, d)
                end
            end))
            table.insert(conns, d:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
                if ignoreTrans[d] then return end
                if invisCharFlags[char] then
                    syncInvisPart(plr, char, d)
                end
            end))
        end
    end

    for _, d in ipairs(char:GetDescendants()) do
        hookInst(d)
    end

    table.insert(conns, char.DescendantAdded:Connect(function(d)
        if not invisCharWatch[char] then return end
        hookInst(d)
    end))
end

local espBBFolder = Instance.new("Folder")
espBBFolder.Name = "SPTS_ESPTags"
espBBFolder.Parent = ScreenGui

local espHLFolder = Instance.new("Folder")
espHLFolder.Name = "SPTS_ESPHolder"
if workspace.CurrentCamera then
    espHLFolder.Parent = workspace.CurrentCamera
end

local espEntries = {}
local function clearESPEntry(plr)
    local entry = espEntries[plr]
    if entry then
        if entry.bb then pcall(function() entry.bb:Destroy() end) end
        if entry.hl then pcall(function() entry.hl:Destroy() end) end
        espEntries[plr] = nil
    end
end

local function ensureESPEntry(plr, char)
    local existing = espEntries[plr]
    if existing and existing.char == char and existing.bb and existing.bb.Parent then
        return existing
    end
    clearESPEntry(plr)
    if not (char and char.Parent) then return nil end

    local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
    local head = char:FindFirstChild("Head") or root
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not (root and hum) then return nil end

    local bb = Instance.new("BillboardGui")
    bb.Name = "ESP_" .. plr.Name
    bb.Adornee = head
    bb.Size = UDim2.fromOffset(164, 42)
    bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
    bb.AlwaysOnTop = true
    bb.ResetOnSpawn = false
    bb.Enabled = false
    bb.Parent = espBBFolder

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, 0, 0, 16)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = plr.Name
    nameLbl.TextColor3 = THEME.TextPrimary
    nameLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
    nameLbl.TextStrokeTransparency = 0.35
    nameLbl.Font = Enum.Font.BuilderSansBold
    nameLbl.TextSize = 12
    nameLbl.Parent = bb

    local infoLbl = Instance.new("TextLabel")
    infoLbl.Size = UDim2.new(1, 0, 0, 14)
    infoLbl.Position = UDim2.new(0, 0, 0, 15)
    infoLbl.BackgroundTransparency = 1
    infoLbl.Text = ""
    infoLbl.TextColor3 = THEME.TextSecondary
    infoLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
    infoLbl.TextStrokeTransparency = 0.4
    infoLbl.Font = Enum.Font.BuilderSansMedium
    infoLbl.TextSize = 11
    infoLbl.Parent = bb

    local hpBg = Instance.new("Frame")
    hpBg.Size = UDim2.new(0, 70, 0, 4)
    hpBg.Position = UDim2.new(0.5, -35, 0, 32)
    hpBg.BackgroundColor3 = Color3.fromRGB(20, 21, 24)
    hpBg.BorderSizePixel = 0
    hpBg.Parent = bb
    addCorner(hpBg, 2)

    local hpFill = Instance.new("Frame")
    hpFill.Size = UDim2.new(1, 0, 1, 0)
    hpFill.BackgroundColor3 = THEME.ToggleOn
    hpFill.BorderSizePixel = 0
    hpFill.Parent = hpBg
    addCorner(hpFill, 2)

    if not espHLFolder.Parent and workspace.CurrentCamera then
        espHLFolder.Parent = workspace.CurrentCamera
    end
    local hl = Instance.new("Highlight")
    hl.Name = "HL_" .. plr.Name
    hl.Adornee = char
    hl.FillTransparency = 0.78
    hl.OutlineTransparency = 0.12
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Enabled = false
    hl.Parent = espHLFolder

    local entry = {
        player = plr,
        char = char,
        root = root,
        head = head,
        hum = hum,
        bb = bb,
        nameLbl = nameLbl,
        infoLbl = infoLbl,
        hpFill = hpFill,
        hl = hl,
    }
    espEntries[plr] = entry
    return entry
end

local function getESPColor(plr, isInvis)
    if isInvis then
        return Color3.fromRGB(192, 132, 252)
    end
    local ls = plr:FindFirstChild("leaderstats")
    local stObj = ls and ls:FindFirstChild("Status")
    local st = stObj and tostring(stObj.Value) or "Innocent"
    if st == "Lawbreaker" or st == "Criminal" or st == "Villain" or st == "Supervillain" then
        return Color3.fromRGB(242, 92, 98), st
    elseif st == "Protector" or st == "Hero" or st == "Guardian" or st == "Superhero" then
        return Color3.fromRGB(88, 168, 255), st
    end
    return Color3.fromRGB(142, 226, 178), st
end

local function isQuickInvis(plr, char)
    if invisCharFlags[char] then return true end
    if plr and plr.Parent and plr:GetAttribute("SPTS_Invisible") ~= nil then return true end
    if not char then return false end
    local ut = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    return ut and ut:IsA("BasePart") and (ut.Transparency >= 0.95 or ut.LocalTransparencyModifier >= 0.95) or false
end

refreshESP = function()
    if not playerESP and not espChams then
        for _, entry in pairs(espEntries) do
            if entry.bb then entry.bb.Enabled = false end
            if entry.hl then
                entry.hl.Enabled = false
                entry.hl.Adornee = nil
            end
        end
        return
    end

    if not espHLFolder.Parent and workspace.CurrentCamera then
        espHLFolder.Parent = workspace.CurrentCamera
    end

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local cam = workspace.CurrentCamera
    local origin = (myRoot and myRoot.Position) or (cam and cam.CFrame.Position) or Vector3.zero

    local visible = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            if char and char.Parent then
                local entry = ensureESPEntry(plr, char)
                if entry and entry.root and entry.root.Parent and entry.hum and entry.hum.Health > 0 then
                    local dist = (entry.root.Position - origin).Magnitude
                    if espMaxDist == math.huge or dist <= espMaxDist then
                        table.insert(visible, { entry = entry, dist = dist })
                    else
                        entry.bb.Enabled = false
                        entry.hl.Enabled = false
                        entry.hl.Adornee = nil
                    end
                elseif entry then
                    entry.bb.Enabled = false
                    entry.hl.Enabled = false
                    entry.hl.Adornee = nil
                end
            else
                clearESPEntry(plr)
            end
        end
    end

    if espChams and #visible > 24 then
        table.sort(visible, function(a, b) return a.dist < b.dist end)
    end

    for idx, item in ipairs(visible) do
        local e = item.entry
        local isInvis = isQuickInvis(e.player, e.char)
        local col, stName = getESPColor(e.player, isInvis)

        if playerESP then
            if e.head == e.root then
                local hd = e.char:FindFirstChild("Head")
                if hd then
                    e.head = hd
                    e.bb.Adornee = hd
                end
            end
            if isInvis and not stName then
                local ls = e.player:FindFirstChild("leaderstats")
                local stObj = ls and ls:FindFirstChild("Status")
                stName = stObj and tostring(stObj.Value) or "Innocent"
            end
            local inSafe = e.char:FindFirstChild("SafeZoneShield") ~= nil

            local nameTxt = isInvis and (e.player.Name .. " [INVIS]") or e.player.Name
            if e.lastName ~= nameTxt then
                e.lastName = nameTxt
                e.nameLbl.Text = nameTxt
            end

            local distRounded = math.floor(item.dist)
            local infoTxt = string.format("%s%s  |  %dm", stName or "Innocent", inSafe and " [SAFE]" or "", distRounded)
            if e.lastInfo ~= infoTxt then
                e.lastInfo = infoTxt
                e.infoLbl.Text = infoTxt
            end

            local pct = math.clamp(e.hum.Health / math.max(1, e.hum.MaxHealth), 0, 1)
            if not e.lastHpPct or math.abs(pct - e.lastHpPct) >= 0.02 then
                e.lastHpPct = pct
                e.hpFill.Size = UDim2.new(pct, 0, 1, 0)
                if pct > 0.5 then
                    e.hpFill.BackgroundColor3 = THEME.ToggleOn
                elseif pct > 0.25 then
                    e.hpFill.BackgroundColor3 = Color3.fromRGB(244, 188, 66)
                else
                    e.hpFill.BackgroundColor3 = Color3.fromRGB(240, 88, 94)
                end
            end
            e.bb.Enabled = true
        else
            e.bb.Enabled = false
        end

        if e.lastColor ~= col then
            e.lastColor = col
            e.nameLbl.TextColor3 = col
            e.hl.FillColor = col
            e.hl.OutlineColor = col
        end

        local showChams = espChams and (idx <= 24)
        e.hl.Adornee = showChams and e.char or nil
        e.hl.Enabled = showChams
    end
end

local function clearAllWatchersIfUnused()
    if not revealInvis and not espChams then
        local chars = {}
        for c in pairs(invisCharWatch) do table.insert(chars, c) end
        for _, c in ipairs(chars) do unwatchCharInvis(c, false) end
    end
end

refreshAllWatchedInvis = function()
    for char, w in pairs(invisCharWatch) do
        if char.Parent and w.plr and w.plr.Parent then
            applyCharVisibility(w.plr, char)
        end
    end
end

local function ensureWatchInvisAsync()
    visGen += 1
    local myGen = visGen
    refreshAllWatchedInvis()
    local todo = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            if char and char.Parent and not invisCharWatch[char] and isCharCurrentlyInvis(plr, char) then
                table.insert(todo, { plr = plr, char = char })
            end
        end
    end
    if #todo == 0 then return end
    task.spawn(function()
        local batch = 0
        for _, item in ipairs(todo) do
            if visGen ~= myGen or not ScreenGui.Parent or (not revealInvis and not espChams) then return end
            if item.plr.Parent and item.char.Parent and not invisCharWatch[item.char] then
                watchCharInvis(item.plr, item.char)
                batch += 1
                if batch % 2 == 0 then
                    task.wait()
                end
            end
        end
    end)
end

setRevealInvis = function(val)
    revealInvis = val
    if val then
        ensureWatchInvisAsync()
    else
        visGen += 1
        refreshAllWatchedInvis()
        clearAllWatchersIfUnused()
    end
end

setPlayerESP = function(val)
    playerESP = val
    if val then
        refreshESP()
    else
        if espChams then
            for _, entry in pairs(espEntries) do
                if entry.bb then entry.bb.Enabled = false end
            end
            refreshESP()
        else
            for plr in pairs(espEntries) do
                clearESPEntry(plr)
            end
        end
    end
end

setEspChams = function(val)
    espChams = val
    if val then
        ensureWatchInvisAsync()
        refreshESP()
    else
        if not revealInvis then
            visGen += 1
        end
        if playerESP then
            for _, entry in pairs(espEntries) do
                if entry.hl then
                    entry.hl.Enabled = false
                    entry.hl.Adornee = nil
                end
            end
            refreshESP()
        else
            for plr in pairs(espEntries) do
                clearESPEntry(plr)
            end
        end
        refreshAllWatchedInvis()
        clearAllWatchersIfUnused()
    end
end

local origLighting = nil
local lightingConn = nil
local fbIgnore = false
local function applyFullbrightProps()
    fbIgnore = true
    Lighting.Brightness = 2.2
    Lighting.ClockTime = 14
    Lighting.FogEnd = 100000
    Lighting.GlobalShadows = false
    Lighting.Ambient = Color3.fromRGB(165, 165, 165)
    Lighting.OutdoorAmbient = Color3.fromRGB(165, 165, 165)
    Lighting.ColorShift_Top = Color3.new(0, 0, 0)
    Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
    fbIgnore = false
end

setFullbright = function(val)
    fullbright = val
    if val then
        if not origLighting then
            origLighting = {
                Brightness = Lighting.Brightness,
                ClockTime = Lighting.ClockTime,
                FogEnd = Lighting.FogEnd,
                GlobalShadows = Lighting.GlobalShadows,
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                ColorShift_Top = Lighting.ColorShift_Top,
                ColorShift_Bottom = Lighting.ColorShift_Bottom,
            }
        end
        applyFullbrightProps()
        if not lightingConn then
            lightingConn = Lighting.Changed:Connect(function()
                if fullbright and not fbIgnore then
                    applyFullbrightProps()
                end
            end)
        end
    else
        if lightingConn then
            lightingConn:Disconnect()
            lightingConn = nil
        end
        if origLighting then
            fbIgnore = true
            Lighting.Brightness = origLighting.Brightness
            Lighting.ClockTime = origLighting.ClockTime
            Lighting.FogEnd = origLighting.FogEnd
            Lighting.GlobalShadows = origLighting.GlobalShadows
            Lighting.Ambient = origLighting.Ambient
            Lighting.OutdoorAmbient = origLighting.OutdoorAmbient
            Lighting.ColorShift_Top = origLighting.ColorShift_Top
            Lighting.ColorShift_Bottom = origLighting.ColorShift_Bottom
            fbIgnore = false
            origLighting = nil
        end
    end
end

local nfSaved = nil
local nfConns = {}
local nfIgnore = false
local function applyClearAtmosphere()
    nfIgnore = true
    Lighting.FogStart = 100000
    Lighting.FogEnd = 1000000
    for _, ch in ipairs(Lighting:GetChildren()) do
        if ch:IsA("Atmosphere") then
            ch.Density = 0
            ch.Haze = 0
            ch.Glare = 0
        elseif ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect") or ch:IsA("SunRaysEffect") or ch:IsA("BloomEffect") or ch:IsA("ColorGradingEffect") then
            ch.Enabled = false
        end
    end
    nfIgnore = false
end

setNoFogBlur = function(val)
    noFogBlur = val
    for _, c in ipairs(nfConns) do pcall(function() c:Disconnect() end) end
    table.clear(nfConns)
    if val then
        if not nfSaved then
            nfSaved = {
                FogStart = Lighting.FogStart,
                FogEnd = Lighting.FogEnd,
                objs = {},
            }
            for _, ch in ipairs(Lighting:GetChildren()) do
                if ch:IsA("Atmosphere") then
                    nfSaved.objs[ch] = { Density = ch.Density, Haze = ch.Haze, Glare = ch.Glare }
                elseif ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect") or ch:IsA("SunRaysEffect") or ch:IsA("BloomEffect") or ch:IsA("ColorGradingEffect") then
                    nfSaved.objs[ch] = { Enabled = ch.Enabled }
                end
            end
        end
        applyClearAtmosphere()
        table.insert(nfConns, Lighting.Changed:Connect(function(prop)
            if noFogBlur and not nfIgnore and (prop == "FogStart" or prop == "FogEnd") then
                nfIgnore = true
                Lighting.FogStart = 100000
                Lighting.FogEnd = 1000000
                nfIgnore = false
            end
        end))
        for _, ch in ipairs(Lighting:GetChildren()) do
            if ch:IsA("Atmosphere") then
                table.insert(nfConns, ch.Changed:Connect(function()
                    if noFogBlur and not nfIgnore then
                        nfIgnore = true
                        ch.Density = 0
                        ch.Haze = 0
                        ch.Glare = 0
                        nfIgnore = false
                    end
                end))
            elseif ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect") or ch:IsA("SunRaysEffect") or ch:IsA("BloomEffect") or ch:IsA("ColorGradingEffect") then
                table.insert(nfConns, ch:GetPropertyChangedSignal("Enabled"):Connect(function()
                    if noFogBlur and not nfIgnore and ch.Enabled then
                        nfIgnore = true
                        ch.Enabled = false
                        nfIgnore = false
                    end
                end))
            end
        end
    elseif nfSaved then
        nfIgnore = true
        Lighting.FogStart = nfSaved.FogStart
        Lighting.FogEnd = nfSaved.FogEnd
        for inst, props in pairs(nfSaved.objs) do
            if inst.Parent then
                for k, v in pairs(props) do
                    pcall(function() inst[k] = v end)
                end
            end
        end
        nfIgnore = false
        nfSaved = nil
    end
end

local origMaxZoom = nil
local zoomConn = nil
setUnlockZoom = function(val)
    unlockZoom = val
    if zoomConn then zoomConn:Disconnect(); zoomConn = nil end
    if val then
        if not origMaxZoom then
            origMaxZoom = LocalPlayer.CameraMaxZoomDistance
        end
        LocalPlayer.CameraMaxZoomDistance = 1500
        zoomConn = LocalPlayer:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(function()
            if unlockZoom and LocalPlayer.CameraMaxZoomDistance < 1500 then
                LocalPlayer.CameraMaxZoomDistance = 1500
            end
        end)
    elseif origMaxZoom then
        LocalPlayer.CameraMaxZoomDistance = origMaxZoom
        origMaxZoom = nil
    end
end

local clickTpConn = nil
setCtrlClickTP = function(val)
    ctrlClickTP = val
    if clickTpConn then clickTpConn:Disconnect(); clickTpConn = nil end
    if not val then return end
    clickTpConn = UserInputService.InputBegan:Connect(function(input, gp)
        if gp or not ctrlClickTP then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
            local cam = workspace.CurrentCamera
            if not cam then return end
            local mpos = UserInputService:GetMouseLocation()
            local ray = cam:ViewportPointToRay(mpos.X, mpos.Y)
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            local excl = {}
            if LocalPlayer.Character then table.insert(excl, LocalPlayer.Character) end
            params.FilterDescendantsInstances = excl
            local res = workspace:Raycast(ray.Origin, ray.Direction * 5000, params)
            if res then
                tpTo(CFrame.new(res.Position + Vector3.new(0, 3.5, 0)))
            end
        end
    end)
end

local noclipConn = nil
local noclipOrigCollide = {}
setNoclip = function(val)
    noclip = val
    if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
    if val then
        noclipConn = RunService.Stepped:Connect(function()
            if not noclip then return end
            local char = LocalPlayer.Character
            if not char then return end
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("BasePart") then
                    if noclipOrigCollide[d] == nil then
                        noclipOrigCollide[d] = d.CanCollide
                    end
                    if d.CanCollide then
                        d.CanCollide = false
                    end
                end
            end
        end)
    else
        for part, orig in pairs(noclipOrigCollide) do
            if part.Parent then
                pcall(function() part.CanCollide = orig end)
            end
        end
        table.clear(noclipOrigCollide)
    end
end

resolveMapLocCFrame = function(opt)
    if not opt then return nil end
    local target = nil
    local map = workspace:FindFirstChild("Map")
    if opt.kind == "quest" and map and map:FindFirstChild("QuestNPC") then
        target = map.QuestNPC:FindFirstChild(opt.name)
    elseif opt.kind == "special" and workspace:FindFirstChild("SpecialNpcs") then
        target = workspace.SpecialNpcs:FindFirstChild(opt.name)
    elseif opt.kind == "mapDeco" and map and map:FindFirstChild("Decorations") then
        target = map.Decorations:FindFirstChild(opt.name)
    elseif opt.kind == "mapChild" and map then
        target = map:FindFirstChild(opt.name)
    elseif opt.kind == "respawn" and map and map:FindFirstChild("Respawns") then
        target = map.Respawns:FindFirstChild(opt.name)
    end
    if target then
        local root = target:IsA("BasePart") and target
            or target:FindFirstChild("HumanoidRootPart")
            or target:FindFirstChildWhichIsA("BasePart", true)
        if root then
            if opt.offset then
                return root.CFrame * opt.offset
            end
            return CFrame.new(root.Position + Vector3.new(0, opt.yOff or 5, 0))
        end
    end
    return opt.fallback
end

setSpectate = function(val)
    spectateTarget = val
    local cam = workspace.CurrentCamera
    if not cam then return end
    if val and targetPlayer and targetPlayer.Parent then
        local hum = targetPlayer.Character and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            cam.CameraSubject = hum
        end
        return
    end
    spectateTarget = false
    local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if myHum then cam.CameraSubject = myHum end
end

local torsoHooks = {} -- [char] = { conns = {} }
local function unwatchTorso(char)
    local t = torsoHooks[char]
    if t then
        for _, c in ipairs(t.conns) do pcall(function() c:Disconnect() end) end
        torsoHooks[char] = nil
    end
end

cleanupUtility = function()
    setRevealInvis(false)
    setPlayerESP(false)
    setEspChams(false)
    setFullbright(false)
    setNoFogBlur(false)
    setUnlockZoom(false)
    setCtrlClickTP(false)
    setNoclip(false)
    setSpectate(false)
    local chars = {}
    for c in pairs(torsoHooks) do table.insert(chars, c) end
    for _, c in ipairs(chars) do unwatchTorso(c) end
    if espHLFolder then pcall(function() espHLFolder:Destroy() end) end
    if espBBFolder then pcall(function() espBBFolder:Destroy() end) end
end

local function watchTorsoSignal(plr, char)
    if not char or torsoHooks[char] then return end
    local conns = {}
    torsoHooks[char] = { conns = conns }
    local hooked = false
    local function attach(part)
        if hooked or not part or not part:IsA("BasePart") then return end
        if part.Name ~= "UpperTorso" and part.Name ~= "Torso" then return end
        hooked = true
        table.insert(conns, part:GetPropertyChangedSignal("Transparency"):Connect(function()
            if ignoreTrans[part] or not ScreenGui.Parent then return end
            if not (revealInvis or espChams) then return end
            if part.Transparency >= 0.95 then
                if not invisCharWatch[char] then
                    watchCharInvis(plr, char)
                end
            elseif part.Transparency < 0.9 and plr:GetAttribute("SPTS_Invisible") == nil and invisCharWatch[char] then
                local entry = invisParts[part]
                if not entry or math.abs(part.Transparency - (entry.appliedTrans or -9)) > 0.01 then
                    hadInvisAttr[char] = true
                    unwatchCharInvis(char, true)
                end
            end
        end))
    end
    attach(char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
    if not hooked then
        local ca
        ca = char.ChildAdded:Connect(function(ch)
            attach(ch)
            if hooked and ca then
                ca:Disconnect()
                ca = nil
            end
        end)
        table.insert(conns, ca)
    end
end

local function bindPlayerHooks(plr)
    if plr == LocalPlayer then return end
    if plr.Character then
        watchTorsoSignal(plr, plr.Character)
        if (revealInvis or espChams) and isCharCurrentlyInvis(plr, plr.Character) then
            watchCharInvis(plr, plr.Character)
        end
    end
    track(plr:GetAttributeChangedSignal("SPTS_Invisible"):Connect(function()
        if not ScreenGui.Parent then return end
        local char = plr.Character
        local attrInvis = plr:GetAttribute("SPTS_Invisible") ~= nil
        if char then
            if attrInvis then
                hadInvisAttr[char] = true
                if revealInvis or espChams then
                    watchCharInvis(plr, char)
                    task.delay(0.15, function()
                        if ScreenGui.Parent and plr.Parent and plr.Character == char
                            and plr:GetAttribute("SPTS_Invisible") ~= nil and (revealInvis or espChams) then
                            applyCharVisibility(plr, char)
                        end
                    end)
                end
            else
                hadInvisAttr[char] = nil
                unwatchCharInvis(char, true)
            end
        end
        if playerESP or espChams then
            task.defer(refreshESP)
        end
    end))
    track(plr.CharacterAdded:Connect(function(char)
        if not ScreenGui.Parent then return end
        watchTorsoSignal(plr, char)
        if (revealInvis or espChams) and isCharCurrentlyInvis(plr, char) then
            watchCharInvis(plr, char)
        end
        if playerESP or espChams then
            task.defer(refreshESP)
        end
        if spectateTarget and plr == targetPlayer then
            local hum = char:WaitForChild("Humanoid", 5)
            if hum and spectateTarget and ScreenGui.Parent then
                local cam = workspace.CurrentCamera
                if cam then cam.CameraSubject = hum end
            end
        end
    end))
    track(plr.CharacterRemoving:Connect(function(char)
        unwatchTorso(char)
        unwatchCharInvis(char, false)
        clearESPEntry(plr)
    end))
end

for _, plr in ipairs(Players:GetPlayers()) do
    bindPlayerHooks(plr)
end
track(Players.PlayerAdded:Connect(bindPlayerHooks))
track(Players.PlayerRemoving:Connect(function(plr)
    if plr.Character then
        unwatchTorso(plr.Character)
        unwatchCharInvis(plr.Character, false)
    end
    clearESPEntry(plr)
    if targetPlayer == plr then
        targetPlayer = nil
        TargetPlrBtn.Text = "Select..."
        if spectateTarget then
            setSpectate(false)
            refreshViewBtn()
        end
    end
end))

-- Throttled ESP/Chams update loop (sleeps completely when both OFF, 5 Hz max when ON)
task.spawn(function()
    while ScreenGui.Parent do
        if playerESP or espChams then
            refreshESP()
            task.wait(0.2)
        else
            task.wait(0.35)
        end
    end
end)
end
initUtilityModule()
