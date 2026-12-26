-- Wait for client & player data after server hops / autoexec
if not game:IsLoaded() then
    game.Loaded:Wait()
end

local AHD_PLACE_ID = 6461766546
if AHD_PLACE_ID ~= 0 and game.PlaceId ~= AHD_PLACE_ID then
    return
end

task.wait(3) -- Startup buffer for stable autoexec joins.

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Clean up any previous instance
if _G.AHD_Farm and _G.AHD_Farm.Stop then
    _G.AHD_Farm.Stop()
end

local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SAVE_FILE = "AHD_BossFarm_Config.json"

local Config = {
    Enabled = false,
    AutoQuest = true,
    AutoAwaken = true,
    AutoServerHop = true,
    AutoRebirth = true,
    AutoStats = true,
    AutoBuySpins = true,

    -- Class profile: "Voidspeed" or "Rose"
    ClassProfile = "Voidspeed",

    -- Quests
    EarthQuestAction = "GetQuest",
    SkyQuestAction = "GetAscendantQuest",
    SkyYThreshold = 5000,

    -- Hover & Combat
    HoverDistance = 10,
    AttackDelay = 0.08,
    SkillDelay = 0.12,
    AwakenRetryCooldown = 3.0,

    -- Rebirth & Stats (runs ONLY after all selected bosses are cleared)
    MinLevelAfterRebirth = 430000,
    RebirthCooldown = 4.0,
    PostRebirthForm = 10000,         -- Grace
    PostRebirthDefense = 100000,     -- Presence
    StrengthDumpInterval = 2.0,

    -- Server Hop
    HopAfterMissingSeconds = 3,
    HopWatchdogSeconds = 12,
    MinPlayerCount = 1,
}

-- Boss tables ordered highest quest -> lowest quest
local BossCatalog = {
    Earth = {
        { QuestId = 33, Label = "Shinigami",            Spawns = { "Shinigami" } },
        { QuestId = 32, Label = "Cosmic Human Monster", Spawns = { "CosmicHumanMonster" } },
        { QuestId = 31, Label = "Kayla",                Spawns = { "Kayla" } },
        { QuestId = 30, Label = "Auroris",              Spawns = { "Auroris" } },
        { QuestId = 29, Label = "Rock",                 Spawns = { "Rock" } },
        { QuestId = 28, Label = "Dark Human Monster",   Spawns = { "AwakenedHumanMonster", "DarkHumanMonster" } },
        { QuestId = 27, Label = "Platinum S.",          Spawns = { "PlatinumS" } },
        { QuestId = 26, Label = "Golden S.",            Spawns = { "GoldenS" } },
        { QuestId = 25, Label = "Human Monster",        Spawns = { "HumanMonster", "Garou" } },
        { QuestId = 24, Label = "Void Crystal",         Spawns = { "VoidCrystal" } },
        { QuestId = 23, Label = "Void",                 Spawns = { "Void" } },
        { QuestId = 21, Label = "Fendstrum",            Spawns = { "Fendstrum" } },
        { QuestId = 20, Label = "Claire",               Spawns = { "Claire" } },
        { QuestId = 19, Label = "Bahiri",               Spawns = { "Bahiri" } },
        { QuestId = 18, Label = "Psycho",               Spawns = { "Psykos" } },
        { QuestId = 17, Label = "Haired Baldy",         Spawns = { "Charanko" } },
        { QuestId = 16, Label = "Pogos",                Spawns = { "Boros" } },
        { QuestId = 15, Label = "Spike",                Spawns = { "Gouketsu" } },
        { QuestId = 14, Label = "Armored Beetle",       Spawns = { "Kabuto" } },
        { QuestId = 13, Label = "Phoenix",              Spawns = { "Phoenix" } },
        { QuestId = 12, Label = "Bug Queen",            Spawns = { "BugQueen", "MosquitoGirl" } },
        { QuestId = 11, Label = "God Of Pollution",     Spawns = { "VaccineMan" } },
        { QuestId = 10, Label = "Nimble Ninja",         Spawns = { "Sonic" } },
        { QuestId = 9,  Label = "Crowned Sea Monster",  Spawns = { "SeaKing" } },
        { QuestId = 4,  Label = "Dr. Crab",             Spawns = { "Crablante" } },
        { QuestId = 3,  Label = "Head Of Steel",        Spawns = { "Hammerhead" } },
    },
    Sky = {
        { QuestId = 24, Label = "Light Emperor",         Spawns = { "LightEmperor" } },
        { QuestId = 22, Label = "Voidspeed Sonic",       Spawns = { "VoidspeedSonic" } },
        { QuestId = 21, Label = "Evil Carrot",           Spawns = { "EvilCarrot" } },
        { QuestId = 20, Label = "Sdjkfjsdgha",           Spawns = { "Sdjkfjsdgha" } },
        { QuestId = 19, Label = "Demon Slime",           Spawns = { "DemonSlime" } },
        { QuestId = 17, Label = "Infinity Man",          Spawns = { "InfinityMan", "Gojo" } },
        { QuestId = 16, Label = "King of Curses",        Spawns = { "CursedKing" } },
        { QuestId = 14, Label = "Atomic Samurai",        Spawns = { "AtomicSamurai" } },
        { QuestId = 12, Label = "Lunar Core",            Spawns = { "LunarCore" } },
        { QuestId = 10, Label = "Raijin",                Spawns = { "Raijin" } },
        { QuestId = 8,  Label = "Divine Knight Captain", Spawns = { "DivineKnightCaptain" } },
        { QuestId = 4,  Label = "Sylph Queen",           Spawns = { "SylphQueen" } },
        { QuestId = 2,  Label = "Skyroach King",         Spawns = { "SkyroachKing" } },
    },
}

