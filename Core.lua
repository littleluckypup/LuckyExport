local addonName, LE = ...
_G.LuckyExport = LE

LE.VERSION = "1.5.8"
LE.bankOpen = false
LE.guildBankOpen = false
LE.mailOpen = false
LE.ahOpen = false
LE.lastAHQuery = 0
LE.isLoggingOut = false
LE.moneySynced = false
LE.lastKnownMoney = nil
LE.sessionName = nil
LE.sessionRealm = nil
LE.sessionSnapshotSaved = false
LE.snapshotTimer = nil

LE.ALL_INCLUDE = {
    overview = true,
    stats = true,
    buffs = true,
    gear = true,
    equipmentSets = true,
    talents = true,
    legacyTraits = true,
    riding = true,
    pvp = true,
    professions = true,
    recipes = true,
    camping = true,
    cooldowns = true,
    spells = true,
    lockouts = true,
    activeQuests = true,
    completedQuests = true,
    exploration = true,
    bags = true,
    bank = true,
    guildBank = true,
    mailbox = true,
    auctions = true,
    flightPaths = true,
    reputations = true,
    currencies = true,
    collections = true,
    wardrobe = true,
    titles = true,
    achievements = true,
    alts = true,
    altLedger = true,
    interfaceInfo = true,
}

local function BuildDefaultInclude()
    local t = {}
    for k, v in pairs(LE.ALL_INCLUDE) do
        t[k] = v
    end
    return t
end

local DEFAULT_PREFS = {
    schemaVersion = 3,
    format = "markdown", -- "markdown" or "json"
    ruleset = "",        -- Optional override via /le ruleset <Normal|PvP|RP|Hardcore>
    minimap = {
        hide = false,
        angle = 225,
    },
    include = BuildDefaultInclude(),
}

local function CopyDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

local function TrimStr(s)
    if type(s) ~= "string" then return "" end
    return s:match("^%s*(.-)%s*$") or ""
end

LE.Trim = TrimStr

function LE:SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12, r13, r14, r15, r16, r17, r18 = pcall(fn, ...)
    if ok then
        return r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12, r13, r14, r15, r16, r17, r18
    end
    return nil
end

function LE:Round1(n)
    n = tonumber(n) or 0
    return math.floor(n * 10 + 0.5) / 10
end

function LE:HasKnownSpell(spellID)
    if not spellID then return false end
    if IsPlayerSpell and self:SafeCall(IsPlayerSpell, spellID) then return true end
    if IsSpellKnown and self:SafeCall(IsSpellKnown, spellID) then return true end
    if C_SpellBook and C_SpellBook.IsSpellKnown and self:SafeCall(C_SpellBook.IsSpellKnown, spellID) then return true end
    return false
end

function LE:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff89CFF0LuckyExport|r: " .. tostring(msg))
end

function LE:GetRealmDisplay()
    if self.isLoggingOut and self.sessionRealm ~= nil then
        return self.sessionRealm
    end
    local realm = TrimStr(GetRealmName and GetRealmName() or "")
    if realm == "" and GetNormalizedRealmName then
        realm = TrimStr(GetNormalizedRealmName() or "")
    end
    if realm ~= "" then
        self.sessionRealm = realm
    elseif self.sessionRealm then
        return self.sessionRealm
    end
    return realm
end

function LE:GetRulesetDisplay()
    local prefs = self:GetPrefs()
    if prefs and type(prefs.ruleset) == "string" and TrimStr(prefs.ruleset) ~= "" then
        return TrimStr(prefs.ruleset)
    end
    if C_GameRules and C_GameRules.IsHardcoreActive and self:SafeCall(C_GameRules.IsHardcoreActive) then
        return "Hardcore"
    end
    if C_PvP and C_PvP.IsWarModeDesired and self:SafeCall(C_PvP.IsWarModeDesired) then
        return "PvP / War Mode"
    end
    return ""
end

