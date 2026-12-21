local _, LE = ...

local SafeCall = function(fn, ...) return LE:SafeCall(fn, ...) end
local Round1 = function(n) return LE:Round1(n) end
local Trim = LE.Trim
local HasKnownSpell = function(id) return LE:HasKnownSpell(id) end

local GetItemInfoCompat = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstantCompat = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetDetailedItemLevelCompat = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
local GetItemGemCompat = (C_Item and C_Item.GetItemGem) or GetItemGem

LE.QUALITY_LABELS = {
    [0] = "Poor",
    [1] = "Common",
    [2] = "Uncommon",
    [3] = "Rare",
    [4] = "Epic",
    [5] = "Legendary",
    [6] = "Artifact",
    [7] = "Heirloom",
}

local EQUIP_SLOTS = {
    { 1, "Head", false }, { 2, "Neck", false }, { 3, "Shoulder", false },
    { 4, "Shirt", true }, { 5, "Chest", false }, { 6, "Waist", false },
    { 7, "Legs", false }, { 8, "Feet", false }, { 9, "Wrist", false },
    { 10, "Hands", false }, { 11, "Finger 1", false }, { 12, "Finger 2", false },
    { 13, "Trinket 1", false }, { 14, "Trinket 2", false }, { 15, "Back", false },
    { 16, "Main Hand", false }, { 17, "Off Hand", false }, { 18, "Ranged", false },
    { 19, "Tabard", true },
}