local SelectedBosses = {}
local ValidBossKeys = {}
local AllBossEntries = {}

for realm, list in pairs(BossCatalog) do
    for _, entry in ipairs(list) do
        entry.Realm = realm
        entry.Key = realm .. ":" .. tostring(entry.QuestId)
        ValidBossKeys[entry.Key] = true
        table.insert(AllBossEntries, entry)
    end
end

table.sort(AllBossEntries, function(a, b)
    if a.QuestId ~= b.QuestId then
        return a.QuestId > b.QuestId
    end
    return a.Realm == "Sky" and b.Realm == "Earth"
end)

local UI = {
    Gui = nil,
    ActiveTab = "Earth",
    StatusLabel = nil,
    InfoLabel = nil,
    RowRefs = {},
}

-- =========================================================
-- Persistence
-- =========================================================
local function saveSettings()
    if typeof(writefile) ~= "function" then return end
    local payload = {
        Enabled = Config.Enabled,
        AutoAwaken = Config.AutoAwaken,
        AutoServerHop = Config.AutoServerHop,
        AutoRebirth = Config.AutoRebirth,
        AutoStats = Config.AutoStats,
        ClassProfile = Config.ClassProfile,
        ActiveTab = UI.ActiveTab,
        SelectedBosses = SelectedBosses,
    }
    pcall(function()
        writefile(SAVE_FILE, HttpService:JSONEncode(payload))
    end)
end