function LE:GetPlayerNameParts()
    -- During logout teardown, never let nil/blank unit APIs downgrade the locked character identity
    if self.isLoggingOut and self.sessionName then
        return self.sessionName.first, self.sessionName.last, self.sessionName.full
    end

    local sep = (type(CHARACTERNAME_SURNAME_SEPARATOR) == "string" and CHARACTERNAME_SURNAME_SEPARATOR ~= "")
        and CHARACTERNAME_SURNAME_SEPARATOR or " "
    local realm = self:GetRealmDisplay()
    local isForever = (WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT) or (realm == "")

    local uFirst, uSecond = self:SafeCall(UnitName, "player")
    local fFirst, fSecond = nil, nil
    if UnitFullName then
        fFirst, fSecond = self:SafeCall(UnitFullName, "player")
    end

    local firstName = TrimStr(fFirst or uFirst or "")
    if firstName == "" then
        if self.sessionName then
            return self.sessionName.first, self.sessionName.last, self.sessionName.full
        end
        firstName = "Unknown"
    end

    local lastName = ""
    if isForever then
        -- On WoW: Forever, UnitFullName / UnitName return (firstName, surname) instead of (name, realm)
        lastName = TrimStr(fSecond or "")
        if lastName == "" then
            lastName = TrimStr(uSecond or "")
        end
    else
        local normRealm = TrimStr(GetNormalizedRealmName and GetNormalizedRealmName() or "")
        local cand = TrimStr(uSecond or "")
        if cand ~= "" and cand ~= realm and cand ~= normRealm then
            lastName = cand
        end
    end

    -- Fallback if client returned a combined "First Last" string in firstName
    if lastName == "" and firstName:find(" ") then
        local splitFirst, splitLast = firstName:match("^(%S+)%s+(.+)$")
        if splitFirst and splitLast then
            firstName = TrimStr(splitFirst)
            lastName = TrimStr(splitLast)
        end
    end

    -- Never downgrade a known surname to blank within the same session
    if lastName == "" and self.sessionName and self.sessionName.first == firstName and self.sessionName.last ~= "" then
        lastName = self.sessionName.last
    end

    local fullName = firstName
    if lastName ~= "" then
        fullName = firstName .. sep .. lastName
    end

    if firstName ~= "" and firstName ~= "Unknown" then
        self.sessionName = {
            first = firstName,
            last = lastName,
            full = fullName,
        }
    end

    return firstName, lastName, fullName
end

function LE:GetFullPlayerName()
    local _, _, fullName = self:GetPlayerNameParts()
    return fullName
end

function LE:GetCharKey()
    local _, _, fullName = self:GetPlayerNameParts()
    local realm = self:GetRealmDisplay()
    if realm ~= "" then
        return fullName .. "-" .. realm
    end
    return fullName
end

local function LegacyRecordMatchesPlayer(rec)
    if type(rec) ~= "table" then return false end
    local curGUID = UnitGUID and UnitGUID("player") or nil
    local savedGUID = (rec.summary and rec.summary.guid)
        or (rec.lastSnapshot and rec.lastSnapshot.overview and rec.lastSnapshot.overview.guid)
    if curGUID and savedGUID then
        return curGUID == savedGUID
    end
    local curClass = UnitClass("player")
    local curRace = UnitRace("player")
    local savedClass = (rec.summary and rec.summary.class)
        or (rec.lastSnapshot and rec.lastSnapshot.overview and rec.lastSnapshot.overview.class)
    local savedRace = (rec.summary and rec.summary.race)
        or (rec.lastSnapshot and rec.lastSnapshot.overview and rec.lastSnapshot.overview.race)
    if savedClass and curClass and savedClass ~= curClass then
        return false
    end
    if savedRace and curRace and savedRace ~= curRace then
        return false
    end
    return (savedClass ~= nil) or (savedRace ~= nil)
end

