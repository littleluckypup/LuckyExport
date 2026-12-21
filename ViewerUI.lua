local _, LE = ...

local VIEWER_TABS = {
    { key = "overview",    label = "Overview" },
    { key = "gear",        label = "Gear & Build" },
    { key = "quests",      label = "Quests & World" },
    { key = "inventory",   label = "Inventory" },
    { key = "professions", label = "Professions" },
    { key = "alts",        label = "Alts & UI" },
}

local QUALITY_HEX = {
    [0] = "9d9d9d",
    [1] = "ffffff",
    [2] = "1eff00",
    [3] = "3fa2ff",
    [4] = "c678ff",
    [5] = "ff9c2a",
    [6] = "e6cc80",
    [7] = "00ccff",
}

local REP_HEX = {
    [1] = "ef4444", [2] = "ef4444", [3] = "f97316", [4] = "eab308",
    [5] = "22c55e", [6] = "14b8a6", [7] = "38bdf8", [8] = "c084fc",
}

local COLOR_BLUE = "|cff89CFF0"
local COLOR_PURPLE = "|cffB388FF"
local COLOR_GOLD = "|cffffd100"
local COLOR_GREEN = "|cff34d399"
local COLOR_WARN = "|cfffbbf24"
local COLOR_MUTED = "|cff9aa8c4"
local COLOR_WHITE = "|cffffffff"
local COLOR_END = "|r"

local function QColor(q)
    return "|cff" .. (QUALITY_HEX[q] or "ffffff")
end

local function MatchesFilter(text, filter)
    if not filter or filter == "" then return true end
    return tostring(text or ""):lower():find(filter, 1, true) ~= nil
end

local function GetSortedCharKeys()
    local keys = {}
    local chars = (LuckyExportDB and LuckyExportDB.chars) or {}
    local curKey = LE:GetCharKey()
    local seenCur = false
    for k in pairs(chars) do
        table.insert(keys, k)
        if k == curKey then seenCur = true end
    end
    if not seenCur then
        table.insert(keys, curKey)
    end
    table.sort(keys, function(a, b)
        if a == curKey then return true end
        if b == curKey then return false end
        local ca = chars[a]
        local cb = chars[b]
        local la = (ca and ca.summary and ca.summary.level) or (ca and ca.lastSnapshot and ca.lastSnapshot.overview and ca.lastSnapshot.overview.level) or 0
        local lb = (cb and cb.summary and cb.summary.level) or (cb and cb.lastSnapshot and cb.lastSnapshot.overview and cb.lastSnapshot.overview.level) or 0
        if la ~= lb then return la > lb end
        return a < b
    end)
    return keys
end

local function GetSnapshotForKey(charKey)
    local curKey = LE:GetCharKey()
    if charKey == curKey then
        local snap = LE:SaveFullSnapshot()
        if snap then return snap end
    end

    local charData = LuckyExportDB and LuckyExportDB.chars and LuckyExportDB.chars[charKey]
    if not charData then
        return { overview = { name = charKey, level = 0, class = "Unknown" } }
    end

    if charData.lastSnapshot then
        local snap = charData.lastSnapshot
        if not snap.alts and LE.CollectAlts then
            snap.alts = LE:CollectAlts()
        end
        if not snap.altLedger and LE.CollectAltLedger then
            snap.altLedger = LE:CollectAltLedger()
        end
        return snap
    end

    -- Hydrate partial snapshot from summary + cached subtables for alts that haven't run /le save yet
    local s = charData.summary or {}
    local snap = {
        overview = {
            name = s.name or charKey,
            realm = s.realm or "",
            level = s.level or 0,
            race = s.race or "",
            class = s.class or "",
            spec = s.spec,
            faction = s.faction or "",
            zone = s.zone or "Unknown",
            subZone = "",
            hearthstone = "",
            goldCopper = s.goldCopper or 0,
            gold = s.gold or LE:FormatMoney(s.goldCopper or 0),
            exportedAt = s.updatedAt and LE:FormatTimestamp(s.updatedAt) or "summary only",
        },
        bags = charData.bags,
        bank = (charData.bank or charData.warbandBank) and { personal = charData.bank, warband = charData.warbandBank } or nil,
        guildBank = charData.guildBank,
        mailbox = charData.mailbox,
        auctions = charData.auctions,
        skills = s.professions and { professions = s.professions, specializations = {}, otherSkills = {} } or nil,
        alts = LE.CollectAlts and LE:CollectAlts() or nil,
        altLedger = LE.CollectAltLedger and LE:CollectAltLedger() or nil,
        _summaryOnly = true,
    }
    return snap
end

-- Helper to build pooled visual lines inside the Viewer scroll frame
local function ResetLines(f)
    for _, fs in ipairs(f.linePool or {}) do
        fs:Hide()
        fs:SetText("")
    end
    for _, btn in ipairs(f.rowBtnPool or {}) do
        btn:Hide()
    end
    f.activeLines = 0
    f.activeRowBtns = 0
    f.cursorY = -6
end

local function AddLine(f, text, fontObj, indent, extraGap)
    f.linePool = f.linePool or {}
    f.activeLines = (f.activeLines or 0) + 1
    local fs = f.linePool[f.activeLines]
    if not fs then
        fs = f.scrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetWordWrap(true)
        f.linePool[f.activeLines] = fs
    end
    fs:SetFontObject(fontObj or GameFontHighlightSmall)
    indent = indent or 0
    local width = (f.contentWidth or 710) - indent
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 6 + indent, f.cursorY)
    fs:SetWidth(width)
    fs:SetHeight(0)
    fs:SetText(text or "")
    fs:Show()

    local h = fs:GetStringHeight() or 14
    if h < 13 then h = 13 end
    f.cursorY = f.cursorY - h - (extraGap or 3)
end

local function AddHeader(f, title)
    if f.cursorY < -10 then
        f.cursorY = f.cursorY - 6
    end
    AddLine(f, COLOR_BLUE .. title .. COLOR_END, GameFontNormal, 0, 4)
