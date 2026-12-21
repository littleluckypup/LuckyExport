local _, LE = ...

local SafeCall = function(fn, ...) return LE:SafeCall(fn, ...) end
local Round1 = function(n) return LE:Round1(n) end
local Trim = LE.Trim
local HasKnownSpell = function(id) return LE:HasKnownSpell(id) end

local GetItemInfoCompat = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local PROFESSION_ACH_KEYWORDS = {
    { prof = "alchemy",        words = { "alchemy", "alchemist" } },
    { prof = "blacksmithing",  words = { "blacksmithing", "blacksmith" } },
    { prof = "enchanting",     words = { "enchanting", "enchanter" } },
    { prof = "engineering",    words = { "engineering", "engineer" } },
    { prof = "herbalism",      words = { "herbalism", "herbalist" } },
    { prof = "inscription",    words = { "inscription", "scribe" } },
    { prof = "jewelcrafting",  words = { "jewelcrafting", "jewelcrafter" } },
    { prof = "leatherworking", words = { "leatherworking", "leatherworker" } },
    { prof = "mining",         words = { "mining", "miner" } },
    { prof = "skinning",       words = { "skinning", "skinner" } },
    { prof = "tailoring",      words = { "tailoring", "tailor" } },
    { prof = "cooking",        words = { "cooking", "cook", "chef" } },
    { prof = "fishing",        words = { "fishing", "fisherman", "angler" } },
    { prof = "first aid",      words = { "first aid", "medic" } },
}

-- Curated WoW: Forever Campsite Blueprints checklist
local CAMP_BLUEPRINTS = {
    { name = "Basic Campfire",      prof = "Cooking",        tier = 1 },
    { name = "Journeyman Campfire", prof = "Cooking",        tier = 2 },
    { name = "Expert Campfire",     prof = "Cooking",        tier = 3 },
    { name = "Artisan Campfire",    prof = "Cooking",        tier = 4 },
    { name = "Cookie's Feast",      prof = "Cooking",        tier = 2 },
    { name = "Camp Tent",           prof = "Leatherworking", tier = 1 },
    { name = "Tanning Rack",        prof = "Leatherworking", tier = 2 },
    { name = "Camp Chair",          prof = "Skinning",       tier = 1 },
    { name = "Field Guide",         prof = "Skinning",       tier = 2 },
    { name = "First Aid Kit",       prof = "First Aid",      tier = 1 },
    { name = "Toxin Study",         prof = "First Aid",      tier = 2 },
    { name = "Fish Bowl",           prof = "Fishing",        tier = 1 },
    { name = "Fishing Rack",        prof = "Fishing",        tier = 2 },
}

local UTILITY_SPELL_KEYWORDS = {
    "teleport", "portal", "hearth", "recall", "rebirth", "resurrect", "redemption",
    "ancestral spirit", "innervate", "tranquility", "pick lock", "disarm trap",
    "summon ", "water walking", "levitate", "slow fall", "feather fall", "track ",
    "find ", "sense ", "eagle eye", "far sight", "feast", "camp", "blink",
    "conjure ", "ritual of", "soulstone", "healthstone", "banish", "hibernate",
    "soothe", "remove curse", "abolish poison", "cure poison", "cleanse", "dispel",
    "mark of the wild", "gift of the wild", "thorns", "prowl", "stealth",
}

local COOLDOWN_ITEMS = {
    { id = 6948,  name = "Hearthstone" },
    { id = 15846, name = "Salt Shaker" },
    { id = 17716, name = "Snowmaster 9000" },
}

local COOLDOWN_SPELLS = {
    { id = 20484, name = "Rebirth" },
    { id = 29166, name = "Innervate" },
    { id = 18960, name = "Teleport: Moonglade" },
    { id = 556,   name = "Astral Recall" },
    { id = 20608, name = "Reincarnation" },
    { id = 20707, name = "Soulstone" },
}

local function GetLearnedProfessionSet()
    local set = {}
    if GetProfessions and GetProfessionInfo then
        local p1, p2, arch, fish, cook, firstAid = SafeCall(GetProfessions)
        for _, idx in ipairs({ p1, p2, arch, fish, cook, firstAid }) do
            if idx then
                local name = SafeCall(GetProfessionInfo, idx)
                if name and name ~= "" then
                    set[name:lower()] = true
                end
            end
        end
    end
    return set
end

local function MatchesUnlearnedProfessionAchievement(achName, missingList, learnedProfs)
    local combined = (achName or ""):lower()
    if type(missingList) == "table" and #missingList > 0 then
        combined = combined .. " " .. table.concat(missingList, " "):lower()
    end

    local looksLikeSkillRank = combined:find("skill")
        or combined:find("^apprentice ")
        or combined:find("^journeyman ")
        or combined:find("^expert ")
        or combined:find("^artisan ")
        or combined:find("^master ")
        or combined:find("^grand master ")
        or combined:find("^illustrious ")
    if not looksLikeSkillRank then
        return false
    end

    for _, entry in ipairs(PROFESSION_ACH_KEYWORDS) do
        for _, word in ipairs(entry.words) do
            if combined:find("%f[%a]" .. word .. "%f[%A]") then
                if not learnedProfs[entry.prof] then
                    return true
                end
            end
        end
    end
    return false
end

-- 18. Active Buffs & Consumables
function LE:CollectBuffs()
    local buffs = {}
    local now = GetTime and GetTime() or 0

    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local aura = SafeCall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not aura then break end
            if aura.name and aura.name ~= "" then
                local rem = nil
                if aura.expirationTime and aura.expirationTime > 0 and now > 0 then
                    local diff = math.floor(aura.expirationTime - now)
                    if diff > 0 then rem = self:FormatDuration(diff) end
                end
                table.insert(buffs, {
                    name = aura.name,
                    spellID = aura.spellId,
                    stacks = (aura.applications and aura.applications > 1) and aura.applications or nil,
                    remaining = rem,
                })
            end
        end
    elseif UnitBuff then
        for i = 1, 40 do
            local name, _, count, _, _, expTime, _, _, _, spellID = SafeCall(UnitBuff, "player", i)
            if not name then break end
            local rem = nil
            if expTime and expTime > 0 and now > 0 then
                local diff = math.floor(expTime - now)
                if diff > 0 then rem = self:FormatDuration(diff) end
            end
            table.insert(buffs, {
                name = name,
                spellID = spellID,
                stacks = (count and count > 1) and count or nil,
                remaining = rem,
            })
        end
    end

    table.sort(buffs, function(a, b) return a.name < b.name end)
    return buffs