function LE:GetCharDB()
    LuckyExportDB = LuckyExportDB or {}
    LuckyExportDB.chars = LuckyExportDB.chars or {}
    local firstName, lastName, _ = self:GetPlayerNameParts()
    local key = self:GetCharKey()

    local legacyDashKey = key .. "-"
    if not LuckyExportDB.chars[key] and LuckyExportDB.chars[legacyDashKey] then
        LuckyExportDB.chars[key] = LuckyExportDB.chars[legacyDashKey]
        LuckyExportDB.chars[legacyDashKey] = nil
    end

    -- Safe migration from pre-v1.4.2 first-name-only key (only migrates if race/class/GUID matches this character)
    if not LuckyExportDB.chars[key] and lastName ~= "" and firstName ~= "" and firstName ~= "Unknown" then
        local realm = self:GetRealmDisplay()
        local candidates = (realm ~= "")
            and { firstName .. "-" .. realm, firstName, firstName .. "-" }
            or { firstName, firstName .. "-" }
        for _, oldKey in ipairs(candidates) do
            if oldKey ~= key and LuckyExportDB.chars[oldKey] and LegacyRecordMatchesPlayer(LuckyExportDB.chars[oldKey]) then
                LuckyExportDB.chars[key] = LuckyExportDB.chars[oldKey]
                LuckyExportDB.chars[oldKey] = nil
                break
            end
        end
    end

    if not LuckyExportDB.chars[key] then
        LuckyExportDB.chars[key] = {
            recipes = {},
        }
    end
    return LuckyExportDB.chars[key]
end

function LE:GetAccountDB()
    LuckyExportDB = LuckyExportDB or {}
    LuckyExportDB.account = LuckyExportDB.account or {}
    return LuckyExportDB.account
end

function LE:GetPrefs()
    LuckyExportDB = LuckyExportDB or {}
    local oldVer = (type(LuckyExportDB.prefs) == "table") and (LuckyExportDB.prefs.schemaVersion or 1) or 0
    LuckyExportDB.prefs = CopyDefaults(DEFAULT_PREFS, LuckyExportDB.prefs)
    if oldVer > 0 and oldVer < 3 then
        for k, v in pairs(LE.ALL_INCLUDE) do
            if LuckyExportDB.prefs.include[k] == nil then
                LuckyExportDB.prefs.include[k] = v
            end
        end
        LuckyExportDB.prefs.include.completedQuests = true
        LuckyExportDB.prefs.schemaVersion = 3
    end
    return LuckyExportDB.prefs
end

-- Safely reads player money without letting PLAYER_LOGOUT or early-login 0s overwrite real gold
function LE:GetSafeMoney(allowExplicitZero)
    local db = self:GetCharDB()
    local live = (not self.isLoggingOut and GetMoney and self:SafeCall(GetMoney)) or nil
    if type(live) == "number" and live > 0 then
        self.lastKnownMoney = live
        self.moneySynced = true
        db.cachedMoney = live
        return live
    end
    if allowExplicitZero and not self.isLoggingOut and type(live) == "number" then
        self.lastKnownMoney = live
        self.moneySynced = true
        db.cachedMoney = live
        return live
    end
    if not self.isLoggingOut and self.moneySynced and type(self.lastKnownMoney) == "number" then
        return self.lastKnownMoney
    end
    if type(self.lastKnownMoney) == "number" and self.lastKnownMoney > 0 then
        return self.lastKnownMoney
    end
    if type(db.cachedMoney) == "number" and db.cachedMoney > 0 then
        return db.cachedMoney
    end
    if db.summary and type(db.summary.goldCopper) == "number" and db.summary.goldCopper > 0 then
        return db.summary.goldCopper
    end
    if db.lastSnapshot and db.lastSnapshot.overview and type(db.lastSnapshot.overview.goldCopper) == "number" and db.lastSnapshot.overview.goldCopper > 0 then
        return db.lastSnapshot.overview.goldCopper
    end
    return 0
end

function LE:FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local cop = copper % 100
    if gold > 0 then
        return string.format("%dg %ds %dc", gold, silver, cop)
    elseif silver > 0 then
        return string.format("%ds %dc", silver, cop)
    else
        return string.format("%dc", cop)
    end
end

function LE:FormatDuration(seconds)
    seconds = tonumber(seconds) or 0
    if seconds < 0 then seconds = 0 end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local mins = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return string.format("%dd %dh %dm", days, hours, mins)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, mins)
    else
        return string.format("%dm", mins)
    end
end

function LE:FormatTimePlayed(seconds)
    return self:FormatDuration(seconds)
end

function LE:FormatTimestamp(ts)
    if not ts then return "never" end
    return date("%Y-%m-%d %H:%M", ts)
end