local STANDING_LABELS = {
    [1] = "Hated", [2] = "Hostile", [3] = "Unfriendly", [4] = "Neutral",
    [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted",
}

local POWER_LABELS = {
    MANA = "Mana", RAGE = "Rage", FOCUS = "Focus", ENERGY = "Energy",
    RUNIC_POWER = "Runic Power", INSANITY = "Insanity", FURY = "Fury",
    MAELSTROM = "Maelstrom", LUNAR_POWER = "Astral Power",
}

local MODERN_AH_TIME_LABELS = {
    [0] = "Short", [1] = "Medium", [2] = "Long", [3] = "Very Long",
}

local LEGACY_AH_TIME_LABELS = {
    [1] = "Short", [2] = "Medium", [3] = "Long", [4] = "Very Long",
}

local PROF_SPEC_SPELLS = {
    { 10656, "Dragonscale Leatherworking" },
    { 10658, "Elemental Leatherworking" },
    { 10660, "Tribal Leatherworking" },
    { 20219, "Gnomish Engineering" },
    { 20222, "Goblin Engineering" },
    { 9788,  "Armorsmith" },
    { 9787,  "Weaponsmith" },
    { 17039, "Master Swordsmith" },
    { 17040, "Master Hammersmith" },
    { 17041, "Master Axesmith" },
    { 26797, "Spellfire Tailoring" },
    { 26798, "Mooncloth Tailoring" },
    { 26801, "Shadoweave Tailoring" },
    { 28672, "Transmutation Master" },
    { 28675, "Potion Master" },
    { 28677, "Elixir Master" },
}

function LE:IsInternalFlightNode(name)
    if type(name) ~= "string" or name == "" then return true end
    return name:lower():find("^zzold") ~= nil
end

function LE:ItemNameFromLink(link, itemID)
    if type(link) == "string" then
        local bracketName = link:match("%[(.-)%]")
        if bracketName and bracketName ~= "" then
            return bracketName
        end
    end
    if itemID then
        local name = SafeCall(GetItemInfoCompat, itemID)
        if name then return name end
        return "Item #" .. tostring(itemID)
    end
    return "Unknown Item"
end

function LE:ItemIDFromLink(link)
    if type(link) == "string" then
        local id = link:match("item:(%d+)")
        if id then return tonumber(id) end
    end
    return nil
end

function LE:GetAuctionatorPrice(itemID, link)
    if not Auctionator or not Auctionator.API or not Auctionator.API.v1 then return nil end
    local api = Auctionator.API.v1
    if link and api.GetAuctionPriceByItemLink then
        local price = SafeCall(api.GetAuctionPriceByItemLink, "LuckyExport", link)
        if type(price) == "number" and price > 0 then return price end
    end
    if itemID and api.GetAuctionPriceByItemID then
        local price = SafeCall(api.GetAuctionPriceByItemID, "LuckyExport", itemID)
        if type(price) == "number" and price > 0 then return price end
    end
    return nil
end

local ENCHANT_PATTERN
if type(ENCHANTED_TOOLTIP_LINE) == "string" then
    ENCHANT_PATTERN = "^" .. ENCHANTED_TOOLTIP_LINE
        :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        :gsub("%%%%s", "(.+)") .. "$"
else
    ENCHANT_PATTERN = "^Enchanted: (.+)$"
end

-- Compacts Forever & Classic healing/spell/utility Equip lines cleanly
local function CompactEquipEffect(text)
    local body = Trim(text:gsub("^Equip:%s*", ""):gsub("%.$", ""))

    -- WoW: Forever dual healing + damage phrasing: "Increases healing done by up to X and damage done by up to Y for..."
    local healDual, dmgDual = body:match("Increases healing done by up to (%d+) and damage done by up to (%d+)")
    if healDual and dmgDual then
        return "+" .. healDual .. " Heal / +" .. dmgDual .. " SP"
    end
    local healOnly = body:match("Increases healing done by spells and effects by up to (%d+)")
        or body:match("Increases healing done by up to (%d+)")
    if healOnly then return "+" .. healOnly .. " Heal" end

    local sp = body:match("Increases damage and healing done by magical spells and effects by up to (%d+)")
        or body:match("Increases spell power by (%d+)")
    if sp then return "+" .. sp .. " SP" end

    local schoolDmg, schoolName = body:match("Increases damage done by (%a+) spells and effects by up to (%d+)")
    if schoolDmg and schoolName then
        return "+" .. schoolName .. " " .. schoolDmg .. " Dmg"
    end

    local mp5 = body:match("Restores (%d+) mana per 5 sec")
    if mp5 then return "+" .. mp5 .. " MP5" end

    local hp5 = body:match("Restores (%d+) health per 5 sec")
    if hp5 then return "+" .. hp5 .. " HP5" end

    local spellCrit = body:match("Improves your chance to get a critical strike with spells by (%d+%%)")
    if spellCrit then return "+" .. spellCrit .. " Spell Crit" end

    local meleeCrit = body:match("Improves your chance to get a critical strike by (%d+%%)")
    if meleeCrit then return "+" .. meleeCrit .. " Crit" end

    local spellHit = body:match("Improves your chance to hit with spells by (%d+%%)")
    if spellHit then return "+" .. spellHit .. " Spell Hit" end

    local hit = body:match("Improves your chance to hit by (%d+%%)")
    if hit then return "+" .. hit .. " Hit" end

    local ap = body:match("^%+(%d+) Attack Power")
    if ap then return "+" .. ap .. " AP" end

    local reduceTarget, reduceAmt = body:match("Reduces the mana cost of (.+) by (%d+)")
    if reduceTarget and reduceAmt then
        return "-" .. reduceAmt .. " mana (" .. reduceTarget .. ")"
    end

    if #body > 84 then
        body = body:sub(1, 81) .. "..."
    end
    return "Equip: " .. body
end

local function CompactStatLine(clean)
    local sign, num, stat = clean:match("^([%+%-])(%d+)%s+(.+)$")
    if not sign or not stat then return nil end
    local lower = stat:lower()
    if lower:find(" and ") or lower:find("durability") or lower:find("damage") then
        return nil
    end
    local abbr = {
        strength = "Str", agility = "Agi", stamina = "Sta",
        intellect = "Int", spirit = "Spi", armor = "Armor",
        ["attack power"] = "AP", ["spell power"] = "SP",
        ["healing power"] = "Heal", ["critical strike"] = "Crit",
        haste = "Haste", hit = "Hit", mastery = "Mastery",
        versatility = "Vers", dodge = "Dodge", parry = "Parry",
        defense = "Def",
        ["arcane resistance"] = "Arcane Res", ["fire resistance"] = "Fire Res",
        ["frost resistance"] = "Frost Res", ["nature resistance"] = "Nature Res",
        ["shadow resistance"] = "Shadow Res",
    }
    return sign .. num .. " " .. (abbr[lower] or stat)
end

local function InspectEquippedItem(slotID, link)
    local enchantID, enchantName = nil, nil
    local gems = {}
    local stats = {}

    if type(link) == "string" then
        local itemStr = link:match("item:([^|]+)")
        if itemStr then
            local parts = {}
            for part in (itemStr .. ":"):gmatch("([^:]*):") do
                table.insert(parts, part)
            end
            local eID = tonumber(parts[2])
            if eID and eID > 0 then
                enchantID = eID
            end
        end

        if GetItemGemCompat then
            for i = 1, 4 do
                local gemName = SafeCall(GetItemGemCompat, link, i)
                if gemName and gemName ~= "" then
                    table.insert(gems, gemName)
                end
            end
        end
    end

    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local tip = SafeCall(C_TooltipInfo.GetInventoryItem, "player", slotID)
        if tip and tip.lines then
            local permType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent
            for idx, line in ipairs(tip.lines) do
                if idx > 1 and type(line.leftText) == "string" and line.leftText ~= "" then
                    local clean = Trim(line.leftText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
                    if clean ~= "" then
                        local isEnchantLine = false
                        local matched = clean:match(ENCHANT_PATTERN)
                        if matched and matched ~= "" then
                            enchantName = matched
                            isEnchantLine = true
                        elseif permType and line.type == permType then
                            enchantName = Trim(clean:gsub("^Enchanted:%s*", ""))
                            isEnchantLine = true
                        end

                        if not isEnchantLine and #stats < 6 then
                            local compactStat = CompactStatLine(clean)
                            if compactStat then
                                table.insert(stats, compactStat)
                            elseif clean:find("^Equip:%s*") then
                                table.insert(stats, CompactEquipEffect(clean))
                            elseif clean:find("^Use:%s*") then
                                local u = Trim(clean:gsub("%.$", ""))
                                if #u > 84 then u = u:sub(1, 81) .. "..." end
                                table.insert(stats, u)
                            end
                        end
                    end
                end
            end
        end
    end

    if not enchantName and enchantID then
        enchantName = "Enchant #" .. tostring(enchantID)
    end

    return enchantName, enchantID, gems, stats
end

function LE:CleanSpecName(specName, className)
    if type(specName) ~= "string" then return nil end
    local s = Trim(specName)
    if s == "" then return nil end
    local sl = s:lower()
    if sl == "initial" or sl == "none" then return nil end
    if type(className) == "string" and className ~= "" and sl == Trim(className):lower() then
        return nil
    end
    return s
end

function LE:GetCurrentSpecName()
    local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
    local getSpecInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
    if getSpec and getSpecInfo then
        local specIdx = SafeCall(getSpec)
        if specIdx then
            local _, specName = SafeCall(getSpecInfo, specIdx)
            return self:CleanSpecName(specName, UnitClass("player"))
        end
    end
    return nil
end

local function GetCurrentContinentName()
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
        local mapID = SafeCall(C_Map.GetBestMapForUnit, "player")
        local guard = 0
        local continentType = Enum and Enum.UIMapType and Enum.UIMapType.Continent
        local lastValidName = nil
        while mapID and mapID > 0 and guard < 8 do
            local info = SafeCall(C_Map.GetMapInfo, mapID)
            if not info then break end
            if info.name and info.name ~= "" then
                lastValidName = info.name
            end
            if continentType and info.mapType == continentType then
                return info.name
            end
            if not info.parentMapID or info.parentMapID == 0 or info.parentMapID == mapID then
                break
            end
            mapID = info.parentMapID
            guard = guard + 1
        end
        if lastValidName then return lastValidName end
    end
    local zone = GetRealZoneText and SafeCall(GetRealZoneText) or GetZoneText()
    return (zone and zone ~= "") and zone or "Known World"
end

-- Helper to resolve a trait node's human-readable name across active/candidate entries
local function ResolveTraitNodeName(configID, nodeInfo, nodeID)
    local entryCandidates = {}
    if nodeInfo.activeEntry and nodeInfo.activeEntry.entryID then
        table.insert(entryCandidates, nodeInfo.activeEntry.entryID)
    end
    if type(nodeInfo.entryIDs) == "table" then
        for _, eID in ipairs(nodeInfo.entryIDs) do
            table.insert(entryCandidates, eID)
        end
    end

    for _, entryID in ipairs(entryCandidates) do
        local entryInfo = SafeCall(C_Traits.GetEntryInfo, configID, entryID)
        if entryInfo and entryInfo.definitionID then
            local defInfo = SafeCall(C_Traits.GetDefinitionInfo, entryInfo.definitionID)
            if defInfo then
                local tName = Trim(defInfo.overrideName or "")
                if tName == "" and defInfo.spellID then
                    if C_Spell and C_Spell.GetSpellInfo then
                        local sInfo = SafeCall(C_Spell.GetSpellInfo, defInfo.spellID)
                        tName = Trim((sInfo and sInfo.name) or "")
                    elseif GetSpellInfo then
                        tName = Trim(SafeCall(GetSpellInfo, defInfo.spellID) or "")
                    end
                end
                if tName == "" and defInfo.overrideSubtext then
                    tName = Trim(defInfo.overrideSubtext)
                end
                if tName ~= "" then
                    return tName
                end
            end
        end
    end

    return "Trait #" .. tostring(nodeID)
end

-- Deduplicates shared traitCurrencyID pools across multiple trees (fixes Legacy 3x point count)
function LE:ExtractTraitNodesFromConfig(configID, seenCurrencyIDs)
    local nodes = {}
    local pointsSpent, pointsUnspent = 0, 0
    if not C_Traits or not configID then
        return nodes, pointsSpent, pointsUnspent, nil
    end

    local configInfo = SafeCall(C_Traits.GetConfigInfo, configID)
    if not configInfo or not configInfo.treeIDs then
        return nodes, pointsSpent, pointsUnspent, nil
    end

    seenCurrencyIDs = seenCurrencyIDs or {}
    local seenNode = {}

    for _, treeID in ipairs(configInfo.treeIDs) do
        if C_Traits.GetTreeCurrencyInfo then
            local currencies = SafeCall(C_Traits.GetTreeCurrencyInfo, configID, treeID, true)
            if type(currencies) == "table" then
                for idx, cur in ipairs(currencies) do
                    local cKey = cur.traitCurrencyID or (tostring(configID) .. ":" .. tostring(treeID) .. ":" .. tostring(idx))
                    if not seenCurrencyIDs[cKey] then
                        seenCurrencyIDs[cKey] = true
                        pointsSpent = pointsSpent + (cur.spent or 0)
                        pointsUnspent = pointsUnspent + (cur.quantity or 0)
                    end
                end
            end
        end

        local nodeIDs = SafeCall(C_Traits.GetTreeNodes, treeID)
        if nodeIDs then
            for _, nodeID in ipairs(nodeIDs) do
                if not seenNode[nodeID] then
                    local nodeInfo = SafeCall(C_Traits.GetNodeInfo, configID, nodeID)
                    local rank = nodeInfo and (nodeInfo.ranksPurchased or nodeInfo.activeRank or 0) or 0
                    if rank > 0 then
                        seenNode[nodeID] = true
                        local traitName = ResolveTraitNodeName(configID, nodeInfo, nodeID)
                        table.insert(nodes, {
                            id = nodeID,
                            name = traitName,
                            rank = rank,
                            maxRank = nodeInfo.maxRanks or rank,
                        })
                    end
                end
            end
        end
    end

    table.sort(nodes, function(a, b) return a.name < b.name end)
    return nodes, pointsSpent, pointsUnspent, configInfo.name
end

-- 1. Character Overview
function LE:CollectOverview()
    local db = self:GetCharDB()
    local prevSum = db.summary or {}
    local prevOv = (db.lastSnapshot and db.lastSnapshot.overview) or {}

    local className = UnitClass("player")
    if not className or className == "" then className = prevSum.class or prevOv.class or "Unknown" end
    local raceName = UnitRace("player")
    if not raceName or raceName == "" then raceName = prevSum.race or prevOv.race or "Unknown" end
    local faction = UnitFactionGroup("player")
    if not faction or faction == "" then faction = prevSum.faction or prevOv.faction or "Neutral" end
    local specName = self:CleanSpecName(self:GetCurrentSpecName() or prevSum.spec or prevOv.spec, className)
    local guildName, guildRank = GetGuildInfo("player")
    if (not guildName or guildName == "") and self.isLoggingOut then
        guildName = prevOv.guild
        guildRank = prevOv.guildRank
    end
    local zone = GetZoneText() or ""
    if zone == "" then zone = prevSum.zone or prevOv.zone or "" end
    local subZone = GetSubZoneText() or ""
    if subZone == "" and self.isLoggingOut then subZone = prevOv.subZone or "" end
    local hearth = SafeCall(GetBindLocation) or ""
    if hearth == "" then hearth = prevOv.hearthstone or "" end

    local avgIlvl, eqIlvl = SafeCall(GetAverageItemLevel)
    local money = self:GetSafeMoney(false)
    local ruleset = self:GetRulesetDisplay()
    local level = UnitLevel("player") or 0
    if level == 0 then
        level = prevSum.level or prevOv.level or 0
    end
    local xp = UnitXP("player") or 0
    local xpMax = UnitXPMax("player") or 0
    if xpMax == 0 and self.isLoggingOut then
        xp = prevOv.xp or 0
        xpMax = prevOv.xpMax or 0
    end
    local restedXP = GetXPExhaustion() or 0
    if restedXP == 0 and self.isLoggingOut then
        restedXP = prevOv.restedXP or 0
    end
    local guid = (UnitGUID and SafeCall(UnitGUID, "player")) or prevSum.guid or prevOv.guid

    local firstName, lastName, fullName = self:GetPlayerNameParts()
    local data = {
        name = fullName,
        firstName = firstName,
        lastName = (lastName ~= "") and lastName or nil,
        guid = guid,
        realm = self:GetRealmDisplay(),
        ruleset = (ruleset ~= "") and ruleset or nil,
        level = level,
        race = raceName,
        class = className,
        spec = specName,
        faction = faction,
        guild = guildName,
        guildRank = guildRank,
        zone = zone,
        subZone = subZone,
        hearthstone = hearth,
        xp = xp,
        xpMax = xpMax,
        restedXP = restedXP,
        goldCopper = money,
        gold = self:FormatMoney(money),
        avgItemLevel = avgIlvl and math.floor(avgIlvl + 0.5) or nil,
        equippedItemLevel = eqIlvl and math.floor(eqIlvl + 0.5) or nil,
        exportedAt = date("%Y-%m-%d %H:%M"),
    }

    if db.played then
        data.playedTotalSeconds = tonumber(db.played.total) or 0
        data.playedLevelSeconds = tonumber(db.played.level) or 0
        data.playedTotal = self:FormatTimePlayed(db.played.total)
        data.playedLevel = self:FormatTimePlayed(db.played.level)
    end

    return data
end

-- 2. Core Combat Stats + Resistances
function LE:CollectStats()
    local powerType, powerToken = UnitPowerType("player")
    local powerLabel = POWER_LABELS[powerToken or ""] or (powerToken or "Resource")

    local _, str = SafeCall(UnitStat, "player", 1)
    local _, agi = SafeCall(UnitStat, "player", 2)
    local _, sta = SafeCall(UnitStat, "player", 3)
    local _, int = SafeCall(UnitStat, "player", 4)
    local _, spi = SafeCall(UnitStat, "player", 5)

    local _, effectiveArmor = SafeCall(UnitArmor, "player")

    local apBase, apPos, apNeg = SafeCall(UnitAttackPower, "player")
    local attackPower = (apBase or 0) + (apPos or 0) + (apNeg or 0)

    local rapBase, rapPos, rapNeg = SafeCall(UnitRangedAttackPower, "player")
    local rangedAP = (rapBase or 0) + (rapPos or 0) + (rapNeg or 0)

    local maxSpellPower = 0
    for school = 2, 7 do
        local sp = SafeCall(GetSpellBonusDamage, school) or 0
        if sp > maxSpellPower then maxSpellPower = sp end
    end
    local healingPower = SafeCall(GetSpellBonusHealing) or 0

    local meleeCrit = SafeCall(GetCritChance) or 0
    local rangedCrit = SafeCall(GetRangedCritChance) or 0
    local spellCrit = 0
    for school = 2, 7 do
        local sc = SafeCall(GetSpellCritChance, school) or 0
        if sc > spellCrit then spellCrit = sc end
    end

    local haste = SafeCall(GetHaste) or 0
    local mastery = SafeCall(GetMasteryEffect) or 0
    local versatility = (CR_VERSATILITY_DAMAGE_DONE and SafeCall(GetCombatRatingBonus, CR_VERSATILITY_DAMAGE_DONE)) or 0
    local hitBonus = (CR_HIT_MELEE and SafeCall(GetCombatRatingBonus, CR_HIT_MELEE))
        or SafeCall(GetHitModifier) or 0
    local dodge = SafeCall(GetDodgeChance) or 0
    local parry = SafeCall(GetParryChance) or 0
    local block = SafeCall(GetBlockChance) or 0

    -- Spell Resistances (2=Fire, 3=Nature, 4=Frost, 5=Shadow, 6=Arcane)
    local resistances = {}
    if UnitResistance then
        local _, rFire = SafeCall(UnitResistance, "player", 2)
        local _, rNature = SafeCall(UnitResistance, "player", 3)
        local _, rFrost = SafeCall(UnitResistance, "player", 4)
        local _, rShadow = SafeCall(UnitResistance, "player", 5)
        local _, rArcane = SafeCall(UnitResistance, "player", 6)
        resistances = {
            arcane = rArcane or 0,
            fire = rFire or 0,
            frost = rFrost or 0,
            nature = rNature or 0,
            shadow = rShadow or 0,
        }
    end

    return {
        health = UnitHealthMax("player") or 0,
        powerType = powerLabel,
        power = UnitPowerMax("player", powerType) or 0,
        armor = effectiveArmor or 0,
        strength = str or 0,
        agility = agi or 0,
        stamina = sta or 0,
        intellect = int or 0,
        spirit = (spi and spi > 0) and spi or nil,
        attackPower = attackPower,
        rangedAttackPower = (rangedAP > 0 and rangedAP ~= attackPower) and rangedAP or nil,
        spellPower = maxSpellPower,
        healingPower = (healingPower > 0 and healingPower ~= maxSpellPower) and healingPower or nil,
        meleeCrit = Round1(meleeCrit),
        rangedCrit = (rangedCrit > 0 and math.abs(rangedCrit - meleeCrit) >= 0.2) and Round1(rangedCrit) or nil,
        spellCrit = Round1(spellCrit),
        haste = (haste > 0) and Round1(haste) or nil,
        hit = (hitBonus > 0) and Round1(hitBonus) or nil,
        mastery = (mastery > 0) and Round1(mastery) or nil,
        versatility = (versatility > 0) and Round1(versatility) or nil,
        dodge = (dodge > 0) and Round1(dodge) or nil,
        parry = (parry > 0) and Round1(parry) or nil,
        block = (block > 0) and Round1(block) or nil,
        resistances = resistances,
    }
end

-- 3. Equipped Gear (Rarity, Compact Stats, Enchants, Gems, 2H-aware Off Hand)
function LE:CollectGear()
    local gear = {}

    local mainHandTwoHand = false
    local mhLink = GetInventoryItemLink("player", 16)
    local mhID = GetInventoryItemID("player", 16)
    if (mhLink or mhID) and GetItemInfoInstantCompat then
        local _, _, _, equipLoc = SafeCall(GetItemInfoInstantCompat, mhLink or mhID)
        if equipLoc == "INVTYPE_2HWEAPON" then
            mainHandTwoHand = true
        end
    end

    for _, slot in ipairs(EQUIP_SLOTS) do
        local slotID, slotName, isCosmetic = slot[1], slot[2], slot[3]
        local link = GetInventoryItemLink("player", slotID)
        local itemID = GetInventoryItemID("player", slotID)
        if itemID or link then
            local ilvl = link and SafeCall(GetDetailedItemLevelCompat, link) or nil
            local quality = GetInventoryItemQuality("player", slotID)
            local equipLoc = nil
            if GetItemInfoInstantCompat then
                local _, _, _, loc = SafeCall(GetItemInfoInstantCompat, link or itemID)
                equipLoc = loc
            end
            local enchantName, enchantID, gems, stats = InspectEquippedItem(slotID, link)
            table.insert(gear, {
                slot = slotName,
                slotID = slotID,
                isCosmetic = isCosmetic,
                empty = false,
                itemID = itemID,
                name = self:ItemNameFromLink(link, itemID),
                itemLevel = ilvl,
                quality = quality,
                qualityName = quality and self.QUALITY_LABELS[quality] or nil,
                equipLoc = equipLoc,
                enchant = enchantName,
                enchantID = enchantID,
                gems = (#gems > 0) and gems or nil,
                stats = (#stats > 0) and stats or nil,
            })
        else
            table.insert(gear, {
                slot = slotName,
                slotID = slotID,
                isCosmetic = isCosmetic,
                empty = true,
                coveredByTwoHand = (slotID == 17 and mainHandTwoHand) and true or nil,
            })
        end
    end
    return gear
end

-- 4. Specialization, Class Talents & Dual Spec / Saved Loadouts
function LE:CollectTalents()
    local result = {
        spec = self:GetCurrentSpecName(),
        talents = {},
        pointsSpent = 0,
        pointsUnspent = 0,
        loadoutString = nil,
        dualSpecUnlocked = false,
        activeTalentGroup = nil,
        savedLoadouts = {},
    }

    local activeConfigID = nil
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits then
        activeConfigID = SafeCall(C_ClassTalents.GetActiveConfigID)
        if activeConfigID then
            local exportStr = SafeCall(C_Traits.GenerateImportString, activeConfigID)
            if type(exportStr) == "string" and exportStr ~= "" then
                result.loadoutString = exportStr
            end
            local nodes, spent, unspent = self:ExtractTraitNodesFromConfig(activeConfigID)
            result.talents = nodes
            result.pointsSpent = spent
            result.pointsUnspent = unspent
        end
    end

    -- Check Classic-style Dual Spec talent groups if exposed
    if GetNumTalentGroups then
        local numGroups = SafeCall(GetNumTalentGroups) or 1
        result.dualSpecUnlocked = (numGroups >= 2)
        if GetActiveTalentGroup then
            result.activeTalentGroup = SafeCall(GetActiveTalentGroup)
        end
    end

    -- Scan saved combat trait loadouts (Dual Spec / multiple saved builds)
    if C_Traits and C_Traits.GetConfigsByType and Enum and Enum.TraitConfigType and Enum.TraitConfigType.Combat then
        local combatConfigs = SafeCall(C_Traits.GetConfigsByType, Enum.TraitConfigType.Combat)
        if type(combatConfigs) == "table" then
            if #combatConfigs >= 2 then
                result.dualSpecUnlocked = true
            end
            for _, cfgID in ipairs(combatConfigs) do
                if cfgID and cfgID ~= activeConfigID then
                    local nodes, spent, unspent, cfgName = self:ExtractTraitNodesFromConfig(cfgID)
                    if #nodes > 0 or (cfgName and cfgName ~= "") then
                        table.insert(result.savedLoadouts, {
                            configID = cfgID,
                            name = (cfgName and cfgName ~= "") and cfgName or ("Loadout #" .. tostring(cfgID)),
                            pointsSpent = spent,
                            pointsUnspent = unspent,
                            talents = nodes,
                        })
                    end
                end
            end
        end
    end

    -- Also check per-spec configs via C_ClassTalents.GetConfigIDsBySpecID if available
    if #result.savedLoadouts == 0 and C_ClassTalents and C_ClassTalents.GetConfigIDsBySpecID then
        local getNumSpecs = (C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializations) or GetNumSpecializations
        local getSpecInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
        local numSpecs = (getNumSpecs and SafeCall(getNumSpecs)) or 0
        local seenCfg = {}
        if activeConfigID then seenCfg[activeConfigID] = true end
        for sIdx = 1, numSpecs do
            local specID, specName = SafeCall(getSpecInfo, sIdx)
            if specID then
                local cfgIDs = SafeCall(C_ClassTalents.GetConfigIDsBySpecID, specID)
                if type(cfgIDs) == "table" then
                    for _, cfgID in ipairs(cfgIDs) do
                        if cfgID and not seenCfg[cfgID] then
                            seenCfg[cfgID] = true
                            local nodes, spent, unspent, cfgName = self:ExtractTraitNodesFromConfig(cfgID)
                            if #nodes > 0 or (cfgName and cfgName ~= "") then
                                table.insert(result.savedLoadouts, {
                                    configID = cfgID,
                                    spec = specName,
                                    name = (cfgName and cfgName ~= "") and cfgName or (specName or ("Loadout #" .. tostring(cfgID))),
                                    pointsSpent = spent,
                                    pointsUnspent = unspent,
                                    talents = nodes,
                                })
                            end
                        end
                    end
                end
            end
        end
        if #result.savedLoadouts > 0 then
            result.dualSpecUnlocked = true
        end
    end

    return result
end

-- 5. WoW: Forever Legacy Traits (deduplicated shared Legacy currency pool)
function LE:CollectLegacyTraits()
    local result = {
        pointsSpent = 0,
        pointsUnspent = 0,
        totalRanks = 0,
        trees = {},
        traits = {},
    }

    if not C_Traits or not C_Traits.GetConfigsByType or not Enum or not Enum.TraitConfigType then
        return result
    end

    local activeClassConfigID = C_ClassTalents and C_ClassTalents.GetActiveConfigID
        and SafeCall(C_ClassTalents.GetActiveConfigID) or nil
    local combatType = Enum.TraitConfigType.Combat
    local profType = Enum.TraitConfigType.Profession

    local seenConfig = {}
    local seenTrait = {}
    local seenCurrencyIDs = {}

    for typeName, typeVal in pairs(Enum.TraitConfigType) do
        if type(typeVal) == "number" and typeVal ~= combatType and typeVal ~= profType then
            local configIDs = SafeCall(C_Traits.GetConfigsByType, typeVal)
            if type(configIDs) == "table" then
                for _, cfgID in ipairs(configIDs) do
                    if cfgID and cfgID ~= activeClassConfigID and not seenConfig[cfgID] then
                        seenConfig[cfgID] = true
                        local nodes, spent, unspent, cfgName = self:ExtractTraitNodesFromConfig(cfgID, seenCurrencyIDs)
                        if #nodes > 0 or spent > 0 or unspent > 0 then
                            result.pointsSpent = result.pointsSpent + spent
                            result.pointsUnspent = result.pointsUnspent + unspent
                            local treeLabel = (cfgName and cfgName ~= "") and cfgName or tostring(typeName)
                            table.insert(result.trees, {
                                name = treeLabel,
                                configID = cfgID,
                                pointsSpent = spent,
                                pointsUnspent = unspent,
                                traits = nodes,
                            })
                            for _, n in ipairs(nodes) do
                                local key = tostring(n.id or n.name) .. ":" .. tostring(n.rank)
                                if not seenTrait[key] then
                                    seenTrait[key] = true
                                    result.totalRanks = result.totalRanks + (n.rank or 0)
                                    table.insert(result.traits, n)
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Sanity guard: if API still returned a multiple of totalRanks when all nodes cost 1pt
    if result.totalRanks > 0 and result.pointsSpent == result.totalRanks * 3 then
        result.pointsSpent = result.totalRanks
    end

    table.sort(result.traits, function(a, b) return a.name < b.name end)
    table.sort(result.trees, function(a, b) return a.name < b.name end)
    return result
end

-- 6. Riding Skill & Travel Forms
function LE:CollectRiding()
    local tiers = {
        { id = 90265, name = "Master Riding",     speed = 310 },
        { id = 34091, name = "Artisan Riding",    speed = 280 },
        { id = 34090, name = "Expert Riding",     speed = 150 },
        { id = 33391, name = "Journeyman Riding", speed = 100 },
        { id = 33388, name = "Apprentice Riding", speed = 60 },
    }

    local currentTier = "None"
    local maxGroundSpeed = 0
    for _, t in ipairs(tiers) do
        if HasKnownSpell(t.id) then
            currentTier = t.name
            maxGroundSpeed = t.speed
            break
        end
    end

    local racialSkills = {}
    local seenRacial = {}
    local function addRacial(name)
        name = Trim(name)
        if name ~= "" and not seenRacial[name] then
            seenRacial[name] = true
            table.insert(racialSkills, name)
        end
    end

    local racialSpellIDs = {
        { 824,   "Horse Riding" },
        { 826,   "Ram Riding" },
        { 10907, "Mechanostrider Piloting" },
        { 828,   "Tiger Riding" },
        { 825,   "Wolf Riding" },
        { 10906, "Skeletal Horse Riding" },
        { 18995, "Kodo Riding" },
        { 10861, "Raptor Riding" },
    }
    for _, sp in ipairs(racialSpellIDs) do
        if HasKnownSpell(sp[1]) then
            addRacial(sp[2])
        end
    end

    local function CheckSpellNameForRiding(spellName)
        if type(spellName) ~= "string" then return end
        local lower = spellName:lower()
        if lower:find("riding") or lower:find("piloting") or lower:find("horsemanship") or lower:find("galestrider") then
            if lower:find("journeyman") then
                if maxGroundSpeed < 100 then
                    currentTier = "Journeyman Riding"
                    maxGroundSpeed = 100
                end
            elseif lower:find("apprentice") then
                if maxGroundSpeed < 60 then
                    currentTier = "Apprentice Riding"
                    maxGroundSpeed = 60
                end
            elseif not lower:find("expert") and not lower:find("artisan") and not lower:find("master") then
                addRacial(spellName)
            end
        end
    end

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        local numLines = SafeCall(C_SpellBook.GetNumSpellBookSkillLines) or 0
        for i = 1, math.min(numLines, 2) do
            local lineInfo = SafeCall(C_SpellBook.GetSpellBookSkillLineInfo, i)
            if lineInfo and lineInfo.itemIndexOffset and lineInfo.numSpellBookItems then
                for slot = lineInfo.itemIndexOffset + 1, lineInfo.itemIndexOffset + lineInfo.numSpellBookItems do
                    local sName = SafeCall(C_SpellBook.GetSpellBookItemName, slot, bank)
                    CheckSpellNameForRiding(sName)
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        local numTabs = SafeCall(GetNumSpellTabs) or 0
        for i = 1, math.min(numTabs, 2) do
            local _, _, offset, numSlots = SafeCall(GetSpellTabInfo, i)
            if offset and numSlots then
                for slot = offset + 1, offset + numSlots do
                    local sName = SafeCall(GetSpellBookItemName, slot, "spell")
                    CheckSpellNameForRiding(sName)
                end
            end
        end
    end

    local ridingSkillRank, ridingSkillMax = nil, nil
    if GetNumSkillLines and GetSkillLineInfo then
        local num = SafeCall(GetNumSkillLines) or 0
        for i = 1, num do
            local name, isHeader, _, rank, _, _, maxRank = SafeCall(GetSkillLineInfo, i)
            if name and not isHeader then
                local lower = name:lower()
                if lower == "riding" then
                    ridingSkillRank, ridingSkillMax = rank, maxRank
                    if (rank or 0) >= 150 and maxGroundSpeed < 100 then
                        currentTier = "Journeyman Riding"
                        maxGroundSpeed = 100
                    elseif (rank or 0) >= 75 and maxGroundSpeed < 60 then
                        currentTier = "Apprentice Riding"
                        maxGroundSpeed = 60
                    end
                elseif lower:find("riding") or lower:find("piloting") or lower:find("horsemanship") then
                    addRacial(name)
                end
            end
        end
    end

    local travelBonuses = {}
    local bonusSpells = {
        { 783,   "Travel Form (+40%)" },
        { 1066,  "Aquatic Form" },
        { 2645,  "Ghost Wolf (+40%)" },
        { 13819, "Summon Warhorse (60%)" },
        { 23214, "Summon Charger (100%)" },
        { 5784,  "Summon Felsteed (60%)" },
        { 23161, "Summon Dreadsteed (100%)" },
    }
    for _, sp in ipairs(bonusSpells) do
        if HasKnownSpell(sp[1]) then
            table.insert(travelBonuses, sp[2])
        end
    end

    table.sort(racialSkills)
    return {
        tier = currentTier,
        speedPercent = maxGroundSpeed,
        skillRank = ridingSkillRank,
        skillMax = ridingSkillMax,
        racialSkills = racialSkills,
        travelBonuses = travelBonuses,
    }
end

-- 7. Professions, Specializations, Recipes & Profession Cooldowns
function LE:CacheOpenProfession()
    if not C_TradeSkillUI or not C_TradeSkillUI.GetBaseProfessionInfo then return end

    local baseInfo = SafeCall(C_TradeSkillUI.GetBaseProfessionInfo)
    if not baseInfo or not baseInfo.professionName or baseInfo.professionName == "" then return end

    local childInfo = C_TradeSkillUI.GetChildProfessionInfo and SafeCall(C_TradeSkillUI.GetChildProfessionInfo)
    local profName = baseInfo.professionName
    local baseID = baseInfo.professionID
    local childID = childInfo and childInfo.professionID

    local recipeIDs = (C_TradeSkillUI.GetAllRecipeIDs and SafeCall(C_TradeSkillUI.GetAllRecipeIDs))
        or (C_TradeSkillUI.GetFilteredRecipeIDs and SafeCall(C_TradeSkillUI.GetFilteredRecipeIDs))
    if not recipeIDs or #recipeIDs == 0 then return end

    local learned, unlearned, cooldowns = {}, {}, {}
    local seen = {}
    local now = time()

    for _, recipeID in ipairs(recipeIDs) do
        local info = SafeCall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        if info and info.name and not seen[recipeID] then
            local belongs = true
            if C_TradeSkillUI.IsRecipeInSkillLine and (baseID or childID) then
                local inBase = baseID and SafeCall(C_TradeSkillUI.IsRecipeInSkillLine, recipeID, baseID)
                local inChild = childID and SafeCall(C_TradeSkillUI.IsRecipeInSkillLine, recipeID, childID)
                belongs = (inBase == true) or (inChild == true)
            end
            if belongs then
                seen[recipeID] = true
                if info.learned then
                    table.insert(learned, {
                        id = recipeID,
                        name = info.name,
                        difficulty = info.difficulty,
                    })
                    if C_TradeSkillUI.GetRecipeCooldown then
                        local cdRemaining = SafeCall(C_TradeSkillUI.GetRecipeCooldown, recipeID)
                        if type(cdRemaining) == "number" and cdRemaining > 60 then
                            table.insert(cooldowns, {
                                name = info.name,
                                profession = profName,
                                expiresAt = now + math.floor(cdRemaining),
                                remainingSeconds = math.floor(cdRemaining),
                            })
                        end
                    end
                else
                    table.insert(unlearned, info.name)
                end
            end
        end
    end

    if #learned == 0 then
        for _, recipeID in ipairs(recipeIDs) do
            local info = SafeCall(C_TradeSkillUI.GetRecipeInfo, recipeID)
            if info and info.learned and info.name then
                table.insert(learned, {
                    id = recipeID,
                    name = info.name,
                    difficulty = info.difficulty,
                })
            end
        end
    end

    table.sort(learned, function(a, b) return a.name < b.name end)
    table.sort(unlearned)

    local db = self:GetCharDB()
    db.recipes = db.recipes or {}
    db.recipes[profName] = {
        updatedAt = now,
        skillLevel = (childInfo and childInfo.skillLevel) or baseInfo.skillLevel,
        maxSkillLevel = (childInfo and childInfo.maxSkillLevel) or baseInfo.maxSkillLevel,
        recipes = learned,
        unlearnedCount = #unlearned,
        cooldowns = (#cooldowns > 0) and cooldowns or nil,
    }
end

function LE:CollectProfessions(includeRecipes)
    local profs = {}
    local seenNames = {}
    local db = self:GetCharDB()

    if GetProfessions and GetProfessionInfo then
        local p1, p2, arch, fish, cook, firstAid = SafeCall(GetProfessions)
        local indices = { p1, p2, arch, fish, cook, firstAid }
        for _, idx in ipairs(indices) do
            if idx then
                local name, _, skillLevel, maxSkillLevel = SafeCall(GetProfessionInfo, idx)
                if name and not seenNames[name] then
                    seenNames[name] = true
                    local entry = {
                        name = name,
                        rank = skillLevel or 0,
                        maxRank = maxSkillLevel or 0,
                    }
                    local cached = db.recipes and db.recipes[name]
                    if cached then
                        entry.recipeCount = #(cached.recipes or {})
                        entry.unlearnedCount = cached.unlearnedCount
                        entry.recipesUpdatedAt = self:FormatTimestamp(cached.updatedAt)
                        if includeRecipes then
                            entry.recipes = cached.recipes
                        end
                    end
                    table.insert(profs, entry)
                end
            end
        end
    end

    -- Detect known profession specializations
    local specializations = {}
    for _, sp in ipairs(PROF_SPEC_SPELLS) do
        if HasKnownSpell(sp[1]) then
            table.insert(specializations, sp[2])
        end
    end
    table.sort(specializations)

    local otherSkills = {}
    if GetNumSkillLines and GetSkillLineInfo then
        local num = SafeCall(GetNumSkillLines) or 0
        for i = 1, num do
            local name, isHeader, _, rank, _, _, maxRank = SafeCall(GetSkillLineInfo, i)
            if name and not isHeader and not seenNames[name] and (maxRank or 0) > 1 then
                table.insert(otherSkills, {
                    name = name,
                    rank = rank or 0,
                    maxRank = maxRank or 0,
                })
            end
        end
    end

    return {
        professions = profs,
        specializations = specializations,
        otherSkills = otherSkills,
    }
end

-- 8. Dungeon & Raid Lockouts
function LE:CollectLockouts()
    local lockouts = {}
    if not GetNumSavedInstances or not GetSavedInstanceInfo then return lockouts end

    local num = SafeCall(GetNumSavedInstances) or 0
    for i = 1, num do
        local name, id, reset, _, locked, extended, _, isRaid, maxPlayers, difficultyName, numEncounters, encounterProgress =
            SafeCall(GetSavedInstanceInfo, i)
        if name and (locked or extended) and (reset or 0) > 0 then
            table.insert(lockouts, {
                name = name,
                id = id,
                isRaid = isRaid and true or false,
                difficulty = difficultyName or "",
                maxPlayers = maxPlayers or 0,
                progress = encounterProgress or 0,
                totalBosses = numEncounters or 0,
                resetSeconds = reset,
                resetIn = self:FormatDuration(reset),
                extended = extended and true or false,
            })
        end
    end

    table.sort(lockouts, function(a, b) return a.name < b.name end)
    return lockouts
end

-- 9. Bags, Personal Bank, Warband Bank & Guild Bank (with BoE/Soulbound + Vendor/Auctionator Valuation)
local function DetermineBindLabel(bindType, isBound)
    if isBound then return "Soulbound" end
    if bindType == 2 then return "BoE" end
    if bindType == 3 then return "BoU" end
    if bindType == 4 then return "Quest" end
    if bindType == 1 then return "Soulbound" end
    return "Tradeable"
end

local function ScanContainerList(bagIDs)
    if not C_Container or not C_Container.GetContainerNumSlots then
        return { totalSlots = 0, freeSlots = 0, usedSlots = 0, vendorValueCopper = 0, ahValueCopper = 0, items = {}, boeItems = {} }
    end

    local totalSlots, freeSlots = 0, 0
    local totalVendorCopper, totalAHCopper = 0, 0
    local aggregated = {}

    for _, bagID in ipairs(bagIDs) do
        local numSlots = SafeCall(C_Container.GetContainerNumSlots, bagID) or 0
        if numSlots > 0 then
            totalSlots = totalSlots + numSlots
            for slot = 1, numSlots do
                local info = SafeCall(C_Container.GetContainerItemInfo, bagID, slot)
                if info and info.itemID then
                    local id = info.itemID
                    local count = info.stackCount or 1
                    local isBound = info.isBound and true or false
                    local itemName, _, quality, ilvl, _, itemType, itemSubType, _, _, _, sellPrice, _, _, bindType =
                        SafeCall(GetItemInfoCompat, info.hyperlink or id)

                    local bindLabel = DetermineBindLabel(bindType, isBound)
                    local key = tostring(id) .. ":" .. bindLabel
                    local unitVendor = tonumber(sellPrice) or 0
                    local unitAH = (bindLabel ~= "Soulbound" and bindLabel ~= "Quest")
                        and LE:GetAuctionatorPrice(id, info.hyperlink) or nil

                    totalVendorCopper = totalVendorCopper + (unitVendor * count)
                    if unitAH then
                        totalAHCopper = totalAHCopper + (unitAH * count)
                    end

                    if not aggregated[key] then
                        aggregated[key] = {
                            itemID = id,
                            name = itemName or LE:ItemNameFromLink(info.hyperlink, id),
                            count = 0,
                            quality = info.quality or quality or 1,
                            itemLevel = ilvl,
                            category = itemType or "Other",
                            subCategory = itemSubType or "",
                            bind = bindLabel,
                            vendorPrice = (unitVendor > 0) and unitVendor or nil,
                            ahPrice = unitAH,
                        }
                    end
                    aggregated[key].count = aggregated[key].count + count
                else
                    freeSlots = freeSlots + 1
                end
            end
        end
    end

    local list, boeList = {}, {}
    for _, item in pairs(aggregated) do
        table.insert(list, item)
        if item.bind == "BoE" and (item.quality or 1) >= 2 then
            table.insert(boeList, {
                itemID = item.itemID,
                name = item.name,
                count = item.count,
                quality = item.quality,
                itemLevel = item.itemLevel,
                ahPrice = item.ahPrice,
            })
        end
    end

    table.sort(list, function(a, b)
        if a.category ~= b.category then return a.category < b.category end
        if a.name ~= b.name then return a.name < b.name end
        return (a.bind or "") < (b.bind or "")
    end)
    table.sort(boeList, function(a, b)
        if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
        return a.name < b.name
    end)

    return {
        totalSlots = totalSlots,
        freeSlots = freeSlots,
        usedSlots = totalSlots - freeSlots,
        vendorValueCopper = totalVendorCopper,
        vendorValue = LE:FormatMoney(totalVendorCopper),
        ahValueCopper = (totalAHCopper > 0) and totalAHCopper or nil,
        ahValue = (totalAHCopper > 0) and LE:FormatMoney(totalAHCopper) or nil,
        items = list,
        boeItems = (#boeList > 0) and boeList or nil,
    }
end

function LE:CollectBags()
    local bagIDs = {}
    local equippedBags = {}
    local maxBag = NUM_BAG_SLOTS or 4

    for i = 0, maxBag do
        table.insert(bagIDs, i)
        local slots = (C_Container and C_Container.GetContainerNumSlots)
            and (SafeCall(C_Container.GetContainerNumSlots, i) or 0) or 0
        local bagName
        if i == 0 then
            bagName = "Backpack"
        elseif slots > 0 then
            bagName = (C_Container and C_Container.GetBagName and SafeCall(C_Container.GetBagName, i))
                or ("Bag " .. i)
        else
            bagName = "Empty Bag Slot"
        end
        table.insert(equippedBags, {
            bagID = i,
            name = bagName,
            slots = slots,
        })
    end

    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then
        local rID = Enum.BagIndex.ReagentBag
        table.insert(bagIDs, rID)
        local rSlots = (C_Container and C_Container.GetContainerNumSlots)
            and (SafeCall(C_Container.GetContainerNumSlots, rID) or 0) or 0
        if rSlots > 0 then
            local rName = (C_Container and C_Container.GetBagName and SafeCall(C_Container.GetBagName, rID))
                or "Reagent Bag"
            table.insert(equippedBags, {
                bagID = rID,
                name = rName,
                slots = rSlots,
                isReagentBag = true,
            })
        end
    end

    if Enum and Enum.BagIndex and Enum.BagIndex.Keyring then
        table.insert(bagIDs, Enum.BagIndex.Keyring)
    end

    local result = ScanContainerList(bagIDs)
    result.equippedBags = equippedBags
    local db = self:GetCharDB()
    if result.totalSlots > 0 and not self.isLoggingOut then
        result.updatedAt = time()
        db.bags = result
        return result
    end
    if db.bags and (db.bags.totalSlots or 0) > 0 then
        return db.bags
    end
    result.updatedAt = time()
    return result
end

function LE:CacheBank()
    local personalIDs = {}
    local seen = {}
    local function addID(id)
        if type(id) == "number" and not seen[id] then
            seen[id] = true
            table.insert(personalIDs, id)
        end
    end

    local B = Enum and Enum.BagIndex
    if B then
        addID(B.CharacterBankTab_1)
        addID(B.CharacterBankTab_2)
        addID(B.CharacterBankTab_3)
        addID(B.CharacterBankTab_4)
        addID(B.CharacterBankTab_5)
        addID(B.CharacterBankTab_6)
        addID(B.Bank)
        addID(B.BankBag_1)
        addID(B.BankBag_2)
        addID(B.BankBag_3)
        addID(B.BankBag_4)
        addID(B.BankBag_5)
        addID(B.BankBag_6)
        addID(B.BankBag_7)
        addID(B.Reagentbank)
    else
        addID(-1)
        for i = 5, 11 do addID(i) end
    end

    local scanned = ScanContainerList(personalIDs)
    if scanned.totalSlots > 0 then
        scanned.updatedAt = time()
        self:GetCharDB().bank = scanned
    end

    if B and B.AccountBankTab_1 then
        local wbIDs = {
            B.AccountBankTab_1, B.AccountBankTab_2, B.AccountBankTab_3,
            B.AccountBankTab_4, B.AccountBankTab_5,
        }
        local wbScanned = ScanContainerList(wbIDs)
        if wbScanned.totalSlots > 0 then
            wbScanned.updatedAt = time()
            self:GetCharDB().warbandBank = wbScanned
        end
    end
end

function LE:CollectBank()
    if self.bankOpen then
        self:CacheBank()
    end
    local db = self:GetCharDB()
    return {
        personal = db.bank,
        warband = db.warbandBank,
    }
end

function LE:CacheGuildBank()
    if not GetNumGuildBankTabs or not GetGuildBankItemLink then return end
    local numTabs = SafeCall(GetNumGuildBankTabs) or 0
    if numTabs <= 0 then return end

    local guildName = GetGuildInfo("player") or "Guild"
    local money = (GetGuildBankMoney and SafeCall(GetGuildBankMoney)) or 0
    local slotsPerTab = MAX_GUILDBANK_SLOTS_PER_TAB or 98
    local currentTab = GetCurrentGuildBankTab and SafeCall(GetCurrentGuildBankTab) or nil

    local db = self:GetCharDB()
    local existing = db.guildBank
    local sameGuild = (type(existing) == "table" and existing.guild == guildName)
    local tabItems = (sameGuild and type(existing.tabItems) == "table") and existing.tabItems or {}
    local tabMeta = (sameGuild and type(existing.tabMeta) == "table") and existing.tabMeta or {}

    -- Preserve cached money if GetGuildBankMoney returns 0 before initial sync
    if money == 0 and sameGuild and (existing.moneyCopper or 0) > 0 and not currentTab then
        money = existing.moneyCopper
    end

    for tab = 1, numTabs do
        local tabName, _, isViewable = SafeCall(GetGuildBankTabInfo, tab)
        if isViewable ~= false then
            local scanned = {}
            local tabUsed = 0
            for slot = 1, slotsPerTab do
                local link = SafeCall(GetGuildBankItemLink, tab, slot)
                if link then
                    tabUsed = tabUsed + 1
                    local _, count = SafeCall(GetGuildBankItemInfo, tab, slot)
                    count = count or 1
                    local id = self:ItemIDFromLink(link) or 0
                    local itemName, _, quality, ilvl, _, itemType, _, _, _, _, sellPrice, _, _, bindType =
                        SafeCall(GetItemInfoCompat, link)
                    local bindLabel = DetermineBindLabel(bindType, false)
                    table.insert(scanned, {
                        itemID = (id > 0) and id or nil,
                        name = itemName or self:ItemNameFromLink(link, id),
                        count = count,
                        quality = quality or 1,
                        itemLevel = ilvl,
                        category = itemType or "Other",
                        bind = bindLabel,
                        vendorPrice = (sellPrice and sellPrice > 0) and sellPrice or nil,
                    })
                end
            end

            -- Only overwrite a tab's cached items if it is the currently open tab, has items, or was never cached yet
            if (tab == currentTab) or (tabUsed > 0) or (tabItems[tab] == nil) then
                tabItems[tab] = scanned
                tabMeta[tab] = {
                    tab = tab,
                    name = (tabName and tabName ~= "") and tabName or ("Tab " .. tab),
                    usedSlots = tabUsed,
                    totalSlots = slotsPerTab,
                }
            elseif tabMeta[tab] and tabName and tabName ~= "" then
                tabMeta[tab].name = tabName
            end
        end
    end

    -- Rebuild merged items & slot counts across all cached tabs
    local tabs, aggregated = {}, {}
    local totalSlots, usedSlots = 0, 0
    for tab = 1, numTabs do
        local meta = tabMeta[tab]
        if meta then
            table.insert(tabs, meta)
            totalSlots = totalSlots + (meta.totalSlots or slotsPerTab)
            usedSlots = usedSlots + (meta.usedSlots or 0)
        end
        for _, it in ipairs(tabItems[tab] or {}) do
            local key = (it.itemID and it.itemID > 0)
                and (tostring(it.itemID) .. ":" .. (it.bind or ""))
                or ((it.name or "Unknown") .. ":" .. (it.bind or ""))
            if not aggregated[key] then
                aggregated[key] = {
                    itemID = it.itemID,
                    name = it.name,
                    count = 0,
                    quality = it.quality,
                    itemLevel = it.itemLevel,
                    category = it.category,
                    bind = it.bind,
                    vendorPrice = it.vendorPrice,
                }
            end
            aggregated[key].count = aggregated[key].count + (it.count or 1)
        end
    end

    local items = {}
    for _, item in pairs(aggregated) do
        table.insert(items, item)
    end
    table.sort(items, function(a, b)
        if a.category ~= b.category then return a.category < b.category end
        return a.name < b.name
    end)

    db.guildBank = {
        updatedAt = time(),
        guild = guildName,
        moneyCopper = money,
        money = self:FormatMoney(money),
        usedSlots = usedSlots,
        totalSlots = totalSlots,
        tabs = tabs,
        tabMeta = tabMeta,
        tabItems = tabItems,
        items = items,
    }
end

function LE:CollectGuildBank()
    if self.guildBankOpen then
        self:CacheGuildBank()
    end
    return self:GetCharDB().guildBank
end

-- 10. Event-Cached Mailbox
function LE:CacheMailbox(allowEmpty)
    if not GetInboxNumItems or not GetInboxHeaderInfo then return end

    local numItems, totalItems = SafeCall(GetInboxNumItems)
    numItems = numItems or 0
    totalItems = totalItems or numItems

    -- Avoid wiping cached mail on initial MAIL_SHOW frame before MAIL_INBOX_UPDATE delivers inbox items
    local existing = self:GetCharDB().mailbox
    if numItems == 0 and totalItems == 0 and not allowEmpty and existing and ((existing.mailCount or 0) > 0 or (existing.moneyCopper or 0) > 0) then
        return
    end

    local moneyCopper = 0
    local codCopper = 0
    local codCount = 0
    local unreadCount = 0
    local soonestExpiryDays = nil
    local aggregated = {}
    local maxAttach = ATTACHMENTS_MAX_RECEIVE or 12

    for i = 1, numItems do
        local _, _, _, _, money, codAmount, daysLeft, hasItem, wasRead = SafeCall(GetInboxHeaderInfo, i)
        moneyCopper = moneyCopper + (money or 0)
        if (codAmount or 0) > 0 then
            codCount = codCount + 1
            codCopper = codCopper + codAmount
        end
        if not wasRead then
            unreadCount = unreadCount + 1
        end
        if type(daysLeft) == "number" and daysLeft > 0 then
            if not soonestExpiryDays or daysLeft < soonestExpiryDays then
                soonestExpiryDays = daysLeft
            end
        end

        if hasItem and hasItem > 0 and GetInboxItem then
            for a = 1, maxAttach do
                local name, r2, r3, r4, r5 = SafeCall(GetInboxItem, i, a)
                if name then
                    local link = GetInboxItemLink and SafeCall(GetInboxItemLink, i, a)
                    local linkID = self:ItemIDFromLink(link)
                    local itemID, count, quality

                    if type(r2) == "number" and (linkID == nil or r2 == linkID or type(r4) == "number") then
                        itemID = linkID or r2
                        count = tonumber(r4) or 1
                        quality = tonumber(r5) or 1
                    else
                        itemID = linkID or 0
                        count = tonumber(r3) or 1
                        quality = tonumber(r4) or 1
                    end

                    local infoName, _, infoQual, ilvl, _, itemType, itemSubType, _, _, _, sellPrice, _, _, bindType =
                        SafeCall(GetItemInfoCompat, link or itemID)
                    local bindLabel = DetermineBindLabel(bindType, false)
                    local key = ((itemID and itemID > 0) and tostring(itemID) or name) .. ":" .. bindLabel

                    if not aggregated[key] then
                        aggregated[key] = {
                            itemID = (itemID and itemID > 0) and itemID or nil,
                            name = infoName or name,
                            count = 0,
                            quality = infoQual or quality or 1,
                            itemLevel = ilvl,
                            category = itemType or "Other",
                            subCategory = itemSubType or "",
                            bind = bindLabel,
                            vendorPrice = (sellPrice and sellPrice > 0) and sellPrice or nil,
                        }
                    end
                    aggregated[key].count = aggregated[key].count + count
                end
            end
        end
    end

    local items = {}
    for _, item in pairs(aggregated) do
        table.insert(items, item)
    end
    table.sort(items, function(a, b)
        if a.category ~= b.category then return a.category < b.category end
        return a.name < b.name
    end)

    self:GetCharDB().mailbox = {
        updatedAt = time(),
        mailCount = numItems,
        totalMailCount = totalItems,
        unreadCount = unreadCount,
        moneyCopper = moneyCopper,
        money = self:FormatMoney(moneyCopper),
        codCount = codCount,
        codCopper = codCopper,
        codTotal = self:FormatMoney(codCopper),
        soonestExpiryDays = soonestExpiryDays and Round1(soonestExpiryDays) or nil,
        items = items,
    }
end

function LE:CollectMailbox()
    if self.mailOpen then
        self:CacheMailbox(false)
    end
    return self:GetCharDB().mailbox
end

-- 11. Event-Cached Active Auction House Listings
function LE:CacheAuctions(allowEmpty)
    local listings = {}
    local activeCount, soldCount = 0, 0
    local totalBuyoutCopper, totalSoldCopper = 0, 0
    local captured = false

    if C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions and C_AuctionHouse.GetOwnedAuctionInfo then
        local num = SafeCall(C_AuctionHouse.GetNumOwnedAuctions)
        if type(num) == "number" then
            captured = true
            local soldStatus = (Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold) or 1
            for i = 1, num do
                local info = SafeCall(C_AuctionHouse.GetOwnedAuctionInfo, i)
                if info then
                    local itemID = info.itemKey and info.itemKey.itemID or nil
                    local keyInfo = info.itemKey and C_AuctionHouse.GetItemKeyInfo
                        and SafeCall(C_AuctionHouse.GetItemKeyInfo, info.itemKey)
                    local itemName = (keyInfo and keyInfo.itemName)
                        or (itemID and SafeCall(GetItemInfoCompat, itemID))
                        or (itemID and ("Item #" .. tostring(itemID)))
                        or "Unknown Item"
                    local isCommodity = (keyInfo and keyInfo.isCommodity) and true or false
                    local qty = info.quantity or 1
                    local buyout = info.buyoutAmount or 0
                    local bid = info.bidAmount or 0
                    local totalPrice = isCommodity and (buyout * qty) or buyout
                    if totalPrice == 0 and bid > 0 then
                        totalPrice = isCommodity and (bid * qty) or bid
                    end

                    local isSold = (info.status == soldStatus)
                    if isSold then
                        soldCount = soldCount + 1
                        totalSoldCopper = totalSoldCopper + totalPrice
                    else
                        activeCount = activeCount + 1
                        totalBuyoutCopper = totalBuyoutCopper + totalPrice
                    end

                    local timeLabel
                    if info.timeLeftSeconds and info.timeLeftSeconds > 0 then
                        timeLabel = self:FormatDuration(info.timeLeftSeconds)
                    elseif info.timeLeft ~= nil then
                        timeLabel = MODERN_AH_TIME_LABELS[info.timeLeft] or ""
                    end

                    table.insert(listings, {
                        itemID = itemID,
                        name = itemName,
                        quantity = qty,
                        isCommodity = isCommodity,
                        unitOrListingBuyoutCopper = buyout,
                        totalValueCopper = totalPrice,
                        totalValue = self:FormatMoney(totalPrice),
                        bidCopper = bid,
                        status = isSold and "Sold" or "Active",
                        timeLeft = timeLabel,
                    })
                end
            end
        end
    end

    if not captured and GetNumAuctionItems and GetAuctionItemInfo then
        local batch = SafeCall(GetNumAuctionItems, "owner")
        if type(batch) == "number" then
            captured = true
            for i = 1, batch do
                local name, _, count, _, _, _, _, minBid, _, buyoutPrice, bidAmount, _, _, _, _, saleStatus, itemID =
                    SafeCall(GetAuctionItemInfo, "owner", i)
                if name then
                    local qty = count or 1
                    local buyout = buyoutPrice or 0
                    local bid = (bidAmount and bidAmount > 0) and bidAmount or (minBid or 0)
                    local val = (buyout > 0) and buyout or bid
                    local isSold = (saleStatus == 1)

                    if isSold then
                        soldCount = soldCount + 1
                        totalSoldCopper = totalSoldCopper + val
                    else
                        activeCount = activeCount + 1
                        totalBuyoutCopper = totalBuyoutCopper + val
                    end

                    local timeBand = GetAuctionItemTimeLeft and SafeCall(GetAuctionItemTimeLeft, "owner", i)
                    table.insert(listings, {
                        itemID = itemID,
                        name = name,
                        quantity = qty,
                        isCommodity = false,
                        unitOrListingBuyoutCopper = buyout,
                        totalValueCopper = val,
                        totalValue = self:FormatMoney(val),
                        bidCopper = bid,
                        status = isSold and "Sold" or "Active",
                        timeLeft = timeBand and LEGACY_AH_TIME_LABELS[timeBand] or nil,
                    })
                end
            end
        end
    end

    if not captured then return end

    -- Avoid wiping cached listings on initial AUCTION_HOUSE_SHOW before OWNED_AUCTIONS_UPDATED returns
    local existing = self:GetCharDB().auctions
    if activeCount == 0 and soldCount == 0 and not allowEmpty and existing and ((existing.activeCount or 0) > 0 or (existing.soldCount or 0) > 0) then
        return
    end

    table.sort(listings, function(a, b)
        if a.status ~= b.status then return a.status < b.status end
        if a.name ~= b.name then return a.name < b.name end
        return (a.totalValueCopper or 0) > (b.totalValueCopper or 0)
    end)

    self:GetCharDB().auctions = {
        updatedAt = time(),
        activeCount = activeCount,
        soldCount = soldCount,
        totalBuyoutCopper = totalBuyoutCopper,
        totalBuyout = self:FormatMoney(totalBuyoutCopper),
        totalSoldCopper = totalSoldCopper,
        totalSold = self:FormatMoney(totalSoldCopper),
        listings = listings,
    }
end

function LE:CollectAuctions()
    if self.ahOpen then
        self:CacheAuctions(false)
    end
    return self:GetCharDB().auctions
end

-- 12. Event-Cached Unlocked Flight Paths
function LE:CacheFlightPaths()
    local discovered = {}
    local foundAny = false

    if NumTaxiNodes and TaxiNodeName and TaxiNodeGetType then
        local num = SafeCall(NumTaxiNodes) or 0
        for i = 1, num do
            local nType = SafeCall(TaxiNodeGetType, i)
            if nType == "CURRENT" or nType == "REACHABLE" or nType == "DISTANT" then
                local nName = Trim(SafeCall(TaxiNodeName, i))
                if not self:IsInternalFlightNode(nName) then
                    discovered[nName] = true
                    foundAny = true
                end
            end
        end
    end

    if not foundAny and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
        local mapID = (GetTaxiMapID and SafeCall(GetTaxiMapID))
            or (C_Map and C_Map.GetBestMapForUnit and SafeCall(C_Map.GetBestMapForUnit, "player"))
        if mapID then
            local nodes = SafeCall(C_TaxiMap.GetAllTaxiNodes, mapID)
            if type(nodes) == "table" then
                local stCur = Enum and Enum.FlightPathState and Enum.FlightPathState.Current or 0
                local stReach = Enum and Enum.FlightPathState and Enum.FlightPathState.Reachable or 1
                for _, node in ipairs(nodes) do
                    if node and node.name and (node.state == stCur or node.state == stReach) then
                        local nName = Trim(node.name)
                        if not self:IsInternalFlightNode(nName) then
                            discovered[nName] = true
                            foundAny = true
                        end
                    end
                end
            end
        end
    end

    if not foundAny then return end

    local continent = GetCurrentContinentName()
    local db = self:GetCharDB()
    db.flightPaths = db.flightPaths or { continents = {}, continentUpdatedAt = {} }
    db.flightPaths.continents = db.flightPaths.continents or {}
    db.flightPaths.continentUpdatedAt = db.flightPaths.continentUpdatedAt or {}
    db.flightPaths.continents[continent] = db.flightPaths.continents[continent] or {}

    for nodeName in pairs(discovered) do
        db.flightPaths.continents[continent][nodeName] = true
    end

    local now = time()
    db.flightPaths.updatedAt = now
    db.flightPaths.continentUpdatedAt[continent] = now
end

function LE:CollectFlightPaths()
    local cached = self:GetCharDB().flightPaths
    if not cached or not cached.continents then
        return nil
    end

    local continents = {}
    local totalCount = 0
    for cName, nodeSet in pairs(cached.continents) do
        local nodes = {}
        for nName, known in pairs(nodeSet) do
            if known and not self:IsInternalFlightNode(nName) then
                table.insert(nodes, nName)
            end
        end
        table.sort(nodes)
        if #nodes > 0 then
            totalCount = totalCount + #nodes
            table.insert(continents, {
                name = cName,
                count = #nodes,
                updatedAt = cached.continentUpdatedAt and cached.continentUpdatedAt[cName]
                    and self:FormatTimestamp(cached.continentUpdatedAt[cName]) or nil,
                nodes = nodes,
            })
        end
    end

    table.sort(continents, function(a, b) return a.name < b.name end)
    return {
        totalCount = totalCount,
        updatedAt = cached.updatedAt,
        continents = continents,
    }
end

-- 13. Active & Completed Quests
function LE:CollectActiveQuests()
    local quests = {}
    if not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries then return quests end

    local numEntries = SafeCall(C_QuestLog.GetNumQuestLogEntries) or 0
    local currentHeader = "General"

    for i = 1, numEntries do
        local info = SafeCall(C_QuestLog.GetInfo, i)
        if info then
            if info.isHeader then
                currentHeader = info.title or "General"
            elseif not info.isHidden and info.questID and info.questID > 0 then
                local isComplete = SafeCall(C_QuestLog.IsComplete, info.questID) and true or false
                local objectives = {}
                local rawObj = SafeCall(C_QuestLog.GetQuestObjectives, info.questID)
                if rawObj then
                    for _, obj in ipairs(rawObj) do
                        if obj.text and obj.text ~= "" then
                            table.insert(objectives, {
                                text = obj.text,
                                finished = obj.finished and true or false,
                            })
                        end
                    end
                end

                table.insert(quests, {
                    questID = info.questID,
                    title = info.title or ("Quest #" .. info.questID),
                    level = info.level or 0,
                    zone = currentHeader,
                    isComplete = isComplete,
                    objectives = objectives,
                })
            end
        end
    end
    return quests
end

function LE:CollectCompletedQuests(includeIDs)
    local ids = (C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs)
        and SafeCall(C_QuestLog.GetAllCompletedQuestIDs)
        or {}

    local count = #ids
    if includeIDs then
        local copy = {}
        for i = 1, count do copy[i] = ids[i] end
        table.sort(copy)
        return { count = count, ids = copy }
    end

    return { count = count }
end

-- 14. Reputations
function LE:CollectReputations()
    local reps = {}
    if not C_Reputation or not C_Reputation.GetNumFactions then return reps end

    local collapsedIndices = {}
    local i = 1
    while i <= (SafeCall(C_Reputation.GetNumFactions) or 0) do
        local data = SafeCall(C_Reputation.GetFactionDataByIndex, i)
        if data and data.isHeader and data.isCollapsed then
            table.insert(collapsedIndices, i)
            if C_Reputation.ExpandFactionHeader then
                SafeCall(C_Reputation.ExpandFactionHeader, i)
            end
        end
        i = i + 1
    end

    local total = SafeCall(C_Reputation.GetNumFactions) or 0
    for idx = 1, total do
        local data = SafeCall(C_Reputation.GetFactionDataByIndex, idx)
        if data and data.name and (not data.isHeader or data.isHeaderWithRep) then
            local reaction = data.reaction or 4
            local minVal = data.currentReactionThreshold or 0
            local maxVal = data.nextReactionThreshold or 0
            local curVal = data.currentStanding or 0
            table.insert(reps, {
                name = data.name,
                factionID = data.factionID,
                standing = STANDING_LABELS[reaction] or ("Rank " .. tostring(reaction)),
                reaction = reaction,
                progress = curVal - minVal,
                max = maxVal - minVal,
            })
        end
    end

    if C_Reputation.CollapseFactionHeader then
        for idx = #collapsedIndices, 1, -1 do
            SafeCall(C_Reputation.CollapseFactionHeader, collapsedIndices[idx])
        end
    end

    return reps
end

-- 15. Currencies
function LE:CollectCurrencies()
    local currencies = {}
    if not C_CurrencyInfo or not C_CurrencyInfo.GetCurrencyListSize then return currencies end

    local size = SafeCall(C_CurrencyInfo.GetCurrencyListSize) or 0
    for i = 1, size do
        local info = SafeCall(C_CurrencyInfo.GetCurrencyListInfo, i)
        if info and not info.isHeader and (info.quantity or 0) > 0 then
            table.insert(currencies, {
                name = info.name,
                quantity = info.quantity,
                maxQuantity = info.maxQuantity,
            })
        end
    end
    return currencies
end

-- 16. Mounts, Pets & Toys
function LE:CollectCollections()
    local mounts, pets, toys = {}, {}, {}

    if C_MountJournal and C_MountJournal.GetMountIDs then
        local mountIDs = SafeCall(C_MountJournal.GetMountIDs) or {}
        for _, mID in ipairs(mountIDs) do
            local name, _, _, _, _, _, _, _, _, _, isCollected = SafeCall(C_MountJournal.GetMountInfoByID, mID)
            if isCollected and name then
                table.insert(mounts, name)
            end
        end
        table.sort(mounts)
    end

    if C_PetJournal and C_PetJournal.GetNumPets then
        local numPets = SafeCall(C_PetJournal.GetNumPets) or 0
        local seenPet = {}
        for i = 1, numPets do
            local petID, _, owned, customName, level, _, _, speciesName = SafeCall(C_PetJournal.GetPetInfoByIndex, i)
            if owned and speciesName and not seenPet[petID or i] then
                seenPet[petID or i] = true
                local label = speciesName
                if customName and customName ~= "" and customName ~= speciesName then
                    label = string.format("%s (%s)", speciesName, customName)
                end
                if level and level > 1 then
                    label = label .. " Lv" .. level
                end
                table.insert(pets, label)
            end
        end
        table.sort(pets)
    end

    if C_ToyBox and C_ToyBox.GetToyFromIndex and PlayerHasToy then
        local toyUI = _G.ToyBox
        local uiShown = toyUI and toyUI.IsShown and SafeCall(toyUI.IsShown, toyUI)
        local prevCollected, prevUncollected, prevUnusable
        local changedFilters = false

        -- Force Toy Box index initialization & bypass active filters when UI isn't open
        if not uiShown then
            if C_ToyBox.GetCollectedShown then prevCollected = SafeCall(C_ToyBox.GetCollectedShown) end
            if C_ToyBox.GetUncollectedShown then prevUncollected = SafeCall(C_ToyBox.GetUncollectedShown) end
            if C_ToyBox.GetUnusableShown then prevUnusable = SafeCall(C_ToyBox.GetUnusableShown) end

            if C_ToyBox.SetCollectedShown then SafeCall(C_ToyBox.SetCollectedShown, true); changedFilters = true end
            if C_ToyBox.SetUncollectedShown then SafeCall(C_ToyBox.SetUncollectedShown, false); changedFilters = true end
            if C_ToyBox.SetUnusableShown then SafeCall(C_ToyBox.SetUnusableShown, true); changedFilters = true end
            if C_ToyBox.SetFilterString then SafeCall(C_ToyBox.SetFilterString, ""); changedFilters = true end
            if C_ToyBox.SetAllSourceTypeFilters then SafeCall(C_ToyBox.SetAllSourceTypeFilters, true); changedFilters = true end
            if C_ToyBox.SetAllExpansionTypeFilters then SafeCall(C_ToyBox.SetAllExpansionTypeFilters, true); changedFilters = true end
            if C_ToyBox.ForceToyRefilter then SafeCall(C_ToyBox.ForceToyRefilter) end
        else
            if C_ToyBox.ForceToyRefilter then SafeCall(C_ToyBox.ForceToyRefilter) end
        end

        local numFiltered = (C_ToyBox.GetNumFilteredToys and SafeCall(C_ToyBox.GetNumFilteredToys)) or 0
        local numTotal = (C_ToyBox.GetNumToys and SafeCall(C_ToyBox.GetNumToys)) or 0
        local scanMax = math.max(numFiltered, numTotal)
        local seenToy = {}

        for i = 1, scanMax do
            local itemID = SafeCall(C_ToyBox.GetToyFromIndex, i)
            if itemID and itemID > 0 and not seenToy[itemID] and SafeCall(PlayerHasToy, itemID) then
                seenToy[itemID] = true
                local _, toyName = SafeCall(C_ToyBox.GetToyInfo, itemID)
                if not toyName or toyName == "" then
                    toyName = SafeCall(GetItemInfoCompat, itemID)
                end
                if not toyName or toyName == "" then
                    toyName = "Toy #" .. tostring(itemID)
                end
                table.insert(toys, toyName)
            end
        end

        -- Restore user's Toy Box UI filters
        if changedFilters then
            if prevCollected ~= nil and C_ToyBox.SetCollectedShown then SafeCall(C_ToyBox.SetCollectedShown, prevCollected) end
            if prevUncollected ~= nil and C_ToyBox.SetUncollectedShown then SafeCall(C_ToyBox.SetUncollectedShown, prevUncollected) end
            if prevUnusable ~= nil and C_ToyBox.SetUnusableShown then SafeCall(C_ToyBox.SetUnusableShown, prevUnusable) end
            if C_ToyBox.ForceToyRefilter then SafeCall(C_ToyBox.ForceToyRefilter) end
        end

        table.sort(toys)
    end

    -- Cache account-wide mounts, pets & toys and use cached fallback during early-login or teardown
    local accDB = self:GetAccountDB()
    local function SyncAccountList(field, list)
        if #list > 0 then
            accDB[field] = {
                updatedAt = time(),
                items = list,
            }
            return list
        elseif accDB[field] and type(accDB[field].items) == "table" and #accDB[field].items > 0 then
            local copy = {}
            for _, itemVal in ipairs(accDB[field].items) do
                table.insert(copy, itemVal)
            end
            return copy
        end
        return list
    end

    mounts = SyncAccountList("mounts", mounts)
    pets = SyncAccountList("pets", pets)
    toys = SyncAccountList("toys", toys)

    return {
        mounts = mounts,
        pets = pets,
        toys = toys,
    }
end

-- 17. Earned Titles
function LE:CollectTitles()
    local activeTitle = nil
    local earned = {}

    if not GetNumTitles or not IsTitleKnown or not GetTitleName then
        return { active = nil, count = 0, earned = {} }
    end

    local currentID = GetCurrentTitle and SafeCall(GetCurrentTitle) or -1
    if currentID and currentID > 0 then
        local tName = SafeCall(GetTitleName, currentID)
        if tName then
            local safeFull = self:GetFullPlayerName():gsub("%%", "%%%%")
            activeTitle = Trim(tName:gsub("%%s", safeFull))
        end
    end

    local numTitles = SafeCall(GetNumTitles) or 0
    local seen = {}
    for titleID = 1, numTitles do
        if SafeCall(IsTitleKnown, titleID) then
            local rawName = SafeCall(GetTitleName, titleID)
            if rawName and rawName ~= "" then
                local clean = Trim(rawName:gsub("%%s", "<Name>"))
                if clean ~= "" and not seen[clean] then
                    seen[clean] = true
                    table.insert(earned, clean)
                end
            end
        end
    end

    table.sort(earned)
    return {
        active = activeTitle,
        count = #earned,
        earned = earned,
    }
end