end

-- 19. Equipment Sets (Equipment Manager)
function LE:CollectEquipmentSets()
    local sets = {}
    if not C_EquipmentSet or not C_EquipmentSet.GetEquipmentSetIDs then return sets end

    local ids = SafeCall(C_EquipmentSet.GetEquipmentSetIDs) or {}
    for _, setID in ipairs(ids) do
        local name, _, _, isEquipped, numItems, numEquipped, numInInventory, numLost, numIgnored =
            SafeCall(C_EquipmentSet.GetEquipmentSetInfo, setID)
        if name then
            local items = {}
            if C_EquipmentSet.GetItemIDs then
                local slotMap = SafeCall(C_EquipmentSet.GetItemIDs, setID) or {}
                for slotID, itemID in pairs(slotMap) do
                    if type(itemID) == "number" and itemID > 0 then
                        local iName = SafeCall(GetItemInfoCompat, itemID) or ("Item #" .. tostring(itemID))
                        table.insert(items, { slotID = slotID, itemID = itemID, name = iName })
                    end
                end
                table.sort(items, function(a, b) return (a.slotID or 0) < (b.slotID or 0) end)
            end
            table.insert(sets, {
                id = setID,
                name = name,
                isEquipped = isEquipped and true or false,
                numItems = numItems or #items,
                numEquipped = numEquipped or 0,
                numInInventory = numInInventory or 0,
                numLost = numLost or 0,
                numIgnored = numIgnored or 0,
                items = items,
            })
        end
    end

    table.sort(sets, function(a, b) return a.name < b.name end)
    return sets
end

-- 20. PvP Rank, Honor & Weekly Progress
function LE:CollectPvP()
    local pvp = {
        rank = 0,
        rankName = "Unranked",
        rankProgressPercent = 0,
        lifetimeHK = 0,
        thisWeekHK = 0,
        thisWeekHonor = 0,
        lastWeekHK = 0,
        lastWeekHonor = 0,
        yesterdayHK = 0,
        yesterdayHonor = 0,
        sessionHK = 0,
        honorLevel = nil,
        currentHonor = nil,
    }

    if UnitPVPRank and GetPVPRankInfo then
        local rankNum = SafeCall(UnitPVPRank, "player") or 0
        if rankNum and rankNum > 0 then
            local rName, rNumber = SafeCall(GetPVPRankInfo, rankNum, "player")
            pvp.rank = rNumber or math.max(0, rankNum - 4)
            pvp.rankName = (rName and rName ~= "") and rName or ("Rank " .. tostring(pvp.rank))
        end
    end
    if GetPVPRankProgress then
        local prog = SafeCall(GetPVPRankProgress) or 0
        pvp.rankProgressPercent = Round1((prog or 0) * 100)
    end
    if GetPVPLifetimeStats then
        local hk, dk, highestRank = SafeCall(GetPVPLifetimeStats)
        pvp.lifetimeHK = hk or 0
        if dk and dk > 0 then pvp.lifetimeDK = dk end
        if highestRank and highestRank > 0 and GetPVPRankInfo then
            local hName, hNum = SafeCall(GetPVPRankInfo, highestRank, "player")
            pvp.highestRank = hNum or highestRank
            pvp.highestRankName = hName
        end
    end
    if GetPVPThisWeekStats then
        local hk, honor = SafeCall(GetPVPThisWeekStats)
        pvp.thisWeekHK = hk or 0
        pvp.thisWeekHonor = honor or 0
    end
    if GetPVPLastWeekStats then
        local hk, _, honor, standing = SafeCall(GetPVPLastWeekStats)
        pvp.lastWeekHK = hk or 0
        pvp.lastWeekHonor = honor or 0
        if standing and standing > 0 then pvp.lastWeekStanding = standing end
    end
    if GetPVPYesterdayStats then
        local hk, _, honor = SafeCall(GetPVPYesterdayStats)
        pvp.yesterdayHK = hk or 0
        pvp.yesterdayHonor = honor or 0
    end
    if GetPVPSessionStats then
        local hk = SafeCall(GetPVPSessionStats)
        pvp.sessionHK = hk or 0
    end
    if UnitHonorLevel then
        local hl = SafeCall(UnitHonorLevel, "player")
        if hl and hl > 0 then pvp.honorLevel = hl end
    end
    if UnitHonor and UnitHonorMax then
        local h = SafeCall(UnitHonor, "player")
        local hMax = SafeCall(UnitHonorMax, "player")
        if h and hMax and hMax > 0 then
            pvp.currentHonor = h
            pvp.maxHonor = hMax
        end
    end

    return pvp
end