end

local function AddSubHeader(f, title)
    AddLine(f, COLOR_PURPLE .. title .. COLOR_END, GameFontNormalSmall, 4, 2)
end

local function AddClickableRow(f, text, onClickFn)
    f.rowBtnPool = f.rowBtnPool or {}
    f.activeRowBtns = (f.activeRowBtns or 0) + 1
    local btn = f.rowBtnPool[f.activeRowBtns]
    if not btn then
        btn = CreateFrame("Button", nil, f.scrollChild)
        btn:EnableMouseWheel(false)
        btn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", btn, "LEFT", 6, 0)
        fs:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        btn.label = fs
        f.rowBtnPool[f.activeRowBtns] = btn
    end
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 4, f.cursorY)
    btn:SetSize((f.contentWidth or 710) - 4, 20)
    btn.label:SetText(text or "")
    btn:SetScript("OnClick", onClickFn)
    btn:Show()
    f.cursorY = f.cursorY - 22
end

-- =========================================================================
-- TAB RENDERERS
-- =========================================================================
local function RenderOverview(f, snap)
    local ov = snap.overview or {}
    local rawSpec = ov.spec or (snap.talents and snap.talents.spec)
    local spec = LE.CleanSpecName and LE:CleanSpecName(rawSpec, ov.class) or rawSpec
    local specStr = spec and (" " .. spec) or ""
    local tagStr = (ov.ruleset and ov.ruleset ~= "") and (" [" .. ov.ruleset .. "]") or ""

    AddHeader(f, (ov.name or "Character") .. tagStr .. "  —  Lv " .. tostring(ov.level or "?") .. " " .. (ov.race or "") .. specStr .. " " .. (ov.class or ""))

    if snap._summaryOnly then
        AddLine(f, COLOR_WARN .. "Summary snapshot only — log into this character and run /le save for full gear, quests, and stats." .. COLOR_END, nil, 6, 4)
    end

    local line1 = {}
    if ov.guild then table.insert(line1, "Guild: <" .. ov.guild .. "> (" .. (ov.guildRank or "Member") .. ")") end
    local loc = (ov.subZone and ov.subZone ~= "") and ((ov.zone or "") .. " - " .. ov.subZone) or (ov.zone or "Unknown")
    table.insert(line1, "Location: " .. COLOR_WHITE .. loc .. COLOR_END)
    if ov.hearthstone and ov.hearthstone ~= "" then
        table.insert(line1, "Hearth: " .. ov.hearthstone)
    end
    AddLine(f, table.concat(line1, "  |  "), nil, 6)

    local line2 = {
        "Gold: " .. COLOR_GOLD .. (ov.gold or LE:FormatMoney(ov.goldCopper or 0)) .. COLOR_END,
    }
    if ov.equippedItemLevel then table.insert(line2, "Equipped iLvl: " .. COLOR_BLUE .. ov.equippedItemLevel .. COLOR_END) end
    if snap.completedQuests then table.insert(line2, "Quests Done: " .. COLOR_WHITE .. (snap.completedQuests.count or 0) .. COLOR_END) end
    if ov.playedTotal then table.insert(line2, "/played: " .. ov.playedTotal) end
    AddLine(f, table.concat(line2, "  |  "), nil, 6)

    if ov.xpMax and ov.xpMax > 0 then
        local pct = math.floor((ov.xp / ov.xpMax) * 100)
        local rested = (ov.restedXP and ov.restedXP > 0) and (COLOR_BLUE .. " (Rested: +" .. ov.restedXP .. ")" .. COLOR_END) or ""
        AddLine(f, string.format("Experience: %d / %d (%d%%)%s", ov.xp or 0, ov.xpMax, pct, rested), nil, 6)
    end
    if ov.exportedAt then
        AddLine(f, COLOR_MUTED .. "Snapshot: " .. ov.exportedAt .. COLOR_END, nil, 6)
    end

    if snap.stats then
        local st = snap.stats
        AddHeader(f, "Combat Stats & Resistances")
        AddLine(f, string.format("Vitals: %s%d HP%s  |  %s%d %s%s  |  %d Armor",
            COLOR_GREEN, st.health or 0, COLOR_END, COLOR_BLUE, st.power or 0, st.powerType or "Power", COLOR_END, st.armor or 0), nil, 6)
        local prim = { "Str " .. (st.strength or 0), "Agi " .. (st.agility or 0), "Sta " .. (st.stamina or 0), "Int " .. (st.intellect or 0) }
        if st.spirit then table.insert(prim, "Spi " .. st.spirit) end
        AddLine(f, "Attributes: " .. table.concat(prim, "  |  "), nil, 6)

        local off = {}
        if (st.attackPower or 0) > 0 then table.insert(off, "AP " .. st.attackPower) end
        if st.rangedAttackPower then table.insert(off, "Ranged AP " .. st.rangedAttackPower) end
        if (st.spellPower or 0) > 0 then table.insert(off, "Spell Power " .. st.spellPower) end
        if st.healingPower then table.insert(off, COLOR_GREEN .. "Healing " .. st.healingPower .. COLOR_END) end
        table.insert(off, string.format("Crit %.1f%% (Spell %.1f%%)", st.meleeCrit or 0, st.spellCrit or 0))
        if st.hit then table.insert(off, string.format("Hit %.1f%%", st.hit)) end
        if st.haste then table.insert(off, string.format("Haste %.1f%%", st.haste)) end
        if st.dodge then table.insert(off, string.format("Dodge %.1f%%", st.dodge)) end
        AddLine(f, "Offense & Defense: " .. table.concat(off, "  |  "), nil, 6)

        if st.resistances then
            local r = st.resistances
            AddLine(f, string.format("Resistances: Arcane %d | Fire %d | Frost %d | Nature %d | Shadow %d",
                r.arcane or 0, r.fire or 0, r.frost or 0, r.nature or 0, r.shadow or 0), nil, 6)
        end
    end

    if snap.buffs and #snap.buffs > 0 then
        AddHeader(f, "Active Buffs (" .. #snap.buffs .. ")")
        local parts = {}
        for _, b in ipairs(snap.buffs) do
            local s = b.name .. (b.stacks and (" x" .. b.stacks) or "") .. (b.remaining and (" (" .. b.remaining .. ")") or "")
            table.insert(parts, s)
        end
        AddLine(f, table.concat(parts, "  |  "), nil, 6)
    end

    if snap.cooldowns and #snap.cooldowns > 0 then
        AddHeader(f, "Active Cooldowns")
        local parts = {}
        for _, cd in ipairs(snap.cooldowns) do
            table.insert(parts, cd.name .. " " .. COLOR_WARN .. "(" .. cd.remaining .. ")" .. COLOR_END)
        end
        AddLine(f, table.concat(parts, "  |  "), nil, 6)
    end

    if snap.riding then
        local rd = snap.riding
        AddHeader(f, "Riding & Travel")
        local sp = (rd.speedPercent and rd.speedPercent > 0) and (" (+" .. rd.speedPercent .. "%)") or ""
        AddLine(f, "Riding Tier: " .. COLOR_BLUE .. (rd.tier or "None") .. sp .. COLOR_END, nil, 6)
        if rd.racialSkills and #rd.racialSkills > 0 then
            AddLine(f, "Racial Riding: " .. table.concat(rd.racialSkills, ", "), nil, 6)
        end
        if rd.travelBonuses and #rd.travelBonuses > 0 then
            AddLine(f, "Class Travel Spells: " .. table.concat(rd.travelBonuses, ", "), nil, 6)
        end
    end

    if snap.pvp then
        local p = snap.pvp
        AddHeader(f, "PvP & Honor")
        local rStr = (p.rank and p.rank > 0) and string.format("%s (Rank %d — %.1f%%)", p.rankName or "", p.rank, p.rankProgressPercent or 0) or "Unranked"
        AddLine(f, string.format("Rank: %s  |  Lifetime HKs: %d  |  This Week: %d HK (%d Honor)",
            rStr, p.lifetimeHK or 0, p.thisWeekHK or 0, p.thisWeekHonor or 0), nil, 6)
    end

    AddHeader(f, "Instance Lockouts")
    if not snap.lockouts or #snap.lockouts == 0 then
        AddLine(f, COLOR_MUTED .. "None active" .. COLOR_END, nil, 6)
    else
        for _, lo in ipairs(snap.lockouts) do
            AddLine(f, string.format("%s (%s) — %d/%d bosses — resets in %s%s%s",
                lo.name, lo.difficulty or "", lo.progress or 0, lo.totalBosses or 0, COLOR_WARN, lo.resetIn or "?", COLOR_END), nil, 6)
        end
    end
end

local function RenderGear(f, snap, filter)
    AddHeader(f, "Equipped Gear")
    if not snap.gear or #snap.gear == 0 then
        AddLine(f, COLOR_MUTED .. "No equipped gear recorded in this snapshot." .. COLOR_END, nil, 6)
    else
        local emptyCombat = {}
        for _, item in ipairs(snap.gear) do
            if item.empty then
                if not item.coveredByTwoHand and not item.isCosmetic then
                    table.insert(emptyCombat, item.slot)
                end
            else
                local statStr = (item.stats and #item.stats > 0) and table.concat(item.stats, ", ") or ""
                local blob = (item.slot or "") .. " " .. (item.name or "") .. " " .. statStr .. " " .. (item.enchant or "")
                if MatchesFilter(blob, filter) then
                    local parts = {}
                    if item.itemLevel then table.insert(parts, "iLvl " .. item.itemLevel) end
                    if statStr ~= "" then table.insert(parts, COLOR_MUTED .. statStr .. COLOR_END) end
                    if item.enchant then table.insert(parts, COLOR_GREEN .. "Enchant: " .. item.enchant .. COLOR_END) end
                    if item.gems and #item.gems > 0 then table.insert(parts, COLOR_BLUE .. "Gems: " .. table.concat(item.gems, ", ") .. COLOR_END) end
                    local extra = (#parts > 0) and ("  (" .. table.concat(parts, " | ") .. ")") or ""
                    AddLine(f, string.format("%s%-10s%s %s%s%s%s",
                        COLOR_MUTED, item.slot .. ":", COLOR_END, QColor(item.quality), item.name, COLOR_END, extra), nil, 6)
                end
            end
        end
        if #emptyCombat > 0 and filter == "" then
            AddLine(f, COLOR_WARN .. "Empty Combat Slots: " .. table.concat(emptyCombat, ", ") .. COLOR_END, nil, 6, 4)
        end
    end

    if snap.equipmentSets and #snap.equipmentSets > 0 then
        AddHeader(f, "Saved Equipment Sets (" .. #snap.equipmentSets .. ")")
        for _, eq in ipairs(snap.equipmentSets) do
            local tag = eq.isEquipped and (COLOR_GREEN .. " [EQUIPPED]" .. COLOR_END) or ""
            AddLine(f, eq.name .. tag .. " (" .. (eq.numItems or 0) .. " items)", nil, 6)
        end
    end

    if snap.talents then
        local t = snap.talents
        AddHeader(f, "Talents & Dual Spec")
        local dual = t.dualSpecUnlocked and (COLOR_GREEN .. "Unlocked" .. COLOR_END) or (COLOR_MUTED .. "Not unlocked" .. COLOR_END)
        AddLine(f, string.format("Points: %d spent / %d unspent  |  Dual Spec: %s",
            t.pointsSpent or 0, t.pointsUnspent or 0, dual), nil, 6)
        if t.talents and #t.talents > 0 then
            local parts = {}
            for _, n in ipairs(t.talents) do
                if MatchesFilter(n.name, filter) then
                    table.insert(parts, (n.maxRank and n.maxRank > 1) and (n.name .. " (" .. n.rank .. "/" .. n.maxRank .. ")") or n.name)
                end
            end
            if #parts > 0 then AddLine(f, table.concat(parts, ", "), nil, 6) end
        end
        for _, lo in ipairs(t.savedLoadouts or {}) do
            AddLine(f, COLOR_PURPLE .. "Saved Loadout — " .. lo.name .. " (" .. (lo.pointsSpent or 0) .. " pts)" .. COLOR_END, nil, 6)
        end
    end

    if snap.legacyTraits then
        local lt = snap.legacyTraits
        AddHeader(f, "WoW: Forever Legacy Traits")
        AddLine(f, string.format("Legacy Points: %s%d spent%s | %d unspent", COLOR_PURPLE, lt.pointsSpent or 0, COLOR_END, lt.pointsUnspent or 0), nil, 6)
        if lt.traits and #lt.traits > 0 then
            local parts = {}
            for _, tr in ipairs(lt.traits) do
                table.insert(parts, (tr.maxRank and tr.maxRank > 1) and (tr.name .. " (" .. tr.rank .. "/" .. tr.maxRank .. ")") or tr.name)
            end
            AddLine(f, table.concat(parts, ", "), nil, 6)
        end
    end

    if snap.utilitySpells and #snap.utilitySpells > 0 then
        local matched = {}
        for _, sp in ipairs(snap.utilitySpells) do
            if MatchesFilter(sp, filter) then table.insert(matched, sp) end
        end
        if #matched > 0 then
            AddHeader(f, "Utility & Class Spells (" .. #matched .. ")")
            AddLine(f, table.concat(matched, ", "), nil, 6)
        end
    end
end

local function RenderQuests(f, snap, filter)
    AddHeader(f, "Active Quests (" .. #(snap.activeQuests or {}) .. ")")
    if not snap.activeQuests or #snap.activeQuests == 0 then
        AddLine(f, COLOR_MUTED .. "Quest log is empty." .. COLOR_END, nil, 6)
    else
        local lastZone
        for _, q in ipairs(snap.activeQuests) do
            if MatchesFilter((q.zone or "") .. " " .. (q.title or "") .. " " .. tostring(q.questID or ""), filter) then
                if q.zone ~= lastZone then
                    AddSubHeader(f, q.zone or "General")
                    lastZone = q.zone
                end
                local badge = q.isComplete and (COLOR_GREEN .. " [READY TO TURN IN]" .. COLOR_END) or ""
                AddLine(f, string.format("[Lv %d] %s %s#%d%s%s", q.level or 0, q.title or "?", COLOR_MUTED, q.questID or 0, COLOR_END, badge), nil, 10)
                if not q.isComplete and q.objectives and #q.objectives > 0 then
                    local parts = {}
                    for _, o in ipairs(q.objectives) do
                        local prefix = o.finished and (COLOR_GREEN .. "[x] ") or (COLOR_MUTED .. "[ ] ")
                        table.insert(parts, prefix .. (o.text or "") .. COLOR_END)
                    end
                    AddLine(f, table.concat(parts, "  |  "), nil, 18)
                end
            end
        end
    end

    if snap.reputations and #snap.reputations > 0 then
        AddHeader(f, "Reputations")
        for _, r in ipairs(snap.reputations) do
            if (r.reaction ~= 4 or (r.progress or 0) ~= 0) and MatchesFilter(r.name .. " " .. (r.standing or ""), filter) then
                local hex = REP_HEX[r.reaction] or "ffffff"
                local prog = (r.standing == "Exalted") and "Exalted" or string.format("%s (%d / %d)", r.standing or "", r.progress or 0, r.max or 0)
                AddLine(f, string.format("%s: |cff%s%s|r", r.name, hex, prog), nil, 6)
            end
        end
    end

    if snap.flightPaths and snap.flightPaths.continents and #snap.flightPaths.continents > 0 then
        AddHeader(f, "Unlocked Flight Paths (" .. (snap.flightPaths.totalCount or 0) .. ")")
        for _, c in ipairs(snap.flightPaths.continents) do
            local matched = {}
            for _, n in ipairs(c.nodes or {}) do
                if MatchesFilter(c.name .. " " .. n, filter) then table.insert(matched, n) end
            end
            if #matched > 0 then
                AddSubHeader(f, c.name .. " (" .. #matched .. ")")
                AddLine(f, table.concat(matched, " | "), nil, 10)
            end
        end
    end

    if snap.exploration and (snap.exploration.totalZones or 0) > 0 then
        local ex = snap.exploration
        AddHeader(f, string.format("World Exploration (%d/%d zones completed)", ex.completedCount or 0, ex.totalZones or 0))
        if ex.completedZones and #ex.completedZones > 0 then
            AddLine(f, COLOR_GREEN .. "Completed: " .. COLOR_END .. table.concat(ex.completedZones, ", "), nil, 6)
        end
        for _, z in ipairs(ex.inProgressZones or {}) do
            if (z.percent or 0) > 0 and MatchesFilter(z.zone .. " " .. table.concat(z.missing or {}, " "), filter) then
                local miss = (z.missing and #z.missing > 0) and (" — Needs: " .. table.concat(z.missing, ", ")) or ""
                AddLine(f, string.format("%s: %s (%d%%)%s", z.zone, z.progress or "", z.percent or 0, miss), nil, 6)
            end
        end
    end

    if snap.achievements then
        local ach = snap.achievements
        AddHeader(f, string.format("Achievements (%d/%d completed)", ach.completedCount or 0, ach.totalCount or 0))
        local lc = ach.legacyChallenges
        if lc and (lc.totalCount or 0) > 0 then
            AddLine(f, string.format("%sLegacy Challenges:%s %d / %d completed", COLOR_PURPLE, COLOR_END, lc.completedCount or 0, lc.totalCount or 0), nil, 6)
        end
        for _, a in ipairs(ach.nearComplete or {}) do
            if MatchesFilter(a.name .. " " .. (a.category or ""), filter) then
                local tag = a.tracked and (COLOR_PURPLE .. "[Tracked] " .. COLOR_END) or ""
                local miss = (a.missing and #a.missing > 0) and (" | Missing: " .. table.concat(a.missing, ", ")) or ""
                AddLine(f, string.format("%s%s — %s (%d%%)%s", tag, a.name, a.progress or "", a.percent or 0, miss), nil, 6)
            end
        end
    end

    if snap.titles then
        AddHeader(f, "Earned Titles (" .. (snap.titles.count or #(snap.titles.earned or {})) .. ")")
        if snap.titles.active then AddLine(f, "Active: " .. COLOR_PURPLE .. snap.titles.active .. COLOR_END, nil, 6) end
        if snap.titles.earned and #snap.titles.earned > 0 then
            AddLine(f, table.concat(snap.titles.earned, ", "), nil, 6)
        end
    end
end

local function RenderContainerBlock(f, title, container, filter, emptyHint)
    if not container then
        AddHeader(f, title)
        AddLine(f, COLOR_MUTED .. (emptyHint or "Not cached yet — open once in-game.") .. COLOR_END, nil, 6)
        return
    end
    local stamp = container.updatedAt and (" — " .. LE:FormatTimestamp(container.updatedAt)) or ""
    AddHeader(f, string.format("%s (%d/%d slots%s)", title, container.usedSlots or 0, container.totalSlots or 0, stamp))

    local valBits = {}
    if (container.vendorValueCopper or 0) > 0 then
        table.insert(valBits, "Vendor: " .. COLOR_GOLD .. (container.vendorValue or LE:FormatMoney(container.vendorValueCopper)) .. COLOR_END)
    end
    if (container.ahValueCopper or 0) > 0 then
        table.insert(valBits, "Auctionator Est: " .. COLOR_GREEN .. (container.ahValue or LE:FormatMoney(container.ahValueCopper)) .. COLOR_END)
    end
    if #valBits > 0 then AddLine(f, table.concat(valBits, "  |  "), nil, 6) end

    if container.equippedBags and #container.equippedBags > 0 and filter == "" then
        local bParts = {}
        for _, b in ipairs(container.equippedBags) do
            table.insert(bParts, (b.slots > 0) and (b.name .. " (" .. b.slots .. ")") or (COLOR_WARN .. "Empty (0)" .. COLOR_END))
        end
        AddLine(f, COLOR_MUTED .. "Bags: " .. COLOR_END .. table.concat(bParts, " | "), nil, 6)
    end

    local byCat, order = {}, {}
    local matchCount = 0
    for _, item in ipairs(container.items or {}) do
        local blob = (item.name or "") .. " " .. (item.category or "") .. " " .. (item.bind or "")
        if MatchesFilter(blob, filter) then
            matchCount = matchCount + 1
            local cat = item.category or "Other"
            if not byCat[cat] then byCat[cat] = {}; table.insert(order, cat) end
            local boeTag = (item.bind == "BoE" and (item.quality or 1) >= 2) and (COLOR_GREEN .. "[BoE]" .. COLOR_END) or ""
            local qty = (item.count and item.count > 1) and (" x" .. item.count) or ""
            table.insert(byCat[cat], QColor(item.quality) .. item.name .. COLOR_END .. qty .. (boeTag ~= "" and (" " .. boeTag) or ""))
        end
    end

    if matchCount == 0 then
        AddLine(f, COLOR_MUTED .. (filter ~= "" and "No matching items." or "Empty.") .. COLOR_END, nil, 6)
    else
        for _, cat in ipairs(order) do
            AddLine(f, COLOR_PURPLE .. cat .. ": " .. COLOR_END .. table.concat(byCat[cat], ", "), nil, 6)
        end
    end
end

local function RenderInventory(f, snap, filter)
    if snap.currencies and #snap.currencies > 0 then
        local cParts = {}
        for _, c in ipairs(snap.currencies) do
            if MatchesFilter(c.name, filter) then
                table.insert(cParts, c.name .. ": " .. COLOR_BLUE .. c.quantity .. COLOR_END)
            end
        end
        if #cParts > 0 then
            AddHeader(f, "Currencies")
            AddLine(f, table.concat(cParts, "  |  "), nil, 6)
        end
    end

    RenderContainerBlock(f, "Bags", snap.bags, filter)
    RenderContainerBlock(f, "Personal Bank", snap.bank and snap.bank.personal or nil, filter, "Open your bank once in-game to cache.")
    if snap.bank and snap.bank.warband then
        RenderContainerBlock(f, "Warband Bank", snap.bank.warband, filter)
    end
    if snap.guildBank then
        RenderContainerBlock(f, "Guild Bank <" .. (snap.guildBank.guild or "Guild") .. "> — " .. (snap.guildBank.money or "0c"), snap.guildBank, filter)
    end

    AddHeader(f, "Mailbox")
    if not snap.mailbox then
        AddLine(f, COLOR_MUTED .. "Open a mailbox once in-game to cache." .. COLOR_END, nil, 6)
    else
        local mb = snap.mailbox
        AddLine(f, string.format("%d mail(s)  |  Attached Gold: %s%s%s  |  Unread: %d",
            mb.mailCount or 0, COLOR_GOLD, mb.money or "0c", COLOR_END, mb.unreadCount or 0), nil, 6)
        if mb.items and #mb.items > 0 then
            RenderContainerBlock(f, "Mailbox Attachments", { usedSlots = #mb.items, totalSlots = #mb.items, items = mb.items }, filter)
        end
    end

    AddHeader(f, "Auction House Listings")
    if not snap.auctions then
        AddLine(f, COLOR_MUTED .. "Open the Auction House once in-game to cache." .. COLOR_END, nil, 6)
    else
        local ah = snap.auctions
        AddLine(f, string.format("Active: %d (%s%s%s)  |  Sold Pending: %d (%s%s%s)",
            ah.activeCount or 0, COLOR_GOLD, ah.totalBuyout or "0c", COLOR_END,
            ah.soldCount or 0, COLOR_GREEN, ah.totalSold or "0c", COLOR_END), nil, 6)
        for _, l in ipairs(ah.listings or {}) do
            if MatchesFilter((l.name or "") .. " " .. (l.status or ""), filter) then
                local stColor = (l.status == "Sold") and COLOR_GREEN or COLOR_BLUE
                AddLine(f, string.format("%s[%s]%s %s x%d — %s%s%s (%s)",
                    stColor, l.status or "Active", COLOR_END, l.name or "?", l.quantity or 1,
                    COLOR_GOLD, l.totalValue or "0c", COLOR_END, l.timeLeft or ""), nil, 10)
            end
        end
    end
end

local function RenderProfessions(f, snap, filter)
    AddHeader(f, "Professions & Cached Recipes")
    if not snap.skills or not snap.skills.professions or #snap.skills.professions == 0 then
        AddLine(f, COLOR_MUTED .. "No professions learned." .. COLOR_END, nil, 6)
    else
        if snap.skills.specializations and #snap.skills.specializations > 0 then
            AddLine(f, COLOR_PURPLE .. "Specializations: " .. COLOR_END .. table.concat(snap.skills.specializations, ", "), nil, 6)
        end
        for _, p in ipairs(snap.skills.professions) do
            AddSubHeader(f, string.format("%s — %d / %d", p.name, p.rank or 0, p.maxRank or 0))
            if p.recipes and #p.recipes > 0 then
                local rNames = {}
                for _, r in ipairs(p.recipes) do
                    if MatchesFilter(p.name .. " " .. (r.name or ""), filter) then
                        table.insert(rNames, r.name)
                    end
                end
                if #rNames > 0 then
                    AddLine(f, COLOR_MUTED .. "Recipes (" .. #rNames .. "): " .. COLOR_END .. table.concat(rNames, ", "), nil, 10)
                end
            elseif filter == "" then
                AddLine(f, COLOR_MUTED .. "Open this profession window once to cache known recipes." .. COLOR_END, nil, 10)
            end
        end
    end

    if snap.camping then
        local cp = snap.camping
        AddHeader(f, "Campsite Blueprints")
        if cp.needsCache then
            AddLine(f, COLOR_MUTED .. "Open your profession windows once to scan learned vs. missing campsite blueprints." .. COLOR_END, nil, 6)
        else
            local lNames = {}
            for _, b in ipairs(cp.learned or {}) do table.insert(lNames, b.name .. " (" .. b.prof .. ")") end
            AddLine(f, COLOR_GREEN .. "Learned (" .. #lNames .. "): " .. COLOR_END .. (#lNames > 0 and table.concat(lNames, ", ") or "None"), nil, 6)
            if cp.missingForMyProfs and #cp.missingForMyProfs > 0 then
                local mNames = {}
                for _, b in ipairs(cp.missingForMyProfs) do table.insert(mNames, b.name .. " (" .. b.prof .. ")") end
                AddLine(f, COLOR_WARN .. "Missing (" .. #mNames .. "): " .. COLOR_END .. table.concat(mNames, ", "), nil, 6)
            end
        end
    end

    if snap.collections then
        local c = snap.collections
        AddHeader(f, "Collections")
        local function ShowColl(lbl, list)
            local matched = {}
            for _, v in ipairs(list or {}) do
                if MatchesFilter(lbl .. " " .. v, filter) then table.insert(matched, v) end
            end
            if #matched > 0 or filter == "" then
                AddLine(f, COLOR_PURPLE .. lbl .. " (" .. #matched .. "): " .. COLOR_END .. (#matched > 0 and table.concat(matched, ", ") or "None"), nil, 6)
            end
        end
        ShowColl("Mounts", c.mounts)
        ShowColl("Pets", c.pets)
        ShowColl("Toys", c.toys)
    end

    if snap.wardrobe and ((snap.wardrobe.totalAppearances or 0) > 0 or (snap.wardrobe.completedSets or 0) > 0 or (snap.wardrobe.illusionsCollected or 0) > 0) then
        local w = snap.wardrobe
        local illStr = ((w.illusionsCollected or 0) > 0) and string.format(" | %d/%d illusions", w.illusionsCollected, w.illusionsTotal or w.illusionsCollected) or ""
        AddHeader(f, string.format("Wardrobe / Transmog (%d appearances | %d/%d sets%s)",
            w.totalAppearances or 0, w.completedSets or 0, w.totalSets or 0, illStr))
        if w.categories and #w.categories > 0 then
            local parts = {}
            for _, cat in ipairs(w.categories) do
                if (cat.collected or 0) > 0 and MatchesFilter(cat.name, filter) then
                    table.insert(parts, string.format("%s %s%d/%d%s", cat.name, COLOR_BLUE, cat.collected, cat.total, COLOR_END))
                end
            end
            if #parts > 0 then
                AddLine(f, table.concat(parts, "  |  "), nil, 6)
            end
        end
        if w.completedSetNames and #w.completedSetNames > 0 then
            AddLine(f, COLOR_GREEN .. "Completed Sets: " .. COLOR_END .. table.concat(w.completedSetNames, ", "), nil, 6)
        end
    end
end

local function RenderAltsAndUI(f, snap, filter)
    local alts = snap.alts or (LE.CollectAlts and LE:CollectAlts())
    if alts and alts.characters then
        local totalPlayedPart = (alts.totalPlayed and alts.totalPlayed ~= "")
            and (" | Total /played: " .. COLOR_PURPLE .. alts.totalPlayed .. COLOR_END) or ""
        AddHeader(f, string.format("Account Roster (%d characters | Total Gold: %s%s%s%s) — Click any alt to inspect",
            alts.count or #alts.characters, COLOR_GOLD, alts.totalGold or "0c", COLOR_END, totalPlayedPart))
        for _, ch in ipairs(alts.characters) do
            local isViewing = (ch.key == f.selectedCharKey)
            local tag = isViewing and (COLOR_PURPLE .. " [VIEWING]" .. COLOR_END) or ""
            local profParts = {}
            for _, p in ipairs(ch.professions or {}) do
                table.insert(profParts, p.name .. " " .. (p.rank or 0) .. "/" .. (p.maxRank or 0))
            end
            local playedPart = (ch.playedTotal and ch.playedTotal ~= "")
                and (" | " .. COLOR_PURPLE .. ch.playedTotal .. COLOR_END) or ""
            local rowText = string.format("%s%s%s — Lv %d %s %s | %s%s%s%s | %s%s",
                COLOR_BLUE, ch.name or ch.key, COLOR_END, ch.level or 0, ch.race or "", ch.class or "",
                COLOR_GOLD, ch.gold or "0c", COLOR_END, playedPart, ch.zone or "?",
                (#profParts > 0 and (" | " .. COLOR_MUTED .. table.concat(profParts, ", ") .. COLOR_END) or "")) .. tag
            local targetKey = ch.key
            AddClickableRow(f, rowText, function()
                f.selectedCharKey = targetKey
                LE:RefreshViewer()
            end)
        end
    end

    local lg = snap.altLedger or (LE.CollectAltLedger and LE:CollectAltLedger())
    if lg then
        AddHeader(f, "Cross-Alt Materials & BoE Ledger")
        if lg.boeGear and #lg.boeGear > 0 then
            local boeParts = {}
            for _, b in ipairs(lg.boeGear) do
                if MatchesFilter((b.name or "") .. " " .. (b.owner or "") .. " boe", filter) then
                    table.insert(boeParts, QColor(b.quality) .. b.name .. COLOR_END .. " (" .. b.owner .. " " .. b.location .. ")")
                end
            end
            if #boeParts > 0 then
                AddLine(f, COLOR_GREEN .. "BoE Gear: " .. COLOR_END .. table.concat(boeParts, ", "), nil, 6)
            end
        end

        local shown = 0
        for _, m in ipairs(lg.materials or {}) do
            local hTextParts = {}
            for _, h in ipairs(m.holders or {}) do
                table.insert(hTextParts, h.location .. ": " .. h.count)
            end
            local hStr = table.concat(hTextParts, ", ")
            if MatchesFilter((m.name or "") .. " " .. hStr, filter) then
                AddLine(f, string.format("%s%s x%d%s — %s%s%s",
                    COLOR_WHITE, m.name, m.total or 0, COLOR_END, COLOR_MUTED, hStr, COLOR_END), nil, 6)
                shown = shown + 1
                if shown >= 50 then
                    AddLine(f, COLOR_MUTED .. "... use the Search box above to filter more materials." .. COLOR_END, nil, 6)
                    break
                end
            end
        end
        if shown == 0 then
            AddLine(f, COLOR_MUTED .. "No matching materials across saved characters." .. COLOR_END, nil, 6)
        end
    end

    if snap.interfaceInfo then
        local ui = snap.interfaceInfo
        AddHeader(f, "Interface Backup (Macros & Addons)")
        local gCount = (ui.macros and ui.macros.global) and #ui.macros.global or 0
        local cCount = (ui.macros and ui.macros.character) and #ui.macros.character or 0
        AddLine(f, string.format("Macros: %d account / %d character  |  Enabled Addons: %d",
            gCount, cCount, ui.enabledAddonCount or #(ui.enabledAddons or {})), nil, 6)
        if ui.enabledAddons and #ui.enabledAddons > 0 then
            local names = {}
            for _, a in ipairs(ui.enabledAddons) do
                if MatchesFilter(a.name, filter) then
                    table.insert(names, a.version and (a.name .. " (" .. a.version .. ")") or a.name)
                end
            end
            if #names > 0 then
                AddLine(f, COLOR_MUTED .. table.concat(names, ", ") .. COLOR_END, nil, 6)
            end
        end
    end
end

-- =========================================================================
-- MAIN VIEWER FRAME CONSTRUCTION
-- =========================================================================
local function CreateViewerFrame()
    local f = CreateFrame("Frame", "LuckyExportViewerFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(790, 620)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:Hide()

    -- Solid dark backing behind inset so world/frames never bleed through
    local solidBg = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    solidBg:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -22)
    solidBg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
    solidBg:SetColorTexture(0.06, 0.07, 0.11, 0.96)

    table.insert(UISpecialFrames, "LuckyExportViewerFrame")

    f.selectedTab = "overview"
    f.selectedCharKey = LE:GetCharKey()
    f.contentWidth = 716

    local titleIcon = f:CreateTexture(nil, "OVERLAY")
    titleIcon:SetSize(18, 18)
    titleIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -3)
    titleIcon:SetTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
    titleIcon:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375)

    if f.TitleText then
        f.TitleText:SetText("LuckyExport Viewer v" .. LE.VERSION)
    end

    -- Top Character Switcher & Utility Controls
    local prevBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    prevBtn:SetSize(24, 22)
    prevBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -32)
    prevBtn:SetText("<")

    local charBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    charBtn:SetSize(210, 22)
    charBtn:SetPoint("LEFT", prevBtn, "RIGHT", 2, 0)
    charBtn:SetText(LE:GetFullPlayerName())
    f.charBtn = charBtn

    local nextBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    nextBtn:SetSize(24, 22)
    nextBtn:SetPoint("LEFT", charBtn, "RIGHT", 2, 0)
    nextBtn:SetText(">")

    local function CycleChar(delta)
        local keys = GetSortedCharKeys()
        if #keys <= 1 then return end
        local idx = 1
        for i, k in ipairs(keys) do
            if k == f.selectedCharKey then idx = i; break end
        end
        idx = ((idx - 1 + delta) % #keys) + 1
        f.selectedCharKey = keys[idx]
        LE:RefreshViewer()
    end

    prevBtn:SetScript("OnClick", function() CycleChar(-1) end)
    nextBtn:SetScript("OnClick", function() CycleChar(1) end)
    charBtn:SetScript("OnClick", function() CycleChar(1) end)

    -- Live Search Box
    local searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    searchLabel:SetPoint("LEFT", nextBtn, "RIGHT", 12, 0)
    searchLabel:SetText("Filter:")

    local searchBox = CreateFrame("EditBox", "LuckyExportViewerSearchBox", f, "InputBoxTemplate")
    searchBox:SetSize(185, 20)
    searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 8, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
    searchBox:SetScript("OnTextChanged", function()
        if f:IsShown() then
            LE:RefreshViewer(true)
        end
    end)
    f.searchBox = searchBox

    local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearBtn:SetSize(22, 20)
    clearBtn:SetPoint("LEFT", searchBox, "RIGHT", 2, 0)
    clearBtn:SetText("X")
    clearBtn:SetScript("OnClick", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
    end)

    local exportBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    exportBtn:SetSize(102, 22)
    exportBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -32)
    exportBtn:SetText("Open Exporter")
    exportBtn:SetScript("OnClick", function()
        f:Hide()
        if LE.ToggleUI then LE:ToggleUI() end
    end)

    local refreshBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refreshBtn:SetSize(72, 22)
    refreshBtn:SetPoint("RIGHT", exportBtn, "LEFT", -6, 0)
    refreshBtn:SetText("Refresh")
    refreshBtn:SetScript("OnClick", function()
        LE:RefreshViewer()
    end)

    -- Tab Bar (6 tabs)
    f.tabButtons = {}
    local tabWidth = 122
    for i, def in ipairs(VIEWER_TABS) do
        local tb = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        tb:SetSize(tabWidth, 24)
        tb:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + ((i - 1) * (tabWidth + 5)), -62)
        tb:SetText(def.label)
        tb.tabKey = def.key
        tb:SetScript("OnClick", function()
            f.selectedTab = def.key
            LE:RefreshViewer()
        end)
        f.tabButtons[def.key] = tb
    end

    -- Scrollable Content Panel
    local boxBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
    boxBg:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -92)
    boxBg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 34)
    boxBg:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    boxBg:SetBackdropColor(0.05, 0.06, 0.10, 0.94)
    boxBg:SetBackdropBorderColor(0.54, 0.81, 0.94, 0.75)

    local scrollFrame = CreateFrame("ScrollFrame", "LuckyExportViewerScrollFrame", boxBg, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", boxBg, "TOPLEFT", 8, -8)
    scrollFrame:SetPoint("BOTTOMRIGHT", boxBg, "BOTTOMRIGHT", -28, 8)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(720, 480)
    scrollFrame:SetScrollChild(scrollChild)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(selfSF, delta)
        local cur = selfSF:GetVerticalScroll() or 0
        local maxScroll = selfSF:GetVerticalScrollRange() or 0
        local nextVal = math.max(0, math.min(maxScroll, cur - (delta * 36)))
        selfSF:SetVerticalScroll(nextVal)
    end)

    f.scrollFrame = scrollFrame
    f.scrollChild = scrollChild

    local footerText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    footerText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 12)
    footerText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 12)
    footerText:SetJustifyH("LEFT")
    f.footerText = footerText

    return f
end

function LE:RefreshViewer(keepScroll)
    if not self.viewerFrame then return end
    local f = self.viewerFrame
    if not f.selectedCharKey or f.selectedCharKey == "" then
        f.selectedCharKey = self:GetCharKey()
    end

    local snap = GetSnapshotForKey(f.selectedCharKey)
    local ov = snap.overview or {}
    local filter = LE.Trim((f.searchBox and f.searchBox:GetText()) or ""):lower()

    if f.TitleText then
        f.TitleText:SetText("LuckyExport Viewer v" .. LE.VERSION .. " — " .. (ov.name or f.selectedCharKey))
    end
    if f.charBtn then
        local keys = GetSortedCharKeys()
        local suffix = (#keys > 1) and (" (" .. #keys .. " alts)") or ""
        f.charBtn:SetText((ov.name or f.selectedCharKey) .. suffix)
    end

    for _, def in ipairs(VIEWER_TABS) do
        local tb = f.tabButtons[def.key]
        if tb then
            tb:SetEnabled(f.selectedTab ~= def.key)
        end
    end

    ResetLines(f)

    if f.selectedTab == "overview" then
        RenderOverview(f, snap)
    elseif f.selectedTab == "gear" then
        RenderGear(f, snap, filter)
    elseif f.selectedTab == "quests" then
        RenderQuests(f, snap, filter)
    elseif f.selectedTab == "inventory" then
        RenderInventory(f, snap, filter)
    elseif f.selectedTab == "professions" then
        RenderProfessions(f, snap, filter)
    elseif f.selectedTab == "alts" then
        RenderAltsAndUI(f, snap, filter)
    end

    local totalHeight = math.max(460, math.abs(f.cursorY or 0) + 20)
    f.scrollChild:SetHeight(totalHeight)
    if not keepScroll then
        f.scrollFrame:SetVerticalScroll(0)
    end

    if f.footerText then
        f.footerText:SetText(COLOR_MUTED .. "Tip: Click < / > to switch alts • Type in Filter to search the active tab • /le view toggles this window" .. COLOR_END)
    end
end

function LE:ToggleViewer(forceShow)
    if not self.viewerFrame then
        self.viewerFrame = CreateViewerFrame()
    end
    if self.viewerFrame:IsShown() and not forceShow then
        self.viewerFrame:Hide()
    else
        if self.frame and self.frame:IsShown() then
            self.frame:Hide()
        end
        if RequestRaidInfo then pcall(RequestRaidInfo) end
        self.viewerFrame.selectedCharKey = self:GetCharKey()
        self.viewerFrame:Show()
        if self.viewerFrame.Raise then self.viewerFrame:Raise() end
        self:RefreshViewer()
    end
end
