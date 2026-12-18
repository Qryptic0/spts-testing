local Players = game:GetService("Players")
if not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end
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
local autoBestBTWeight = true
local autoBestFistWeight = true
local autoConcealAura = false

local autoHitNPC = false
local tpToNPC = false
local useExtraSkills = true
local npcMaxRange = 80
local combatTargetIdx = 1

local smartBTFarm = false
local smartFarmState = "BT" -- "BT" | "BULLY" | "PS" | "FS" | "BT_SAFE"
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
local combatTargetOptions = {
    { label = "Nearest Any", spawnKey = nil },
}
for _, m in ipairs(smartFarmMobs) do
    table.insert(combatTargetOptions, { label = m.label, spawnKey = m.spawnKey })
end
local mobNameToSpawnKey = {}
for _, m in ipairs(smartFarmMobs) do
    mobNameToSpawnKey[string.lower(m.label)] = m.spawnKey
end
local smartFarmMobIdx = 1
local smartEscapePct = 15
local smartEscapePresets = { 10, 15, 20, 25, 30, 40, 50 }

local autoQuestClaim = false
local autoMainQuest = false
local mqKillSpawnKey = "1"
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

local guardHolding = false
local cfgApi = {
    toggles = {},
    btns = {},
    refreshList = nil,
    refreshZone = nil,
    setRange = nil,
    reapplyLighting = nil,
}
local extState = {
    safeEscapeEnabled = false,
    safeEscapePctIdx = 2,
    safeEscapeDestIdx = 1,
    hopOn10TLowHP = false,
    hop10THolding = false,
    hopBusy = false,
    last10THopTry = 0,
    proxGuardEnabled = false,
    proxDistIdx = 2,
    proxFilterIdx = 1,
    proxActionIdx = 1,
    hopMaxIdx = 1,
    autoExecOnHop = true,
    hopSourceIdx = 1,
    lowRender = false,
    hideClutter = false,
    hideBuildings = false,
    clearTrees = false,
    hideAttackVFX = false,
    eyeDarkMode = false,
    activeProfile = "default",
    autoLoadConfig = false,
    smartCombatLOS = true,
    smartRepositionLOS = true,
    splitAttacks = true,
    autoInvis = false,
    combatCycleEnabled = false,
    combatCycleDelayIdx = 3,
    combatCycleMobs = { ["1"] = true },
    smartFarmMobSet = { ["1"] = true },
    cycleDelayOptions = {
        { label = "5 sec",  val = 5 },
        { label = "8 sec",  val = 8 },
        { label = "10 sec", val = 10 },
        { label = "15 sec", val = 15 },
        { label = "20 sec", val = 20 },
        { label = "30 sec", val = 30 },
    },
    hopSourceOptions = {
        { label = "spts-testing (main)", url = "https://raw.githubusercontent.com/Qryptic0/spts-testing/main/spts_utility.lua" },
        { label = "spts-working (main)", url = "https://raw.githubusercontent.com/Qryptic0/spts-working/main/spts_utility.lua" },
    },
    safePctOptions = {
        { label = "25%", val = 25 },
        { label = "40%", val = 40 },
        { label = "50%", val = 50 },
        { label = "70%", val = 70 },
    },
    safeDestOptions = {
        { label = "Main SafeZone",    kind = "mapDeco",  name = "SafeZoneEffectPart", yOff = 5, fallback = CFrame.new(445, 251, 882) },
        { label = "Sky Spawn (Safe)", kind = "mapChild", name = "SpawnLocation",      yOff = 5, fallback = CFrame.new(342, 1780, 855) },
    },
    proxDistOptions = {
        { label = "80 studs",  val = 80 },
        { label = "120 studs", val = 120 },
        { label = "200 studs", val = 200 },
        { label = "350 studs", val = 350 },
    },
    proxFilterOptions = {
        { label = "All Players",     mode = "all" },
        { label = "Invis / Hostile", mode = "hostile" },
        { label = "Invis Only",      mode = "invis" },
    },
    proxActionOptions = {
        { label = "SafeZone + Wait",  mode = "wait" },
        { label = "SafeZone + Pause", mode = "pause" },
        { label = "Smart Server Hop", mode = "hop" },
    },
    hopMaxOptions = {
        { label = "1 Player Only",      maxPlr = 1 },
        { label = "<= 2 Players",       maxPlr = 2 },
        { label = "<= 4 Players",       maxPlr = 4 },
        { label = "Smallest Available", maxPlr = 999 },
    },
    autoPopHopEnabled = false,
    autoPopMax = 1,
    autoPopLastTry = 0,
    respawnDelay = 0,
    startedAt = tick(),
    failsafeEnabled = true,
    cpuSaverEnabled = false,
    remotePaused = false,
    stopOnGoal = false,
    goalUserSet = false,
    smartFarmSwapTools = true,
    smartHealModeIdx = 1,
    mqBTActive = false,
    healPhaseOptions = {
        { label = "Mobs (Default)",     mode = "mobs",    state = "BULLY" },
        { label = "PS Zone (Meditate)", mode = "ps",      state = "PS" },
        { label = "FS Zone (Train)",    mode = "fs",      state = "FS" },
        { label = "Safe BT Zone",       mode = "bt_safe", state = "BT_SAFE" },
    },
    smartBTAuto = false,
    smartProbe = nil,
    lastGoalAlert = nil,
    goalPendingTag = nil,
    goalReachedAt = nil,
    goalMsgUntil = 0,
    liveTelemetry = {},
    discord = {
        webhookUrl = "",
        botToken = "",
        channelId = "",
        allowedUserId = "",
        reportEnabled = false,
        remoteEnabled = false,
        alertsEnabled = true,
        liveEdit = false,
        intervalIdx = 2,
        liveMsgId = nil,
        compactMode = false,
        hideIdleStats = true,
        showIntervalGains = true,
        goalAlerts = true,
        showPreview = true,
    },
    discordIntervals = {
        { label = "1 min",  sec = 60 },
        { label = "5 min",  sec = 300 },
        { label = "15 min", sec = 900 },
        { label = "30 min", sec = 1800 },
    },
    fn = {},
}

extState.arb = {
    P0 = 0, P1 = 10, P2 = 20, P3 = 30, P4 = 40, P5 = 50, P6 = 60,
    move = { prio = 999, owner = nil, exp = 0, gen = 0 },
    tool = { prio = 999, owner = nil, exp = 0, gen = 0 },
    suspendUntil = 0,
    suspendReason = nil,
}
function extState.arb:isSuspended()
    return extState.remotePaused == true or tick() < (self.suspendUntil or 0)
end
function extState.arb:suspend(sec, reason)
    self.suspendUntil = math.max(self.suspendUntil or 0, tick() + (sec or 2.0))
    self.suspendReason = reason
    self.move.prio, self.move.owner, self.move.exp = 999, nil, 0
    self.tool.prio, self.tool.owner, self.tool.exp = 999, nil, 0
    self.move.gen += 1
    self.tool.gen += 1
    zoneGeneration += 1
end
function extState.arb:canUse(chan, prio, owner)
    if prio > 0 and self:isSuspended() then return false end
    if prio > 10 and (guardHolding or extState.hop10THolding) then return false end
    local s = self[chan]
    if not s then return true end
    if tick() >= s.exp or s.owner == nil or s.owner == owner then return true end
    return prio <= s.prio
end
function extState.arb:claim(chan, prio, owner, ttl)
    if not self:canUse(chan, prio, owner) then return false end
    local s = self[chan]
    if not s then return true end
    if s.owner ~= owner then
        s.gen += 1
    end
    s.prio = prio
    s.owner = owner
    s.exp = tick() + (ttl or 2.0)
    return true
end
function extState.arb:release(chan, owner)
    local s = self[chan]
    if s and (owner == nil or s.owner == owner) then
        s.prio, s.owner, s.exp = 999, nil, 0
    end
end
function extState.arb:preempt(prio, owner, ttl)
    local now = tick()
    local exp = now + (ttl or 2.5)
    for _, chan in ipairs({ "move", "tool" }) do
        local s = self[chan]
        if s.owner ~= owner then s.gen += 1 end
        s.prio, s.owner, s.exp = prio, owner, exp
    end
    zoneGeneration += 1
end

local TP_DELAY = 1.5
local TRAIN_DELAY = 0.2
local SKILL_DELAY = 0.08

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

local function fmtRateVal(n)
    if not n or n <= 0 then return "0" end
    if n < 1 then
        return (string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", ""))
    elseif n < 100 then
        return (string.format("%.1f", n):gsub("%.0$", ""))
    elseif n < 1000 then
        return tostring(math.floor(n + 0.5))
    end
    return fmtNum(n)
end

local function fmtStatLine(paddedLabel, curVal, perSecRate)
    local r = perSecRate or 0
    return string.format("%s%s (+%s/s | %s/hr)", paddedLabel, fmtNum(curVal), fmtRateVal(r), fmtRateVal(r * 3600))
end

local function parseNum(str)
    if not str then return nil end
    str = str:gsub("[%s,]+", "")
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

-- === ROLLING 60S STAT TRACKER ===
local statSamples = { BT = {}, FS = {}, PS = {}, MS = {}, JF = {}, TOK = {}, SHD = {}, MQ = {} }
local lastShardSample = nil
local shardCumGain = 0
local function recordStat(key, val)
    local tbl = statSamples[key]
    local now = tick()
    table.insert(tbl, { t = now, v = val })
    while tbl[1] and (now - tbl[1].t) > 60 do
        table.remove(tbl, 1)
    end
end

local function getRate(key, minSpan, smooth)
    local tbl = statSamples[key]
    local n = #tbl
    if n < 2 then return 0, 0 end
    local dt = tbl[n].t - tbl[1].t
    if dt < (minSpan or 1) then return 0, dt end
    local rawGain = math.max(0, tbl[n].v - tbl[1].v)
    if not smooth or n < 5 or rawGain <= 0 then
        return rawGain / dt, dt
    end
    local pos = {}
    for i = 2, n do
        local dv = tbl[i].v - tbl[i - 1].v
        if dv > 0 then pos[#pos + 1] = dv end
    end
    if #pos < 2 then
        return (dt >= 15) and (rawGain / dt) or 0, dt
    end
    table.sort(pos)
    local cap = pos[math.ceil(#pos * 0.5)] * 6
    local cleanGain = 0
    for i = 1, #pos do
        cleanGain += math.min(pos[i], cap)
    end
    return cleanGain / dt, dt
end

-- === UI CLEANUP & SETUP ===
local globalEnv = (type(getgenv) == "function" and getgenv()) or _G
if type(globalEnv._SPTS_Utility_Teardown) == "function" then
    pcall(globalEnv._SPTS_Utility_Teardown)
    globalEnv._SPTS_Utility_Teardown = nil
end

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

local isTornDown = false
local teardownAll = nil

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "WaypointUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = pGui
track(ScreenGui.Destroying:Connect(function()
    if teardownAll then teardownAll() end
end))

local function tween(obj, props, dur)
    TweenService:Create(obj, TweenInfo.new(dur or 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props):Play()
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
local WIN_W, WIN_H = 684, 512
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
DropdownPanel.ClipsDescendants = true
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

do
    local tip = Instance.new("TextLabel")
    tip.Name = "RowTooltip"
    tip.AutomaticSize = Enum.AutomaticSize.Y
    tip.Size = UDim2.fromOffset(300, 0)
    tip.BackgroundColor3 = THEME.GroupBg
    tip.BorderSizePixel = 0
    tip.TextColor3 = THEME.TextPrimary
    tip.Font = Enum.Font.BuilderSans
    tip.TextSize = 12
    tip.TextWrapped = true
    tip.TextXAlignment = Enum.TextXAlignment.Left
    tip.ZIndex = 30
    tip.Visible = false
    tip.Parent = ScreenGui
    addCorner(tip, 6)
    addStroke(tip, THEME.Border, 1, THEME.BorderAlpha)
    addPad(tip, 6, 9, 6, 9)
    local owner = nil
    cfgApi.showTip = function(lbl)
        owner = lbl
        tip.Text = lbl.Text
        local gp = ScreenGui.AbsolutePosition
        local w = math.max(220, math.min(320, lbl.AbsoluteSize.X))
        tip.Size = UDim2.fromOffset(w, 0)
        local x = math.clamp(lbl.AbsolutePosition.X - gp.X, 4, ScreenGui.AbsoluteSize.X - w - 4)
        tip.Position = UDim2.fromOffset(x, lbl.AbsolutePosition.Y - gp.Y + lbl.AbsoluteSize.Y + 4)
        tip.Visible = true
    end
    cfgApi.hideTip = function(lbl)
        if lbl == nil or owner == lbl then
            owner = nil
            tip.Visible = false
        end
    end
end

local activeDropdownBtn = nil
local function closeDropdown()
    if cfgApi.hideTip then cfgApi.hideTip() end
    DropdownBackdrop.Visible = false
    DropdownPanel.Visible = false
    activeDropdownBtn = nil
end

DropdownBackdrop.Activated:Connect(closeDropdown)

local function openDropdown(anchorBtn, options, isSelectedFn, onSelect, minWidth, multiMode)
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

        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 6, 0, 6)
        dot.Position = UDim2.new(1, 6, 0.5, -3)
        dot.BackgroundColor3 = THEME.ToggleOn
        dot.BorderSizePixel = 0
        dot.ZIndex = 24
        dot.Visible = isSel
        dot.Parent = itemBtn
        addCorner(dot, 3)

        itemBtn.MouseEnter:Connect(function()
            tween(itemBtn, { BackgroundColor3 = THEME.RowHover, BackgroundTransparency = 0.1, TextColor3 = THEME.TextPrimary }, 0.08)
        end)
        itemBtn.MouseLeave:Connect(function()
            local curSel = isSelectedFn and isSelectedFn(i, opt) or false
            tween(itemBtn, {
                BackgroundColor3 = curSel and THEME.PillBg or THEME.GroupBg,
                BackgroundTransparency = curSel and 0.15 or 1,
                TextColor3 = curSel and THEME.TextPrimary or THEME.TextSecondary,
            }, 0.08)
        end)
        itemBtn.Activated:Connect(function()
            if multiMode then
                onSelect(i, opt)
                local curSel = isSelectedFn and isSelectedFn(i, opt) or false
                dot.Visible = curSel
                itemBtn.BackgroundColor3 = curSel and THEME.PillBg or THEME.GroupBg
                itemBtn.BackgroundTransparency = curSel and 0.15 or 1
                itemBtn.TextColor3 = curSel and THEME.TextPrimary or THEME.TextSecondary
            else
                closeDropdown()
                onSelect(i, opt)
            end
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
    -- Grow-open animation (opens upward when flipped above the anchor)
    local openUp = ay < anchorBtn.AbsolutePosition.Y
    local finalX, finalY = math.floor(ax - guiPos.X), math.floor(ay - guiPos.Y)
    DropdownPanel.Size = UDim2.fromOffset(math.floor(menuW), 0)
    DropdownPanel.Position = UDim2.fromOffset(finalX, openUp and (finalY + math.floor(menuH)) or finalY)
    DropdownBackdrop.Visible = true
    DropdownPanel.Visible = true
    tween(DropdownPanel, {
        Size = UDim2.fromOffset(math.floor(menuW), math.floor(menuH)),
        Position = UDim2.fromOffset(finalX, finalY),
    }, 0.12)
end

-- RightShift hides/shows cleanly while keeping everything running (quick scale pop, no CanvasGroup cost)
do
    local rootScale = Instance.new("UIScale")
    rootScale.Parent = Root
    cfgApi.rootScale = rootScale
    cfgApi.setHubVisible = function(show)
        closeDropdown()
        if show then
            rootScale.Scale = 0.94
            Root.Visible = true
            tween(rootScale, { Scale = 1 }, 0.16)
        else
            Root.Visible = false
            rootScale.Scale = 1
        end
    end
end
track(UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        cfgApi.setHubVisible(not Root.Visible)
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
    -- Mouse drag follows the cursor every rendered frame (RenderStepped) instead of
    -- waiting for input events, so it moves at the game's full FPS. Touch uses events.
    local draggingWin, dragStart, startPos, dragConn, dragTouch = false, nil, nil, nil, false
    local function placeAt(delta)
        local vp = ScreenGui.AbsoluteSize
        local w = Root.AbsoluteSize.X
        local nx = math.clamp(startPos.X.Offset + math.floor(delta.X + 0.5), 80 - w, math.max(0, vp.X - 80))
        local ny = math.clamp(startPos.Y.Offset + math.floor(delta.Y + 0.5), 0, math.max(0, vp.Y - 52))
        Root.Position = UDim2.fromOffset(nx, ny)
    end
    local function stopDrag()
        draggingWin = false
        if dragConn then dragConn:Disconnect() dragConn = nil end
    end
    cfgApi.stopWinDrag = stopDrag
    Header.InputBegan:Connect(function(inp)
        if cfgApi.winMaximized then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            closeDropdown()
            stopDrag()
            draggingWin, dragTouch = true, false
            dragStart = UserInputService:GetMouseLocation()
            startPos = Root.Position
            dragConn = game:GetService("RunService").RenderStepped:Connect(function()
                if not draggingWin then return end
                placeAt(UserInputService:GetMouseLocation() - dragStart)
            end)
        elseif inp.UserInputType == Enum.UserInputType.Touch then
            closeDropdown()
            stopDrag()
            draggingWin, dragTouch = true, true
            dragStart = inp.Position
            startPos = Root.Position
        end
    end)
    track(UserInputService.InputChanged:Connect(function(inp)
        if draggingWin and dragTouch and inp.UserInputType == Enum.UserInputType.Touch then
            placeAt(inp.Position - dragStart)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if draggingWin and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
            stopDrag()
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
CloseBtn.Text = "X"
CloseBtn.TextColor3 = THEME.TextSecondary
CloseBtn.Font = Enum.Font.BuilderSansMedium
CloseBtn.TextSize = 15
CloseBtn.AutoButtonColor = false
CloseBtn.Parent = Header
addCorner(CloseBtn, 7)

do -- minimize + maximize buttons (scoped: no new top-level locals)
    local function winBtn(xOff)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 30, 0, 30)
        b.Position = UDim2.new(1, xOff, 0.5, -15)
        b.BackgroundColor3 = THEME.PillBg
        b.BackgroundTransparency = 1
        b.Text = ""
        b.AutoButtonColor = false
        b.Parent = Header
        addCorner(b, 7)
        return b
    end

    -- Minimize: a short horizontal line
    local MinBtn = winBtn(-108)
    MinBtn.Name = "MinBtn"
    local minLine = Instance.new("Frame")
    minLine.AnchorPoint = Vector2.new(0.5, 0.5)
    minLine.Position = UDim2.fromScale(0.5, 0.5)
    minLine.Size = UDim2.fromOffset(11, 1)
    minLine.BackgroundColor3 = THEME.TextSecondary
    minLine.BorderSizePixel = 0
    minLine.Parent = MinBtn

    -- Maximize: a small outlined square
    local MaxBtn = winBtn(-74)
    MaxBtn.Name = "MaxBtn"
    local maxBox = Instance.new("Frame")
    maxBox.AnchorPoint = Vector2.new(0.5, 0.5)
    maxBox.Position = UDim2.fromScale(0.5, 0.5)
    maxBox.Size = UDim2.fromOffset(10, 10)
    maxBox.BackgroundTransparency = 1
    maxBox.Parent = MaxBtn
    local maxStroke = addStroke(maxBox, THEME.TextSecondary, 1)
    if maxStroke then maxStroke.Transparency = 0 end

    local function hover(btn, on)
        tween(btn, { BackgroundTransparency = on and 0.25 or 1 })
        local col = on and THEME.TextPrimary or THEME.TextSecondary
        if btn == MinBtn then tween(minLine, { BackgroundColor3 = col }) end
        if btn == MaxBtn and maxStroke then tween(maxStroke, { Color = col }) end
    end
    for _, btn in ipairs({ MinBtn, MaxBtn }) do
        btn.MouseEnter:Connect(function() hover(btn, true) end)
        btn.MouseLeave:Connect(function() hover(btn, false) end)
    end

    MinBtn.Activated:Connect(function()
        if cfgApi.setHubVisible then cfgApi.setHubVisible(false) end
    end)

    -- Maximize toggles between the normal window and ~88% of the screen (capped), animated.
    local restorePos = nil
    local function toggleMax()
        closeDropdown()
        if cfgApi.stopWinDrag then cfgApi.stopWinDrag() end
        local vp = ScreenGui.AbsoluteSize
        if not cfgApi.winMaximized then
            restorePos = Root.Position
            local w = math.floor(math.clamp(vp.X * 0.88, WIN_W, 1400))
            local h = math.floor(math.clamp(vp.Y * 0.88, WIN_H, 900))
            cfgApi.winMaximized = true
            tween(Root, {
                Size = UDim2.fromOffset(w, h),
                Position = UDim2.fromOffset(math.floor((vp.X - w) / 2), math.floor((vp.Y - h) / 2)),
            }, 0.22)
            maxBox.Size = UDim2.fromOffset(9, 9)
        else
            cfgApi.winMaximized = false
            local rp = restorePos or UDim2.fromOffset(math.floor((vp.X - WIN_W) / 2), math.floor((vp.Y - WIN_H) / 2))
            tween(Root, { Size = UDim2.fromOffset(WIN_W, WIN_H), Position = rp }, 0.22)
            maxBox.Size = UDim2.fromOffset(10, 10)
        end
    end
    MaxBtn.Activated:Connect(toggleMax)
    -- Double-click the header also toggles maximize, like a desktop window
    local lastClick = 0
    Header.InputBegan:Connect(function(inp)
        if inp.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local now = tick()
        if now - lastClick < 0.3 then
            lastClick = 0
            toggleMax()
        else
            lastClick = now
        end
    end)
end

CloseBtn.MouseEnter:Connect(function() tween(CloseBtn, { BackgroundTransparency = 0.25, TextColor3 = THEME.DangerText }) end)
CloseBtn.MouseLeave:Connect(function()
    if tick() < (CloseBtn:GetAttribute("ArmedUntil") or 0) then return end
    tween(CloseBtn, { BackgroundTransparency = 1, TextColor3 = THEME.TextSecondary })
end)

-- Left Sidebar (transparent over translucent shell)
local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 154, 1, -52)
Sidebar.Position = UDim2.new(0, 0, 0, 52)
Sidebar.BackgroundTransparency = 1
Sidebar.Parent = Window

local SideList = Instance.new("ScrollingFrame")
SideList.Size = UDim2.new(1, 0, 1, -48)
SideList.BackgroundTransparency = 1
SideList.BorderSizePixel = 0
SideList.AutomaticCanvasSize = Enum.AutomaticSize.Y
SideList.CanvasSize = UDim2.new(0, 0, 0, 0)
SideList.ScrollBarThickness = 2
SideList.ScrollBarImageColor3 = THEME.ScrollBar
SideList.Parent = Sidebar
addPad(SideList, 6, 10, 8, 12)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 3)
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
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 22)
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = order
    btn.Parent = SideList

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -18, 1, 0)
    lbl.Position = UDim2.new(0, 6, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = THEME.TextMuted
    lbl.Font = Enum.Font.BuilderSansBold
    lbl.TextSize = 11
    lbl.Parent = btn

    local chev = Instance.new("TextLabel")
    chev.Size = UDim2.new(0, 14, 1, 0)
    chev.Position = UDim2.new(1, -16, 0, 0)
    chev.BackgroundTransparency = 1
    chev.Text = "^"
    chev.TextColor3 = THEME.TextMuted
    chev.Font = Enum.Font.BuilderSansMedium
    chev.TextSize = 10
    chev.Parent = btn

    local catObj = { items = {}, expanded = true }
    btn.Activated:Connect(function()
        catObj.expanded = not catObj.expanded
        tween(chev, { Rotation = catObj.expanded and 0 or 180 }, 0.15)
        for _, tabBtn in ipairs(catObj.items) do
            tabBtn.Visible = catObj.expanded
        end
    end)
    return catObj
end

local function selectTab(tabObj)
    closeDropdown()
    activeTab = tabObj
    for _, t in ipairs(tabs) do
        local isSel = (t == tabObj)
        if isSel and not t.page.Visible then
            t.page.Position = UDim2.fromOffset(0, 8)
            t.page.Visible = true
            tween(t.page, { Position = UDim2.fromOffset(0, 0) }, 0.16)
        else
            t.page.Visible = isSel
        end
        tween(t.btn, {
            BackgroundColor3 = isSel and THEME.PillBg or THEME.ShellBg,
            BackgroundTransparency = isSel and 0.12 or 1,
        }, 0.14)
        tween(t.label, { TextColor3 = isSel and THEME.TextPrimary or THEME.TextSecondary }, 0.14)
        t.stroke.Transparency = 1
    end
    if extState.fn.refreshDiscordUI and tabObj and tabObj.label and tabObj.label.Text == "Settings" then
        extState.fn.refreshDiscordUI()
    end
end

local function createTab(name, order, catObj)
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
    if catObj and type(catObj.items) == "table" then
        table.insert(catObj.items, btn)
    end

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -16, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = THEME.TextSecondary
    lbl.Font = Enum.Font.BuilderSansMedium
    lbl.TextSize = 14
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
    addPad(page, 10, 12, 10, 12)
    page:GetPropertyChangedSignal("CanvasPosition"):Connect(closeDropdown)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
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

local function createGroup(parent, order, headerTitle, defaultExpanded)
    local group = Instance.new("Frame")
    group.Size = UDim2.new(1, 0, 0, 0)
    group.AutomaticSize = Enum.AutomaticSize.Y
    group.BackgroundColor3 = THEME.GroupBg
    group.BorderSizePixel = 0
    group.LayoutOrder = order
    group.Parent = parent
    addCorner(group, 11)
    addStroke(group, THEME.BorderSoft, 1)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 0)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = group

    local itemCount = 0
    local headerBtn = nil
    local headerDiv = nil
    local expanded = (defaultExpanded ~= false)

    local function syncExpandedState()
        for _, ch in ipairs(group:GetChildren()) do
            if ch:IsA("GuiObject") and ch ~= headerBtn then
                ch.Visible = expanded
            end
        end
    end

    if headerTitle and headerTitle ~= "" then
        headerBtn = Instance.new("TextButton")
        headerBtn.Size = UDim2.new(1, 0, 0, 34)
        headerBtn.BackgroundColor3 = THEME.PillBg
        headerBtn.BackgroundTransparency = 1
        headerBtn.Text = ""
        headerBtn.AutoButtonColor = false
        headerBtn.LayoutOrder = 0
        headerBtn.Parent = group
        addCorner(headerBtn, 11)

        local hLbl = Instance.new("TextLabel")
        hLbl.Size = UDim2.new(1, -40, 1, 0)
        hLbl.Position = UDim2.new(0, 14, 0, 0)
        hLbl.BackgroundTransparency = 1
        hLbl.Text = headerTitle
        hLbl.TextXAlignment = Enum.TextXAlignment.Left
        hLbl.TextColor3 = THEME.TextMuted
        hLbl.Font = Enum.Font.BuilderSansBold
        hLbl.TextSize = 12
        hLbl.Parent = headerBtn

        local chev = Instance.new("TextLabel")
        chev.Size = UDim2.new(0, 16, 1, 0)
        chev.Position = UDim2.new(1, -24, 0, 0)
        chev.BackgroundTransparency = 1
        chev.Text = "^"
        chev.Rotation = expanded and 0 or 180
        chev.TextColor3 = THEME.TextMuted
        chev.Font = Enum.Font.BuilderSansMedium
        chev.TextSize = 11
        chev.Parent = headerBtn

        headerBtn.Activated:Connect(function()
            closeDropdown()
            expanded = not expanded
            tween(chev, { Rotation = expanded and 0 or 180 }, 0.15)
            syncExpandedState()
        end)
        headerBtn.MouseEnter:Connect(function()
            tween(hLbl, { TextColor3 = THEME.TextPrimary }, 0.12)
            tween(chev, { TextColor3 = THEME.TextPrimary }, 0.12)
        end)
        headerBtn.MouseLeave:Connect(function()
            tween(hLbl, { TextColor3 = THEME.TextMuted }, 0.12)
            tween(chev, { TextColor3 = THEME.TextMuted }, 0.12)
        end)
    end

    local function nextOrder(skipDivider)
        if itemCount > 0 and not skipDivider then
            itemCount += 1
            local divWrap = Instance.new("Frame")
            divWrap.Size = UDim2.new(1, 0, 0, 1)
            divWrap.BackgroundTransparency = 1
            divWrap.LayoutOrder = itemCount
            divWrap.Visible = expanded
            divWrap.Parent = group

            local div = Instance.new("Frame")
            div.Size = UDim2.new(1, -24, 0, 1)
            div.Position = UDim2.new(0, 12, 0, 0)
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
        local h = height
        if not h then
            h = desc and 54 or 42
        elseif h == 58 or h == 50 or h == 48 then
            h = 54
        elseif h == 44 then
            h = 42
        end
        -- Minimum height h; grows when the description wraps onto more lines
        row.Size = UDim2.new(1, 0, 0, h)
        row.AutomaticSize = Enum.AutomaticSize.Y
        row.BackgroundTransparency = 1
        row.LayoutOrder = nextOrder()
        row.Visible = expanded
        row.Parent = group

        local textCol = Instance.new("Frame")
        textCol.Name = "TextCol"
        textCol.BackgroundTransparency = 1
        textCol.Position = UDim2.fromOffset(14, 0)
        textCol.Size = UDim2.new(1, -(rightPad + 22), 0, h)
        textCol.AutomaticSize = Enum.AutomaticSize.Y
        textCol.Parent = row
        addPad(textCol, 9, 0, 10, 0)
        local tcl = Instance.new("UIListLayout")
        tcl.SortOrder = Enum.SortOrder.LayoutOrder
        tcl.VerticalAlignment = Enum.VerticalAlignment.Center
        tcl.Padding = UDim.new(0, 2)
        tcl.Parent = textCol

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, 0, 0, 18)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.TextColor3 = THEME.TextPrimary
        tLbl.Font = Enum.Font.BuilderSansBold
        tLbl.TextSize = 14
        tLbl.TextTruncate = Enum.TextTruncate.AtEnd
        tLbl.LayoutOrder = 1
        tLbl.Parent = textCol

        if desc then
            local dLbl = Instance.new("TextLabel")
            dLbl.Size = UDim2.new(1, 0, 0, 0)
            dLbl.AutomaticSize = Enum.AutomaticSize.Y
            dLbl.BackgroundTransparency = 1
            dLbl.Text = desc
            dLbl.TextXAlignment = Enum.TextXAlignment.Left
            dLbl.TextYAlignment = Enum.TextYAlignment.Top
            dLbl.TextWrapped = true
            dLbl.TextColor3 = THEME.TextSecondary
            dLbl.Font = Enum.Font.BuilderSans
            dLbl.TextSize = 12
            dLbl.LayoutOrder = 2
            dLbl.Parent = textCol
        end
        return row
    end

    return {
        frame = group,
        nextOrder = nextOrder,
        makeRowBase = makeRowBase,
        setExpanded = function(v)
            expanded = v == true
            syncExpandedState()
        end,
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

local function createToggle(groupObj, title, desc, defaultVal, onChanged, cfgKey)
    local row = groupObj.makeRowBase(title, desc, 72)

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, -8, 1, -4)
    hit.Position = UDim2.fromOffset(4, 2)
    hit.BackgroundColor3 = THEME.RowHover
    hit.BackgroundTransparency = 1
    hit.AutoButtonColor = false
    hit.Text = ""
    hit.Parent = row
    addCorner(hit, 7)
    hit.MouseEnter:Connect(function() tween(hit, { BackgroundTransparency = 0.45 }, 0.1) end)
    hit.MouseLeave:Connect(function() tween(hit, { BackgroundTransparency = 1 }, 0.12) end)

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

    local obj = {
        set = setVisual,
        setAndApply = function(val)
            if state ~= val then
                setVisual(val)
                onChanged(val)
            else
                setVisual(val)
            end
        end,
        row = row,
    }
    if cfgKey then
        cfgApi.toggles[cfgKey] = obj
    end
    return obj
end

-- === FORWARD DECLARATIONS FOR UI CALLBACKS ===
local equipBestWeight, applyMeditation, stopActiveZoneTools, stopSoulAttackNPC, tpTo
local setRevealInvis, setPlayerESP, setEspChams, refreshESP, refreshAllWatchedInvis, setFullbright, setNoFogBlur, setUnlockZoom, setCtrlClickTP, setNoclip, setSpectate, resolveMapLocCFrame, cleanupUtility

-- === SIDEBAR NAVIGATION & 9 TABS ===
local pageTraining, pageZones, pageCombat, pageWaypoints, pageEscape, pageUtility, pageStats, pagePerf, pageSettings
do
    local cat = addNavCategory("Main", 1)
    pageTraining  = createTab("Training", 2, cat)
    pageZones     = createTab("Zones & Farm", 3, cat)
    pageCombat    = createTab("Combat", 4, cat)

    cat = addNavCategory("World", 5)
    pageWaypoints = createTab("Waypoints", 6, cat)
    pageEscape    = createTab("Safe Escape", 7, cat)
    pageUtility   = createTab("Utility", 8, cat)

    cat = addNavCategory("Misc", 9)
    pageStats     = createTab("Stats & ETA", 10, cat)
    pagePerf      = createTab("Performance", 11, cat)
    pageSettings  = createTab("Settings", 12, cat)
end

selectTab(tabs[1])

-- === TAB 1: WAYPOINTS ===
local wpGroup = createGroup(pageWaypoints, 1, "Saved Waypoints", true)
local wpHeaderRow = wpGroup.makeRowBase("Waypoints", "Save coordinates and teleport anytime.", 156, 50)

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
createToggle(wpMoveGroup, "Auto Cycle Waypoints", "Automatically teleport through saved points.", autoTP, function(v) autoTP = v end, "autoTP")
createToggle(wpMoveGroup, "Auto Fly on Teleport", "Engage built-in flight when teleporting.", autoFly, function(v) autoFly = v end, "autoFly")
createToggle(wpMoveGroup, "Auto Respawn", "Press Play automatically on IntroGui after death.", autoRespawn, function(v) autoRespawn = v end, "autoRespawn")
;(function()
    local function fmtRespawnLabel(sec)
        return (sec <= 0) and "Instant (0s)" or (tostring(sec) .. "s")
    end
    local rRow = wpMoveGroup.makeRowBase("Respawn Delay", "Wait time on death/IntroGui before respawning (0s - 300s).", 148, 50)
    local RespawnBtn = createDropdownPill(rRow, UDim2.new(0, 128, 0, 30), UDim2.new(1, -142, 0.5, -15), fmtRespawnLabel(extState.respawnDelay))
    cfgApi.btns.RespawnBtn = RespawnBtn
    local RespawnInput = Instance.new("TextBox")
    RespawnInput.Size = UDim2.new(0, 128, 0, 30)
    RespawnInput.Position = UDim2.new(1, -142, 0.5, -15)
    RespawnInput.BackgroundColor3 = THEME.InputBg
    RespawnInput.Text = tostring(extState.respawnDelay)
    RespawnInput.PlaceholderText = "Sec (0-300)"
    RespawnInput.TextColor3 = THEME.TextPrimary
    RespawnInput.Font = Enum.Font.BuilderSansMedium
    RespawnInput.TextSize = 12
    RespawnInput.Visible = false
    RespawnInput.ClearTextOnFocus = true
    RespawnInput.Parent = rRow
    addCorner(RespawnInput, 7)
    addStroke(RespawnInput, THEME.SliderBlue, 1, 0)

    extState.fn.setRespawnDelay = function(sec)
        local num = tonumber(sec)
        if not num then return nil end
        extState.respawnDelay = math.clamp(math.floor(num), 0, 300)
        RespawnBtn.Text = fmtRespawnLabel(extState.respawnDelay)
        return extState.respawnDelay
    end

    local rMenu = {}
    for _, s in ipairs({ 0, 5, 10, 15, 20, 30, 45, 60 }) do
        table.insert(rMenu, { label = fmtRespawnLabel(s), val = s })
    end
    table.insert(rMenu, { label = "Custom sec...", custom = true })

    RespawnBtn.Activated:Connect(function()
        openDropdown(RespawnBtn, rMenu, function(_, opt)
            return not opt.custom and opt.val == extState.respawnDelay
        end, function(_, opt)
            if opt.custom then
                RespawnInput.Text = tostring(extState.respawnDelay)
                RespawnInput.Visible = true
                RespawnBtn.Visible = false
                RespawnInput:CaptureFocus()
            else
                extState.fn.setRespawnDelay(opt.val)
            end
        end, 138)
    end)

    RespawnInput.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            local cleaned = (RespawnInput.Text or ""):gsub("[^%d]", "")
            extState.fn.setRespawnDelay(cleaned)
        end
        RespawnInput.Visible = false
        RespawnBtn.Visible = true
    end)
end)()
createToggle(wpMoveGroup, "Teleport Back on Death", "Return to death spot after respawning.", tpBackOnRespawn, function(v) tpBackOnRespawn = v end, "tpBackOnRespawn")
-- Anti-Idle Protection is always ON (LocalPlayer.Idled listener); no UI toggle.

-- === TAB 2: TRAINING ===
local trainAutoGroup = createGroup(pageTraining, 1, "Auto Training", true)
createToggle(trainAutoGroup, "Auto Movement Speed", "Fires Add_MS_Request continuously.", autoMS, function(v) autoMS = v end, "autoMS")
createToggle(trainAutoGroup, "Auto Jump Force", "Fires Add_JF_Request continuously.", autoJF, function(v) autoJF = v end, "autoJF")
local medToggle = createToggle(trainAutoGroup, "Auto Meditate (Psychic)", "Equips Meditate and syncs Meditation_Request.", autoMed, function(v)
    autoMed = v
    task.spawn(applyMeditation, v)
end, "autoMed")
createToggle(trainAutoGroup, "Auto Best Gear/Weights", "Equips best Weight (MS/JF), BT Chains & Dumbbell you own.", autoBestWeight, function(v)
    autoBestWeight = v
    autoBestBTWeight = v
    autoBestFistWeight = v
    if v then task.spawn(equipBestWeight) end
end, "autoBestWeight")

local trainSummaryGroup = createGroup(pageTraining, 2, "Live Training Summary & Zone ETA", true)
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
TrainStatsBox.Text = "MS: -- (+--/s)  |  JF: -- (+--/s)\nLeg Weight: Tier --/--  |  Next: ---\nBT Chain: --  |  Dumbbell: --  |  Meditate: --\nNext Zones ETA: loading..."
TrainStatsBox.TextXAlignment = Enum.TextXAlignment.Left
TrainStatsBox.TextYAlignment = Enum.TextYAlignment.Top
TrainStatsBox.TextWrapped = true
TrainStatsBox.TextColor3 = THEME.TextSecondary
TrainStatsBox.Font = Enum.Font.BuilderSansMedium
TrainStatsBox.TextSize = 12
TrainStatsBox.Parent = trainReadoutWrap

-- === TAB 3: ZONES & FARM ===
local questGroup = createGroup(pageZones, 1, "Quests & Rewards", true)
createToggle(questGroup, "Auto Main Quest", "Auto trains required stats, kills Bullies & turns in.", autoMainQuest, function(v)
    autoMainQuest = v
    if not v then
        extState.mqBTActive = false
        if not smartBTFarm then
            smartFarmState = "BT"
            extState.smartProbe = nil
            extState.smartSafeBTPlan = nil
        end
        if activeZoneStat ~= "PS" then stopActiveZoneTools("PS") end
        if activeZoneStat ~= "FS" then stopActiveZoneTools("FS") end
        if activeZoneStat ~= "BT" then stopActiveZoneTools("BT") end
    end
end, "autoMainQuest")
createToggle(questGroup, "Auto Claim Quests", "Claims finished Daily, Weekly & Main quests.", autoQuestClaim, function(v) autoQuestClaim = v end, "autoQuestClaim")

do
    local rewardRow = questGroup.makeRowBase("Compendium & Gear", "Claim unlocked item/set rewards & equip best armor.", 196, 58)
    local ClaimCompBtn = createPillBtn(rewardRow, UDim2.new(0, 84, 0, 30), UDim2.new(1, -184, 0.5, -15), "Claim All", THEME.SuccessTintBg)
    ClaimCompBtn.TextColor3 = THEME.SuccessText
    local ccSt = ClaimCompBtn:FindFirstChildOfClass("UIStroke")
    if ccSt then ccSt.Color = THEME.SuccessTintBorder; ccSt.Transparency = 0 end
    local BestGearBtn = createPillBtn(rewardRow, UDim2.new(0, 80, 0, 30), UDim2.new(1, -94, 0.5, -15), "Best Gear", THEME.AccentZone)
    local bgSt = BestGearBtn:FindFirstChildOfClass("UIStroke")
    if bgSt then bgSt.Color = THEME.AccentZoneBorder; bgSt.Transparency = 0 end
    cfgApi.btns.ClaimCompBtn = ClaimCompBtn
    cfgApi.btns.BestGearBtn = BestGearBtn
end

local zoneGroup = createGroup(pageZones, 2, "Zone Lock & Quest Status", true)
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

local farmGroup = createGroup(pageZones, 3, "BT + Mob Farm & 10T Hop", true)
createToggle(farmGroup, "BT + Mob Farm", "Trains BT until Escape HP%, then runs selected Heal Phase to 100% HP.", smartBTFarm, function(v)
    smartBTFarm = v
    smartFarmState = "BT"
    extState.smartProbe = nil
    extState.smartSafeBTPlan = nil
    if not v and not activeZoneStat then
        stopActiveZoneTools("BT")
        stopActiveZoneTools("FS")
        stopActiveZoneTools("PS")
    end
end, "smartBTFarm")
createToggle(farmGroup, "Super Smart BT (Auto Zone)", "Picks the highest BT zone your MaxHP & Chains can survive.", extState.smartBTAuto, function(v)
    extState.smartBTAuto = v
    extState.smartProbe = nil
    if v and smartBTFarm then
        smartFarmState = "BT"
    end
end, "smartBTAuto")
-- Swap Chain / Dumbbell is always ON (extState.smartFarmSwapTools = true); no UI toggle.
createToggle(farmGroup, "Hop Low HP (10T)", "Escapes & server hops at Escape % HP while in 10T Lava2.", extState.hopOn10TLowHP, function(v)
    extState.hopOn10TLowHP = v
    if not v then extState.hop10THolding = false end
end, "hopOn10TLowHP")

local btZoneRow = farmGroup.makeRowBase("BT Training Zone", "Which Body Toughness zone to farm in.", 164, 58)
local SmartBTZoneBtn = createDropdownPill(btZoneRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), "1B GreenFire")
cfgApi.btns.SmartBTZoneBtn = SmartBTZoneBtn

local escRow = farmGroup.makeRowBase("Escape Health %", "Select preset HP% or choose Custom.", 144, 58)
local EscapePctBtn = createDropdownPill(escRow, UDim2.new(0, 124, 0, 30), UDim2.new(1, -138, 0.5, -15), "15%")
cfgApi.btns.EscapePctBtn = EscapePctBtn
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

local mobRow = farmGroup.makeRowBase("Target Mob(s)", "Select one or more NPC areas farmed during heal phase.", 164, 58)
local SmartMobBtn = createDropdownPill(mobRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), "City Bully")
cfgApi.btns.SmartMobBtn = SmartMobBtn

local healModeRow = farmGroup.makeRowBase("Heal Phase Mode", "What to do while healing back to 100% HP.", 164, 58)
local SmartHealModeBtn = createDropdownPill(healModeRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), "Mobs (Default)")
cfgApi.btns.SmartHealModeBtn = SmartHealModeBtn

local fStatWrap = Instance.new("Frame")
fStatWrap.Size = UDim2.new(1, 0, 0, 0)
fStatWrap.AutomaticSize = Enum.AutomaticSize.Y
fStatWrap.BackgroundTransparency = 1
fStatWrap.LayoutOrder = farmGroup.nextOrder()
fStatWrap.Parent = farmGroup.frame
addPad(fStatWrap, 8, 14, 10, 14)

local FarmStatusLbl = Instance.new("TextLabel")
FarmStatusLbl.Size = UDim2.new(1, 0, 0, 0)
FarmStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
FarmStatusLbl.BackgroundTransparency = 1
FarmStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
FarmStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
FarmStatusLbl.TextWrapped = true
FarmStatusLbl.TextColor3 = THEME.TextSecondary
FarmStatusLbl.Font = Enum.Font.BuilderSansMedium
FarmStatusLbl.TextSize = 12
FarmStatusLbl.Text = "BT+Mob Farm: Idle  |  Shards: --/min | --/hr"
FarmStatusLbl.Parent = fStatWrap
cfgApi.btns.FarmStatusLbl = FarmStatusLbl

-- === TAB 4: COMBAT ===
local combatGroup = createGroup(pageCombat, 1, "Primary Combat", true)
createToggle(combatGroup, "Auto Hit NPCs", "Smart range & LOS combat against targeted mobs.", autoHitNPC, function(v) autoHitNPC = v end, "autoHitNPC")
createToggle(combatGroup, "TP Behind NPC", "Teleports behind & slightly above target while attacking.", tpToNPC, function(v) tpToNPC = v end, "tpToNPC")
createToggle(combatGroup, "Auto Extra Skills", "Uses unlocked skills (Punch, Hammer, Sword Rain, etc.).", useExtraSkills, function(v) useExtraSkills = v end, "useExtraSkills")

do
    local combatMobRow = combatGroup.makeRowBase("Combat Target", "Choose a specific mob to farm standalone, or Nearest Any.", 164, 50)
    local CombatMobBtn = createDropdownPill(combatMobRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), combatTargetOptions[combatTargetIdx].label)
    cfgApi.btns.CombatMobBtn = CombatMobBtn
end

local rangeRow = combatGroup.makeRowBase("Targeting Range", "Max distance to target mobs (double-click value for Inf).", 196, 50)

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

do
    local cStatWrap = Instance.new("Frame")
    cStatWrap.Size = UDim2.new(1, 0, 0, 0)
    cStatWrap.AutomaticSize = Enum.AutomaticSize.Y
    cStatWrap.BackgroundTransparency = 1
    cStatWrap.LayoutOrder = combatGroup.nextOrder()
    cStatWrap.Parent = combatGroup.frame
    addPad(cStatWrap, 8, 14, 10, 14)

    local CombatStatusLbl = Instance.new("TextLabel")
    CombatStatusLbl.Size = UDim2.new(1, 0, 0, 0)
    CombatStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
    CombatStatusLbl.BackgroundTransparency = 1
    CombatStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    CombatStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
    CombatStatusLbl.TextWrapped = true
    CombatStatusLbl.TextColor3 = THEME.TextSecondary
    CombatStatusLbl.Font = Enum.Font.BuilderSansMedium
    CombatStatusLbl.TextSize = 12
    CombatStatusLbl.Text = "Combat: Idle  |  LOS Ready"
    CombatStatusLbl.Parent = cStatWrap
    cfgApi.btns.CombatStatusLbl = CombatStatusLbl

    -- Smart LOS Combat, Reposition on Blocked LOS & Split Attacks are always ON in the backend; no UI sub-group.

    local roamGroup = createGroup(pageCombat, 3, "Combat Area Cycle", false)
    createToggle(roamGroup, "Combat Area Cycle", "Teleports between selected mob areas every N sec or on clear.", extState.combatCycleEnabled, function(v)
        extState.combatCycleEnabled = v
    end, "combatCycleEnabled")

    local areasRow = roamGroup.makeRowBase("Selected Areas", "Multi-select NPC areas to rotate through.", 164, 50)
    local CombatAreasBtn = createDropdownPill(areasRow, UDim2.new(0, 144, 0, 30), UDim2.new(1, -158, 0.5, -15), "City Bully")
    cfgApi.btns.CombatAreasBtn = CombatAreasBtn

    local delayRow = roamGroup.makeRowBase("Area Cycle Delay", "Max time per area before switching (switches early on clear).", 144, 50)
    local CycleDelayBtn = createDropdownPill(delayRow, UDim2.new(0, 124, 0, 30), UDim2.new(1, -138, 0.5, -15), extState.cycleDelayOptions[extState.combatCycleDelayIdx].label)
    cfgApi.btns.CycleDelayBtn = CycleDelayBtn
end

-- === TAB 5: STATS & ETA ===
local statsGroup = createGroup(pageStats, 1, "Live Stats & Gain Rates", true)

local statsBody = Instance.new("Frame")
statsBody.Size = UDim2.new(1, 0, 0, 120)
statsBody.BackgroundTransparency = 1
statsBody.LayoutOrder = statsGroup.nextOrder()
statsBody.Parent = statsGroup.frame
addPad(statsBody, 8, 12, 10, 12)

local function makeStatRow(xScale, y, col)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(0.49, 0, 0, 18)
    l.Position = UDim2.new(xScale, 0, 0, y)
    l.BackgroundTransparency = 1
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3 = col
    l.Font = Enum.Font.BuilderSansMedium
    l.TextSize = 12
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Text = "..."
    l.Parent = statsBody
    return l
end

local btRow     = makeStatRow(0,    0,  Color3.fromRGB(246, 173, 122))
local fsRow     = makeStatRow(0,    20, THEME.AccentBright)
local psRow     = makeStatRow(0,    40, Color3.fromRGB(197, 152, 252))
local shardRow  = makeStatRow(0,    60, Color3.fromRGB(168, 196, 255))
local weightRow = makeStatRow(0,    80, Color3.fromRGB(184, 191, 208))

local msRow     = makeStatRow(0.51, 0,  Color3.fromRGB(114, 214, 204))
local jfRow     = makeStatRow(0.51, 20, Color3.fromRGB(129, 209, 150))
local tokRow    = makeStatRow(0.51, 40, Color3.fromRGB(244, 208, 118))
local hpRow     = makeStatRow(0.51, 60, Color3.fromRGB(240, 134, 138))

local calcGroup = createGroup(pageStats, 2, "Target Goal Calculator", true)
local statKeys = {"MS", "JF", "BT", "FS", "PS", "TOK", "SHD"}
local statOptions = {
    { key = "MS",  label = "Movement Speed (MS)" },
    { key = "JF",  label = "Jump Force (JF)" },
    { key = "BT",  label = "Body Toughness (BT)" },
    { key = "FS",  label = "Fist Strength (FS)" },
    { key = "PS",  label = "Psychic Power (PS)" },
    { key = "TOK", label = "Tokens (TOK)" },
    { key = "SHD", label = "Shards (SHD)" },
}
local selectedStatIdx = 1

local statSelRow = calcGroup.makeRowBase("Target Stat", "Stat, Tokens or Shards to track in the Goal Calculator.", 152, 58)
local StatCycleBtn = createDropdownPill(statSelRow, UDim2.new(0, 132, 0, 30), UDim2.new(1, -146, 0.5, -15), "MS")
cfgApi.btns.StatCycleBtn = StatCycleBtn

local goalValRow = calcGroup.makeRowBase("Goal Target", "Enter target value (e.g. 250K, 5M, 25K).", 152, 58)
local GoalBox = Instance.new("TextBox")
cfgApi.btns.GoalBox = GoalBox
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

createToggle(calcGroup, "Stop Farm on Goal", "Stops everything & parks in SafeZone when the goal is reached.", extState.stopOnGoal, function(v)
    if not v then
        extState.stopOnGoal = false
        extState.smartBTAuto = false
        if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
        return
    end
    local opt = statOptions[selectedStatIdx]
    local statKey = opt and opt.key or "MS"
    local gv = parseNum(GoalBox.Text)
    local lt = extState.liveTelemetry or {}
    local curMap = { MS = lt.ms, JF = lt.jf, BT = lt.bt, FS = lt.fs, PS = lt.ps, TOK = lt.tok, SHD = lt.shards }
    local curVal = tonumber(curMap[statKey])
    if not gv or gv <= 0 then
        extState.stopOnGoal = false
        if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
        extState.goalMsgUntil = tick() + 3
        if cfgApi.btns.CalcOutput then cfgApi.btns.CalcOutput.Text = "Enter a valid positive Goal Target before enabling Auto-Stop." end
        return
    elseif curVal and curVal >= gv then
        extState.stopOnGoal = false
        if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
        extState.goalMsgUntil = tick() + 3
        if cfgApi.btns.CalcOutput then cfgApi.btns.CalcOutput.Text = string.format("Already at/above %s %s (%s) — enter a higher target first.", statKey, fmtNum(gv), fmtNum(curVal)) end
        return
    end
    extState.goalMsgUntil = 0
    extState.stopOnGoal = true
    extState.goalUserSet = true
    extState.lastGoalAlert = nil
    extState.goalPendingTag = statKey .. ":" .. tostring(gv)
    if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
end, "stopOnGoal")

local calcOutWrap = Instance.new("Frame")
calcOutWrap.Size = UDim2.new(1, 0, 0, 0)
calcOutWrap.AutomaticSize = Enum.AutomaticSize.Y
calcOutWrap.BackgroundTransparency = 1
calcOutWrap.LayoutOrder = calcGroup.nextOrder()
calcOutWrap.Parent = calcGroup.frame
addPad(calcOutWrap, 10, 14, 12, 14)

local CalcOutput = Instance.new("TextLabel")
cfgApi.btns.CalcOutput = CalcOutput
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

GoalBox.FocusLost:Connect(function()
    local txt = (GoalBox.Text or ""):gsub("%s+", "")
    extState.goalUserSet = (txt ~= "" and not (selectedStatIdx == 1 and txt == "250K"))
    if extState.stopOnGoal then
        local gv = parseNum(txt)
        local opt = statOptions[selectedStatIdx]
        local statKey = opt and opt.key or "MS"
        local lt = extState.liveTelemetry or {}
        local curMap = { MS = lt.ms, JF = lt.jf, BT = lt.bt, FS = lt.fs, PS = lt.ps, TOK = lt.tok, SHD = lt.shards }
        local curVal = tonumber(curMap[statKey])
        if not gv or gv <= 0 or (curVal and curVal >= gv) then
            extState.stopOnGoal = false
            if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
        end
    end
    if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
end)

StatCycleBtn.Activated:Connect(function()
    openDropdown(
        StatCycleBtn,
        statOptions,
        function(i) return i == selectedStatIdx end,
        function(i, opt)
            selectedStatIdx = i
            StatCycleBtn.Text = opt.key
            extState.goalUserSet = true
            if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
        end,
        178
    )
end)

extState.fn.stopAllForGoal = function()
    extState.arb:suspend(3.0, "GoalReached")
    extState.stopOnGoal = false
    if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
    if extState.fn.setZone then extState.fn.setZone(nil) end
    for _, k in ipairs({
        "autoMainQuest", "smartBTFarm", "autoHitNPC", "combatCycleEnabled",
        "autoMS", "autoJF", "autoMed", "hopOn10TLowHP"
    }) do
        local t = cfgApi.toggles[k]
        if t and t.setAndApply then t.setAndApply(false) end
    end
    if stopActiveZoneTools then
        stopActiveZoneTools("BT")
        stopActiveZoneTools("FS")
        stopActiveZoneTools("PS")
    end
    if stopSoulAttackNPC then pcall(stopSoulAttackNPC) end
    local safeOpt = extState.safeDestOptions[extState.safeEscapeDestIdx] or extState.safeDestOptions[1]
    local safeCF = (safeOpt and resolveMapLocCFrame and resolveMapLocCFrame(safeOpt)) or CFrame.new(445, 251, 882)
    if tpTo then
        tpTo(safeCF)
    else
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp then hrp.CFrame = safeCF end
    end
    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if hrp then
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
end

extState.fn.setGoal = function(statKey, valStr, stopWhenDone)
    local canonicalKey = statOptions[selectedStatIdx] and statOptions[selectedStatIdx].key or "MS"
    if statKey and statKey ~= "" then
        local aliases = {
            MS = "MS", SPEED = "MS",
            JF = "JF", JUMP = "JF",
            BT = "BT", BODY = "BT",
            FS = "FS", FIST = "FS",
            PS = "PS", PP = "PS", PSYCHIC = "PS",
            TOK = "TOK", TOKEN = "TOK", TOKENS = "TOK",
            SHD = "SHD", SHARD = "SHD", SHARDS = "SHD",
        }
        canonicalKey = aliases[string.upper(tostring(statKey))]
        if not canonicalKey then
            return false, "Invalid goal stat. Valid: `MS, JF, BT, FS, PS, TOK, SHD`.", nil, GoalBox.Text
        end
        for i, opt in ipairs(statOptions) do
            if opt.key == canonicalKey then
                selectedStatIdx = i
                StatCycleBtn.Text = opt.key
                break
            end
        end
        extState.goalUserSet = true
    end
    if valStr and valStr ~= "" then
        local parsed = parseNum(valStr)
        if not parsed or parsed <= 0 then
            return false, "Invalid target value `" .. tostring(valStr) .. "` (e.g. `250K`, `5M`, `10T`).", canonicalKey, GoalBox.Text
        end
        GoalBox.Text = tostring(valStr)
        extState.goalUserSet = true
    end
    local gv = parseNum(GoalBox.Text)
    if stopWhenDone == true then
        local lt = extState.liveTelemetry or {}
        local curMap = { MS = lt.ms, JF = lt.jf, BT = lt.bt, FS = lt.fs, PS = lt.ps, TOK = lt.tok, SHD = lt.shards }
        local curVal = tonumber(curMap[canonicalKey])
        if not gv or gv <= 0 then
            extState.stopOnGoal = false
            if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
            return false, "Target `" .. tostring(GoalBox.Text) .. "` is invalid.", canonicalKey, GoalBox.Text
        elseif curVal and curVal >= gv then
            extState.stopOnGoal = false
            if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
            return false, string.format("**%s** is already `%s` (target `%s`) — set a higher target first.", canonicalKey, fmtNum(curVal), fmtNum(gv)), canonicalKey, GoalBox.Text
        end
        extState.stopOnGoal = true
        if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(true) end
        extState.goalMsgUntil = 0
        extState.lastGoalAlert = nil
        extState.goalPendingTag = canonicalKey .. ":" .. tostring(gv)
    elseif stopWhenDone == false then
        extState.stopOnGoal = false
        if cfgApi.toggles.stopOnGoal then cfgApi.toggles.stopOnGoal.set(false) end
    end
    if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
    return true, "OK", canonicalKey, GoalBox.Text
end

-- === TAB 6: UTILITY ===
local TargetPlrBtn, refreshViewBtn
local function initUtilityTab()
local visGroup = createGroup(pageUtility, 1, "ESP & Visibility", true)
createToggle(visGroup, "Reveal Invisible Players", "Locally reveals players using T-invisibility without ESP.", revealInvis, function(v)
    setRevealInvis(v)
end, "revealInvis")
createToggle(visGroup, "Player ESP", "Optimized name, status, HP bar & distance tags.", playerESP, function(v)
    setPlayerESP(v)
end, "playerESP")
createToggle(visGroup, "ESP Highlight (Chams)", "Independent see-through body outline on nearest 24 players.", espChams, function(v)
    setEspChams(v)
end, "espChams")

local espRangeRow = visGroup.makeRowBase("ESP Distance", "Maximum distance to render Player ESP.", 152, 58)
local EspRangeBtn = createDropdownPill(espRangeRow, UDim2.new(0, 134, 0, 30), UDim2.new(1, -148, 0.5, -15), espRangeOptions[espRangeIdx].label)
cfgApi.btns.EspRangeBtn = EspRangeBtn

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

local miscGroup = createGroup(pageUtility, 2, "Player & Map Teleports", true)
local tpPlrRow = miscGroup.makeRowBase("Target Player", "Pick a player to inspect, teleport or spectate.", 276, 50)
TargetPlrBtn = createDropdownPill(tpPlrRow, UDim2.new(0, 152, 0, 30), UDim2.new(1, -264, 0.5, -15), "Select...")
cfgApi.btns.TargetPlrBtn = TargetPlrBtn
local TpPlrBtn = createPillBtn(tpPlrRow, UDim2.new(0, 44, 0, 30), UDim2.new(1, -106, 0.5, -15), "TP", THEME.PillBg)
local ViewPlrBtn = createPillBtn(tpPlrRow, UDim2.new(0, 48, 0, 30), UDim2.new(1, -56, 0.5, -15), "View", THEME.PillBg)

local targetStatsWrap = Instance.new("Frame")
targetStatsWrap.Size = UDim2.new(1, 0, 0, 0)
targetStatsWrap.AutomaticSize = Enum.AutomaticSize.Y
targetStatsWrap.BackgroundTransparency = 1
targetStatsWrap.LayoutOrder = miscGroup.nextOrder()
targetStatsWrap.Parent = miscGroup.frame
addPad(targetStatsWrap, 8, 14, 10, 14)

local TargetStatsBox = Instance.new("TextLabel")
TargetStatsBox.Size = UDim2.new(1, 0, 0, 0)
TargetStatsBox.AutomaticSize = Enum.AutomaticSize.Y
TargetStatsBox.BackgroundTransparency = 1
TargetStatsBox.TextXAlignment = Enum.TextXAlignment.Left
TargetStatsBox.TextYAlignment = Enum.TextYAlignment.Top
TargetStatsBox.TextWrapped = true
TargetStatsBox.TextColor3 = THEME.AccentBright
TargetStatsBox.Font = Enum.Font.BuilderSansMedium
TargetStatsBox.TextSize = 12
TargetStatsBox.Text = "Select a player above to inspect live status, rank & gear."
TargetStatsBox.Parent = targetStatsWrap
cfgApi.btns.TargetStatsBox = TargetStatsBox

local mapLocRow = miscGroup.makeRowBase("Map Locations", "Teleport to NPCs, shops, safezone & landmarks.", 224, 58)
local MapLocBtn = createDropdownPill(mapLocRow, UDim2.new(0, 148, 0, 30), UDim2.new(1, -214, 0.5, -15), mapLocationOptions[selectedMapLocIdx].label)
cfgApi.btns.MapLocBtn = MapLocBtn
local MapTpBtn = createPillBtn(mapLocRow, UDim2.new(0, 46, 0, 30), UDim2.new(1, -60, 0.5, -15), "TP", THEME.PillBg)

local worldGroup = createGroup(pageUtility, 3, "Character & Lighting", false)
createToggle(worldGroup, "Auto Conceal Aura", "Automatically hides your power aura once AuraToggle unlocks.", autoConcealAura, function(v)
    autoConcealAura = v
end, "autoConcealAura")
createToggle(worldGroup, "Auto Invis", "Auto activates Skill_Invisible & re-cloaks between attacks.", extState.autoInvis, function(v)
    extState.autoInvis = v
    if v and extState.fn.tryAutoInvis then
        task.spawn(extState.fn.tryAutoInvis)
    end
end, "autoInvis")
createToggle(worldGroup, "Fullbright", "Keeps dark caves and night lighting bright.", fullbright, function(v)
    setFullbright(v)
end, "fullbright")
createToggle(worldGroup, "Dark Mode (Eye Saver)", "Dim night ambiance, warm tint & zero bloom/glare.", extState.eyeDarkMode, function(v)
    if extState.fn.setEyeDarkMode then extState.fn.setEyeDarkMode(v) else extState.eyeDarkMode = v end
end, "eyeDarkMode")
createToggle(worldGroup, "Unlock Max Zoom", "Extends camera zoom distance to 1500 studs across the map.", unlockZoom, function(v)
    setUnlockZoom(v)
end, "unlockZoom")
createToggle(worldGroup, "Ctrl + Click TP", "Hold Ctrl + Left Click anywhere in the world to teleport.", ctrlClickTP, function(v)
    setCtrlClickTP(v)
end, "ctrlClickTP")
createToggle(worldGroup, "Noclip", "Pass freely through walls, caves & map collisions.", noclip, function(v)
    setNoclip(v)
end, "noclip")

-- === DEDICATED SAFE ESCAPE TAB ===
local guardGroup = createGroup(pageEscape, 1, "AFK Safe Escape & Guard", true)
createToggle(guardGroup, "AFK Safe Escape", "Teleports to safe spot when HP drops below Safe %.", extState.safeEscapeEnabled, function(v)
    if extState.fn.setSafeEscape then extState.fn.setSafeEscape(v) else extState.safeEscapeEnabled = v end
end, "safeEscapeEnabled")

local safeEscRow = guardGroup.makeRowBase("Safe Escape HP %", "Health threshold to trigger safe escape.", 144, 50)
local SafeEscPctBtn = createDropdownPill(safeEscRow, UDim2.new(0, 124, 0, 30), UDim2.new(1, -138, 0.5, -15), extState.safePctOptions[extState.safeEscapePctIdx].label)
cfgApi.btns.SafeEscPctBtn = SafeEscPctBtn
SafeEscPctBtn.Activated:Connect(function()
    openDropdown(SafeEscPctBtn, extState.safePctOptions, function(i) return i == extState.safeEscapePctIdx end, function(i, opt)
        extState.safeEscapePctIdx = i
        SafeEscPctBtn.Text = opt.label
    end, 134)
end)

local safeDestRow = guardGroup.makeRowBase("Safe Destination", "Where Safe Escape & Proximity Guard teleport.", 176, 50)
local SafeDestBtn = createDropdownPill(safeDestRow, UDim2.new(0, 156, 0, 30), UDim2.new(1, -170, 0.5, -15), extState.safeDestOptions[extState.safeEscapeDestIdx].label)
cfgApi.btns.SafeDestBtn = SafeDestBtn
SafeDestBtn.Activated:Connect(function()
    openDropdown(SafeDestBtn, extState.safeDestOptions, function(i) return i == extState.safeEscapeDestIdx end, function(i, opt)
        extState.safeEscapeDestIdx = i
        SafeDestBtn.Text = opt.label
    end, 168)
end)

createToggle(guardGroup, "Proximity Guard", "Escapes or server hops if nearby players threaten AFK.", extState.proxGuardEnabled, function(v)
    if extState.fn.setProxGuard then extState.fn.setProxGuard(v) else extState.proxGuardEnabled = v end
end, "proxGuardEnabled")
-- AFK Failsafe Watchdog (void, fling, death-stall, hung hop) is always ON; no UI toggle.

local guardWrap = Instance.new("Frame")
guardWrap.Size = UDim2.new(1, 0, 0, 0)
guardWrap.AutomaticSize = Enum.AutomaticSize.Y
guardWrap.BackgroundTransparency = 1
guardWrap.LayoutOrder = guardGroup.nextOrder()
guardWrap.Parent = guardGroup.frame
addPad(guardWrap, 8, 14, 10, 14)

local GuardStatusLbl = Instance.new("TextLabel")
GuardStatusLbl.Size = UDim2.new(1, 0, 0, 0)
GuardStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
GuardStatusLbl.BackgroundTransparency = 1
GuardStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
GuardStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
GuardStatusLbl.TextWrapped = true
GuardStatusLbl.TextColor3 = THEME.TextSecondary
GuardStatusLbl.Font = Enum.Font.BuilderSansMedium
GuardStatusLbl.TextSize = 12
GuardStatusLbl.Text = "Guard: Idle  |  Enable Safe Escape or Proximity Guard"
GuardStatusLbl.Parent = guardWrap
cfgApi.btns.GuardStatusLbl = GuardStatusLbl

do
    local proxTuneGroup = createGroup(pageEscape, 2, "Proximity Guard Tuning", false)

    local proxDistRow = proxTuneGroup.makeRowBase("Guard Distance", "Detection radius around your AFK spot.", 154, 50)
    local ProxDistBtn = createDropdownPill(proxDistRow, UDim2.new(0, 134, 0, 30), UDim2.new(1, -148, 0.5, -15), extState.proxDistOptions[extState.proxDistIdx].label)
    cfgApi.btns.ProxDistBtn = ProxDistBtn
    ProxDistBtn.Activated:Connect(function()
        openDropdown(ProxDistBtn, extState.proxDistOptions, function(i) return i == extState.proxDistIdx end, function(i, opt)
            extState.proxDistIdx = i
            ProxDistBtn.Text = opt.label
        end, 144)
    end)

    local proxFilterRow = proxTuneGroup.makeRowBase("Target Filter", "Which players trigger Proximity Guard.", 168, 50)
    local ProxFilterBtn = createDropdownPill(proxFilterRow, UDim2.new(0, 148, 0, 30), UDim2.new(1, -162, 0.5, -15), extState.proxFilterOptions[extState.proxFilterIdx].label)
    cfgApi.btns.ProxFilterBtn = ProxFilterBtn
    ProxFilterBtn.Activated:Connect(function()
        openDropdown(ProxFilterBtn, extState.proxFilterOptions, function(i) return i == extState.proxFilterIdx end, function(i, opt)
            extState.proxFilterIdx = i
            ProxFilterBtn.Text = opt.label
        end, 158)
    end)

    local proxActRow = proxTuneGroup.makeRowBase("Guard Action", "Response when a player triggers Proximity Guard.", 168, 50)
    local ProxActionBtn = createDropdownPill(proxActRow, UDim2.new(0, 148, 0, 30), UDim2.new(1, -162, 0.5, -15), extState.proxActionOptions[extState.proxActionIdx].label)
    cfgApi.btns.ProxActionBtn = ProxActionBtn
    ProxActionBtn.Activated:Connect(function()
        openDropdown(ProxActionBtn, extState.proxActionOptions, function(i) return i == extState.proxActionIdx end, function(i, opt)
            extState.proxActionIdx = i
            ProxActionBtn.Text = opt.label
        end, 162)
    end)
end

-- === DEDICATED PERFORMANCE TAB (ISOLATED FROM COMBAT / EFFECTS) ===
do
    local perfGroup = createGroup(pagePerf, 1, "Performance Optimization", true)
    local presetRow = perfGroup.makeRowBase("Full Perf Preset", "Toggle every map, tree, building & VFX optimization cleanly.", 142, 48)
    local perfAllOnBtn = createPillBtn(presetRow, UDim2.new(0, 60, 0, 28), UDim2.new(1, -134, 0.5, -14), "All ON", THEME.SuccessTintBg)
    perfAllOnBtn.TextColor3 = THEME.SuccessText
    local pOnSt = perfAllOnBtn:FindFirstChildOfClass("UIStroke")
    if pOnSt then pOnSt.Color = THEME.SuccessTintBorder; pOnSt.Transparency = 0 end
    local perfAllOffBtn = createPillBtn(presetRow, UDim2.new(0, 62, 0, 28), UDim2.new(1, -68, 0.5, -14), "All OFF", THEME.PillBg)

    local PERF_KEYS = { "lowRender", "clearTrees" }
    local function setAllPerfModules(on)
        for _, k in ipairs(PERF_KEYS) do
            local t = cfgApi.toggles[k]
            if t then t.setAndApply(on) end
        end
    end
    perfAllOnBtn.Activated:Connect(function() setAllPerfModules(true) end)
    perfAllOffBtn.Activated:Connect(function() setAllPerfModules(false) end)
    extState.fn.setAllPerf = setAllPerfModules
    -- Potato Mode = Low Render + Clear Fog & Blur + Hide Attack VFX (one toggle)
    createToggle(perfGroup, "Potato Mode", "Lowest graphics: no shadows, fog, VFX, auras, leaderboards.", extState.lowRender, function(v)
        if extState.fn.setLowRender then extState.fn.setLowRender(v) else extState.lowRender = v end
        setNoFogBlur(v)
        if extState.fn.setHideAttackVFX then extState.fn.setHideAttackVFX(v) else extState.hideAttackVFX = v end
    end, "lowRender")
    -- Clear Trees/Buildings = Clear Trees + Strip Buildings + Hide Map Clutter (one toggle)
    createToggle(perfGroup, "Clear Trees/Buildings", "Hides trees, buildings & props; keeps floors and zones.", extState.clearTrees, function(v)
        if extState.fn.setClearTrees then extState.fn.setClearTrees(v) else extState.clearTrees = v end
        if extState.fn.setHideBuildings then extState.fn.setHideBuildings(v) else extState.hideBuildings = v end
        if extState.fn.setHideClutter then extState.fn.setHideClutter(v) else extState.hideClutter = v end
    end, "clearTrees")
    createToggle(perfGroup, "AFK CPU Saver (3D Off)", "Black screen + 30 FPS cap; farming keeps running.", extState.cpuSaverEnabled, function(v)
        if extState.fn.setCpuSaver then extState.fn.setCpuSaver(v) else extState.cpuSaverEnabled = v end
    end, "cpuSaverEnabled")

    local perfWrap = Instance.new("Frame")
    perfWrap.Size = UDim2.new(1, 0, 0, 0)
    perfWrap.AutomaticSize = Enum.AutomaticSize.Y
    perfWrap.BackgroundTransparency = 1
    perfWrap.LayoutOrder = perfGroup.nextOrder()
    perfWrap.Parent = perfGroup.frame
    addPad(perfWrap, 8, 14, 10, 14)

    local PerfStatusLbl = Instance.new("TextLabel")
    PerfStatusLbl.Size = UDim2.new(1, 0, 0, 0)
    PerfStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
    PerfStatusLbl.BackgroundTransparency = 1
    PerfStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    PerfStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
    PerfStatusLbl.TextWrapped = true
    PerfStatusLbl.TextColor3 = THEME.TextSecondary
    PerfStatusLbl.Font = Enum.Font.BuilderSansMedium
    PerfStatusLbl.TextSize = 12
    PerfStatusLbl.Text = "Performance: Map-isolated (never touches Monsters or Hitboxes)"
    PerfStatusLbl.Parent = perfWrap
    cfgApi.btns.PerfStatusLbl = PerfStatusLbl
end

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
                if extState.fn.refreshTargetStats then extState.fn.refreshTargetStats() end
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

-- === TAB 7: SETTINGS (CONFIG & SMART SERVER HOP) ===
local function initSettingsTab()
    local cfgGroup = createGroup(pageSettings, 1, "Config Profiles", true)
    local profRow = cfgGroup.makeRowBase("Active Profile", "Save, load or switch waypoints & all settings.", 254, 50)
    local ProfileBtn = createDropdownPill(profRow, UDim2.new(0, 126, 0, 30), UDim2.new(1, -244, 0.5, -15), extState.activeProfile)
    local SaveCfgBtn = createPillBtn(profRow, UDim2.new(0, 46, 0, 30), UDim2.new(1, -112, 0.5, -15), "Save", THEME.SuccessTintBg)
    SaveCfgBtn.TextColor3 = THEME.SuccessText
    local svSt = SaveCfgBtn:FindFirstChildOfClass("UIStroke")
    if svSt then svSt.Color = THEME.SuccessTintBorder; svSt.Transparency = 0 end

    local LoadCfgBtn = createPillBtn(profRow, UDim2.new(0, 46, 0, 30), UDim2.new(1, -60, 0.5, -15), "Load", THEME.AccentZone)
    local ldSt = LoadCfgBtn:FindFirstChildOfClass("UIStroke")
    if ldSt then ldSt.Color = THEME.AccentZoneBorder; ldSt.Transparency = 0 end
    cfgApi.btns.ProfileBtn = ProfileBtn

    local autoLoadToggle = createToggle(cfgGroup, "Auto-Load Profile", "Automatically apply active profile when launching script.", extState.autoLoadConfig, function(v)
        if extState.fn.setAutoLoad then extState.fn.setAutoLoad(v) else extState.autoLoadConfig = v end
    end, "autoLoadConfig")
    cfgApi.btns.autoLoadToggle = autoLoadToggle

    local cfgWrap = Instance.new("Frame")
    cfgWrap.Size = UDim2.new(1, 0, 0, 0)
    cfgWrap.AutomaticSize = Enum.AutomaticSize.Y
    cfgWrap.BackgroundTransparency = 1
    cfgWrap.LayoutOrder = cfgGroup.nextOrder()
    cfgWrap.Parent = cfgGroup.frame
    addPad(cfgWrap, 8, 14, 10, 14)

    local CfgStatusLbl = Instance.new("TextLabel")
    CfgStatusLbl.Size = UDim2.new(1, 0, 0, 0)
    CfgStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
    CfgStatusLbl.BackgroundTransparency = 1
    CfgStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    CfgStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
    CfgStatusLbl.TextWrapped = true
    CfgStatusLbl.TextColor3 = THEME.TextSecondary
    CfgStatusLbl.Font = Enum.Font.BuilderSansMedium
    CfgStatusLbl.TextSize = 12
    CfgStatusLbl.Text = "Config: Ready  |  Folder: SPTS_Tekkit"
    CfgStatusLbl.Parent = cfgWrap
    cfgApi.btns.CfgStatusLbl = CfgStatusLbl

    local cfgManageGroup = createGroup(pageSettings, 2, "Profile Tools (Create / Delete / Reset)", false)
    local manageRow = cfgManageGroup.makeRowBase("Manage Profile", "Create a profile, delete active or reset all.", 278, 50)
    local ProfileNameBox = Instance.new("TextBox")
    ProfileNameBox.Size = UDim2.new(0, 104, 0, 30)
    ProfileNameBox.Position = UDim2.new(1, -270, 0.5, -15)
    ProfileNameBox.BackgroundColor3 = THEME.InputBg
    ProfileNameBox.Text = ""
    ProfileNameBox.PlaceholderText = "name..."
    ProfileNameBox.TextXAlignment = Enum.TextXAlignment.Left
    ProfileNameBox.TextColor3 = THEME.TextPrimary
    ProfileNameBox.PlaceholderColor3 = THEME.TextMuted
    ProfileNameBox.Font = Enum.Font.BuilderSansMedium
    ProfileNameBox.TextSize = 12
    ProfileNameBox.ClearTextOnFocus = false
    ProfileNameBox.Parent = manageRow
    addCorner(ProfileNameBox, 7)
    addStroke(ProfileNameBox, THEME.BorderSoft, 1)
    addPad(ProfileNameBox, 0, 8, 0, 8)

    local CreateCfgBtn = createPillBtn(manageRow, UDim2.new(0, 44, 0, 30), UDim2.new(1, -160, 0.5, -15), "New", THEME.PillBg)
    local DelCfgBtn = createPillBtn(manageRow, UDim2.new(0, 42, 0, 30), UDim2.new(1, -110, 0.5, -15), "Del", THEME.DangerTintBg)
    DelCfgBtn.TextColor3 = THEME.DangerText
    local dlSt = DelCfgBtn:FindFirstChildOfClass("UIStroke")
    if dlSt then dlSt.Color = THEME.DangerTintBorder; dlSt.Transparency = 0 end
    local ResetCfgBtn = createPillBtn(manageRow, UDim2.new(0, 48, 0, 30), UDim2.new(1, -62, 0.5, -15), "Reset", THEME.PillBg)

    ProfileBtn.Activated:Connect(function()
        local list = extState.fn.listProfiles and extState.fn.listProfiles() or { "default" }
        local opts = {}
        for _, nm in ipairs(list) do
            table.insert(opts, { label = nm })
        end
        openDropdown(ProfileBtn, opts, function(_, o) return o.label == extState.activeProfile end, function(_, o)
            extState.activeProfile = o.label
            ProfileBtn.Text = o.label
            if extState.fn.saveMeta then extState.fn.saveMeta() end
        end, 150)
    end)

    SaveCfgBtn.Activated:Connect(function()
        if extState.fn.saveProfile then extState.fn.saveProfile(extState.activeProfile) end
    end)
    LoadCfgBtn.Activated:Connect(function()
        if extState.fn.loadProfile then extState.fn.loadProfile(extState.activeProfile) end
    end)
    CreateCfgBtn.Activated:Connect(function()
        local raw = (ProfileNameBox.Text or ""):gsub("[^%w_%-%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "" then
            CfgStatusLbl.Text = "Config: Enter a profile name first."
            return
        end
        extState.activeProfile = raw
        ProfileBtn.Text = raw
        ProfileNameBox.Text = ""
        if extState.fn.saveProfile then extState.fn.saveProfile(raw) end
    end)
    DelCfgBtn.Activated:Connect(function()
        if extState.fn.deleteProfile then extState.fn.deleteProfile(extState.activeProfile) end
    end)
    ResetCfgBtn.Activated:Connect(function()
        if extState.fn.resetDefaults then extState.fn.resetDefaults() end
    end)

    local srvGroup = createGroup(pageSettings, 3, "Smart Server Hop", true)
    createToggle(srvGroup, "Auto-Rejoin Script on Hop", "Uses queue_on_teleport to reload the hub automatically after hopping.", extState.autoExecOnHop, function(v)
        if extState.fn.setAutoExecOnHop then extState.fn.setAutoExecOnHop(v) else extState.autoExecOnHop = v end
    end, "autoExecOnHop")

    local hopRow = srvGroup.makeRowBase("Hop Threshold", "Max player count required before switching.", 176, 50)
    local HopMaxBtn = createDropdownPill(hopRow, UDim2.new(0, 156, 0, 30), UDim2.new(1, -170, 0.5, -15), extState.hopMaxOptions[extState.hopMaxIdx].label)
    cfgApi.btns.HopMaxBtn = HopMaxBtn
    HopMaxBtn.Activated:Connect(function()
        openDropdown(HopMaxBtn, extState.hopMaxOptions, function(i) return i == extState.hopMaxIdx end, function(i, opt)
            extState.hopMaxIdx = i
            HopMaxBtn.Text = opt.label
        end, 166)
    end)

    local function fmtAutoPopLabel(n)
        return string.format("%d (Hop > %d)", n, n)
    end

    createToggle(srvGroup, "Auto-Hop on High Pop", "Auto-hops whenever server players exceed Max Server Players.", extState.autoPopHopEnabled, function(v)
        extState.autoPopHopEnabled = v
        if v then extState.autoPopLastTry = 0 end
    end, "autoPopHopEnabled")

    local popRow = srvGroup.makeRowBase("Max Server Players", "Triggers Auto-Hop when more than this many players are in server.", 176, 50)
    local AutoPopBtn = createDropdownPill(popRow, UDim2.new(0, 156, 0, 30), UDim2.new(1, -170, 0.5, -15), fmtAutoPopLabel(extState.autoPopMax))
    cfgApi.btns.AutoPopBtn = AutoPopBtn
    local AutoPopInput = Instance.new("TextBox")
    AutoPopInput.Size = UDim2.new(0, 156, 0, 30)
    AutoPopInput.Position = UDim2.new(1, -170, 0.5, -15)
    AutoPopInput.BackgroundColor3 = THEME.InputBg
    AutoPopInput.Text = tostring(extState.autoPopMax)
    AutoPopInput.PlaceholderText = "1 - 50"
    AutoPopInput.TextColor3 = THEME.TextPrimary
    AutoPopInput.Font = Enum.Font.BuilderSansMedium
    AutoPopInput.TextSize = 12
    AutoPopInput.Visible = false
    AutoPopInput.ClearTextOnFocus = true
    AutoPopInput.Parent = popRow
    addCorner(AutoPopInput, 7)
    addStroke(AutoPopInput, THEME.SliderBlue, 1, 0)

    extState.fn.setAutoPopMax = function(n)
        local num = tonumber(n)
        if not num then return nil end
        extState.autoPopMax = math.clamp(math.floor(num), 1, 50)
        AutoPopBtn.Text = fmtAutoPopLabel(extState.autoPopMax)
        return extState.autoPopMax
    end

    local autoPopMenu = {}
    for _, cnt in ipairs({ 1, 2, 3, 4, 5, 8, 10, 15 }) do
        table.insert(autoPopMenu, { label = fmtAutoPopLabel(cnt), val = cnt })
    end
    table.insert(autoPopMenu, { label = "Custom #...", custom = true })

    AutoPopBtn.Activated:Connect(function()
        openDropdown(AutoPopBtn, autoPopMenu, function(_, opt)
            return not opt.custom and opt.val == extState.autoPopMax
        end, function(_, opt)
            if opt.custom then
                AutoPopInput.Text = tostring(extState.autoPopMax)
                AutoPopInput.Visible = true
                AutoPopBtn.Visible = false
                AutoPopInput:CaptureFocus()
            else
                extState.fn.setAutoPopMax(opt.val)
            end
        end, 166)
    end)

    AutoPopInput.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            local cleaned = (AutoPopInput.Text or ""):gsub("[^%d]", "")
            extState.fn.setAutoPopMax(cleaned)
        end
        AutoPopInput.Visible = false
        AutoPopBtn.Visible = true
    end)

    local actRow = srvGroup.makeRowBase("Server Hop", "Scans for a matching low-pop server before switching.", 234, 50)
    local ScanSrvBtn = createPillBtn(actRow, UDim2.new(0, 56, 0, 30), UDim2.new(1, -226, 0.5, -15), "Scan", THEME.PillBg)
    local SmartHopBtn = createPillBtn(actRow, UDim2.new(0, 84, 0, 30), UDim2.new(1, -164, 0.5, -15), "Smart Hop", THEME.AccentZone)
    local hpSt = SmartHopBtn:FindFirstChildOfClass("UIStroke")
    if hpSt then hpSt.Color = THEME.AccentZoneBorder; hpSt.Transparency = 0 end
    local RejoinBtn = createPillBtn(actRow, UDim2.new(0, 60, 0, 30), UDim2.new(1, -74, 0.5, -15), "Rejoin", THEME.PillBg)

    local srvWrap = Instance.new("Frame")
    srvWrap.Size = UDim2.new(1, 0, 0, 0)
    srvWrap.AutomaticSize = Enum.AutomaticSize.Y
    srvWrap.BackgroundTransparency = 1
    srvWrap.LayoutOrder = srvGroup.nextOrder()
    srvWrap.Parent = srvGroup.frame
    addPad(srvWrap, 8, 14, 10, 14)

    local SrvStatusLbl = Instance.new("TextLabel")
    SrvStatusLbl.Size = UDim2.new(1, 0, 0, 0)
    SrvStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
    SrvStatusLbl.BackgroundTransparency = 1
    SrvStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    SrvStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
    SrvStatusLbl.TextWrapped = true
    SrvStatusLbl.TextColor3 = THEME.TextSecondary
    SrvStatusLbl.Font = Enum.Font.BuilderSansMedium
    SrvStatusLbl.TextSize = 12
    SrvStatusLbl.Text = string.format("Current: %s (%d players)  |  Press Scan or Smart Hop", string.sub(game.JobId, 1, 8), #Players:GetPlayers())
    SrvStatusLbl.Parent = srvWrap
    cfgApi.btns.SrvStatusLbl = SrvStatusLbl

    local srvSrcGroup = createGroup(pageSettings, 4, "Rejoin Script Source", false)
    local hopSrcRow = srvSrcGroup.makeRowBase("AutoExec Branch", "Script version reloaded after a hop.", 236, 50)
    local HopSourceBtn = createDropdownPill(hopSrcRow, UDim2.new(0, 136, 0, 30), UDim2.new(1, -228, 0.5, -15), extState.hopSourceOptions[extState.hopSourceIdx].label)
    cfgApi.btns.HopSourceBtn = HopSourceBtn
    local CopyExecBtn = createPillBtn(hopSrcRow, UDim2.new(0, 74, 0, 30), UDim2.new(1, -86, 0.5, -15), "Copy Exec", THEME.PillBg)
    CopyExecBtn.Activated:Connect(function()
        local opt = extState.hopSourceOptions[extState.hopSourceIdx] or extState.hopSourceOptions[1]
        local ls = string.format('loadstring(game:HttpGet("%s"))()', opt.url)
        if type(setclipboard) == "function" then
            pcall(setclipboard, ls)
            CfgStatusLbl.Text = "Copied AutoExec loadstring for " .. opt.label
        elseif cfgApi.btns.SrvStatusLbl then
            cfgApi.btns.SrvStatusLbl.Text = ls
        end
    end)
    HopSourceBtn.Activated:Connect(function()
        openDropdown(HopSourceBtn, extState.hopSourceOptions, function(i) return i == extState.hopSourceIdx end, function(i, opt)
            extState.hopSourceIdx = i
            HopSourceBtn.Text = opt.label
            if extState.fn.saveMeta then extState.fn.saveMeta() end
        end, 168)
    end)

    ScanSrvBtn.Activated:Connect(function()
        if extState.fn.scanServers then task.spawn(extState.fn.scanServers) end
    end)
    SmartHopBtn.Activated:Connect(function()
        if extState.fn.smartHop then task.spawn(extState.fn.smartHop) end
    end)
    RejoinBtn.Activated:Connect(function()
        if extState.fn.rejoinServer then task.spawn(extState.fn.rejoinServer) end
    end)

    -- Collapsible local-only Discord Webhook & Bot Remote controls (never exported in profiles)
    local function buildDiscordSettingsUI()
        local discGroup = createGroup(pageSettings, 5, "Discord Webhook & Remote", false)

        -- Inset Status & Action Header Card
        local hdrWrap = Instance.new("Frame")
        hdrWrap.Size = UDim2.new(1, 0, 0, 0)
        hdrWrap.AutomaticSize = Enum.AutomaticSize.Y
        hdrWrap.BackgroundTransparency = 1
        hdrWrap.Visible = false
        hdrWrap.LayoutOrder = discGroup.nextOrder(true)
        hdrWrap.Parent = discGroup.frame
        addPad(hdrWrap, 10, 14, 6, 14)

        local hdrCard = Instance.new("Frame")
        hdrCard.Size = UDim2.new(1, 0, 0, 52)
        hdrCard.BackgroundColor3 = THEME.InputBg
        hdrCard.BorderSizePixel = 0
        hdrCard.Parent = hdrWrap
        addCorner(hdrCard, 8)
        addStroke(hdrCard, THEME.BorderSoft, 1)

        local statusDot = Instance.new("Frame")
        statusDot.Size = UDim2.new(0, 8, 0, 8)
        statusDot.Position = UDim2.new(0, 12, 0, 14)
        statusDot.BackgroundColor3 = THEME.TextMuted
        statusDot.BorderSizePixel = 0
        statusDot.Parent = hdrCard
        addCorner(statusDot, 4)
        cfgApi.btns.DiscStatusDot = statusDot

        local hdrTitle = Instance.new("TextLabel")
        hdrTitle.Size = UDim2.new(1, -196, 0, 16)
        hdrTitle.Position = UDim2.new(0, 26, 0, 10)
        hdrTitle.BackgroundTransparency = 1
        hdrTitle.TextXAlignment = Enum.TextXAlignment.Left
        hdrTitle.TextColor3 = THEME.TextPrimary
        hdrTitle.Font = Enum.Font.BuilderSansBold
        hdrTitle.TextSize = 12
        hdrTitle.Text = "Discord Ready"
        hdrTitle.TextTruncate = Enum.TextTruncate.AtEnd
        hdrTitle.Parent = hdrCard
        cfgApi.btns.DiscHdrTitle = hdrTitle

        local hdrSub = Instance.new("TextLabel")
        hdrSub.Size = UDim2.new(1, -196, 0, 14)
        hdrSub.Position = UDim2.new(0, 26, 0, 28)
        hdrSub.BackgroundTransparency = 1
        hdrSub.TextXAlignment = Enum.TextXAlignment.Left
        hdrSub.TextColor3 = THEME.TextMuted
        hdrSub.Font = Enum.Font.BuilderSansMedium
        hdrSub.TextSize = 10
        hdrSub.Text = "Up 0s  •  Last: Never  •  0 hops"
        hdrSub.TextTruncate = Enum.TextTruncate.AtEnd
        hdrSub.Parent = hdrCard
        cfgApi.btns.DiscHdrSub = hdrSub

        local SendNowBtn = createPillBtn(hdrCard, UDim2.new(0, 48, 0, 26), UDim2.new(1, -162, 0.5, -13), "Send", THEME.SuccessTintBg)
        SendNowBtn.TextColor3 = THEME.SuccessText
        local snSt = SendNowBtn:FindFirstChildOfClass("UIStroke")
        if snSt then snSt.Color = THEME.SuccessTintBorder; snSt.Transparency = 0 end
        SendNowBtn.Activated:Connect(function()
            if extState.fn.sendDiscordStatus then task.spawn(extState.fn.sendDiscordStatus, nil) end
        end)

        local TestWhBtn = createPillBtn(hdrCard, UDim2.new(0, 46, 0, 26), UDim2.new(1, -108, 0.5, -13), "Test", THEME.AccentZone)
        local twSt = TestWhBtn:FindFirstChildOfClass("UIStroke")
        if twSt then twSt.Color = THEME.AccentZoneBorder; twSt.Transparency = 0 end
        TestWhBtn.Activated:Connect(function()
            if extState.fn.testDiscord then task.spawn(extState.fn.testDiscord) end
        end)

        local ResetSessBtn = createPillBtn(hdrCard, UDim2.new(0, 48, 0, 26), UDim2.new(1, -56, 0.5, -13), "Reset", THEME.PillBg)
        ResetSessBtn.Activated:Connect(function()
            if extState.fn.resetDiscordSession then extState.fn.resetDiscordSession() end
        end)

        local function makeDiscInputRow(title, desc, placeholder, boxW, onFocusLostFn)
            local w = boxW or 184
            local r = discGroup.makeRowBase(title, desc, w + 20, 50)
            local box = Instance.new("TextBox")
            box.Size = UDim2.new(0, w, 0, 28)
            box.Position = UDim2.new(1, -(w + 14), 0.5, -14)
            box.BackgroundColor3 = THEME.InputBg
            box.Text = ""
            box.PlaceholderText = placeholder
            box.TextXAlignment = Enum.TextXAlignment.Left
            box.TextColor3 = THEME.TextPrimary
            box.PlaceholderColor3 = THEME.TextMuted
            box.Font = Enum.Font.BuilderSansMedium
            box.TextSize = 11
            box.TextTruncate = Enum.TextTruncate.AtEnd
            box.ClearTextOnFocus = false
            box.Parent = r
            addCorner(box, 7)
            addStroke(box, THEME.BorderSoft, 1)
            addPad(box, 0, 8, 0, 8)
            box.FocusLost:Connect(function()
                onFocusLostFn(box.Text or "")
                if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
            end)
            return r, box
        end

        local _, whBox = makeDiscInputRow("Webhook URL", "Local-only Discord webhook for live stats & alerts.", "https://discord.com/api/webhooks/...", 204, function(txt)
            extState.discord.webhookUrl = (txt:gsub("^%s+", ""):gsub("%s+$", ""))
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end)
        cfgApi.btns.DiscWebhookBox = whBox

        createToggle(discGroup, "Stat Reports (Webhook)", "Posts/updates live stats, gains & milestones while AFK.", extState.discord.reportEnabled, function(v)
            extState.discord.reportEnabled = v
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
            if v and extState.fn.sendDiscordStatus then task.spawn(extState.fn.sendDiscordStatus, "SPTS Hub • Report Started") end
        end, "discReportEnabled")

        local intRow = discGroup.makeRowBase("Report Interval", "How often stats update on Discord.", 144, 48)
        local DiscIntBtn = createDropdownPill(intRow, UDim2.new(0, 124, 0, 28), UDim2.new(1, -138, 0.5, -14), extState.discordIntervals[extState.discord.intervalIdx].label)
        cfgApi.btns.DiscIntBtn = DiscIntBtn
        DiscIntBtn.Activated:Connect(function()
            openDropdown(DiscIntBtn, extState.discordIntervals, function(i) return i == extState.discord.intervalIdx end, function(i, opt)
                extState.discord.intervalIdx = i
                DiscIntBtn.Text = opt.label
                if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
            end, 134)
        end)

        createToggle(discGroup, "Edit Single Live Card", "OFF = posts new card each interval. ON = edits one card in place.", extState.discord.liveEdit, function(v)
            extState.discord.liveEdit = v
            if not v then extState.discord.liveMsgId = nil; extState.discord.liveViaBot = false end
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end, "discLiveEdit")

        createToggle(discGroup, "Failsafe Alerts", "Alerts Discord on deaths, void recovery, 10T hops & kicks.", extState.discord.alertsEnabled, function(v)
            extState.discord.alertsEnabled = v
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end, "discAlertsEnabled")

        -- Report Content & Style toggles (local-only in _discord.json)
        createToggle(discGroup, "Hide Idle Stats (Context)", "Hides untouched +0 stats & unrelated zones for cleaner cards.", extState.discord.hideIdleStats, function(v)
            extState.discord.hideIdleStats = v
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
        end, "discHideIdleStats")

        createToggle(discGroup, "Compact Card Layout", "Two-section Discord card (stats list + progress) instead of stat tiles.", extState.discord.compactMode, function(v)
            extState.discord.compactMode = v
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
        end, "discCompactMode")

        createToggle(discGroup, "Goal Reached Alerts", "Sends Discord alert when an active calculator Goal reaches 100%.", extState.discord.goalAlerts, function(v)
            extState.discord.goalAlerts = v
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end, "discGoalAlerts")

        createToggle(discGroup, "Live Report Preview", "Shows an Obsidian Discord embed preview card below.", extState.discord.showPreview, function(v)
            extState.discord.showPreview = v
            if cfgApi.btns.DiscPreviewCard then cfgApi.btns.DiscPreviewCard.Visible = v end
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
        end, "discShowPreview")

        createToggle(discGroup, "Remote Bot Control", "Control the hub from Discord (! menu, !mq, !zone, !farm, !hop).", extState.discord.remoteEnabled, function(v)
            extState.discord.remoteEnabled = v
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
        end, "discRemoteEnabled")

        local _, botBox = makeDiscInputRow("Bot Token (Optional)", "Required only to read !commands from Discord chat (local-only).", "Bot Token...", 184, function(txt)
            extState.discord.botToken = (txt:gsub("^%s+", ""):gsub("%s+$", ""))
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end)
        cfgApi.btns.DiscBotBox = botBox

        local _, chBox = makeDiscInputRow("Channel ID", "Discord channel ID for bot commands (!zone, !status, !hop).", "e.g. 123456789012345678", 184, function(txt)
            extState.discord.channelId = (txt:gsub("[^%d]", ""))
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end)
        cfgApi.btns.DiscChanBox = chBox

        local _, uidBox = makeDiscInputRow("Allowed User ID", "Optional Discord User ID lock (blank = anyone in channel).", "Your Discord User ID...", 184, function(txt)
            extState.discord.allowedUserId = (txt:gsub("[^%d]", ""))
            if extState.fn.saveDiscordConfig then extState.fn.saveDiscordConfig() end
        end)
        cfgApi.btns.DiscUserBox = uidBox

        local discWrap = Instance.new("Frame")
        discWrap.Size = UDim2.new(1, 0, 0, 0)
        discWrap.AutomaticSize = Enum.AutomaticSize.Y
        discWrap.BackgroundTransparency = 1
        discWrap.Visible = false
        discWrap.LayoutOrder = discGroup.nextOrder()
        discWrap.Parent = discGroup.frame
        addPad(discWrap, 8, 14, 12, 14)

        local discLayout = Instance.new("UIListLayout")
        discLayout.SortOrder = Enum.SortOrder.LayoutOrder
        discLayout.Padding = UDim.new(0, 8)
        discLayout.Parent = discWrap

        -- Inset Mini Discord Embed Preview Card
        local prevCard = Instance.new("Frame")
        prevCard.Size = UDim2.new(1, 0, 0, 0)
        prevCard.AutomaticSize = Enum.AutomaticSize.Y
        prevCard.BackgroundColor3 = THEME.InputBg
        prevCard.BorderSizePixel = 0
        prevCard.Visible = extState.discord.showPreview ~= false
        prevCard.LayoutOrder = 1
        prevCard.Parent = discWrap
        addCorner(prevCard, 8)
        addStroke(prevCard, THEME.BorderSoft, 1)
        cfgApi.btns.DiscPreviewCard = prevCard

        local prevBar = Instance.new("Frame")
        prevBar.Size = UDim2.new(0, 3, 1, -16)
        prevBar.Position = UDim2.new(0, 8, 0, 8)
        prevBar.BackgroundColor3 = THEME.SliderBlue
        prevBar.BorderSizePixel = 0
        prevBar.Parent = prevCard
        addCorner(prevBar, 2)
        cfgApi.btns.DiscPreviewBar = prevBar

        local prevPad = Instance.new("Frame")
        prevPad.Size = UDim2.new(1, 0, 0, 0)
        prevPad.AutomaticSize = Enum.AutomaticSize.Y
        prevPad.BackgroundTransparency = 1
        prevPad.Parent = prevCard
        addPad(prevPad, 8, 10, 8, 18)

        local prevLbl = Instance.new("TextLabel")
        prevLbl.Size = UDim2.new(1, 0, 0, 0)
        prevLbl.AutomaticSize = Enum.AutomaticSize.Y
        prevLbl.BackgroundTransparency = 1
        prevLbl.TextXAlignment = Enum.TextXAlignment.Left
        prevLbl.TextYAlignment = Enum.TextYAlignment.Top
        prevLbl.TextWrapped = true
        prevLbl.TextColor3 = THEME.TextSecondary
        prevLbl.Font = Enum.Font.BuilderSansMedium
        prevLbl.TextSize = 11
        prevLbl.Text = "Discord Preview: Waiting for live telemetry..."
        prevLbl.Parent = prevPad
        cfgApi.btns.DiscPreviewLbl = prevLbl

        local DiscStatusLbl = Instance.new("TextLabel")
        DiscStatusLbl.Size = UDim2.new(1, 0, 0, 0)
        DiscStatusLbl.AutomaticSize = Enum.AutomaticSize.Y
        DiscStatusLbl.BackgroundTransparency = 1
        DiscStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
        DiscStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
        DiscStatusLbl.TextWrapped = true
        DiscStatusLbl.TextColor3 = THEME.TextSecondary
        DiscStatusLbl.Font = Enum.Font.BuilderSansMedium
        DiscStatusLbl.TextSize = 11
        DiscStatusLbl.LayoutOrder = 2
        DiscStatusLbl.Text = "Discord: Local-only (_discord.json) | Type ! for mobile menu"
        DiscStatusLbl.Parent = discWrap
        cfgApi.btns.DiscStatusLbl = DiscStatusLbl
    end
    buildDiscordSettingsUI()
end
initSettingsTab()

-- === GAME HELPERS ===
local GH = {
    skillCooldowns = {},
    mqPairs = {},
    mqDescCount = -1,
    lastConcealTick = 0,
}

local function getMainEnv()
    if GH.ls and GH.ls.Parent and GH.env then
        return GH.env
    end
    local ps = LocalPlayer:FindFirstChild("PlayerScripts")
    local ls = ps and ps:FindFirstChild("LocalScript")
    if ls and getsenv then
        local ok, env = pcall(getsenv, ls)
        if ok and env then
            GH.ls = ls
            GH.env = env
            return env
        end
    end
    GH.ls = nil
    GH.env = nil
    return nil
end

-- === STATS TAB: Token Multiplier Upgrades (ETA per stat + Auto-Buy) ===
-- Game buy call (decompiled shop): RemoteEvent:FireServer({ "StatMultiplier", "<BT|FS|MS|JF|PP>" }),
-- only sent when Token >= Next_<code>Multiplier_Price. Runs in its own closure: no new top-level locals.
extState.multStats = {
    { code = "PP", key = "PS", label = "Psychic Power (PS)" },
    { code = "BT", key = "BT", label = "Body Toughness (BT)" },
    { code = "FS", key = "FS", label = "Fist Strength (FS)" },
    { code = "MS", key = "MS", label = "Movement Speed (MS)" },
    { code = "JF", key = "JF", label = "Jump Force (JF)" },
}
extState.multEtaStat = extState.multEtaStat or "PP"
extState.autoBuyStats = extState.autoBuyStats or { PP = true }
extState.autoBuyMult = extState.autoBuyMult or false
;(function()
    local ms = extState.multStats
    local function findSpec(code)
        for _, s in ipairs(ms) do if s.code == code then return s end end
        return ms[1]
    end
    local function multInfo(data, code)
        local inv = type(data.Inventory) == "table" and data.Inventory or {}
        return tonumber(inv[code .. "Multiplier"]) or 1,
            tonumber(data["Next_" .. code .. "Multiplier_Multi"]),
            tonumber(data["Next_" .. code .. "Multiplier_Price"])
    end
    local function fmtMultX(m)
        if type(m) ~= "number" then return "--" end
        return (m < 1e5) and (tostring(math.floor(m)) .. "x") or (fmtNum(m) .. "x")
    end

    local grp = createGroup(pageStats, 3, "Token Multiplier Upgrades", true)

    local etaRow = grp.makeRowBase("ETA For Stat", "Which multiplier upgrade to show the token ETA for.", 152, 58)
    local EtaBtn = createDropdownPill(etaRow, UDim2.new(0, 132, 0, 30), UDim2.new(1, -146, 0.5, -15), findSpec(extState.multEtaStat).key)
    cfgApi.btns.MultEtaBtn = EtaBtn
    EtaBtn.Activated:Connect(function()
        openDropdown(EtaBtn, ms, function(_, opt) return opt.code == extState.multEtaStat end, function(_, opt)
            extState.multEtaStat = opt.code
            EtaBtn.Text = opt.key
            if extState.fn.refreshMultPanel then extState.fn.refreshMultPanel() end
        end, 168)
    end)

    local function autoBuyLabel()
        local parts = {}
        for _, s in ipairs(ms) do
            if extState.autoBuyStats[s.code] then table.insert(parts, s.key) end
        end
        return #parts == 0 and "None" or table.concat(parts, ", ")
    end
    local buyRow = grp.makeRowBase("Auto-Buy Stats", "Multipliers Auto-Buy may purchase (multi-select).", 152, 58)
    local BuyStatsBtn = createDropdownPill(buyRow, UDim2.new(0, 132, 0, 30), UDim2.new(1, -146, 0.5, -15), autoBuyLabel())
    cfgApi.btns.AutoBuyStatsBtn = BuyStatsBtn
    extState.fn.autoBuyLabel = autoBuyLabel
    BuyStatsBtn.Activated:Connect(function()
        openDropdown(BuyStatsBtn, ms, function(_, opt) return extState.autoBuyStats[opt.code] == true end, function(_, opt)
            extState.autoBuyStats[opt.code] = (not extState.autoBuyStats[opt.code]) or nil
            BuyStatsBtn.Text = autoBuyLabel()
        end, 168, true)
    end)

    createToggle(grp, "Auto-Buy Multipliers", "Buys the cheapest selected multiplier once affordable.", extState.autoBuyMult, function(v)
        extState.autoBuyMult = v
    end, "autoBuyMult")

    local outWrap = Instance.new("Frame")
    outWrap.Size = UDim2.new(1, 0, 0, 0)
    outWrap.AutomaticSize = Enum.AutomaticSize.Y
    outWrap.BackgroundTransparency = 1
    outWrap.LayoutOrder = grp.nextOrder()
    outWrap.Parent = grp.frame
    addPad(outWrap, 10, 14, 12, 14)

    local Out = Instance.new("TextLabel")
    Out.Size = UDim2.new(1, 0, 0, 0)
    Out.AutomaticSize = Enum.AutomaticSize.Y
    Out.BackgroundTransparency = 1
    Out.TextXAlignment = Enum.TextXAlignment.Left
    Out.TextYAlignment = Enum.TextYAlignment.Top
    Out.TextWrapped = true
    Out.TextColor3 = THEME.AccentBright
    Out.Font = Enum.Font.BuilderSansMedium
    Out.TextSize = 12
    Out.Text = "Tokens: --\nNext: --\nETA: ---"
    Out.Parent = outWrap

    local lastBuyTs, lastBuyMsg = 0, nil

    local function refresh()
        local env = getMainEnv()
        local data = env and env._G and env._G.ClientPlrData
        if not data then
            Out.Text = "Waiting for player data..."
            return
        end
        local tok = tonumber(data.Token) or 0
        local tokRate = getRate("TOK", 10, true) or 0

        -- Auto-Buy: cheapest affordable selected stat, at most one purchase per 2.5s (lets data refresh)
        if extState.autoBuyMult and (tick() - lastBuyTs) >= 2.5 then
            local pick, pickPrice = nil, math.huge
            for _, s in ipairs(ms) do
                if extState.autoBuyStats[s.code] then
                    local _, nx, price = multInfo(data, s.code)
                    if nx and price and price > 0 and tok >= price and price < pickPrice then
                        pick, pickPrice = s, price
                    end
                end
            end
            if pick then
                lastBuyTs = tick()
                local _, nx = multInfo(data, pick.code)
                RemoteEvent:FireServer({ "StatMultiplier", pick.code })
                lastBuyMsg = string.format("Bought %s %s for %s tokens", pick.key, fmtMultX(nx), fmtNum(pickPrice))
                if extState.fn.sendDiscordAlert and extState.discord and extState.discord.alertsEnabled then
                    pcall(extState.fn.sendDiscordAlert, "Multiplier Bought", lastBuyMsg, 0x22C55E)
                end
            end
        end

        local spec = findSpec(extState.multEtaStat)
        local cur, nx, price = multInfo(data, spec.code)
        local lines = {}
        if not (nx and price and price > 0) then
            table.insert(lines, string.format("%s: %s (no further upgrade)", spec.key, fmtMultX(cur)))
            table.insert(lines, string.format("Tokens: %s", fmtNum(tok)))
        else
            local pct = math.min(100, tok / price * 100)
            local need = math.max(0, price - tok)
            table.insert(lines, string.format("%s: %s -> %s for %s tokens", spec.key, fmtMultX(cur), fmtMultX(nx), fmtNum(price)))
            table.insert(lines, string.format("Tokens: %s (%.1f%%) | Need: %s", fmtNum(tok), pct, fmtNum(need)))
            if need == 0 then
                table.insert(lines, "ETA: Ready to buy now")
            elseif tokRate > 0 then
                table.insert(lines, string.format("Rate: %s/hr | ETA: %s", fmtNum(tokRate * 3600), fmtTime(need / tokRate)))
            else
                table.insert(lines, "ETA: --- (not earning tokens right now)")
            end
        end
        if lastBuyMsg and (tick() - lastBuyTs) < 30 then
            table.insert(lines, lastBuyMsg)
        end
        Out.Text = table.concat(lines, "\n")
    end
    extState.fn.refreshMultPanel = refresh

    task.spawn(function()
        while ScreenGui.Parent do
            -- Auto-Buy keeps running while hidden; the label refresh is cheap (1 Hz)
            local okR, errR = pcall(refresh)
            if not okR then warn("[SPTS] Multiplier panel: " .. tostring(errR)) end
            task.wait(1)
        end
    end)
end)()

function GH.hasOwnedTool(toolName)
    local char = LocalPlayer.Character
    local bp = LocalPlayer:FindFirstChild("Backpack")
    return (char and char:FindFirstChild(toolName) ~= nil) or (bp and bp:FindFirstChild(toolName) ~= nil) or false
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
        GH.lastLegW = bestTier
    end
end

function GH.getTargetFistWeightTier(data)
    if not data or not GH.hasOwnedTool("Fist Training2") then return 0, nil end
    local fsWeight = ClientDataStorage and ClientDataStorage.FS_Weight
    if type(fsWeight) ~= "table" then return 0, nil end

    local fsVal = data.FistStrength or 0
    local mqNo = (data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0
    local bestTier = 0
    local nextEntry = nil
    for i, entry in ipairs(fsWeight) do
        local req = entry.Req or {}
        if fsVal >= (req.FistStrength or 0) and mqNo >= (req.MainQuest or 0) then
            bestTier = i
        elseif not nextEntry then
            nextEntry = { tier = i, reqFS = req.FistStrength or 0, reqMQ = req.MainQuest or 0, give = entry.Give or 0 }
        end
    end
    return bestTier, nextEntry
end

function GH.equipBestFistWeight(data, forceApply)
    if not (autoBestFistWeight or forceApply) then return 0 end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hum and hum.Health > 0 and data and GH.hasOwnedTool("Fist Training2")) then return 0 end

    if not char:FindFirstChild("Fist Training2") then
        GH.lastFistW = nil
        return 0
    end

    local bestTier = GH.getTargetFistWeightTier(data)
    if bestTier > 0 and (GH.lastFistW ~= bestTier or not char:FindFirstChild("SPTS_Dumbell_Weight")) then
        RemoteEvent:FireServer({ "FistWeight_Request", bestTier })
        GH.lastFistW = bestTier
    end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local sg = pg and pg:FindFirstChild("ScreenGui")
    local fwf = sg and sg:FindFirstChild("FistUpgradeFrame")
    if fwf and fwf.Visible then
        fwf.Visible = false
    end
    return bestTier
end

function GH.getBestBTChainSetup(data, ignoreToggle)
    local btTrain = ClientDataStorage and ClientDataStorage.BT_Training
    local btChains = ClientDataStorage and ClientDataStorage.BT_Weight
    if not (data and type(btTrain) == "table") then return 0, nil, 0 end

    local btVal = data.BodyToughness or 0
    local bestNoChainIdx = nil
    local bestNoChainGain = 0
    local btCfg = zoneData.BT
    for i, entry in ipairs(btCfg.zones) do
        local part = findZonePart(btCfg.folder, entry.name)
        local tEntry = btTrain[i]
        local reqVal = tEntry and tEntry.Damage and (tEntry.Damage * 2) or entry.req
        local giveVal = tEntry and tEntry.Give or 0
        if part and btVal >= reqVal and giveVal >= bestNoChainGain then
            bestNoChainIdx = i
            bestNoChainGain = giveVal
        end
    end

    if not (autoBestBTWeight or ignoreToggle) or not GH.hasOwnedTool("BTWeight") or type(btChains) ~= "table" then
        return 0, bestNoChainIdx, bestNoChainGain
    end

    local bestChain = 0
    local bestZoneIdx = bestNoChainIdx
    local bestGain = bestNoChainGain
    for cIdx, chain in ipairs(btChains) do
        local startBT = chain.AreaStartBT
        local giveMulti = chain.GiveMulti or 0
        if startBT and giveMulti > 0 then
            for zIdx, entry in ipairs(btCfg.zones) do
                local part = findZonePart(btCfg.folder, entry.name)
                if part then
                    local safeReq = startBT * (2.65 ^ (zIdx - 1))
                    local gain = giveMulti * (2 ^ (zIdx - 1))
                    if btVal >= safeReq and gain > bestGain then
                        bestChain = cIdx
                        bestZoneIdx = zIdx
                        bestGain = gain
                    end
                end
            end
        end
    end
    return bestChain, bestZoneIdx, bestGain
end

function GH.equipBestBTWeight(data, forceApply)
    if not (autoBestBTWeight or forceApply) then return 0 end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hum and hum.Health > 0 and data and GH.hasOwnedTool("BTWeight")) then return 0 end

    if not char:FindFirstChild("BTWeight") then
        GH.lastBTW = nil
        return 0
    end

    local bestChain = GH.getBestBTChainSetup(data, forceApply)
    if bestChain > 0 and (GH.lastBTW ~= bestChain or not char:FindFirstChild("SPTS_BT_Weight")) then
        RemoteEvent:FireServer({ "BTWeight_Request", bestChain })
        GH.lastBTW = bestChain
    end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local sg = pg and pg:FindFirstChild("ScreenGui")
    local btwf = sg and sg:FindFirstChild("BTWeightFrame")
    if btwf and btwf.Visible then
        btwf.Visible = false
    end
    return bestChain
end

GH.BT_SHORT_LABELS = { "Water", "Fire", "Ice", "Tornado", "Lava", "GreenFire", "Acid", "Lava2" }
GH.FS_SHORT_LABELS = { "Anywhere", "Rock", "Crystal", "Star 1", "Star 2", "Star 3" }
GH.ROMAN_TIERS = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX" }
GH.BT_FALLBACK_DMG = { 50, 5000, 50000, 500000, 5000000, 500000000, 50000000000, 5000000000000 }
GH.BT_FALLBACK_GIVE = { 5, 10, 20, 50, 100, 2000, 40000, 800000 }

function GH.getEquipAndPassiveBonuses(data)
    if type(data) ~= "table" then return 0, 0 end
    if GH.itemConfig == nil then
        local ok, m = pcall(function()
            local mods = ReplicatedStorage:FindFirstChild("Modules")
            local ic = mods and mods:FindFirstChild("ItemConfig")
            return ic and require(ic) or false
        end)
        GH.itemConfig = (ok and type(m) == "table") and m or false
    end
    local maxHpPct, btPct = 0, 0
    if type(data.PassiveBonus) == "table" then
        maxHpPct += tonumber(data.PassiveBonus.MaxHealth) or 0
        btPct += tonumber(data.PassiveBonus.BodyToughness) or 0
    end
    local ic = GH.itemConfig
    if ic and type(ic.GetItem) == "function" and type(data.Equipment) == "table" then
        for _, itemId in pairs(data.Equipment) do
            if type(itemId) == "string" then
                local okI, item = pcall(ic.GetItem, itemId)
                if okI and type(item) == "table" and type(item.Stat) == "table" then
                    maxHpPct += tonumber(item.Stat.MaxHealth) or 0
                    btPct += tonumber(item.Stat.BodyToughness) or 0
                end
            end
        end
    else
        local sg = pGui and pGui:FindFirstChild("ScreenGui")
        local mf = sg and sg:FindFirstChild("MenuFrame")
        local inv = mf and mf:FindFirstChild("InventoryFrame")
        local sf = inv and inv:FindFirstChild("StatFrame")
        if sf then
            local mhLbl = sf:FindFirstChild("MaxHealth")
            local btLbl = sf:FindFirstChild("BodyToughness")
            local mNum = mhLbl and tonumber((mhLbl.Text or ""):match("%+(%d+)%%"))
            local bNum = btLbl and tonumber((btLbl.Text or ""):match("%+(%d+)%%"))
            if mNum then maxHpPct = math.max(maxHpPct, mNum) end
            if bNum then btPct = math.max(btPct, bNum) end
        end
    end
    return maxHpPct, btPct
end

function GH.getEffectiveMaxHP(data)
    if type(data) ~= "table" then return 100 end
    local maxHpPct = GH.getEquipAndPassiveBonuses(data)
    local btVal = tonumber(data.BodyToughness) or 0
    return 100 + 10 * btVal * (1 + (maxHpPct / 100))
end

function GH.computeSmartBTPlan(data)
    if type(data) ~= "table" then return nil end
    local btTrain = ClientDataStorage and ClientDataStorage.BT_Training
    local btChains = ClientDataStorage and ClientDataStorage.BT_Weight
    local btVal = tonumber(data.BodyToughness) or 0
    local effMaxHP = GH.getEffectiveMaxHP(data)
    local _, btBonusPct = GH.getEquipAndPassiveBonuses(data)
    local inv = data.Inventory or {}
    local btMult = (tonumber(inv.BTMultiplier) or 1) * (1 + (btBonusPct / 100))
    local ownsChain = GH.hasOwnedTool("BTWeight")

    GH.smartZoneLocks = GH.smartZoneLocks or {}
    GH.smartZoneObsPct = GH.smartZoneObsPct or {}
    local maxTickPct = (btVal < 1e4) and 75 or 82

    local best = nil
    for zIdx, zEntry in ipairs(smartBTZones) do
        local zPart = findZonePart("BodyToughness", zEntry.part)
        if zPart then
            -- 1) Bare zone candidate (skip bare Water < 100 BT so starter characters use Push Up Safe instead of taking 50% hit for 0 BT)
            if btVal < 100 and zIdx == 1 then continue end
            local tEntry = type(btTrain) == "table" and btTrain[zIdx] or nil
            local rawDmg = (tEntry and tEntry.Damage) or GH.BT_FALLBACK_DMG[zIdx] or 50
            local minReq = rawDmg * 2
            local giveBase = (tEntry and tEntry.Give) or GH.BT_FALLBACK_GIVE[zIdx] or 5
            local bareKey = tostring(zIdx) .. ":0"
            if GH.smartZoneLocks[bareKey] and btVal >= GH.smartZoneLocks[bareKey] then
                GH.smartZoneLocks[bareKey] = nil
            end
            if not GH.smartZoneLocks[bareKey] then
                local estDmg = (btVal >= minReq) and 0 or rawDmg
                local estPct = (effMaxHP > 0) and ((estDmg / effMaxHP) * 100) or 100
                local obsPct = GH.smartZoneObsPct[bareKey] or 0
                local worstPct = math.max(estPct, obsPct)
                if worstPct <= maxTickPct then
                    local btTick = giveBase * btMult
                    if not best or btTick > best.btPerTick or (btTick == best.btPerTick and worstPct < best.worstPct) then
                        best = {
                            zIdx = zIdx, label = zEntry.label, short = GH.BT_SHORT_LABELS[zIdx] or zEntry.label,
                            part = zEntry.part, chain = 0, lockKey = bareKey, minReq = minReq,
                            dmgPct = estPct, worstPct = worstPct, btPerTick = btTick, effMaxHP = effMaxHP,
                        }
                    end
                end
            end

            -- 2) Chain candidates (server requires BT >= AreaStartBT * 2.65^(zIdx-1) for chain XP)
            if ownsChain and type(btChains) == "table" then
                for cIdx, chain in ipairs(btChains) do
                    local startBT = chain.AreaStartBT
                    local giveMulti = chain.GiveMulti or 0
                    if startBT and giveMulti > 0 then
                        local cMinReq = startBT * (2.65 ^ (zIdx - 1))
                        local cKey = tostring(zIdx) .. ":" .. tostring(cIdx)
                        if GH.smartZoneLocks[cKey] and btVal >= GH.smartZoneLocks[cKey] then
                            GH.smartZoneLocks[cKey] = nil
                        end
                        if btVal >= cMinReq and not GH.smartZoneLocks[cKey] then
                            local estDmg = cMinReq
                            local estPct = (effMaxHP > 0) and ((estDmg / effMaxHP) * 100) or 100
                            local obsPct = GH.smartZoneObsPct[cKey] or 0
                            local worstPct = math.max(estPct, obsPct)
                            if worstPct <= maxTickPct then
                                local btTick = giveMulti * (2 ^ (zIdx - 1)) * btMult
                                if not best or btTick > best.btPerTick or (btTick == best.btPerTick and worstPct < best.worstPct) then
                                    best = {
                                        zIdx = zIdx, label = zEntry.label, short = GH.BT_SHORT_LABELS[zIdx] or zEntry.label,
                                        part = zEntry.part, chain = cIdx, lockKey = cKey, minReq = cMinReq,
                                        dmgPct = estPct, worstPct = worstPct, btPerTick = btTick, effMaxHP = effMaxHP,
                                    }
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if best then
        best.effEscapePct = (best.worstPct <= 0.1) and smartEscapePct
            or math.max(smartEscapePct, math.min(92, math.ceil(best.worstPct + 12)))
        best.chainTag = best.chain > 0 and ("Chain " .. (GH.ROMAN_TIERS[best.chain] or tostring(best.chain)))
            or (best.worstPct > 0 and "1-Tick" or "Safe")
        best.summary = string.format("%s [%s | ~%.1f%%/tick | +%s/tick]",
            best.short, best.chainTag, best.worstPct, fmtNum(best.btPerTick))
    end
    GH.lastSmartPlan = best
    return best
end

function GH.getHealModeOpt()
    return extState.healPhaseOptions[extState.smartHealModeIdx] or extState.healPhaseOptions[1]
end

function GH.getSafeHealBTZone(data, activeZIdx, activeChain)
    if type(data) ~= "table" then return nil end
    local btTrain = ClientDataStorage and ClientDataStorage.BT_Training
    local btChains = ClientDataStorage and ClientDataStorage.BT_Weight
    local btVal = tonumber(data.BodyToughness) or 0
    local effMaxHP = GH.getEffectiveMaxHP(data)
    local _, btBonusPct = GH.getEquipAndPassiveBonuses(data)
    local inv = data.Inventory or {}
    local btMult = (tonumber(inv.BTMultiplier) or 1) * (1 + (btBonusPct / 100))
    local ownsChain = GH.hasOwnedTool("BTWeight")

    GH.smartZoneLocks = GH.smartZoneLocks or {}
    GH.smartZoneObsPct = GH.smartZoneObsPct or {}

    local best = nil
    for zIdx, zEntry in ipairs(smartBTZones) do
        local zPart = findZonePart("BodyToughness", zEntry.part)
        if zPart then
            local tEntry = type(btTrain) == "table" and btTrain[zIdx] or nil
            local rawDmg = (tEntry and tEntry.Damage) or GH.BT_FALLBACK_DMG[zIdx] or 50
            local minReq = rawDmg * 2
            local giveBase = (tEntry and tEntry.Give) or GH.BT_FALLBACK_GIVE[zIdx] or 5
            local bareKey = tostring(zIdx) .. ":0"
            if not GH.smartZoneLocks[bareKey] and not (zIdx == activeZIdx and (activeChain or 0) == 0) then
                local estDmg = (btVal >= minReq) and 0 or rawDmg
                local estPct = (effMaxHP > 0) and ((estDmg / effMaxHP) * 100) or 100
                local obsPct = GH.smartZoneObsPct[bareKey] or 0
                local worstPct = math.max(estPct, obsPct)
                if worstPct <= 0.25 then
                    local btTick = giveBase * btMult
                    if not best or btTick > best.btPerTick or (btTick == best.btPerTick and worstPct < best.worstPct) then
                        best = {
                            zIdx = zIdx, label = zEntry.label, short = GH.BT_SHORT_LABELS[zIdx] or zEntry.label,
                            part = zEntry.part, chain = 0, key = bareKey, worstPct = worstPct, btPerTick = btTick,
                        }
                    end
                end
            end

            if ownsChain and type(btChains) == "table" then
                for cIdx, chain in ipairs(btChains) do
                    local startBT = chain.AreaStartBT
                    local giveMulti = chain.GiveMulti or 0
                    if startBT and giveMulti > 0 then
                        local cMinReq = startBT * (2.65 ^ (zIdx - 1))
                        local cKey = tostring(zIdx) .. ":" .. tostring(cIdx)
                        if btVal >= cMinReq and not GH.smartZoneLocks[cKey] and not (zIdx == activeZIdx and activeChain == cIdx) then
                            local estPct = (effMaxHP > 0) and ((cMinReq / effMaxHP) * 100) or 100
                            local obsPct = GH.smartZoneObsPct[cKey] or 0
                            local worstPct = math.max(estPct, obsPct)
                            if worstPct <= 0.25 then
                                local btTick = giveMulti * (2 ^ (zIdx - 1)) * btMult
                                if not best or btTick > best.btPerTick or (btTick == best.btPerTick and worstPct < best.worstPct) then
                                    best = {
                                        zIdx = zIdx, label = zEntry.label, short = GH.BT_SHORT_LABELS[zIdx] or zEntry.label,
                                        part = zEntry.part, chain = cIdx, key = cKey, worstPct = worstPct, btPerTick = btTick,
                                    }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

function GH.getActiveBTFarmZone(data)
    if extState.smartBTAuto or extState.mqBTActive then
        local plan = GH.lastSmartPlan
        if not plan and data then
            plan = GH.computeSmartBTPlan(data)
        end
        if plan then return plan end
        return {
            zIdx = 0, label = "Push Up (Safe)", short = "PushUp",
            part = nil, chain = 0, effEscapePct = smartEscapePct, summary = "PushUp [Safe Starter]",
        }
    end
    local btCfg = smartBTZones[smartBTZoneIdx] or smartBTZones[1]
    return {
        zIdx = smartBTZoneIdx, label = btCfg.label, short = GH.BT_SHORT_LABELS[smartBTZoneIdx] or btCfg.label,
        part = btCfg.part, chain = -1, effEscapePct = smartEscapePct,
    }
end

-- Repairs a session baseline whose stats are 0 while the live stat is not (baseline captured before data loaded).
-- Returns true when the shard baseline was also bad, so the caller can drop the shard total counted from 0.
function GH.fixSessBase(base, data, curShards)
    if type(base) ~= "table" or type(data) ~= "table" then return false end
    local live = {
        bt = data.BodyToughness, fs = data.FistStrength, ps = data.PsychicPower,
        ms = data.MovementSpeed, jf = data.JumpForce, tok = data.Token, tokEarned = data.TokenEarned,
    }
    for k, v in pairs(live) do
        if (tonumber(base[k]) or 0) <= 0 and (tonumber(v) or 0) > 0 then base[k] = v end
    end
    if (tonumber(base.shards) or 0) <= 0 and (curShards or 0) > 0 then
        base.shards = curShards
        return true
    end
    return false
end

function GH.getZoneProgress(statKey, data, statRate)
    if not data then return nil end
    local mqNo = (data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0
    local rate = statRate or 0
    local curVal = (statKey == "BT" and (data.BodyToughness or 0))
        or (statKey == "FS" and (data.FistStrength or 0))
        or (data.PsychicPower or 0)

    local cache = GH.zoneCandCache
    if not cache then
        cache = {}
        GH.zoneCandCache = cache
    end
    local hasChainTool = (statKey == "BT") and GH.hasOwnedTool("BTWeight") or false
    local hasDumbTool = (statKey == "FS") and GH.hasOwnedTool("Fist Training2") or false
    local cacheKey = statKey .. "|" .. (hasChainTool and "1" or "0") .. "|" .. (hasDumbTool and "1" or "0")
    local candidates = cache[cacheKey]
    if not candidates then
        candidates = {}
        if statKey == "BT" then
            local btTrain = ClientDataStorage and ClientDataStorage.BT_Training
            local btChains = ClientDataStorage and ClientDataStorage.BT_Weight
            local unlocked = ClientDataStorage and ClientDataStorage.Unlocked_INFO
            local chainQuest = (unlocked and unlocked.BTWeight and unlocked.BTWeight.QuestNo) or 23
            for zIdx, entry in ipairs(zoneData.BT.zones) do
                local tEntry = btTrain and btTrain[zIdx]
                local reqVal = (tEntry and tEntry.Damage and (tEntry.Damage * 2)) or entry.req
                local giveVal = (tEntry and tEntry.Give) or 0
                local zName = GH.BT_SHORT_LABELS[zIdx] or entry.name
                table.insert(candidates, {
                    label = fmtNum(reqVal) .. " " .. zName,
                    req = reqVal,
                    mqReq = entry.mqReq or 0,
                    give = giveVal,
                    hasReqInLbl = true,
                })
            end
            if type(btChains) == "table" then
                for cIdx, chain in ipairs(btChains) do
                    local startBT = chain.AreaStartBT
                    local giveMulti = chain.GiveMulti or 0
                    if startBT and startBT < 1e90 and giveMulti > 0 then
                        local cRoman = GH.ROMAN_TIERS[cIdx] or tostring(cIdx)
                        for zIdx, zName in ipairs(GH.BT_SHORT_LABELS) do
                            local reqVal = startBT * (2.65 ^ (zIdx - 1))
                            local giveVal = giveMulti * (2 ^ (zIdx - 1))
                            if reqVal < 1e90 then
                                table.insert(candidates, {
                                    label = "Chain " .. cRoman .. " @ " .. zName,
                                    req = reqVal,
                                    mqReq = hasChainTool and 0 or chainQuest,
                                    give = giveVal,
                                    hasReqInLbl = false,
                                })
                            end
                        end
                    end
                end
            end
        elseif statKey == "FS" then
            local fsTrain = ClientDataStorage and ClientDataStorage.FS_Training
            local fsWeights = ClientDataStorage and ClientDataStorage.FS_Weight
            local unlocked = ClientDataStorage and ClientDataStorage.Unlocked_INFO
            local dumbQuest = (unlocked and unlocked["Fist Training2"] and unlocked["Fist Training2"].QuestNo) or 24
            if type(fsTrain) == "table" then
                for idx, entry in ipairs(fsTrain) do
                    local reqTbl = entry.Req or {}
                    local fsReq = reqTbl.FistStrength or 0
                    local lbl = GH.FS_SHORT_LABELS[idx] or ("Zone " .. tostring(idx))
                    if fsReq > 0 then lbl = fmtNum(fsReq) .. " " .. lbl end
                    table.insert(candidates, {
                        label = lbl,
                        req = fsReq,
                        mqReq = reqTbl.MainQuest or 0,
                        give = entry.Give or 0,
                        hasReqInLbl = fsReq > 0,
                    })
                end
            else
                for idx, entry in ipairs(zoneData.FS.zones) do
                    local lbl = GH.FS_SHORT_LABELS[idx + 1] or entry.name
                    if entry.req > 0 then lbl = fmtNum(entry.req) .. " " .. lbl end
                    table.insert(candidates, {
                        label = lbl,
                        req = entry.req,
                        mqReq = entry.mqReq or 0,
                        give = 0,
                        hasReqInLbl = entry.req > 0,
                    })
                end
            end
            if type(fsWeights) == "table" then
                for wIdx, entry in ipairs(fsWeights) do
                    local reqTbl = entry.Req or {}
                    local fsReq = reqTbl.FistStrength or 0
                    if fsReq < 1e90 then
                        local mqReq = math.max(reqTbl.MainQuest or 0, hasDumbTool and 0 or dumbQuest)
                        table.insert(candidates, {
                            label = "Dumbbell " .. (GH.ROMAN_TIERS[wIdx] or tostring(wIdx)),
                            req = fsReq,
                            mqReq = mqReq,
                            give = entry.Give or 0,
                            hasReqInLbl = false,
                        })
                    end
                end
            end
        elseif statKey == "PS" then
            local ppTrain = ClientDataStorage and ClientDataStorage.PP_Training
            if type(ppTrain) == "table" then
                for idx, entry in ipairs(ppTrain) do
                    local reqTbl = entry.Req or {}
                    local ppReq = reqTbl.PsychicPower or 0
                    local lbl = idx <= 2 and ("Meditate T" .. tostring(idx)) or (fmtNum(ppReq) .. " Zone " .. tostring(idx))
                    table.insert(candidates, {
                        label = lbl,
                        req = ppReq,
                        mqReq = reqTbl.MainQuest or 0,
                        give = entry.Give or 0,
                        hasReqInLbl = ppReq > 0,
                    })
                end
            else
                for _, entry in ipairs(zoneData.PS.zones) do
                    table.insert(candidates, {
                        label = fmtNum(entry.req) .. " " .. entry.name,
                        req = entry.req,
                        mqReq = entry.mqReq or 0,
                        give = 0,
                        hasReqInLbl = entry.req > 0,
                    })
                end
            end
        end
        cache[cacheKey] = candidates
    end

    local best = nil
    for _, c in ipairs(candidates) do
        if curVal >= c.req and mqNo >= c.mqReq then
            if not best or c.give > best.give or (c.give == best.give and c.req > best.req) then
                best = c
            end
        end
    end
    local bestGive = best and best.give or 0

    local nextStep = nil
    for _, c in ipairs(candidates) do
        if c.give > bestGive and not (curVal >= c.req and mqNo >= c.mqReq) then
            if not nextStep or c.req < nextStep.req or (c.req == nextStep.req and c.give > nextStep.give) then
                nextStep = c
            end
        end
    end

    local curLbl = best and best.label or "Starter"
    if not nextStep then
        return {
            cur = best,
            next = nil,
            etaText = "MAXED",
            shortNext = "MAXED",
            line = string.format("  %s: MAXED [%s]", statKey, curLbl),
        }
    end

    local rem = math.max(0, nextStep.req - curVal)
    local eta = rem == 0 and 0 or (rate > 0 and (rem / rate) or math.huge)
    local needMQ = mqNo < nextStep.mqReq
    local etaTxt
    if rem == 0 and needMQ then
        etaTxt = "MQ #" .. tostring(nextStep.mqReq)
    elseif needMQ then
        etaTxt = fmtTime(eta) .. " +MQ#" .. tostring(nextStep.mqReq)
    else
        etaTxt = fmtTime(eta)
    end

    local metaParts = {}
    if not nextStep.hasReqInLbl and nextStep.req > 0 then
        table.insert(metaParts, fmtNum(nextStep.req))
    end
    if bestGive > 0 and nextStep.give > bestGive then
        local ratio = nextStep.give / bestGive
        if ratio >= 10 or math.abs(ratio - math.floor(ratio + 0.5)) < 0.05 then
            table.insert(metaParts, string.format("%.0fx", ratio))
        elseif ratio < 2 then
            table.insert(metaParts, string.format("%.2fx", ratio))
        else
            table.insert(metaParts, string.format("%.1fx", ratio))
        end
    end
    local metaStr = #metaParts > 0 and (" (" .. table.concat(metaParts, ", ") .. ")") or ""
    local shortNext = nextStep.label .. metaStr .. " (" .. etaTxt .. ")"

    return {
        cur = best,
        next = nextStep,
        etaText = etaTxt,
        meta = (#metaParts > 0) and table.concat(metaParts, ", ") or nil,
        shortNext = shortNext,
        line = string.format("  %s: %s -> %s%s [%s]", statKey, etaTxt, nextStep.label, metaStr, curLbl),
    }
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
    local arb = extState.arb
    if arb:isSuspended() or guardHolding or extState.hop10THolding then return false end
    local startToolGen = arb.tool.gen
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if not (char and hum and hum.Health > 0) then return false end

    local tool = char:FindFirstChild(toolName) or (bp and bp:FindFirstChild(toolName))
    if tool and tool:IsA("Tool") then
        local newlyEquipped = false
        if tool.Parent ~= char then
            hum:EquipTool(tool)
            newlyEquipped = true
            task.wait((toolName == "BTWeight" or toolName == "Fist Training2") and 0.28 or 0.12)
            if arb.tool.gen ~= startToolGen or arb:isSuspended() or guardHolding or extState.hop10THolding then
                return false
            end
        end
        if toolName == "BTWeight" then
            if newlyEquipped then GH.lastBTW = nil end
            local env = getMainEnv()
            local data = env and env._G and env._G.ClientPlrData
            if data then GH.equipBestBTWeight(data, true) end
        elseif toolName == "Fist Training2" then
            if newlyEquipped then GH.lastFistW = nil end
            local env = getMainEnv()
            local data = env and env._G and env._G.ClientPlrData
            if data then GH.equipBestFistWeight(data, true) end
        elseif activate then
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
    params.RespectCanCollide = true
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
    elseif prevZone == "FS" and (char:FindFirstChild("Fist Training") or char:FindFirstChild("Fist Training2")) then
        hum:UnequipTools()
    elseif prevZone == "BT" and (char:FindFirstChild("Push Up") or char:FindFirstChild("BTWeight")) then
        hum:UnequipTools()
    end
end

local lastTalkTick = 0
local function talkToSathopian()
    local arb = extState.arb
    if not arb:claim("move", arb.P2, "MQ_TURNIN", 2.5) then return end
    arb:claim("tool", arb.P2, "MQ_TURNIN", 2.5)
    if tick() - lastTalkTick < 3 then
        arb:release("move", "MQ_TURNIN")
        arb:release("tool", "MQ_TURNIN")
        return
    end
    lastTalkTick = tick()
    local map = workspace:FindFirstChild("Map")
    local qnpc = map and map:FindFirstChild("QuestNPC")
    local sath = qnpc and qnpc:FindFirstChild("Sathopian")
    local sathRoot = sath and (sath:FindFirstChild("HumanoidRootPart") or sath:FindFirstChildWhichIsA("BasePart"))
    if sathRoot then
        tpTo(sathRoot.CFrame * CFrame.new(0, 0, 4))
        task.wait(0.25)
    end
    if not arb:canUse("move", arb.P2, "MQ_TURNIN") then
        arb:release("move", "MQ_TURNIN")
        arb:release("tool", "MQ_TURNIN")
        return
    end
    RemoteEvent:FireServer({ "QuestTalkStart" })
    task.wait(0.25)
    if arb:canUse("move", arb.P2, "MQ_TURNIN") then
        RemoteEvent:FireServer({ "QuestTalkEnd", "Sath" })
    end
    local msgFrame = pGui:FindFirstChild("ScreenGui") and pGui.ScreenGui:FindFirstChild("QuestMsgFrame")
    if msgFrame then
        msgFrame.Visible = false
    end
    arb:release("move", "MQ_TURNIN")
    arb:release("tool", "MQ_TURNIN")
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
    if mq and mq.Done and autoMainQuest and not guardHolding then
        task.spawn(talkToSathopian)
    end
    return claimed
end

extState.fn.claimAll = function()
    local env = getMainEnv()
    local data = env and env._G and env._G.ClientPlrData
    if not data then return 0, 0 end
    local q = claimCompletedQuests(data)
    local c = GH.claimAllCompendiumRewards(data)
    return q, c
end

function GH.claimAllCompendiumRewards(data)
    if not (data and data.Items and data.UnlocksLog) then return 0 end
    if not GH.itemConfig then
        local m = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("ItemConfig")
        if m then
            local ok, cfg = pcall(require, m)
            if ok then GH.itemConfig = cfg end
        end
    end

    local claimed = 0
    local items = data.Items
    local unlockedIdx = data.UnlocksLog.ItemIndex or {}
    local itemDefs = GH.itemConfig and GH.itemConfig.Items
    if itemDefs then
        local sentGroup = {}
        for itemKey, _ in pairs(items) do
            local def = itemDefs[itemKey]
            if def and not def.NotCollectable then
                local collKey = (def.Type == "Wing" and def.ItemGroup and itemDefs[def.ItemGroup]) and def.ItemGroup or itemKey
                if not unlockedIdx[collKey] and not sentGroup[collKey] then
                    sentGroup[collKey] = true
                    if items[collKey] then
                        RemoteEvent:FireServer({ "Claim_Collection_Reward", collKey })
                    else
                        RemoteEvent:FireServer({ "Claim_Collection_Reward", collKey, itemKey })
                    end
                    claimed += 1
                end
            end
        end
    end

    local setInfo = ClientDataStorage and ClientDataStorage.Set_INFO
    local setLog = data.UnlocksLog.SetItemLog or {}
    if type(setInfo) == "table" then
        for setId, setDef in pairs(setInfo) do
            if not setLog[tostring(setId)] and type(setDef) == "table" and type(setDef.SetItems) == "table" and #setDef.SetItems > 0 then
                local hasAll = true
                for _, reqItem in ipairs(setDef.SetItems) do
                    if not items[reqItem] then
                        hasAll = false
                        break
                    end
                end
                if hasAll then
                    RemoteEvent:FireServer({ "Claim_SetItem_Reward", setId })
                    claimed += 1
                end
            end
        end
    end
    return claimed
end

function GH.rebuildMqPairCache(mf)
    table.clear(GH.mqPairs)
    for _, d in ipairs(mf:GetDescendants()) do
        if d:IsA("TextLabel") and d.Name == "QuestTxt" and d.Parent and d.Parent:IsA("GuiObject") then
            local pLbl = d.Parent:FindFirstChild("ProgTxt")
            if pLbl and pLbl:IsA("TextLabel") then
                table.insert(GH.mqPairs, { row = d.Parent, qLbl = d, pLbl = pLbl })
            end
        end
    end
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
        local descCount = #mf:GetChildren()
        if mf ~= GH.mqFrame or mq.No ~= GH.mqNo or descCount ~= GH.mqDescCount or #GH.mqPairs == 0 then
            GH.mqFrame = mf
            GH.mqNo = mq.No
            GH.mqDescCount = descCount
            GH.rebuildMqPairCache(mf)
        else
            for _, p in ipairs(GH.mqPairs) do
                if not p.qLbl.Parent or not p.pLbl.Parent then
                    GH.rebuildMqPairCache(mf)
                    break
                end
            end
        end

        local firstTask = nil
        local bestStatTask = nil
        local incompleteCount = 0
        local allTasks = {}
        for _, pair in ipairs(GH.mqPairs) do
            if pair.row.Visible then
                local qText = pair.qLbl.Text
                local curStr, reqStr = pair.pLbl.Text:match("^%s*([^/]+)%s*/%s*([^%s]+)%s*$")
                local curVal = parseNum(curStr) or 0
                local reqVal = parseNum(reqStr) or 0
                if reqVal > 0 and curVal < reqVal then
                    incompleteCount += 1
                    local stat = nil
                    if qText:find("Body Toughness") then stat = "BodyToughness"
                    elseif qText:find("Fist Strength") then stat = "FistStrength"
                    elseif qText:find("Psychic Power") then stat = "PsychicPower"
                    elseif qText:find("Movement Speed") then stat = "MovementSpeed"
                    elseif qText:find("Jump Force") then stat = "JumpForce"
                    end
                    local taskInfo = { stat = stat, label = qText, cur = curVal, req = reqVal, prog = pair.pLbl.Text }
                    table.insert(allTasks, taskInfo)
                    if stat and not bestStatTask then
                        bestStatTask = taskInfo
                    elseif not firstTask then
                        firstTask = taskInfo
                    end
                end
            end
        end
        local chosen = bestStatTask or firstTask
        if chosen then
            chosen.incompleteCount = incompleteCount
            chosen.allTasks = allTasks
            return mq.No, chosen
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
cfgApi.refreshList = refreshList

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
-- First click arms (red, "?") for 3s; second click unloads. Prevents one misclick killing an AFK farm.
do
    local armedUntil = 0
    CloseBtn.Activated:Connect(function()
        if tick() < armedUntil then
            if teardownAll then teardownAll() end
            ScreenGui:Destroy()
            return
        end
        armedUntil = tick() + 3
        CloseBtn:SetAttribute("ArmedUntil", armedUntil)
        CloseBtn.Text = "?"
        tween(CloseBtn, { BackgroundTransparency = 0.1, BackgroundColor3 = THEME.Danger or Color3.fromRGB(150, 40, 40), TextColor3 = THEME.TextPrimary }, 0.12)
        SubLbl.Text = "Click again to unload  |  RShift hides"
        task.delay(3, function()
            if tick() >= armedUntil and CloseBtn.Parent then
                CloseBtn.Text = "X"
                tween(CloseBtn, { BackgroundTransparency = 1, BackgroundColor3 = THEME.PillBg, TextColor3 = THEME.TextSecondary }, 0.15)
                SubLbl.Text = "SPTS  |  RShift to hide"
            end
        end)
    end)
end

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
cfgApi.refreshZone = refreshZoneButtons
refreshZoneButtons()

local function setZoneExplicit(targetKey)
    local prev = activeZoneStat
    activeZoneStat = targetKey
    refreshZoneButtons()
    zoneGeneration += 1
    if prev and prev ~= activeZoneStat then stopActiveZoneTools(prev) end
    if not activeZoneStat then clearZonePlatform() end
end
extState.fn.setZone = setZoneExplicit

local function toggleZone(key)
    if activeZoneStat == key then
        setZoneExplicit(nil)
    else
        setZoneExplicit(key)
    end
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
            if extState.smartBTAuto and cfgApi.toggles.smartBTAuto then
                cfgApi.toggles.smartBTAuto.setAndApply(false)
            end
        end,
        156
    )
end)
extState.fn.setSmartBTZone = function(idx)
    if smartBTZones[idx] then
        smartBTZoneIdx = idx
        SmartBTZoneBtn.Text = smartBTZones[idx].label
        return smartBTZones[idx]
    end
    return nil
end

extState.fn.setSmartHealMode = function(target)
    local newIdx = nil
    if type(target) == "number" then
        if extState.healPhaseOptions[target] then newIdx = target end
    elseif type(target) == "string" then
        local low = string.lower(target)
        for i, opt in ipairs(extState.healPhaseOptions) do
            if opt.mode == low or string.lower(opt.state) == low then
                newIdx = i
                break
            end
        end
    end
    if not newIdx then return nil end
    local prevOpt = GH.getHealModeOpt()
    extState.smartHealModeIdx = newIdx
    local opt = extState.healPhaseOptions[newIdx]
    if cfgApi.btns.SmartHealModeBtn then
        cfgApi.btns.SmartHealModeBtn.Text = opt.label
    end
    if smartBTFarm and smartFarmState ~= "BT" and prevOpt.state ~= opt.state then
        local prevState = smartFarmState
        smartFarmState = opt.state
        extState.smartProbe = nil
        extState.smartSafeBTPlan = nil
        if prevState == "BULLY" then
            stopSoulAttackNPC()
        elseif prevState == "PS" and not activeZoneStat then
            stopActiveZoneTools("PS")
        elseif prevState == "FS" and not activeZoneStat then
            stopActiveZoneTools("FS")
        elseif prevState == "BT_SAFE" and not activeZoneStat then
            stopActiveZoneTools("BT")
        end
        GH.lastPsHealTick = 0
        GH.lastSmartSwapTick = 0
    end
    return opt
end

SmartHealModeBtn.Activated:Connect(function()
    openDropdown(
        SmartHealModeBtn,
        extState.healPhaseOptions,
        function(i) return i == extState.smartHealModeIdx end,
        function(i)
            extState.fn.setSmartHealMode(i)
        end,
        164
    )
end)

function GH.formatMobSetLabel(mobSet)
    local names = {}
    for _, m in ipairs(smartFarmMobs) do
        if mobSet[m.spawnKey] then
            table.insert(names, m.label)
        end
    end
    if #names == 0 then
        mobSet["1"] = true
        return "City Bully"
    elseif #names == 1 then
        return names[1]
    elseif #names == 2 then
        return names[1] .. ", " .. names[2]
    end
    return tostring(#names) .. " Areas"
end

function GH.getOrderedMobKeys(mobSet)
    local out = {}
    for _, m in ipairs(smartFarmMobs) do
        if mobSet[m.spawnKey] then
            table.insert(out, m.spawnKey)
        end
    end
    if #out == 0 then
        mobSet["1"] = true
        table.insert(out, "1")
    end
    return out
end

SmartMobBtn.Text = GH.formatMobSetLabel(extState.smartFarmMobSet)
SmartMobBtn.Activated:Connect(function()
    openDropdown(
        SmartMobBtn,
        smartFarmMobs,
        function(_, opt) return extState.smartFarmMobSet[opt.spawnKey] == true end,
        function(_, opt)
            local wasOn = extState.smartFarmMobSet[opt.spawnKey] == true
            if wasOn then
                local cnt = 0
                for _, v in pairs(extState.smartFarmMobSet) do if v then cnt += 1 end end
                if cnt > 1 then
                    extState.smartFarmMobSet[opt.spawnKey] = nil
                end
            else
                extState.smartFarmMobSet[opt.spawnKey] = true
            end
            SmartMobBtn.Text = GH.formatMobSetLabel(extState.smartFarmMobSet)
        end,
        164,
        true
    )
end)

if cfgApi.btns.CombatAreasBtn then
    local caBtn = cfgApi.btns.CombatAreasBtn
    caBtn.Text = GH.formatMobSetLabel(extState.combatCycleMobs)
    caBtn.Activated:Connect(function()
        openDropdown(
            caBtn,
            smartFarmMobs,
            function(_, opt) return extState.combatCycleMobs[opt.spawnKey] == true end,
            function(_, opt)
                local wasOn = extState.combatCycleMobs[opt.spawnKey] == true
                if wasOn then
                    local cnt = 0
                    for _, v in pairs(extState.combatCycleMobs) do if v then cnt += 1 end end
                    if cnt > 1 then
                        extState.combatCycleMobs[opt.spawnKey] = nil
                    end
                else
                    extState.combatCycleMobs[opt.spawnKey] = true
                end
                caBtn.Text = GH.formatMobSetLabel(extState.combatCycleMobs)
            end,
            164,
            true
        )
    end)
end

if cfgApi.btns.CycleDelayBtn then
    local cdBtn = cfgApi.btns.CycleDelayBtn
    cdBtn.Activated:Connect(function()
        openDropdown(
            cdBtn,
            extState.cycleDelayOptions,
            function(i) return i == extState.combatCycleDelayIdx end,
            function(i, opt)
                extState.combatCycleDelayIdx = i
                cdBtn.Text = opt.label
            end,
            136
        )
    end)
end

if cfgApi.btns.CombatMobBtn then
    local cBtn = cfgApi.btns.CombatMobBtn
    cBtn.Activated:Connect(function()
        openDropdown(
            cBtn,
            combatTargetOptions,
            function(i) return i == combatTargetIdx end,
            function(i, opt)
                combatTargetIdx = i
                cBtn.Text = opt.label
            end,
            156
        )
    end)
end

extState.fn.setTargetMob = function(query, additive)
    local q = string.lower(tostring(query or "")):gsub("^%s+", ""):gsub("%s+$", "")
    if q == "all" then
        for _, m in ipairs(smartFarmMobs) do
            extState.smartFarmMobSet[m.spawnKey] = true
        end
        if cfgApi.btns.SmartMobBtn then cfgApi.btns.SmartMobBtn.Text = GH.formatMobSetLabel(extState.smartFarmMobSet) end
        combatTargetIdx = 1
        if cfgApi.btns.CombatMobBtn then cfgApi.btns.CombatMobBtn.Text = combatTargetOptions[1].label end
        return GH.formatMobSetLabel(extState.smartFarmMobSet)
    end
    local pickedMob = nil
    for _, m in ipairs(smartFarmMobs) do
        if m.spawnKey == q or string.lower(m.label):find(q, 1, true) then
            pickedMob = m
            break
        end
    end
    if not pickedMob then return nil end
    if not additive then
        table.clear(extState.smartFarmMobSet)
    end
    extState.smartFarmMobSet[pickedMob.spawnKey] = true
    if cfgApi.btns.SmartMobBtn then cfgApi.btns.SmartMobBtn.Text = GH.formatMobSetLabel(extState.smartFarmMobSet) end
    for i, opt in ipairs(combatTargetOptions) do
        if opt.spawnKey == pickedMob.spawnKey then
            combatTargetIdx = i
            if cfgApi.btns.CombatMobBtn then cfgApi.btns.CombatMobBtn.Text = opt.label end
            break
        end
    end
    return GH.formatMobSetLabel(extState.smartFarmMobSet)
end

if cfgApi.btns.ClaimCompBtn then
    cfgApi.btns.ClaimCompBtn.Activated:Connect(function()
        local env = getMainEnv()
        local data = env and env._G and env._G.ClientPlrData
        if data then
            local n = GH.claimAllCompendiumRewards(data)
            ZoneStatusLbl.Text = string.format("Claimed %d Compendium / Set reward(s).", n)
        end
    end)
end

if cfgApi.btns.BestGearBtn then
    cfgApi.btns.BestGearBtn.Activated:Connect(function()
        RemoteEvent:FireServer({ "InvRequest", "EquipBestEquipment_Request" })
        ZoneStatusLbl.Text = "Equipped best armor/equipment from Inventory."
    end)
end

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
        local cleaned = (EscapeInput.Text or ""):gsub("[^%d%.]", "")
        local num = tonumber(cleaned)
        if num then
            smartEscapePct = math.clamp(math.floor(num), 1, 95)
            EscapePctBtn.Text = tostring(smartEscapePct) .. "%"
        end
    end
    EscapeInput.Visible = false
    EscapePctBtn.Visible = true
end)

extState.fn.setEscapePct = function(pct)
    local n = tonumber(pct)
    if not n then return nil end
    smartEscapePct = math.clamp(math.floor(n), 1, 95)
    EscapePctBtn.Text = tostring(smartEscapePct) .. "%"
    return smartEscapePct
end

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
cfgApi.setRange = setRangeDisplay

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
    if GH.charDiedConn then
        pcall(function() GH.charDiedConn:Disconnect() end)
        GH.charDiedConn = nil
    end
    local hum = char:WaitForChild("Humanoid", 5)
    if hum then
        GH.charDiedConn = track(hum.Died:Connect(function()
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                lastDeathCFrame = root.CFrame
            end
            GH.lastDeathTs = tick()
            if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                local rDelay = extState.respawnDelay or 0
                local rMsg = (rDelay > 0)
                    and string.format("Player died — Auto Respawn will recover in **%ds**.", rDelay)
                    or "Player died — Auto Respawn will recover & resume."
                task.spawn(extState.fn.sendDiscordAlert, "Character Died", rMsg, 0xEF4444)
            end
        end))
    end
end

if LocalPlayer.Character then
    hookCharacter(LocalPlayer.Character)
end

track(LocalPlayer.CharacterAdded:Connect(function(char)
    if not ScreenGui.Parent then return end
    if extState.fn.onGuardRespawn then
        extState.fn.onGuardRespawn()
    else
        guardHolding = false
    end
    GH.lastDeathTs = nil
    GH.introSeenSince = nil
    GH.lastLegW = nil
    GH.lastBTW = nil
    GH.lastFistW = nil
    if extState.fn.resetLoopTransientState then extState.fn.resetLoopTransientState() end
    hookCharacter(char)
    task.wait(1.0)
    if not ScreenGui.Parent or LocalPlayer.Character ~= char then return end
    if autoRespawn and tpBackOnRespawn and lastDeathCFrame and not autoTP and not activeZoneStat and not autoMainQuest and not smartBTFarm and not extState.mqBTActive and extState.arb:canUse("move", extState.arb.P6, "RESPAWN_BACK") then
        tpTo(lastDeathCFrame)
        lastDeathCFrame = nil
    end
    local env = getMainEnv()
    local data = env and env._G and env._G.ClientPlrData
    if autoBestWeight then
        equipBestWeight()
    end
    if data then
        if autoBestBTWeight then GH.equipBestBTWeight(data) end
        if autoBestFistWeight then GH.equipBestFistWeight(data) end
    end
    if autoMed then
        task.spawn(function()
            local bp = LocalPlayer:FindFirstChild("Backpack") or LocalPlayer:WaitForChild("Backpack", 3)
            if bp and not bp:FindFirstChild("Meditate") and not char:FindFirstChild("Meditate") then
                bp:WaitForChild("Meditate", 4)
            end
            if autoMed and LocalPlayer.Character == char and ScreenGui.Parent and extState.arb:claim("tool", extState.arb.P6, "PASSIVE_MED", 2.0) then
                applyMeditation(true)
            end
        end)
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
-- Auto TP loop (P6 Passive)
task.spawn(function()
    while ScreenGui.Parent do
        if autoTP and #waypoints > 0 and extState.arb:claim("move", extState.arb.P6, "AUTO_TP", TP_DELAY + 0.5) then
            for _, wp in ipairs(waypoints) do
                if not autoTP or not ScreenGui.Parent or not extState.arb:claim("move", extState.arb.P6, "AUTO_TP", TP_DELAY + 0.5) then break end
                tpTo(wp)
                task.wait(TP_DELAY)
            end
            extState.arb:release("move", "AUTO_TP")
        else
            extState.arb:release("move", "AUTO_TP")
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
                GH.introSeenSince = GH.introSeenSince or tick()
                local anchorTs = GH.lastDeathTs or GH.introSeenSince
                local waitLeft = (extState.respawnDelay or 0) - (tick() - anchorTs)
                if waitLeft <= 0 then
                    fireButton(playBtn)
                    RemoteEvent:FireServer({ "Respawn" })
                    task.wait(1.5)
                else
                    task.wait(math.min(0.4, waitLeft))
                end
            else
                GH.introSeenSince = nil
                task.wait(0.4)
            end
        else
            GH.introSeenSince = nil
            task.wait(0.5)
        end
    end
end)

-- Auto Train (MS / JF) loop (P6 remote-only + starter tool pulse, halts on P0 suspend)
local mqTrainMS, mqTrainJF = false, false
task.spawn(function()
    while ScreenGui.Parent do
        if not extState.arb:isSuspended() then
            if autoMS or mqTrainMS then
                RemoteEvent:FireServer({ "Add_MS_Request" })
            end
            if autoJF or mqTrainJF then
                RemoteEvent:FireServer({ "Add_JF_Request" })
            end
            if not guardHolding and not extState.hop10THolding and extState.arb:canUse("tool", extState.arb.P4, "AUTO_ZONE") then
                local ch = LocalPlayer.Character
                local starterTool = ch and (ch:FindFirstChild("Fist Training") or ch:FindFirstChild("Push Up"))
                if starterTool and (tick() - (GH.lastStarterPulseTick or 0)) >= 0.35 then
                    GH.lastStarterPulseTick = tick()
                    pcall(function() starterTool:Activate() end)
                end
            end
        end
        task.wait(TRAIN_DELAY)
    end
end)

-- Auto Hit NPCs + Environmental LOS + Smart Range Skills + Combat Area Cycle
local mqKillBully = false
GH.clearedTreeParts = GH.clearedTreeParts or {}
GH.hiddenClutterParts = GH.hiddenClutterParts or {}
GH.spawnKeyLabels = {}
for _, m in ipairs(smartFarmMobs) do
    GH.spawnKeyLabels[m.spawnKey] = m.label
end

function GH.getSpawnCenter(spawnKey)
    GH.spawnCenters = GH.spawnCenters or {}
    local cached = GH.spawnCenters[spawnKey]
    if typeof(cached) == "Vector3" then return cached end
    local ms = workspace:FindFirstChild("MonsterSpawns")
    local sFolder = ms and ms:FindFirstChild(tostring(spawnKey))
    if not sFolder then return nil end
    local sum, cnt = Vector3.zero, 0
    for _, c in ipairs(sFolder:GetChildren()) do
        if c:IsA("BasePart") and c.Name ~= "CenterPart" then
            sum += c.Position
            cnt += 1
        end
    end
    if cnt > 0 then
        local avg = sum / cnt
        GH.spawnCenters[spawnKey] = avg
        return avg
    end
    local cp = sFolder:FindFirstChild("CenterPart")
    if cp and cp:IsA("BasePart") then
        GH.spawnCenters[spawnKey] = cp.Position
        return cp.Position
    end
    return nil
end

function GH.getMonsterAreaKey(pos)
    local bestKey, bestDist = nil, 380
    for _, m in ipairs(smartFarmMobs) do
        local cPos = GH.getSpawnCenter(m.spawnKey)
        if cPos then
            local d = (pos - cPos).Magnitude
            if d <= bestDist then
                bestDist = d
                bestKey = m.spawnKey
            end
        end
    end
    return bestKey
end

function GH.collectMonsters(maxRange, preferType)
    local monsters = workspace:FindFirstChild("Monsters")
    local char = LocalPlayer.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    local out = {}
    if not (monsters and myRoot) then return out end

    local refCache = GH.mobRefCache
    if not refCache then
        refCache = setmetatable({}, { __mode = "k" })
        GH.mobRefCache = refCache
    end

    local maxR = maxRange or math.huge
    for _, m in ipairs(monsters:GetChildren()) do
        local refs = refCache[m]
        if not refs or not (refs.hum and refs.hum.Parent and refs.root and refs.root.Parent) then
            refs = {
                hum = m:FindFirstChildOfClass("Humanoid"),
                root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart"),
            }
            refCache[m] = refs
        end
        local hum, root = refs.hum, refs.root
        if hum and hum.Health > 0 and root then
            local rPos = root.Position
            local d = (rPos - myRoot.Position).Magnitude
            if d <= maxR then
                if not refs.areaPos or (rPos - refs.areaPos).Magnitude > 45 then
                    refs.areaKey = GH.getMonsterAreaKey(rPos)
                    refs.areaPos = rPos
                end
                local areaKey = refs.areaKey
                local match = (preferType == nil)
                    or (type(preferType) == "table" and areaKey and preferType[areaKey] == true)
                    or (type(preferType) == "string" and areaKey == preferType)
                if match then
                    table.insert(out, {
                        model = m,
                        root = root,
                        hum = hum,
                        hp = hum.Health,
                        dist = d,
                        areaKey = areaKey,
                    })
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if math.abs(a.hp - b.hp) > 1 then
            return a.hp < b.hp
        end
        return a.dist < b.dist
    end)
    return out
end

local function getNearestMonster(maxRange, preferType)
    local cands = GH.collectMonsters(maxRange, preferType)
    local best = cands[1]
    if best then
        return best.root, best.dist, best.areaKey
    end
    return nil, nil, nil
end

function GH.getAreaHPAttributes(areaKey)
    if not areaKey then return nil end
    GH.areaAttrCache = GH.areaAttrCache or {}
    if GH.areaAttrCache[areaKey] then return GH.areaAttrCache[areaKey] end
    local ms = workspace:FindFirstChild("MonsterSpawns")
    local f = ms and ms:FindFirstChild(tostring(areaKey))
    local cp = f and f:FindFirstChild("CenterPart")
    if not cp then return nil end
    local hp = cp:GetAttribute("HP")
    if type(hp) ~= "number" or hp <= 0 then return nil end
    local info = {
        hp = hp,
        bt = tonumber(cp:GetAttribute("BT")) or 0,
        fs = tonumber(cp:GetAttribute("FS")) or 0,
        pp = tonumber(cp:GetAttribute("PP")) or 0,
    }
    GH.areaAttrCache[areaKey] = info
    return info
end

function GH.getSplitPlan(data, areaKey, nearMelee, inSoulRange)
    local plan = GH._splitPlan or { skills = {} }
    GH._splitPlan = plan
    table.clear(plan.skills)
    plan.oneShotCount = 0
    plan.totalEnabled = 0
    plan.allOneShot = false
    if not (data and areaKey) then return plan end

    local mobAttr = GH.getAreaHPAttributes(areaKey)
    if not mobAttr then return plan end

    local fs = data.FistStrength or 0
    local pp = data.PsychicPower or 0
    local mqNo = (data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0
    local guideBonus = math.max(tonumber(LocalPlayer:GetAttribute("GuideDamageBonus")) or 0, 0) / 100 + 1

    local function fistKills(mult)
        return fs > mobAttr.bt and (fs * 0.8 * mult * guideBonus) >= mobAttr.hp
    end

    local function regSkill(skillName, isOneShot)
        plan.totalEnabled += 1
        if isOneShot then
            plan.skills[skillName] = true
            plan.oneShotCount += 1
        end
    end

    if nearMelee then regSkill("Punch", fistKills(1)) end
    if mqNo >= 5 and fs >= 1000 then regSkill("SpherePunch", fistKills(3)) end
    if mqNo >= 11 and fs >= 100000 then regSkill("BulletPunch", fistKills(1.5)) end
    if useExtraSkills then
        if mqNo >= 25 and nearMelee then regSkill("SlamHammer", fistKills(4)) end
        if mqNo >= 26 then
            regSkill("SwordRain", pp > mobAttr.pp and (pp * guideBonus * 25 >= mobAttr.hp or fistKills(3)))
        end
        if mqNo >= 40 then
            regSkill("DragonBreath", fistKills(4))
            if nearMelee then
                regSkill("PoisonBubble", fistKills(4))
                regSkill("QuickSlash", fistKills(4))
            end
        end
    end
    if mqNo >= 12 and inSoulRange then
        regSkill("SoulAttack", pp * guideBonus >= mobAttr.pp * 111)
    end

    plan.allOneShot = (plan.totalEnabled > 0 and plan.oneShotCount == plan.totalEnabled)
    return plan
end

function GH.canOneShotAllAttacks(data, areaKey, nearMelee, inSoulRange)
    return GH.getSplitPlan(data, areaKey, nearMelee, inSoulRange).allOneShot
end

local function initLOSModule()
local NON_BLOCKING_MAP_CONTAINERS = {
    Training_Collisions = true,
    Safezones = true,
    Respawns = true,
    AFK_JS = true,
    AFK_MS = true,
    Training_WarnBbGuis = true,
    ProximityPrompts = true,
    SurfaceGuis = true,
}

local function isNonBlockingMapPart(inst, map)
    if not inst or not inst.Parent then return true end
    if inst == workspace.Terrain then return false end
    local cur = inst
    while cur and cur ~= map and cur ~= workspace do
        if NON_BLOCKING_MAP_CONTAINERS[cur.Name] or cur.Name == "WaterWalkFloor" or cur.Name == "NPC_WaterWalkFloor" then
            return true
        end
        cur = cur.Parent
    end
    if (GH.clearedTreeParts and GH.clearedTreeParts[inst])
        or (GH.hiddenClutterParts and GH.hiddenClutterParts[inst]) then
        return false
    end
    -- Skip invisible emitter/glow boxes (e.g. LightPart/Smoke) and non-collide/non-query foliage bushes.
    if not inst.CanCollide and (inst.Transparency >= 0.95 or not inst.CanQuery) then
        return true
    end
    return false
end

local function rayIntersectsPartOBB(fromPos, delta, part, pad)
    local cf = part.CFrame
    local lp0 = cf:PointToObjectSpace(fromPos)
    local ld = cf:VectorToObjectSpace(delta)
    local hx = part.Size.X * 0.5 + pad
    local hy = part.Size.Y * 0.5 + pad
    local hz = part.Size.Z * 0.5 + pad
    local tMin, tMax = 0, 1

    local function checkAxis(o, d, h)
        if math.abs(d) < 1e-6 then
            return o >= -h and o <= h
        end
        local invD = 1 / d
        local t1 = (-h - o) * invD
        local t2 = (h - o) * invD
        if t1 > t2 then t1, t2 = t2, t1 end
        if t1 > tMin then tMin = t1 end
        if t2 < tMax then tMax = t2 end
        return tMin <= tMax
    end

    return checkAxis(lp0.X, ld.X, hx)
        and checkAxis(lp0.Y, ld.Y, hy)
        and checkAxis(lp0.Z, ld.Z, hz)
        and tMax >= 0 and tMin <= 1
end

local LOS_GRID_CELL = 64

function GH.indexLOSPart(d)
    local map = workspace:FindFirstChild("Map")
    if not (map and d and d.Parent and d:IsA("BasePart")) then return end
    if d.CanQuery then return end
    local sz = d.Size
    local maxExt = math.max(sz.X, sz.Y, sz.Z) * 0.5
    if (d.Position.Y + maxExt) < 240 or maxExt >= 450 then return end
    if maxExt < 1.2 and math.min(sz.X, sz.Y, sz.Z) < 1.0 then return end
    if isNonBlockingMapPart(d, map) then return end

    local grid = GH.losGrid
    if not grid then grid = {}; GH.losGrid = grid end
    local indexed = GH.losGridParts
    if not indexed then indexed = setmetatable({}, { __mode = "k" }); GH.losGridParts = indexed end
    if indexed[d] then return end
    indexed[d] = true

    local cf, pos = d.CFrame, d.Position
    local rx = (math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z) * 0.5
    local rz = (math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z) * 0.5
    local x0 = math.floor((pos.X - rx) / LOS_GRID_CELL)
    local x1 = math.floor((pos.X + rx) / LOS_GRID_CELL)
    local z0 = math.floor((pos.Z - rz) / LOS_GRID_CELL)
    local z1 = math.floor((pos.Z + rz) / LOS_GRID_CELL)
    if (x1 - x0 + 1) * (z1 - z0 + 1) > 256 then return end
    for gx = x0, x1 do
        local col = grid[gx]
        if not col then col = {}; grid[gx] = col end
        for gz = z0, z1 do
            local bucket = col[gz]
            if not bucket then bucket = {}; col[gz] = bucket end
            bucket[#bucket + 1] = d
        end
    end
end

function GH.ensureLOSGrid()
    local map = workspace:FindFirstChild("Map")
    if not map then return nil end
    if GH.losGridMap == map and (GH.losGridReady or GH.losGridBuilding) then
        return GH.losGrid
    end
    GH.losGridMap = map
    GH.losGrid = {}
    GH.losGridParts = setmetatable({}, { __mode = "k" })
    GH.losGridReady = false
    GH.losGridBuilding = true
    local myMap = map
    task.spawn(function()
        local sliceStart = os.clock()
        local desc = myMap:GetDescendants()
        for i = 1, #desc do
            if not ScreenGui.Parent or GH.losGridMap ~= myMap then return end
            local d = desc[i]
            if d:IsA("BasePart") and not d.CanQuery then
                GH.indexLOSPart(d)
            end
            if i % 96 == 0 and (os.clock() - sliceStart) >= 0.004 then
                task.wait()
                sliceStart = os.clock()
            end
        end
        if GH.losGridMap == myMap then
            GH.losGridReady = true
            GH.losGridBuilding = false
        end
    end)
    return GH.losGrid
end

task.spawn(function()
    task.wait(0.2)
    GH.ensureLOSGrid()
end)

local losSeenCells, losCheckedParts = {}, setmetatable({}, { __mode = "k" })
local losQueryStamp = 0

local function queryLOSGridSegment(fromPos, toPos, pad, map, targetModel)
    local grid = GH.ensureLOSGrid()
    if not grid or next(grid) == nil then return nil end
    local delta = toPos - fromPos
    local dist = delta.Magnitude
    if dist < 1.2 then return nil end
    losQueryStamp += 1
    local stamp = losQueryStamp
    local steps = math.max(1, math.ceil(dist / (LOS_GRID_CELL * 0.45)))
    for s = 0, steps do
        local pt = fromPos + delta * (s / steps)
        local gx0 = math.floor((pt.X - pad - 1) / LOS_GRID_CELL)
        local gx1 = math.floor((pt.X + pad + 1) / LOS_GRID_CELL)
        local gz0 = math.floor((pt.Z - pad - 1) / LOS_GRID_CELL)
        local gz1 = math.floor((pt.Z + pad + 1) / LOS_GRID_CELL)
        for gx = gx0, gx1 do
            local col = grid[gx]
            if col then
                for gz = gz0, gz1 do
                    local ck = gx * 65536 + gz
                    if losSeenCells[ck] ~= stamp then
                        losSeenCells[ck] = stamp
                        local bucket = col[gz]
                        if bucket then
                            for i = 1, #bucket do
                                local p = bucket[i]
                                if losCheckedParts[p] ~= stamp then
                                    losCheckedParts[p] = stamp
                                    if p.Parent and not (targetModel and p:IsDescendantOf(targetModel))
                                        and not isNonBlockingMapPart(p, map)
                                        and rayIntersectsPartOBB(fromPos, delta, p, pad) then
                                        return p
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function queryLOSGridPoint(pos, radius, map)
    local grid = GH.ensureLOSGrid()
    if not grid then return nil end
    local x0 = math.floor((pos.X - radius) / LOS_GRID_CELL)
    local x1 = math.floor((pos.X + radius) / LOS_GRID_CELL)
    local z0 = math.floor((pos.Z - radius) / LOS_GRID_CELL)
    local z1 = math.floor((pos.Z + radius) / LOS_GRID_CELL)
    local checked = {}
    for gx = x0, x1 do
        local col = grid[gx]
        if col then
            for gz = z0, z1 do
                local bucket = col[gz]
                if bucket then
                    for i = 1, #bucket do
                        local p = bucket[i]
                        if not checked[p] and p.Parent then
                            checked[p] = true
                            if not isNonBlockingMapPart(p, map) then
                                local lp = p.CFrame:PointToObjectSpace(pos)
                                local hx, hy, hz = p.Size.X * 0.5, p.Size.Y * 0.5, p.Size.Z * 0.5
                                local cx = math.clamp(lp.X, -hx, hx)
                                local cy = math.clamp(lp.Y, -hy, hy)
                                local cz = math.clamp(lp.Z, -hz, hz)
                                local d2 = (lp.X - cx) ^ 2 + (lp.Y - cy) ^ 2 + (lp.Z - cz) ^ 2
                                if d2 <= radius * radius then
                                    return p
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function getMapOverlapParams(map)
    if not map then return nil end
    if GH.losMapOvParams and GH.losMapOvTarget == map then
        return GH.losMapOvParams
    end
    local ov = OverlapParams.new()
    ov.FilterType = Enum.RaycastFilterType.Include
    ov.FilterDescendantsInstances = { map }
    GH.losMapOvParams = ov
    GH.losMapOvTarget = map
    return ov
end

function GH.buildLOSParams(ignoreMobModel)
    local char = LocalPlayer.Character
    local mons = workspace:FindFirstChild("Monsters")
    local eff = workspace:FindFirstChild("Effects")
    local map = workspace:FindFirstChild("Map")
    if GH.losParams and GH.losChar == char and GH.losMons == mons and GH.losEff == eff
        and GH.losMap == map and (mons or not ignoreMobModel) then
        return GH.losParams
    end
    local excl = {}
    if char then table.insert(excl, char) end
    if mons then table.insert(excl, mons) end
    if eff then table.insert(excl, eff) end
    if not mons and ignoreMobModel and ignoreMobModel.Parent then table.insert(excl, ignoreMobModel) end
    if map then
        for name in pairs(NON_BLOCKING_MAP_CONTAINERS) do
            local child = map:FindFirstChild(name)
            if child then table.insert(excl, child) end
        end
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = excl
    if mons or not ignoreMobModel then
        GH.losParams = params
        GH.losChar = char
        GH.losMons = mons
        GH.losEff = eff
        GH.losMap = map
    end
    return params
end

local function raycastSolidSegment(fromPos, toPos, params, map, targetModel)
    local curFrom = fromPos
    for _ = 1, 4 do
        local rem = toPos - curFrom
        local remDist = rem.Magnitude
        if remDist < 1.0 then return nil end
        local hit = workspace:Raycast(curFrom, rem, params)
        if not hit then return nil end
        local inst = hit.Instance
        if not (targetModel and inst:IsDescendantOf(targetModel)) and not isNonBlockingMapPart(inst, map) then
            return inst
        end
        local step = math.min(remDist, hit.Distance + 0.15)
        curFrom = curFrom + rem.Unit * step
    end
    return nil
end

local function findSegmentBlocker(fromPos, toPos, params, map, targetModel, gridPad)
    local hit = raycastSolidSegment(fromPos, toPos, params, map, targetModel)
    if hit then return hit end
    return queryLOSGridSegment(fromPos, toPos, gridPad or 0.6, map, targetModel)
end

function GH.hasClearLOS(fromPos, toPos, targetModel, ignoreWidth)
    local delta = toPos - fromPos
    local dist = delta.Magnitude
    if dist < 2 then return true, nil end
    local params = GH.buildLOSParams(targetModel)
    local map = workspace:FindFirstChild("Map")

    local centerHit = findSegmentBlocker(fromPos, toPos, params, map, targetModel, 0.4)
    if centerHit then return false, centerHit end

    if not ignoreWidth and dist >= 3.5 then
        local dir = delta.Unit
        local sideLen = math.max(1, dist - 0.8)
        local flat = Vector3.new(delta.X, 0, delta.Z)
        if flat.Magnitude > 0.05 then
            local right = Vector3.new(flat.Z, 0, -flat.X).Unit
            local sideDelta = dir * sideLen
            for _, sign in ipairs({ 1, -1 }) do
                local sFrom = fromPos + right * (2.2 * sign)
                local sideHit = findSegmentBlocker(sFrom, sFrom + sideDelta, params, map, targetModel, 0.45)
                if sideHit then return false, sideHit end
            end
        end
        -- Check lower waist clearance without false-triggering on flat ground/dirt slabs beneath feet
        local lowFrom = fromPos - Vector3.new(0, 0.35, 0)
        local lowHit = findSegmentBlocker(lowFrom, lowFrom + dir * sideLen, params, map, targetModel, 0.35)
        if lowHit then return false, lowHit end
    end
    return true, nil
end

function GH.resolveClearAimPos(fromPos, cand, needLOS, losCache)
    local rootPos = cand.root.Position
    if not needLOS then
        return true, nil, rootPos
    end
    if losCache then
        local cached = losCache[cand.model]
        if cached then return cached[1], cached[2], cached[3] end
    end
    local clear, blocker = GH.hasClearLOS(fromPos, rootPos, cand.model)
    local aimPos = rootPos
    if not clear then
        for _, dy in ipairs({ 2.0, 2.5 }) do
            local highAim = rootPos + Vector3.new(0, dy, 0)
            local highClear = GH.hasClearLOS(fromPos, highAim, cand.model)
            if highClear then
                clear, blocker, aimPos = true, nil, highAim
                break
            end
        end
    end
    if losCache then
        losCache[cand.model] = { clear, blocker, aimPos }
    end
    return clear, blocker, aimPos
end

function GH.isSpotOpen(cand)
    local map = workspace:FindFirstChild("Map")
    local ov = getMapOverlapParams(map)
    if ov then
        for _, p in ipairs(workspace:GetPartBoundsInRadius(cand, 2.5, ov)) do
            if not isNonBlockingMapPart(p, map) then
                return false
            end
        end
    end
    if map and queryLOSGridPoint(cand, 2.6, map) then
        return false
    end
    local params = GH.buildLOSParams(nil)
    local tHit = workspace:Raycast(cand + Vector3.new(0, 4.5, 0), Vector3.new(0, -5.0, 0), params)
    if tHit and not isNonBlockingMapPart(tHit.Instance, map) and tHit.Position.Y > (cand.Y - 0.5) then
        return false
    end
    return true
end

local function findWalkableGroundY(x, z, refY)
    local map = workspace:FindFirstChild("Map")
    local origin = Vector3.new(x, refY + 24, z)
    local down = Vector3.new(0, -52, 0)
    local char = LocalPlayer.Character
    local mons = workspace:FindFirstChild("Monsters")
    local eff = workspace:FindFirstChild("Effects")
    local solidParams = GH.solidFloorParams
    if not solidParams or GH.solidFloorChar ~= char or GH.solidFloorMons ~= mons then
        solidParams = RaycastParams.new()
        solidParams.FilterType = Enum.RaycastFilterType.Exclude
        local excl = {}
        if char then table.insert(excl, char) end
        if mons then table.insert(excl, mons) end
        if eff then table.insert(excl, eff) end
        if map then
            for name in pairs(NON_BLOCKING_MAP_CONTAINERS) do
                local child = map:FindFirstChild(name)
                if child then table.insert(excl, child) end
            end
        end
        solidParams.FilterDescendantsInstances = excl
        solidParams.RespectCanCollide = true
        GH.solidFloorParams = solidParams
        GH.solidFloorChar = char
        GH.solidFloorMons = mons
    end
    local hit = workspace:Raycast(origin, down, solidParams)
    local bestY = (hit and not isNonBlockingMapPart(hit.Instance, map) and hit.Position.Y) or nil
    if map then
        local grid = GH.ensureLOSGrid()
        if grid then
            local gx = math.floor(x / LOS_GRID_CELL)
            local gz = math.floor(z / LOS_GRID_CELL)
            local col = grid[gx]
            local bucket = col and col[gz]
            if bucket then
                for i = 1, #bucket do
                    local p = bucket[i]
                    if p.Parent and p.CanCollide
                        and not (GH.hiddenClutterParts and GH.hiddenClutterParts[p])
                        and not (GH.clearedTreeParts and GH.clearedTreeParts[p])
                        and not isNonBlockingMapPart(p, map)
                        and rayIntersectsPartOBB(origin, down, p, 0.1) then
                        local topY = p.Position.Y + p.Size.Y * 0.5
                        if topY <= refY + 22 and topY >= refY - 20 and (not bestY or topY > bestY) then
                            bestY = topY
                        end
                    end
                end
            end
        end
        if bestY and (bestY > refY + 22 or bestY < refY - 20) then
            bestY = nil
        end
    end
    return bestY
end

function GH.findClearAttackVantage(targetRoot, extraCands)
    local tPos = targetRoot.Position
    local tModel = targetRoot.Parent
    local headTarget = tPos + Vector3.new(0, 2.2, 0)
    local baseAngles = 12
    local radii = { 13, 23, 35, 48 }

    local function countClearCands(cand)
        if not extraCands or #extraCands <= 1 then return 1 end
        local score = 0
        for i = 1, math.min(4, #extraCands) do
            local ec = extraCands[i]
            if ec.root and ec.root.Parent and (GH.hasClearLOS(cand, ec.root.Position, ec.model, true)
                or GH.hasClearLOS(cand, ec.root.Position + Vector3.new(0, 2.2, 0), ec.model, true)) then
                score += 1
            end
        end
        return score
    end

    local bestCF, bestAim, bestScore = nil, tPos, -1
    -- Pass 1: search grounded open spots so the character does not fall back behind walls when Auto Fly is OFF
    for _, rad in ipairs(radii) do
        for a = 0, baseAngles - 1 do
            local ang = (a / baseAngles) * math.pi * 2
            local cx = tPos.X + math.cos(ang) * rad
            local cz = tPos.Z + math.sin(ang) * rad
            local gy = findWalkableGroundY(cx, cz, tPos.Y)
            if gy then
                local cand = Vector3.new(cx, gy + 3.2, cz)
                if GH.isSpotOpen(cand) then
                    for _, aimCheck in ipairs({ tPos, headTarget }) do
                        if GH.hasClearLOS(cand, aimCheck, tModel, false) then
                            local sc = countClearCands(cand)
                            if sc > bestScore then
                                bestScore = sc
                                bestCF = CFrame.new(cand, aimCheck)
                                bestAim = aimCheck
                                if sc >= math.min(3, extraCands and #extraCands or 1) then
                                    return bestCF, bestAim
                                end
                            end
                            break
                        end
                    end
                end
            end
        end
        if bestCF then return bestCF, bestAim end
    end

    -- Pass 2: elevated open spots if all grounded approaches are walled in
    for _, h in ipairs({ 8, 15, 24 }) do
        for _, rad in ipairs({ 14, 24, 38 }) do
            for a = 0, 7 do
                local ang = (a / 8) * math.pi * 2
                local cand = Vector3.new(tPos.X + math.cos(ang) * rad, tPos.Y + h, tPos.Z + math.sin(ang) * rad)
                if GH.isSpotOpen(cand) then
                    for _, aimCheck in ipairs({ tPos, headTarget }) do
                        if GH.hasClearLOS(cand, aimCheck, tModel, false) then
                            return CFrame.new(cand, aimCheck), aimCheck
                        end
                    end
                end
            end
        end
    end

    local skyFallback = tPos + Vector3.new(0, 24, 0)
    return CFrame.new(skyFallback, tPos), tPos
end
end
initLOSModule()

local mqHealingWait = false
local lastSoulTarget = nil
local lastSoulTick = 0
extState.fn.resetLoopTransientState = function()
    mqHealingWait = false
    extState.smartSafeBTPlan = nil
    if smartFarmState == "PS" or smartFarmState == "FS" or smartFarmState == "BT_SAFE" then
        smartFarmState = "BT"
        pcall(clearZonePlatform)
    end
end
stopSoulAttackNPC = function()
    if lastSoulTarget then
        lastSoulTarget = nil
        RemoteEvent:FireServer({ "Skill_SoulAttack_End" })
    end
end

function GH.isSkillReady(skillName)
    return tick() >= (GH.skillCooldowns[skillName] or 0)
end

function GH.markSkillUsed(skillName, customCd)
    GH.skillCooldowns[skillName] = tick() + (customCd or 1.02)
end

function GH.canUseSkill(skillName, customCd)
    if GH.isSkillReady(skillName) then
        GH.markSkillUsed(skillName, customCd)
        return true
    end
    return false
end

task.spawn(function()
    local skillCtx = { hand = "Right", face = nil, splitPlan = nil, isSplit = false }
    local COMBAT_SKILL_DEFS = {
        { name = "BulletPunch", isFast = true,  distKey = "range", los = true,  splitOrder = 1, dpsOrder = 7, reqMq = 11, reqFs = 100000, extra = false,
          fire = function(ctx, tgt, aimPos)
              local tp = aimPos or tgt.root.Position
              ctx.face(tp)
              ctx.hand = (ctx.hand == "Right") and "Left" or "Right"
              RemoteEvent:FireServer({ "Skill_BulletPunch", ctx.hand, tp })
          end },
        { name = "SpherePunch", isFast = false, distKey = "range", los = true,  splitOrder = 2, dpsOrder = 6, reqMq = 5,  reqFs = 1000,   extra = false,
          fire = function(ctx, tgt, aimPos)
              local tp = aimPos or tgt.root.Position
              ctx.face(tp)
              RemoteEvent:FireServer({ "Skill_SpherePunch", tp })
          end },
        { name = "SwordRain",   isFast = false, fixedDist = 200,   los = false, splitOrder = 3, dpsOrder = 5, reqMq = 26, reqFs = 0,      extra = true,
          fire = function(_, tgt) RemoteEvent:FireServer({ "Skill_SwordRain", tgt.root }) end },
        { name = "DragonBreath", isFast = false, distKey = "range", los = true, splitOrder = 4, dpsOrder = 4, reqMq = 40, reqFs = 0,      extra = true,
          fire = function(_, tgt) RemoteEvent:FireServer({ "Skill_DragonBreath", tgt.root }) end },
        { name = "SlamHammer",  isFast = false, fixedDist = 28,    los = false, splitOrder = 5, dpsOrder = 1, reqMq = 25, reqFs = 0,      extra = true,
          fire = function(_, tgt) RemoteEvent:FireServer({ "Skill_SlamHammer", tgt.root }) end },
        { name = "PoisonBubble", isFast = false, fixedDist = 28,   los = false, splitOrder = 6, dpsOrder = 2, reqMq = 40, reqFs = 0,      extra = true,
          fire = function(_, tgt) RemoteEvent:FireServer({ "Skill_PoisonBubble", tgt.root }) end },
        { name = "QuickSlash",  isFast = false, fixedDist = 28,    los = false, splitOrder = 7, dpsOrder = 3, reqMq = 40, reqFs = 0,      extra = true,
          fire = function(_, tgt) RemoteEvent:FireServer({ "Skill_QuickSlash", tgt.root }) end },
        { name = "Punch",       isFast = true,  fixedDist = 17,    los = false, splitOrder = 8, dpsOrder = 8, reqMq = 0,  reqFs = 0,      extra = false,
          fire = function(ctx)
              ctx.hand = (ctx.hand == "Right") and "Left" or "Right"
              RemoteEvent:FireServer({ "Skill_Punch", ctx.hand })
          end },
    }
    local skillOrderBuf = table.clone(COMBAT_SKILL_DEFS)
    local function sortSkillsFn(a, b)
        if skillCtx.isSplit then
            local sp = skillCtx.splitPlan
            local aOne = sp.skills[a.name] == true
            local bOne = sp.skills[b.name] == true
            if aOne ~= bOne then return aOne end
            return a.splitOrder < b.splitOrder
        end
        return a.dpsOrder < b.dpsOrder
    end
    local function setCombatStatus(txt, col)
        local lbl = cfgApi.btns.CombatStatusLbl
        if lbl then
            if col then lbl.TextColor3 = col end
            local shardLine = GH.shardRateLine
            if shardLine and (smartBTFarm or autoHitNPC or extState.combatCycleEnabled or (GH.shardTrack and GH.shardTrack.gained > 0)) then
                lbl.Text = txt .. "\n" .. shardLine
            else
                lbl.Text = txt
            end
        end
    end
    while ScreenGui.Parent do
        local arb = extState.arb
        local inSmartFarm = (smartBTFarm and smartFarmState == "BULLY" and not mqKillBully)
        local inCycle = (extState.combatCycleEnabled and not mqKillBully and not smartBTFarm and not extState.mqBTActive and not activeZoneStat and arb:canUse("move", arb.P5, "COMBAT"))
        local combatActive = (autoHitNPC or mqKillBully or inSmartFarm or inCycle)
        if combatActive and not arb:isSuspended() and not guardHolding and not extState.hop10THolding then
            local combatPrio = mqKillBully and arb.P2 or (inSmartFarm and arb.P3 or arb.P5)
            local combatOwner = mqKillBully and "MQ_COMBAT" or (inSmartFarm and "BT_FARM" or "COMBAT")
            local hasMoveLease = arb:claim("move", combatPrio, combatOwner, 0.8)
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
                    setCombatStatus("Combat: MQ Healing Wait (Anchored @ Y460)", THEME.WarningBorder)
                    task.wait(0.25)
                    continue
                elseif myRoot and myRoot.Anchored then
                    myRoot.Anchored = false
                end
            else
                mqHealingWait = false
                if myRoot and myRoot.Anchored then myRoot.Anchored = false end
            end

            -- Handle Combat Area Cycle (every N sec or when current area cleared after 1.8s settle)
            if inCycle and myRoot and hum and hum.Health > 0 then
                local cycleKeys = GH.getOrderedMobKeys(extState.combatCycleMobs)
                GH.cycleIdx = GH.cycleIdx or 1
                if GH.cycleIdx > #cycleKeys then GH.cycleIdx = 1 end
                local curKey = cycleKeys[GH.cycleIdx]
                local cPos = GH.getSpawnCenter(curKey)
                local delayOpt = extState.cycleDelayOptions[extState.combatCycleDelayIdx] or extState.cycleDelayOptions[3]
                local maxSec = delayOpt and delayOpt.val or 10

                if not GH.cycleCurKey or not extState.combatCycleMobs[GH.cycleCurKey] then
                    GH.cycleCurKey = curKey
                    GH.cycleArrivedAt = tick()
                    if cPos then tpTo(CFrame.new(cPos + Vector3.new(0, 6, 0))) end
                else
                    local elapsed = tick() - (GH.cycleArrivedAt or 0)
                    local aliveHere = getNearestMonster(360, curKey)
                    if elapsed >= maxSec or (elapsed >= 2.2 and not aliveHere) then
                        GH.cycleIdx = (GH.cycleIdx % #cycleKeys) + 1
                        curKey = cycleKeys[GH.cycleIdx]
                        GH.cycleCurKey = curKey
                        GH.cycleArrivedAt = tick()
                        cPos = GH.getSpawnCenter(curKey)
                        if cPos then tpTo(CFrame.new(cPos + Vector3.new(0, 6, 0))) end
                    elseif cPos and (myRoot.Position - cPos).Magnitude > 300 then
                        tpTo(CFrame.new(cPos + Vector3.new(0, 6, 0)))
                    end
                end
            else
                GH.cycleCurKey = nil
                GH.cycleArrivedAt = nil
            end

            local range = (mqKillBully or inSmartFarm) and math.huge or (inCycle and 360 or npcMaxRange)
            local cOpt = combatTargetOptions[combatTargetIdx]
            local preferType = (mqKillBully and mqKillSpawnKey)
                or (inSmartFarm and (GH.smartActiveMobKey or extState.smartFarmMobSet))
                or (inCycle and GH.cycleCurKey)
                or (cOpt and cOpt.spawnKey)
                or nil
            local cands = GH.collectMonsters(range, preferType)
            local primary = cands[1]
            if primary and myRoot then
                if hasMoveLease and (tpToNPC or mqKillBully) and primary.dist > 7.5 then
                    local behindPos = (primary.root.CFrame * CFrame.new(0, 5.5, 4.5)).Position
                    if (not extState.smartCombatLOS) or (GH.isSpotOpen(behindPos) and GH.hasClearLOS(behindPos, primary.root.Position, primary.model, false)) then
                        tpTo(CFrame.new(behindPos, primary.root.Position))
                    elseif (tick() - (GH.lastVantageTpAt or 0)) >= 0.35 then
                        local envNow = getMainEnv()
                        local dNow = envNow and envNow._G and envNow._G.ClientPlrData
                        local curMq = (dNow and dNow.QuestData and dNow.QuestData.MainQuest and dNow.QuestData.MainQuest.No) or 0
                        local curFs = (dNow and dNow.FistStrength) or 0
                        local meleeOnly = (curMq < 5 or curFs < 1000)
                        GH.lastVantageTpAt = tick()
                        if meleeOnly then
                            tpTo(CFrame.new(primary.root.Position + Vector3.new(0, 5.5, 0), primary.root.Position))
                        else
                            local vCF = GH.findClearAttackVantage(primary.root)
                            tpTo(vCF)
                        end
                    end
                end

                local now = tick()
                GH.splitReservations = GH.splitReservations or {}
                for mModel, expAt in pairs(GH.splitReservations) do
                    if expAt <= now or not mModel.Parent then
                        GH.splitReservations[mModel] = nil
                    end
                end

                local env = getMainEnv()
                local data = env and env._G and env._G.ClientPlrData
                local mqNo = (data and data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0
                local fs = (data and data.FistStrength) or 0
                local pp = (data and data.PsychicPower) or 0
                local hasX2 = (data and data.Inventory and data.Inventory.x2SkillSpeed) == true

                local myPos = myRoot.Position
                local primaryDist = (primary.root.Position - myPos).Magnitude
                local inSoulRange = (mqNo >= 12 and primaryDist <= 500 and primaryDist < (pp / 10000))
                local splitPlan = GH.getSplitPlan(
                    data,
                    primary.areaKey,
                    (primaryDist <= 17 or tpToNPC or mqKillBully),
                    inSoulRange
                )
                local isSplit = extState.splitAttacks and (#cands >= 2) and (splitPlan.oneShotCount >= 1)

                local usedThisTick = {}
                local losCache = {}
                local function checkCandLOS(cand)
                    if not extState.smartCombatLOS then
                        return true, nil, cand.root.Position
                    end
                    return GH.resolveClearAimPos(myPos, cand, true, losCache)
                end

                local function faceHorizontal(aimPos)
                    if not hasMoveLease then return end
                    local flat = Vector3.new(aimPos.X - myRoot.Position.X, 0, aimPos.Z - myRoot.Position.Z)
                    if flat.Magnitude > 1 then
                        myRoot.CFrame = CFrame.new(myRoot.Position, myRoot.Position + flat)
                        myPos = myRoot.Position
                    end
                end

                local function pickTarget(maxDist, needLOS, allowReserved, preferFullHP)
                    if not isSplit then
                        local d = (primary.root.Position - myPos).Magnitude
                        if d <= maxDist then
                            local clear, _, aimPos = checkCandLOS(primary)
                            if (not needLOS) or clear then
                                return primary, d, (needLOS and aimPos or primary.root.Position)
                            end
                        end
                        -- Fall back to any clear in-range target when primary is LOS-blocked.
                        if needLOS then
                            for _, c in ipairs(cands) do
                                if c ~= primary then
                                    local cd = (c.root.Position - myPos).Magnitude
                                    if cd <= maxDist then
                                        local clear, _, aimPos = checkCandLOS(c)
                                        if clear then
                                            return c, cd, aimPos
                                        end
                                    end
                                end
                            end
                        end
                        return nil, nil, nil
                    end
                    local fallback, fallbackDist, fallbackAim = nil, nil, nil
                    for _, c in ipairs(cands) do
                        if not usedThisTick[c.model] and (allowReserved or not GH.splitReservations[c.model]) then
                            local d = (c.root.Position - myPos).Magnitude
                            if d <= maxDist then
                                local clear, _, aimPos = checkCandLOS(c)
                                local resolvedAim = needLOS and aimPos or c.root.Position
                                if (not needLOS) or clear then
                                    if not preferFullHP then
                                        return c, d, resolvedAim
                                    end
                                    local maxHp = c.hum.MaxHealth
                                    if maxHp <= 0 or c.hp >= maxHp * 0.99 then
                                        return c, d, resolvedAim
                                    elseif not fallback then
                                        fallback, fallbackDist, fallbackAim = c, d, resolvedAim
                                    end
                                end
                            end
                        end
                    end
                    return fallback, fallbackDist, fallbackAim
                end

                local cdFast = hasX2 and 0.27 or 0.52
                local cdSlow = hasX2 and 0.52 or 1.02
                local FIST_STAGGER = 0.16
                local fistReady = (now - (GH.lastFistFire or 0)) >= FIST_STAGGER
                local firedFist = false
                local missedForLOS = false

                local function tryFireSkill(skillName, cd, maxDist, needLOS, fireFn)
                    if firedFist or not fistReady or not GH.isSkillReady(skillName) then return false end
                    local skillOneShot = isSplit and (splitPlan.skills[skillName] == true)
                    local tgt, _, aimPos = pickTarget(maxDist, needLOS, false, skillOneShot)
                    if not tgt and not isSplit then
                        tgt, _, aimPos = pickTarget(maxDist, needLOS, true, false)
                    end
                    if not tgt then
                        if needLOS and primary.dist <= maxDist then
                            missedForLOS = true
                        end
                        return false
                    end
                    GH.markSkillUsed(skillName, cd)
                    GH.lastFistFire = now
                    firedFist = true
                    fireFn(skillCtx, tgt, aimPos)
                    usedThisTick[tgt.model] = true
                    if skillOneShot then
                        GH.splitReservations[tgt.model] = now + 0.65
                    end
                    return true
                end

                -- Evaluate hoisted skill definitions without per-tick table/closure allocations
                skillCtx.face = faceHorizontal
                skillCtx.isSplit = isSplit
                skillCtx.splitPlan = splitPlan
                table.sort(skillOrderBuf, sortSkillsFn)

                local function runSkillPass()
                    for _, s in ipairs(skillOrderBuf) do
                        local isOn = (not s.extra or useExtraSkills) and mqNo >= s.reqMq and fs >= s.reqFs
                        if isOn then
                            local sCd = s.isFast and cdFast or cdSlow
                            local sDist = s.fixedDist or range
                            if tryFireSkill(s.name, sCd, sDist, s.los, s.fire) then
                                return true
                            end
                        end
                    end
                    return false
                end

                local hasLOS, hitBlocker = checkCandLOS(primary)
                local canReposition = hasMoveLease and extState.smartCombatLOS and (extState.smartRepositionLOS or tpToNPC or mqKillBully or inSmartFarm or inCycle)
                -- In focus mode, reposition BEFORE skills fire if primary target is LOS-blocked (prevents SwordRain from skipping movement)
                if not isSplit and not hasLOS and fistReady and canReposition and primary.dist <= range
                    and (now - (GH.lastVantageTpAt or 0)) >= 0.35 then
                    local vantageCF = GH.findClearAttackVantage(primary.root, cands)
                    GH.lastVantageTpAt = now
                    tpTo(vantageCF)
                    myPos = vantageCF.Position
                    table.clear(losCache)
                    hasLOS, hitBlocker = GH.resolveClearAimPos(myPos, primary, true, losCache)
                end

                runSkillPass()

                if not firedFist and missedForLOS and canReposition and (now - (GH.lastVantageTpAt or 0)) >= 0.35 then
                    local vantageCF = GH.findClearAttackVantage(primary.root, cands)
                    GH.lastVantageTpAt = now
                    tpTo(vantageCF)
                    myPos = vantageCF.Position
                    table.clear(losCache)
                    hasLOS, hitBlocker = GH.resolveClearAimPos(myPos, primary, true, losCache)
                    if hasLOS or isSplit then
                        runSkillPass()
                    end
                end

                -- Psychic channel runs independently of Fist debounce (simultaneous kill on another target!)
                local soulLimit = math.min(500, pp / 10000)
                local blockSoulForMed = (not hasMoveLease) and (char and char:FindFirstChild("Meditate") ~= nil)
                if mqNo >= 12 and soulLimit > 2 and not blockSoulForMed then
                    local soulOneShot = isSplit and (splitPlan.skills.SoulAttack == true)
                    local soulInterval = soulOneShot and 0.42 or 0.55
                    local curSoulModel = lastSoulTarget and lastSoulTarget.Parent
                    local curSoulHum = curSoulModel and curSoulModel:FindFirstChildOfClass("Humanoid")
                    local holdingLiveSplit = soulOneShot and curSoulHum and curSoulHum.Health > 0
                        and ((now - lastSoulTick) < soulInterval)
                    if not holdingLiveSplit then
                        local soulTgt = pickTarget(soulLimit, false, false, soulOneShot)
                        if not soulTgt and not isSplit then
                            soulTgt = pickTarget(soulLimit, false, true, false)
                        end
                        if soulTgt then
                            if soulTgt.root ~= lastSoulTarget or (now - lastSoulTick) >= soulInterval then
                                lastSoulTarget = soulTgt.root
                                lastSoulTick = now
                                RemoteEvent:FireServer({ "Skill_SoulAttack_NPC", soulTgt.root })
                                if soulOneShot then
                                    GH.splitReservations[soulTgt.model] = now + 0.65
                                end
                            end
                        else
                            stopSoulAttackNPC()
                        end
                    end
                else
                    stopSoulAttackNPC()
                end

                local mLabel = (primary.areaKey and GH.spawnKeyLabels[primary.areaKey]) or "Mob"
                local losTxt = hasLOS and "Clear" or ("Blocked(" .. (hitBlocker and hitBlocker.Name or "Obj") .. ")")
                local modeTxt = splitPlan.allOneShot and isSplit
                    and string.format(" | Split (%d targets)", #cands)
                    or (isSplit and string.format(" | Split (%d 1-Shot, %d targets)", splitPlan.oneShotCount, #cands)
                        or (extState.splitAttacks and #cands >= 2 and " | Focus (Not 1-Shot)" or ""))
                local cycleTxt = inCycle and string.format(" | Cycle: %s (%.1fs)", mLabel, math.max(0, ((extState.cycleDelayOptions[extState.combatCycleDelayIdx] or extState.cycleDelayOptions[3]).val) - (tick() - (GH.cycleArrivedAt or tick())))) or ""
                setCombatStatus(string.format("Target: %s (%.0fm) | LOS: %s%s%s", mLabel, primaryDist, losTxt, modeTxt, cycleTxt), hasLOS and THEME.SuccessText or THEME.WarningBorder)
            else
                stopSoulAttackNPC()
                if inCycle and GH.cycleCurKey then
                    local rem = math.max(0, ((extState.cycleDelayOptions[extState.combatCycleDelayIdx] or extState.cycleDelayOptions[3]).val) - (tick() - (GH.cycleArrivedAt or tick())))
                    setCombatStatus(string.format("Cycle: Waiting spawn @ %s (%.1fs)", GH.spawnKeyLabels[GH.cycleCurKey] or "Area", rem), THEME.AccentBright)
                else
                    setCombatStatus("Combat: Searching for targets...", THEME.TextSecondary)
                end
            end
            task.wait(SKILL_DELAY)
        else
            arb:release("move", "COMBAT")
            mqHealingWait = false
            GH.cycleCurKey = nil
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and hrp.Anchored then hrp.Anchored = false end
            stopSoulAttackNPC()
            setCombatStatus("Combat: Idle", THEME.TextSecondary)
            task.wait(0.25)
        end
    end
end)

-- Fast Configurable BT + Multi-Mob Farm + 10T Low-HP Server Hop loop
local function getMobAreaCFrame(spawnKey)
    local cPos = GH.getSpawnCenter(spawnKey or "1")
    if cPos then
        return CFrame.new(cPos + Vector3.new(0, 6, 0))
    end
    return CFrame.new(550, 252, 600)
end

local function get10THopSafeCFrame()
    local safeDestOpt = extState.safeDestOptions[extState.safeEscapeDestIdx] or extState.safeDestOptions[1]
    return (safeDestOpt and resolveMapLocCFrame(safeDestOpt)) or CFrame.new(445, 251, 882)
end

task.spawn(function()
    while ScreenGui.Parent do
        local env = getMainEnv()
        local data = env and env._G and env._G.ClientPlrData
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local mqDrivingBT = (extState.mqBTActive == true) and (not smartBTFarm)
        local effectiveBTFarm = (smartBTFarm == true) or (extState.mqBTActive == true)
        local useSmartPlan = (extState.smartBTAuto == true) or mqDrivingBT
        if useSmartPlan and data and ((tick() - (GH.lastPlanCalcTick or 0)) >= 1.0 or not GH.lastSmartPlan) then
            GH.lastPlanCalcTick = tick()
            GH.computeSmartBTPlan(data)
        end
        local activePlan = GH.getActiveBTFarmZone(data)
        local activePart = activePlan.part
        local activeEscapePct = activePlan.effEscapePct or smartEscapePct
        local lava2Part = (extState.hopOn10TLowHP or extState.hop10THolding) and findZonePart("BodyToughness", "LavaPart2") or nil
        local insideLava2 = (lava2Part and root and isInsidePart(root.Position, lava2Part)) or false
        local targeting10T = (activePart == "LavaPart2" and effectiveBTFarm and smartFarmState == "BT") or insideLava2

        if extState.hop10THolding then
            local safeCF = get10THopSafeCFrame()
            if root and lava2Part and (root.Position - lava2Part.Position).Magnitude < 60 then
                tpTo(safeCF)
            end
            local hpPct = (hum and hum.Health > 0 and hum.MaxHealth > 0) and (hum.Health / hum.MaxHealth) or 0
            if not extState.hopOn10TLowHP or (not extState.hopBusy and hpPct >= 0.99 and (tick() - (extState.last10THopTry or 0)) >= 2.5) then
                extState.hop10THolding = false
            end
            task.wait(0.25)
            continue
        end

        if extState.arb:isSuspended() then
            extState.arb:release("move", "BT_FARM")
            extState.arb:release("tool", "BT_FARM")
            if smartFarmState == "PS" or smartFarmState == "FS" or smartFarmState == "BT_SAFE" then
                local prevState = smartFarmState
                smartFarmState = "BT"
                extState.smartSafeBTPlan = nil
                if not activeZoneStat then
                    stopActiveZoneTools(prevState == "PS" and "PS" or (prevState == "FS" and "FS" or "BT"))
                end
            end
            task.wait(0.35)
            continue
        end

        if extState.hopOn10TLowHP and not guardHolding and targeting10T and hum and root and hum.Health > 0 and hum.MaxHealth > 0 then
            local hpPct = hum.Health / hum.MaxHealth
            if hpPct <= (activeEscapePct / 100) then
                extState.hop10THolding = true
                extState.arb:preempt(extState.arb.P1, "HOP_10T", 4.0)
                clearZonePlatform()
                pcall(stopSoulAttackNPC)
                tpTo(get10THopSafeCFrame())
                if cfgApi.btns.FarmStatusLbl then
                    cfgApi.btns.FarmStatusLbl.TextColor3 = THEME.DangerText
                    cfgApi.btns.FarmStatusLbl.Text = string.format("10T Low HP (%.0f%%) -> Escaped & hopping server!", hpPct * 100)
                end
                if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                    task.spawn(extState.fn.sendDiscordAlert, "10T Low-HP Escape", string.format("HP dropped to %.0f%% in 10T Lava2 -> Escaped & hopping server.", hpPct * 100), 0xF59E0B)
                end
                task.wait(0.08)
                if not extState.hopBusy and (tick() - (extState.last10THopTry or 0)) >= 8 and extState.fn.smartHop then
                    extState.last10THopTry = tick()
                    task.spawn(extState.fn.smartHop, nil, true, "10T Low-HP Escape")
                end
                task.wait(0.25)
                continue
            end
        end

        local btPrio = mqDrivingBT and extState.arb.P2 or extState.arb.P3
        local btOwner = mqDrivingBT and "MQ_BT" or "BT_FARM"
        if effectiveBTFarm and not guardHolding and extState.arb:claim("move", btPrio, btOwner, 1.5) then
            extState.arb:claim("tool", btPrio, btOwner, 1.5)
            if hum and root and hum.Health > 0 and hum.MaxHealth > 0 then
                local hpPct = hum.Health / hum.MaxHealth
                local mobKeys = GH.getOrderedMobKeys(extState.smartFarmMobSet)
                GH.smartMobIdx = GH.smartMobIdx or 1
                if GH.smartMobIdx > #mobKeys then GH.smartMobIdx = 1 end

                local use10THopInstead = extState.hopOn10TLowHP and activePart == "LavaPart2"
                local healOpt = mqDrivingBT and extState.healPhaseOptions[4] or GH.getHealModeOpt()
                if not use10THopInstead and smartFarmState == "BT" and hpPct <= (activeEscapePct / 100) then
                    smartFarmState = healOpt.state
                    extState.smartProbe = nil
                    extState.smartSafeBTPlan = nil
                    clearZonePlatform()
                    if healOpt.state == "BULLY" then
                        GH.smartMobArrive = tick()
                        tpTo(getMobAreaCFrame(mobKeys[GH.smartMobIdx]))
                    else
                        GH.lastPsHealTick = 0
                        GH.lastPsPlatCheck = 0
                        GH.lastSmartSwapTick = 0
                        if (healOpt.state == "PS" or healOpt.state == "FS") and (char:FindFirstChild("BTWeight") or char:FindFirstChild("Push Up")) then
                            pcall(function() hum:UnequipTools() end)
                            GH.lastBTW = nil
                        end
                    end
                elseif (smartFarmState == "BULLY" or smartFarmState == "PS" or smartFarmState == "FS" or smartFarmState == "BT_SAFE") and hpPct >= 0.99 then
                    local prevState = smartFarmState
                    smartFarmState = "BT"
                    extState.smartProbe = nil
                    extState.smartSafeBTPlan = nil
                    stopSoulAttackNPC()
                    if prevState == "PS" then
                        clearZonePlatform()
                        if not autoMed and not activeZoneStat then
                            if char:FindFirstChild("Meditate") then
                                pcall(function() hum:UnequipTools() end)
                            end
                            RemoteEvent:FireServer({ "Meditation_Request", false })
                        end
                    elseif prevState == "FS" or prevState == "BT_SAFE" then
                        clearZonePlatform()
                        if not activeZoneStat then
                            pcall(function() hum:UnequipTools() end)
                            GH.lastBTW = nil
                            GH.lastFistW = nil
                        end
                    end
                end

                if smartFarmState == "BT" then
                    GH.smartActiveMobKey = nil
                    if (activePlan.zIdx or 0) == 0 or not activePart then
                        local safeCF = get10THopSafeCFrame()
                        if (root.Position - safeCF.Position).Magnitude > 60 then
                            tpTo(safeCF)
                        end
                        if (tick() - (GH.lastSmartSwapTick or 0)) >= 0.65 then
                            GH.lastSmartSwapTick = tick()
                            task.spawn(equipToolByName, "Push Up", true)
                        end
                    else
                    local btPart = findZonePart("BodyToughness", activePart)
                    if btPart and not isInsidePart(root.Position, btPart) then
                        tpTo(CFrame.new(btPart.Position + Vector3.new(0, 2, 0)))
                    end
                    -- Live zero-gain & tick-damage self-calibration in Super Smart BT
                    if useSmartPlan and data and btPart and isInsidePart(root.Position, btPart) and activePlan.lockKey then
                        local pr = extState.smartProbe
                        local curBT = data.BodyToughness or 0
                        if not pr or pr.lockKey ~= activePlan.lockKey then
                            extState.smartProbe = { lockKey = activePlan.lockKey, enterBT = curBT, lastHP = hum.Health, zeroHits = 0 }
                        else
                            local dHP = pr.lastHP - hum.Health
                            if dHP > 0.5 then
                                local hitPct = (dHP / hum.MaxHealth) * 100
                                GH.smartZoneObsPct[activePlan.lockKey] = math.max(GH.smartZoneObsPct[activePlan.lockKey] or 0, hitPct)
                                if curBT < (activePlan.minReq or 0) then
                                    if (curBT - pr.enterBT) <= 0 then
                                        pr.zeroHits += 1
                                        if pr.zeroHits >= ((hitPct >= 15) and 1 or 2) then
                                            GH.smartZoneLocks[activePlan.lockKey] = activePlan.minReq
                                            extState.smartProbe = nil
                                            GH.computeSmartBTPlan(data)
                                        end
                                    else
                                        pr.enterBT = curBT
                                        pr.zeroHits = 0
                                    end
                                end
                                if (hum.Health <= dHP * 1.15 or hitPct > 82) and not use10THopInstead then
                                    extState.smartProbe = nil
                                    GH.computeSmartBTPlan(data)
                                    smartFarmState = healOpt.state
                                    GH.smartSafeBTPlan = nil
                                    GH.safeBTProbe = nil
                                    clearZonePlatform()
                                end
                            end
                            pr.lastHP = hum.Health
                        end
                    end
                    if useSmartPlan then
                        if (activePlan.chain or 0) > 0 then
                            if (tick() - (GH.lastSmartSwapTick or 0)) >= 0.45 then
                                if not char:FindFirstChild("BTWeight") or not char:FindFirstChild("SPTS_BT_Weight") or GH.lastBTW ~= activePlan.chain then
                                    GH.lastSmartSwapTick = tick()
                                    task.spawn(function()
                                        local startGen = extState.arb.tool.gen
                                        local tool = char:FindFirstChild("BTWeight") or (LocalPlayer:FindFirstChild("Backpack") and LocalPlayer.Backpack:FindFirstChild("BTWeight"))
                                        if tool and tool:IsA("Tool") then
                                            if tool.Parent ~= char then hum:EquipTool(tool); task.wait(0.28) end
                                            if extState.arb.tool.gen ~= startGen or smartFarmState ~= "BT" or extState.arb:isSuspended() or guardHolding then return end
                                            if GH.lastBTW ~= activePlan.chain or not char:FindFirstChild("SPTS_BT_Weight") then
                                                RemoteEvent:FireServer({ "BTWeight_Request", activePlan.chain })
                                                GH.lastBTW = activePlan.chain
                                            end
                                            local sg = pGui and pGui:FindFirstChild("ScreenGui")
                                            local btwf = sg and sg:FindFirstChild("BTWeightFrame")
                                            if btwf and btwf.Visible then btwf.Visible = false end
                                        end
                                    end)
                                end
                            end
                        elseif char:FindFirstChild("BTWeight") then
                            hum:UnequipTools()
                            GH.lastBTW = nil
                        end
                    elseif extState.smartFarmSwapTools and (tick() - (GH.lastSmartSwapTick or 0)) >= 0.45 then
                        if (not char:FindFirstChild("BTWeight") or not char:FindFirstChild("SPTS_BT_Weight")) and GH.hasOwnedTool("BTWeight") then
                            GH.lastSmartSwapTick = tick()
                            task.spawn(equipToolByName, "BTWeight", true)
                        end
                    end
                    end
                elseif smartFarmState == "BULLY" then
                    local activeKey = mobKeys[GH.smartMobIdx]
                    GH.smartActiveMobKey = activeKey
                    local mobCF = getMobAreaCFrame(activeKey)
                    local aliveNear = getNearestMonster(340, activeKey)
                    if not aliveNear and #mobKeys > 1 and (tick() - (GH.smartMobArrive or 0)) >= 2.2 then
                        GH.smartMobIdx = (GH.smartMobIdx % #mobKeys) + 1
                        activeKey = mobKeys[GH.smartMobIdx]
                        GH.smartActiveMobKey = activeKey
                        mobCF = getMobAreaCFrame(activeKey)
                        GH.smartMobArrive = tick()
                        tpTo(mobCF)
                    elseif (root.Position - mobCF.Position).Magnitude > 220 then
                        GH.smartMobArrive = tick()
                        tpTo(mobCF)
                    end
                    if extState.smartFarmSwapTools and (tick() - (GH.lastSmartSwapTick or 0)) >= 0.45 then
                        if (not char:FindFirstChild("Fist Training2") or not char:FindFirstChild("SPTS_Dumbell_Weight") or not GH.lastFistW) and GH.hasOwnedTool("Fist Training2") then
                            GH.lastSmartSwapTick = tick()
                            task.spawn(equipToolByName, "Fist Training2", true)
                        end
                    end
                elseif smartFarmState == "PS" then
                    GH.smartActiveMobKey = nil
                    local bestPS = data and getBestZone("PS", data) or nil
                    if bestPS and bestPS.part and bestPS.part.Parent then
                        if not isInsidePart(root.Position, bestPS.part) then
                            if char:FindFirstChild("Meditate") then
                                pcall(function() hum:UnequipTools() end)
                                task.wait(0.05)
                            end
                            ensureAirPlatform(bestPS.part)
                            tpTo(CFrame.new(bestPS.part.Position + Vector3.new(0, 2, 0)))
                            task.wait(0.06)
                        elseif (tick() - (GH.lastPsPlatCheck or 0)) >= 1.0 then
                            GH.lastPsPlatCheck = tick()
                            ensureAirPlatform(bestPS.part)
                        end
                    else
                        clearZonePlatform()
                        local safeCF = get10THopSafeCFrame()
                        if (root.Position - safeCF.Position).Magnitude > 60 then
                            tpTo(safeCF)
                        end
                    end
                    if not char:FindFirstChild("Meditate") and (tick() - (GH.lastPsHealTick or 0)) >= 0.6 then
                        GH.lastPsHealTick = tick()
                        task.spawn(applyMeditation, true)
                    end
                elseif smartFarmState == "FS" then
                    GH.smartActiveMobKey = nil
                    local bestFS = data and getBestZone("FS", data) or nil
                    if bestFS and bestFS.part and bestFS.part.Parent then
                        if not isInsidePart(root.Position, bestFS.part) then
                            ensureAirPlatform(bestFS.part)
                            tpTo(CFrame.new(bestFS.part.Position + Vector3.new(0, 2, 0)))
                            task.wait(0.05)
                        elseif (tick() - (GH.lastPsPlatCheck or 0)) >= 1.0 then
                            GH.lastPsPlatCheck = tick()
                            ensureAirPlatform(bestFS.part)
                        end
                    else
                        clearZonePlatform()
                        local safeCF = get10THopSafeCFrame()
                        if (root.Position - safeCF.Position).Magnitude > 60 then
                            tpTo(safeCF)
                        end
                    end
                    local fsTool = GH.hasOwnedTool("Fist Training2") and "Fist Training2" or "Fist Training"
                    if (tick() - (GH.lastSmartSwapTick or 0)) >= 0.6 then
                        local held = char:FindFirstChild(fsTool)
                        local needEquip = (not held)
                            or (fsTool == "Fist Training2" and autoBestFistWeight and (not char:FindFirstChild("SPTS_Dumbell_Weight") or not GH.lastFistW))
                        if needEquip then
                            GH.lastSmartSwapTick = tick()
                            task.spawn(equipToolByName, fsTool, true)
                        elseif fsTool == "Fist Training" and held then
                            GH.lastSmartSwapTick = tick()
                            pcall(function() held:Activate() end)
                        end
                    end
                elseif smartFarmState == "BT_SAFE" then
                    GH.smartActiveMobKey = nil
                    local safePlan = data and GH.getSafeHealBTZone(data, activePlan.zIdx, activePlan.chain or 0) or nil
                    extState.smartSafeBTPlan = safePlan
                    local safePart = safePlan and findZonePart("BodyToughness", safePlan.part) or nil
                    if safePart then
                        if not isInsidePart(root.Position, safePart) then
                            GH.safeBTProbe = nil
                            tpTo(CFrame.new(safePart.Position + Vector3.new(0, 2, 0)))
                        elseif safePlan.key then
                            local spr = GH.safeBTProbe
                            if not spr or spr.key ~= safePlan.key then
                                GH.safeBTProbe = { key = safePlan.key, lastHP = hum.Health, enterHP = hum.Health, enterTs = tick() }
                            else
                                local dHP = spr.lastHP - hum.Health
                                if dHP > 0.5 then
                                    local hitPct = (dHP / hum.MaxHealth) * 100
                                    GH.smartZoneObsPct[safePlan.key] = math.max(GH.smartZoneObsPct[safePlan.key] or 0, math.max(0.6, hitPct))
                                    GH.safeBTProbe = nil
                                elseif (tick() - spr.enterTs) >= 3.0 and hum.Health <= spr.enterHP then
                                    GH.smartZoneObsPct[safePlan.key] = math.max(GH.smartZoneObsPct[safePlan.key] or 0, 0.6)
                                    GH.safeBTProbe = nil
                                else
                                    spr.lastHP = hum.Health
                                end
                            end
                        end
                        if (safePlan.chain or 0) > 0 then
                            if (tick() - (GH.lastSmartSwapTick or 0)) >= 0.45 then
                                if not char:FindFirstChild("BTWeight") or not char:FindFirstChild("SPTS_BT_Weight") or GH.lastBTW ~= safePlan.chain then
                                    GH.lastSmartSwapTick = tick()
                                    task.spawn(function()
                                        local startGen = extState.arb.tool.gen
                                        local tool = char:FindFirstChild("BTWeight") or (LocalPlayer:FindFirstChild("Backpack") and LocalPlayer.Backpack:FindFirstChild("BTWeight"))
                                        if tool and tool:IsA("Tool") then
                                            if tool.Parent ~= char then hum:EquipTool(tool); task.wait(0.28) end
                                            if extState.arb.tool.gen ~= startGen or smartFarmState ~= "BT_SAFE" or extState.arb:isSuspended() or guardHolding then return end
                                            if GH.lastBTW ~= safePlan.chain or not char:FindFirstChild("SPTS_BT_Weight") then
                                                RemoteEvent:FireServer({ "BTWeight_Request", safePlan.chain })
                                                GH.lastBTW = safePlan.chain
                                            end
                                            local sg = pGui and pGui:FindFirstChild("ScreenGui")
                                            local btwf = sg and sg:FindFirstChild("BTWeightFrame")
                                            if btwf and btwf.Visible then btwf.Visible = false end
                                        end
                                    end)
                                end
                            end
                        elseif char:FindFirstChild("BTWeight") then
                            pcall(function() hum:UnequipTools() end)
                            GH.lastBTW = nil
                        end
                    else
                        GH.safeBTProbe = nil
                        if char:FindFirstChild("BTWeight") then
                            pcall(function() hum:UnequipTools() end)
                            GH.lastBTW = nil
                        end
                        local safeCF = get10THopSafeCFrame()
                        if (root.Position - safeCF.Position).Magnitude > 60 then
                            tpTo(safeCF)
                        end
                        if (tick() - (GH.lastSmartSwapTick or 0)) >= 0.65 then
                            GH.lastSmartSwapTick = tick()
                            task.spawn(equipToolByName, "Push Up", true)
                        end
                    end
                end
            end
            task.wait((activePart == "LavaPart2" and smartFarmState == "BT") and 0.05 or 0.15)
        else
            extState.arb:release("move", "BT_FARM")
            extState.arb:release("tool", "BT_FARM")
            if not extState.mqBTActive then
                extState.arb:release("move", "MQ_BT")
                extState.arb:release("tool", "MQ_BT")
            end
            if smartFarmState == "PS" or smartFarmState == "FS" or smartFarmState == "BT_SAFE" then
                local prevState = smartFarmState
                smartFarmState = "BT"
                extState.smartSafeBTPlan = nil
                if not activeZoneStat then
                    stopActiveZoneTools(prevState == "PS" and "PS" or (prevState == "FS" and "FS" or "BT"))
                end
            end
            GH.smartActiveMobKey = nil
            extState.smartProbe = nil
            task.wait((extState.hopOn10TLowHP and targeting10T) and 0.05 or 0.3)
        end
    end
end)

-- Live Stats, Gain Rates, ETA, Auto Zone, Auto MainQuest + Auto Claim loop
function GH.resolveQuestMobKey(label)
    if not label then return "1" end
    local low = string.lower(label)
    for mName, sKey in pairs(mobNameToSpawnKey) do
        if low:find(mName, 1, true) then
            return sKey
        end
    end
    return "1"
end

GH.shardTrack = {
    gained = 0,
    activeSec = 0,
    lastShards = nil,
    lastTs = tick(),
    wasGrinding = false,
    perMin = 0,
    perHr = 0,
}
GH.shardRateLine = "Shards: --/min | --/hr"
GH.shardCompactRate = nil

-- Tracks positive Shard deltas over active grind seconds for BT+Mob Farm and Auto Hit/Area grinding.
function GH.updateShardTracker(data, nowTs)
    local tr = GH.shardTrack
    local t = nowTs or tick()
    local curShards = (type(data) == "table" and type(data.Items) == "table") and tonumber(data.Items.Shard) or nil
    local isGrinding = (smartBTFarm == true) or (autoHitNPC == true) or (extState.combatCycleEnabled == true) or (mqKillBully == true)
    local paused = (guardHolding == true) or (extState.hop10THolding == true)

    if isGrinding and not tr.wasGrinding then
        local dtInit = math.clamp(t - (tr.lastTs or t), 0, 2)
        local initGain = (not paused and curShards ~= nil and tr.lastShards ~= nil and curShards > tr.lastShards) and (curShards - tr.lastShards) or 0
        tr.gained = initGain
        tr.activeSec = (not paused and initGain > 0) and dtInit or 0
        tr.lastShards = curShards
    elseif isGrinding and not paused then
        local dt = math.clamp(t - (tr.lastTs or t), 0, 5)
        tr.activeSec = tr.activeSec + dt
        if curShards ~= nil then
            if tr.lastShards ~= nil and curShards > tr.lastShards then
                tr.gained = tr.gained + (curShards - tr.lastShards)
            end
            tr.lastShards = curShards
        end
    else
        if curShards ~= nil then
            tr.lastShards = curShards
        end
    end

    tr.wasGrinding = isGrinding
    tr.lastTs = t

    if isGrinding or tr.gained > 0 then
        local effSec = math.max(tr.activeSec, 1)
        tr.perMin = (tr.activeSec > 0) and ((tr.gained / effSec) * 60) or 0
        tr.perHr  = tr.perMin * 60
        local prefix = isGrinding and (paused and "Shards (Paused)" or "Shards") or "Last Grind"
        local minTxt = fmtRateVal(tr.perMin)
        local hrTxt  = fmtRateVal(tr.perHr)
        local elapSec = math.floor(tr.activeSec)
        local elapTxt = elapSec <= 0 and "0s" or fmtTime(elapSec)
        GH.shardRateLine = string.format(
            "%s: %s/min | %s/hr (+%s in %s)",
            prefix, minTxt, hrTxt, fmtNum(tr.gained), elapTxt
        )
        GH.shardCompactRate = string.format("+%s/m | %s/hr", minTxt, hrTxt)
    else
        tr.perMin = 0
        tr.perHr  = 0
        GH.shardRateLine = "Shards: --/min | --/hr"
        GH.shardCompactRate = nil
    end

    local fLbl = cfgApi.btns.FarmStatusLbl
    if fLbl then
        if smartBTFarm or extState.mqBTActive then
            local mqDriving = (extState.mqBTActive == true) and (not smartBTFarm)
            local phaseTxt = paused and "Paused (Guard)"
                or (smartFarmState == "PS" and "Healing + Training PS"
                or (smartFarmState == "FS" and "Healing + Training FS"
                or (smartFarmState == "BT_SAFE" and "Healing in Safe BT"
                or (smartFarmState == "BULLY" and "Healing on Mobs" or "Training BT"))))
            local planLine = ((extState.smartBTAuto or mqDriving) and GH.lastSmartPlan and GH.lastSmartPlan.summary)
                and ("\nSuper Smart: " .. GH.lastSmartPlan.summary .. " (Esc " .. tostring(GH.lastSmartPlan.effEscapePct or smartEscapePct) .. "%)")
                or ""
            local farmTitle = mqDriving and "MQ BT+SafeBT" or "BT+Mob Farm"
            fLbl.TextColor3 = paused and THEME.WarningBorder or THEME.SuccessText
            fLbl.Text = string.format("%s: %s%s\n%s", farmTitle, phaseTxt, planLine, GH.shardRateLine)
        elseif extState.smartBTAuto and GH.lastSmartPlan and GH.lastSmartPlan.summary then
            fLbl.TextColor3 = THEME.TextSecondary
            fLbl.Text = string.format("BT+Mob Farm: Off\nSuper Smart Ready: %s\n%s", GH.lastSmartPlan.summary, GH.shardRateLine)
        elseif isGrinding or tr.gained > 0 then
            fLbl.TextColor3 = THEME.TextSecondary
            fLbl.Text = string.format("BT+Mob Farm: Off\n%s", GH.shardRateLine)
        else
            fLbl.TextColor3 = THEME.TextSecondary
            fLbl.Text = "BT+Mob Farm: Idle  |  Shards: --/min | --/hr"
        end
    end
end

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
            local curShards = (type(data.Items) == "table" and tonumber(data.Items.Shard)) or 0
            -- Right after joining (e.g. a server hop) ClientPlrData exists but still holds zeros. Don't track
            -- anything until real stats arrive, or the session baseline / shard counter start from 0.
            if not GH.statsReady then
                GH.firstDataTs = GH.firstDataTs or tick()
                GH.statsReady = (bt > 0 or fs > 0 or ps > 0 or ms > 0 or jf > 0) or ((tick() - GH.firstDataTs) > 20)
            end
            if GH.statsReady then
                if lastShardSample ~= nil and curShards > lastShardSample then
                    shardCumGain += (curShards - lastShardSample)
                end
                lastShardSample = curShards

                recordStat("BT", bt)
                recordStat("FS", fs)
                recordStat("PS", ps)
                recordStat("MS", ms)
                recordStat("JF", jf)
                recordStat("TOK", tok)
                recordStat("SHD", shardCumGain)
            end

            local btRate = getRate("BT")
            local fsRate = getRate("FS")
            local psRate = getRate("PS")
            local msRate = getRate("MS")
            local jfRate = getRate("JF")
            local tokRate = getRate("TOK")
            local rollingShdRate = getRate("SHD")

            local targetTier, nextWeight = getTargetWeightTier(data)
            local nextWeightETA = "MAXED"
            if nextWeight then
                local msRem = math.max(0, nextWeight.req - ms)
                local jfRem = math.max(0, nextWeight.req - jf)
                local etaMS = msRem == 0 and 0 or (msRate > 0 and (msRem / msRate) or math.huge)
                local etaJF = jfRem == 0 and 0 or (jfRate > 0 and (jfRem / jfRate) or math.huge)
                nextWeightETA = fmtTime(math.max(etaMS, etaJF)) .. " (" .. nextWeight.name .. ")"
            end

            -- Auto MainQuest logic & ETA tracking
            local mqNo, mqTask = getMainQuestStatus(data)
            local mqStatus = mqNo and ("MainQuest #" .. tostring(mqNo)) or "MainQuest: --"
            GH.mqInfo = nil
            local mqSummaryLine = mqNo and ("Main Quest #" .. tostring(mqNo) .. ": --") or "Main Quest: --"
            mqTrainMS, mqTrainJF = false, false
            mqKillBully = false
            local mqMed = false
            local mqZoneActive = false
            local prevMqBT = (extState.mqBTActive == true)
            extState.mqBTActive = false
            local desiredZone = activeZoneStat

            if mqTask then
                if mqTask.done then
                    mqStatus = "MainQuest #" .. tostring(mqNo) .. " -> Ready to turn in!"
                    GH.mqInfo = { done = true }
                    mqSummaryLine = "Main Quest #" .. tostring(mqNo) .. ": Ready to turn in!"
                else
                    local shortStatMap = {
                        BodyToughness = "BT",
                        FistStrength = "FS",
                        PsychicPower = "PS",
                        MovementSpeed = "MS",
                        JumpForce = "JF",
                    }
                    local rateMap = {
                        BodyToughness = btRate,
                        FistStrength = fsRate,
                        PsychicPower = psRate,
                        MovementSpeed = msRate,
                        JumpForce = jfRate,
                    }
                    local mqRate = 0
                    if mqTask.stat and rateMap[mqTask.stat] then
                        mqRate = rateMap[mqTask.stat]
                    else
                        local tKey = tostring(mqNo) .. ":" .. tostring(mqTask.label)
                        if statSamples._lastMqKey ~= tKey then
                            table.clear(statSamples.MQ)
                            statSamples._lastMqKey = tKey
                        end
                        recordStat("MQ", mqTask.cur)
                        mqRate = getRate("MQ")
                    end
                    local rem = math.max(0, (mqTask.req or 0) - (mqTask.cur or 0))
                    local mqEta = rem == 0 and 0 or (mqRate > 0 and (rem / mqRate) or math.huge)
                    local mqEtaStr = fmtTime(mqEta)
                    local taskTag = (mqTask.stat and shortStatMap[mqTask.stat]) or mqTask.label or "Task"
                    local moreTag = (mqTask.incompleteCount and mqTask.incompleteCount > 1)
                        and (" (+" .. tostring(mqTask.incompleteCount - 1) .. " more)")
                        or ""
                    mqStatus = string.format("MQ #%d: %s (%s/%s) | ETA: %s%s", mqNo, taskTag, fmtNum(mqTask.cur), fmtNum(mqTask.req), mqEtaStr, moreTag)
                    GH.mqInfo = { tag = taskTag, cur = mqTask.cur or 0, req = mqTask.req or 0, eta = mqEtaStr, idle = (rem > 0 and mqRate <= 0) }
                    mqSummaryLine = string.format("Main Quest #%d: %s (%s / %s)%s  |  ETA: %s", mqNo, taskTag, fmtNum(mqTask.cur), fmtNum(mqTask.req), moreTag, mqEtaStr)
                end
            end

            if autoMainQuest and not guardHolding and not extState.arb:isSuspended() and mqTask then
                if mqTask.done then
                    mqStatus = "MainQuest #" .. tostring(mqNo) .. " -> Turning in!"
                    task.spawn(talkToSathopian)
                else
                    -- Train all incomplete MS / JF tasks in parallel while handling zone or combat tasks
                    local tasks = mqTask.allTasks or { mqTask }
                    local pickedZoneTask = false
                    for _, tItem in ipairs(tasks) do
                        if tItem.stat == "MovementSpeed" then
                            mqTrainMS = true
                        elseif tItem.stat == "JumpForce" then
                            mqTrainJF = true
                        elseif not pickedZoneTask then
                            if tItem.stat == "BodyToughness" then
                                extState.mqBTActive = true
                                extState.arb:claim("move", extState.arb.P2, "MQ_BT", 2.5)
                                extState.arb:claim("tool", extState.arb.P2, "MQ_BT", 2.5)
                                pickedZoneTask = true
                            elseif tItem.stat == "FistStrength" then
                                desiredZone = "FS"
                                mqZoneActive = true
                                extState.arb:claim("move", extState.arb.P2, "MQ_ZONE", 2.5)
                                extState.arb:claim("tool", extState.arb.P2, "MQ_ZONE", 2.5)
                                pickedZoneTask = true
                            elseif tItem.stat == "PsychicPower" then
                                desiredZone = "PS"
                                mqMed = true
                                mqZoneActive = true
                                extState.arb:claim("move", extState.arb.P2, "MQ_ZONE", 2.5)
                                extState.arb:claim("tool", extState.arb.P2, "MQ_ZONE", 2.5)
                                pickedZoneTask = true
                            elseif tItem.label and tItem.label:find("Defeat") then
                                mqKillBully = true
                                mqKillSpawnKey = GH.resolveQuestMobKey(tItem.label)
                                extState.arb:claim("move", extState.arb.P2, "MQ_COMBAT", 2.5)
                                pickedZoneTask = true
                            end
                        end
                    end
                end
            end
            if not mqZoneActive then
                extState.arb:release("move", "MQ_ZONE")
                extState.arb:release("tool", "MQ_ZONE")
            end
            if not mqKillBully then
                extState.arb:release("move", "MQ_COMBAT")
            end
            if prevMqBT and not extState.mqBTActive and not smartBTFarm then
                smartFarmState = "BT"
                extState.smartProbe = nil
                extState.smartSafeBTPlan = nil
                if not activeZoneStat then
                    stopActiveZoneTools("BT")
                end
            end

            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")

            -- Auto Conceal Aura (requires AuraToggle @ MainQuest >= 13)
            if autoConcealAura and (mqNo or 0) >= 13 and char and hum and hum.Health > 0 then
                local concealed = data.Settings and data.Settings.AuraConcealed == true
                if not concealed and (tick() - GH.lastConcealTick) >= 2.0 then
                    GH.lastConcealTick = tick()
                    RemoteEvent:FireServer({ "ConcealRevealAura" })
                end
            end

            -- Auto Zone logic
            local zoneStatus = "Zone: OFF"
            local hasDumbbell = autoBestFistWeight and GH.hasOwnedTool("Fist Training2")
            local bestFistTier = hasDumbbell and GH.getTargetFistWeightTier(data) or 0
            local bestBTChain, bestBTZoneIdx = GH.getBestBTChainSetup(data)

            if guardHolding or extState.hop10THolding or extState.arb:isSuspended() then
                clearZonePlatform()
                extState.arb:release("move", "AUTO_ZONE")
                extState.arb:release("tool", "AUTO_ZONE")
                zoneStatus = extState.remotePaused and "Zone: Paused (Discord)"
                    or (extState.hop10THolding and "Zone: Hopping (10T Low HP)" or "Zone: Paused (Safe Guard)")
            elseif desiredZone and (mqZoneActive or (not smartBTFarm and not extState.mqBTActive))
                and extState.arb:claim("move", mqZoneActive and extState.arb.P2 or extState.arb.P4, mqZoneActive and "MQ_ZONE" or "AUTO_ZONE", 2.5) then
                extState.arb:claim("tool", mqZoneActive and extState.arb.P2 or extState.arb.P4, mqZoneActive and "MQ_ZONE" or "AUTO_ZONE", 2.5)
                local bestZ, nextZ = getBestZone(desiredZone, data)
                if desiredZone == "BT" and bestBTChain > 0 and bestBTZoneIdx then
                    local cfgEntry = zoneData.BT.zones[bestBTZoneIdx]
                    local cPart = cfgEntry and findZonePart(zoneData.BT.folder, cfgEntry.name)
                    if cPart then
                        bestZ = { idx = bestBTZoneIdx, name = cfgEntry.name .. " [Chain " .. tostring(bestBTChain) .. "]", part = cPart, req = 0, mqReq = 0 }
                    end
                end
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
                            local fsTool = (bestFistTier >= 1) and "Fist Training2" or "Fist Training"
                            task.spawn(function()
                                if zoneGeneration == myGen then equipToolByName(fsTool, true) end
                            end)
                        elseif desiredZone == "BT" and bestBTChain > 0 and GH.hasOwnedTool("BTWeight") then
                            task.spawn(function()
                                if zoneGeneration == myGen then equipToolByName("BTWeight", true) end
                            end)
                        elseif desiredZone == "PS" and not char:FindFirstChild("Meditate") then
                            task.spawn(function()
                                if zoneGeneration == myGen then applyMeditation(true) end
                            end)
                        end
                    end
                    local statRate = desiredZone == "BT" and btRate or desiredZone == "FS" and fsRate or psRate
                    local zProg = GH.getZoneProgress(desiredZone, data, statRate)
                    zoneStatus = string.format("Zone (%s): %s  |  Next: %s", desiredZone, bestZ.name, zProg and zProg.shortNext or "MAXED")
                else
                    clearZonePlatform()
                    if char and hum and hum.Health > 0 then
                        if root and not char:FindFirstChild("SafeZoneShield") then
                            tpTo(CFrame.new(445, 251, 882))
                        end
                        if desiredZone == "FS" then
                            local fsTool = (bestFistTier >= 1) and "Fist Training2" or "Fist Training"
                            task.spawn(function()
                                if zoneGeneration == myGen then equipToolByName(fsTool, true) end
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
                    local statRate = desiredZone == "BT" and btRate or desiredZone == "FS" and fsRate or psRate
                    local zProg = GH.getZoneProgress(desiredZone, data, statRate)
                    zoneStatus = string.format("Zone (%s): Starter Tool  |  Next: %s", desiredZone, zProg and zProg.shortNext or "Unlocked")
                end
            elseif smartBTFarm or extState.mqBTActive then
                local az = GH.getActiveBTFarmZone(data)
                local prefix = (extState.mqBTActive and not smartBTFarm) and "MQ BT: Auto -> "
                    or ((extState.smartBTAuto and "Farm: Auto -> ") or "Farm: ")
                zoneStatus = ((extState.smartBTAuto or extState.mqBTActive) and (prefix .. (az.short or az.label)))
                    or ("Farm: " .. smartBTZones[smartBTZoneIdx].label)
                if smartFarmState == "PS" then
                    local bestPS = getBestZone("PS", data)
                    zoneStatus = zoneStatus .. " (Healing PS -> " .. (bestPS and bestPS.name or "Starter") .. ")"
                elseif smartFarmState == "FS" then
                    local bestFS = getBestZone("FS", data)
                    zoneStatus = zoneStatus .. " (Healing FS -> " .. (bestFS and bestFS.name or "Starter") .. ")"
                elseif smartFarmState == "BT_SAFE" then
                    local sp = extState.smartSafeBTPlan
                    zoneStatus = zoneStatus .. " (Safe BT -> " .. (sp and (sp.short .. (sp.chain > 0 and (" C" .. tostring(sp.chain)) or "")) or "PushUp Safe") .. ")"
                else
                    zoneStatus = zoneStatus .. " (" .. smartFarmState .. ")"
                end
            else
                extState.arb:release("move", "AUTO_ZONE")
                extState.arb:release("tool", "AUTO_ZONE")
                clearZonePlatform()
            end

            if (autoMed or mqMed) and not guardHolding and not extState.hop10THolding and not extState.arb:isSuspended() and char and hum and hum.Health > 0 and not char:FindFirstChild("Meditate") then
                local medPrio = mqMed and extState.arb.P2 or extState.arb.P6
                local medOwner = mqMed and "MQ_ZONE" or "PASSIVE_MED"
                if extState.arb:claim("tool", medPrio, medOwner, 2.0) then
                    task.spawn(applyMeditation, true)
                end
            elseif not autoMed and not mqMed then
                extState.arb:release("tool", "PASSIVE_MED")
            end

            -- Side quest status summary
            local qd = data.QuestData
            local exM1 = qd and qd.ExtraQuest and qd.ExtraQuest.M1 or 0
            local grNo = qd and qd.GrimQuest and qd.GrimQuest.No or 0
            local fwQ = qd and qd.SpecialQuest and qd.SpecialQuest.FrostWraithQuest
            local chainTxt = GH.hasOwnedTool("BTWeight") and ("T" .. tostring(bestBTChain)) or "Locked"
            local dumbTxt = GH.hasOwnedTool("Fist Training2") and ("T" .. tostring(bestFistTier)) or "Locked"
            local btProg = GH.getZoneProgress("BT", data, btRate)
            local fsProg = GH.getZoneProgress("FS", data, fsRate)
            local psProg = GH.getZoneProgress("PS", data, psRate)

            -- Update UI readouts
            TrainStatsBox.Text = string.format(
                "MS: %s (+%s/s)   |   JF: %s (+%s/s)\nLeg Weight: Tier %d / %d  |  Next: %s\nBT Chain: %s  |  Dumbbell: %s  |  Meditate: %s\nNext Zone ETA:\n%s\n%s\n%s\n%s",
                fmtNum(ms), fmtNum(msRate),
                fmtNum(jf), fmtNum(jfRate),
                data.EquippedWeight or 0, targetTier,
                nextWeightETA,
                chainTxt, dumbTxt,
                (autoMed or mqMed) and "ON" or "OFF",
                btProg and btProg.line or "  BT: --",
                fsProg and fsProg.line or "  FS: --",
                psProg and psProg.line or "  PS: --",
                mqSummaryLine
            )
            local sideLine = string.format("Extra Kills: %d  |  Grim: #%d%s",
                exM1,
                grNo,
                fwQ and ("  |  FrostWraith: #" .. tostring(fwQ.No or 0) .. (fwQ.Done and " [Done]" or "")) or ""
            )
            ZoneStatusLbl.Text = zoneStatus .. "\n" .. mqStatus .. "\n" .. sideLine
            SideFooter.Text = mqNo and ("MQ #" .. tostring(mqNo) .. (desiredZone and (" | " .. desiredZone) or "")) or "SPTS Utility"

            btRow.Text     = fmtStatLine("BT:   ", bt,  btRate)
            fsRow.Text     = fmtStatLine("FS:   ", fs,  fsRate)
            psRow.Text     = fmtStatLine("PS:   ", ps,  psRate)
            msRow.Text     = fmtStatLine("MS:   ", ms,  msRate)
            jfRow.Text     = fmtStatLine("JF:   ", jf,  jfRate)
            tokRow.Text    = fmtStatLine("TOK:  ", tok, tokRate)
            weightRow.Text = string.format("WT:   Tier %d / %d", data.EquippedWeight or 0, targetTier)

            if hum and hum.MaxHealth > 0 then
                hpRow.Text = string.format("HP:   %d%% (%s / %s)", math.floor((hum.Health / hum.MaxHealth) * 100), fmtNum(hum.Health), fmtNum(hum.MaxHealth))
            else
                hpRow.Text = "HP:   dead"
            end

            GH.updateShardTracker(data, tick())
            if GH.shardCompactRate then
                shardRow.Text = string.format("SHD:  %s (%s)", fmtNum(curShards), GH.shardCompactRate)
            else
                shardRow.Text = string.format("SHD:  %s", fmtNum(curShards))
            end

            -- Goal ETA Calculator
            local statKey = statKeys[selectedStatIdx]
            local shdRate = (GH.shardTrack and GH.shardTrack.activeSec >= 3 and GH.shardTrack.perMin > 0)
                and (GH.shardTrack.perMin / 60) or rollingShdRate
            local allStats = {
                MS  = { val = ms,        rate = msRate },
                JF  = { val = jf,        rate = jfRate },
                BT  = { val = bt,        rate = btRate },
                FS  = { val = fs,        rate = fsRate },
                PS  = { val = ps,        rate = psRate },
                TOK = { val = tok,       rate = tokRate },
                SHD = { val = curShards, rate = shdRate },
            }
            local cur = allStats[statKey]
            local goalVal = parseNum(GoalBox.Text)
            local goalLine = "Target: Not set"
            local goalPct, goalEtaStr, goalActive, goalRem, goalEtaSec = nil, nil, false, nil, nil
            if goalVal and goalVal > 0 then
                local rem = math.max(0, goalVal - cur.val)
                local pct = math.min(100, (cur.val / goalVal) * 100)
                local eta = rem == 0 and 0 or (cur.rate > 0 and (rem / cur.rate) or math.huge)
                goalPct = pct
                goalRem = rem
                goalEtaSec = eta
                goalEtaStr = fmtTime(eta)
                if tick() >= (extState.goalMsgUntil or 0) then
                    CalcOutput.Text = string.format(
                        "Progress: %.2f%%  (%s / %s)\nRemaining: %s\nEstimated ETA: %s%s",
                        pct, fmtNum(cur.val), fmtNum(goalVal), fmtNum(rem), goalEtaStr,
                        extState.stopOnGoal and "\nAuto-Stop: ARMED (parks in SafeZone)" or ""
                    )
                end
                goalLine = string.format("%s: %.1f%% (%s/%s) | ETA: %s", statKey, pct, fmtNum(cur.val), fmtNum(goalVal), goalEtaStr)
                local goalTag = statKey .. ":" .. tostring(goalVal)
                local isDefaultGoal = (not extState.goalUserSet) and (statKey == "MS") and (GoalBox.Text == "250K")
                if rem > 0 then
                    extState.goalPendingTag = goalTag
                    extState.goalReachedAt = nil
                    if extState.lastGoalAlert == goalTag then extState.lastGoalAlert = nil end
                    goalActive = not isDefaultGoal
                else
                    if extState.goalPendingTag == goalTag and extState.lastGoalAlert ~= goalTag then
                        extState.lastGoalAlert = goalTag
                        extState.goalReachedAt = tick()
                        local wasStopArmed = (extState.stopOnGoal == true)
                        if wasStopArmed and extState.fn.stopAllForGoal then
                            task.spawn(extState.fn.stopAllForGoal, statKey, goalVal)
                        end
                        if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled and (extState.discord.goalAlerts ~= false or wasStopArmed) then
                            local alertTitle = wasStopArmed and "Goal Reached & Farm Stopped!" or "Goal Reached!"
                            local alertBody = wasStopArmed
                                and string.format("Reached **%s** target (`%s`)!\nStopped active zones, farms, quests & combat and teleported to SafeZone.", statKey, fmtNum(goalVal))
                                or string.format("Reached **%s** target (`%s`)!", statKey, fmtNum(goalVal))
                            task.spawn(extState.fn.sendDiscordAlert, alertTitle, alertBody, 0x22C55E)
                        end
                    end
                    goalActive = (not isDefaultGoal) and (extState.goalReachedAt ~= nil) and ((tick() - extState.goalReachedAt) < 600)
                end
            else
                CalcOutput.Text = "Enter a valid target (e.g. 250K, 5M, 100M)"
            end

            if not GH.sessStart and bt and GH.statsReady then
                local restored = extState.fn.consumeRestoredSession and extState.fn.consumeRestoredSession(curShards) or nil
                if restored then
                    GH.sessStart = restored.baseline
                    -- A baseline saved by older builds may be all zeros (captured before data loaded): rebase those stats
                    -- to now, and drop the shard total that was counted from 0.
                    if GH.fixSessBase(GH.sessStart, data, curShards) then
                        shardCumGain = 0
                    elseif type(restored.shdCum) == "number" and restored.shdCum > shardCumGain then
                        shardCumGain = restored.shdCum
                    end
                else
                    GH.sessStart = {
                        bt = bt, fs = fs, ps = ps, ms = ms, jf = jf,
                        tok = tok, tokEarned = data.TokenEarned or 0, shards = curShards,
                    }
                end
            end
            local invData = data.Inventory or {}
            local mqPctVal, mqExtraList = nil, nil
            if mqTask then
                if mqTask.done then
                    mqPctVal = 100
                elseif (mqTask.req or 0) > 0 then
                    mqPctVal = math.min(100, ((mqTask.cur or 0) / mqTask.req) * 100)
                    if mqTask.allTasks and #mqTask.allTasks > 1 then
                        local extraParts = {}
                        for i = 2, math.min(4, #mqTask.allTasks) do
                            local it = mqTask.allTasks[i]
                            local sTag = it.stat == "BodyToughness" and "BT" or it.stat == "FistStrength" and "FS" or it.stat == "PsychicPower" and "PS" or it.stat == "MovementSpeed" and "MS" or it.stat == "JumpForce" and "JF" or it.label or "Task"
                            table.insert(extraParts, string.format("%s %s/%s", sTag, fmtNum(it.cur or 0), fmtNum(it.req or 0)))
                        end
                        if #extraParts > 0 then mqExtraList = table.concat(extraParts, ", ") end
                    end
                end
            end

            local _, btDt = getRate("BT", 10, true)
            extState.liveTelemetry = {
                bt = bt, btRate = (getRate("BT", 10, true)), btSess = GH.sessStart and math.max(0, bt - GH.sessStart.bt) or 0,
                fs = fs, fsRate = (getRate("FS", 10, true)), fsSess = GH.sessStart and math.max(0, fs - GH.sessStart.fs) or 0,
                ps = ps, psRate = (getRate("PS", 10, true)), psSess = GH.sessStart and math.max(0, ps - GH.sessStart.ps) or 0,
                ms = ms, msRate = (getRate("MS", 10, true)), msSess = GH.sessStart and math.max(0, ms - GH.sessStart.ms) or 0,
                jf = jf, jfRate = (getRate("JF", 10, true)), jfSess = GH.sessStart and math.max(0, jf - GH.sessStart.jf) or 0,
                tok = tok, tokRate = (getRate("TOK", 10, true)), tokEarned = data.TokenEarned or 0,
                tokSess = GH.sessStart and math.max(
                    0,
                    (data.TokenEarned and GH.sessStart.tokEarned) and (data.TokenEarned - GH.sessStart.tokEarned) or 0,
                    tok - GH.sessStart.tok
                ) or 0,
                shards = curShards, shdCum = shardCumGain,
                shdRateHr = (GH.shardTrack and GH.shardTrack.activeSec >= 12 and GH.shardTrack.perHr > 0)
                    and GH.shardTrack.perHr or ((getRate("SHD", 12, true)) * 3600),
                shdSess = (shardCumGain and shardCumGain > 0)
                    and shardCumGain
                    or (GH.sessStart and math.max(0, curShards - GH.sessStart.shards) or 0),
                rateWarm = (btDt >= 10),
                hpCur = hum and hum.Health or 0,
                hpMax = hum and hum.MaxHealth or 0,
                hpPct = (hum and hum.MaxHealth > 0) and math.floor((hum.Health / hum.MaxHealth) * 100) or 0,
                mqNo = mqNo,
                mqPct = mqPctVal,
                mqStatus = mqStatus,
                mqExtra = mqExtraList,
                zoneStatus = zoneStatus,
                desiredZone = desiredZone,
                btNext = btProg and btProg.shortNext or "--",
                fsNext = fsProg and fsProg.shortNext or "--",
                psNext = psProg and psProg.shortNext or "--",
                zones = {
                    BT = btProg and { lbl = btProg.next and btProg.next.label, meta = btProg.meta, eta = btProg.etaText } or nil,
                    FS = fsProg and { lbl = fsProg.next and fsProg.next.label, meta = fsProg.meta, eta = fsProg.etaText } or nil,
                    PS = psProg and { lbl = psProg.next and psProg.next.label, meta = psProg.meta, eta = psProg.etaText } or nil,
                },
                mqInfo = GH.mqInfo,
                goalActive = goalActive,
                goalLine = goalLine,
                goalStat = statKey,
                goalPct = goalPct,
                goalRem = goalRem,
                goalCur = cur and cur.val or nil,
                goalTarget = (goalVal and goalVal > 0) and goalVal or nil,
                goalEta = goalEtaStr,
                goalEtaSec = goalEtaSec,
                weightTier = data.EquippedWeight or 0,
                chainTxt = chainTxt,
                dumbTxt = dumbTxt,
                btMult = invData.BTMultiplier,
                fsMult = invData.FSMultiplier,
                psMult = invData.PPMultiplier,
                btPrice = data.Next_BTMultiplier_Price, btNextMult = data.Next_BTMultiplier_Multi,
                fsPrice = data.Next_FSMultiplier_Price, fsNextMult = data.Next_FSMultiplier_Multi,
                psPrice = data.Next_PPMultiplier_Price, psNextMult = data.Next_PPMultiplier_Multi,
            }
            if ticks % 30 == 0 and extState.fn.saveDiscordSession then
                extState.fn.saveDiscordSession()
            end
            if pageSettings.Visible and extState.fn.refreshDiscordUI then
                extState.fn.refreshDiscordUI()
            end
            if mqNo and GH.lastDiscMq and mqNo > GH.lastDiscMq then
                if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                    task.spawn(extState.fn.sendDiscordAlert, "Main Quest Completed!", string.format("Advanced to **Main Quest #%d**.", mqNo), 0x3B82F6)
                end
            end
            GH.lastDiscMq = mqNo

            ticks += 1
            if ticks % 2 == 1 then
                if autoBestWeight then equipBestWeight() end
                if autoBestBTWeight then GH.equipBestBTWeight(data) end
                if autoBestFistWeight then GH.equipBestFistWeight(data) end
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
            local w = invisCharWatch[char]
            if w and w.parts then w.parts[inst] = true end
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
        if w.parts then
            for inst in pairs(w.parts) do
                restorePartVisibility(inst, keepVisibleIfUninvis == true)
            end
        end
    else
        local toRestore = {}
        for inst, info in pairs(invisParts) do
            if info.char == char then
                table.insert(toRestore, inst)
            end
        end
        for _, inst in ipairs(toRestore) do
            restorePartVisibility(inst, keepVisibleIfUninvis == true)
        end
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
    invisCharWatch[char] = { plr = plr, conns = conns, parts = {} }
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

local function getESPColor(entry, isInvis)
    local stObj = entry.statusObj
    if not (stObj and stObj.Parent) then
        local ls = entry.player:FindFirstChild("leaderstats")
        stObj = ls and ls:FindFirstChild("Status") or nil
        entry.statusObj = stObj
    end
    local st = stObj and tostring(stObj.Value) or "Innocent"
    if isInvis then
        return Color3.fromRGB(192, 132, 252), st
    end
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
        local col, stName = getESPColor(e, isInvis)

        if playerESP then
            if e.head == e.root then
                local hd = e.char:FindFirstChild("Head")
                if hd then
                    e.head = hd
                    e.bb.Adornee = hd
                end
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
        if e.lastShowChams ~= showChams then
            e.lastShowChams = showChams
            e.hl.Adornee = showChams and e.char or nil
            e.hl.Enabled = showChams
        elseif showChams and e.hl.Adornee ~= e.char then
            e.hl.Adornee = e.char
        end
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

-- Unified canonical lighting snapshot shared by Fullbright, EyeDarkMode, NoFogBlur, and LowRender
cfgApi.lightingIgnoring = false
cfgApi.baseLightingSnap = nil

local function captureBaseLighting()
    if cfgApi.baseLightingSnap then return end
    local snap = {
        props = {
            Brightness = Lighting.Brightness,
            ClockTime = Lighting.ClockTime,
            FogStart = Lighting.FogStart,
            FogEnd = Lighting.FogEnd,
            GlobalShadows = Lighting.GlobalShadows,
            ExposureCompensation = Lighting.ExposureCompensation,
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            ColorShift_Top = Lighting.ColorShift_Top,
            ColorShift_Bottom = Lighting.ColorShift_Bottom,
            EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
            EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
            ShadowSoftness = Lighting.ShadowSoftness,
        },
        sky = Lighting:FindFirstChildOfClass("Sky"),
        atmo = {},
        fx = {},
    }
    for _, ch in ipairs(Lighting:GetChildren()) do
        if ch:IsA("Atmosphere") then
            snap.atmo[ch] = { Density = ch.Density, Haze = ch.Haze, Glare = ch.Glare }
        elseif (ch:IsA("BloomEffect") or ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect")
            or ch:IsA("SunRaysEffect") or ch:IsA("ColorGradingEffect") or ch:IsA("ColorCorrectionEffect"))
            and ch.Name ~= "SPTS_EyeCareDark" then
            snap.fx[ch] = ch.Enabled
        end
    end
    cfgApi.baseLightingSnap = snap
end
cfgApi.captureBaseLighting = captureBaseLighting

local lightingConn = nil
local function applyFullbrightProps()
    Lighting.Brightness = 2.2
    Lighting.ClockTime = 14
    if not noFogBlur and not extState.lowRender then
        Lighting.FogEnd = 100000
    end
    Lighting.GlobalShadows = false
    Lighting.Ambient = Color3.fromRGB(165, 165, 165)
    Lighting.OutdoorAmbient = Color3.fromRGB(165, 165, 165)
    Lighting.ColorShift_Top = Color3.new(0, 0, 0)
    Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
end
cfgApi.applyFullbrightProps = applyFullbrightProps

setFullbright = function(val)
    if val and extState.eyeDarkMode then
        if cfgApi.toggles.eyeDarkMode then
            cfgApi.toggles.eyeDarkMode.setAndApply(false)
        elseif extState.fn.setEyeDarkMode then
            extState.fn.setEyeDarkMode(false)
        end
    end
    fullbright = val
    if lightingConn then
        lightingConn:Disconnect()
        lightingConn = nil
    end
    if val then
        captureBaseLighting()
        lightingConn = Lighting.Changed:Connect(function(prop)
            if fullbright and not cfgApi.lightingIgnoring then
                if prop == "Brightness" or prop == "ClockTime" or prop == "GlobalShadows"
                    or prop == "Ambient" or prop == "OutdoorAmbient" or prop == "ColorShift_Top"
                    or prop == "ColorShift_Bottom" or prop == "FogEnd" then
                    if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
                end
            end
        end)
    end
    if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
end

local nfConns = {}
local function applyClearAtmosphere()
    Lighting.FogStart = 100000
    Lighting.FogEnd = 1000000
    for _, ch in ipairs(Lighting:GetChildren()) do
        if ch:IsA("Atmosphere") then
            ch.Density = 0
            ch.Haze = 0
            ch.Glare = 0
        elseif (ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect") or ch:IsA("SunRaysEffect")
            or ch:IsA("BloomEffect") or ch:IsA("ColorGradingEffect")) and ch.Name ~= "SPTS_EyeCareDark" then
            ch.Enabled = false
        end
    end
end
cfgApi.applyClearAtmosphere = applyClearAtmosphere

setNoFogBlur = function(val)
    noFogBlur = val
    for _, c in ipairs(nfConns) do pcall(function() c:Disconnect() end) end
    table.clear(nfConns)
    if val then
        captureBaseLighting()
        table.insert(nfConns, Lighting.Changed:Connect(function(prop)
            if noFogBlur and not cfgApi.lightingIgnoring and (prop == "FogStart" or prop == "FogEnd") then
                if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
            end
        end))
        for _, ch in ipairs(Lighting:GetChildren()) do
            if ch:IsA("Atmosphere") then
                table.insert(nfConns, ch.Changed:Connect(function()
                    if noFogBlur and not cfgApi.lightingIgnoring then
                        if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
                    end
                end))
            elseif (ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect") or ch:IsA("SunRaysEffect")
                or ch:IsA("BloomEffect") or ch:IsA("ColorGradingEffect")) and ch.Name ~= "SPTS_EyeCareDark" then
                table.insert(nfConns, ch:GetPropertyChangedSignal("Enabled"):Connect(function()
                    if noFogBlur and not cfgApi.lightingIgnoring and ch.Enabled then
                        if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
                    end
                end))
            end
        end
    end
    if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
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
local noclipAddConn = nil
local noclipRemConn = nil
local noclipCharConn = nil
local noclipTrackedChar = nil
local noclipParts = {}
local noclipOrigCollide = setmetatable({}, { __mode = "k" })

local function clearNoclipCharHooks()
    if noclipAddConn then noclipAddConn:Disconnect(); noclipAddConn = nil end
    if noclipRemConn then noclipRemConn:Disconnect(); noclipRemConn = nil end
    table.clear(noclipParts)
    noclipTrackedChar = nil
end

local function bindNoclipChar(char)
    clearNoclipCharHooks()
    if not char then return end
    noclipTrackedChar = char
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            table.insert(noclipParts, d)
            if noclipOrigCollide[d] == nil then
                noclipOrigCollide[d] = d.CanCollide
            end
        end
    end
    noclipAddConn = char.DescendantAdded:Connect(function(d)
        if noclip and d:IsA("BasePart") then
            table.insert(noclipParts, d)
            if noclipOrigCollide[d] == nil then
                noclipOrigCollide[d] = d.CanCollide
            end
        end
    end)
    noclipRemConn = char.DescendantRemoving:Connect(function(d)
        if d:IsA("BasePart") then
            local idx = table.find(noclipParts, d)
            if idx then table.remove(noclipParts, idx) end
            noclipOrigCollide[d] = nil
        end
    end)
end

setNoclip = function(val)
    noclip = val
    if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
    if noclipCharConn then noclipCharConn:Disconnect(); noclipCharConn = nil end
    if val then
        if LocalPlayer.Character then
            bindNoclipChar(LocalPlayer.Character)
        end
        noclipCharConn = LocalPlayer.CharacterAdded:Connect(function(char)
            if noclip then bindNoclipChar(char) end
        end)
        noclipConn = RunService.Stepped:Connect(function()
            if not noclip then return end
            local char = LocalPlayer.Character
            if not char then return end
            if char ~= noclipTrackedChar then
                bindNoclipChar(char)
            end
            for _, d in ipairs(noclipParts) do
                if d.Parent and d.CanCollide then
                    d.CanCollide = false
                end
            end
        end)
    else
        clearNoclipCharHooks()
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
    if extState.fn.setEyeDarkMode then extState.fn.setEyeDarkMode(false) end
    setNoFogBlur(false)
    if extState.fn.setLowRender then extState.fn.setLowRender(false) end
    if extState.fn.setClearTrees then extState.fn.setClearTrees(false) end
    if extState.fn.setHideAttackVFX then extState.fn.setHideAttackVFX(false) end
    if extState.fn.setHideClutter then extState.fn.setHideClutter(false) end
    if extState.fn.setHideBuildings then extState.fn.setHideBuildings(false) end
    if extState.fn.setCpuSaver then extState.fn.setCpuSaver(false) end
    setUnlockZoom(false)
    setCtrlClickTP(false)
    setNoclip(false)
    setSpectate(false)
    local chars = {}
    for c in pairs(torsoHooks) do table.insert(chars, c) end
    for _, c in ipairs(chars) do unwatchTorso(c) end
    if extState.fn._cleanupPlayerHooks then extState.fn._cleanupPlayerHooks() end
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

local playerHookConns = {} -- [plr] = { conn, ... }
local function unbindPlayerHooks(plr)
    local list = playerHookConns[plr]
    if not list then return end
    playerHookConns[plr] = nil
    for _, c in ipairs(list) do pcall(function() c:Disconnect() end) end
end
extState.fn._cleanupPlayerHooks = function()
    local plrs = {}
    for p in pairs(playerHookConns) do table.insert(plrs, p) end
    for _, p in ipairs(plrs) do unbindPlayerHooks(p) end
end

local function bindPlayerHooks(plr)
    if plr == LocalPlayer then return end
    unbindPlayerHooks(plr)
    local pConns = {}
    playerHookConns[plr] = pConns
    local function trackPlr(cn)
        table.insert(pConns, cn)
        return cn
    end
    if plr.Character then
        watchTorsoSignal(plr, plr.Character)
        if (revealInvis or espChams) and isCharCurrentlyInvis(plr, plr.Character) then
            watchCharInvis(plr, plr.Character)
        end
    end
    trackPlr(plr:GetAttributeChangedSignal("SPTS_Invisible"):Connect(function()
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
    trackPlr(plr.CharacterAdded:Connect(function(char)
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
    trackPlr(plr.CharacterRemoving:Connect(function(char)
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
    unbindPlayerHooks(plr)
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
        if extState.fn.refreshTargetStats then
            extState.fn.refreshTargetStats()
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

-- === EXTENDED MODULES (TARGET STATS, CONFIG PERSISTENCE, SMART SERVER HOP, AFK GUARD) ===
local function initExtendedModules()
    local ctx = {
        HttpService = game:GetService("HttpService"),
        TeleportService = game:GetService("TeleportService"),
        reqFn = request or http_request or (syn and syn.request) or (http and http.request),
        hasFS = (type(writefile) == "function") and (type(readfile) == "function") and (type(isfile) == "function"),
        CFG_DIR = "SPTS_Tekkit",
    }
    ctx.META_PATH = ctx.CFG_DIR .. "/_meta.json"
    ctx.ensureCfgDir = function()
        if type(isfolder) == "function" and type(makefolder) == "function" then
            if not isfolder(ctx.CFG_DIR) then
                pcall(makefolder, ctx.CFG_DIR)
            end
        end
    end
    ctx.sanitizeName = function(name)
        local s = tostring(name or "default"):gsub("[^%w_%-%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if s == "" or s:sub(1, 1) == "_" then return "default" end
        return s
    end
    ctx.profilePath = function(name)
        return ctx.CFG_DIR .. "/" .. ctx.sanitizeName(name) .. ".json"
    end

    local function initConfigMod()
        local HttpService, hasFS, CFG_DIR, META_PATH, ensureCfgDir, sanitizeName, profilePath =
            ctx.HttpService, ctx.hasFS, ctx.CFG_DIR, ctx.META_PATH, ctx.ensureCfgDir, ctx.sanitizeName, ctx.profilePath

    -- === 1. TARGET PLAYER STAT CHECK ===
    local function updateTargetStats()
        local box = cfgApi.btns.TargetStatsBox
        if not box then return end
        local plr = targetPlayer
        if not (plr and plr.Parent) then
            box.TextColor3 = THEME.TextSecondary
            box.Text = "Select a player above to inspect live status, rank & gear."
            return
        end

        local ls = plr:FindFirstChild("leaderstats")
        local statusVal = ls and ls:FindFirstChild("Status") and tostring(ls.Status.Value) or "Innocent"
        local rep = plr:GetAttribute("Reputation") or 0
        local wRank = plr:GetAttribute("WorldRank") or 0
        local guideBonus = plr:GetAttribute("GuideDamageBonus")
        local invisPower = plr:GetAttribute("SPTS_Invisible")
        local isVip = plr:GetAttribute("VIPTag") == true
        local isMod = plr:GetAttribute("IsModerator") == true

        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local inSafe = char and char:FindFirstChild("SafeZoneShield") ~= nil
        local hasWeight = char and char:FindFirstChild("SPTS_Weight") ~= nil

        local myChar = LocalPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local distTxt = (myRoot and hrp) and (tostring(math.floor((myRoot.Position - hrp.Position).Magnitude)) .. "m") or "--"
        local hpTxt = hum and string.format("%s / %s", fmtNum(hum.Health), fmtNum(hum.MaxHealth)) or "--"

        local squadTxt, vetTxt = "", ""
        local pn = hrp and hrp:FindFirstChild("SPTS_PN_BG")
        if pn then
            local sqF = pn:FindFirstChild("Squad_Frame")
            local sqL = sqF and sqF:FindFirstChild("Squad_Txt")
            local rlL = sqF and sqF:FindFirstChild("SQ_Role")
            local vtL = pn:FindFirstChild("Veteran_Txt")
            if sqL and sqL.Text ~= "" then
                squadTxt = sqL.Text .. (rlL and rlL.Text ~= "" and (" (" .. rlL.Text .. ")") or "")
            end
            if vtL and vtL.Text ~= "" then vetTxt = vtL.Text end
        end

        local gear = {}
        if char then
            for _, ch in ipairs(char:GetChildren()) do
                if ch.Name:sub(1, 12) == "SPTS_InvAcc_" then
                    table.insert(gear, ch.Name:sub(13))
                end
            end
            table.sort(gear)
        end

        local flags = {}
        if invisPower ~= nil then table.insert(flags, "INVIS (" .. fmtNum(tonumber(invisPower) or 0) .. ")") end
        if inSafe then table.insert(flags, "SafeZone") else table.insert(flags, "Open") end
        if isVip then table.insert(flags, "VIP") end
        if isMod then table.insert(flags, "MOD") end

        local line1 = string.format("Status: %s  |  %s  |  Dist: %s  |  HP: %s", statusVal, table.concat(flags, ", "), distTxt, hpTxt)
        local line2 = string.format("Guide Bonus: %s  |  Rep: %s  |  WorldRank: %s  |  Weight: %s",
            guideBonus and ("+" .. tostring(guideBonus)) or "--",
            fmtNum(tonumber(rep) or 0),
            tostring(wRank),
            hasWeight and "Equipped" or "None"
        )
        local extra = {}
        if squadTxt ~= "" then table.insert(extra, "Squad: " .. squadTxt) end
        if vetTxt ~= "" then table.insert(extra, vetTxt) end
        table.insert(extra, "Gear: " .. (#gear > 0 and table.concat(gear, ", ") or "None visible"))

        box.TextColor3 = THEME.AccentBright
        box.Text = line1 .. "\n" .. line2 .. "\n" .. table.concat(extra, "  |  ")
    end
    extState.fn.refreshTargetStats = updateTargetStats

    -- === 2. CONFIG SAVE / LOAD / RESET ===
    local toggleKeys = {
        -- Removed UI toggles (always-on backend or merged): antiIdle, autoBestBTWeight, autoBestFistWeight,
        -- smartFarmSwapTools, smartCombatLOS, smartRepositionLOS, splitAttacks, failsafeEnabled,
        -- noFogBlur, hideAttackVFX (-> Potato Mode), hideBuildings, hideClutter (-> Clear Trees/Buildings).
        -- Old profiles that still contain these keys are ignored safely by applyConfig().
        "autoTP", "autoFly", "autoRespawn", "tpBackOnRespawn",
        "autoMS", "autoJF", "autoMed", "autoBestWeight", "autoConcealAura", "autoInvis",
        "autoMainQuest", "autoQuestClaim", "smartBTFarm", "smartBTAuto", "hopOn10TLowHP",
        "autoHitNPC", "tpToNPC", "useExtraSkills", "combatCycleEnabled",
        "revealInvis", "playerESP", "espChams", "fullbright", "eyeDarkMode",
        "lowRender", "clearTrees", "unlockZoom", "ctrlClickTP", "noclip",
        "safeEscapeEnabled", "proxGuardEnabled", "autoExecOnHop", "autoPopHopEnabled",
        "autoBuyMult",
    }

    local function copySelectedKeys(setTbl)
        local keys = {}
        for _, m in ipairs(smartFarmMobs) do
            if setTbl and setTbl[m.spawnKey] == true then
                table.insert(keys, m.spawnKey)
            end
        end
        return keys
    end

    local function collectConfig()
        local wpList = {}
        for _, wp in ipairs(waypoints) do
            table.insert(wpList, { wp:GetComponents() })
        end
        return {
            waypoints = wpList,
            toggles = {
                autoTP = autoTP,
                autoFly = autoFly,
                autoRespawn = autoRespawn,
                tpBackOnRespawn = tpBackOnRespawn,
                autoMS = autoMS,
                autoJF = autoJF,
                autoMed = autoMed,
                autoBestWeight = autoBestWeight,
                autoConcealAura = autoConcealAura,
                autoInvis = extState.autoInvis,
                autoMainQuest = autoMainQuest,
                autoQuestClaim = autoQuestClaim,
                smartBTFarm = smartBTFarm,
                smartBTAuto = extState.smartBTAuto,
                hopOn10TLowHP = extState.hopOn10TLowHP,
                autoHitNPC = autoHitNPC,
                tpToNPC = tpToNPC,
                useExtraSkills = useExtraSkills,
                combatCycleEnabled = extState.combatCycleEnabled,
                revealInvis = revealInvis,
                playerESP = playerESP,
                espChams = espChams,
                fullbright = fullbright,
                eyeDarkMode = extState.eyeDarkMode,
                lowRender = extState.lowRender,
                clearTrees = extState.clearTrees,
                unlockZoom = unlockZoom,
                ctrlClickTP = ctrlClickTP,
                noclip = noclip,
                safeEscapeEnabled = extState.safeEscapeEnabled,
                proxGuardEnabled = extState.proxGuardEnabled,
                autoExecOnHop = extState.autoExecOnHop,
                autoPopHopEnabled = extState.autoPopHopEnabled,
                autoBuyMult = extState.autoBuyMult,
            },
            autoBuyStats = (function()
                local list = {}
                for _, s in ipairs(extState.multStats or {}) do
                    if extState.autoBuyStats and extState.autoBuyStats[s.code] then table.insert(list, s.code) end
                end
                return list
            end)(),
            multEtaStat = extState.multEtaStat,
            activeZoneStat = activeZoneStat,
            smartBTZoneIdx = smartBTZoneIdx,
            smartEscapePct = smartEscapePct,
            smartHealModeIdx = extState.smartHealModeIdx,
            smartFarmMobIdx = smartFarmMobIdx,
            smartFarmMobs = copySelectedKeys(extState.smartFarmMobSet),
            combatTargetIdx = combatTargetIdx,
            combatCycleMobs = copySelectedKeys(extState.combatCycleMobs),
            combatCycleDelayIdx = extState.combatCycleDelayIdx,
            npcMaxRange = (npcMaxRange == math.huge) and "inf" or npcMaxRange,
            espRangeIdx = espRangeIdx,
            selectedStatIdx = selectedStatIdx,
            goalText = cfgApi.btns.GoalBox and cfgApi.btns.GoalBox.Text or "250K",
            selectedMapLocIdx = selectedMapLocIdx,
            safeEscapePctIdx = extState.safeEscapePctIdx,
            safeEscapeDestIdx = extState.safeEscapeDestIdx,
            proxDistIdx = extState.proxDistIdx,
            proxFilterIdx = extState.proxFilterIdx,
            proxActionIdx = extState.proxActionIdx,
            hopMaxIdx = extState.hopMaxIdx,
            autoPopMax = extState.autoPopMax,
            respawnDelay = extState.respawnDelay,
            hopSourceIdx = extState.hopSourceIdx,
        }
    end

    local function applyMobSetFromList(list)
        local validMap = {}
        for _, m in ipairs(smartFarmMobs) do validMap[m.spawnKey] = true end
        local res = {}
        local count = 0
        if type(list) == "table" then
            for _, k in ipairs(list) do
                local sk = tostring(k)
                if validMap[sk] and not res[sk] then
                    res[sk] = true
                    count += 1
                end
            end
        end
        return res, count
    end

    local function applyConfig(data)
        if type(data) ~= "table" then return end

        if type(data.waypoints) == "table" then
            table.clear(waypoints)
            for _, comps in ipairs(data.waypoints) do
                if type(comps) == "table" and #comps == 12 then
                    table.insert(waypoints, CFrame.new(unpack(comps)))
                end
            end
            if cfgApi.refreshList then cfgApi.refreshList() end
        end

        if extState.fn.setZone then
            extState.fn.setZone(data.activeZoneStat)
        else
            activeZoneStat = data.activeZoneStat
            if cfgApi.refreshZone then cfgApi.refreshZone() end
        end

        if type(data.smartBTZoneIdx) == "number" and smartBTZones[data.smartBTZoneIdx] then
            smartBTZoneIdx = data.smartBTZoneIdx
            if cfgApi.btns.SmartBTZoneBtn then cfgApi.btns.SmartBTZoneBtn.Text = smartBTZones[smartBTZoneIdx].label end
        end
        if type(data.smartHealModeIdx) == "number" and extState.fn.setSmartHealMode then
            extState.fn.setSmartHealMode(data.smartHealModeIdx)
        elseif type(data.toggles) == "table" and data.toggles.smartFarmHealPS == true and extState.fn.setSmartHealMode then
            extState.fn.setSmartHealMode("ps")
        elseif extState.fn.setSmartHealMode then
            extState.fn.setSmartHealMode(1)
        end
        if type(data.smartEscapePct) == "number" then
            smartEscapePct = math.clamp(math.floor(data.smartEscapePct), 1, 95)
            if cfgApi.btns.EscapePctBtn then cfgApi.btns.EscapePctBtn.Text = tostring(smartEscapePct) .. "%" end
        end
        if type(data.smartFarmMobIdx) == "number" and smartFarmMobs[data.smartFarmMobIdx] then
            smartFarmMobIdx = data.smartFarmMobIdx
        end
        if type(data.smartFarmMobs) == "table" then
            local parsedSet, cnt = applyMobSetFromList(data.smartFarmMobs)
            if cnt > 0 then
                extState.smartFarmMobSet = parsedSet
            end
        elseif type(data.smartFarmMobIdx) == "number" and smartFarmMobs[data.smartFarmMobIdx] then
            extState.smartFarmMobSet = { [smartFarmMobs[data.smartFarmMobIdx].spawnKey] = true }
        end
        if cfgApi.btns.SmartMobBtn then
            cfgApi.btns.SmartMobBtn.Text = GH.formatMobSetLabel(extState.smartFarmMobSet)
        end
        if type(data.combatTargetIdx) == "number" and combatTargetOptions[data.combatTargetIdx] then
            combatTargetIdx = data.combatTargetIdx
            if cfgApi.btns.CombatMobBtn then cfgApi.btns.CombatMobBtn.Text = combatTargetOptions[combatTargetIdx].label end
        end
        if type(data.combatCycleMobs) == "table" then
            local parsedCycle, cnt = applyMobSetFromList(data.combatCycleMobs)
            if cnt > 0 then
                extState.combatCycleMobs = parsedCycle
            end
        end
        if cfgApi.btns.CombatAreasBtn then
            cfgApi.btns.CombatAreasBtn.Text = GH.formatMobSetLabel(extState.combatCycleMobs)
        end
        if type(data.combatCycleDelayIdx) == "number" and extState.cycleDelayOptions[data.combatCycleDelayIdx] then
            extState.combatCycleDelayIdx = data.combatCycleDelayIdx
            if cfgApi.btns.CycleDelayBtn then
                cfgApi.btns.CycleDelayBtn.Text = extState.cycleDelayOptions[extState.combatCycleDelayIdx].label
            end
        end
        if data.npcMaxRange ~= nil and cfgApi.setRange then
            local r = (data.npcMaxRange == "inf") and math.huge or tonumber(data.npcMaxRange)
            if r then cfgApi.setRange(r) end
        end
        if type(data.espRangeIdx) == "number" and espRangeOptions[data.espRangeIdx] then
            espRangeIdx = data.espRangeIdx
            espMaxDist = espRangeOptions[espRangeIdx].val
            if cfgApi.btns.EspRangeBtn then cfgApi.btns.EspRangeBtn.Text = espRangeOptions[espRangeIdx].label end
        end
        if type(data.selectedStatIdx) == "number" and statOptions[data.selectedStatIdx] then
            selectedStatIdx = data.selectedStatIdx
            if cfgApi.btns.StatCycleBtn then cfgApi.btns.StatCycleBtn.Text = statOptions[selectedStatIdx].key end
        end
        if type(data.goalText) == "string" and cfgApi.btns.GoalBox then
            cfgApi.btns.GoalBox.Text = data.goalText
            extState.goalUserSet = (data.goalText ~= "250K" or selectedStatIdx ~= 1)
        end
        if type(data.selectedMapLocIdx) == "number" and mapLocationOptions[data.selectedMapLocIdx] then
            selectedMapLocIdx = data.selectedMapLocIdx
            if cfgApi.btns.MapLocBtn then cfgApi.btns.MapLocBtn.Text = mapLocationOptions[selectedMapLocIdx].label end
        end
        if type(data.safeEscapePctIdx) == "number" and extState.safePctOptions[data.safeEscapePctIdx] then
            extState.safeEscapePctIdx = data.safeEscapePctIdx
            if cfgApi.btns.SafeEscPctBtn then cfgApi.btns.SafeEscPctBtn.Text = extState.safePctOptions[extState.safeEscapePctIdx].label end
        end
        if type(data.safeEscapeDestIdx) == "number" and extState.safeDestOptions[data.safeEscapeDestIdx] then
            extState.safeEscapeDestIdx = data.safeEscapeDestIdx
            if cfgApi.btns.SafeDestBtn then cfgApi.btns.SafeDestBtn.Text = extState.safeDestOptions[extState.safeEscapeDestIdx].label end
        end
        if type(data.proxDistIdx) == "number" and extState.proxDistOptions[data.proxDistIdx] then
            extState.proxDistIdx = data.proxDistIdx
            if cfgApi.btns.ProxDistBtn then cfgApi.btns.ProxDistBtn.Text = extState.proxDistOptions[extState.proxDistIdx].label end
        end
        if type(data.proxFilterIdx) == "number" and extState.proxFilterOptions[data.proxFilterIdx] then
            extState.proxFilterIdx = data.proxFilterIdx
            if cfgApi.btns.ProxFilterBtn then cfgApi.btns.ProxFilterBtn.Text = extState.proxFilterOptions[extState.proxFilterIdx].label end
        end
        if type(data.proxActionIdx) == "number" and extState.proxActionOptions[data.proxActionIdx] then
            extState.proxActionIdx = data.proxActionIdx
            if cfgApi.btns.ProxActionBtn then cfgApi.btns.ProxActionBtn.Text = extState.proxActionOptions[extState.proxActionIdx].label end
        end
        if type(data.hopMaxIdx) == "number" and extState.hopMaxOptions[data.hopMaxIdx] then
            extState.hopMaxIdx = data.hopMaxIdx
            if cfgApi.btns.HopMaxBtn then cfgApi.btns.HopMaxBtn.Text = extState.hopMaxOptions[extState.hopMaxIdx].label end
        end
        if type(data.autoPopMax) == "number" and extState.fn.setAutoPopMax then
            extState.fn.setAutoPopMax(data.autoPopMax)
        end
        if type(data.respawnDelay) == "number" and extState.fn.setRespawnDelay then
            extState.fn.setRespawnDelay(data.respawnDelay)
        end
        if type(data.hopSourceIdx) == "number" and extState.hopSourceOptions[data.hopSourceIdx] then
            extState.hopSourceIdx = data.hopSourceIdx
            if cfgApi.btns.HopSourceBtn then cfgApi.btns.HopSourceBtn.Text = extState.hopSourceOptions[extState.hopSourceIdx].label end
        end

        if type(data.autoBuyStats) == "table" then
            local valid, set = {}, {}
            for _, s in ipairs(extState.multStats or {}) do valid[s.code] = s end
            for _, c in ipairs(data.autoBuyStats) do
                if valid[tostring(c)] then set[tostring(c)] = true end
            end
            extState.autoBuyStats = set
            if cfgApi.btns.AutoBuyStatsBtn and extState.fn.autoBuyLabel then
                cfgApi.btns.AutoBuyStatsBtn.Text = extState.fn.autoBuyLabel()
            end
        end
        if type(data.multEtaStat) == "string" then
            for _, s in ipairs(extState.multStats or {}) do
                if s.code == data.multEtaStat then
                    extState.multEtaStat = s.code
                    if cfgApi.btns.MultEtaBtn then cfgApi.btns.MultEtaBtn.Text = s.key end
                end
            end
        end
        if type(data.toggles) == "table" then
            for _, key in ipairs(toggleKeys) do
                local val = data.toggles[key]
                local tObj = cfgApi.toggles[key]
                if type(val) == "boolean" and tObj then
                    tObj.setAndApply(val)
                end
            end
        end
        if playerESP or espChams then
            task.defer(refreshESP)
        end
    end

    local defaultConfigSnapshot = collectConfig()

    local function setCfgStatus(msg, col)
        local lbl = cfgApi.btns.CfgStatusLbl
        if lbl then
            lbl.TextColor3 = col or THEME.TextSecondary
            lbl.Text = msg
        end
    end

    local function saveMeta()
        if not hasFS then return end
        ensureCfgDir()
        pcall(writefile, META_PATH, HttpService:JSONEncode({
            activeProfile = extState.activeProfile,
            autoLoadConfig = extState.autoLoadConfig,
            autoExecOnHop = extState.autoExecOnHop,
            hopSourceIdx = extState.hopSourceIdx,
        }))
    end
    extState.fn.saveMeta = saveMeta

    extState.fn.listProfiles = function()
        local found = { default = true }
        if hasFS and type(listfiles) == "function" then
            ensureCfgDir()
            local ok, files = pcall(listfiles, CFG_DIR)
            if ok and type(files) == "table" then
                for _, path in ipairs(files) do
                    local nm = tostring(path):match("([^/\\]+)%.json$")
                    if nm and nm:sub(1, 1) ~= "_" then
                        found[nm] = true
                    end
                end
            end
        end
        local list = {}
        for nm in pairs(found) do table.insert(list, nm) end
        table.sort(list, function(a, b)
            if a == "default" then return true end
            if b == "default" then return false end
            return string.lower(a) < string.lower(b)
        end)
        return list
    end

    extState.fn.saveProfile = function(name)
        if not hasFS then
            setCfgStatus("Config: writefile unavailable on this executor.", THEME.DangerText)
            return
        end
        local nm = sanitizeName(name)
        extState.activeProfile = nm
        if cfgApi.btns.ProfileBtn then cfgApi.btns.ProfileBtn.Text = nm end
        ensureCfgDir()
        local cfg = collectConfig()
        local ok, err = pcall(function()
            writefile(profilePath(nm), HttpService:JSONEncode(cfg))
        end)
        saveMeta()
        if ok then
            setCfgStatus(string.format("Saved '%s' (%d waypoints + all settings).", nm, #waypoints), THEME.SuccessText)
        else
            setCfgStatus("Save failed: " .. tostring(err), THEME.DangerText)
        end
    end

    extState.fn.loadProfile = function(name)
        if not hasFS then
            setCfgStatus("Config: readfile unavailable on this executor.", THEME.DangerText)
            return
        end
        local nm = sanitizeName(name)
        local path = profilePath(nm)
        if not isfile(path) then
            setCfgStatus(string.format("Profile '%s' not found on disk yet.", nm), THEME.WarningBorder)
            return
        end
        local ok, raw = pcall(readfile, path)
        if not ok or type(raw) ~= "string" then
            setCfgStatus("Failed reading profile '" .. nm .. "'.", THEME.DangerText)
            return
        end
        local decOk, tbl = pcall(HttpService.JSONDecode, HttpService, raw)
        if not decOk or type(tbl) ~= "table" then
            setCfgStatus("Invalid JSON in profile '" .. nm .. "'.", THEME.DangerText)
            return
        end
        extState.activeProfile = nm
        if cfgApi.btns.ProfileBtn then cfgApi.btns.ProfileBtn.Text = nm end
        applyConfig(tbl)
        saveMeta()
        setCfgStatus(string.format("Loaded '%s' (%d waypoints + settings).", nm, #waypoints), THEME.SuccessText)
    end

    extState.fn.deleteProfile = function(name)
        local nm = sanitizeName(name)
        if nm == "default" then
            setCfgStatus("Cannot delete 'default' (use Reset to clear it).", THEME.WarningBorder)
            return
        end
        if hasFS and type(delfile) == "function" and isfile(profilePath(nm)) then
            pcall(delfile, profilePath(nm))
        end
        extState.activeProfile = "default"
        if cfgApi.btns.ProfileBtn then cfgApi.btns.ProfileBtn.Text = "default" end
        saveMeta()
        setCfgStatus("Deleted '" .. nm .. "', switched to 'default'.", THEME.TextSecondary)
    end

    extState.fn.resetDefaults = function()
        applyConfig(defaultConfigSnapshot)
        setCfgStatus("Reset all waypoints & settings to defaults.", THEME.AccentBright)
    end

    extState.fn.setAutoLoad = function(v)
        extState.autoLoadConfig = v
        saveMeta()
        setCfgStatus(v and ("Auto-Load ON (" .. extState.activeProfile .. ")") or "Auto-Load OFF", THEME.TextSecondary)
    end

    -- (Meta & auto-load executes at end of initExtendedModules after all feature handlers register)
    end

    local function initHopAndGuardMod()
        local HttpService, TeleportService, reqFn = ctx.HttpService, ctx.TeleportService, ctx.reqFn

    -- === 3. SMART LOW-POP SERVER HOP ===
    local failedServers = {}
    local hopBusy = false
    local hopAttempts = 0
    local hopStartedAt = 0
    local hopActiveId = nil
    local pendingTargetMax = nil
    local forceServerSwitch = false
    local qotQueuedThisSession = false

    local function setHopBusy(val)
        hopBusy = val
        extState.hopBusy = val
        if not val then
            extState.hopGen = (extState.hopGen or 0) + 1
            hopStartedAt = 0
            hopActiveId = nil
            extState.pendingHopReason = nil
        end
    end

    extState.fn.setAutoExecOnHop = function(v)
        extState.autoExecOnHop = v
        if extState.fn.saveMeta then extState.fn.saveMeta() end
    end

    local function queueScriptOnTeleport()
        if extState.fn.saveDiscordSession then extState.fn.saveDiscordSession() end
        if not extState.autoExecOnHop or qotQueuedThisSession then return end
        local qot = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
        if type(qot) ~= "function" then return end
        local srcOpt = extState.hopSourceOptions[extState.hopSourceIdx] or extState.hopSourceOptions[1]
        local payload = string.format('loadstring(game:HttpGet("%s"))()', srcOpt.url)
        if pcall(qot, payload) then
            qotQueuedThisSession = true
        end
    end

    local function setSrvStatus(msg, col)
        local lbl = cfgApi.btns.SrvStatusLbl
        if lbl then
            lbl.TextColor3 = col or THEME.TextSecondary
            lbl.Text = msg
        end
    end

    local function fetchServers(targetMaxPlr)
        local curPlayers = #Players:GetPlayers()
        local cursor = ""
        local scanned = 0
        local bestPools = {} -- [playing] = { srv, ... }
        local minFound = math.huge
        local pages = 0

        while pages < 3 do
            pages += 1
            local url = string.format(
                "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true%s",
                game.PlaceId,
                cursor ~= "" and ("&cursor=" .. cursor) or ""
            )
            local body = nil
            if reqFn then
                local ok, res = pcall(reqFn, { Url = url, Method = "GET" })
                if ok and type(res) == "table" and res.StatusCode == 200 then
                    body = res.Body
                end
            else
                local ok, raw = pcall(game.HttpGet, game, url)
                if ok then body = raw end
            end
            if not body then break end

            local okD, dec = pcall(HttpService.JSONDecode, HttpService, body)
            if not okD or type(dec) ~= "table" or type(dec.data) ~= "table" then break end

            for _, s in ipairs(dec.data) do
                scanned += 1
                local pl = tonumber(s.playing) or 0
                local mx = tonumber(s.maxPlayers) or 30
                if type(s.id) == "string" and s.id ~= game.JobId and not failedServers[s.id] and pl >= 1 and pl < mx then
                    local okCount = (targetMaxPlr == 999) and (pl < curPlayers) or (pl <= targetMaxPlr)
                    if okCount then
                        bestPools[pl] = bestPools[pl] or {}
                        table.insert(bestPools[pl], s)
                        if pl < minFound then minFound = pl end
                    end
                end
            end

            -- Stop early once we already have 1-player candidates or matched target on page 1
            if minFound == 1 or (targetMaxPlr < 999 and minFound <= targetMaxPlr and bestPools[minFound] and #bestPools[minFound] >= 3) then
                break
            end
            if type(dec.nextPageCursor) ~= "string" or dec.nextPageCursor == "" then
                break
            end
            cursor = dec.nextPageCursor
            task.wait(0.15)
        end

        return bestPools, minFound, scanned
    end

    extState.fn.scanServers = function()
        if hopBusy then return end
        setHopBusy(true)
        local opt = extState.hopMaxOptions[extState.hopMaxIdx]
        local maxPlr = opt and opt.maxPlr or 1
        setSrvStatus("Scanning public servers (" .. (opt and opt.label or "1 Player") .. ")...", THEME.AccentBright)

        local pools, minPlr, scanned = fetchServers(maxPlr)
        if minPlr < math.huge and pools[minPlr] and #pools[minPlr] > 0 then
            local sample = pools[minPlr][1]
            local oneCnt = pools[1] and #pools[1] or 0
            setSrvStatus(string.format(
                "Found %d matching server(s) at %d/%d plr (1-plr: %d, scanned %d) | Sample: %s",
                #pools[minPlr], sample.playing, sample.maxPlayers or 30, oneCnt, scanned, string.sub(sample.id, 1, 8)
            ), THEME.SuccessText)
        else
            setSrvStatus(string.format("No matching server (%s) found across %d servers. Current: %d plr.",
                opt and opt.label or "1P", scanned, #Players:GetPlayers()), THEME.WarningBorder)
        end
        setHopBusy(false)
    end

    local function attemptHopStep()
        local opt = extState.hopMaxOptions[extState.hopMaxIdx]
        local maxPlr = pendingTargetMax or (opt and opt.maxPlr or 1)
        if not forceServerSwitch and maxPlr == 1 and #Players:GetPlayers() <= 1 then
            setSrvStatus("Already in a 1-player server — staying here.", THEME.SuccessText)
            setHopBusy(false)
            return
        end

        setSrvStatus("Finding low-pop server before switching...", THEME.AccentBright)
        local pools, minPlr, scanned = fetchServers(maxPlr)
        local pool = (minPlr < math.huge) and pools[minPlr] or nil
        if (not pool or #pool == 0) and forceServerSwitch and maxPlr < 4 then
            pools, minPlr, scanned = fetchServers(4)
            pool = (minPlr < math.huge) and pools[minPlr] or nil
        end
        if not pool or #pool == 0 then
            if forceServerSwitch then
                setSrvStatus("No other low-pop server found — rejoining current server!", THEME.WarningBorder)
                queueScriptOnTeleport()
                hopStartedAt = tick()
                local okRejoin, errRejoin = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
                if not okRejoin then
                    setSrvStatus("Rejoin failed: " .. tostring(errRejoin), THEME.DangerText)
                    setHopBusy(false)
                end
                return
            end
            local targetDesc = pendingTargetMax and ("<= " .. tostring(maxPlr) .. " plr") or (opt and opt.label or tostring(maxPlr))
            setSrvStatus(string.format("No server matching '%s' found (scanned %d) — staying here.",
                targetDesc, scanned), THEME.WarningBorder)
            setHopBusy(false)
            return
        end

        local chosen = pool[math.random(1, #pool)]
        hopAttempts += 1
        hopStartedAt = tick()
        hopActiveId = chosen.id
        setSrvStatus(string.format("Found %d/%d (%s...) [%d options] — Switching!",
            chosen.playing, chosen.maxPlayers or 30, string.sub(chosen.id, 1, 8), #pool), THEME.SuccessText)
        failedServers[chosen.id] = true -- avoid re-picking same server if init fails
        queueScriptOnTeleport()
        if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
            local prefix = extState.pendingHopReason and (extState.pendingHopReason .. " • ") or ""
            task.spawn(extState.fn.sendDiscordAlert, "Server Hopping", string.format("%sSwitching to `%s` (%d/%d players).", prefix, string.sub(chosen.id, 1, 8), chosen.playing, chosen.maxPlayers or 30), 0x3B82F6)
        end

        local okTp, errTp = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, chosen.id, LocalPlayer)
        end)
        if not okTp then
            setSrvStatus("Teleport error: " .. tostring(errTp), THEME.DangerText)
            setHopBusy(false)
        end
    end

    extState.fn.smartHop = function(overrideMax, forceSwitch, hopReason)
        if hopBusy then return end
        setHopBusy(true)
        hopAttempts = 0
        pendingTargetMax = overrideMax
        forceServerSwitch = (forceSwitch == true)
        extState.pendingHopReason = hopReason
        attemptHopStep()
    end

    extState.fn.rejoinServer = function()
        setSrvStatus("Rejoining current server (" .. string.sub(game.JobId, 1, 8) .. ")...", THEME.AccentBright)
        queueScriptOnTeleport()
        local ok = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
        end)
        if not ok then
            pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
        end
    end

    track(TeleportService.TeleportInitFailed:Connect(function(plr, tpResult, errMsg)
        if plr ~= LocalPlayer or not hopBusy then return end
        qotQueuedThisSession = false
        if hopAttempts < 3 then
            hopStartedAt = 0
            local myHopGen = extState.hopGen or 0
            setSrvStatus("Server full/closed (" .. tostring(tpResult.Name) .. "), trying another...", THEME.WarningBorder)
            task.delay(1.5, function()
                if ScreenGui.Parent and hopBusy and (extState.hopGen or 0) == myHopGen then
                    attemptHopStep()
                end
            end)
        else
            setHopBusy(false)
            setSrvStatus("Hop aborted after 3 failed joins: " .. tostring(errMsg), THEME.DangerText)
        end
    end))

    -- === 4. AFK SAFE ESCAPE & PROXIMITY GUARD ===
    local guardState = "ARMED" -- "ARMED" | "HOLDING" | "PAUSED"
    local guardReturnCF = nil
    local guardReason = "None"
    local clearSince = nil

    local function setGuardStatus(msg, col)
        local lbl = cfgApi.btns.GuardStatusLbl
        if lbl then
            lbl.TextColor3 = col or THEME.TextSecondary
            lbl.Text = msg
        end
    end

    local function resetGuardHold()
        guardHolding = false
        guardState = "ARMED"
        guardReturnCF = nil
        clearSince = nil
        extState.arb:release("move", "SAFE_GUARD")
        extState.arb:release("tool", "SAFE_GUARD")
    end
    extState.fn.onGuardRespawn = function()
        if guardState ~= "PAUSED" then
            resetGuardHold()
        end
    end

    extState.fn.setSafeEscape = function(v)
        extState.safeEscapeEnabled = v
        if not v and not extState.proxGuardEnabled then
            resetGuardHold()
            setGuardStatus("Guard: Idle  |  Enable Safe Escape or Proximity Guard", THEME.TextSecondary)
        elseif v then
            if guardState == "PAUSED" then guardState = "ARMED"; guardHolding = false end
            setGuardStatus("Guard: Armed (" .. extState.safePctOptions[extState.safeEscapePctIdx].label .. " HP Escape)", THEME.SuccessText)
        end
    end

    extState.fn.setProxGuard = function(v)
        extState.proxGuardEnabled = v
        if not v and not extState.safeEscapeEnabled then
            resetGuardHold()
            setGuardStatus("Guard: Idle  |  Enable Safe Escape or Proximity Guard", THEME.TextSecondary)
        elseif v then
            if guardState == "PAUSED" then guardState = "ARMED"; guardHolding = false end
            setGuardStatus("Guard: Armed (" .. extState.proxDistOptions[extState.proxDistIdx].label .. " Proximity)", THEME.SuccessText)
        end
    end

    local function isAtSafeSpot(pos, char)
        if char and char:FindFirstChild("SafeZoneShield") then return true end
        for _, opt in ipairs(extState.safeDestOptions) do
            local cf = resolveMapLocCFrame(opt)
            if cf and (pos - cf.Position).Magnitude <= 90 then
                return true
            end
        end
        return false
    end

    local function findThreat(centerPos, maxDist, filterMode)
        local bestPlr, bestDist = nil, maxDist
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if hum and root and hum.Health > 0 then
                    local d = (root.Position - centerPos).Magnitude
                    if d <= bestDist then
                        local isInvis = plr:GetAttribute("SPTS_Invisible") ~= nil
                        if not isInvis then
                            local ut = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
                            isInvis = ut and ut:IsA("BasePart") and (ut.Transparency >= 0.95 or ut.LocalTransparencyModifier >= 0.95) or false
                        end
                        local ls = plr:FindFirstChild("leaderstats")
                        local st = ls and ls:FindFirstChild("Status") and tostring(ls.Status.Value) or ""
                        local isHostile = (st == "Lawbreaker" or st == "Criminal" or st == "Villain" or st == "Supervillain")

                        local match = (filterMode == "all")
                            or (filterMode == "hostile" and (isInvis or isHostile))
                            or (filterMode == "invis" and isInvis)
                        if match then
                            bestDist = d
                            bestPlr = plr
                        end
                    end
                end
            end
        end
        return bestPlr, bestDist
    end

    -- === 4B. AUTO INVIS (RE-CLOAKS BETWEEN / AFTER ATTACKS) ===
    local function tryAutoInvis()
        if not extState.autoInvis or not ScreenGui.Parent or isTornDown then return end
        if LocalPlayer:GetAttribute("SPTS_Invisible") ~= nil then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (char and hum and hum.Health > 0) then return end

        local env = getMainEnv()
        local data = env and env._G and env._G.ClientPlrData
        if not data then return end
        local mqNo = (data.QuestData and data.QuestData.MainQuest and data.QuestData.MainQuest.No) or 0
        local pp = data.PsychicPower or 0
        if mqNo < 4 or pp < 20 then return end
        if (env and env.SoulAttacking) or lastSoulTarget ~= nil then return end

        local hasX2 = (data.Inventory and data.Inventory.x2SkillSpeed) == true
        local minGap = hasX2 and 0.90 or 1.45
        local now = tick()
        if (now - (GH.lastInvisCastTick or 0)) < minGap then return end

        GH.lastInvisCastTick = now
        RemoteEvent:FireServer({ "Skill_Invisible" })
    end
    extState.fn.tryAutoInvis = tryAutoInvis

    track(LocalPlayer:GetAttributeChangedSignal("SPTS_Invisible"):Connect(function()
        if not extState.autoInvis or not ScreenGui.Parent or isTornDown then return end
        if LocalPlayer:GetAttribute("SPTS_Invisible") == nil then
            local env = getMainEnv()
            local data = env and env._G and env._G.ClientPlrData
            local hasX2 = (data and data.Inventory and data.Inventory.x2SkillSpeed) == true
            task.delay(hasX2 and 0.55 or 1.05, function()
                if extState.autoInvis and ScreenGui.Parent and not isTornDown then
                    tryAutoInvis()
                end
            end)
        end
    end))

    -- Monitor Loop (Target Stats 2 Hz when visible + AFK Guard 5 Hz + Auto Invis)
    task.spawn(function()
        local ticks = 0
        while ScreenGui.Parent do
            ticks += 1
            if ticks % 3 == 0 and pageUtility.Visible and targetPlayer then
                if extState.fn.refreshTargetStats then extState.fn.refreshTargetStats() end
            end
            if extState.autoInvis then
                tryAutoInvis()
            end

            if extState.safeEscapeEnabled or extState.proxGuardEnabled then
                local char = LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")

                if hum and root and hum.Health > 0 and hum.MaxHealth > 0 then
                    local hpPct = (hum.Health / hum.MaxHealth) * 100
                    local safeDestOpt = extState.safeDestOptions[extState.safeEscapeDestIdx] or extState.safeDestOptions[1]
                    local safeCF = resolveMapLocCFrame(safeDestOpt)
                    local proxDist = (extState.proxDistOptions[extState.proxDistIdx] or extState.proxDistOptions[2]).val
                    local filterMode = (extState.proxFilterOptions[extState.proxFilterIdx] or extState.proxFilterOptions[1]).mode
                    local actionMode = (extState.proxActionOptions[extState.proxActionIdx] or extState.proxActionOptions[1]).mode

                    if not guardHolding and guardState ~= "ARMED" then
                        resetGuardHold()
                    end
                    if guardState == "PAUSED" then
                        guardHolding = true
                        extState.arb:claim("move", extState.arb.P1, "SAFE_GUARD", 2.0)
                        extState.arb:claim("tool", extState.arb.P1, "SAFE_GUARD", 2.0)
                        if safeCF and (root.Position - safeCF.Position).Magnitude > 60 then
                            tpTo(safeCF)
                        end
                    elseif guardState == "HOLDING" then
                        guardHolding = true
                        extState.arb:claim("move", extState.arb.P1, "SAFE_GUARD", 2.0)
                        extState.arb:claim("tool", extState.arb.P1, "SAFE_GUARD", 2.0)
                        local hpReady = (not extState.safeEscapeEnabled) or (hpPct >= 98)
                        local threat = nil
                        if extState.proxGuardEnabled and guardReturnCF then
                            threat = findThreat(guardReturnCF.Position, proxDist * 1.35, filterMode)
                        end

                        if hpReady and not threat then
                            clearSince = clearSince or tick()
                            local needWait = (guardReason:sub(1, 6) == "Threat") and 4 or 1.5
                            if (tick() - clearSince) >= needWait then
                                local ret = guardReturnCF
                                resetGuardHold()
                                setGuardStatus("Guard: Area safe — Resuming (" .. guardReason .. " cleared)", THEME.SuccessText)
                                if ret and not activeZoneStat and not autoMainQuest and not autoTP and not smartBTFarm and not extState.mqBTActive then
                                    tpTo(ret)
                                end
                            else
                                local left = math.max(0, needWait - (tick() - clearSince))
                                setGuardStatus(string.format("Guard: Healing/Clearing (resuming in %.1fs)...", left), THEME.AccentBright)
                            end
                        else
                            clearSince = nil
                            if safeCF and (root.Position - safeCF.Position).Magnitude > 60 then
                                tpTo(safeCF)
                            end
                            setGuardStatus(string.format("Guard: Holding Safe (%s | HP %.0f%%)", guardReason, hpPct), THEME.WarningBorder)
                        end
                    else -- "ARMED"
                        local safeThreshold = (extState.safePctOptions[extState.safeEscapePctIdx] or extState.safePctOptions[2]).val
                        local btEmergencyThreshold = math.max(4, math.min(safeThreshold, smartEscapePct - 6))
                        local guardEnv = getMainEnv()
                        local activeBt = GH.getActiveBTFarmZone(guardEnv and guardEnv._G and guardEnv._G.ClientPlrData)
                        local btLoopActive = (smartBTFarm == true) or (extState.mqBTActive == true)
                        local handledBy10THop = extState.hopOn10TLowHP and (btLoopActive and activeBt and activeBt.part == "LavaPart2")
                        local lowHPTriggered = extState.safeEscapeEnabled
                            and not extState.hop10THolding
                            and not handledBy10THop
                            and ((not btLoopActive and hpPct <= safeThreshold) or (btLoopActive and hpPct <= btEmergencyThreshold))
                            and not isAtSafeSpot(root.Position, char)

                        if lowHPTriggered and safeCF then
                            guardReturnCF = root.CFrame
                            guardHolding = true
                            guardState = "HOLDING"
                            guardReason = string.format("Low HP %.0f%%", hpPct)
                            clearSince = nil
                            extState.arb:preempt(extState.arb.P1, "SAFE_GUARD", 3.0)
                            pcall(stopSoulAttackNPC)
                            tpTo(safeCF)
                            setGuardStatus(string.format("Guard: Escaped Low HP (%.0f%%) -> %s", hpPct, safeDestOpt.label), THEME.DangerText)
                            if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                                task.spawn(extState.fn.sendDiscordAlert, "Safe Escape Triggered", string.format("HP %.0f%% -> Escaped to %s.", hpPct, safeDestOpt.label), 0xF59E0B)
                            end
                        elseif extState.proxGuardEnabled and not isAtSafeSpot(root.Position, char) then
                            local threat, dist = findThreat(root.Position, proxDist, filterMode)
                            if threat and safeCF then
                                guardReturnCF = root.CFrame
                                guardHolding = true
                                extState.arb:preempt(extState.arb.P1, "SAFE_GUARD", 3.0)
                                pcall(stopSoulAttackNPC)
                                tpTo(safeCF)
                                if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                                    task.spawn(extState.fn.sendDiscordAlert, "Proximity Guard Triggered", string.format("Threat `%s` (%.0fm) -> Action: %s", threat.Name, dist, actionMode), 0xEF4444)
                                end
                                if actionMode == "hop" then
                                    guardState = "PAUSED"
                                    guardReason = "Threat " .. threat.Name
                                    setGuardStatus(string.format("Guard: %s (%.0fm) -> Safe + Hopping!", threat.Name, dist), THEME.DangerText)
                                    task.spawn(extState.fn.smartHop)
                                elseif actionMode == "pause" then
                                    guardState = "PAUSED"
                                    guardReason = "Threat " .. threat.Name
                                    setGuardStatus(string.format("Guard: Paused for %s (%.0fm). Toggle to resume.", threat.Name, dist), THEME.WarningBorder)
                                else
                                    guardState = "HOLDING"
                                    guardReason = "Threat " .. threat.Name
                                    clearSince = nil
                                    setGuardStatus(string.format("Guard: Escaped %s (%.0fm) -> Waiting...", threat.Name, dist), THEME.WarningBorder)
                                end
                            end
                        end
                    end
                end
            else
                if guardHolding then resetGuardHold() end
            end

            -- Auto-Hop when server population exceeds user-configured threshold
            if extState.autoPopHopEnabled and not extState.remotePaused and not hopBusy and not extState.hop10THolding then
                local nowPop = tick()
                if (nowPop - (extState.startedAt or 0)) >= 4.5 and (nowPop - (extState.autoPopLastTry or 0)) >= 20 then
                    local curPlr = #Players:GetPlayers()
                    local maxAllowed = math.clamp(math.floor(tonumber(extState.autoPopMax) or 1), 1, 50)
                    if curPlr > maxAllowed then
                        extState.autoPopLastTry = nowPop
                        local reason = string.format("High Pop (%d > max %d)", curPlr, maxAllowed)
                        setSrvStatus(reason .. " — scanning for low-pop server...", THEME.WarningBorder)
                        task.spawn(extState.fn.smartHop, maxAllowed, false, reason)
                    end
                end
            end

            -- AFK Failsafe Watchdog (Void recovery, fling clamp, death/IntroGui stall, hung server-hop timeout)
            if extState.failsafeEnabled then
                if hopBusy and hopStartedAt > 0 and (tick() - hopStartedAt) >= 12 then
                    if hopActiveId then failedServers[hopActiveId] = true end
                    qotQueuedThisSession = false
                    hopStartedAt = 0
                    extState.hopGen = (extState.hopGen or 0) + 1
                    local myHopGen = extState.hopGen
                    if hopAttempts < 3 then
                        setSrvStatus("Hop handshake timed out (12s), trying another server...", THEME.WarningBorder)
                        if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                            task.spawn(extState.fn.sendDiscordAlert, "Hop Failsafe", "Teleport handshake timed out after 12s — retrying another server.", 0xF59E0B)
                        end
                        task.spawn(function()
                            if ScreenGui.Parent and hopBusy and extState.hopGen == myHopGen then
                                attemptHopStep()
                            end
                        end)
                    else
                        setHopBusy(false)
                        setSrvStatus("Hop timed out cleanly after 3 attempts.", THEME.DangerText)
                    end
                end

                local char = LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if char and hum and root and hum.Health > 0 then
                    if root.Position.Y < 80 then
                        extState.arb:suspend(2.5, "VoidRecovery")
                        root.AssemblyLinearVelocity = Vector3.zero
                        clearZonePlatform()
                        local safeDestOpt = extState.safeDestOptions[extState.safeEscapeDestIdx] or extState.safeDestOptions[1]
                        local safeCF = resolveMapLocCFrame(safeDestOpt) or CFrame.new(445, 251, 882)
                        tpTo(safeCF)
                        if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                            task.spawn(extState.fn.sendDiscordAlert, "Failsafe: Void Recovery", string.format("Recovered character from void (Y=%.0f) -> Safe Spot.", root.Position.Y), 0xEF4444)
                        end
                    else
                        local env = getMainEnv()
                        local vel = root.AssemblyLinearVelocity
                        if not (env and env.Flying) and (math.abs(vel.Y) > 160 or (vel.Magnitude > 260 and (activeZoneStat or smartBTFarm))) then
                            root.AssemblyLinearVelocity = Vector3.zero
                            hum.PlatformStand = false
                            hum.Sit = false
                        elseif (activeZoneStat or (smartBTFarm and smartFarmState == "BT")) and not guardHolding and not extState.hop10THolding and not extState.remotePaused then
                            if hum.Sit or hum.PlatformStand then
                                hum.Sit = false
                                hum.PlatformStand = false
                            end
                        end
                    end
                    GH.deadStuckSince = nil
                elseif autoRespawn then
                    local intro = pGui:FindFirstChild("IntroGui")
                    local introActive = intro and intro.Enabled
                    local delaySec = extState.respawnDelay or 0
                    local anchorTs = GH.lastDeathTs or GH.introSeenSince
                    if (introActive or (GH.lastDeathTs ~= nil)) and anchorTs and (tick() - anchorTs) >= (delaySec + 6) then
                        GH.deadStuckSince = GH.deadStuckSince or tick()
                        if (tick() - GH.deadStuckSince) >= 5.5 then
                            GH.deadStuckSince = tick()
                            if extState.fn.resetLoopTransientState then extState.fn.resetLoopTransientState() end
                            RemoteEvent:FireServer({ "Respawn" })
                            local pb = intro and intro:FindFirstChild("PlayBtn")
                            if pb then pcall(fireButton, pb) end
                            if extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                                task.spawn(extState.fn.sendDiscordAlert, "Failsafe: Respawn Watchdog", "Forced Respawn after character stayed dead / stuck on IntroGui.", 0xF59E0B)
                            end
                        end
                    else
                        GH.deadStuckSince = nil
                    end
                end
            end

            task.wait((extState.safeEscapeEnabled or extState.proxGuardEnabled) and 0.2 or 0.35)
        end
    end)

    -- Disconnect / Kick Alert Listener
    do
        local GuiService = game:GetService("GuiService")
        track(GuiService.ErrorMessageChanged:Connect(function(msg)
            if type(msg) == "string" and msg ~= "" and extState.fn.sendDiscordAlert and extState.discord.alertsEnabled then
                local lt = extState.liveTelemetry or {}
                local function f(n, v) return { name = n, value = v, inline = true } end
                task.spawn(extState.fn.sendDiscordAlert, "Disconnected / Kicked", "```" .. string.sub(msg, 1, 240) .. "```", 0xEF4444, {
                    f("PS", "`" .. fmtNum(lt.ps or 0) .. "`"),
                    f("FS", "`" .. fmtNum(lt.fs or 0) .. "`"),
                    f("BT", "`" .. fmtNum(lt.bt or 0) .. "`"),
                    f("Shards", "`" .. fmtNum(lt.shards or 0) .. "`"),
                    f("Players", string.format("`%d/%d`", #Players:GetPlayers(), Players.MaxPlayers or 30)),
                    f("Server", "`" .. string.sub(game.JobId or "?", 1, 8) .. "`"),
                })
            end
        end))
    end
    end

    local function initPerfAndLightMod()

    -- === 5. LOW RENDER MODE (POTATO), CLEAR TREES, HIDE ATTACK VFX & MAP CLUTTER ===
    local lowRenderGen = 0
    local lowConns = {}
    local lowSnap = nil
    local finishLowRestore = nil
    local vfxConns = {}
    local vfxCharSnap = setmetatable({}, { __mode = "k" })
    local savedAdvEfx = nil
    local treeGen = 0
    local treeConns = {}
    local treeSnap = { tr = {}, col = {}, sh = {}, qry = {}, dec = {}, en = {} }
    local finishTreeRestore = nil
    local clutterGen = 0
    local clutterConns = {}
    local clutterSnap = nil
    local finishClutterRestore = nil
    local buildingsGen = 0
    local buildingsConns = {}
    local buildingsSnap = nil
    local finishBuildingsRestore = nil
    local perfBaseSnap = {
        tr  = setmetatable({}, { __mode = "k" }),
        col = setmetatable({}, { __mode = "k" }),
        sh  = setmetatable({}, { __mode = "k" }),
        qry = setmetatable({}, { __mode = "k" }),
        dec = setmetatable({}, { __mode = "k" }),
    }

    local function recordBaseHideProps(d)
        if d:IsA("BasePart") then
            if perfBaseSnap.tr[d] == nil then
                perfBaseSnap.tr[d] = d.Transparency
                perfBaseSnap.col[d] = d.CanCollide
                perfBaseSnap.sh[d] = d.CastShadow
                perfBaseSnap.qry[d] = d.CanQuery
            end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            if perfBaseSnap.dec[d] == nil then
                perfBaseSnap.dec[d] = d.Transparency
            end
        end
    end

    local function isHeldByHideMode(d, excludeMode)
        if excludeMode ~= "tree" and extState.clearTrees
            and (treeSnap.tr[d] ~= nil or treeSnap.dec[d] ~= nil or treeSnap.en[d] ~= nil) then
            return true
        end
        if excludeMode ~= "bld" and extState.hideBuildings and buildingsSnap
            and (buildingsSnap.tr[d] ~= nil or buildingsSnap.col[d] ~= nil or buildingsSnap.sh[d] ~= nil or buildingsSnap.en[d] ~= nil) then
            return true
        end
        if excludeMode ~= "clut" and extState.hideClutter and clutterSnap
            and (clutterSnap.tr[d] ~= nil or clutterSnap.col[d] ~= nil or clutterSnap.sh[d] ~= nil or clutterSnap.en[d] ~= nil) then
            return true
        end
        return false
    end

    local PROTECTED_MAP_NAMES = {
        Training_Collisions = true,
        Safezones = true,
        QuestNPC = true,
        Respawns = true,
        SpawnLocation = true,
        Portals = true,
        MonsterSpawns = true,
        Training_WarnBbGuis = true,
        ProximityPrompts = true,
        SurfaceGuis = true,
        WhiteLists = true,
    }
    local TREE_CONTAINER_NAMES = {
        NewTree = true,
        Trees = true,
        ParkTree = true,
        Bushes = true,
        Tree = true,
    }

    local function updatePerfStatus()
        local lbl = cfgApi.btns.PerfStatusLbl
        if not lbl then return end
        local flags = {}
        if extState.lowRender then table.insert(flags, "Potato") end
        if extState.clearTrees then table.insert(flags, "ClearTrees") end
        if extState.hideBuildings then table.insert(flags, "StripBuildings") end
        if extState.hideAttackVFX then table.insert(flags, "HideVFX") end
        if extState.hideClutter then table.insert(flags, "HideClutter") end
        if extState.cpuSaverEnabled then table.insert(flags, "3DRenderOff") end
        if #flags == 0 then
            lbl.TextColor3 = THEME.TextSecondary
            lbl.Text = "Performance: Map-isolated (never touches Monsters or Hitboxes)"
        else
            lbl.TextColor3 = THEME.AccentBright
            lbl.Text = "Active: " .. table.concat(flags, ", ") .. " | Combat & Monsters isolated"
        end
    end

    local function isProtectedMapDescendant(d, map)
        local cur = d
        while cur and cur ~= map do
            if PROTECTED_MAP_NAMES[cur.Name] then return true end
            cur = cur.Parent
        end
        return d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("Humanoid")
    end

    local function simplifyMapInst(d, snap)
        if not d or not d.Parent then return end
        if (GH.clearedTreeParts and GH.clearedTreeParts[d]) or (GH.hiddenClutterParts and GH.hiddenClutterParts[d]) then return end
        if isHeldByHideMode(d, "low") then return end
        if d:IsA("BasePart") then
            local mat = d.Material
            if mat ~= Enum.Material.SmoothPlastic then
                if snap.mat[d] == nil then snap.mat[d] = mat end
                d.Material = Enum.Material.SmoothPlastic
            end
            if d.CastShadow then
                snap.sh[d] = true
                d.CastShadow = false
            end
            local refl = d.Reflectance
            if refl ~= 0 then
                if snap.refl[d] == nil then snap.refl[d] = refl end
                d.Reflectance = 0
            end
            if d:IsA("MeshPart") then
                local tid = d.TextureID
                if tid ~= "" then
                    if snap.meshTex[d] == nil then snap.meshTex[d] = tid end
                    d.TextureID = ""
                end
            end
        elseif d:IsA("SpecialMesh") then
            local tid = d.TextureId
            if tid ~= "" then
                if snap.smTex[d] == nil then snap.smTex[d] = tid end
                d.TextureId = ""
            end
        elseif d:IsA("SurfaceAppearance") then
            if not snap.sa[d] then snap.sa[d] = d.Parent end
            d.Parent = nil
        elseif d:IsA("Texture") or d:IsA("Decal") then
            local tr = d.Transparency
            if tr < 1 then
                if snap.decals[d] == nil then snap.decals[d] = tr end
                d.Transparency = 1
            end
        elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
            or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Light") then
            if d.Enabled then
                snap.en[d] = true
                d.Enabled = false
            end
        elseif d:IsA("Explosion") then
            d.Visible = false
        end
    end

    local function applyLowLighting()
        Lighting.GlobalShadows = false
        Lighting.ShadowSoftness = 0
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
        Lighting.FogStart = 100000
        Lighting.FogEnd = 1000000
        for _, ch in ipairs(Lighting:GetChildren()) do
            if ch:IsA("Atmosphere") then
                ch.Density = 0
                ch.Haze = 0
                ch.Glare = 0
            elseif (ch:IsA("BloomEffect") or ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect")
                or ch:IsA("SunRaysEffect") or ch:IsA("ColorGradingEffect") or ch:IsA("ColorCorrectionEffect"))
                and ch.Name ~= "SPTS_EyeCareDark" then
                ch.Enabled = false
            end
        end
    end

    local perfRunService = game:GetService("RunService")
    local PERF_SLICE_SEC = 0.003
    local perfFrameId = 0
    local perfSliceFrame = -1
    local perfSliceStart = 0
    local perfSliceWorkers = 0
    local perfTickConn = nil

    local function attachPerfTicker()
        perfSliceWorkers += 1
        if not perfTickConn and not isTornDown then
            perfTickConn = perfRunService.Heartbeat:Connect(function()
                if isTornDown then
                    if perfTickConn then
                        perfTickConn:Disconnect()
                        perfTickConn = nil
                    end
                    return
                end
                perfFrameId += 1
            end)
        end
    end

    local function detachPerfTicker()
        perfSliceWorkers = math.max(0, perfSliceWorkers - 1)
        if perfSliceWorkers == 0 and perfTickConn then
            perfTickConn:Disconnect()
            perfTickConn = nil
        end
    end

    local function spawnPerfWorker(fn)
        task.spawn(function()
            attachPerfTicker()
            local ok, err = pcall(fn)
            detachPerfTicker()
            if not ok then warn("[SPTS Perf]", err) end
        end)
    end

    local function createPerfSlicer(isCancelled)
        local ops = 0
        if perfSliceFrame ~= perfFrameId then
            perfSliceFrame = perfFrameId
            perfSliceStart = os.clock()
        end
        return function()
            ops += 1
            if ops % 24 ~= 0 then return false end
            if perfSliceFrame ~= perfFrameId then
                perfSliceFrame = perfFrameId
                perfSliceStart = os.clock()
                return false
            end
            if (os.clock() - perfSliceStart) >= PERF_SLICE_SEC then
                local waitFromFrame = perfFrameId
                repeat
                    task.wait()
                    if not ScreenGui.Parent or isTornDown or (isCancelled and isCancelled()) then
                        return true
                    end
                until perfFrameId ~= waitFromFrame or (os.clock() - perfSliceStart) >= 0.015
                if perfSliceFrame ~= perfFrameId then
                    perfSliceFrame = perfFrameId
                    perfSliceStart = os.clock()
                end
            end
            return false
        end
    end

    local function waitForPerfMap(isCancelled)
        local map = workspace:FindFirstChild("Map")
        if map and map:FindFirstChild("Decorations") then return map end
        local deadline = os.clock() + 15
        while os.clock() < deadline do
            if not ScreenGui.Parent or isTornDown or (isCancelled and isCancelled()) then return nil end
            map = workspace:FindFirstChild("Map")
            if map and map:FindFirstChild("Decorations") then return map end
            task.wait(0.25)
        end
        return workspace:FindFirstChild("Map")
    end

    local function runSlicedDFS(roots, initTag, visitFn, isCancelled)
        spawnPerfWorker(function()
            task.wait()
            if not ScreenGui.Parent or isTornDown or isCancelled() then return end
            local map = waitForPerfMap(isCancelled)
            if not map or not ScreenGui.Parent or isTornDown or isCancelled() then return end
            local rList = type(roots) == "function" and roots(map) or roots
            if not rList or #rList == 0 then return end
            local stack, tags = {}, {}
            for i = #rList, 1, -1 do
                local n = #stack + 1
                stack[n] = rList[i]
                tags[n] = initTag
            end
            local slicer = createPerfSlicer(isCancelled)
            while #stack > 0 do
                if isCancelled() or not ScreenGui.Parent or isTornDown then return end
                local topN = #stack
                local inst = stack[topN]
                local tag = tags[topN]
                stack[topN] = nil
                tags[topN] = nil
                if inst and inst.Parent then
                    local descend, nextTag = visitFn(inst, tag)
                    if descend then
                        local ch = inst:GetChildren()
                        for i = #ch, 1, -1 do
                            local n = #stack + 1
                            stack[n] = ch[i]
                            tags[n] = nextTag
                        end
                    end
                end
                if slicer() then return end
            end
        end)
    end

    local function collectVisualMapRoots(map)
        local queue = {}
        for _, top in ipairs(map:GetChildren()) do
            if not PROTECTED_MAP_NAMES[top.Name] then
                table.insert(queue, top)
            end
        end
        return queue
    end

    local function restoreLowSnap(snap, genToCheck)
        if not snap then return end
        if snap.ql then
            pcall(function() settings().Rendering.QualityLevel = snap.ql end)
        end
        if snap.meshDetail then
            pcall(function() settings().Rendering.MeshPartDetailLevel = snap.meshDetail end)
        end
        local ter = workspace:FindFirstChildOfClass("Terrain")
        if ter and snap.terrain then
            for k, v in pairs(snap.terrain) do
                pcall(function() ter[k] = v end)
            end
        end
        local tickYield = (genToCheck and not isTornDown) and createPerfSlicer(function()
            return lowRenderGen ~= genToCheck
        end) or nil
        for inst, mat in pairs(snap.mat) do
            if inst.Parent then inst.Material = mat end
            if tickYield and tickYield() then return end
        end
        for inst in pairs(snap.sh) do
            if inst.Parent and not isHeldByHideMode(inst, "low") then inst.CastShadow = true end
            if tickYield and tickYield() then return end
        end
        for inst, r in pairs(snap.refl) do
            if inst.Parent then inst.Reflectance = r end
            if tickYield and tickYield() then return end
        end
        for inst, par in pairs(snap.sa) do
            if par and par.Parent then inst.Parent = par end
            if tickYield and tickYield() then return end
        end
        for inst, tid in pairs(snap.meshTex) do
            if inst.Parent then inst.TextureID = tid end
            if tickYield and tickYield() then return end
        end
        for inst, tid in pairs(snap.smTex) do
            if inst.Parent then inst.TextureId = tid end
            if tickYield and tickYield() then return end
        end
        for inst, tr in pairs(snap.decals) do
            if inst.Parent and not isHeldByHideMode(inst, "low") then inst.Transparency = tr end
            if tickYield and tickYield() then return end
        end
        for inst in pairs(snap.en) do
            if inst.Parent and not isHeldByHideMode(inst, "low") then inst.Enabled = true end
            if tickYield and tickYield() then return end
        end
    end

    -- Potato extras: visual-only objects the Map pass deliberately skips because they live in protected
    -- gameplay folders (training zones, quest NPCs, respawns), special NPCs, other players, the 3D
    -- leaderboards (~1000 GUI objects) and world billboards. Only flips .Enabled on emitters, lights,
    -- beams and world GUIs; never touches parts, hitboxes, monsters, prompts or the hub's own SPTS_ GUIs.
    -- Re-sweeps every 10s so new players, respawned auras and rebuilt leaderboards stay off.
    extState.extraVis = { on = false, gen = 0, snap = {} }
    extState.fn.setExtraVisuals = function(val)
        local ev = extState.extraVis
        ev.gen += 1
        local myGen = ev.gen
        ev.on = (val == true)
        if not ev.on then
            for inst in pairs(ev.snap) do
                if inst.Parent then pcall(function() inst.Enabled = true end) end
            end
            table.clear(ev.snap)
            return
        end
        local function hideInst(d)
            local isFx = d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Fire")
                or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Light")
            local isWorldGui = (d:IsA("BillboardGui") or d:IsA("SurfaceGui")) and d.Name:sub(1, 5) ~= "SPTS_"
            if (isFx or isWorldGui) and d.Enabled then
                ev.snap[d] = true
                d.Enabled = false
            end
        end
        local function sweep()
            for inst in pairs(ev.snap) do
                if not inst.Parent then ev.snap[inst] = nil end
            end
            local roots = {}
            local map = workspace:FindFirstChild("Map")
            if map then
                for name in pairs(PROTECTED_MAP_NAMES) do
                    local f = map:FindFirstChild(name)
                    if f then roots[#roots + 1] = f end
                end
            end
            for _, nm in ipairs({ "SpecialNpcs", "Leaderboards", "MonsterSpawns" }) do
                local f = workspace:FindFirstChild(nm)
                if f then roots[#roots + 1] = f end
            end
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer and plr.Character then roots[#roots + 1] = plr.Character end
            end
            -- ~11k instances total (~12ms); yield every 400 so no single frame spikes
            local n = 0
            for _, r in ipairs(roots) do
                if ev.gen ~= myGen or not ev.on then return end
                for _, d in ipairs(r:GetDescendants()) do
                    hideInst(d)
                    n += 1
                    if n % 400 == 0 then
                        task.wait()
                        if ev.gen ~= myGen or not ev.on then return end
                    end
                end
            end
        end
        task.spawn(function()
            while ev.gen == myGen and ev.on and ScreenGui.Parent and not isTornDown do
                local okS, errS = pcall(sweep)
                if not okS then warn("[SPTS Perf] extra visuals sweep: " .. tostring(errS)) end
                task.wait(10)
            end
        end)
    end

    extState.fn.setLowRender = function(val)
        extState.lowRender = val
        if extState.fn.setExtraVisuals then extState.fn.setExtraVisuals(val == true) end
        lowRenderGen += 1
        local myGen = lowRenderGen
        for _, c in ipairs(lowConns) do pcall(function() c:Disconnect() end) end
        table.clear(lowConns)

        if val then
            if finishLowRestore then finishLowRestore(); finishLowRestore = nil end
            if cfgApi.captureBaseLighting then cfgApi.captureBaseLighting() end
            local okRQ, curRQ = pcall(function() return settings().Rendering.QualityLevel end)
            local okMD, curMD = pcall(function() return settings().Rendering.MeshPartDetailLevel end)
            local ter = workspace:FindFirstChildOfClass("Terrain")
            local okDec, curDec = pcall(function() return ter and ter.Decoration end)

            local snap = {
                ql = okRQ and curRQ or nil,
                meshDetail = okMD and curMD or nil,
                terrain = ter and {
                    WaterWaveSize = ter.WaterWaveSize,
                    WaterWaveSpeed = ter.WaterWaveSpeed,
                    WaterReflectance = ter.WaterReflectance,
                    WaterTransparency = ter.WaterTransparency,
                    Decoration = okDec and curDec or nil,
                } or nil,
                mat = {},
                sh = {},
                refl = {},
                meshTex = {},
                smTex = {},
                sa = {},
                decals = {},
                en = {},
            }
            lowSnap = snap

            pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
            pcall(function() settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01 end)
            if ter then
                ter.WaterWaveSize = 0
                ter.WaterWaveSpeed = 0
                ter.WaterReflectance = 0
                ter.WaterTransparency = 1
                pcall(function() ter.Decoration = false end)
            end

            table.insert(lowConns, Lighting.Changed:Connect(function(prop)
                if extState.lowRender and not cfgApi.lightingIgnoring
                    and (prop == "GlobalShadows" or prop == "FogStart" or prop == "FogEnd"
                    or prop == "EnvironmentDiffuseScale" or prop == "EnvironmentSpecularScale") then
                    if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
                end
            end))
            for _, ch in ipairs(Lighting:GetChildren()) do
                if ch:IsA("Atmosphere") then
                    table.insert(lowConns, ch.Changed:Connect(function()
                        if extState.lowRender and not cfgApi.lightingIgnoring then
                            if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
                        end
                    end))
                elseif (ch:IsA("BloomEffect") or ch:IsA("BlurEffect") or ch:IsA("DepthOfFieldEffect")
                    or ch:IsA("SunRaysEffect") or ch:IsA("ColorGradingEffect") or ch:IsA("ColorCorrectionEffect"))
                    and ch.Name ~= "SPTS_EyeCareDark" then
                    table.insert(lowConns, ch:GetPropertyChangedSignal("Enabled"):Connect(function()
                        if extState.lowRender and not cfgApi.lightingIgnoring and ch.Enabled then
                            if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
                        end
                    end))
                end
            end

            local function bindLowMap(m)
                if not (m and extState.lowRender and lowRenderGen == myGen and lowSnap == snap) then return end
                table.insert(lowConns, m.DescendantAdded:Connect(function(d)
                    if extState.lowRender and lowSnap == snap and not isProtectedMapDescendant(d, m) then
                        simplifyMapInst(d, snap)
                    end
                end))
            end
            local mapNow = workspace:FindFirstChild("Map")
            if mapNow then
                bindLowMap(mapNow)
            else
                task.spawn(function()
                    local m = waitForPerfMap(function() return lowRenderGen ~= myGen or not extState.lowRender end)
                    bindLowMap(m)
                end)
            end
            runSlicedDFS(function(m)
                return collectVisualMapRoots(m)
            end, false, function(inst)
                if PROTECTED_MAP_NAMES[inst.Name] or inst:IsA("Humanoid") then return false end
                if not (inst:IsA("ClickDetector") or inst:IsA("ProximityPrompt")) then
                    simplifyMapInst(inst, snap)
                end
                return true
            end, function()
                return lowRenderGen ~= myGen or not extState.lowRender
            end)
        elseif lowSnap then
            local snap = lowSnap
            lowSnap = nil
            finishLowRestore = function()
                finishLowRestore = nil
                restoreLowSnap(snap, nil)
            end
            if isTornDown then
                finishLowRestore()
            else
                spawnPerfWorker(function()
                    task.wait()
                    if lowRenderGen ~= myGen or isTornDown then return end
                    restoreLowSnap(snap, myGen)
                    if lowRenderGen == myGen then finishLowRestore = nil end
                end)
            end
        end
        if cfgApi.reapplyLighting then cfgApi.reapplyLighting() end
        updatePerfStatus()
    end

    -- Ephemeral Effects objects get auto-deleted by Debris; never cache them in Lua tables!
    local function suppressEffectInst(d)
        if not d or not d.Parent then return end
        if d:IsA("BasePart") then
            d.LocalTransparencyModifier = 1
            if d.CastShadow then d.CastShadow = false end
        elseif d:IsA("ParticleEmitter") then
            if d.Enabled then d.Enabled = false end
            d.Rate = 0
            d.TimeScale = 0
            d:Clear()
        elseif d:IsA("Trail") or d:IsA("Beam")
            or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Light") then
            if d.Enabled then d.Enabled = false end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            d.Transparency = 1
        elseif d:IsA("Explosion") then
            d.Visible = false
        end
    end

    local function suppressCharVFX(d)
        if not d or not d.Parent then return end
        if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
            or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Light") then
            if d.Enabled then
                if vfxCharSnap[d] == nil then vfxCharSnap[d] = true end
                d.Enabled = false
            end
        elseif d:IsA("Explosion") then
            d.Visible = false
        end
    end

    extState.fn.setHideAttackVFX = function(val)
        extState.hideAttackVFX = val
        if vfxConns.charConn then
            pcall(function() vfxConns.charConn:Disconnect() end)
            vfxConns.charConn = nil
        end
        for _, c in ipairs(vfxConns) do pcall(function() c:Disconnect() end) end
        table.clear(vfxConns)
        local env = getMainEnv()
        local settingsTbl = env and env._G and env._G.ClientPlrData and env._G.ClientPlrData.Settings
        if val then
            if settingsTbl and savedAdvEfx == nil then
                savedAdvEfx = settingsTbl.Hide_AdvSkill_EFX
                settingsTbl.Hide_AdvSkill_EFX = true
            end
            local eff = workspace:FindFirstChild("Effects")
            if eff then
                table.insert(vfxConns, eff.DescendantAdded:Connect(function(d)
                    if extState.hideAttackVFX then
                        suppressEffectInst(d)
                    end
                end))
                for _, d in ipairs(eff:GetDescendants()) do
                    suppressEffectInst(d)
                end
            end
            local function hookCharVFX(ch)
                if vfxConns.charConn then
                    pcall(function() vfxConns.charConn:Disconnect() end)
                    vfxConns.charConn = nil
                end
                if not ch then return end
                vfxConns.charConn = ch.DescendantAdded:Connect(function(d)
                    if extState.hideAttackVFX then
                        suppressCharVFX(d)
                    end
                end)
                for _, d in ipairs(ch:GetDescendants()) do
                    suppressCharVFX(d)
                end
            end
            hookCharVFX(LocalPlayer.Character)
            table.insert(vfxConns, LocalPlayer.CharacterAdded:Connect(function(ch)
                if extState.hideAttackVFX then
                    hookCharVFX(ch)
                end
            end))
        else
            if settingsTbl and savedAdvEfx ~= nil then
                settingsTbl.Hide_AdvSkill_EFX = savedAdvEfx
                savedAdvEfx = nil
            elseif savedAdvEfx ~= nil then
                savedAdvEfx = nil
            end
            for inst, en in pairs(vfxCharSnap) do
                if inst.Parent then inst.Enabled = en end
            end
            table.clear(vfxCharSnap)
        end
        updatePerfStatus()
    end

    local function isTreeOrBushInst(d, map)
        if not d or not d.Parent then return false end
        local cur = d
        while cur and cur ~= map do
            local nm = cur.Name
            if PROTECTED_MAP_NAMES[nm] then return false end
            if TREE_CONTAINER_NAMES[nm] or nm:match("^Theme_Tree") or nm:match("^Tree%d+$") then
                return true
            end
            cur = cur.Parent
        end
        return false
    end

    local function isTreeLeafMesh(name)
        local low = string.lower(name)
        return low:find("leaf", 1, true) ~= nil or low:find("leaves", 1, true) ~= nil or low:find("bush", 1, true) ~= nil
    end

    local function collectTreeRoots(map)
        local roots = {}
        local deco = map:FindFirstChild("Decorations")
        if deco then
            for _, ch in ipairs(deco:GetChildren()) do
                local nm = ch.Name
                if TREE_CONTAINER_NAMES[nm] or nm:match("^Theme_Tree") or nm:match("^Tree%d+$") then
                    table.insert(roots, ch)
                elseif nm == "Expansion_Decoration" then
                    local isl = ch:FindFirstChild("Island")
                    if isl then
                        for _, zone in ipairs(isl:GetChildren()) do
                            for _, zc in ipairs(zone:GetChildren()) do
                                local znm = zc.Name
                                if TREE_CONTAINER_NAMES[znm] or znm:match("^Theme_Tree") or znm:match("^Tree%d+$") then
                                    table.insert(roots, zc)
                                elseif znm == "Environment" then
                                    for _, ec in ipairs(zc:GetChildren()) do
                                        local enm = ec.Name
                                        if TREE_CONTAINER_NAMES[enm] or enm:match("^Theme_Tree") or enm:match("^Tree%d+$") then
                                            table.insert(roots, ec)
                                        end
                                    end
                                end
                            end
                        end
                    end
                elseif nm ~= "Town" and nm ~= "WaterWalkFloor" and nm ~= "NPC_WaterWalkFloor" then
                    table.insert(roots, ch)
                end
            end
        end
        for _, cname in ipairs({ "Training_Decorations", "Night_Decorations", "Modern_Props" }) do
            local f = map:FindFirstChild(cname)
            if f then table.insert(roots, f) end
        end
        return roots
    end

    local function applyClearTreePart(d)
        recordBaseHideProps(d)
        if d:IsA("BasePart") then
            if treeSnap.tr[d] == nil then
                treeSnap.tr[d] = perfBaseSnap.tr[d]
                treeSnap.col[d] = perfBaseSnap.col[d]
                treeSnap.sh[d] = perfBaseSnap.sh[d]
                treeSnap.qry[d] = perfBaseSnap.qry[d]
            end
            d.Transparency = 1
            d.CanCollide = false
            d.CastShadow = false
            -- Only keep CanQuery active on trunks/solid wood so 914 foliage leaf meshes stay out of the raycast BVH
            local keepQry = not isTreeLeafMesh(d.Name)
            d.CanQuery = keepQry
            GH.clearedTreeParts[d] = keepQry or nil
            if not keepQry and GH.indexLOSPart then GH.indexLOSPart(d) end
        elseif (d:IsA("Decal") or d:IsA("Texture")) then
            local origDec = perfBaseSnap.dec[d]
            if origDec ~= nil and origDec < 1 then
                if treeSnap.dec[d] == nil then treeSnap.dec[d] = origDec end
                d.Transparency = 1
            end
        elseif (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")) and d.Enabled then
            treeSnap.en[d] = true
            d.Enabled = false
        end
    end

    local function restoreTrees(genToCheck)
        local tickYield = (genToCheck and not isTornDown) and createPerfSlicer(function()
            return treeGen ~= genToCheck
        end) or nil
        for inst, tr in pairs(treeSnap.tr) do
            if inst.Parent then
                if isHeldByHideMode(inst, "tree") then
                    inst.CanQuery = treeSnap.qry[inst]
                    if ((buildingsSnap and buildingsSnap.col[inst]) or (clutterSnap and clutterSnap.col[inst])) then
                        GH.hiddenClutterParts[inst] = true
                    end
                else
                    inst.Transparency = tr
                    inst.CanCollide = treeSnap.col[inst]
                    inst.CastShadow = treeSnap.sh[inst]
                    inst.CanQuery = treeSnap.qry[inst]
                end
            end
            GH.clearedTreeParts[inst] = nil
            if tickYield and tickYield() then return end
        end
        for inst, tr in pairs(treeSnap.dec) do
            if inst.Parent and not isHeldByHideMode(inst, "tree") then inst.Transparency = tr end
            if tickYield and tickYield() then return end
        end
        for inst in pairs(treeSnap.en) do
            if inst.Parent and not isHeldByHideMode(inst, "tree") then inst.Enabled = true end
            if tickYield and tickYield() then return end
        end
        table.clear(treeSnap.tr); table.clear(treeSnap.col); table.clear(treeSnap.sh)
        table.clear(treeSnap.qry); table.clear(treeSnap.dec); table.clear(treeSnap.en)
        table.clear(GH.clearedTreeParts)
    end

    extState.fn.setClearTrees = function(val)
        extState.clearTrees = val
        treeGen += 1
        local myGen = treeGen
        for _, c in ipairs(treeConns) do pcall(function() c:Disconnect() end) end
        table.clear(treeConns)

        if val then
            if finishTreeRestore then finishTreeRestore(); finishTreeRestore = nil end
            local function bindTreeMap(m)
                if not (m and extState.clearTrees and treeGen == myGen) then return end
                table.insert(treeConns, m.DescendantAdded:Connect(function(d)
                    if extState.clearTrees and treeGen == myGen and isTreeOrBushInst(d, m) then
                        applyClearTreePart(d)
                    end
                end))
            end
            local mapNow = workspace:FindFirstChild("Map")
            if mapNow then
                bindTreeMap(mapNow)
            else
                task.spawn(function()
                    local m = waitForPerfMap(function() return treeGen ~= myGen or not extState.clearTrees end)
                    bindTreeMap(m)
                end)
            end
            runSlicedDFS(function(m)
                return collectTreeRoots(m)
            end, false, function(inst, inTree)
                local nm = inst.Name
                if PROTECTED_MAP_NAMES[nm] then return false, false end
                local nowInTree = inTree or (TREE_CONTAINER_NAMES[nm] == true)
                    or (nm:match("^Theme_Tree") ~= nil) or (nm:match("^Tree%d+$") ~= nil)
                if nowInTree then
                    applyClearTreePart(inst)
                end
                return true, nowInTree
            end, function()
                return treeGen ~= myGen or not extState.clearTrees
            end)
        elseif next(treeSnap.tr) ~= nil or next(treeSnap.dec) ~= nil or next(treeSnap.en) ~= nil then
            finishTreeRestore = function()
                finishTreeRestore = nil
                restoreTrees(nil)
            end
            if isTornDown then
                finishTreeRestore()
            else
                spawnPerfWorker(function()
                    task.wait()
                    if treeGen ~= myGen or isTornDown then return end
                    restoreTrees(myGen)
                    if treeGen == myGen then finishTreeRestore = nil end
                end)
            end
        end
        updatePerfStatus()
    end

    -- === 6. EYE-FRIENDLY DARK MODE & UNIFIED LIGHTING STACK ===
    local eyeConns = {}
    local eyeCC = nil

    local function ensureEyeCC()
        if not (eyeCC and eyeCC.Parent) then
            eyeCC = Lighting:FindFirstChild("SPTS_EyeCareDark")
            if not eyeCC then
                eyeCC = Instance.new("ColorCorrectionEffect")
                eyeCC.Name = "SPTS_EyeCareDark"
                eyeCC.Parent = Lighting
            end
        end
        eyeCC.Brightness = -0.14
        eyeCC.Contrast = -0.08
        eyeCC.Saturation = -0.18
        eyeCC.TintColor = Color3.fromRGB(246, 232, 212)
        eyeCC.Enabled = true
    end

    local function destroyEyeCC()
        if eyeCC then
            pcall(function() eyeCC:Destroy() end)
            eyeCC = nil
        end
        local stray = Lighting:FindFirstChild("SPTS_EyeCareDark")
        if stray then pcall(function() stray:Destroy() end) end
    end

    local function applyEyeCareProps()
        Lighting.ClockTime = 0
        Lighting.Brightness = 0.6
        Lighting.GlobalShadows = false
        Lighting.ExposureCompensation = -0.35
        Lighting.Ambient = Color3.fromRGB(58, 60, 70)
        Lighting.OutdoorAmbient = Color3.fromRGB(68, 70, 82)
        Lighting.ColorShift_Top = Color3.fromRGB(36, 38, 48)
        Lighting.ColorShift_Bottom = Color3.fromRGB(14, 14, 20)
        for _, ch in ipairs(Lighting:GetChildren()) do
            if (ch:IsA("BloomEffect") or ch:IsA("SunRaysEffect")) and ch.Enabled then
                ch.Enabled = false
            end
        end
    end

    cfgApi.reapplyLighting = function()
        local anyActive = fullbright or extState.eyeDarkMode or noFogBlur or extState.lowRender
        cfgApi.lightingIgnoring = true
        local snap = cfgApi.baseLightingSnap
        if snap then
            for k, v in pairs(snap.props) do
                pcall(function() Lighting[k] = v end)
            end
            if not extState.lowRender and snap.sky and snap.sky.Parent ~= Lighting then
                pcall(function() snap.sky.Parent = Lighting end)
            end
            for ch, props in pairs(snap.atmo) do
                if ch.Parent then
                    for k, v in pairs(props) do pcall(function() ch[k] = v end) end
                end
            end
            for ch, en in pairs(snap.fx) do
                if ch.Parent then pcall(function() ch.Enabled = en end) end
            end
        end

        if not anyActive then
            destroyEyeCC()
            cfgApi.baseLightingSnap = nil
            cfgApi.lightingIgnoring = false
            return
        end

        if fullbright then
            destroyEyeCC()
            if cfgApi.applyFullbrightProps then cfgApi.applyFullbrightProps() end
        elseif extState.eyeDarkMode then
            ensureEyeCC()
            applyEyeCareProps()
        else
            destroyEyeCC()
        end

        if noFogBlur then
            if cfgApi.applyClearAtmosphere then cfgApi.applyClearAtmosphere() end
        end
        if extState.lowRender then
            if snap and snap.sky and snap.sky.Parent then
                pcall(function() snap.sky.Parent = nil end)
            end
            applyLowLighting()
        end
        cfgApi.lightingIgnoring = false
    end

    extState.fn.setEyeDarkMode = function(val)
        for _, c in ipairs(eyeConns) do pcall(function() c:Disconnect() end) end
        table.clear(eyeConns)

        if val then
            if fullbright then
                if cfgApi.toggles.fullbright then
                    cfgApi.toggles.fullbright.setAndApply(false)
                else
                    setFullbright(false)
                end
            end
            if cfgApi.captureBaseLighting then cfgApi.captureBaseLighting() end
            extState.eyeDarkMode = true
            table.insert(eyeConns, Lighting.Changed:Connect(function(prop)
                if extState.eyeDarkMode and not cfgApi.lightingIgnoring then
                    if prop == "ClockTime" or prop == "Brightness" or prop == "GlobalShadows"
                        or prop == "ExposureCompensation" or prop == "Ambient" or prop == "OutdoorAmbient"
                        or prop == "ColorShift_Top" or prop == "ColorShift_Bottom" then
                        cfgApi.reapplyLighting()
                    end
                end
            end))
            for _, ch in ipairs(Lighting:GetChildren()) do
                if ch:IsA("BloomEffect") or ch:IsA("SunRaysEffect") then
                    table.insert(eyeConns, ch:GetPropertyChangedSignal("Enabled"):Connect(function()
                        if extState.eyeDarkMode and not cfgApi.lightingIgnoring and ch.Enabled then
                            cfgApi.reapplyLighting()
                        end
                    end))
                end
            end
        else
            extState.eyeDarkMode = false
        end
        cfgApi.reapplyLighting()
    end

    local KEEP_TOWN_CONTAINERS = {
        BT_SecretTrainingArea_2 = true,
        CityPortStairs = true,
        Cloth_Shop = true,
        JailSpawns = true,
        UnderBridgePart = true,
    }
    local HIDE_EXPANSION_MODELS = {
        "Gym_Building",
        "Abandon_Building",
        "WaterTank",
        "GymText",
        "BlockPart",
    }

    local function applyHideVisualInst(d, snap)
        recordBaseHideProps(d)
        if d:IsA("BasePart") then
            local origTr = perfBaseSnap.tr[d]
            if origTr ~= nil and origTr < 1 then snap.tr[d] = origTr; d.Transparency = 1 end
            if perfBaseSnap.sh[d] then snap.sh[d] = true; d.CastShadow = false end
            if perfBaseSnap.col[d] then
                snap.col[d] = true
                d.CanCollide = false
                GH.hiddenClutterParts[d] = true
            end
        elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
            if d.Enabled then snap.en[d] = true; d.Enabled = false end
        elseif (d:IsA("Decal") or d:IsA("Texture")) then
            local origDec = perfBaseSnap.dec[d]
            if origDec ~= nil and origDec < 1 then
                snap.tr[d] = origDec
                d.Transparency = 1
            end
        end
    end

    local function restorePerfHideSnap(snap, genCheckFn, ownerMode, shouldHandoverFn, handoverSnapFn)
        if not snap then return end
        local tickYield = genCheckFn and createPerfSlicer(genCheckFn) or nil
        local other = handoverSnapFn and handoverSnapFn() or nil
        local map = workspace:FindFirstChild("Map")
        local function keepHeld(inst)
            if isHeldByHideMode(inst, ownerMode) then return true end
            if extState.clearTrees and map and isTreeOrBushInst(inst, map) then return true end
            return false
        end
        for inst, tr in pairs(snap.tr) do
            if inst.Parent then
                if other and shouldHandoverFn and shouldHandoverFn(inst) then
                    other.tr[inst] = tr
                elseif not keepHeld(inst) then
                    inst.Transparency = tr
                end
            end
            if tickYield and tickYield() then return end
        end
        for inst in pairs(snap.sh) do
            if inst.Parent then
                if other and shouldHandoverFn and shouldHandoverFn(inst) then
                    other.sh[inst] = true
                elseif not keepHeld(inst) then
                    inst.CastShadow = true
                end
            end
            if tickYield and tickYield() then return end
        end
        for inst in pairs(snap.col) do
            if inst.Parent then
                if other and shouldHandoverFn and shouldHandoverFn(inst) then
                    other.col[inst] = true
                elseif keepHeld(inst) then
                    GH.hiddenClutterParts[inst] = nil
                else
                    inst.CanCollide = true
                    if GH.hiddenClutterParts then GH.hiddenClutterParts[inst] = nil end
                end
            elseif GH.hiddenClutterParts then
                GH.hiddenClutterParts[inst] = nil
            end
            if tickYield and tickYield() then return end
        end
        for inst in pairs(snap.en) do
            if inst.Parent then
                if other and shouldHandoverFn and shouldHandoverFn(inst) then
                    other.en[inst] = true
                elseif not keepHeld(inst) then
                    inst.Enabled = true
                end
            end
            if tickYield and tickYield() then return end
        end
    end

    local function isClutterInst(d)
        local cur = d
        while cur do
            if cur.Name == "BridgeLanterns" or cur.Name == "RoofUnits" or cur.Name:match("Street%s*Light") then
                return true
            end
            if cur.Name == "Map" or cur == workspace then break end
            cur = cur.Parent
        end
        return false
    end

    local function collectClutterRoots(map)
        local mprops = map:FindFirstChild("Modern_Props")
        local deco = map:FindFirstChild("Decorations")
        local town = (deco and deco:FindFirstChild("Town")) or map:FindFirstChild("Town")
        local targets = {}
        if mprops then
            local bl = mprops:FindFirstChild("BridgeLanterns"); if bl then table.insert(targets, bl) end
            local ru = mprops:FindFirstChild("RoofUnits"); if ru then table.insert(targets, ru) end
        end
        if town then
            for _, ch in ipairs(town:GetChildren()) do
                if ch.Name:match("Street%s*Light") then
                    table.insert(targets, ch)
                end
            end
        end
        return targets
    end

    -- Collects solid support floors under QuestNPCs, Portals, Spawns, and Training zones (including 100B Acid / 10T Lava pads) so stripping buildings never drops characters.
    local function collectSupportedFloorSet(map)
        local keepFloors = {}
        local ignoreRoots = {}
        for _, fname in ipairs({ "QuestNPC", "Portals", "Respawns", "MonsterSpawns", "SpawnLocation", "TrainingArea", "Training_Collisions" }) do
            local r = map:FindFirstChild(fname)
            if r then table.insert(ignoreRoots, r) end
        end
        local exp = map:FindFirstChild("Decorations") and map.Decorations:FindFirstChild("Expansion_Decoration")
        local bp = exp and exp:FindFirstChild("BlockPart")
        if bp then table.insert(ignoreRoots, bp) end

        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = ignoreRoots
        rp.RespectCanCollide = true

        local function markSupportBelow(origin, depth)
            local hit = workspace:Raycast(origin, Vector3.new(0, -(depth or 45), 0), rp)
            if hit and hit.Instance and hit.Instance ~= workspace.Terrain then
                keepFloors[hit.Instance] = true
            end
        end

        for _, fname in ipairs({ "QuestNPC", "Portals", "Respawns", "MonsterSpawns" }) do
            local f = map:FindFirstChild(fname)
            if f then
                for _, ch in ipairs(f:GetChildren()) do
                    local p = ch:IsA("BasePart") and ch
                        or (ch:IsA("Model") and (ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart or ch:FindFirstChildWhichIsA("BasePart")))
                    if p then
                        markSupportBelow(p.Position, 35)
                    end
                end
            end
        end

        for _, fname in ipairs({ "TrainingArea", "Training_Collisions" }) do
            local f = map:FindFirstChild(fname)
            if f then
                for _, d in ipairs(f:GetDescendants()) do
                    if d:IsA("BasePart") and not d:FindFirstAncestor("Tree") and not d.Name:find("Atmosphere") and not d.Name:find("_Wall") then
                        local baseY = d.Position.Y + 1
                        markSupportBelow(Vector3.new(d.Position.X, baseY, d.Position.Z), 50)
                        local ox, oz = d.Size.X * 0.42, d.Size.Z * 0.42
                        if ox >= 3 or oz >= 3 then
                            markSupportBelow(Vector3.new(d.Position.X + ox, baseY, d.Position.Z + oz), 50)
                            markSupportBelow(Vector3.new(d.Position.X - ox, baseY, d.Position.Z - oz), 50)
                            markSupportBelow(Vector3.new(d.Position.X + ox, baseY, d.Position.Z - oz), 50)
                            markSupportBelow(Vector3.new(d.Position.X - ox, baseY, d.Position.Z + oz), 50)
                        end
                    end
                end
            end
        end
        return keepFloors
    end

    local function collectBuildingRoots(map)
        local targets = {}
        local deco = map:FindFirstChild("Decorations")
        local exp = deco and deco:FindFirstChild("Expansion_Decoration")
        -- Queue invisible BlockPart hulls, Ceiling (including decorative Bridge towers/cables), and Props before Town so no invisible solid shells linger while Town strips.
        if exp then
            local bp = exp:FindFirstChild("BlockPart")
            if bp then table.insert(targets, bp) end
        end
        local wlMisc = map:FindFirstChild("WhiteLists") and map.WhiteLists:FindFirstChild("Misc")
        local wlCeil = wlMisc and wlMisc:FindFirstChild("Ceiling")
        if wlCeil then
            for _, ch in ipairs(wlCeil:GetChildren()) do
                table.insert(targets, ch)
            end
        end
        local mprops = map:FindFirstChild("Modern_Props")
        if mprops then
            for _, ch in ipairs(mprops:GetChildren()) do
                table.insert(targets, ch)
            end
        end
        if exp then
            for _, mName in ipairs(HIDE_EXPANSION_MODELS) do
                if mName ~= "BlockPart" then
                    local m = exp:FindFirstChild(mName)
                    if m then table.insert(targets, m) end
                end
            end
            local isl = exp:FindFirstChild("Island")
            if isl then
                for _, zone in ipairs(isl:GetChildren()) do
                    for _, ch in ipairs(zone:GetChildren()) do
                        if ch.Name == "Environment" then
                            for _, envSub in ipairs(ch:GetChildren()) do
                                if envSub.Name ~= "Landform" and envSub.Name ~= "Trees" then
                                    table.insert(targets, envSub)
                                end
                            end
                        elseif ch.Name ~= "Landform" and ch.Name ~= "Trees" then
                            table.insert(targets, ch)
                        end
                    end
                end
            end
        end
        local town = deco and deco:FindFirstChild("Town")
        if town then
            for _, ch in ipairs(town:GetChildren()) do
                if not KEEP_TOWN_CONTAINERS[ch.Name] then
                    table.insert(targets, ch)
                end
            end
        end
        return targets
    end

    -- Hide clutter / buildings in-place without unparenting from workspace.Map (avoids Roblox Town cluster rebuild lag spikes!)
    extState.fn.setHideClutter = function(val)
        extState.hideClutter = val
        clutterGen += 1
        local myGen = clutterGen
        for _, c in ipairs(clutterConns) do pcall(function() c:Disconnect() end) end
        table.clear(clutterConns)
        if val then
            if finishClutterRestore then finishClutterRestore(); finishClutterRestore = nil end
            local snap = { tr = {}, sh = {}, col = {}, en = {} }
            clutterSnap = snap
            local function bindClutterMap(m)
                if not (m and extState.hideClutter and clutterGen == myGen and clutterSnap == snap) then return end
                table.insert(clutterConns, m.DescendantAdded:Connect(function(d)
                    if extState.hideClutter and clutterGen == myGen and clutterSnap == snap and isClutterInst(d) then
                        applyHideVisualInst(d, snap)
                    end
                end))
            end
            local mapNow = workspace:FindFirstChild("Map")
            if mapNow then
                bindClutterMap(mapNow)
            else
                task.spawn(function()
                    local m = waitForPerfMap(function() return clutterGen ~= myGen or not extState.hideClutter end)
                    bindClutterMap(m)
                end)
            end
            runSlicedDFS(function(m)
                return collectClutterRoots(m)
            end, false, function(d)
                applyHideVisualInst(d, snap)
                return true
            end, function()
                return clutterGen ~= myGen or not extState.hideClutter
            end)
        elseif clutterSnap then
            local snap = clutterSnap
            clutterSnap = nil
            finishClutterRestore = function()
                finishClutterRestore = nil
                restorePerfHideSnap(snap, nil, "clut", nil, function() return extState.hideBuildings and buildingsSnap or nil end)
            end
            if isTornDown then
                finishClutterRestore()
            else
                spawnPerfWorker(function()
                    task.wait()
                    if clutterGen ~= myGen or isTornDown then return end
                    restorePerfHideSnap(snap, function() return clutterGen ~= myGen end, "clut", nil, function() return extState.hideBuildings and buildingsSnap or nil end)
                    if clutterGen == myGen then finishClutterRestore = nil end
                end)
            end
        end
        updatePerfStatus()
    end

    extState.fn.setHideBuildings = function(val)
        extState.hideBuildings = val
        buildingsGen += 1
        local myGen = buildingsGen
        for _, c in ipairs(buildingsConns) do pcall(function() c:Disconnect() end) end
        table.clear(buildingsConns)
        if val then
            if finishBuildingsRestore then finishBuildingsRestore(); finishBuildingsRestore = nil end
            local snap = { tr = {}, sh = {}, col = {}, en = {} }
            buildingsSnap = snap
            local keepFloors = nil
            local function ensureKeepFloors(m)
                if not keepFloors then keepFloors = collectSupportedFloorSet(m) end
                return keepFloors
            end
            local function shouldKeepBldPart(d)
                return (d.Name == "Sand Pile(Dirt)" and d:IsA("BasePart"))
                    or (d:IsA("BasePart") and d.CanCollide and d.Position.Y <= 249.5 and d.Size.Y <= 2.5 and d.Size.X >= 10 and d.Size.Z >= 10)
            end
            local function isInsideBuildingArea(d, m)
                local cur = d
                while cur and cur ~= m do
                    if KEEP_TOWN_CONTAINERS[cur.Name] or (keepFloors and keepFloors[cur]) then return false end
                    if cur.Name == "Modern_Props" or cur.Name == "Town" or cur.Name == "BlockPart" or cur.Name == "Ceiling" then
                        return true
                    end
                    cur = cur.Parent
                end
                return false
            end
            local function bindBldMap(m)
                if not (m and extState.hideBuildings and buildingsGen == myGen and buildingsSnap == snap) then return end
                table.insert(buildingsConns, m.DescendantAdded:Connect(function(d)
                    if extState.hideBuildings and buildingsGen == myGen and buildingsSnap == snap
                        and not KEEP_TOWN_CONTAINERS[d.Name] and not shouldKeepBldPart(d) and isInsideBuildingArea(d, m) then
                        applyHideVisualInst(d, snap)
                    end
                end))
            end
            local mapNow = workspace:FindFirstChild("Map")
            if mapNow then
                bindBldMap(mapNow)
            else
                task.spawn(function()
                    local m = waitForPerfMap(function() return buildingsGen ~= myGen or not extState.hideBuildings end)
                    bindBldMap(m)
                end)
            end
            runSlicedDFS(function(m)
                ensureKeepFloors(m)
                return collectBuildingRoots(m)
            end, false, function(d)
                if KEEP_TOWN_CONTAINERS[d.Name] or (keepFloors and keepFloors[d]) then
                    return false
                end
                if shouldKeepBldPart(d) then
                    return true
                end
                applyHideVisualInst(d, snap)
                return true
            end, function()
                return buildingsGen ~= myGen or not extState.hideBuildings
            end)
        elseif buildingsSnap then
            local snap = buildingsSnap
            buildingsSnap = nil
            finishBuildingsRestore = function()
                finishBuildingsRestore = nil
                restorePerfHideSnap(snap, nil, "bld", isClutterInst, function() return extState.hideClutter and clutterSnap or nil end)
            end
            if isTornDown then
                finishBuildingsRestore()
            else
                spawnPerfWorker(function()
                    task.wait()
                    if buildingsGen ~= myGen or isTornDown then return end
                    restorePerfHideSnap(snap, function() return buildingsGen ~= myGen end, "bld", isClutterInst, function() return extState.hideClutter and clutterSnap or nil end)
                    if buildingsGen == myGen then finishBuildingsRestore = nil end
                end)
            end
        end
        updatePerfStatus()
    end

    extState.fn.setCpuSaver = function(val)
        local on = (val == true)
        extState.cpuSaverEnabled = on
        pcall(function()
            perfRunService:Set3dRenderingEnabled(not on)
        end)

        -- Black backdrop instead of Roblox's white empty viewport (one static 2D frame, ~0 cost).
        local bo = extState.cpuBlackout
        if on then
            if not (bo and bo.Parent) then
                bo = Instance.new("ScreenGui")
                bo.Name = "SPTS_CpuSaverBlackout"
                bo.ResetOnSpawn = false
                bo.IgnoreGuiInset = true
                bo.DisplayOrder = 999
                local f = Instance.new("Frame")
                f.Size = UDim2.fromScale(1, 1)
                f.BackgroundColor3 = Color3.new(0, 0, 0)
                f.BorderSizePixel = 0
                f.Parent = bo
                bo.Parent = ScreenGui.Parent
                extState.cpuBlackout = bo
            end
            bo.Enabled = true
        elseif bo then
            bo.Enabled = false
        end

        -- 100% black: cover the game's HUD instead of disabling it (IntroGui.Enabled drives Auto Respawn
        -- & the death-stall failsafe, so game GUIs are never touched). Blackout sits at DisplayOrder 999,
        -- the hub at 1000 while on (RightShift hides the hub too). Roblox core UI (chat, player list,
        -- backpack) draws above all ScreenGuis, so it is switched off and restored to its previous state.
        local hud = extState.cpuHud
        if not hud then
            hud = { core = nil, hubOrder = nil }
            extState.cpuHud = hud
        end
        local StarterGuiSvc = game:GetService("StarterGui")
        if on then
            if hud.hubOrder == nil then hud.hubOrder = ScreenGui.DisplayOrder end
            ScreenGui.DisplayOrder = 1000
            if bo then bo.DisplayOrder = 999 end
            if hud.core == nil then
                hud.core = {}
                for _, ct in ipairs(Enum.CoreGuiType:GetEnumItems()) do
                    if ct ~= Enum.CoreGuiType.All then
                        local okC, en = pcall(function() return StarterGuiSvc:GetCoreGuiEnabled(ct) end)
                        if okC then hud.core[ct] = en end
                    end
                end
            end
            pcall(function() StarterGuiSvc:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
        else
            if hud.hubOrder ~= nil then
                ScreenGui.DisplayOrder = hud.hubOrder
                hud.hubOrder = nil
            end
            if hud.core then
                for ct, en in pairs(hud.core) do
                    pcall(function() StarterGuiSvc:SetCoreGuiEnabled(ct, en) end)
                end
                hud.core = nil
            end
        end

        -- FPS cap while 3D is off: the 2D UI otherwise still redraws at full frame rate.
        -- 30 FPS keeps every loop wait (>= 0.05s) accurate to within one frame.
        local capFn = setfpscap or (getgenv and getgenv().setfpscap)
        if type(capFn) == "function" then
            if on then
                if extState.cpuFpsPrev == nil then
                    local getCap = getfpscap or (getgenv and getgenv().getfpscap)
                    local okG, prev = false, nil
                    if type(getCap) == "function" then okG, prev = pcall(getCap) end
                    local prevN = okG and tonumber(prev) or nil
                    extState.cpuFpsPrev = (prevN and prevN > 0) and prevN or 60
                end
                pcall(capFn, 30)
            elseif extState.cpuFpsPrev ~= nil then
                pcall(capFn, extState.cpuFpsPrev)
                extState.cpuFpsPrev = nil
            end
        end
        updatePerfStatus()
    end
    end

    -- === 7. DISCORD WEBHOOK TRACKER, ALERTS & OPTIONAL BOT REMOTE CONTROLLER ===
    local function initDiscordMod()
        local HttpService, reqFn, hasFS, CFG_DIR, ensureCfgDir =
            ctx.HttpService, ctx.reqFn, ctx.hasFS, ctx.CFG_DIR, ctx.ensureCfgDir
        local DISCORD_PATH = CFG_DIR .. "/_discord.json"
        local SESSION_PATH = CFG_DIR .. "/_discord_session.json"
        local botRT = {
            sessionStartTs = tick(),
            sessionEpoch = os.time(),
            hops = 0,
            rateLimitUntil = 0,
            lastAlertTs = 0,
            lastReportTs = 0,
            lastSentEpoch = 0,
            lastReportSnap = nil,
            restoredSession = nil,
            lastCmdMsgId = nil,
            fastPollUntil = 0,
            firstReportDone = false,
            lastHttpOk = nil,
            menuSilent = false,
        }

        local function fmtDuration(sec)
            local s = math.max(0, math.floor(tonumber(sec) or 0))
            if s < 60 then return tostring(s) .. "s" end
            if s < 3600 then return string.format("%dm", math.floor(s / 60)) end
            local h = math.floor(s / 3600)
            local m = math.floor((s % 3600) / 60)
            if h < 24 then return m > 0 and string.format("%dh %dm", h, m) or string.format("%dh", h) end
            return string.format("%dd %dh", math.floor(h / 24), h % 24)
        end

        local function setDiscStatus(msg, col)
            local lbl = cfgApi.btns.DiscStatusLbl
            if lbl then
                lbl.TextColor3 = col or THEME.TextSecondary
                lbl.Text = msg
            end
        end

        local function snapTelemetry(lt)
            if type(lt) ~= "table" or lt.bt == nil or not GH.statsReady then return nil end
            return {
                ts = os.time(),
                bt = lt.bt or 0, fs = lt.fs or 0, ps = lt.ps or 0,
                ms = lt.ms or 0, jf = lt.jf or 0,
                tok = lt.tok or 0, tokEarned = lt.tokEarned or 0,
                shards = lt.shards or 0, shdCum = lt.shdCum or 0,
            }
        end

        local function saveSessionState()
            if not hasFS or not GH.sessStart then return end
            ensureCfgDir()
            local lt = extState.liveTelemetry or {}
            local d = extState.discord
            local curGoalStat = (statOptions[selectedStatIdx] and statOptions[selectedStatIdx].key) or lt.goalStat
            local curGoalText = cfgApi.btns.GoalBox and cfgApi.btns.GoalBox.Text or nil
            local keepGoal = (extState.stopOnGoal == true) or (extState.goalUserSet == true)
            pcall(writefile, SESSION_PATH, HttpService:JSONEncode({
                userId = LocalPlayer.UserId,
                startedAtEpoch = botRT.sessionEpoch,
                lastSeenEpoch = os.time(),
                lastJobId = game.JobId,
                hops = botRT.hops,
                baseline = GH.sessStart,
                shdCum = lt.shdCum or shardCumGain or 0,
                lastShards = lt.shards or 0,
                lastReport = botRT.lastReportSnap,
                liveMsgId = d.liveEdit and d.liveMsgId or nil,
                liveViaBot = d.liveEdit and (d.liveViaBot == true) or false,
                goalUserSet = extState.goalUserSet == true,
                stopOnGoal = extState.stopOnGoal == true,
                goalStat = keepGoal and curGoalStat or nil,
                goalText = keepGoal and curGoalText or nil,
            }))
        end
        extState.fn.saveDiscordSession = saveSessionState

        local function loadSessionState()
            if not (hasFS and isfile(SESSION_PATH)) then return end
            local okR, raw = pcall(readfile, SESSION_PATH)
            if not okR or type(raw) ~= "string" then return end
            local okD, dec = pcall(HttpService.JSONDecode, HttpService, raw)
            if not okD or type(dec) ~= "table" then return end
            if dec.userId ~= LocalPlayer.UserId or type(dec.lastSeenEpoch) ~= "number" then return end
            if (os.time() - dec.lastSeenEpoch) > 900 then return end
            if type(dec.startedAtEpoch) == "number" then botRT.sessionEpoch = dec.startedAtEpoch end
            botRT.hops = (tonumber(dec.hops) or 0) + ((dec.lastJobId and dec.lastJobId ~= game.JobId) and 1 or 0)
            if type(dec.lastReport) == "table" then botRT.lastReportSnap = dec.lastReport end
            if type(dec.baseline) == "table" then
                botRT.restoredSession = {
                    baseline = dec.baseline,
                    shdCum = tonumber(dec.shdCum) or 0,
                    lastShards = tonumber(dec.lastShards) or 0,
                }
            end
            if extState.discord.liveEdit and type(dec.liveMsgId) == "string" and dec.liveMsgId ~= "" then
                extState.discord.liveMsgId = dec.liveMsgId
                extState.discord.liveViaBot = (dec.liveViaBot == true)
            end
            if (dec.stopOnGoal == true or dec.goalUserSet == true) and type(dec.goalStat) == "string" and type(dec.goalText) == "string" then
                extState._restoredGoal = { stat = dec.goalStat, text = dec.goalText, stop = (dec.stopOnGoal == true) }
            end
        end

        extState.fn.applyRestoredSessionGoal = function()
            local rg = extState._restoredGoal
            extState._restoredGoal = nil
            if rg and extState.fn.setGoal then
                extState.fn.setGoal(rg.stat, rg.text, rg.stop == true)
            end
        end

        extState.fn.consumeRestoredSession = function(curShards)
            local r = botRT.restoredSession
            if not r then return nil end
            botRT.restoredSession = nil
            local hopGain = math.max(0, (curShards or 0) - (r.lastShards or 0))
            r.shdCum = (r.shdCum or 0) + hopGain
            return r
        end

        extState.fn.resetDiscordSession = function()
            local lt = extState.liveTelemetry or {}
            botRT.sessionEpoch = os.time()
            botRT.hops = 0
            botRT.lastReportSnap = snapTelemetry(lt)
            shardCumGain = 0
            if lt.bt ~= nil then
                GH.sessStart = {
                    bt = lt.bt or 0, fs = lt.fs or 0, ps = lt.ps or 0,
                    ms = lt.ms or 0, jf = lt.jf or 0,
                    tok = lt.tok or 0, tokEarned = lt.tokEarned or 0, shards = lt.shards or 0,
                }
            else
                GH.sessStart = nil
                if hasFS and isfile(SESSION_PATH) and type(delfile) == "function" then
                    pcall(delfile, SESSION_PATH)
                end
            end
            saveSessionState()
            setDiscStatus("Discord: Session uptime, hops & deltas reset.", THEME.AccentBright)
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
        end

        local function saveDiscordConfig()
            if not hasFS then return end
            ensureCfgDir()
            local d = extState.discord
            pcall(writefile, DISCORD_PATH, HttpService:JSONEncode({
                webhookUrl = d.webhookUrl,
                botToken = d.botToken,
                channelId = d.channelId,
                allowedUserId = d.allowedUserId,
                reportEnabled = d.reportEnabled,
                remoteEnabled = d.remoteEnabled,
                alertsEnabled = d.alertsEnabled,
                liveEdit = d.liveEdit,
                intervalIdx = d.intervalIdx,
                compactMode = d.compactMode,
                hideIdleStats = d.hideIdleStats,
                showIntervalGains = d.showIntervalGains,
                goalAlerts = d.goalAlerts,
                showPreview = d.showPreview,
            }))
        end
        extState.fn.saveDiscordConfig = saveDiscordConfig

        local function loadDiscordConfig()
            if not (hasFS and isfile(DISCORD_PATH)) then
                loadSessionState()
                if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
                return
            end
            local okR, raw = pcall(readfile, DISCORD_PATH)
            if not okR or type(raw) ~= "string" then
                loadSessionState()
                if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
                return
            end
            local okD, dec = pcall(HttpService.JSONDecode, HttpService, raw)
            if not okD or type(dec) ~= "table" then
                loadSessionState()
                if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
                return
            end
            local d = extState.discord
            if type(dec.webhookUrl) == "string" then d.webhookUrl = dec.webhookUrl end
            if type(dec.botToken) == "string" then d.botToken = dec.botToken end
            if type(dec.channelId) == "string" then d.channelId = dec.channelId end
            if type(dec.allowedUserId) == "string" then d.allowedUserId = dec.allowedUserId end
            if type(dec.reportEnabled) == "boolean" then d.reportEnabled = dec.reportEnabled end
            if type(dec.remoteEnabled) == "boolean" then d.remoteEnabled = dec.remoteEnabled end
            if type(dec.alertsEnabled) == "boolean" then d.alertsEnabled = dec.alertsEnabled end
            if type(dec.liveEdit) == "boolean" then d.liveEdit = dec.liveEdit end
            if type(dec.compactMode) == "boolean" then d.compactMode = dec.compactMode end
            if type(dec.hideIdleStats) == "boolean" then d.hideIdleStats = dec.hideIdleStats end
            if type(dec.showIntervalGains) == "boolean" then d.showIntervalGains = dec.showIntervalGains end
            if type(dec.goalAlerts) == "boolean" then d.goalAlerts = dec.goalAlerts end
            if type(dec.showPreview) == "boolean" then d.showPreview = dec.showPreview end
            if type(dec.intervalIdx) == "number" and extState.discordIntervals[dec.intervalIdx] then
                d.intervalIdx = dec.intervalIdx
            end
            if cfgApi.btns.DiscWebhookBox then cfgApi.btns.DiscWebhookBox.Text = d.webhookUrl end
            if cfgApi.btns.DiscBotBox then cfgApi.btns.DiscBotBox.Text = d.botToken end
            if cfgApi.btns.DiscChanBox then cfgApi.btns.DiscChanBox.Text = d.channelId end
            if cfgApi.btns.DiscUserBox then cfgApi.btns.DiscUserBox.Text = d.allowedUserId end
            if cfgApi.btns.DiscIntBtn then cfgApi.btns.DiscIntBtn.Text = extState.discordIntervals[d.intervalIdx].label end
            if cfgApi.toggles.discReportEnabled then cfgApi.toggles.discReportEnabled.set(d.reportEnabled) end
            if cfgApi.toggles.discLiveEdit then cfgApi.toggles.discLiveEdit.set(d.liveEdit) end
            if cfgApi.toggles.discAlertsEnabled then cfgApi.toggles.discAlertsEnabled.set(d.alertsEnabled) end
            if cfgApi.toggles.discRemoteEnabled then cfgApi.toggles.discRemoteEnabled.set(d.remoteEnabled) end
            if cfgApi.toggles.discHideIdleStats then cfgApi.toggles.discHideIdleStats.set(d.hideIdleStats) end
            if cfgApi.toggles.discCompactMode then cfgApi.toggles.discCompactMode.set(d.compactMode) end
            if cfgApi.toggles.discShowIntervalGains then cfgApi.toggles.discShowIntervalGains.set(d.showIntervalGains) end
            if cfgApi.toggles.discGoalAlerts then cfgApi.toggles.discGoalAlerts.set(d.goalAlerts) end
            if cfgApi.toggles.discShowPreview then cfgApi.toggles.discShowPreview.set(d.showPreview) end
            if cfgApi.btns.DiscPreviewCard then cfgApi.btns.DiscPreviewCard.Visible = (d.showPreview ~= false) end
            loadSessionState()
            if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
        end

        local function normWebhookUrl(raw)
            local u = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
            u = u:gsub("^https://discordapp%.com/", "https://discord.com/")
            if u:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+") then
                return (u:gsub("%?.*$", ""))
            end
            return nil
        end

        local function discordHttp(method, url, extraHeaders, bodyTbl)
            if not reqFn then return false, 0, "No HTTP request() in executor" end
            if os.clock() < botRT.rateLimitUntil then
                return false, 429, "Rate-limited briefly"
            end
            local hdrs = { ["Content-Type"] = "application/json" }
            if extraHeaders then
                for k, v in pairs(extraHeaders) do hdrs[k] = v end
            end
            local bodyStr = nil
            if bodyTbl ~= nil then
                bodyStr = HttpService:JSONEncode(bodyTbl)
            elseif method == "PUT" then
                bodyStr = "" -- Discord reaction PUT expects an empty body with Content-Length: 0
            end
            local ok, res = pcall(reqFn, {
                Url = url,
                Method = method,
                Headers = hdrs,
                Body = bodyStr,
            })
            if not ok or type(res) ~= "table" then
                return false, 0, tostring(res)
            end
            local code = tonumber(res.StatusCode) or 0
            local dec = nil
            if type(res.Body) == "string" and #res.Body > 0 then
                local okJ, j = pcall(HttpService.JSONDecode, HttpService, res.Body)
                if okJ then dec = j end
            end
            if code == 429 then
                local ra = (type(dec) == "table" and tonumber(dec.retry_after)) or 4
                botRT.rateLimitUntil = os.clock() + ra + 0.5
            end
            return (code >= 200 and code < 300), code, dec or res.Body
        end

        local function sendDiscordPayload(payload, useLiveEdit, replyToMsgId, preferBot)
            local d = extState.discord
            local wh = normWebhookUrl(d.webhookUrl)
            local hasBot = (d.botToken ~= "" and d.channelId ~= "")

            local function finishSend(ok, msg, col)
                botRT.lastHttpOk = ok
                if ok then botRT.lastSentEpoch = os.time() end
                setDiscStatus(msg, col)
                if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
                return ok
            end

            local function sendViaBot()
                local baseUrl = string.format("https://discord.com/api/v10/channels/%s/messages", d.channelId)
                local authHdr = { ["Authorization"] = "Bot " .. d.botToken }
                if useLiveEdit and d.liveMsgId and d.liveViaBot then
                    local okP, codeP = discordHttp("PATCH", baseUrl .. "/" .. tostring(d.liveMsgId), authHdr, payload)
                    if okP then
                        finishSend(true, "Discord: Edited single card in place (200 OK)", THEME.SuccessText)
                        return true, codeP
                    elseif codeP == 404 then
                        d.liveMsgId = nil
                    else
                        finishSend(false, "Discord: Bot PATCH HTTP " .. tostring(codeP), THEME.WarningBorder)
                        return false, codeP
                    end
                end
                if replyToMsgId and not useLiveEdit then
                    payload.message_reference = { message_id = replyToMsgId, fail_if_not_exists = false }
                end
                local ok, code, dec = discordHttp("POST", baseUrl, authHdr, payload)
                if ok and useLiveEdit and type(dec) == "table" and type(dec.id) == "string" then
                    d.liveMsgId = dec.id
                    d.liveViaBot = true
                end
                finishSend(ok, ok and ("Discord: Bot report posted (" .. tostring(code) .. ")") or ("Discord: Bot HTTP " .. tostring(code)),
                    ok and THEME.SuccessText or THEME.DangerText)
                return ok, code
            end

            if preferBot and hasBot then
                return sendViaBot()
            elseif wh then
                if useLiveEdit and d.liveMsgId and not d.liveViaBot then
                    local okP, codeP = discordHttp("PATCH", wh .. "/messages/" .. tostring(d.liveMsgId), nil, payload)
                    if okP then
                        finishSend(true, "Discord: Edited single card in place (200 OK)", THEME.SuccessText)
                        return true, codeP
                    elseif codeP == 404 then
                        d.liveMsgId = nil
                    else
                        finishSend(false, "Discord: Webhook PATCH HTTP " .. tostring(codeP), THEME.WarningBorder)
                        return false, codeP
                    end
                end
                local postUrl = useLiveEdit and (wh .. "?wait=true") or wh
                local ok, code, dec = discordHttp("POST", postUrl, nil, payload)
                if ok then
                    if useLiveEdit and type(dec) == "table" and type(dec.id) == "string" then
                        d.liveMsgId = dec.id
                        d.liveViaBot = false
                    end
                    finishSend(true, "Discord: New report posted (" .. tostring(code) .. ")", THEME.SuccessText)
                    return true, code
                end
                finishSend(false, "Discord: Webhook HTTP " .. tostring(code), THEME.DangerText)
                return false, code
            elseif hasBot then
                return sendViaBot()
            end
            return false, 0
        end

        local function reactDiscordAck(msgId, emojiEnc)
            local d = extState.discord
            if not (msgId and d.botToken ~= "" and d.channelId ~= "") then return end
            task.spawn(function()
                local url = string.format("https://discord.com/api/v10/channels/%s/messages/%s/reactions/%s/@me",
                    d.channelId, tostring(msgId), emojiEnc or "%E2%9C%85")
                discordHttp("PUT", url, { ["Authorization"] = "Bot " .. d.botToken }, nil)
            end)
        end

        local function clampField(str, maxLen)
            local s = tostring(str or "")
            local limit = maxLen or 990
            if #s <= limit then return s end
            return string.sub(s, 1, limit - 4) .. "\n..."
        end

        -- Shared wording for the status report and the `!` menu
        local function etaWord(eta)
            local e = tostring(eta or "---")
            if e == "MAXED" then return "maxed" end
            local rest = e:match("^%-%-%-(.*)$")
            if rest then return "idle" .. rest end
            return e
        end

        local function pctBar(pct, w)
            w = w or 10
            local p = math.clamp(tonumber(pct) or 0, 0, 100)
            local n = math.floor((p / 100) * w + 0.5)
            return "`" .. string.rep("\u{25B0}", n) .. string.rep("\u{25B1}", w - n) .. "`"
        end

        local function zoneLine(key, z)
            if not z then return nil end
            if not z.lbl then return string.format("**%s**  maxed", key) end
            return string.format("**%s**  %s%s  \u{00B7}  **%s**", key, z.lbl, z.meta and ("  \u{00B7}  " .. z.meta) or "", etaWord(z.eta))
        end

        local function goalParts(lt)
            if not ((lt.goalActive or extState.stopOnGoal) and lt.goalPct and lt.goalTarget) then return nil end
            local eta = (lt.goalRem == 0) and "done" or etaWord(lt.goalEta)
            return string.format("Goal  \u{00B7}  %s \u{2192} %s%s", tostring(lt.goalStat or "?"), fmtNum(lt.goalTarget),
                    extState.stopOnGoal and "  \u{00B7}  auto-stop" or ""),
                string.format("%s  %.0f%%  \u{00B7}  `%s`  \u{00B7}  ETA **%s**", pctBar(lt.goalPct), lt.goalPct, fmtNum(lt.goalCur or 0), eta)
        end

        local function mqParts(lt)
            if not lt.mqNo then return nil end
            local mi = lt.mqInfo
            if mi and mi.done then return "Main Quest #" .. tostring(lt.mqNo), "Ready to turn in" end
            if not (mi and (mi.req or 0) > 0) then return nil end
            local pct = math.min(100, ((mi.cur or 0) / mi.req) * 100)
            return "Main Quest #" .. tostring(lt.mqNo),
                string.format("%s  `%s / %s`\n%s  %.0f%%  \u{00B7}  ETA **%s**",
                    tostring(mi.tag or "Task"), fmtNum(mi.cur or 0), fmtNum(mi.req), pctBar(pct), pct, etaWord(mi.eta))
        end

        local function buildReportModel(title, colorInt, noteLine)
            local lt = extState.liveTelemetry or {}
            local d = extState.discord
            local upSec = math.max(1, os.time() - (botRT.sessionEpoch or os.time()))
            local DOT = "  \u{00B7}  "

            local function fmtMult(m)
                if type(m) ~= "number" then return "--" end
                return (m < 1e5) and (tostring(math.floor(m)) .. "x") or (fmtNum(m) .. "x")
            end

            -- Dynamic context classification so the report adapts to what the player is actually doing
            local modeList, focusStats, primaryZoneStats = {}, {}, {}
            local primaryLabel = "Idle"
            if smartBTFarm then
                local az = GH.getActiveBTFarmZone(nil)
                local btz = extState.smartBTAuto and ("Auto: " .. (az.short or az.label)) or (smartBTZones[smartBTZoneIdx] and smartBTZones[smartBTZoneIdx].label or "BT")
                local hm = GH.getHealModeOpt().mode
                local healTag = (hm == "ps" and "BT+PS") or (hm == "fs" and "BT+FS") or (hm == "bt_safe" and "BT+SafeBT") or "BT+Mob"
                table.insert(modeList, healTag .. " (" .. btz .. ")")
                primaryLabel = healTag .. " Farm (" .. btz .. ")"
                focusStats.BT = true; primaryZoneStats.BT = true
                if hm == "ps" then
                    focusStats.PS = true; primaryZoneStats.PS = true
                elseif hm == "fs" then
                    focusStats.FS = true; primaryZoneStats.FS = true
                elseif hm == "mobs" then
                    focusStats.SHD = true
                end
            end
            if activeZoneStat then
                table.insert(modeList, "Zone " .. activeZoneStat)
                if primaryLabel == "Idle" then primaryLabel = "Zone " .. activeZoneStat end
                focusStats[activeZoneStat] = true; primaryZoneStats[activeZoneStat] = true
            end
            if autoMainQuest then
                table.insert(modeList, "MainQuest")
                if primaryLabel == "Idle" then primaryLabel = "Main Quest" end
                focusStats.BT = true; focusStats.FS = true; focusStats.PS = true
                focusStats.MS = true; focusStats.JF = true; focusStats.TOK = true
                primaryZoneStats.BT = true; primaryZoneStats.FS = true; primaryZoneStats.PS = true
            end
            if autoHitNPC or extState.combatCycleEnabled then
                table.insert(modeList, autoHitNPC and "AutoHit" or "Cycle")
                if primaryLabel == "Idle" then primaryLabel = "Combat / Shards" end
                focusStats.SHD = true; focusStats.FS = true; focusStats.TOK = true
            end
            if autoMS then focusStats.MS = true end
            if autoJF then focusStats.JF = true end
            if autoMed and not activeZoneStat then focusStats.PS = true; primaryZoneStats.PS = true end
            if (lt.goalActive or extState.stopOnGoal) and lt.goalStat then
                focusStats[lt.goalStat] = true
            end
            if extState.hopOn10TLowHP then
                table.insert(modeList, "10T Hop (" .. tostring(smartEscapePct) .. "%)")
                focusStats.BT = true; primaryZoneStats.BT = true
            end
            if extState.autoPopHopEnabled then
                table.insert(modeList, "AutoHop (>" .. tostring(extState.autoPopMax or 1) .. ")")
            end
            if extState.remotePaused then
                table.insert(modeList, "PAUSED")
                primaryLabel = "Paused"
            end
            if #modeList == 0 then table.insert(modeList, "Idle") end

            local statusBadge, statusWord, dynColor = "⚪", "Idle", 0x64748B
            if guardHolding then
                statusBadge, statusWord, dynColor = "🔴", "Guard holding", 0xEF4444
            elseif extState.remotePaused or extState.hop10THolding then
                statusBadge, statusWord, dynColor = "🟡", extState.remotePaused and "Paused" or "Holding (10T)", 0xF59E0B
            elseif activeZoneStat or smartBTFarm or autoMainQuest or autoHitNPC or extState.combatCycleEnabled then
                statusBadge, statusWord, dynColor = "🟢", "Running", 0x22C55E
            end
            local chosenColor = (colorInt and colorInt ~= 0x3B82F6) and colorInt or dynColor

            -- Header: state, uptime, hops, then secondary modes in small text (hop/defense modes live in the Server field)
            local headBits = { statusBadge .. " **" .. statusWord .. "**", "up " .. fmtDuration(upSec) }
            if botRT.hops and botRT.hops > 0 then
                table.insert(headBits, string.format("%d %s", botRT.hops, botRT.hops == 1 and "hop" or "hops"))
            end
            table.insert(headBits, string.format("<t:%d:R>", os.time()))
            local subBits = {}
            local skipFirst = (primaryLabel ~= "Idle" and primaryLabel ~= "Paused")
            for i, mName in ipairs(modeList) do
                if not (skipFirst and i == 1) and mName ~= "PAUSED" and mName ~= "Idle" and not mName:find("Hop") then
                    table.insert(subBits, mName)
                end
            end
            table.insert(subBits, "Profile: " .. tostring(extState.activeProfile))
            if noteLine then table.insert(subBits, noteLine) end
            local headerDesc = table.concat(headBits, DOT) .. "\n-# " .. table.concat(subBits, DOT)

            -- Stat tiles (3 per row): value, rate per hour, gain this session
            local statSpecs = {
                { key = "BT",  name = "BT",     val = lt.bt or 0,     sess = lt.btSess or 0,  rateHr = (lt.btRate or 0) * 3600 },
                { key = "FS",  name = "FS",     val = lt.fs or 0,     sess = lt.fsSess or 0,  rateHr = (lt.fsRate or 0) * 3600 },
                { key = "PS",  name = "PS",     val = lt.ps or 0,     sess = lt.psSess or 0,  rateHr = (lt.psRate or 0) * 3600 },
                { key = "MS",  name = "MS",     val = lt.ms or 0,     sess = lt.msSess or 0,  rateHr = (lt.msRate or 0) * 3600 },
                { key = "JF",  name = "JF",     val = lt.jf or 0,     sess = lt.jfSess or 0,  rateHr = (lt.jfRate or 0) * 3600 },
                { key = "TOK", name = "Tokens", val = lt.tok or 0,    sess = lt.tokSess or 0, rateHr = (lt.tokRate or 0) * 3600 },
                { key = "SHD", name = "Shards", val = lt.shards or 0, sess = lt.shdSess or 0, rateHr = lt.shdRateHr or 0 },
            }
            local statFields, compactStats, plainStats = {}, {}, {}
            local function addStat(st, withSub)
                local sub = {}
                if withSub and st.rateHr > 0 then table.insert(sub, "+" .. fmtRateVal(st.rateHr) .. "/h") end
                if withSub and st.sess > 0 then table.insert(sub, "+" .. fmtNum(st.sess) .. " session") end
                table.insert(statFields, { name = st.name, value = "**" .. fmtNum(st.val) .. "**" .. ((#sub > 0) and ("\n" .. table.concat(sub, "\n")) or ""), inline = true })
                table.insert(compactStats, string.format("**%s** `%s`%s", st.name, fmtNum(st.val), (#sub > 0) and (DOT .. table.concat(sub, DOT)) or ""))
                table.insert(plainStats, string.format("%-6s %s%s", st.name, fmtNum(st.val), (#sub > 0) and ("  " .. table.concat(sub, "  ")) or ""))
            end
            for _, st in ipairs(statSpecs) do
                if (d.hideIdleStats == false) or (st.sess > 0) or (st.rateHr > 0) or focusStats[st.key] then
                    addStat(st, true)
                end
            end
            if #statFields == 0 then
                for i = 1, 3 do addStat(statSpecs[i], false) end
            end
            while #statFields % 3 ~= 0 do
                table.insert(statFields, { name = "\u{200B}", value = "\u{200B}", inline = true })
            end

            -- Progress blocks: goal, main quest, next zones (always BT/FS/PS), token upgrades, server
            local blocks = {}
            local gName, gVal = goalParts(lt)
            if gName then table.insert(blocks, { gName, gVal }) end
            local mName, mVal = mqParts(lt)
            if mName then
                if lt.mqExtra then mVal = mVal .. "\nAlso: " .. lt.mqExtra end
                table.insert(blocks, { mName, mVal })
            end
            local zLines = {}
            for _, k in ipairs({ "BT", "FS", "PS" }) do
                local zl = zoneLine(k, lt.zones and lt.zones[k])
                if zl then table.insert(zLines, zl) end
            end
            if #zLines > 0 then table.insert(blocks, { "Next zones", table.concat(zLines, "\n") }) end

            local readyMults, cheapest = {}, nil
            for _, mSpec in ipairs({
                { k = "BT", p = lt.btPrice, nx = lt.btNextMult },
                { k = "FS", p = lt.fsPrice, nx = lt.fsNextMult },
                { k = "PS", p = lt.psPrice, nx = lt.psNextMult },
            }) do
                if type(mSpec.p) == "number" and mSpec.p > 0 then
                    if (lt.tok or 0) >= mSpec.p then
                        table.insert(readyMults, string.format("`%s %s` %s", mSpec.k, fmtMult(mSpec.nx or 0), fmtNum(mSpec.p)))
                    elseif (not cheapest or mSpec.p < cheapest.p)
                        and ((d.hideIdleStats == false) or next(primaryZoneStats) == nil or focusStats[mSpec.k]) then
                        cheapest = mSpec
                    end
                end
            end
            if #readyMults > 0 then
                table.insert(blocks, { "Token upgrades ready", table.concat(readyMults, DOT) })
            elseif cheapest then
                local tokPct = math.min(100, ((lt.tok or 0) / cheapest.p) * 100)
                local tokRem = math.max(0, cheapest.p - (lt.tok or 0))
                local tokEta = ((lt.tokRate or 0) > 0) and fmtTime(tokRem / lt.tokRate) or "idle"
                table.insert(blocks, { string.format("Next multiplier  \u{00B7}  %s %s", cheapest.k, fmtMult(cheapest.nx or 0)),
                    string.format("%s  %.0f%%  \u{00B7}  `%s / %s`  \u{00B7}  ETA **%s**", pctBar(tokPct), tokPct, fmtNum(lt.tok or 0), fmtNum(cheapest.p), tokEta) })
            end

            local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            local otherPlrs, invisCnt, nearName, nearDist = 0, 0, nil, math.huge
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer then
                    otherPlrs += 1
                    if plr:GetAttribute("SPTS_Invisible") ~= nil then invisCnt += 1 end
                    local pr = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                    if myRoot and pr then
                        local dist = math.floor((myRoot.Position - pr.Position).Magnitude)
                        if dist < nearDist then
                            nearDist = dist
                            nearName = plr.Name
                        end
                    end
                end
            end
            local jobShort = string.sub(game.JobId or "?", 1, 8)
            local maxPlrs = Players.MaxPlayers or 30
            local srvLine
            if otherPlrs == 0 then
                srvLine = string.format("`%s`%s`1/%d` solo", jobShort, DOT, maxPlrs)
            else
                srvLine = string.format("`%s`%s`%d/%d` players%s%s", jobShort, DOT, otherPlrs + 1, maxPlrs,
                    nearName and string.format("%snearest `%s` %dm", DOT, nearName, nearDist) or "",
                    (invisCnt > 0) and string.format("%s%d invisible", DOT, invisCnt) or "")
            end
            local defParts = {}
            if extState.hopOn10TLowHP then table.insert(defParts, "10T Hop " .. tostring(smartEscapePct) .. "%") end
            if extState.autoPopHopEnabled then table.insert(defParts, "AutoHop >" .. tostring(extState.autoPopMax or 1)) end
            if extState.safeEscapeEnabled then table.insert(defParts, "Escape " .. tostring(smartEscapePct) .. "%") end
            if extState.proxGuardEnabled then table.insert(defParts, "ProxGuard") end
            if extState.failsafeEnabled then table.insert(defParts, "Failsafe") end
            if extState.stopOnGoal then table.insert(defParts, "GoalStop") end
            table.insert(blocks, { "Server", srvLine .. "\nDefense: " .. (#defParts > 0 and table.concat(defParts, DOT) or "none") })

            local fieldsTbl = {}
            if d.compactMode then
                table.insert(fieldsTbl, { name = "Stats", value = clampField(table.concat(compactStats, "\n")), inline = false })
                local pv = {}
                for _, blk in ipairs(blocks) do table.insert(pv, "**" .. blk[1] .. "**\n" .. blk[2]) end
                table.insert(fieldsTbl, { name = "Progress", value = clampField(table.concat(pv, "\n\n")), inline = false })
            else
                for _, f in ipairs(statFields) do table.insert(fieldsTbl, f) end
                for _, blk in ipairs(blocks) do
                    table.insert(fieldsTbl, { name = blk[1], value = clampField(blk[2]), inline = false })
                end
            end

            local embedTitle = title or ("SPTS  \u{00B7}  " .. primaryLabel)
            local payload = {
                username = "SPTS Hub",
                embeds = {{
                    title = embedTitle,
                    description = clampField(headerDesc, 3800),
                    color = chosenColor,
                    timestamp = DateTime.now():ToIsoDate(),
                    fields = fieldsTbl,
                    footer = { text = LocalPlayer.Name .. "  \u{00B7}  ! menu  \u{00B7}  !status  \u{00B7}  !commands" },
                }},
            }

            local previewLines = {
                string.format("[%s] %s | Up %s%s", embedTitle, statusWord, fmtDuration(upSec),
                    (botRT.hops and botRT.hops > 0) and (" | " .. tostring(botRT.hops) .. " hops") or ""),
                table.concat(plainStats, "\n"),
            }
            for _, blk in ipairs(blocks) do
                table.insert(previewLines, blk[1] .. ": " .. (blk[2]:gsub("[%*`]", ""):gsub("\n", " | ")))
            end

            return payload, chosenColor, table.concat(previewLines, "\n")
        end

        local function buildStatsPayload(title, colorInt, noteLine)
            local payload = buildReportModel(title, colorInt, noteLine)
            return payload
        end

        extState.fn.refreshDiscordUI = function()
            local d = extState.discord
            local wh = normWebhookUrl(d.webhookUrl)
            local hasBot = (d.botToken ~= "" and d.channelId ~= "")
            local dot = cfgApi.btns.DiscStatusDot
            local hTitle = cfgApi.btns.DiscHdrTitle
            local hSub = cfgApi.btns.DiscHdrSub
            local pBar = cfgApi.btns.DiscPreviewBar
            local pLbl = cfgApi.btns.DiscPreviewLbl
            local pCard = cfgApi.btns.DiscPreviewCard

            local connStr = "Not Configured"
            local dotCol = THEME.TextMuted
            if botRT.lastHttpOk == false then
                connStr = "Connection Error (Check URL / Token)"
                dotCol = THEME.DangerText
            elseif wh and hasBot then
                connStr = "Connected (Webhook + Bot)"
                dotCol = THEME.SuccessText
            elseif wh then
                connStr = d.reportEnabled and "Webhook Auto-Reporting" or "Webhook Ready"
                dotCol = THEME.SuccessText
            elseif hasBot then
                connStr = d.remoteEnabled and "Bot Remote Active" or "Bot Ready"
                dotCol = d.remoteEnabled and THEME.SuccessText or THEME.WarningBorder
            end
            if dot then dot.BackgroundColor3 = dotCol end
            if hTitle then hTitle.Text = connStr end
            if hSub then
                local upSec = math.max(0, os.time() - (botRT.sessionEpoch or os.time()))
                local lastStr = (botRT.lastSentEpoch and botRT.lastSentEpoch > 0)
                    and (fmtDuration(math.max(0, os.time() - botRT.lastSentEpoch)) .. " ago")
                    or "Never"
                hSub.Text = string.format("Up %s  •  Last: %s  •  %d %s",
                    fmtDuration(upSec), lastStr, botRT.hops or 0, (botRT.hops == 1) and "hop" or "hops")
            end
            if pCard then pCard.Visible = (d.showPreview ~= false) end
            if d.showPreview ~= false and pLbl then
                local _, dynCol, prevTxt = buildReportModel(nil, nil)
                if pBar then
                    local r = math.floor(dynCol / 65536) % 256
                    local g = math.floor(dynCol / 256) % 256
                    local b = dynCol % 256
                    pBar.BackgroundColor3 = Color3.fromRGB(r, g, b)
                end
                pLbl.Text = prevTxt
            end
        end

        extState.fn.sendDiscordStatus = function(title)
            botRT.firstReportDone = true
            botRT.lastReportTs = tick()
            local ok, code = sendDiscordPayload(buildStatsPayload(title, 0x3B82F6), extState.discord.liveEdit)
            if ok then
                botRT.lastReportSnap = snapTelemetry(extState.liveTelemetry)
                saveSessionState()
                if extState.fn.refreshDiscordUI then extState.fn.refreshDiscordUI() end
            end
            return ok, code
        end

        extState.fn.sendDiscordAlert = function(title, desc, colorInt, fields)
            local d = extState.discord
            if not (normWebhookUrl(d.webhookUrl) or (d.botToken ~= "" and d.channelId ~= "")) then return end
            local now = tick()
            botRT.alertLastByTitle = botRT.alertLastByTitle or {}
            local key = tostring(title or "alert")
            if (now - (botRT.alertLastByTitle[key] or 0)) < 3.0 or (now - botRT.lastAlertTs) < 0.35 then
                return
            end
            botRT.alertLastByTitle[key] = now
            botRT.lastAlertTs = now
            local lt = extState.liveTelemetry or {}
            local footerStat = string.format("%s  ·  BT %s  ·  FS %s  ·  PS %s  ·  Shards %s  ·  %d/%d players",
                LocalPlayer.Name, fmtNum(lt.bt or 0), fmtNum(lt.fs or 0), fmtNum(lt.ps or 0), fmtNum(lt.shards or 0),
                #Players:GetPlayers(), Players.MaxPlayers or 30)
            sendDiscordPayload({
                username = "SPTS Hub Alerts",
                embeds = {{
                    title = title,
                    description = desc,
                    color = colorInt or 0xF59E0B,
                    fields = fields,
                    timestamp = DateTime.now():ToIsoDate(),
                    -- Kick alerts already list the stats as fields
                    footer = { text = fields and LocalPlayer.Name or footerStat },
                }},
            }, false)
        end

        extState.fn.testDiscord = function()
            local d = extState.discord
            local wh = normWebhookUrl(d.webhookUrl)
            local hasBotTok = d.botToken ~= ""
            local hasChan = d.channelId ~= ""
            if not (wh or (hasBotTok and hasChan)) then
                setDiscStatus("Discord: Enter a valid Webhook URL (or Bot Token + Channel ID) first.", THEME.WarningBorder)
                return
            end
            setDiscStatus("Discord: Verifying Webhook & Bot connection...", THEME.AccentBright)

            local whOk = true
            if wh then
                whOk = sendDiscordPayload(buildStatsPayload("SPTS Hub • Webhook Test", 0x3B82F6), false, nil, false)
            end

            local botTag, botErr = nil, nil
            if hasBotTok then
                local okMe, codeMe, decMe = discordHttp("GET", "https://discord.com/api/v10/users/@me", { ["Authorization"] = "Bot " .. d.botToken }, nil)
                if okMe and type(decMe) == "table" and decMe.username then
                    botTag = "@" .. tostring(decMe.username)
                    if hasChan then
                        local okCh, codeCh = discordHttp("GET", string.format("https://discord.com/api/v10/channels/%s/messages?limit=1", d.channelId),
                            { ["Authorization"] = "Bot " .. d.botToken }, nil)
                        if not okCh then
                            botErr = "Channel HTTP " .. tostring(codeCh)
                        elseif not wh then
                            sendDiscordPayload(buildStatsPayload("SPTS Hub • Bot Test Report", 0x22C55E), false, nil, true)
                        end
                    else
                        botErr = "missing Channel ID"
                    end
                else
                    botErr = "Bot HTTP " .. tostring(codeMe)
                end
            end

            if botErr then
                setDiscStatus("Discord: " .. (wh and (whOk and "Webhook OK, " or "Webhook ERR, ") or "") .. botErr, THEME.DangerText)
            elseif botTag and wh then
                setDiscStatus(string.format("Discord: Webhook %s + Bot %s OK!", whOk and "OK" or "ERR", botTag), whOk and THEME.SuccessText or THEME.WarningBorder)
            elseif botTag then
                setDiscStatus(string.format("Discord: Bot %s connected & ready!", botTag), THEME.SuccessText)
            elseif whOk then
                setDiscStatus("Discord: Webhook connected OK!", THEME.SuccessText)
            end
        end

        local function replyRemote(title, msg, col, replyMsgId, fieldsTbl)
            -- Dashboard toggle presses run silently; the in-place menu edit is the confirmation
            if botRT.menuSilent then return title, msg, col end
            local embed = {
                title = title,
                description = msg,
                color = col or 0x22C55E,
                timestamp = DateTime.now():ToIsoDate(),
                footer = { text = string.format("%s | %s", LocalPlayer.Name, string.sub(game.JobId or "?", 1, 8)) },
            }
            if fieldsTbl then embed.fields = fieldsTbl end
            sendDiscordPayload({
                username = "SPTS Remote",
                embeds = { embed },
            }, false, replyMsgId, true)
            return title, msg, col
        end

        local function setToggleRemote(key, val)
            local t = cfgApi.toggles[key]
            if t then
                t.setAndApply(val)
                return true
            end
            return false
        end

        local function parseToggleArg(arg, curVal)
            if arg == "on" or arg == "true" or arg == "1" or arg == "enable" then return true end
            if arg == "off" or arg == "false" or arg == "0" or arg == "disable" then return false end
            return not curVal
        end

        local function handleDiscordCommand(rawContent, replyMsgId)
            local trimmed = tostring(rawContent or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if trimmed:sub(1, 1) ~= "!" then return end
            local args, rawArgs = {}, {}
            for w in trimmed:gmatch("%S+") do
                table.insert(rawArgs, w)
                table.insert(args, string.lower(w))
            end
            local cmd = args[1]
            local a1 = args[2]
            botRT.fastPollUntil = tick() + 30

            -- Mobile dashboard: `!` / `!menu` opens it; `!0`..`!6` press its buttons
            if cmd == "!" or cmd == "!menu" then
                local okM = extState.fn.discMenuOpen and extState.fn.discMenuOpen("main")
                if okM then reactDiscordAck(replyMsgId) end
                if not okM then
                    return replyRemote("Menu Unavailable", "The `!` dashboard needs a Bot Token + Channel ID.", 0xF59E0B, replyMsgId)
                end
                return "SPTS Control", "Menu opened", 0x3B82F6
            end
            local menuDigit = cmd:match("^!([0-6])$")
            if menuDigit then
                reactDiscordAck(replyMsgId)
                if extState.fn.discMenuPress then extState.fn.discMenuPress(tonumber(menuDigit), replyMsgId) end
                return "SPTS Control", "Menu button " .. menuDigit, 0x3B82F6
            end

            -- Simple boolean toggle commands handled through a single unified table
            local toggleCmds = {
                ["!farm"]      = { key = "smartBTFarm",   label = "BT + Mob Farm",   cur = function() return smartBTFarm end },
                ["!btfarm"]    = { key = "smartBTFarm",   label = "BT + Mob Farm",   cur = function() return smartBTFarm end },
                ["!smartbt"]   = { key = "smartBTAuto",   label = "Super Smart BT",  cur = function() return extState.smartBTAuto end },
                ["!mq"]        = { key = "autoMainQuest", label = "Auto Main Quest", cur = function() return autoMainQuest end, alsoOn = "autoQuestClaim" },
                ["!mainquest"] = { key = "autoMainQuest", label = "Auto Main Quest", cur = function() return autoMainQuest end, alsoOn = "autoQuestClaim" },
            }

            if toggleCmds[cmd] then
                local spec = toggleCmds[cmd]
                local on = parseToggleArg(a1, spec.cur())
                setToggleRemote(spec.key, on)
                local extraNote = ""
                if on and spec.alsoOn then
                    setToggleRemote(spec.alsoOn, true)
                    extraNote = "\n**Auto Claim Quests:** **ON**"
                end
                reactDiscordAck(replyMsgId)
                return replyRemote(spec.label, "State -> **" .. (on and "ON" or "OFF") .. "**" .. extraNote, on and 0x22C55E or 0xF59E0B, replyMsgId)
            end

            if cmd == "!healmode" or cmd == "!btps" or cmd == "!healps" or cmd == "!btfs" or cmd == "!healfs" or cmd == "!safebt" or cmd == "!healbt" then
                local modeMap = {
                    ["!btps"]   = "ps",      ["!healps"] = "ps",
                    ["!btfs"]   = "fs",      ["!healfs"] = "fs",
                    ["!safebt"] = "bt_safe", ["!healbt"] = "bt_safe",
                }
                local targetMode = modeMap[cmd]
                local curOpt = GH.getHealModeOpt()
                if targetMode then
                    local wantOn = parseToggleArg(a1, curOpt.mode == targetMode)
                    targetMode = wantOn and targetMode or "mobs"
                else
                    local aliases = { mobs = "mobs", mob = "mobs", ps = "ps", pp = "ps", fs = "fs", bt = "bt_safe", safebt = "bt_safe", bt_safe = "bt_safe" }
                    targetMode = a1 and aliases[a1]
                end
                local applied = targetMode and extState.fn.setSmartHealMode and extState.fn.setSmartHealMode(targetMode) or nil
                if not applied then
                    return replyRemote("Heal Phase Mode", "Current: **" .. curOpt.label .. "**\nUsage: `!healmode <mobs|ps|fs|bt_safe>` (or `!btps`, `!btfs`, `!safebt`).", 0x3B82F6, replyMsgId)
                end
                reactDiscordAck(replyMsgId)
                return replyRemote("Heal Phase Mode", "Heal Phase -> **" .. applied.label .. "**", 0x22C55E, replyMsgId)
            end

            if cmd == "!commands" or cmd == "!cmds" or cmd == "!help" then
                local fields = {
                    {
                        name = "Mobile Menu",
                        value = "`!` / `!menu` Open dashboard (tap 1️⃣–6️⃣ reactions)\n"
                            .. "`!1`..`!6` Press a button | `!0` Home / Back",
                        inline = false,
                    },
                    {
                        name = "Main Quest & Zones",
                        value = "`!mq [on|off]` / `!mainquest` Auto Main Quest (+Auto Claim) | `!mqeta`\n"
                            .. "`!zone <bt|fs|ps|off>` Lock training zone | `!zones` / `!eta` Zone ETAs",
                        inline = false,
                    },
                    {
                        name = "BT + Farm",
                        value = "`!farm [on|off]` BT + Mob Farm | `!smartbt [on|off]` Super Smart BT\n"
                            .. "`!healmode <mobs|ps|fs|bt_safe>` | `!btps` | `!btfs` | `!safebt`",
                        inline = false,
                    },
                    {
                        name = "AFK & Goal",
                        value = "`!status` Live stats | `!goal [stat] [val]` | `!goaleta` | `!goalstop [on|off]`\n"
                            .. "`!pause` Safe-spot pause | `!resume` Resume | `!hop [1|2|4|any]` Smart Hop",
                        inline = false,
                    },
                }
                reactDiscordAck(replyMsgId)
                return replyRemote("SPTS Hub • Bot Commands",
                    "Omit `on`/`off` on any toggle to flip it. Send `!` for the tap menu.",
                    0x3B82F6, replyMsgId, fields)

            elseif cmd == "!status" or cmd == "!stats" then
                reactDiscordAck(replyMsgId)
                sendDiscordPayload(buildStatsPayload(nil, 0x3B82F6), false, replyMsgId, true)
                return "SPTS Hub • Status Snapshot", "Posted", 0x3B82F6

            elseif cmd == "!zones" or cmd == "!eta" then
                local env = getMainEnv()
                local data = env and env._G and env._G.ClientPlrData
                local lt = extState.liveTelemetry or {}
                local bBt, bFs, bPs = getBestZone("BT", data), getBestZone("FS", data), getBestZone("PS", data)
                local msg = string.format(
                    "**Active Lock:** %s\n**BT Zone:** %s | **Next:** %s\n**FS Zone:** %s | **Next:** %s\n**PS Zone:** %s | **Next:** %s\n**Gear:** Wt T%d • %s • %s\n**%s**",
                    activeZoneStat or "OFF",
                    bBt and bBt.name or "Base", tostring(lt.btNext or "--"),
                    bFs and bFs.name or "Base", tostring(lt.fsNext or "--"),
                    bPs and bPs.name or "Base", tostring(lt.psNext or "--"),
                    lt.weightTier or 0, tostring(lt.chainTxt or "Chain: --"), tostring(lt.dumbTxt or "Dumbbell: --"),
                    tostring(lt.mqStatus or "Main Quest: --")
                )
                reactDiscordAck(replyMsgId)
                return replyRemote("Zones & MQ ETA", msg, 0x3B82F6, replyMsgId)

            elseif cmd == "!mqeta" or cmd == "!mainquesteta" then
                local lt = extState.liveTelemetry or {}
                local extraLine = lt.mqExtra and ("\n**Other Tasks:** " .. tostring(lt.mqExtra)) or ""
                local pctLine = lt.mqPct and string.format(" (`%.0f%%`)", lt.mqPct) or ""
                local msg = string.format("**%s**%s%s\n**Auto Main Quest:** %s | **Auto Claim:** %s",
                    tostring(lt.mqStatus or "Main Quest: --"),
                    pctLine,
                    extraLine,
                    autoMainQuest and "ON" or "OFF",
                    autoQuestClaim and "ON" or "OFF"
                )
                reactDiscordAck(replyMsgId)
                return replyRemote("Main Quest ETA", msg, 0x3B82F6, replyMsgId)

            elseif cmd == "!zone" then
                local mapZ = { bt = "BT", body = "BT", fs = "FS", fist = "FS", ps = "PS", pp = "PS", psychic = "PS", off = "OFF", none = "OFF" }
                local z = a1 and mapZ[a1] or nil
                if z == "OFF" then
                    if extState.fn.setZone then extState.fn.setZone(nil) end
                    reactDiscordAck(replyMsgId)
                    return replyRemote("Zone Updated", "Training Zone Lock -> **OFF**", 0xF59E0B, replyMsgId)
                elseif z then
                    if extState.fn.setZone then extState.fn.setZone(z) end
                    reactDiscordAck(replyMsgId)
                    return replyRemote("Zone Updated", "Training Zone Lock -> **" .. z .. "**", 0x22C55E, replyMsgId)
                end
                return replyRemote("Invalid Zone", "Use `!zone bt`, `!zone fs`, `!zone ps`, or `!zone off`.", 0xF59E0B, replyMsgId)

            elseif cmd == "!goal" then
                local lt = extState.liveTelemetry or {}
                if not a1 then
                    return replyRemote("Goal Tracker",
                        string.format("**Current:** %s\n**Auto-Stop:** **%s**\nUsage: `!goal <stat> <value> [stop]` or `!goal stop|off`.",
                            tostring(lt.goalLine or "--"), extState.stopOnGoal and "ON" or "OFF"),
                        0x3B82F6, replyMsgId)
                elseif a1 == "stop" or a1 == "arm" or a1 == "autostop" or a1 == "off" or a1 == "cancel" or a1 == "clear" then
                    local arm = (a1 == "stop" or a1 == "arm" or a1 == "autostop")
                    local okG, errG, sk, gt = extState.fn.setGoal(nil, nil, arm)
                    if not okG then
                        return replyRemote("Cannot Arm Goal Auto-Stop", errG or "Invalid target.", 0xF59E0B, replyMsgId)
                    end
                    saveSessionState()
                    reactDiscordAck(replyMsgId)
                    return replyRemote("Goal Auto-Stop " .. (arm and "Armed" or "Disarmed"),
                        arm and string.format("Will stop all farms, zones & combat and park in SafeZone when **%s** reaches `%s`.", sk, gt)
                            or "Goal Auto-Stop turned **OFF**.",
                        arm and 0x22C55E or 0xF59E0B, replyMsgId)
                end
                local rawVal = rawArgs[3]
                local arg4 = args[4]
                local stopFlag = nil
                if arg4 == "stop" or arg4 == "autostop" or arg4 == "halt" or arg4 == "pause" or arg4 == "thenstop" then
                    stopFlag = true
                elseif arg4 == "nostop" or arg4 == "keep" then
                    stopFlag = false
                end
                local okG, errG, sk, gt = extState.fn.setGoal(a1, rawVal, stopFlag)
                if not okG then
                    return replyRemote("Goal Update Failed", errG or "Invalid goal syntax.", 0xF59E0B, replyMsgId)
                end
                saveSessionState()
                reactDiscordAck(replyMsgId)
                return replyRemote("Goal Updated",
                    string.format("Tracking **%s -> `%s`**\n**Auto-Stop:** **%s**", sk, gt, extState.stopOnGoal and "ON (parks in SafeZone)" or "OFF"),
                    0x22C55E, replyMsgId)

            elseif cmd == "!goaleta" then
                local lt = extState.liveTelemetry or {}
                reactDiscordAck(replyMsgId)
                if lt.goalTarget and lt.goalPct then
                    local sdLine = ""
                    if type(lt.goalEtaSec) == "number" and lt.goalEtaSec > 0 and lt.goalEtaSec < 315360000 then
                        local bufSec = math.ceil(lt.goalEtaSec * 1.02 + 60)
                        sdLine = string.format("\n**PC Shutdown (~%s):**\n```bat\nshutdown /s /t %d\n```", fmtDuration(bufSec), bufSec)
                    end
                    local msg = string.format(
                        "**Stat:** `%s`\n**Progress:** `%.2f%%` (`%s` / `%s`)\n**Remaining:** `%s`\n**Estimated ETA:** **%s**\n**Auto-Stop:** **%s**%s",
                        tostring(lt.goalStat or "?"),
                        lt.goalPct,
                        fmtNum(lt.goalCur or 0),
                        fmtNum(lt.goalTarget),
                        fmtNum(lt.goalRem or 0),
                        tostring(lt.goalEta or "---"),
                        extState.stopOnGoal and "ON (parks in SafeZone)" or "OFF",
                        sdLine
                    )
                    return replyRemote("Goal ETA", msg, (lt.goalRem == 0) and 0x22C55E or 0x3B82F6, replyMsgId)
                end
                return replyRemote("Goal ETA", "**Current:** " .. tostring(lt.goalLine or "Not set") .. "\nUse `!goal <stat> <val>` to set a target.", 0x3B82F6, replyMsgId)

            elseif cmd == "!goalstop" or cmd == "!stopat" or cmd == "!autostop" then
                if a1 and rawArgs[3] and parseNum(rawArgs[3]) then
                    local okG, errG, sk, gt = extState.fn.setGoal(a1, rawArgs[3], true)
                    if not okG then
                        return replyRemote("Cannot Arm Goal Auto-Stop", errG or "Invalid goal target.", 0xF59E0B, replyMsgId)
                    end
                    saveSessionState()
                    reactDiscordAck(replyMsgId)
                    return replyRemote("Goal Auto-Stop Armed",
                        string.format("Will stop all farms & teleport to SafeZone when **%s** hits `%s`.", sk, gt),
                        0x22C55E, replyMsgId)
                end
                local arm = parseToggleArg(a1, extState.stopOnGoal)
                local okG, errG, sk, gt = extState.fn.setGoal(nil, nil, arm)
                if not okG then
                    return replyRemote("Cannot Arm Goal Auto-Stop", errG or "Set an unreached goal first (`!goal <stat> <val> stop`).", 0xF59E0B, replyMsgId)
                end
                saveSessionState()
                reactDiscordAck(replyMsgId)
                return replyRemote("Goal Auto-Stop " .. (arm and "ON" or "OFF"),
                    arm and string.format("Armed for **%s -> `%s`** (parks in SafeZone when reached).", sk, gt)
                        or "Goal Auto-Stop turned **OFF**.",
                    arm and 0x22C55E or 0xF59E0B, replyMsgId)

            elseif cmd == "!pause" then
                extState.remotePaused = true
                -- Clear every move/tool lease and bump generations so no P1..P6 owner keeps acting
                extState.arb:suspend(3.0, "discord_pause")
                local prevState = smartFarmState
                if smartFarmState == "PS" or smartFarmState == "FS" or smartFarmState == "BT_SAFE" then
                    smartFarmState = "BT"
                    extState.smartSafeBTPlan = nil
                end
                zoneGeneration += 1
                clearZonePlatform()
                if not autoMed and activeZoneStat ~= "PS" then
                    task.spawn(applyMeditation, false)
                end
                if (prevState == "FS" or prevState == "BT_SAFE") and not activeZoneStat then
                    stopActiveZoneTools(prevState == "FS" and "FS" or "BT")
                end
                pcall(stopSoulAttackNPC)
                local safeOpt = extState.safeDestOptions[extState.safeEscapeDestIdx] or extState.safeDestOptions[1]
                local safeCF = (safeOpt and resolveMapLocCFrame(safeOpt)) or CFrame.new(445, 251, 882)
                tpTo(safeCF)
                reactDiscordAck(replyMsgId)
                return replyRemote("Hub Paused", "Moved to Safe Spot & paused all AFK loops. Send `!resume` to continue.", 0xF59E0B, replyMsgId)

            elseif cmd == "!resume" then
                extState.remotePaused = false
                extState.arb.suspendUntil = 0
                extState.arb.suspendReason = nil
                reactDiscordAck(replyMsgId)
                return replyRemote("Hub Resumed", "All active farming/zone toggles resumed.", 0x22C55E, replyMsgId)

            elseif cmd == "!hop" then
                local maxMap = { ["1"] = 1, ["2"] = 2, ["4"] = 4, any = 999, smallest = 999, all = 999 }
                local maxOverride = a1 and maxMap[a1] or nil
                local desc = maxOverride and string.format("Scanning for server with <= %s player(s)...", maxOverride == 999 and "any" or tostring(maxOverride))
                    or "Scanning & switching to a low-pop server..."
                reactDiscordAck(replyMsgId)
                replyRemote("Smart Hop", desc, 0x3B82F6, replyMsgId)
                if extState.fn.smartHop then
                    task.delay(0.35, function() extState.fn.smartHop(maxOverride, true) end)
                end
                return "Smart Hop", desc, 0x3B82F6

            else
                reactDiscordAck(replyMsgId, "%E2%9D%93")
                return replyRemote("Unknown Command", "Unknown command `" .. cmd .. "`. Send `!` for the menu or `!commands` for the list.", 0xF59E0B, replyMsgId)
            end
        end
        extState.fn.handleDiscordCommand = handleDiscordCommand

        -- === Mobile `!` dashboard (REST-only: 1 message + 6 seeded reactions, polled via 1 GET per tick) ===
        -- All state lives in extState.discordMenu; helpers live in extState.fn (no new top-level locals).
        extState.discordMenu = { msgId = nil, page = "main", expiresAt = 0, lastCounts = {}, busy = false }
        do
            local KEYCAPS = {
                "1\u{FE0F}\u{20E3}", "2\u{FE0F}\u{20E3}", "3\u{FE0F}\u{20E3}",
                "4\u{FE0F}\u{20E3}", "5\u{FE0F}\u{20E3}", "6\u{FE0F}\u{20E3}",
            }
            local MENU_TTL = 120

            local function onOff(v) return v and "`[ON]`" or "`[OFF]`" end
            local function curMark(v) return v and "  ✅" or "" end

            local PAGES = {
                main = {
                    title = "Main",
                    btns = {
                        { text = function() return "Status" end, cmd = "!status", info = true },
                        { text = function() return "Auto MQ: " .. onOff(autoMainQuest) end, cmd = "!mq" },
                        { text = function() return "BT+Farm: " .. onOff(smartBTFarm) end, cmd = "!farm" },
                        { text = function() return "Zones \u{203A}" end, page = "zones" },
                        { text = function() return "BT / Heal \u{203A}" end, page = "bt" },
                        {
                            text = function() return "Pause/Resume: " .. (extState.remotePaused and "`[PAUSED]`" or "`[RUN]`") end,
                            cmd = function() return extState.remotePaused and "!resume" or "!pause" end,
                        },
                    },
                },
                zones = {
                    title = "Zones",
                    btns = {
                        { text = function() return "Lock BT" .. curMark(activeZoneStat == "BT") end, cmd = "!zone bt" },
                        { text = function() return "Lock FS" .. curMark(activeZoneStat == "FS") end, cmd = "!zone fs" },
                        { text = function() return "Lock PS" .. curMark(activeZoneStat == "PS") end, cmd = "!zone ps" },
                        { text = function() return "Zone OFF" .. curMark(activeZoneStat == nil) end, cmd = "!zone off" },
                        { text = function() return "Zone & MQ ETAs" end, cmd = "!zones", info = true },
                        { text = function() return "\u{2039} Back" end, page = "main" },
                    },
                },
                bt = {
                    title = "BT / Heal",
                    btns = {
                        { text = function() return "Super Smart BT: " .. onOff(extState.smartBTAuto) end, cmd = "!smartbt" },
                        { text = function() return "Heal: Mobs" .. curMark(GH.getHealModeOpt().mode == "mobs") end, cmd = "!healmode mobs" },
                        { text = function() return "Heal: PS Zone" .. curMark(GH.getHealModeOpt().mode == "ps") end, cmd = "!healmode ps" },
                        { text = function() return "Heal: FS Zone" .. curMark(GH.getHealModeOpt().mode == "fs") end, cmd = "!healmode fs" },
                        { text = function() return "Heal: Safe BT" .. curMark(GH.getHealModeOpt().mode == "bt_safe") end, cmd = "!healmode bt_safe" },
                        { text = function() return "\u{2039} Back" end, page = "main" },
                    },
                },
            }

            local function modeLabel()
                if extState.remotePaused then return "Paused" end
                if smartBTFarm then
                    local hm = GH.getHealModeOpt()
                    return "BT+Farm (" .. (tostring(hm.label or hm.mode):gsub(" %(Default%)", "")) .. ")"
                end
                if activeZoneStat then return "Zone " .. activeZoneStat end
                if autoMainQuest then return "Main Quest" end
                return "Idle"
            end

            -- Short ETA summary shown above the buttons: goal, next zone per stat, main quest
            local function etaSummary()
                local lt = extState.liveTelemetry or {}
                local out = {}
                if (lt.goalActive or extState.stopOnGoal) and lt.goalPct and lt.goalTarget then
                    table.insert(out, string.format("**Goal**  %s \u{2192} %s  \u{00B7}  %.0f%%  \u{00B7}  **%s**",
                        tostring(lt.goalStat or "?"), fmtNum(lt.goalTarget), lt.goalPct,
                        (lt.goalRem == 0) and "done" or etaWord(lt.goalEta)))
                end
                local zb = {}
                for _, k in ipairs({ "BT", "FS", "PS" }) do
                    local z = lt.zones and lt.zones[k]
                    if z then table.insert(zb, k .. " **" .. (z.lbl and etaWord(z.eta) or "maxed") .. "**") end
                end
                if #zb > 0 then table.insert(out, "**Next zone**  " .. table.concat(zb, "  \u{00B7}  ")) end
                local mi = lt.mqInfo
                if lt.mqNo and mi then
                    if mi.done then
                        table.insert(out, string.format("**MQ #%s**  ready to turn in", tostring(lt.mqNo)))
                    elseif (mi.req or 0) > 0 then
                        table.insert(out, string.format("**MQ #%s**  %s %.0f%%  \u{00B7}  **%s**", tostring(lt.mqNo),
                            tostring(mi.tag or "Task"), math.min(100, ((mi.cur or 0) / mi.req) * 100), etaWord(mi.eta)))
                    end
                end
                return out
            end

            local function buildPayload(expired)
                local m = extState.discordMenu
                local pg = PAGES[m.page] or PAGES.main
                local header = "SPTS Control  \u{00B7}  " .. modeLabel()
                local lines = {}
                if expired then
                    lines[1] = "Menu expired. Send `!` to reopen."
                else
                    local okE, eta = pcall(etaSummary)
                    if okE and #eta > 0 then
                        for _, ln in ipairs(eta) do table.insert(lines, ln) end
                        table.insert(lines, "")
                    end
                    for i, b in ipairs(pg.btns) do
                        local okT, txt = pcall(b.text)
                        table.insert(lines, KEYCAPS[i] .. "  " .. (okT and tostring(txt) or "?"))
                    end
                end
                return {
                    username = "SPTS Remote",
                    embeds = { {
                        title = header,
                        description = table.concat(lines, "\n"),
                        color = expired and 0x6B7280 or (extState.remotePaused and 0xF59E0B or 0x22C55E),
                        footer = { text = expired and "SPTS Control" or (pg.title .. "  \u{00B7}  tap 1\u{2013}6 or send !1..!6  \u{00B7}  !0 home") },
                    } },
                }
            end

            local function chanUrl(suffix)
                return string.format("https://discord.com/api/v10/channels/%s/messages%s", extState.discord.channelId, suffix or "")
            end
            local function authHdr()
                return { ["Authorization"] = "Bot " .. extState.discord.botToken }
            end
            local function hasBot()
                local d = extState.discord
                return d.botToken ~= "" and d.channelId ~= ""
            end
            local function urlEnc(str)
                return (str:gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", string.byte(c)) end))
            end

            extState.fn.discMenuOpen = function(page)
                if not hasBot() then return false end
                local m = extState.discordMenu
                local oldId = m.msgId
                m.page = (page and PAGES[page]) and page or "main"
                local ok, code, dec = discordHttp("POST", chanUrl(), authHdr(), buildPayload(false))
                if not (ok and type(dec) == "table" and type(dec.id) == "string") then
                    setDiscStatus("Discord: Menu post HTTP " .. tostring(code), THEME.DangerText)
                    return false
                end
                local newId = dec.id
                m.msgId = newId
                m.expiresAt = os.clock() + MENU_TTL
                m.lastCounts = {}
                m.busy = true
                botRT.fastPollUntil = math.max(botRT.fastPollUntil, tick() + MENU_TTL)
                task.spawn(function()
                    -- Remove the previous dashboard so only one live menu is in the channel (own message; no perms needed)
                    if oldId and oldId ~= newId then
                        discordHttp("DELETE", chanUrl("/" .. oldId), authHdr(), nil)
                        task.wait(0.35)
                    end
                    -- Seed 1..6 once, ~350ms apart; retry once after a 429 back-off
                    for i = 1, #KEYCAPS do
                        if m.msgId ~= newId then break end
                        local rUrl = chanUrl("/" .. newId .. "/reactions/" .. urlEnc(KEYCAPS[i]) .. "/@me")
                        local okR, codeR = discordHttp("PUT", rUrl, authHdr(), nil)
                        if not okR and codeR == 429 then
                            task.wait(math.max(0.5, botRT.rateLimitUntil - os.clock()))
                            discordHttp("PUT", rUrl, authHdr(), nil)
                        end
                        task.wait(0.35)
                    end
                    if m.msgId == newId then m.busy = false end
                end)
                return true
            end

            local function refreshDashboard()
                local m = extState.discordMenu
                if m.msgId and os.clock() < m.expiresAt then
                    local okP, codeP = discordHttp("PATCH", chanUrl("/" .. m.msgId), authHdr(), buildPayload(false))
                    if okP then
                        m.expiresAt = os.clock() + MENU_TTL
                        botRT.fastPollUntil = math.max(botRT.fastPollUntil, tick() + MENU_TTL)
                        return
                    elseif codeP ~= 404 then
                        return
                    end
                end
                extState.fn.discMenuOpen(m.page)
            end

            -- n = 0 (Home/Back) or 1..6. Toggle buttons run silently (the dashboard edit is the feedback);
            -- info buttons (Status, ETAs) post their normal embed.
            extState.fn.discMenuPress = function(n, fromMsgId)
                if not hasBot() then return end
                local m = extState.discordMenu
                if n == 0 then
                    m.page = "main"
                else
                    local pg = PAGES[m.page] or PAGES.main
                    local b = pg.btns[n]
                    if not b then return end
                    if b.page then
                        m.page = b.page
                    elseif b.cmd then
                        local cmdStr = type(b.cmd) == "function" and b.cmd() or b.cmd
                        if b.info then
                            pcall(handleDiscordCommand, cmdStr, fromMsgId)
                        else
                            botRT.menuSilent = true
                            local okC, errC = pcall(handleDiscordCommand, cmdStr, nil)
                            botRT.menuSilent = false
                            if not okC then warn("[SPTS] Discord menu action failed: " .. tostring(errC)) end
                        end
                    end
                end
                refreshDashboard()
            end

            -- One extra GET per bot poll tick while the dashboard is live
            extState.fn.discMenuPoll = function()
                local m = extState.discordMenu
                if not m.msgId or not hasBot() then return end
                if os.clock() >= m.expiresAt then
                    local expId = m.msgId
                    m.msgId = nil
                    discordHttp("PATCH", chanUrl("/" .. expId), authHdr(), buildPayload(true))
                    return
                end
                if m.busy then return end
                local ok, code, dec = discordHttp("GET", chanUrl("/" .. m.msgId), authHdr(), nil)
                if not ok then
                    if code == 404 then m.msgId = nil end
                    return
                end
                if type(dec) ~= "table" or type(dec.reactions) ~= "table" then return end
                local hitIdx, hitName, hitUsers = nil, nil, 0
                for _, r in ipairs(dec.reactions) do
                    local name = type(r) == "table" and r.emoji and r.emoji.name
                    local idx = name and table.find(KEYCAPS, name)
                    if idx then
                        -- Users other than the bot itself that currently hold this reaction
                        local users = math.max(0, (tonumber(r.count) or 0) - ((r.me == true) and 1 or 0))
                        local base = m.lastCounts[name] or 0
                        if users < base then
                            m.lastCounts[name] = users
                            base = users
                        end
                        if not hitIdx and users > base then
                            hitIdx, hitName, hitUsers = idx, name, users
                        end
                    end
                end
                if not hitIdx then return end
                m.busy = true
                local pressedMsgId = m.msgId
                -- Count stays at hitUsers until the reaction is gone; the next poll then lowers it (users < base)
                m.lastCounts[hitName] = hitUsers
                local okP, errP = pcall(extState.fn.discMenuPress, hitIdx, nil)
                if not okP then warn("[SPTS] Discord menu press failed: " .. tostring(errP)) end
                m.busy = false
                local uid = extState.discord.allowedUserId
                if uid ~= "" then
                    -- Needs MANAGE_MESSAGES; a 403 is fine, lastCounts then de-dupes the stuck reaction
                    task.spawn(discordHttp, "DELETE", chanUrl("/" .. pressedMsgId .. "/reactions/" .. urlEnc(hitName) .. "/" .. uid), authHdr(), nil)
                end
            end
        end

        loadDiscordConfig()

        -- Periodic Stats Reporter + Adaptive Bot Remote Poller (2.5s active burst / 5s idle)
        task.spawn(function()
            local lastPollTs = 0
            local lastMenuPollTs = 0
            local startupSent = false
            while ScreenGui.Parent and not isTornDown do
                local d = extState.discord
                local now = tick()
                if not startupSent and (now - botRT.sessionStartTs) >= 2.8 then
                    startupSent = true
                    if d.alertsEnabled and (normWebhookUrl(d.webhookUrl) or (d.botToken ~= "" and d.channelId ~= "")) then
                        extState.fn.sendDiscordAlert(
                            "Session Active",
                            string.format("Hub loaded on server `%s` (%d plr) • Profile: `%s`",
                                string.sub(game.JobId or "?", 1, 8), #Players:GetPlayers(), tostring(extState.activeProfile)),
                            0x22C55E
                        )
                    end
                end
                if d.reportEnabled then
                    local ivOpt = extState.discordIntervals[d.intervalIdx] or extState.discordIntervals[2]
                    local ivSec = ivOpt.sec or 300
                    -- Wait 4.0s on startup so Session Active & live stat rates populate before the initial report
                    local readyFirst = (not botRT.firstReportDone) and ((now - botRT.sessionStartTs) >= 4.0) and GH.statsReady
                    local readyInterval = botRT.firstReportDone and ((now - botRT.lastReportTs) >= ivSec)
                    if readyFirst or readyInterval then
                        local okR = extState.fn.sendDiscordStatus(nil)
                        if not okR then
                            -- Retry shortly after transient 429/network error instead of skipping a full interval
                            botRT.lastReportTs = tick() - math.max(0, ivSec - 12)
                        end
                    end
                end
                local menuLive = extState.discordMenu and extState.discordMenu.msgId and os.clock() < extState.discordMenu.expiresAt
                local pollEvery = (now < botRT.fastPollUntil or menuLive) and 2.5 or 5.0
                if d.remoteEnabled and d.botToken ~= "" and d.channelId ~= "" and (now - lastPollTs) >= pollEvery then
                    lastPollTs = now
                    local url
                    if not botRT.lastCmdMsgId then
                        url = string.format("https://discord.com/api/v10/channels/%s/messages?limit=1", d.channelId)
                    else
                        url = string.format("https://discord.com/api/v10/channels/%s/messages?limit=5&after=%s", d.channelId, botRT.lastCmdMsgId)
                    end
                    local ok, code, msgs = discordHttp("GET", url, { ["Authorization"] = "Bot " .. d.botToken }, nil)
                    if ok and type(msgs) == "table" and #msgs > 0 then
                        if not botRT.lastCmdMsgId then
                            -- Anchor to latest message so historical chat commands aren't re-executed
                            botRT.lastCmdMsgId = msgs[1].id
                            setDiscStatus("Discord: Bot Remote listening (send ! for mobile menu)", THEME.SuccessText)
                        else
                            for i = #msgs, 1, -1 do
                                local m = msgs[i]
                                if type(m) == "table" and type(m.id) == "string" then
                                    botRT.lastCmdMsgId = m.id
                                    local isBot = m.author and (m.author.bot == true)
                                    local authId = m.author and tostring(m.author.id or "") or ""
                                    local userOk = (d.allowedUserId == "") or (authId == d.allowedUserId)
                                    if not isBot and userOk and type(m.content) == "string" then
                                        handleDiscordCommand(m.content, m.id)
                                    end
                                end
                            end
                        end
                    elseif ok and not botRT.lastCmdMsgId then
                        botRT.lastCmdMsgId = "0"
                        setDiscStatus("Discord: Bot Remote ready (send ! for mobile menu)", THEME.SuccessText)
                    elseif not ok then
                        setDiscStatus("Discord: Bot poll HTTP " .. tostring(code), THEME.DangerText)
                    end
                end
                -- Mobile `!` dashboard: one GET every 1.2s while it is open, so taps react quickly
                if d.remoteEnabled and extState.fn.discMenuPoll and extState.discordMenu and extState.discordMenu.msgId
                    and (tick() - lastMenuPollTs) >= 1.2 then
                    lastMenuPollTs = tick()
                    local okMP, errMP = pcall(extState.fn.discMenuPoll)
                    if not okMP then warn("[SPTS] Discord menu poll failed: " .. tostring(errMP)) end
                end
                task.wait(0.25)
            end
        end)
    end

    initConfigMod()
    initHopAndGuardMod()
    initPerfAndLightMod()
    initDiscordMod()

    -- Auto-load saved meta & profile AFTER every feature handler (Escape, Perf, Lighting, Hop, Discord) is registered!
    if ctx.hasFS and isfile(ctx.META_PATH) then
        local okM, rawM = pcall(readfile, ctx.META_PATH)
        if okM and type(rawM) == "string" then
            local decM, meta = pcall(ctx.HttpService.JSONDecode, ctx.HttpService, rawM)
            if decM and type(meta) == "table" then
                if type(meta.activeProfile) == "string" then
                    extState.activeProfile = ctx.sanitizeName(meta.activeProfile)
                    if cfgApi.btns.ProfileBtn then cfgApi.btns.ProfileBtn.Text = extState.activeProfile end
                end
                if type(meta.hopSourceIdx) == "number" and extState.hopSourceOptions[meta.hopSourceIdx] then
                    extState.hopSourceIdx = meta.hopSourceIdx
                    if cfgApi.btns.HopSourceBtn then cfgApi.btns.HopSourceBtn.Text = extState.hopSourceOptions[extState.hopSourceIdx].label end
                end
                if type(meta.autoExecOnHop) == "boolean" then
                    extState.autoExecOnHop = meta.autoExecOnHop
                    if cfgApi.toggles.autoExecOnHop then cfgApi.toggles.autoExecOnHop.set(meta.autoExecOnHop) end
                end
                if meta.autoLoadConfig == true then
                    extState.autoLoadConfig = true
                    if cfgApi.btns.autoLoadToggle then cfgApi.btns.autoLoadToggle.set(true) end
                    if isfile(ctx.profilePath(extState.activeProfile)) then
                        extState.fn.loadProfile(extState.activeProfile)
                    end
                end
            end
        end
    end
    if extState.fn.applyRestoredSessionGoal then extState.fn.applyRestoredSessionGoal() end
end
initExtendedModules()

teardownAll = function()
    if isTornDown then return end
    isTornDown = true
    autoTP = false
    autoMS = false
    autoJF = false
    autoMed = false
    autoBestWeight = false
    autoBestBTWeight = false
    autoBestFistWeight = false
    autoConcealAura = false
    extState.autoInvis = false
    autoRespawn = false
    autoHitNPC = false
    tpToNPC = false
    useExtraSkills = false
    smartBTFarm = false
    autoQuestClaim = false
    autoMainQuest = false
    activeZoneStat = nil
    revealInvis = false
    playerESP = false
    espChams = false
    fullbright = false
    noFogBlur = false
    spectateTarget = false
    guardHolding = false
    extState.safeEscapeEnabled = false
    extState.hopOn10TLowHP = false
    extState.hop10THolding = false
    extState.autoPopHopEnabled = false
    extState.proxGuardEnabled = false
    extState.combatCycleEnabled = false
    extState.clearTrees = false
    extState.hideAttackVFX = false
    extState.lowRender = false
    extState.hideClutter = false
    extState.hideBuildings = false
    extState.eyeDarkMode = false
    extState.cpuSaverEnabled = false
    extState.remotePaused = false
    extState.stopOnGoal = false
    extState.smartBTAuto = false
    extState.smartHealModeIdx = 1
    extState.mqBTActive = false
    pcall(function() game:GetService("RunService"):Set3dRenderingEnabled(true) end)
    if extState.cpuBlackout then pcall(function() extState.cpuBlackout:Destroy() end) end
    extState.cpuBlackout = nil
    if extState.cpuFpsPrev ~= nil then
        local capFn = setfpscap or (getgenv and getgenv().setfpscap)
        if type(capFn) == "function" then pcall(capFn, extState.cpuFpsPrev) end
        extState.cpuFpsPrev = nil
    end
    local ch = LocalPlayer.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if hrp and hrp.Anchored then pcall(function() hrp.Anchored = false end) end
    pcall(clearZonePlatform)
    pcall(stopSoulAttackNPC)
    pcall(cleanupUtility)
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    if globalEnv._SPTS_Utility_Teardown == teardownAll then
        globalEnv._SPTS_Utility_Teardown = nil
    end
end
globalEnv._SPTS_Utility_Teardown = teardownAll