-- 21. Campsite Blueprints Tracker
function LE:CollectCamping()
    local db = self:GetCharDB()
    local learnedProfs = GetLearnedProfessionSet()
    local knownRecipes = {}
    local cachedProfSet = {}
    local cachedProfCount = 0

    for profName, pData in pairs(db.recipes or {}) do
        if type(pData) == "table" and pData.updatedAt then
            cachedProfSet[profName:lower()] = true
            cachedProfCount = cachedProfCount + 1
        end
        for _, r in ipairs((pData and pData.recipes) or {}) do
            if r.name then
                knownRecipes[r.name:lower()] = { name = r.name, prof = profName }
            end
        end
    end

    local learned, missing, uncachedProfs = {}, {}, {}
    local seenLearned, seenUncached = {}, {}

    for _, bp in ipairs(CAMP_BLUEPRINTS) do
        local key = bp.name:lower()
        local pLower = bp.prof:lower()
        if knownRecipes[key] then
            seenLearned[key] = true
            table.insert(learned, { name = bp.name, prof = bp.prof, tier = bp.tier })
        elseif learnedProfs[pLower] then
            if cachedProfSet[pLower] then
                table.insert(missing, { name = bp.name, prof = bp.prof, tier = bp.tier })
            elseif not seenUncached[pLower] then
                seenUncached[pLower] = true
                table.insert(uncachedProfs, bp.prof)
            end
        end
    end

    -- Catch any additional custom Forever camp recipes cached in professions
    for key, rInfo in pairs(knownRecipes) do
        if not seenLearned[key] then
            if key:find("^camp ") or key:find("campfire") or key:find("bedroll") or key:find("tanning rack") or key:find("fishing rack") then
                seenLearned[key] = true
                table.insert(learned, { name = rInfo.name, prof = rInfo.prof, tier = 0 })
            end
        end
    end

    table.sort(learned, function(a, b) return a.name < b.name end)
    table.sort(missing, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        return a.name < b.name
    end)
    table.sort(uncachedProfs)

    return {
        learnedCount = #learned,
        cachedProfCount = cachedProfCount,
        needsCache = (cachedProfCount == 0),
        uncachedProfs = (#uncachedProfs > 0) and uncachedProfs or nil,
        learned = learned,
        missingForMyProfs = missing,
    }
end

-- 22. Active Cooldowns (Hearthstone, Items, Spells, Cached Profession Timers)
function LE:CollectCooldowns()
    local active = {}
    local nowGetTime = GetTime and GetTime() or 0
    local nowEpoch = time()

    -- Item cooldowns (Hearthstone, Salt Shaker, Cozy Sleeping Bag, etc.)
    local getItemCD = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if getItemCD then
        for _, item in ipairs(COOLDOWN_ITEMS) do
            local startTime, duration, enable = SafeCall(getItemCD, item.id)
            if enable == 1 and startTime and startTime > 0 and duration and duration > 5 then
                local rem = math.floor((startTime + duration) - nowGetTime)
                if rem > 5 then
                    table.insert(active, {
                        name = item.name,
                        kind = "Item",
                        remainingSeconds = rem,
                        remaining = self:FormatDuration(rem),
                    })
                end
            end
        end
    end

    -- Known spell cooldowns (only > 60s so GCD/short combat CDs aren't noise)
    for _, sp in ipairs(COOLDOWN_SPELLS) do
        if HasKnownSpell(sp.id) then
            local startTime, duration = 0, 0
            if C_Spell and C_Spell.GetSpellCooldown then
                local cdInfo = SafeCall(C_Spell.GetSpellCooldown, sp.id)
                if cdInfo then
                    startTime = cdInfo.startTime or 0
                    duration = cdInfo.duration or 0
                end
            elseif GetSpellCooldown then
                startTime, duration = SafeCall(GetSpellCooldown, sp.id)
            end
            if startTime and startTime > 0 and duration and duration > 60 then
                local rem = math.floor((startTime + duration) - nowGetTime)
                if rem > 10 then
                    table.insert(active, {
                        name = sp.name,
                        kind = "Spell",
                        remainingSeconds = rem,
                        remaining = self:FormatDuration(rem),
                    })
                end
            end
        end
    end

    -- Cached profession cooldowns (transmutes, mooncloth, etc.)
    local db = self:GetCharDB()
    for _, pData in pairs(db.recipes or {}) do
        for _, cd in ipairs(pData.cooldowns or {}) do
            local rem = (cd.expiresAt or 0) - nowEpoch
            if rem > 60 then
                table.insert(active, {
                    name = cd.name .. " (" .. (cd.profession or "Craft") .. ")",
                    kind = "Profession",
                    remainingSeconds = rem,
                    remaining = self:FormatDuration(rem),
                })
            end
        end
    end

    table.sort(active, function(a, b) return (a.remainingSeconds or 0) < (b.remainingSeconds or 0) end)
    return active
end

-- 23. Utility & Notable Spellbook Highlights
function LE:CollectUtilitySpells()
    local found = {}
    local seen = {}

    local function CheckSpell(name)
        name = Trim(name or "")
        if name == "" or seen[name] then return end
        local lower = name:lower()
        for _, kw in ipairs(UTILITY_SPELL_KEYWORDS) do
            if lower:find(kw, 1, true) then
                seen[name] = true
                table.insert(found, name)
                return
            end
        end
    end

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        local numLines = SafeCall(C_SpellBook.GetNumSpellBookSkillLines) or 0
        for i = 1, numLines do
            local lineInfo = SafeCall(C_SpellBook.GetSpellBookSkillLineInfo, i)
            if lineInfo and lineInfo.itemIndexOffset and lineInfo.numSpellBookItems then
                for slot = lineInfo.itemIndexOffset + 1, lineInfo.itemIndexOffset + lineInfo.numSpellBookItems do
                    local sName = SafeCall(C_SpellBook.GetSpellBookItemName, slot, bank)
                    CheckSpell(sName)
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        local numTabs = SafeCall(GetNumSpellTabs) or 0
        for i = 1, numTabs do
            local _, _, offset, numSlots = SafeCall(GetSpellTabInfo, i)
            if offset and numSlots then
                for slot = offset + 1, offset + numSlots do
                    local sName = SafeCall(GetSpellBookItemName, slot, "spell")
                    CheckSpell(sName)
                end
            end
        end
    end

    table.sort(found)
    return found
end

-- 24. Transmog / Wardrobe Summary (Armor + Weapons + Illusions + Sets, with Account Cache)
local ARMOR_TRANSMOG_FALLBACK = {
    [1] = "Head",
    [2] = "Shoulder",
    [3] = "Back",
    [4] = "Chest",
    [5] = "Shirt",
    [6] = "Tabard",
    [7] = "Wrist",
    [8] = "Hands",
    [9] = "Waist",
    [10] = "Legs",
    [11] = "Feet",
}

local function BeautifyEnumKey(k)
    if type(k) ~= "string" then return nil end
    if k == "None" or k == "Paired" then return nil end
    local s = k:gsub("(%l)(%u)", "%1 %2")
    s = s:gsub("^One Handed ", "1H "):gsub("^Two Handed ", "2H ")
    if s == "Holdable" then return "Off-Hand" end
    return s
end

function LE:CollectWardrobe()
    local summary = {
        totalAppearances = 0,
        categories = {},
        completedSets = 0,
        totalSets = 0,
        completedSetNames = {},
        illusionsCollected = 0,
        illusionsTotal = 0,
    }

    if not C_TransmogCollection then
        local acc = self:GetAccountDB()
        return (acc.wardrobe and acc.wardrobe.data) or summary
    end

    -- Save & ensure Wardrobe filters don't hide collected appearances when Wardrobe UI isn't open
    local wardrobeUI = _G.WardrobeCollectionFrame
    local uiShown = wardrobeUI and wardrobeUI.IsShown and SafeCall(wardrobeUI.IsShown, wardrobeUI)
    local prevCollected, prevUncollected
    local changedFilters = false
    if not uiShown then
        if C_TransmogCollection.GetCollectedShown then prevCollected = SafeCall(C_TransmogCollection.GetCollectedShown) end
        if C_TransmogCollection.GetUncollectedShown then prevUncollected = SafeCall(C_TransmogCollection.GetUncollectedShown) end
        if C_TransmogCollection.SetCollectedShown then SafeCall(C_TransmogCollection.SetCollectedShown, true); changedFilters = true end
        if C_TransmogCollection.SetUncollectedShown then SafeCall(C_TransmogCollection.SetUncollectedShown, true); changedFilters = true end
        if C_TransmogCollection.SetAllSourceTypeFilters then SafeCall(C_TransmogCollection.SetAllSourceTypeFilters, true); changedFilters = true end
        if C_TransmogCollection.SetSearch and Enum and Enum.TransmogSearchType and Enum.TransmogSearchType.Items then
            SafeCall(C_TransmogCollection.SetSearch, Enum.TransmogSearchType.Items, "")
        end
    end

    -- Build complete category ID list from Enum.TransmogCollectionType + 1..32
    local catIDList = {}
    local enumNames = {}
    local seenCat = {}
    if Enum and Enum.TransmogCollectionType then
        for eName, eVal in pairs(Enum.TransmogCollectionType) do
            if type(eVal) == "number" and eVal > 0 then
                enumNames[eVal] = BeautifyEnumKey(eName)
                if not seenCat[eVal] then
                    seenCat[eVal] = true
                    table.insert(catIDList, eVal)
                end
            end
        end
    end
    for cid = 1, 32 do
        if not seenCat[cid] then
            seenCat[cid] = true
            table.insert(catIDList, cid)
        end
    end
    table.sort(catIDList)

    for _, catID in ipairs(catIDList) do
        -- NOTE: GetCategoryInfo(catID) returns nil name for Armor slots (1..11) on modern WoW clients!
        local infoName = C_TransmogCollection.GetCategoryInfo and SafeCall(C_TransmogCollection.GetCategoryInfo, catID)
        local catName = (type(infoName) == "string" and infoName ~= "") and infoName
            or enumNames[catID]
            or ARMOR_TRANSMOG_FALLBACK[catID]

        if catName and catName ~= "" then
            local collected = (C_TransmogCollection.GetCategoryCollectedCount and SafeCall(C_TransmogCollection.GetCategoryCollectedCount, catID)) or 0
            local total = (C_TransmogCollection.GetCategoryTotal and SafeCall(C_TransmogCollection.GetCategoryTotal, catID)) or 0

            -- Direct appearance scan fallback (covers armor slots or weapons where GetCategoryCollectedCount returns 0)
            if (collected == 0 or total == 0) and C_TransmogCollection.GetCategoryAppearances then
                local apps = SafeCall(C_TransmogCollection.GetCategoryAppearances, catID)
                if type(apps) == "table" and #apps > 0 then
                    local directCollected = 0
                    for _, app in ipairs(apps) do
                        if app and app.isCollected then
                            directCollected = directCollected + 1
                        end
                    end
                    if directCollected > collected then collected = directCollected end
                    if #apps > total then total = #apps end
                end
            end

            if collected > 0 or total > 0 then
                summary.totalAppearances = summary.totalAppearances + collected
                table.insert(summary.categories, {
                    id = catID,
                    name = catName,
                    collected = collected,
                    total = total,
                })
            end
        end
    end

    -- Weapon Illusions (Enchants)
    if C_TransmogCollection.GetIllusions then
        local illusions = SafeCall(C_TransmogCollection.GetIllusions)
        if type(illusions) == "table" and #illusions > 0 then
            summary.illusionsTotal = #illusions
            for _, ill in ipairs(illusions) do
                if ill and ill.isCollected then
                    summary.illusionsCollected = summary.illusionsCollected + 1
                end
            end
        end
    end

    -- Restore Wardrobe UI filters
    if changedFilters then
        if prevCollected ~= nil and C_TransmogCollection.SetCollectedShown then SafeCall(C_TransmogCollection.SetCollectedShown, prevCollected) end
        if prevUncollected ~= nil and C_TransmogCollection.SetUncollectedShown then SafeCall(C_TransmogCollection.SetUncollectedShown, prevUncollected) end
    end

    -- Transmog Sets (GetAllSets + GetBaseSets fallback)
    if C_TransmogSets then
        local allSets = (C_TransmogSets.GetAllSets and SafeCall(C_TransmogSets.GetAllSets))
            or (C_TransmogSets.GetBaseSets and SafeCall(C_TransmogSets.GetBaseSets))
        if type(allSets) == "table" then
            summary.totalSets = #allSets
            for _, setInfo in ipairs(allSets) do
                if setInfo and setInfo.collected then
                    summary.completedSets = summary.completedSets + 1
                    if setInfo.name and setInfo.name ~= "" then
                        table.insert(summary.completedSetNames, setInfo.name)
                    end
                end
            end
            table.sort(summary.completedSetNames)
        end
    end

    -- Account-wide cache fallback if server hasn't streamed Wardrobe yet
    local accDB = self:GetAccountDB()
    local hasData = (summary.totalAppearances > 0) or (summary.completedSets > 0) or (summary.illusionsCollected > 0)
    if hasData then
        accDB.wardrobe = {
            updatedAt = time(),
            data = summary,
        }
    elseif accDB.wardrobe and type(accDB.wardrobe.data) == "table" then
        return accDB.wardrobe.data
    end

    return summary
end

-- 25. Achievements, Completed Breakdown, Legacy Challenges & All-Zone Exploration Map
function LE:CollectAchievementsAndExploration()
    local achResult = {
        totalPoints = (GetTotalAchievementPoints and SafeCall(GetTotalAchievementPoints)) or 0,
        completedCount = 0,
        totalCount = 0,
        completedIDs = {},
        byCategory = {},
        legacyChallenges = {
            completedCount = 0,
            totalCount = 0,
            completed = {},
            inProgress = {},
        },
        nearComplete = {},
    }

    local explorationResult = {
        completedCount = 0,
        totalZones = 0,
        completedZones = {},
        inProgressZones = {},
    }

    if not GetCategoryList or not GetCategoryNumAchievements or not GetAchievementInfo then
        return achResult, explorationResult
    end

    local learnedProfs = GetLearnedProfessionSet()

    local trackedSet = {}
    if C_ContentTracking and C_ContentTracking.GetTrackedIDs and Enum and Enum.ContentTrackingType and Enum.ContentTrackingType.Achievement then
        local tracked = SafeCall(C_ContentTracking.GetTrackedIDs, Enum.ContentTrackingType.Achievement)
        if type(tracked) == "table" then
            for _, id in ipairs(tracked) do trackedSet[id] = true end
        end
    end
    if GetTrackedAchievements then
        local t1, t2, t3, t4, t5, t6, t7, t8, t9, t10 = SafeCall(GetTrackedAchievements)
        for _, id in ipairs({ t1, t2, t3, t4, t5, t6, t7, t8, t9, t10 }) do
            if id then trackedSet[id] = true end
        end
    end

    local catList = SafeCall(GetCategoryList)
    if type(catList) ~= "table" then
        return achResult, explorationResult
    end

    local catNames, catParents = {}, {}
    local skipCatIDs, legacyCatIDs, exploreCatIDs = {}, {}, {}

    for _, catID in ipairs(catList) do
        local cName, parentID = SafeCall(GetCategoryInfo, catID)
        cName = cName or ""
        catNames[catID] = cName
        catParents[catID] = parentID
        local lower = cName:lower()
        if lower == "feats of strength" or lower == "statistics" or lower == "do not display" then
            skipCatIDs[catID] = true
        elseif lower:find("legacy") or lower:find("challenge") then
            legacyCatIDs[catID] = true
        elseif lower:find("explor") then
            exploreCatIDs[catID] = true
        end
    end

    local function HasAncestorInSet(catID, setTbl)
        local cur = catID
        local guard = 0
        while cur and cur > 0 and guard < 6 do
            if setTbl[cur] then return true end
            cur = catParents[cur]
            guard = guard + 1
        end
        return false
    end

    local function TopCategoryName(catID)
        local cur = catID
        local last = catNames[catID] or "General"
        local guard = 0
        while cur and cur > 0 and guard < 6 do
            local p = catParents[cur]
            if not p or p <= 0 then
                return catNames[cur] or last
            end
            last = catNames[p] or last
            cur = p
            guard = guard + 1
        end
        return last
    end

    local seenAch = {}
    local candidates = {}
    local catTotals = {}

    for _, catID in ipairs(catList) do
        if not HasAncestorInSet(catID, skipCatIDs) then
            local isLegacyCat = HasAncestorInSet(catID, legacyCatIDs)
            local isExploreCat = HasAncestorInSet(catID, exploreCatIDs)
            local topCat = TopCategoryName(catID)
            if topCat ~= "" and not catTotals[topCat] then
                catTotals[topCat] = { name = topCat, completed = 0, total = 0 }
            end

            local numItems = SafeCall(GetCategoryNumAchievements, catID) or 0
            for idx = 1, numItems do
                local id, name, points, completed, _, _, _, _, _, _, _, _, _, _, isStatistic =
                    SafeCall(GetAchievementInfo, catID, idx)
                if id and name and not isStatistic and not seenAch[id] then
                    seenAch[id] = true
                    achResult.totalCount = achResult.totalCount + 1
                    if catTotals[topCat] then
                        catTotals[topCat].total = catTotals[topCat].total + 1
                    end

                    local isContinentMeta = (name == "Explore Eastern Kingdoms")
                        or (name == "Explore Kalimdor")
                        or (name == "Explore Azeroth")
                        or (name == "Explore Outland")
                        or (name == "Explore Northrend")
                    local isExploreZone = (name:match("^Explore ") ~= nil) and not isContinentMeta

                    if completed then
                        achResult.completedCount = achResult.completedCount + 1
                        table.insert(achResult.completedIDs, id)
                        if catTotals[topCat] then
                            catTotals[topCat].completed = catTotals[topCat].completed + 1
                        end
                        if isLegacyCat then
                            achResult.legacyChallenges.completedCount = achResult.legacyChallenges.completedCount + 1
                            achResult.legacyChallenges.totalCount = achResult.legacyChallenges.totalCount + 1
                            table.insert(achResult.legacyChallenges.completed, name)
                        end
                        if isExploreZone then
                            local zoneName = (name:gsub("^Explore ", ""))
                            explorationResult.completedCount = explorationResult.completedCount + 1
                            explorationResult.totalZones = explorationResult.totalZones + 1
                            table.insert(explorationResult.completedZones, zoneName)
                        end
                    else
                        local isTracked = trackedSet[id] == true
                        local numCrit = (GetAchievementNumCriteria and SafeCall(GetAchievementNumCriteria, id)) or 0
                        local pct, progressText = 0, ""
                        local remainingCount = 999
                        local missing, allMissing = {}, {}

                        if numCrit == 1 and GetAchievementCriteriaInfo then
                            local cStr, _, cDone, qty, reqQty = SafeCall(GetAchievementCriteriaInfo, id, 1)
                            qty = tonumber(qty) or 0
                            reqQty = tonumber(reqQty) or 0
                            if reqQty > 1 and qty > 0 then
                                pct = math.min(99, math.floor((qty / reqQty) * 100))
                                progressText = string.format("%d/%d", qty, reqQty)
                                remainingCount = reqQty - qty
                                if cStr and cStr ~= "" then
                                    table.insert(missing, cStr)
                                    table.insert(allMissing, cStr)
                                end
                            elseif isTracked or isLegacyCat then
                                progressText = (reqQty > 1) and string.format("%d/%d", qty, reqQty) or (cDone and "1/1" or "0/1")
                                if cStr and cStr ~= "" then
                                    table.insert(missing, cStr)
                                    table.insert(allMissing, cStr)
                                end
                            end
                        elseif numCrit > 1 and GetAchievementCriteriaInfo then
                            local doneCount = 0
                            for cIdx = 1, numCrit do
                                local cStr, _, cDone = SafeCall(GetAchievementCriteriaInfo, id, cIdx)
                                if cDone then
                                    doneCount = doneCount + 1
                                elseif cStr and cStr ~= "" then
                                    table.insert(allMissing, cStr)
                                    if #missing < 3 then table.insert(missing, cStr) end
                                end
                            end
                            remainingCount = numCrit - doneCount
                            if doneCount > 0 then
                                pct = math.min(99, math.floor((doneCount / numCrit) * 100))
                            end
                            progressText = string.format("%d/%d", doneCount, numCrit)
                        end

                        if isLegacyCat then
                            achResult.legacyChallenges.totalCount = achResult.legacyChallenges.totalCount + 1
                            if pct > 0 or isTracked then
                                table.insert(achResult.legacyChallenges.inProgress, {
                                    id = id,
                                    name = name,
                                    percent = pct,
                                    progress = progressText,
                                    remaining = remainingCount,
                                    missing = (#missing > 0) and missing or nil,
                                })
                            end
                        end

                        if isExploreZone then
                            local zoneName = (name:gsub("^Explore ", ""))
                            explorationResult.totalZones = explorationResult.totalZones + 1
                            table.insert(explorationResult.inProgressZones, {
                                zone = zoneName,
                                percent = pct,
                                progress = progressText,
                                remaining = remainingCount,
                                missing = (#allMissing > 0 and #allMissing <= 6) and allMissing or ((#missing > 0) and missing or nil),
                            })
                        end

                        local isOneAway = (numCrit > 1 and remainingCount == 1 and pct > 0)
                        local skipUnlearnedProf = (not isTracked) and MatchesUnlearnedProfessionAchievement(name, missing, learnedProfs)

                        if (isTracked or pct >= 60 or isOneAway) and not skipUnlearnedProf then
                            table.insert(candidates, {
                                id = id,
                                name = name,
                                category = catNames[catID] or "",
                                points = points or 0,
                                percent = pct,
                                progress = progressText,
                                remaining = remainingCount,
                                missing = (#missing > 0) and missing or nil,
                                tracked = isTracked,
                            })
                        end
                    end
                end
            end
        end
    end

    table.sort(achResult.completedIDs)
    table.sort(achResult.legacyChallenges.completed)
    table.sort(achResult.legacyChallenges.inProgress, function(a, b)
        if a.percent ~= b.percent then return a.percent > b.percent end
        return a.name < b.name
    end)

    for _, ct in pairs(catTotals) do
        if ct.total > 0 then
            table.insert(achResult.byCategory, ct)
        end
    end
    table.sort(achResult.byCategory, function(a, b) return a.name < b.name end)

    table.sort(candidates, function(a, b)
        if a.tracked ~= b.tracked then return a.tracked end
        if a.percent ~= b.percent then return a.percent > b.percent end
        if a.remaining ~= b.remaining then return a.remaining < b.remaining end
        return a.name < b.name
    end)
    for i = 1, math.min(#candidates, 25) do
        table.insert(achResult.nearComplete, candidates[i])
    end

    table.sort(explorationResult.completedZones)
    table.sort(explorationResult.inProgressZones, function(a, b)
        if a.percent ~= b.percent then return a.percent > b.percent end
        return a.zone < b.zone
    end)

    return achResult, explorationResult
end

-- 26. Account-Wide Alt Summary & Cross-Alt Material / BoE Ledger
function LE:UpdateAltSummary()
    local db = self:GetCharDB()
    local prev = db.summary or {}
    local prevOv = (db.lastSnapshot and db.lastSnapshot.overview) or {}
    local money = self:GetSafeMoney(false)

    local zone = GetZoneText() or ""
    if zone == "" then zone = prev.zone or prevOv.zone or "" end

    local level = UnitLevel("player") or 0
    if level == 0 then level = prev.level or prevOv.level or 0 end

    local race = UnitRace("player")
    if not race or race == "" then race = prev.race or prevOv.race or "Unknown" end

    local className = UnitClass("player")
    if not className or className == "" then className = prev.class or prevOv.class or "Unknown" end

    local faction = UnitFactionGroup("player")
    if not faction or faction == "" then faction = prev.faction or prevOv.faction or "Neutral" end

    local spec = self:CleanSpecName(self:GetCurrentSpecName() or prev.spec or prevOv.spec, className)
    local guid = (UnitGUID and SafeCall(UnitGUID, "player")) or prev.guid or prevOv.guid

    local profSummary = {}
    if not self.isLoggingOut and GetProfessions and GetProfessionInfo then
        local p1, p2, arch, fish, cook, firstAid = SafeCall(GetProfessions)
        for _, idx in ipairs({ p1, p2, arch, fish, cook, firstAid }) do
            if idx then
                local name, _, rank, maxRank = SafeCall(GetProfessionInfo, idx)
                if name then
                    table.insert(profSummary, {
                        name = name,
                        rank = rank or 0,
                        maxRank = maxRank or 0,
                    })
                end
            end
        end
    end

    local existingProfs = prev.professions
    local playedSec = (db.played and tonumber(db.played.total))
        or tonumber(prev.playedTotalSeconds)
        or tonumber(prevOv.playedTotalSeconds)
        or nil
    local firstName, lastName, fullName = self:GetPlayerNameParts()
    db.summary = {
        name = fullName,
        firstName = firstName,
        lastName = (lastName ~= "") and lastName or nil,
        guid = guid,
        realm = self:GetRealmDisplay(),
        level = level,
        race = race,
        class = className,
        spec = spec,
        faction = faction,
        zone = zone,
        goldCopper = money,
        gold = self:FormatMoney(money),
        playedTotalSeconds = (playedSec and playedSec > 0) and playedSec or nil,
        playedTotal = (playedSec and playedSec > 0) and self:FormatTimePlayed(playedSec) or nil,
        professions = (#profSummary > 0) and profSummary or (existingProfs or {}),
        updatedAt = time(),
    }
end

local function ParseDurationSeconds(str)
    if type(str) ~= "string" or str == "" then return 0 end
    local d = tonumber(str:match("(%d+)d")) or 0
    local h = tonumber(str:match("(%d+)h")) or 0
    local m = tonumber(str:match("(%d+)m")) or 0
    return (d * 86400) + (h * 3600) + (m * 60)
end

function LE:CollectAlts()
    self:UpdateAltSummary()

    local currentKey = self:GetCharKey()
    local chars = {}
    local totalCopper = 0
    local totalPlayedSeconds = 0

    for key, charData in pairs((LuckyExportDB and LuckyExportDB.chars) or {}) do
        local s = charData.summary
        local ov = charData.lastSnapshot and charData.lastSnapshot.overview
        if not s and ov then
            s = {
                name = ov.name or key,
                realm = ov.realm or "",
                level = ov.level or 0,
                race = ov.race or "",
                class = ov.class or "",
                spec = charData.lastSnapshot.talents and charData.lastSnapshot.talents.spec or nil,
                faction = ov.faction or "",
                zone = ov.zone or "",
                goldCopper = ov.goldCopper or 0,
                gold = ov.gold or self:FormatMoney(ov.goldCopper or 0),
                professions = (charData.lastSnapshot.skills and charData.lastSnapshot.skills.professions) or {},
            }
        end
        if s then
            local goldVal = tonumber(s.goldCopper) or 0
            if goldVal == 0 and type(charData.cachedMoney) == "number" and charData.cachedMoney > 0 then
                goldVal = charData.cachedMoney
            elseif goldVal == 0 and ov and type(ov.goldCopper) == "number" and ov.goldCopper > 0 then
                goldVal = ov.goldCopper
            end
            totalCopper = totalCopper + goldVal
            local pSec = (charData.played and tonumber(charData.played.total))
                or tonumber(s.playedTotalSeconds)
                or (ov and tonumber(ov.playedTotalSeconds))
                or ParseDurationSeconds(s.playedTotal or (ov and ov.playedTotal))
                or 0
            if pSec > 0 then
                totalPlayedSeconds = totalPlayedSeconds + pSec
            end

            local profs = {}
            for _, p in ipairs(s.professions or {}) do
                table.insert(profs, { name = p.name, rank = p.rank, maxRank = p.maxRank })
            end
            local displayName = s.name or key
            if s.firstName and s.lastName and s.lastName ~= "" and not tostring(displayName):find(s.lastName, 1, true) then
                displayName = s.firstName .. " " .. s.lastName
            end
            table.insert(chars, {
                key = key,
                name = displayName,
                firstName = s.firstName,
                lastName = s.lastName,
                realm = Trim(s.realm or ""),
                level = s.level or 0,
                race = s.race,
                class = s.class,
                spec = self:CleanSpecName(s.spec, s.class),
                faction = s.faction,
                zone = s.zone,
                goldCopper = goldVal,
                gold = self:FormatMoney(goldVal),
                playedTotalSeconds = (pSec > 0) and pSec or nil,
                playedTotal = (pSec > 0) and self:FormatTimePlayed(pSec) or nil,
                professions = profs,
                updatedAt = s.updatedAt and self:FormatTimestamp(s.updatedAt) or nil,
                isCurrent = (key == currentKey),
            })
        end
    end

    table.sort(chars, function(a, b)
        if a.realm ~= b.realm then return (a.realm or "") < (b.realm or "") end
        if a.level ~= b.level then return (a.level or 0) > (b.level or 0) end
        return (a.name or "") < (b.name or "")
    end)

    return {
        count = #chars,
        totalGoldCopper = totalCopper,
        totalGold = self:FormatMoney(totalCopper),
        totalPlayedSeconds = totalPlayedSeconds,
        totalPlayed = (totalPlayedSeconds > 0) and self:FormatTimePlayed(totalPlayedSeconds) or nil,
        characters = chars,
    }
end

function LE:CollectAltLedger()
    local materialsMap = {}
    local boeGear = {}
    local charCount = 0

    local function ScanSource(charName, sourceLabel, items)
        if type(items) ~= "table" then return end
        for _, it in ipairs(items) do
            if it and it.name then
                local cat = (it.category or ""):lower()
                local isMat = cat:find("trade") or cat:find("reagent") or cat:find("gem") or cat:find("herb") or cat:find("recipe")
                if isMat then
                    local mKey = it.name
                    if not materialsMap[mKey] then
                        materialsMap[mKey] = { name = it.name, itemID = it.itemID, total = 0, holders = {} }
                    end
                    local cnt = it.count or 1
                    materialsMap[mKey].total = materialsMap[mKey].total + cnt
                    local hKey = charName .. " (" .. sourceLabel .. ")"
                    materialsMap[mKey].holders[hKey] = (materialsMap[mKey].holders[hKey] or 0) + cnt
                end

                if it.bind == "BoE" and (it.quality or 1) >= 2 then
                    table.insert(boeGear, {
                        name = it.name,
                        count = it.count or 1,
                        quality = it.quality,
                        itemLevel = it.itemLevel,
                        owner = charName,
                        location = sourceLabel,
                    })
                end
            end
        end
    end

    for key, charData in pairs((LuckyExportDB and LuckyExportDB.chars) or {}) do
        charCount = charCount + 1
        local cName = (charData.summary and charData.summary.name)
            or (charData.lastSnapshot and charData.lastSnapshot.overview and charData.lastSnapshot.overview.name)
            or key
        local bags = charData.bags or (charData.lastSnapshot and charData.lastSnapshot.bags)
        local bankP = charData.bank or (charData.lastSnapshot and charData.lastSnapshot.bank and charData.lastSnapshot.bank.personal)
        local mail = charData.mailbox or (charData.lastSnapshot and charData.lastSnapshot.mailbox)

        if bags and bags.items then ScanSource(cName, "Bags", bags.items) end
        if bankP and bankP.items then ScanSource(cName, "Bank", bankP.items) end
        if mail and mail.items then ScanSource(cName, "Mail", mail.items) end
    end

    local materials = {}
    for _, m in pairs(materialsMap) do
        local hList = {}
        for hName, cnt in pairs(m.holders) do
            table.insert(hList, { location = hName, count = cnt })
        end
        table.sort(hList, function(a, b) return a.location < b.location end)
        table.insert(materials, {
            name = m.name,
            itemID = m.itemID,
            total = m.total,
            holders = hList,
        })
    end
    table.sort(materials, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.name < b.name
    end)
    table.sort(boeGear, function(a, b)
        if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
        return a.name < b.name
    end)

    return {
        characterCount = charCount,
        materialsCount = #materials,
        materials = materials,
        boeGear = boeGear,
    }
end

-- 27. Interface Backup (Macros, Slotted Action Bar Spells & Enabled Addons)
function LE:CollectInterfaceInfo()
    local macros = { global = {}, character = {} }
    if GetNumMacros and GetMacroInfo then
        local numGlobal, numChar = SafeCall(GetNumMacros)
        numGlobal = numGlobal or 0
        numChar = numChar or 0
        for i = 1, numGlobal do
            local name, _, body = SafeCall(GetMacroInfo, i)
            if name then
                table.insert(macros.global, { name = name, body = Trim(body or "") })
            end
        end
        local charStart = (MAX_ACCOUNT_MACROS or 120) + 1
        for i = charStart, charStart + numChar - 1 do
            local name, _, body = SafeCall(GetMacroInfo, i)
            if name then
                table.insert(macros.character, { name = name, body = Trim(body or "") })
            end
        end
    end

    local actionBarSpells = {}
    local seenAction = {}
    if GetActionInfo then
        for slot = 1, 120 do
            local aType, aID = SafeCall(GetActionInfo, slot)
            if aType == "spell" and aID then
                local sName
                if C_Spell and C_Spell.GetSpellInfo then
                    local sInfo = SafeCall(C_Spell.GetSpellInfo, aID)
                    sName = sInfo and sInfo.name
                elseif GetSpellInfo then
                    sName = SafeCall(GetSpellInfo, aID)
                end
                if sName and sName ~= "" and not seenAction[sName] then
                    seenAction[sName] = true
                    table.insert(actionBarSpells, sName)
                end
            elseif aType == "macro" and aID and GetMacroInfo then
                local mName = SafeCall(GetMacroInfo, aID)
                if mName and mName ~= "" and not seenAction["Macro: " .. mName] then
                    seenAction["Macro: " .. mName] = true
                    table.insert(actionBarSpells, "Macro: " .. mName)
                end
            end
        end
    end
    table.sort(actionBarSpells)

    local addons = {}
    local getNumAddons = (C_AddOns and C_AddOns.GetNumAddOns) or GetNumAddOns
    local getAddonInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    local isAddonLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    local getAddonMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if getNumAddons and getAddonInfo then
        local total = SafeCall(getNumAddons) or 0
        for i = 1, total do
            local name, title = SafeCall(getAddonInfo, i)
            local loaded = isAddonLoaded and SafeCall(isAddonLoaded, i)
            if name and loaded then
                local ver = getAddonMeta and SafeCall(getAddonMeta, name, "Version") or nil
                local cleanTitle = Trim((title or name):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
                table.insert(addons, {
                    name = name,
                    title = cleanTitle,
                    version = (ver and ver ~= "") and ver or nil,
                })
            end
        end
        table.sort(addons, function(a, b) return a.name < b.name end)
    end

    return {
        macros = macros,
        actionBarCount = #actionBarSpells,
        actionBarSpells = actionBarSpells,
        enabledAddonCount = #addons,
        enabledAddons = addons,
    }
end

-- Master Snapshot Builder (each collector isolated so one error never blanks the export or viewer)
function LE:BuildSnapshot(include)
    pcall(self.UpdateAltSummary, self)

    local snap = {
        addon = "LuckyExport",
        version = self.VERSION,
        game = "WoW: Forever",
    }

    local function runCollector(label, fn, ...)
        if type(fn) ~= "function" then return nil end
        local ok, r1, r2 = pcall(fn, self, ...)
        if ok then
            return r1, r2
        end
        self._reportedErrors = self._reportedErrors or {}
        if not self._reportedErrors[label] then
            self._reportedErrors[label] = true
            self:Print("|cffff5555Collector warning (" .. label .. "):|r " .. tostring(r1))
        end
        return nil
    end

    if include.overview then snap.overview = runCollector("overview", self.CollectOverview) end
    if include.stats then snap.stats = runCollector("stats", self.CollectStats) end
    if include.buffs then snap.buffs = runCollector("buffs", self.CollectBuffs) end
    if include.gear then snap.gear = runCollector("gear", self.CollectGear) end
    if include.equipmentSets then snap.equipmentSets = runCollector("equipmentSets", self.CollectEquipmentSets) end
    if include.talents then snap.talents = runCollector("talents", self.CollectTalents) end
    if include.legacyTraits then snap.legacyTraits = runCollector("legacyTraits", self.CollectLegacyTraits) end
    if include.riding then snap.riding = runCollector("riding", self.CollectRiding) end
    if include.pvp then snap.pvp = runCollector("pvp", self.CollectPvP) end
    if include.professions then snap.skills = runCollector("professions", self.CollectProfessions, include.recipes) end
    if include.camping then snap.camping = runCollector("camping", self.CollectCamping) end
    if include.cooldowns then snap.cooldowns = runCollector("cooldowns", self.CollectCooldowns) end
    if include.spells then snap.utilitySpells = runCollector("spells", self.CollectUtilitySpells) end
    if include.lockouts then snap.lockouts = runCollector("lockouts", self.CollectLockouts) end
    if include.activeQuests then snap.activeQuests = runCollector("activeQuests", self.CollectActiveQuests) end
    if include.completedQuests or include.activeQuests or include.overview then
        snap.completedQuests = runCollector("completedQuests", self.CollectCompletedQuests, include.completedQuests)
    end
    if include.bags then snap.bags = runCollector("bags", self.CollectBags) end
    if include.bank then snap.bank = runCollector("bank", self.CollectBank) end
    if include.guildBank then snap.guildBank = runCollector("guildBank", self.CollectGuildBank) end
    if include.mailbox then snap.mailbox = runCollector("mailbox", self.CollectMailbox) end
    if include.auctions then snap.auctions = runCollector("auctions", self.CollectAuctions) end
    if include.flightPaths then snap.flightPaths = runCollector("flightPaths", self.CollectFlightPaths) end
    if include.reputations then snap.reputations = runCollector("reputations", self.CollectReputations) end
    if include.currencies then snap.currencies = runCollector("currencies", self.CollectCurrencies) end
    if include.collections then snap.collections = runCollector("collections", self.CollectCollections) end
    if include.wardrobe then snap.wardrobe = runCollector("wardrobe", self.CollectWardrobe) end
    if include.titles then snap.titles = runCollector("titles", self.CollectTitles) end
    if include.achievements or include.exploration then
        local achData, expData = runCollector("achievements", self.CollectAchievementsAndExploration)
        if include.achievements and achData then snap.achievements = achData end
        if include.exploration and expData then snap.exploration = expData end
    end
    if include.alts then snap.alts = runCollector("alts", self.CollectAlts) end
    if include.altLedger then snap.altLedger = runCollector("altLedger", self.CollectAltLedger) end
    if include.interfaceInfo then snap.interfaceInfo = runCollector("interfaceInfo", self.CollectInterfaceInfo) end

    return snap
end