function LE:SaveFullSnapshot()
    if not self.BuildSnapshot then return nil end
    local ok, snap = pcall(self.BuildSnapshot, self, self.ALL_INCLUDE)
    if ok and snap then
        self:GetCharDB().lastSnapshot = snap
        if not self.isLoggingOut then
            self.sessionSnapshotSaved = true
        end
        return snap
    elseif not ok then
        self:Print("|cffff5555Snapshot error:|r " .. tostring(snap))
    end
    return nil
end

function LE:ScheduleAutoSnapshot(delay)
    if self.isLoggingOut then return end
    delay = tonumber(delay) or 4

    local function RunCapture()
        LE.snapshotTimer = nil
        if LE.isLoggingOut then return end
        if InCombatLockdown and InCombatLockdown() then
            -- Retry cleanly once out of combat
            LE:ScheduleAutoSnapshot(5)
            return
        end
        LE:GetSafeMoney(false)
        if LE.UpdateAltSummary then
            pcall(LE.UpdateAltSummary, LE)
        end
        LE:SaveFullSnapshot()
    end

    if C_Timer and C_Timer.NewTimer then
        if self.snapshotTimer and self.snapshotTimer.Cancel then
            pcall(self.snapshotTimer.Cancel, self.snapshotTimer)
        end
        self.snapshotTimer = C_Timer.NewTimer(delay, RunCapture)
    elseif C_Timer and C_Timer.After then
        if not self.snapshotTimer then
            self.snapshotTimer = true
            C_Timer.After(delay, RunCapture)
        end
    end
end

function LE:RequestOwnedAuctions()
    local now = GetTime and GetTime() or 0
    if (now - (self.lastAHQuery or 0)) < 2 then return end
    self.lastAHQuery = now

    if C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then
        pcall(C_AuctionHouse.QueryOwnedAuctions, {})
    elseif GetOwnerAuctionItems then
        pcall(GetOwnerAuctionItems)
    end
end

-- Event frame for passive caching & SavedVariables persistence
local eventFrame = CreateFrame("Frame")
local function SafeRegister(frame, eventName)
    pcall(frame.RegisterEvent, frame, eventName)
end

local EVENTS = {
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_LOGOUT",
    "PLAYER_LEVEL_UP",
    "PLAYER_MONEY",
    "PLAYER_TRADE_MONEY",
    "MERCHANT_SHOW",
    "MERCHANT_CLOSED",
    "ZONE_CHANGED_NEW_AREA",
    "SKILL_LINES_CHANGED",
    "PLAYER_EQUIPMENT_CHANGED",
    "QUEST_LOG_UPDATE",
    "UPDATE_INSTANCE_INFO",
    "BANKFRAME_OPENED",
    "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED",
    "BAG_UPDATE_DELAYED",
    "GUILDBANKFRAME_OPENED",
    "GUILDBANKFRAME_CLOSED",
    "GUILDBANKBAGSLOTS_CHANGED",
    "GUILDBANK_UPDATE_TABS",
    "GUILDBANK_UPDATE_MONEY",
    "MAIL_SHOW",
    "MAIL_INBOX_UPDATE",
    "MAIL_CLOSED",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "OWNED_AUCTIONS_UPDATED",
    "AUCTION_HOUSE_AUCTION_CREATED",
    "AUCTION_OWNED_LIST_UPDATE",
    "TAXIMAP_OPENED",
    "TAXIMAP_CLOSED",
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_LIST_UPDATE",
    "TIME_PLAYED_MSG",
    "TRAIT_CONFIG_UPDATED",
    "TRAIT_TREE_CURRENCY_INFO_UPDATED",
    "ACHIEVEMENT_EARNED",
    "KNOWN_TITLES_UPDATE",
    "EQUIPMENT_SETS_CHANGED",
    "TOYS_UPDATED",
    "TRANSMOG_COLLECTION_UPDATED",
    "TRANSMOG_COLLECTION_SOURCE_ADDED",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
}

for _, ev in ipairs(EVENTS) do
    SafeRegister(eventFrame, ev)
end