local function loadSettings()
    if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return end
    local existsOk, exists = pcall(isfile, SAVE_FILE)
    if not (existsOk and exists) then return end

    local readOk, raw = pcall(readfile, SAVE_FILE)
    if not (readOk and raw and #raw > 0) then return end

    local decOk, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not (decOk and typeof(data) == "table") then return end

    if typeof(data.Enabled) == "boolean" then Config.Enabled = data.Enabled end
    if typeof(data.AutoAwaken) == "boolean" then Config.AutoAwaken = data.AutoAwaken end
    if typeof(data.AutoServerHop) == "boolean" then Config.AutoServerHop = data.AutoServerHop end
    if typeof(data.AutoRebirth) == "boolean" then Config.AutoRebirth = data.AutoRebirth end
    if typeof(data.AutoStats) == "boolean" then Config.AutoStats = data.AutoStats end
    if data.ClassProfile == "Voidspeed" or data.ClassProfile == "Rose" then
        Config.ClassProfile = data.ClassProfile
    end
    if data.ActiveTab == "Earth" or data.ActiveTab == "Sky" then
        UI.ActiveTab = data.ActiveTab
    end

    if typeof(data.SelectedBosses) == "table" then
        for k, v in pairs(data.SelectedBosses) do
            if ValidBossKeys[k] and v == true then
                SelectedBosses[k] = true
            end
        end
    end
end

loadSettings()

do
    local deadline = os.clock() + 15
    while LocalPlayer:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
        task.wait(0.2)
    end
end

local Net = ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Net")
local Remotes = {
    Quest = Net:WaitForChild("RE/Quest"),
    Combat = Net:WaitForChild("RE/CombatEvent"),
    MousePos = Net:WaitForChild("RE/UpdateMousePosition"),
    Ascend = Net:WaitForChild("RE/Ascend"),
    UpgradeStat = Net:WaitForChild("RE/UpgradeAscendantStat"),
    Rebirth = Net:WaitForChild("RE/AscendantRebirth"),
    PurchaseSpin = Net:WaitForChild("RE/PurchaseAscendantSpin"),
}

local ClassSkills = {
    Voidspeed = {
        AwakenRemoteArg = "VoidspeedAttack6",
        Skills = {
            { Name = "VoidspeedAttack3", ArgType = "line" }, -- F (highest dmg)
            { Name = "VoidspeedAttack1", ArgType = "pos" },  -- E
            { Name = "VoidspeedAttack2", ArgType = "pos" },  -- R
        },
    },
    Rose = {
        AwakenRemoteArg = "RoseAttack6",
        Skills = {
            { Name = "RoseAttack5", ArgType = "pos" },
            { Name = "RoseAttack1", ArgType = "dir" },
            { Name = "RoseAttack2", ArgType = "pos" },
            { Name = "RoseAttack3", ArgType = "dir" },
        },
    },
}

local State = {
    Running = true,
    Hopping = false,
    HopStartedAt = 0,
    CurrentTarget = nil,
    CurrentEntry = nil,
    MissingSince = nil,
    LastAwakenAttempt = 0,
    LastSkillTime = 0,
    LastRebirthAttempt = 0,
    LastStrengthDump = 0,
    SkillIndex = 1,
    PunchLeft = true,
    VisitedJobs = { [game.JobId] = true },
    Connections = {},
    StatusText = Config.Enabled and "Loaded saved config — farming..." or "Idle — select bosses and toggle Farm ON",
}

-- =========================================================
-- Core Helpers
-- =========================================================
local function setStatus(text)
    State.StatusText = text
    if UI.StatusLabel then
        UI.StatusLabel.Text = text
    end
end

local function getSpawnsFolder()
    return workspace:FindFirstChild("Spawns")
end

local function getCharacterParts()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then
        return nil
    end
    return char, hrp, hum
end

local function isMobAlive(model)
    if not model or not model:IsA("Model") or not model.Parent then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
    return hum ~= nil and hrp ~= nil and hum.Health > 0
end

local function getCurrentRealm(hrp)
    if not hrp then
        local _, h = getCharacterParts()
        hrp = h
    end
    if not hrp then return "Unknown" end
    return (hrp.Position.Y >= Config.SkyYThreshold) and "Sky" or "Earth"
end

local function ensureRealm(targetRealm)
    local _, hrp = getCharacterParts()
    if not hrp then return false end
    if getCurrentRealm(hrp) == targetRealm then
        return true
    end

    setStatus("Switching realm -> " .. targetRealm .. "...")
    Remotes.Ascend:FireServer()

    local deadline = os.clock() + 3.0
    while State.Running and os.clock() < deadline do
        local _, liveHrp = getCharacterParts()
        if liveHrp and getCurrentRealm(liveHrp) == targetRealm then
            task.wait(0.15)
            return true
        end
        task.wait(0.1)
    end

    local _, finalHrp = getCharacterParts()
    return finalHrp ~= nil and getCurrentRealm(finalHrp) == targetRealm
end

local function readLevelProgress()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil, nil end
    local gui = pg:FindFirstChild("AscendantRebirthGui")
    local frame = gui and gui:FindFirstChild("Frame")
    local prog = frame and frame:FindFirstChild("ProgressFrame")
    local lbl = prog and prog:FindFirstChild("LevelText")
    if not (lbl and lbl:IsA("TextLabel")) then return nil, nil end

    local curStr, reqStr = string.match(lbl.Text, "([%d,]+)%s*/%s*([%d,]+)")
    if not curStr or not reqStr then return nil, nil end

    local cur = tonumber((curStr:gsub(",", "")))
    local req = tonumber((reqStr:gsub(",", "")))
    return cur, req
end

local function dumpAllStrength()
    if not Config.AutoStats then return end
    local chunks = { 500000, 100000, 25000, 10000, 2500, 1000, 250, 100, 25, 10, 1 }
    for _, amt in ipairs(chunks) do
        Remotes.UpgradeStat:FireServer("Authority", amt)
    end
end

local function allocatePostRebirthStats()
    if not Config.AutoStats then return end
    setStatus("Allocating post-rebirth stats (10k Form, 100k Def, rest Str)...")
    Remotes.UpgradeStat:FireServer("Grace", Config.PostRebirthForm)
    task.wait(0.15)
    Remotes.UpgradeStat:FireServer("Presence", Config.PostRebirthDefense)
    task.wait(0.15)
    dumpAllStrength()
end

local function getSpinButtonText()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local lbl = pg
        and pg:FindFirstChild("GameGui")
        and pg.GameGui:FindFirstChild("MenuContainer")
        and pg.GameGui.MenuContainer:FindFirstChild("ClassMenu")
        and pg.GameGui.MenuContainer.ClassMenu:FindFirstChild("SpinButtons")
        and pg.GameGui.MenuContainer.ClassMenu.SpinButtons:FindFirstChild("SpinButton")
        and pg.GameGui.MenuContainer.ClassMenu.SpinButtons.SpinButton:FindFirstChild("GradientButtonLabel")
    return lbl and lbl.Text or nil
end

local function runPostBossRebirthWindow()
    if not Config.AutoRebirth then return false end
    local now = os.clock()
    if now - State.LastRebirthAttempt < Config.RebirthCooldown then return false end

    local curLvl, reqLvl = readLevelProgress()
    if not curLvl or not reqLvl or reqLvl <= 0 then return false end

    if (curLvl - reqLvl) < Config.MinLevelAfterRebirth then
        return false
    end

    State.LastRebirthAttempt = now

    if Config.AutoBuySpins then
        ensureRealm("Sky")
        task.wait(0.25)

        local beforeText = getSpinButtonText()
        Remotes.PurchaseSpin:FireServer(true)

        local deadline = os.clock() + 2.5
        while os.clock() < deadline do
            local afterText = getSpinButtonText()
            if beforeText and afterText and afterText ~= beforeText then
                break
            end
            task.wait(0.1)
        end
        task.wait(0.25)
    end

    setStatus(string.format("Post-boss rebirth (Lvl %d -> %d)...", curLvl, curLvl - reqLvl))
    Remotes.Rebirth:FireServer()
    task.wait(0.7)
    allocatePostRebirthStats()
    task.wait(0.25)

    if not Config.AutoServerHop then
        local _, _, hum = getCharacterParts()
        if hum and hum.Health < hum.MaxHealth * 0.6 then
            setStatus("Resetting character to restore full HP...")
            hum.Health = 0
            task.wait(1.5)
        end
    end

    return true
end

local function maintainStats()
    if not Config.AutoStats then return end
    local now = os.clock()
    if now - State.LastStrengthDump < Config.StrengthDumpInterval then return end
    State.LastStrengthDump = now

    local maxForm = LocalPlayer:GetAttribute("MaxFormTime")
    if typeof(maxForm) == "number" and maxForm <= 65 then
        allocatePostRebirthStats()
    else
        dumpAllStrength()
    end
end

-- =========================================================
-- Boss & Quest Logic
-- =========================================================
local function findBossForEntry(entry, hrp)
    local spawns = getSpawnsFolder()
    if not spawns then return nil end

    local closest = nil
    local closestDist = math.huge

    for _, spawnName in ipairs(entry.Spawns) do
        local group = spawns:FindFirstChild(spawnName)
        if group then
            for _, obj in ipairs(group:GetChildren()) do
                if isMobAlive(obj) then
                    local mobHrp = obj:FindFirstChild("HumanoidRootPart")
                    if mobHrp then
                        if not hrp then
                            return obj
                        end
                        local dist = (mobHrp.Position - hrp.Position).Magnitude
                        if dist < closestDist then
                            closestDist = dist
                            closest = obj
                        end
                    end
                end
            end
        end
    end

    return closest
end

local function hasAnySelectedBoss()
    for _, v in pairs(SelectedBosses) do
        if v then return true end
    end
    return false
end

local function pickNextSpawnedBoss(hrp)
    for _, entry in ipairs(AllBossEntries) do
        if SelectedBosses[entry.Key] then
            local model = findBossForEntry(entry, hrp)
            if model then
                return entry, model
            end
        end
    end
    return nil, nil
end

local function hasExactQuest(entry)
    local qFolder = LocalPlayer:FindFirstChild("Quest")
    if not qFolder then return false end
    local num = qFolder:FindFirstChild("Number")
    local target = qFolder:FindFirstChild("Target")
    local prog = qFolder:FindFirstChild("Progress")
    local goal = qFolder:FindFirstChild("Goal")
    if not (num and target and prog and goal) then return false end
    if num.Value ~= entry.QuestId or prog.Value >= goal.Value then
        return false
    end

    local tLower = string.lower(tostring(target.Value))
    if tLower == string.lower(entry.Label) then
        return true
    end
    for _, sp in ipairs(entry.Spawns) do
        if tLower == string.lower(sp) then
            return true
        end
    end
    return false
end

local function acceptQuestForEntry(entry)
    if not Config.AutoQuest or not entry then return end
    if hasExactQuest(entry) then return end

    ensureRealm(entry.Realm)

    local action = (entry.Realm == "Sky") and Config.SkyQuestAction or Config.EarthQuestAction
    Remotes.Quest:FireServer(action, entry.QuestId)
    task.wait(0.15)
end

-- =========================================================
-- Awakening & Combat
-- =========================================================
local function isAwakened(char)
    if not char then return false end
    local formAttr = LocalPlayer:GetAttribute("Form")
    if typeof(formAttr) == "string" and #formAttr > 0 then
        return true
    end
    return char:FindFirstChild("FormParticle") ~= nil
        or char:FindFirstChild("RoseHair") ~= nil
end

local function ensureAwakened(char)
    if not Config.AutoAwaken or isAwakened(char) then return end
    local now = os.clock()
    if now - State.LastAwakenAttempt < Config.AwakenRetryCooldown then return end
    State.LastAwakenAttempt = now

    local profile = ClassSkills[Config.ClassProfile]
    if profile and profile.AwakenRemoteArg then
        Remotes.Combat:FireServer(profile.AwakenRemoteArg)
    end
end

local function performAttack(hrp, target)
    local hand = State.PunchLeft and "Left" or "Right"
    State.PunchLeft = not State.PunchLeft
    Remotes.Combat:FireServer("Punch", hand, hrp.CFrame)
    Remotes.Combat:FireServer("PunchHit", { target })
end

local function spamSkills(hrp, targetHrp)
    local now = os.clock()
    if now - State.LastSkillTime < Config.SkillDelay then return end
    State.LastSkillTime = now

    local targetPos = targetHrp.Position
    Remotes.MousePos:FireServer(targetPos)

    local profile = ClassSkills[Config.ClassProfile]
    if not (profile and profile.Skills and #profile.Skills > 0) then return end

    local skill = profile.Skills[State.SkillIndex]
    State.SkillIndex = (State.SkillIndex % #profile.Skills) + 1

    if skill.ArgType == "line" then
        local p1 = targetPos - Vector3.new(6, 0, 0)
        local p2 = targetPos + Vector3.new(6, 0, 0)
        Remotes.Combat:FireServer(skill.Name, p1, p2)
    elseif skill.ArgType == "dir" then
        local delta = targetPos - hrp.Position
        local dir = delta.Magnitude > 0.001 and delta.Unit or Vector3.new(0, 1, 0)
        Remotes.Combat:FireServer(skill.Name, dir)
    else
        Remotes.Combat:FireServer(skill.Name, targetPos)
    end
end

-- =========================================================
-- Server Hop (Hardened: Cached List + Active Retry + Native Fallback)
-- =========================================================
State.ServerCache = State.ServerCache or {}
State.TeleportFailed = false
State.HopSortOrder = "Asc"

local function fetchServerCandidates(placeId)
    local preferred = {}
    local fallback = {}
    local cursor = ""

    -- Fetch up to 2 pages max per refresh to avoid HTTP 429 rate limits
    for _ = 1, 2 do
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100%s",
            placeId,
            State.HopSortOrder,
            cursor ~= "" and ("&cursor=" .. HttpService:UrlEncode(cursor)) or ""
        )

        local ok, raw = pcall(function()
            return game:HttpGet(url)
        end)
        if not (ok and raw and #raw > 0) then
            break
        end

        local decOk, data = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if not (decOk and data and typeof(data.data) == "table") then
            break
        end

        for _, srv in ipairs(data.data) do
            if srv.id
                and srv.id ~= game.JobId
                and not State.VisitedJobs[srv.id]
                and typeof(srv.playing) == "number"
                and typeof(srv.maxPlayers) == "number"
                and srv.playing >= (Config.MinPlayerCount or 1)
                and srv.playing < srv.maxPlayers
            then
                -- Prefer servers with at least 2 free slots so they don't fill mid-teleport
                if srv.playing <= (srv.maxPlayers - 2) then
                    table.insert(preferred, srv.id)
                else
                    table.insert(fallback, srv.id)
                end
            end
        end

        if #preferred >= 10 or not (data.nextPageCursor and data.nextPageCursor ~= "") then
            break
        end
        cursor = data.nextPageCursor
        task.wait(0.25)
    end

    -- Flip sort order next refresh so we don't keep getting the same stale low-pop servers
    State.HopSortOrder = (State.HopSortOrder == "Asc") and "Desc" or "Asc"

    return (#preferred > 0) and preferred or fallback
end

local function waitForTeleportResult(timeoutSec)
    local deadline = os.clock() + timeoutSec
    while State.Running and State.Hopping and os.clock() < deadline do
        if State.TeleportFailed then
            return false
        end
        task.wait(0.2)
    end
    -- If we're still executing here, we never left the server
    return false
end

local function prepareForTeleport()
    -- Disconnect only runtime listeners owned by this instance. The teleport
    -- failure listener is kept separately so it can observe this hop.
    for _, conn in ipairs(State.Connections) do
        if conn.Connected then
            pcall(function() conn:Disconnect() end)
        end
    end
    table.clear(State.Connections)

    if UI.Gui then
        pcall(function() UI.Gui:Destroy() end)
        UI.Gui = nil
    end
end

local buildUI, connectRuntimeHooks

local function serverHop()
    if State.Hopping then return end
    State.Hopping = true
    State.HopStartedAt = os.clock()
    State.CurrentTarget = nil
    State.CurrentEntry = nil

    if typeof(saveSettings) == "function" then saveSettings() end

    local placeId = game.PlaceId
    local maxDirectAttempts = 3

    -- Prepare exactly once before the retry loop. Preparing inside every
    -- attempt disconnects the runtime and adds a 0.4s stall to every retry.
    prepareForTeleport()
    task.wait(0.4)

    for attempt = 1, maxDirectAttempts do
        if not (State.Running and State.Hopping) then
            break
        end

        -- Refill cache only when empty
        if #State.ServerCache == 0 then
            setStatus(string.format("Fetching servers (try %d/%d)...", attempt, maxDirectAttempts))
            State.ServerCache = fetchServerCandidates(placeId)
            if #State.ServerCache == 0 then
                -- Reset visited list once and retry if we exhausted all servers
                State.VisitedJobs = { [game.JobId] = true }
                task.wait(1.0)
                State.ServerCache = fetchServerCandidates(placeId)
            end
        end

        if #State.ServerCache == 0 then
            break -- API rate-limited or empty -> go straight to native Teleport fallback
        end

        local idx = math.random(1, #State.ServerCache)
        local chosen = table.remove(State.ServerCache, idx)
        State.VisitedJobs[chosen] = true
        State.TeleportFailed = false

        setStatus(string.format("Hopping (%d/%d)...", attempt, maxDirectAttempts))
        local tpOk, tpErr = pcall(TeleportService.TeleportToPlaceInstance,
            TeleportService, placeId, chosen, LocalPlayer)

        if tpOk then
            -- Actively wait up to 6s; wakes immediately on TeleportInitFailed
            waitForTeleportResult(6.0)
        else
            warn("[AHD_Farm] TeleportToPlaceInstance error:", tpErr)
        end
    end

    -- Fallback: native Teleport (bypasses public server list API / 429 limits)
    if State.Running and State.Hopping then
        State.TeleportFailed = false
        setStatus("Direct hop stalled — using fallback Teleport...")
        pcall(function()
            TeleportService:Teleport(placeId, LocalPlayer)
        end)
        waitForTeleportResult(8.0)
    end

    -- Hard release: rebuild UI and runtime hooks in-place so the farm resumes.
    if State.Running then
        State.Hopping = false
        State.MissingSince = nil
        buildUI()
        connectRuntimeHooks()
        setStatus("Hop failed — resumed farm")
    end
end

local teleportInitFailedConnection = TeleportService.TeleportInitFailed:Connect(function(player, result, errMsg)
    if player ~= LocalPlayer or not State.Running then return end
    State.TeleportFailed = true
    warn("[AHD_Farm] TeleportInitFailed:", tostring(result), tostring(errMsg))
end)


-- =========================================================
-- UI Construction
-- =========================================================
local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local ok, core = pcall(function() return game:GetService("CoreGui") end)
    if ok and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local Colors = {
    Bg = Color3.fromRGB(20, 22, 28),
    Panel = Color3.fromRGB(28, 31, 40),
    Row = Color3.fromRGB(34, 38, 49),
    RowSelected = Color3.fromRGB(38, 92, 62),
    Accent = Color3.fromRGB(82, 114, 245),
    Off = Color3.fromRGB(58, 62, 74),
    Danger = Color3.fromRGB(178, 56, 62),
    Text = Color3.fromRGB(238, 240, 246),
    Muted = Color3.fromRGB(148, 154, 170),
    Up = Color3.fromRGB(72, 214, 128),
}

local function addCorner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 6)
    c.Parent = inst
end

buildUI = function()
    local sg = Instance.new("ScreenGui")
    sg.Name = "AHD_BossFarm_UI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = getGuiParent()
    UI.Gui = sg

    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 355, 0, 495)
    main.Position = UDim2.new(0, 24, 0.5, -247)
    main.BackgroundColor3 = Colors.Bg
    main.BorderSizePixel = 0
    main.Parent = sg
    addCorner(main, 8)

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(50, 56, 72)
    stroke.Thickness = 1
    stroke.Parent = main

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 34)
    header.BackgroundColor3 = Colors.Panel
    header.BorderSizePixel = 0
    header.Parent = main
    addCorner(header, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(0, 130, 1, 0)
    title.Position = UDim2.new(0, 10, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "AHD Boss Farm"
    title.TextColor3 = Colors.Text
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local classBtn = Instance.new("TextButton")
    classBtn.Size = UDim2.new(0, 118, 0, 22)
    classBtn.Position = UDim2.new(1, -184, 0.5, -11)
    classBtn.BackgroundColor3 = Colors.Row
    classBtn.TextColor3 = Colors.Text
    classBtn.Font = Enum.Font.GothamSemibold
    classBtn.TextSize = 11
    classBtn.Text = "Class: " .. Config.ClassProfile
    classBtn.Parent = header
    addCorner(classBtn, 4)
    classBtn.MouseButton1Click:Connect(function()
        Config.ClassProfile = (Config.ClassProfile == "Voidspeed") and "Rose" or "Voidspeed"
        State.SkillIndex = 1
        classBtn.Text = "Class: " .. Config.ClassProfile
        saveSettings()
    end)

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 26, 0, 22)
    minBtn.Position = UDim2.new(1, -60, 0.5, -11)
    minBtn.BackgroundColor3 = Colors.Off
    minBtn.Text = "-"
    minBtn.TextColor3 = Colors.Text
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 14
    minBtn.Parent = header
    addCorner(minBtn, 4)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 26, 0, 22)
    closeBtn.Position = UDim2.new(1, -30, 0.5, -11)
    closeBtn.BackgroundColor3 = Colors.Danger
    closeBtn.Text = "X"
    closeBtn.TextColor3 = Colors.Text
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 12
    closeBtn.Parent = header
    addCorner(closeBtn, 4)

    local dragging, dragStart, startPos = false, nil, nil
    table.insert(State.Connections, header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end))
    table.insert(State.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))
    table.insert(State.Connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end))

    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, -16, 1, -42)
    body.Position = UDim2.new(0, 8, 0, 38)
    body.BackgroundTransparency = 1
    body.Parent = main

    local minimized = false
    minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        body.Visible = not minimized
        main.Size = minimized and UDim2.new(0, 355, 0, 34) or UDim2.new(0, 355, 0, 495)
        minBtn.Text = minimized and "+" or "-"
    end)

    closeBtn.MouseButton1Click:Connect(function()
        if _G.AHD_Farm and _G.AHD_Farm.Stop then
            _G.AHD_Farm.Stop()
        end
    end)

    local function makeToggle(parent, text, xScale, widthScale, initial, onToggle)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(widthScale, -4, 1, 0)
        btn.Position = UDim2.new(xScale, 2, 0, 0)
        btn.BackgroundColor3 = initial and Colors.Accent or Colors.Off
        btn.TextColor3 = Colors.Text
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 11
        btn.Text = text .. (initial and ": ON" or ": OFF")
        btn.Parent = parent
        addCorner(btn, 5)

        local val = initial
        btn.MouseButton1Click:Connect(function()
            val = not val
            btn.BackgroundColor3 = val and Colors.Accent or Colors.Off
            btn.Text = text .. (val and ": ON" or ": OFF")
            onToggle(val)
            saveSettings()
        end)
        return btn
    end

    -- Toggle Row 1: Farm / Awaken / AutoHop
    local toggleRow1 = Instance.new("Frame")
    toggleRow1.Size = UDim2.new(1, 0, 0, 26)
    toggleRow1.BackgroundTransparency = 1
    toggleRow1.Parent = body

    makeToggle(toggleRow1, "Farm", 0, 0.34, Config.Enabled, function(v)
        Config.Enabled = v
        State.Hopping = false
        State.MissingSince = nil
        if not v then
            State.CurrentTarget = nil
            State.CurrentEntry = nil
            setStatus("Paused")
        else
            setStatus("Starting...")
        end
    end)
    makeToggle(toggleRow1, "Awaken", 0.34, 0.33, Config.AutoAwaken, function(v)
        Config.AutoAwaken = v
    end)
    makeToggle(toggleRow1, "AutoHop", 0.67, 0.33, Config.AutoServerHop, function(v)
        Config.AutoServerHop = v
        State.MissingSince = nil
    end)

    -- Toggle Row 2: Reb>430k (Post-Boss) / Stats
    local toggleRow2 = Instance.new("Frame")
    toggleRow2.Size = UDim2.new(1, 0, 0, 26)
    toggleRow2.Position = UDim2.new(0, 0, 0, 30)
    toggleRow2.BackgroundTransparency = 1
    toggleRow2.Parent = body

    makeToggle(toggleRow2, "Reb>430k (Post)", 0, 0.5, Config.AutoRebirth, function(v)
        Config.AutoRebirth = v
    end)
    makeToggle(toggleRow2, "Auto Stats", 0.5, 0.5, Config.AutoStats, function(v)
        Config.AutoStats = v
    end)

    -- Live Info Bar
    local info = Instance.new("TextLabel")
    info.Size = UDim2.new(1, 0, 0, 20)
    info.Position = UDim2.new(0, 0, 0, 62)
    info.BackgroundColor3 = Colors.Panel
    info.TextColor3 = Colors.Text
    info.Font = Enum.Font.GothamMedium
    info.TextSize = 11
    info.Text = "Realm: ... | Level: ..."
    info.Parent = body
    addCorner(info, 4)
    UI.InfoLabel = info

    -- Status Bar
    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, 0, 0, 22)
    status.Position = UDim2.new(0, 0, 0, 86)
    status.BackgroundColor3 = Colors.Panel
    status.TextColor3 = Colors.Muted
    status.Font = Enum.Font.Gotham
    status.TextSize = 11
    status.Text = State.StatusText
    status.TextTruncate = Enum.TextTruncate.AtEnd
    status.Parent = body
    addCorner(status, 4)
    UI.StatusLabel = status

    -- Realm Tabs
    local tabRow = Instance.new("Frame")
    tabRow.Size = UDim2.new(1, 0, 0, 28)
    tabRow.Position = UDim2.new(0, 0, 0, 114)
    tabRow.BackgroundTransparency = 1
    tabRow.Parent = body

    local earthTab = Instance.new("TextButton")
    earthTab.Size = UDim2.new(0.5, -3, 1, 0)
    earthTab.Position = UDim2.new(0, 0, 0, 0)
    earthTab.BackgroundColor3 = Colors.Accent
    earthTab.TextColor3 = Colors.Text
    earthTab.Font = Enum.Font.GothamBold
    earthTab.TextSize = 12
    earthTab.Text = "Earth Bosses (33→3)"
    earthTab.Parent = tabRow
    addCorner(earthTab, 5)

    local skyTab = Instance.new("TextButton")
    skyTab.Size = UDim2.new(0.5, -3, 1, 0)
    skyTab.Position = UDim2.new(0.5, 3, 0, 0)
    skyTab.BackgroundColor3 = Colors.Off
    skyTab.TextColor3 = Colors.Text
    skyTab.Font = Enum.Font.GothamBold
    skyTab.TextSize = 12
    skyTab.Text = "Sky / Ascended (24→2)"
    skyTab.Parent = tabRow
    addCorner(skyTab, 5)

    -- Quick actions
    local actRow = Instance.new("Frame")
    actRow.Size = UDim2.new(1, 0, 0, 24)
    actRow.Position = UDim2.new(0, 0, 0, 148)
    actRow.BackgroundTransparency = 1
    actRow.Parent = body

    local function makeActionBtn(text, xScale, widthScale, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(widthScale, -4, 1, 0)
        b.Position = UDim2.new(xScale, 2, 0, 0)
        b.BackgroundColor3 = Colors.Panel
        b.TextColor3 = Colors.Text
        b.Font = Enum.Font.Gotham
        b.TextSize = 11
        b.Text = text
        b.Parent = actRow
        addCorner(b, 4)
        b.MouseButton1Click:Connect(callback)
        return b
    end

    -- Boss Scroll List
    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, 0, 1, -178)
    scroll.Position = UDim2.new(0, 0, 0, 178)
    scroll.BackgroundColor3 = Colors.Panel
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 5
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.Parent = body
    addCorner(scroll, 6)

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 4)
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Parent = scroll

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 6)
    pad.PaddingLeft = UDim.new(0, 6)
    pad.PaddingRight = UDim.new(0, 6)
    pad.Parent = scroll

    local function renderTab(realm, shouldSave)
        UI.ActiveTab = realm
        earthTab.BackgroundColor3 = (realm == "Earth") and Colors.Accent or Colors.Off
        skyTab.BackgroundColor3 = (realm == "Sky") and Colors.Accent or Colors.Off

        for _, child in ipairs(scroll:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end
        table.clear(UI.RowRefs)

        for idx, entry in ipairs(BossCatalog[realm]) do
            local row = Instance.new("TextButton")
            row.Name = entry.Key
            row.LayoutOrder = idx
            row.Size = UDim2.new(1, -6, 0, 28)
            row.BackgroundColor3 = SelectedBosses[entry.Key] and Colors.RowSelected or Colors.Row
            row.Text = ""
            row.AutoButtonColor = false
            row.Parent = scroll
            addCorner(row, 5)

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, -54, 1, 0)
            lbl.Position = UDim2.new(0, 8, 0, 0)
            lbl.BackgroundTransparency = 1
            lbl.Text = string.format("[Q%d] %s", entry.QuestId, entry.Label)
            lbl.TextColor3 = Colors.Text
            lbl.Font = Enum.Font.GothamSemibold
            lbl.TextSize = 12
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.Parent = row

            local badge = Instance.new("TextLabel")
            badge.Size = UDim2.new(0, 40, 0, 18)
            badge.Position = UDim2.new(1, -46, 0.5, -9)
            badge.BackgroundTransparency = 1
            badge.Font = Enum.Font.GothamBold
            badge.TextSize = 10
            badge.Text = findBossForEntry(entry, nil) and "UP" or "---"
            badge.TextColor3 = (badge.Text == "UP") and Colors.Up or Colors.Muted
            badge.Parent = row

            UI.RowRefs[entry.Key] = { Button = row, Badge = badge, Entry = entry }

            row.MouseButton1Click:Connect(function()
                SelectedBosses[entry.Key] = not SelectedBosses[entry.Key]
                row.BackgroundColor3 = SelectedBosses[entry.Key] and Colors.RowSelected or Colors.Row
                saveSettings()
            end)
        end

        if shouldSave then
            saveSettings()
        end
    end

    earthTab.MouseButton1Click:Connect(function() renderTab("Earth", true) end)
    skyTab.MouseButton1Click:Connect(function() renderTab("Sky", true) end)

    makeActionBtn("Select All", 0, 0.34, function()
        for _, entry in ipairs(BossCatalog[UI.ActiveTab]) do
            SelectedBosses[entry.Key] = true
            local ref = UI.RowRefs[entry.Key]
            if ref then ref.Button.BackgroundColor3 = Colors.RowSelected end
        end
        saveSettings()
    end)

    makeActionBtn("Clear Tab", 0.34, 0.33, function()
        for _, entry in ipairs(BossCatalog[UI.ActiveTab]) do
            SelectedBosses[entry.Key] = false
            local ref = UI.RowRefs[entry.Key]
            if ref then ref.Button.BackgroundColor3 = Colors.Row end
        end
        saveSettings()
    end)

    makeActionBtn("Hop Now", 0.67, 0.33, function()
        State.Hopping = false
        task.spawn(serverHop)
    end)

    renderTab(UI.ActiveTab, false)