local PIT = Enum and Enum.PlayerInteractionType
local BANK_INTERACTION = PIT and PIT.Banker
local GUILDBANK_INTERACTION = PIT and PIT.GuildBanker
local MAIL_INTERACTION = PIT and PIT.MailInfo
local AH_INTERACTION = PIT and PIT.Auctioneer
local TAXI_INTERACTION = PIT and PIT.TaxiMaster

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == addonName then
        LE:GetPrefs()
        LuckyExportDB.chars = LuckyExportDB.chars or {}

    elseif event == "PLAYER_LOGIN" then
        LE:GetCharDB()
        if RequestRaidInfo then
            pcall(RequestRaidInfo)
        end
        if LE.UpdateAltSummary then
            LE:UpdateAltSummary()
        end
        if LE.InitMinimapButton then
            LE:InitMinimapButton()
        end
        LE:Print("Loaded v" .. LE.VERSION .. " (" .. LE:GetFullPlayerName() .. "). Type |cff7C3AED/le|r to export, |cff7C3AED/le view|r for the in-game viewer, or |cff7C3AED/le save|r to write LuckyExport.lua.")

    elseif event == "PLAYER_ENTERING_WORLD" then
        LE.isLoggingOut = false
        LE:GetSafeMoney(false)
        if LE.UpdateAltSummary then
            LE:UpdateAltSummary()
        end
        -- Capture a clean full snapshot once the server finishes streaming gold, bags, surname & character data
        LE:ScheduleAutoSnapshot(2.5)

    elseif event == "PLAYER_MONEY" or event == "PLAYER_TRADE_MONEY" then
        if not LE.isLoggingOut then
            LE:GetSafeMoney(true)
            if LE.UpdateAltSummary then
                LE:UpdateAltSummary()
            end
            LE:ScheduleAutoSnapshot(4)
        end

    elseif event == "PLAYER_LEVEL_UP"
        or event == "ZONE_CHANGED_NEW_AREA"
        or event == "SKILL_LINES_CHANGED"
        or event == "MERCHANT_SHOW"
        or event == "MERCHANT_CLOSED" then
        if not LE.isLoggingOut then
            LE:GetSafeMoney(false)
            if LE.UpdateAltSummary then
                LE:UpdateAltSummary()
            end
            LE:ScheduleAutoSnapshot(4)
        end

    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "QUEST_LOG_UPDATE" then
        if not LE.isLoggingOut then
            LE:ScheduleAutoSnapshot(5)
        end

    elseif event == "TOYS_UPDATED" then
        if LE.CollectCollections then
            pcall(LE.CollectCollections, LE)
        end
        if LE.frame and LE.frame:IsShown() and LE.RefreshExport then
            LE:RefreshExport()
        end

    elseif event == "TRANSMOG_COLLECTION_UPDATED"
        or event == "TRANSMOG_COLLECTION_SOURCE_ADDED" then
        if LE.CollectWardrobe then
            pcall(LE.CollectWardrobe, LE)
        end
        if LE.frame and LE.frame:IsShown() and LE.RefreshExport then
            LE:RefreshExport()
        end

    elseif event == "UPDATE_INSTANCE_INFO"
        or event == "TRAIT_CONFIG_UPDATED"
        or event == "TRAIT_TREE_CURRENCY_INFO_UPDATED"
        or event == "ACHIEVEMENT_EARNED"
        or event == "KNOWN_TITLES_UPDATE"
        or event == "EQUIPMENT_SETS_CHANGED" then
        if LE.frame and LE.frame:IsShown() and LE.RefreshExport then
            LE:RefreshExport()
        end

    -- Bank caching
    elseif event == "BANKFRAME_OPENED" then
        LE.bankOpen = true
        if LE.CacheBank then LE:CacheBank() end

    elseif event == "BANKFRAME_CLOSED" then
        LE.bankOpen = false
        LE:ScheduleAutoSnapshot(2)

    -- Guild Bank caching
    elseif event == "GUILDBANKFRAME_OPENED" then
        LE.guildBankOpen = true
        if LE.CacheGuildBank then LE:CacheGuildBank() end

    elseif event == "GUILDBANKBAGSLOTS_CHANGED"
        or event == "GUILDBANK_UPDATE_TABS"
        or event == "GUILDBANK_UPDATE_MONEY" then
        if LE.guildBankOpen and LE.CacheGuildBank then
            LE:CacheGuildBank()
        end

    elseif event == "GUILDBANKFRAME_CLOSED" then
        LE.guildBankOpen = false
        LE:ScheduleAutoSnapshot(2)

    -- Mailbox caching (only allow 0-mail overwrite once MAIL_INBOX_UPDATE confirms server payload)
    elseif event == "MAIL_SHOW" then
        LE.mailOpen = true
        if LE.CacheMailbox then LE:CacheMailbox(false) end

    elseif event == "MAIL_INBOX_UPDATE" then
        if LE.mailOpen and LE.CacheMailbox then
            LE:CacheMailbox(true)
        end

    elseif event == "MAIL_CLOSED" then
        LE.mailOpen = false
        LE:ScheduleAutoSnapshot(2)

    -- Auction House caching (only allow 0-listing overwrite once OWNED_AUCTIONS_UPDATED arrives)
    elseif event == "AUCTION_HOUSE_SHOW" then
        LE.ahOpen = true
        LE:RequestOwnedAuctions()
        if LE.CacheAuctions then LE:CacheAuctions(false) end

    elseif event == "OWNED_AUCTIONS_UPDATED"
        or event == "AUCTION_HOUSE_AUCTION_CREATED"
        or event == "AUCTION_OWNED_LIST_UPDATE" then
        if LE.CacheAuctions then
            LE:CacheAuctions(true)
            if LE.frame and LE.frame:IsShown() and LE.RefreshExport then
                LE:RefreshExport()
            end
        end

    elseif event == "AUCTION_HOUSE_CLOSED" then
        LE.ahOpen = false
        LE:ScheduleAutoSnapshot(2)

    -- Flight Path caching
    elseif event == "TAXIMAP_OPENED" then
        if LE.CacheFlightPaths then LE:CacheFlightPaths() end

    elseif event == "TAXIMAP_CLOSED" then
        LE:ScheduleAutoSnapshot(2)

    -- Unified Interaction Manager hooks
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        if BANK_INTERACTION and arg1 == BANK_INTERACTION then
            LE.bankOpen = true
            if LE.CacheBank then LE:CacheBank() end
        elseif GUILDBANK_INTERACTION and arg1 == GUILDBANK_INTERACTION then
            LE.guildBankOpen = true
            if LE.CacheGuildBank then LE:CacheGuildBank() end
        elseif MAIL_INTERACTION and arg1 == MAIL_INTERACTION then
            LE.mailOpen = true
            if LE.CacheMailbox then LE:CacheMailbox(false) end
        elseif AH_INTERACTION and arg1 == AH_INTERACTION then
            LE.ahOpen = true
            LE:RequestOwnedAuctions()
            if LE.CacheAuctions then LE:CacheAuctions(false) end
        elseif TAXI_INTERACTION and arg1 == TAXI_INTERACTION then
            if LE.CacheFlightPaths then LE:CacheFlightPaths() end
        end

    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if BANK_INTERACTION and arg1 == BANK_INTERACTION then
            LE.bankOpen = false
            LE:ScheduleAutoSnapshot(2)
        elseif GUILDBANK_INTERACTION and arg1 == GUILDBANK_INTERACTION then
            LE.guildBankOpen = false
            LE:ScheduleAutoSnapshot(2)
        elseif MAIL_INTERACTION and arg1 == MAIL_INTERACTION then
            LE.mailOpen = false
            LE:ScheduleAutoSnapshot(2)
        elseif AH_INTERACTION and arg1 == AH_INTERACTION then
            LE.ahOpen = false
            LE:ScheduleAutoSnapshot(2)
        end

    elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "BAG_UPDATE_DELAYED" then
        if not LE.isLoggingOut then
            LE:GetSafeMoney(false)
            if LE.UpdateAltSummary then
                LE:UpdateAltSummary()
            end
            LE:ScheduleAutoSnapshot(5)
        end
        if LE.bankOpen and LE.CacheBank then
            LE:CacheBank()
        end

    elseif event == "TRADE_SKILL_SHOW"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED"
        or event == "TRADE_SKILL_LIST_UPDATE" then
        if LE.CacheOpenProfession then
            LE:CacheOpenProfession()
            LE:ScheduleAutoSnapshot(3)
        end

    elseif event == "TIME_PLAYED_MSG" then
        local db = LE:GetCharDB()
        db.played = {
            total = arg1,
            level = arg2,
            updatedAt = time(),
        }
        if LE.UpdateAltSummary then
            LE:UpdateAltSummary()
        end
        LE:ScheduleAutoSnapshot(2)
        if LE.frame and LE.frame:IsShown() and LE.RefreshExport then
            LE:RefreshExport()
        end
        if LE.viewerFrame and LE.viewerFrame:IsShown() and LE.RefreshViewer then
            LE:RefreshViewer(true)
        end

    elseif event == "PLAYER_LOGOUT" then
        -- Lock live money & cancel pending timer before teardown
        LE:GetSafeMoney(false)
        LE.isLoggingOut = true
        if LE.snapshotTimer and LE.snapshotTimer.Cancel then
            pcall(LE.snapshotTimer.Cancel, LE.snapshotTimer)
        end
        LE.snapshotTimer = nil

        if LE.UpdateAltSummary then
            pcall(LE.UpdateAltSummary, LE)
        end

        -- Never overwrite an existing clean snapshot with torn-down logout API reads;
        -- only write on logout if this character has no snapshot at all yet.
        local db = LE:GetCharDB()
        if not LE.sessionSnapshotSaved and not (db and db.lastSnapshot) then
            LE:SaveFullSnapshot()
        end
    end