end

buildUI()

-- Periodic UI refresh
task.spawn(function()
    while State.Running do
        pcall(function()
            for _, ref in pairs(UI.RowRefs) do
                if ref.Badge and ref.Badge.Parent then
                    local alive = findBossForEntry(ref.Entry, nil) ~= nil
                    ref.Badge.Text = alive and "UP" or "---"
                    ref.Badge.TextColor3 = alive and Colors.Up or Colors.Muted
                end
            end

            if UI.InfoLabel then
                local realm = getCurrentRealm(nil)
                local curLvl, reqLvl = readLevelProgress()
                if curLvl and reqLvl then
                    UI.InfoLabel.Text = string.format("Realm: %s | Lvl: %d / %d", realm, curLvl, reqLvl)
                else
                    UI.InfoLabel.Text = "Realm: " .. realm .. " | Lvl: --"
                end
            end
        end)
        task.wait(1.0)
    end
end)

connectRuntimeHooks = function()
    -- Noclip
    table.insert(State.Connections, RunService.Stepped:Connect(function()
        if not State.Running or not Config.Enabled or State.Hopping then return end
        local char = LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                part.CanCollide = false
            end
        end
    end))

    -- Hover 10 studs below boss
    table.insert(State.Connections, RunService.Heartbeat:Connect(function()
        if not State.Running or not Config.Enabled or State.Hopping then return end
        local target = State.CurrentTarget
        if not isMobAlive(target) then return end

        local _, hrp = getCharacterParts()
        if not hrp then return end

        local bossHrp = target:FindFirstChild("HumanoidRootPart")
        if not bossHrp then return end

        local targetPos = bossHrp.Position
        local hoverPos = targetPos - Vector3.new(0, Config.HoverDistance, 0)

        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = CFrame.lookAt(hoverPos, targetPos)
    end))
end

connectRuntimeHooks()

-- Main farm loop (Rebirth ONLY happens after all selected bosses are cleared)
task.spawn(function()
    while State.Running do
        local ok, err = pcall(function()
            if not Config.Enabled or State.Hopping then
                State.CurrentTarget = nil
                State.CurrentEntry = nil
                task.wait(0.25)
                return
            end

            maintainStats()

            if not hasAnySelectedBoss() then
                State.CurrentTarget = nil
                State.CurrentEntry = nil
                setStatus("No bosses selected")
                task.wait(0.3)
                return
            end

            local char, hrp = getCharacterParts()
            if not char or not hrp then
                State.CurrentTarget = nil
                State.CurrentEntry = nil
                setStatus("Waiting for character...")
                task.wait(0.5)
                return
            end

            ensureAwakened(char)

            local entry, boss = pickNextSpawnedBoss(hrp)
            if entry and boss then
                State.MissingSince = nil
                State.CurrentEntry = entry
                acceptQuestForEntry(entry)

                if not isMobAlive(boss) then
                    State.CurrentTarget = nil
                    State.CurrentEntry = nil
                    return
                end

                State.CurrentTarget = boss
                setStatus(string.format("Farming [%s Q%d] %s", entry.Realm, entry.QuestId, entry.Label))

                while State.Running
                    and Config.Enabled
                    and not State.Hopping
                    and SelectedBosses[entry.Key]
                    and isMobAlive(boss)
                do
                    local liveChar, liveHrp = getCharacterParts()
                    if not liveChar or not liveHrp then break end

                    local bossHrp = boss:FindFirstChild("HumanoidRootPart")
                    if not bossHrp then break end

                    ensureAwakened(liveChar)
                    performAttack(liveHrp, boss)
                    spamSkills(liveHrp, bossHrp)
                    task.wait(Config.AttackDelay)
                end

                State.CurrentTarget = nil
                State.CurrentEntry = nil
                maintainStats()
            else
                State.CurrentTarget = nil
                State.CurrentEntry = nil

                -- Safe Rebirth Window: all selected bosses are dead
                runPostBossRebirthWindow()

                if Config.AutoServerHop then
                    State.MissingSince = State.MissingSince or os.clock()
                    local remaining = math.max(0, math.ceil(Config.HopAfterMissingSeconds - (os.clock() - State.MissingSince)))
                    setStatus(string.format("All bosses clear — hopping in %ds", remaining))
                    if os.clock() - State.MissingSince >= Config.HopAfterMissingSeconds then
                        serverHop()
                    end
                else
                    setStatus("Waiting for selected bosses...")
                end
                task.wait(0.35)
            end
        end)

        if not ok then
            State.CurrentTarget = nil
            State.CurrentEntry = nil
            local shortErr = tostring(err):gsub("\n", " ")
            warn("[AHD_Farm] Loop error recovered:", err)
            setStatus("Err: " .. shortErr)
            task.wait(0.8)
        end
    end
end)

_G.AHD_Farm = {
    Config = Config,
    SelectedBosses = SelectedBosses,
    Save = saveSettings,
    ServerHop = serverHop,
    Stop = function()
        saveSettings()
        State.Running = false
        State.Hopping = false
        State.CurrentTarget = nil
        State.CurrentEntry = nil
        Config.Enabled = false
        if teleportInitFailedConnection and teleportInitFailedConnection.Connected then
            teleportInitFailedConnection:Disconnect()
        end
        for _, conn in ipairs(State.Connections) do
            if conn.Connected then
                conn:Disconnect()
            end
        end
        table.clear(State.Connections)
        if UI.Gui then
            UI.Gui:Destroy()
            UI.Gui = nil
        end
    end,
}