end)

-- Slash commands
SLASH_LUCKYEXPORT1 = "/le"
SLASH_LUCKYEXPORT2 = "/luckyexport"
SlashCmdList["LUCKYEXPORT"] = function(msg)
    local rawMsg = TrimStr(msg or "")
    local cmd, rest = rawMsg:match("^(%S+)%s*(.*)$")
    cmd = (cmd or ""):lower()
    rest = TrimStr(rest or "")

    if cmd == "status" or cmd == "cache" then
        local db = LE:GetCharDB()
        local bankText = db.bank and ("cached " .. LE:FormatTimestamp(db.bank.updatedAt)) or "not cached yet (open bank once)"
        local gbText = db.guildBank and (string.format("%d tab(s), %s, cached %s", #(db.guildBank.tabs or {}), db.guildBank.money or "0c", LE:FormatTimestamp(db.guildBank.updatedAt))) or "not cached yet (open guild bank once)"
        local mailText = db.mailbox and (string.format("%d mail(s), cached %s", db.mailbox.mailCount or 0, LE:FormatTimestamp(db.mailbox.updatedAt))) or "not cached yet (open mailbox once)"
        local ahText = db.auctions and (string.format("%d active / %d sold, cached %s", db.auctions.activeCount or 0, db.auctions.soldCount or 0, LE:FormatTimestamp(db.auctions.updatedAt))) or "not cached yet (open AH once)"
        local fpCount = 0
        if db.flightPaths and db.flightPaths.continents then
            for _, nodes in pairs(db.flightPaths.continents) do
                for nName, known in pairs(nodes) do
                    if known and not tostring(nName):lower():find("^zzold") then
                        fpCount = fpCount + 1
                    end
                end
            end
        end
        local fpText = fpCount > 0 and (fpCount .. " node(s) cached") or "none cached yet (talk to a Flight Master)"
        local profNames = {}
        for pName, pData in pairs(db.recipes or {}) do
            table.insert(profNames, string.format("%s (%d)", pName, #(pData.recipes or {})))
        end
        table.sort(profNames)
        local profText = (#profNames > 0) and table.concat(profNames, ", ") or "none cached yet (open profession windows once)"
        local altCount = 0
        for _ in pairs(LuckyExportDB.chars or {}) do altCount = altCount + 1 end

        LE:Print("Bank: " .. bankText)
        LE:Print("Guild Bank: " .. gbText)
        LE:Print("Mailbox: " .. mailText)
        LE:Print("Auctions: " .. ahText)
        LE:Print("Flight Paths: " .. fpText)
        LE:Print("Cached recipes: " .. profText)
        LE:Print("Saved characters: " .. altCount)
        if LE:GetRulesetDisplay() ~= "" then
            LE:Print("Ruleset tag: " .. LE:GetRulesetDisplay())
        end
        return
    elseif cmd == "played" then
        if RequestTimePlayed then
            RequestTimePlayed()
            LE:Print("Requested /played time and cached it.")
        end
        return
    elseif cmd == "ruleset" then
        local prefs = LE:GetPrefs()
        if rest == "" or rest:lower() == "clear" or rest:lower() == "none" then
            prefs.ruleset = ""
            LE:Print("Cleared custom ruleset tag. Usage: /le ruleset Normal (or PvP, RP, Hardcore)")
        else
            prefs.ruleset = rest
            LE:Print("Ruleset tag set to: |cff89CFF0" .. rest .. "|r")
        end
        if LE.frame and LE.frame:IsShown() and LE.RefreshExport then
            LE:RefreshExport()
        end
        return
    elseif cmd == "diag" or cmd == "debug" then
        local tNum = (C_ToyBox and C_ToyBox.GetNumToys and LE:SafeCall(C_ToyBox.GetNumToys)) or -1
        local tFilt = (C_ToyBox and C_ToyBox.GetNumFilteredToys and LE:SafeCall(C_ToyBox.GetNumFilteredToys)) or -1
        local tLearn = (C_ToyBox and C_ToyBox.GetNumLearnedDisplayedToys and LE:SafeCall(C_ToyBox.GetNumLearnedDisplayedToys)) or -1
        local col = LE.CollectCollections and LE:CollectCollections() or { toys = {} }
        LE:Print(string.format("Toys diag — GetNumToys=%s, Filtered=%s, LearnedDisp=%s, Exported=%d",
            tostring(tNum), tostring(tFilt), tostring(tLearn), #(col.toys or {})))

        local w = LE.CollectWardrobe and LE:CollectWardrobe() or {}
        local headCnt = (C_TransmogCollection and C_TransmogCollection.GetCategoryCollectedCount and LE:SafeCall(C_TransmogCollection.GetCategoryCollectedCount, 1)) or -1
        local headApps = (C_TransmogCollection and C_TransmogCollection.GetCategoryAppearances and LE:SafeCall(C_TransmogCollection.GetCategoryAppearances, 1))
        local headAppLen = (type(headApps) == "table") and #headApps or -1
        LE:Print(string.format("Wardrobe diag — HeadCount=%s, HeadApps=%s, TotalApp=%d, Cats=%d, Sets=%d/%d, Illusions=%d",
            tostring(headCnt), tostring(headAppLen), w.totalAppearances or 0, #(w.categories or {}),
            w.completedSets or 0, w.totalSets or 0, w.illusionsCollected or 0))
        return
    elseif cmd == "view" or cmd == "viewer" or cmd == "preview" then
        if InCombatLockdown and InCombatLockdown() then
            LE:Print("Wait until you leave combat to open the in-game viewer.")
            return
        end
        if LE.ToggleViewer then
            LE:ToggleViewer()
        end
        return
    elseif cmd == "minimap" or cmd == "button" or cmd == "icon" then
        local sub = rest:lower()
        if sub == "show" or sub == "on" then
            if LE.SetMinimapButtonHidden then LE:SetMinimapButtonHidden(false) end
            LE:Print("Minimap button shown.")
        elseif sub == "hide" or sub == "off" then
            if LE.SetMinimapButtonHidden then LE:SetMinimapButtonHidden(true) end
            LE:Print("Minimap button hidden. Type |cff7C3AED/le minimap|r or toggle it inside |cff7C3AED/le|r to restore.")
        elseif sub == "reset" then
            local prefs = LE:GetPrefs()
            prefs.minimap = prefs.minimap or {}
            prefs.minimap.angle = 225
            if LE.SetMinimapButtonHidden then LE:SetMinimapButtonHidden(false) end
            if LE.UpdateMinimapButtonPosition then LE:UpdateMinimapButtonPosition() end
            LE:Print("Minimap button position reset and shown.")
        else
            if LE.ToggleMinimapButton then
                LE:ToggleMinimapButton()
            end
        end
        return
    elseif cmd == "save" or cmd == "reload" then
        if InCombatLockdown and InCombatLockdown() then
            LE:Print("Wait until you leave combat before saving & reloading.")
            return
        end
        LE:SaveFullSnapshot()
        LE:Print("Full snapshot captured. Reloading UI to flush LuckyExport.lua to disk...")
        ReloadUI()
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        LE:Print("Wait until you leave combat to open the export window.")
        return
    end

    if LE.ToggleUI then
        LE:ToggleUI()
    end
end
