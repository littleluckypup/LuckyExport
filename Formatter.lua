local _, LE = ...

local QUALITY_LABELS = LE.QUALITY_LABELS or {
    [0] = "Poor", [1] = "Common", [2] = "Uncommon", [3] = "Rare",
    [4] = "Epic", [5] = "Legendary", [6] = "Artifact", [7] = "Heirloom",
}

-- Comprehensive Markdown Formatter
function LE:ToMarkdown(snap, include)
    local out = {}
    local function add(line)
        table.insert(out, line)
    end

    local function appendCategorizedItems(items)
        local byCat, catOrder = {}, {}
        for _, item in ipairs(items) do
            local cat = item.category or "Other"
            if not byCat[cat] then
                byCat[cat] = {}
                table.insert(catOrder, cat)
            end
            local label = (item.count and item.count > 1)
                and string.format("%s x%d", item.name, item.count)
                or item.name
            if item.bind == "BoE" and (item.quality or 1) >= 2 then
                label = label .. " [BoE]"
            end
            table.insert(byCat[cat], label)
        end
        for _, cat in ipairs(catOrder) do
            add(string.format("- **%s:** %s", cat, table.concat(byCat[cat], ", ")))
        end
    end

    local ov = snap.overview
    if ov then
        local displayName = ov.name or "Unknown"
        if ov.firstName and ov.lastName and ov.lastName ~= "" and not tostring(displayName):find(ov.lastName, 1, true) then
            displayName = ov.firstName .. " " .. ov.lastName
        end
        local tagBits = {}
        if ov.realm and ov.realm ~= "" then table.insert(tagBits, ov.realm) end
        if ov.ruleset and ov.ruleset ~= "" then table.insert(tagBits, ov.ruleset) end
        local headerSuffix = (#tagBits > 0) and (" (" .. table.concat(tagBits, " - ") .. ")") or ""
        add(string.format("# WoW: Forever Character: %s%s", displayName, headerSuffix))
        if ov.firstName and ov.lastName and ov.lastName ~= "" then
            add(string.format("- **Name:** %s (First: %s | Last: %s)", displayName, ov.firstName, ov.lastName))
        end

        local rawSpec = ov.spec or (snap.talents and snap.talents.spec)
        local specName = self.CleanSpecName and self:CleanSpecName(rawSpec, ov.class) or rawSpec
        local specPart = specName and (" " .. specName) or ""
        add(string.format("- **Class/Race:** Lv %d %s%s %s (%s)", ov.level, ov.race, specPart, ov.class, ov.faction))
        if ov.guild then
            add(string.format("- **Guild:** <%s> (%s)", ov.guild, ov.guildRank or "Member"))
        end
        local loc = ov.subZone ~= "" and (ov.zone .. " - " .. ov.subZone) or ov.zone
        add(string.format("- **Location:** %s | **Hearthstone:** %s", loc, ov.hearthstone))
        add(string.format("- **Gold:** %s", ov.gold))
        if ov.xpMax and ov.xpMax > 0 then
            local pct = math.floor((ov.xp / ov.xpMax) * 100)
            local rested = (ov.restedXP and ov.restedXP > 0) and string.format(" (Rested: %d)", ov.restedXP) or ""
            add(string.format("- **XP:** %d / %d (%d%%)%s", ov.xp, ov.xpMax, pct, rested))
        end
        if ov.equippedItemLevel then
            add(string.format("- **Item Level:** %d equipped", ov.equippedItemLevel))
        end
        if ov.playedTotal then
            add(string.format("- **/played:** %s total (%s at this level)", ov.playedTotal, ov.playedLevel or "?"))
        end
        if snap.completedQuests then
            add(string.format("- **Completed Quests:** %d total", snap.completedQuests.count or 0))
        end
        add("- **Exported:** " .. (ov.exportedAt or ""))
        add("")
    end

    if include.stats and snap.stats then
        local st = snap.stats
        add("## Combat Stats & Resistances")
        add(string.format("- **Vitals:** %d HP | %d %s | %d Armor", st.health, st.power, st.powerType, st.armor))

        local prim = {
            "Str " .. st.strength,
            "Agi " .. st.agility,
            "Sta " .. st.stamina,
            "Int " .. st.intellect,
        }
        if st.spirit then table.insert(prim, "Spi " .. st.spirit) end
        add("- **Attributes:** " .. table.concat(prim, " | "))

        local off = {}
        if st.attackPower and st.attackPower > 0 then table.insert(off, "AP " .. st.attackPower) end
        if st.rangedAttackPower then table.insert(off, "Ranged AP " .. st.rangedAttackPower) end
        if st.spellPower and st.spellPower > 0 then table.insert(off, "Spell Power " .. st.spellPower) end
        if st.healingPower then table.insert(off, "Healing " .. st.healingPower) end
        table.insert(off, string.format("Crit %.1f%% (Spell %.1f%%)", st.meleeCrit or 0, st.spellCrit or 0))
        if st.rangedCrit then table.insert(off, string.format("Ranged Crit %.1f%%", st.rangedCrit)) end
        if st.hit then table.insert(off, string.format("Hit %.1f%%", st.hit)) end
        if st.haste then table.insert(off, string.format("Haste %.1f%%", st.haste)) end
        if st.mastery then table.insert(off, string.format("Mastery %.1f%%", st.mastery)) end
        if st.versatility then table.insert(off, string.format("Vers %.1f%%", st.versatility)) end
        add("- **Offense & Healing:** " .. table.concat(off, " | "))

        local def = {}
        if st.dodge then table.insert(def, string.format("Dodge %.1f%%", st.dodge)) end
        if st.parry then table.insert(def, string.format("Parry %.1f%%", st.parry)) end
        if st.block then table.insert(def, string.format("Block %.1f%%", st.block)) end
        if #def > 0 then
            add("- **Defense:** " .. table.concat(def, " | "))
        end

        if st.resistances then
            local r = st.resistances
            if (r.arcane or 0) + (r.fire or 0) + (r.frost or 0) + (r.nature or 0) + (r.shadow or 0) > 0 then
                add(string.format("- **Resistances:** Arcane %d | Fire %d | Frost %d | Nature %d | Shadow %d",
                    r.arcane or 0, r.fire or 0, r.frost or 0, r.nature or 0, r.shadow or 0))
            end
        end
        add("")
    end

    if include.buffs and snap.buffs and #snap.buffs > 0 then
        local bParts = {}
        for _, b in ipairs(snap.buffs) do
            local lbl = b.name
            if b.stacks then lbl = lbl .. " x" .. b.stacks end
            if b.remaining then lbl = lbl .. " (" .. b.remaining .. ")" end
            table.insert(bParts, lbl)
        end
        add("## Active Buffs (" .. #bParts .. ")")
        add("- " .. table.concat(bParts, " | "))
        add("")
    end

    if include.gear and snap.gear and #snap.gear > 0 then
        add("## Equipped Gear")
        local emptyCombat, emptyCosmetic = {}, {}
        for _, item in ipairs(snap.gear) do
            if item.empty then
                if not item.coveredByTwoHand then
                    if item.isCosmetic then
                        table.insert(emptyCosmetic, item.slot)
                    else
                        table.insert(emptyCombat, item.slot)
                    end
                end
            else
                local qName = item.qualityName or (item.quality and QUALITY_LABELS[item.quality])
                local qTag = (qName and (item.quality or 1) >= 2) and ("[" .. qName .. "] ") or ""
                local extras = {}
                if item.itemLevel then table.insert(extras, "iLvl " .. item.itemLevel) end
                if item.stats and #item.stats > 0 then table.insert(extras, table.concat(item.stats, ", ")) end
                if item.enchant then table.insert(extras, "Enchant: " .. item.enchant) end
                if item.gems and #item.gems > 0 then table.insert(extras, "Gems: " .. table.concat(item.gems, ", ")) end
                local suffix = (#extras > 0) and (" (" .. table.concat(extras, " | ") .. ")") or ""
                add(string.format("- %s: %s%s%s", item.slot, qTag, item.name, suffix))
            end
        end
        if #emptyCombat > 0 then
            add("- **Empty Gear Slots:** " .. table.concat(emptyCombat, ", "))
        end
        if #emptyCosmetic > 0 then
            add("- **Empty Cosmetic Slots:** " .. table.concat(emptyCosmetic, ", "))
        end
        add("")
    end

    if include.equipmentSets and snap.equipmentSets and #snap.equipmentSets > 0 then
        add("## Saved Equipment Sets (" .. #snap.equipmentSets .. ")")
        for _, eq in ipairs(snap.equipmentSets) do
            local tag = eq.isEquipped and " [EQUIPPED]" or ""
            local missingStr = (eq.numLost and eq.numLost > 0) and (" | " .. eq.numLost .. " missing") or ""
            add(string.format("- **%s**%s (%d items%s)", eq.name, tag, eq.numItems or 0, missingStr))
        end
        add("")
    end

    if include.talents and snap.talents then
        local t = snap.talents
        local cleanTalSpec = self.CleanSpecName and self:CleanSpecName(t.spec, snap.overview and snap.overview.class) or t.spec
        local hasSpec = cleanTalSpec ~= nil
        local hasTalents = t.talents and #t.talents > 0
        if hasSpec or hasTalents or (t.pointsUnspent or 0) > 0 then
            add("## Talents & Spec")
            if hasSpec then add("- **Specialization:** " .. cleanTalSpec) end
            local dualStr = t.dualSpecUnlocked and " | Dual Spec: Unlocked" or ""
            if (t.pointsSpent or 0) > 0 or (t.pointsUnspent or 0) > 0 then
                add(string.format("- **Points:** %d spent | %d unspent%s",
                    t.pointsSpent or 0, t.pointsUnspent or 0, dualStr))
            elseif t.dualSpecUnlocked then
                add("- **Dual Spec:** Unlocked")
            end
            if hasTalents then
                local parts = {}
                for _, node in ipairs(t.talents) do
                    if node.maxRank and node.maxRank > 1 then
                        table.insert(parts, string.format("%s (%d/%d)", node.name, node.rank, node.maxRank))
                    else
                        table.insert(parts, node.name)
                    end
                end
                add("- **Selected:** " .. table.concat(parts, ", "))
            end
            if t.savedLoadouts and #t.savedLoadouts > 0 then
                for _, lo in ipairs(t.savedLoadouts) do
                    local loParts = {}
                    for _, node in ipairs(lo.talents or {}) do
                        if node.maxRank and node.maxRank > 1 then
                            table.insert(loParts, string.format("%s (%d/%d)", node.name, node.rank, node.maxRank))
                        else
                            table.insert(loParts, node.name)
                        end
                    end
                    add(string.format("- **Saved Loadout — %s (%d pts):** %s",
                        lo.name, lo.pointsSpent or 0, (#loParts > 0) and table.concat(loParts, ", ") or "Empty"))
                end
            end
            add("")
        end
    end

    if include.legacyTraits and snap.legacyTraits then
        local lt = snap.legacyTraits
        add("## WoW: Forever Legacy Traits")
        if (#(lt.trees or {}) == 0) and (#(lt.traits or {}) == 0) then
            add("- None active (Legacy system unlocks at Lv 25)")
        else
            add(string.format("- **Legacy Points:** %d spent | %d unspent", lt.pointsSpent or 0, lt.pointsUnspent or 0))
            if #(lt.trees or {}) > 1 then
                for _, tree in ipairs(lt.trees) do
                    local parts = {}
                    for _, tr in ipairs(tree.traits or {}) do
                        if tr.maxRank and tr.maxRank > 1 then
                            table.insert(parts, string.format("%s (%d/%d)", tr.name, tr.rank, tr.maxRank))
                        else
                            table.insert(parts, tr.name)
                        end
                    end
                    if #parts > 0 then
                        add(string.format("- **%s:** %s", tree.name, table.concat(parts, ", ")))
                    end
                end
            elseif #(lt.traits or {}) > 0 then
                local parts = {}
                for _, tr in ipairs(lt.traits) do
                    if tr.maxRank and tr.maxRank > 1 then
                        table.insert(parts, string.format("%s (%d/%d)", tr.name, tr.rank, tr.maxRank))
                    else
                        table.insert(parts, tr.name)
                    end
                end
                add("- **Active Traits:** " .. table.concat(parts, ", "))
            end
        end
        add("")
    end

    if include.riding and snap.riding then
        local rd = snap.riding
        add("## Riding & Travel")
        local speedStr = (rd.speedPercent and rd.speedPercent > 0) and string.format(" (+%d%%)", rd.speedPercent) or ""
        local rankStr = (rd.skillRank and rd.skillMax) and string.format(" [%d/%d]", rd.skillRank, rd.skillMax) or ""
        add(string.format("- **Riding Tier:** %s%s%s", rd.tier or "None", speedStr, rankStr))
        if rd.racialSkills and #rd.racialSkills > 0 then
            add("- **Racial Riding:** " .. table.concat(rd.racialSkills, ", "))
        end
        if rd.travelBonuses and #rd.travelBonuses > 0 then
            add("- **Class Travel Spells:** " .. table.concat(rd.travelBonuses, ", "))
        end
        add("")
    end

    if include.pvp and snap.pvp then
        local p = snap.pvp
        add("## PvP & Honor")
        local progStr = (p.rank and p.rank > 0) and string.format(" (Rank %d — %.1f%%)", p.rank, p.rankProgressPercent or 0) or ""
        add(string.format("- **Rank:** %s%s | **Lifetime HKs:** %d", p.rankName or "Unranked", progStr, p.lifetimeHK or 0))
        if (p.thisWeekHK or 0) > 0 or (p.thisWeekHonor or 0) > 0 or (p.lastWeekHonor or 0) > 0 then
            add(string.format("- **Weekly:** %d HKs (%d Honor) | **Last Week:** %d HKs (%d Honor)",
                p.thisWeekHK or 0, p.thisWeekHonor or 0, p.lastWeekHK or 0, p.lastWeekHonor or 0))
        end
        if p.highestRankName then
            add(string.format("- **Highest Rank:** %s (Rank %d)", p.highestRankName, p.highestRank or 0))
        end
        add("")
    end

    if include.flightPaths then
        local fp = snap.flightPaths
        if not fp or not fp.continents or #fp.continents == 0 then
            add("## Unlocked Flight Paths")
            add("- *(Not cached yet — talk to a Flight Master on each continent to capture)*")
            add("")
        else
            local stamp = fp.updatedAt and (" — cached " .. self:FormatTimestamp(fp.updatedAt)) or ""
            add(string.format("## Unlocked Flight Paths (%d known%s)", fp.totalCount or 0, stamp))
            for _, cont in ipairs(fp.continents) do
                add(string.format("- **%s (%d):** %s", cont.name, cont.count, table.concat(cont.nodes, " | ")))
            end
            add("")
        end
    end

    if include.professions and snap.skills then
        add("## Professions & Skills")
        if snap.skills.specializations and #snap.skills.specializations > 0 then
            add("- **Specializations:** " .. table.concat(snap.skills.specializations, ", "))
        end
        if #snap.skills.professions == 0 then
            add("- None learned")
        else
            for _, p in ipairs(snap.skills.professions) do
                local unlStr = (p.unlearnedCount and p.unlearnedCount > 0)
                    and string.format(" (%d unlearned visible)", p.unlearnedCount) or ""
                add(string.format("- **%s:** %d / %d%s", p.name, p.rank, p.maxRank, unlStr))
                if include.recipes then
                    if p.recipes and #p.recipes > 0 then
                        local rNames = {}
                        for _, r in ipairs(p.recipes) do table.insert(rNames, r.name) end
                        add(string.format("  - *Known Recipes (%d, cached %s):* %s",
                            #rNames, p.recipesUpdatedAt or "?", table.concat(rNames, ", ")))
                    elseif p.recipeCount == nil then
                        add("  - *(Open this profession window once in-game to cache recipes)*")
                    end
                end
            end
        end
        if snap.skills.otherSkills and #snap.skills.otherSkills > 0 then
            local parts = {}
            for _, s in ipairs(snap.skills.otherSkills) do
                table.insert(parts, string.format("%s %d/%d", s.name, s.rank, s.maxRank))
            end
            add("- **Other Skills:** " .. table.concat(parts, ", "))
        end
        add("")
    end

    if include.camping and snap.camping then
        local cp = snap.camping
        add("## Campsite Blueprints")
        if cp.needsCache then
            add("- *(Open your profession windows once in-game so LuckyExport can scan learned vs. missing campsite blueprints)*")
        else
            if cp.learned and #cp.learned > 0 then
                local names = {}
                for _, b in ipairs(cp.learned) do table.insert(names, b.name .. " (" .. b.prof .. ")") end
                add(string.format("- **Learned (%d):** %s", #names, table.concat(names, ", ")))
            else
                add("- **Learned:** None detected in cached professions")
            end
            if cp.missingForMyProfs and #cp.missingForMyProfs > 0 then
                local mNames = {}
                for _, b in ipairs(cp.missingForMyProfs) do table.insert(mNames, b.name .. " (" .. b.prof .. ")") end
                add(string.format("- **Notable Missing for Your Professions (%d):** %s", #mNames, table.concat(mNames, ", ")))
            end
            if cp.uncachedProfs and #cp.uncachedProfs > 0 then
                add("- *Open to scan:* " .. table.concat(cp.uncachedProfs, ", "))
            end
        end
        add("")
    end

    if include.cooldowns and snap.cooldowns and #snap.cooldowns > 0 then
        local parts = {}
        for _, cd in ipairs(snap.cooldowns) do
            table.insert(parts, string.format("%s (%s)", cd.name, cd.remaining))
        end
        add("## Active Cooldowns")
        add("- " .. table.concat(parts, " | "))
        add("")
    end

    if include.spells and snap.utilitySpells and #snap.utilitySpells > 0 then
        add("## Utility & Class Spells")
        add("- " .. table.concat(snap.utilitySpells, ", "))
        add("")
    end

    if include.lockouts and snap.lockouts then
        add("## Instance Lockouts")
        if #snap.lockouts == 0 then
            add("- None active")
        else
            for _, lo in ipairs(snap.lockouts) do
                local diff = (lo.difficulty and lo.difficulty ~= "") and (" (" .. lo.difficulty .. ")") or ""
                local bossStr = (lo.totalBosses and lo.totalBosses > 0)
                    and string.format(" — %d/%d bosses", lo.progress or 0, lo.totalBosses)
                    or ""
                local ext = lo.extended and " [Extended]" or ""
                add(string.format("- %s%s%s — resets in %s%s", lo.name, diff, bossStr, lo.resetIn, ext))
            end
        end
        add("")
    end

    if include.activeQuests and snap.activeQuests then
        add(string.format("## Active Quests (%d)", #snap.activeQuests))
        if #snap.activeQuests == 0 then
            add("- Quest log is empty")
        else
            local lastZone
            for _, q in ipairs(snap.activeQuests) do
                if q.zone ~= lastZone then
                    add("### " .. q.zone)
                    lastZone = q.zone
                end
                local status = q.isComplete and " [READY TO TURN IN]" or ""
                add(string.format("- [Lv %d] %s (#%d)%s", q.level, q.title, q.questID, status))
                if not q.isComplete and q.objectives and #q.objectives > 0 then
                    local objParts = {}
                    for _, o in ipairs(q.objectives) do
                        local mark = o.finished and "[x] " or "[ ] "
                        table.insert(objParts, mark .. o.text)
                    end
                    add("  - " .. table.concat(objParts, " | "))
                end
            end
        end
        add("")
    end

    if include.reputations and snap.reputations and #snap.reputations > 0 then
        add("## Reputations")
        local shown = 0
        for _, r in ipairs(snap.reputations) do
            if r.reaction ~= 4 or (r.progress or 0) ~= 0 then
                if r.standing == "Exalted" then
                    add(string.format("- %s: Exalted", r.name))
                else
                    add(string.format("- %s: %s (%d / %d)", r.name, r.standing, r.progress, r.max))
                end
                shown = shown + 1
            end
        end
        if shown == 0 then
            add("- All factions currently at baseline Neutral (0/3000)")
        end
        add("")
    end

    if include.currencies and snap.currencies and #snap.currencies > 0 then
        add("## Currencies")
        local parts = {}
        for _, c in ipairs(snap.currencies) do
            table.insert(parts, string.format("%s: %d", c.name, c.quantity))
        end
        add("- " .. table.concat(parts, " | "))
        add("")
    end

    local function appendContainerSection(title, container, emptyHint)
        if not container then
            add(string.format("## %s", title))
            add("- *(" .. (emptyHint or "Not cached yet — open once in-game to capture") .. ")*")
            add("")
            return
        end
        local stamp = container.updatedAt and (" — cached " .. self:FormatTimestamp(container.updatedAt)) or ""
        add(string.format("## %s (%d/%d slots used%s)", title, container.usedSlots or 0, container.totalSlots or 0, stamp))

        local valParts = {}
        if container.vendorValueCopper and container.vendorValueCopper > 0 then
            table.insert(valParts, "Vendor: " .. (container.vendorValue or self:FormatMoney(container.vendorValueCopper)))
        end
        if container.ahValueCopper and container.ahValueCopper > 0 then
            table.insert(valParts, "Auctionator Est: " .. (container.ahValue or self:FormatMoney(container.ahValueCopper)))
        end
        if #valParts > 0 then
            add("- **Estimated Value:** " .. table.concat(valParts, " | "))
        end

        if container.equippedBags and #container.equippedBags > 0 then
            local bagParts = {}
            for _, b in ipairs(container.equippedBags) do
                if b.slots > 0 then
                    table.insert(bagParts, string.format("%s (%d)", b.name, b.slots))
                else
                    table.insert(bagParts, "Empty (0)")
                end
            end
            add("- **Equipped Bags:** " .. table.concat(bagParts, " | "))
        end

        if container.boeItems and #container.boeItems > 0 then
            local bNames = {}
            for _, b in ipairs(container.boeItems) do
                table.insert(bNames, b.name .. ((b.count or 1) > 1 and (" x" .. b.count) or ""))
            end
            add("- **Unbound BoE Gear:** " .. table.concat(bNames, ", "))
        end

        if not container.items or #container.items == 0 then
            add("- Empty")
            add("")
            return
        end
        appendCategorizedItems(container.items)
        add("")
    end

    if include.bags and snap.bags then
        appendContainerSection("Bags", snap.bags)
    end

    if include.bank and snap.bank then
        appendContainerSection("Personal Bank", snap.bank.personal, "Not cached yet — open your bank once in-game to capture")
        if snap.bank.warband then
            appendContainerSection("Warband Bank", snap.bank.warband)
        end
    end

    if include.guildBank and snap.guildBank then
        local gb = snap.guildBank
        local stamp = gb.updatedAt and (" — cached " .. self:FormatTimestamp(gb.updatedAt)) or ""
        add(string.format("## Guild Bank: <%s> (%d/%d slots | Gold: %s%s)",
            gb.guild or "Guild", gb.usedSlots or 0, gb.totalSlots or 0, gb.money or "0c", stamp))
        if gb.items and #gb.items > 0 then
            appendCategorizedItems(gb.items)
        else
            add("- Empty")
        end
        add("")
    end

    if include.mailbox then
        local mb = snap.mailbox
        if not mb then
            add("## Mailbox")
            add("- *(Not cached yet — open a mailbox once in-game to capture)*")
            add("")
        else
            local stamp = mb.updatedAt and (" — cached " .. self:FormatTimestamp(mb.updatedAt)) or ""
            add(string.format("## Mailbox (%d mail%s%s)", mb.mailCount or 0, (mb.mailCount == 1) and "" or "s", stamp))
            local summaryParts = {}
            if (mb.moneyCopper or 0) > 0 then table.insert(summaryParts, "Attached Gold: " .. (mb.money or "0c")) end
            if (mb.unreadCount or 0) > 0 then table.insert(summaryParts, "Unread: " .. mb.unreadCount) end
            if (mb.codCount or 0) > 0 then table.insert(summaryParts, string.format("COD: %d (%s)", mb.codCount, mb.codTotal or "0c")) end
            if mb.soonestExpiryDays and mb.soonestExpiryDays < 7 then
                table.insert(summaryParts, string.format("Soonest Expiry: %.1f days", mb.soonestExpiryDays))
            end
            if #summaryParts > 0 then
                add("- **Summary:** " .. table.concat(summaryParts, " | "))
            end
            if mb.items and #mb.items > 0 then
                appendCategorizedItems(mb.items)
            elseif (mb.mailCount or 0) == 0 then
                add("- Empty")
            elseif #summaryParts == 0 then
                add("- Text-only mail (no attached items or gold)")
            end
            add("")
        end
    end

    if include.auctions then
        local ah = snap.auctions
        if not ah then
            add("## Auction House Listings")
            add("- *(Not cached yet — open the Auction House once in-game to capture)*")
            add("")
        else
            local stamp = ah.updatedAt and (" — cached " .. self:FormatTimestamp(ah.updatedAt)) or ""
            add(string.format("## Auction House Listings (%d active%s)", ah.activeCount or 0, stamp))
            if (ah.activeCount or 0) == 0 and (ah.soldCount or 0) == 0 then
                add("- No active or pending-sale listings")
            else
                if (ah.activeCount or 0) > 0 then
                    add(string.format("- **Active Value:** %s across %d listing(s)", ah.totalBuyout or "0c", ah.activeCount))
                end
                if (ah.soldCount or 0) > 0 then
                    add(string.format("- **Sold (Pending Mail):** %s across %d sale(s)", ah.totalSold or "0c", ah.soldCount))
                end
                local grouped, order = {}, {}
                for _, item in ipairs(ah.listings or {}) do
                    if item.status == "Active" then
                        local gKey = item.name
                        if not grouped[gKey] then
                            grouped[gKey] = { name = item.name, qty = 0, totalCopper = 0 }
                            table.insert(order, gKey)
                        end
                        grouped[gKey].qty = grouped[gKey].qty + (item.quantity or 1)
                        grouped[gKey].totalCopper = grouped[gKey].totalCopper + (item.totalValueCopper or 0)
                    end
                end
                if #order > 0 then
                    local parts = {}
                    for _, gKey in ipairs(order) do
                        local g = grouped[gKey]
                        local qtyStr = (g.qty > 1) and (" x" .. g.qty) or ""
                        local priceStr = (g.totalCopper > 0) and (" (" .. self:FormatMoney(g.totalCopper) .. ")") or ""
                        table.insert(parts, g.name .. qtyStr .. priceStr)
                    end
                    add("- **Active Items:** " .. table.concat(parts, ", "))
                end
            end
            add("")
        end
    end

    if include.collections and snap.collections then
        local c = snap.collections
        add("## Collections")
        add(string.format("- **Mounts (%d):** %s", #c.mounts, #c.mounts > 0 and table.concat(c.mounts, ", ") or "None"))
        add(string.format("- **Pets (%d):** %s", #c.pets, #c.pets > 0 and table.concat(c.pets, ", ") or "None"))
        if #c.toys > 0 then
            add(string.format("- **Toys (%d):** %s", #c.toys, table.concat(c.toys, ", ")))
        end
        add("")
    end

    if include.wardrobe and snap.wardrobe and ((snap.wardrobe.totalAppearances or 0) > 0 or (snap.wardrobe.completedSets or 0) > 0 or (snap.wardrobe.illusionsCollected or 0) > 0) then
        local w = snap.wardrobe
        local illStr = ((w.illusionsCollected or 0) > 0) and string.format(" | %d/%d illusions", w.illusionsCollected, w.illusionsTotal or w.illusionsCollected) or ""
        add(string.format("## Wardrobe / Transmog (%d appearances | %d/%d sets%s)",
            w.totalAppearances or 0, w.completedSets or 0, w.totalSets or 0, illStr))
        if w.categories and #w.categories > 0 then
            local parts = {}
            for _, cat in ipairs(w.categories) do
                if (cat.collected or 0) > 0 then
                    table.insert(parts, string.format("%s %d/%d", cat.name, cat.collected, cat.total))
                end
            end
            if #parts > 0 then
                add("- **By Slot:** " .. table.concat(parts, " | "))
            end
        end
        if w.completedSetNames and #w.completedSetNames > 0 then
            add("- **Completed Sets:** " .. table.concat(w.completedSetNames, ", "))
        end
        add("")
    end

    if include.titles and snap.titles then
        local t = snap.titles
        add(string.format("## Earned Titles (%d)", t.count or #(t.earned or {})))
        if t.active and t.active ~= "" then add("- **Active:** " .. t.active) end
        if t.earned and #t.earned > 0 then
            add("- **Unlocked:** " .. table.concat(t.earned, ", "))
        else
            add("- None earned yet")
        end
        add("")
    end

    if include.exploration and snap.exploration and (snap.exploration.totalZones or 0) > 0 then
        local ex = snap.exploration
        add(string.format("## World Exploration (%d/%d zones completed)", ex.completedCount or 0, ex.totalZones or 0))
        if ex.completedZones and #ex.completedZones > 0 then
            add("- **Completed Zones:** " .. table.concat(ex.completedZones, ", "))
        end
        if ex.inProgressZones and #ex.inProgressZones > 0 then
            local parts = {}
            for _, z in ipairs(ex.inProgressZones) do
                if (z.percent or 0) > 0 then
                    local miss = (z.missing and #z.missing > 0 and #z.missing <= 3)
                        and (" — needs: " .. table.concat(z.missing, ", ")) or ""
                    table.insert(parts, string.format("%s %s (%d%%%s)", z.zone, z.progress or "", z.percent or 0, miss))
                end
            end
            if #parts > 0 then
                add("- **Partially Explored:** " .. table.concat(parts, " | "))
            end
        end
        add("")
    end

    if include.achievements and snap.achievements then
        local ach = snap.achievements
        local ptsPart = (ach.totalPoints and ach.totalPoints > 0) and string.format(" | %d pts", ach.totalPoints) or ""
        add(string.format("## Achievements & Legacy Challenges (%d/%d completed%s)",
            ach.completedCount or 0, ach.totalCount or 0, ptsPart))

        if ach.byCategory and #ach.byCategory > 0 then
            local cParts = {}
            for _, c in ipairs(ach.byCategory) do
                table.insert(cParts, string.format("%s %d/%d", c.name, c.completed, c.total))
            end
            add("- **By Category:** " .. table.concat(cParts, " | "))
        end

        local lc = ach.legacyChallenges
        if lc and (lc.totalCount or 0) > 0 then
            add(string.format("- **Legacy Challenges:** %d / %d completed", lc.completedCount or 0, lc.totalCount or 0))
            if lc.completed and #lc.completed > 0 then
                add("  - *Completed:* " .. table.concat(lc.completed, ", "))
            end
            if lc.inProgress and #lc.inProgress > 0 then
                local pList = {}
                for i = 1, math.min(#lc.inProgress, 12) do
                    local c = lc.inProgress[i]
                    table.insert(pList, string.format("%s (%s)", c.name, c.progress or (tostring(c.percent or 0) .. "%")))
                end
                add("  - *In Progress:* " .. table.concat(pList, ", "))
            end
        end

        if ach.nearComplete and #ach.nearComplete > 0 then
            add("### Near-Complete & Tracked")
            local limit = math.min(#ach.nearComplete, 20)
            for i = 1, limit do
                local a = ach.nearComplete[i]
                local tag = a.tracked and "[Tracked] " or ""
                local catStr = (a.category and a.category ~= "") and (" (" .. a.category .. ")") or ""
                local progStr = (a.progress and a.progress ~= "")
                    and string.format(" — %s (%d%%)", a.progress, a.percent or 0) or ""
                local missStr = ""
                if a.missing and #a.missing > 0 then
                    missStr = " | Missing: " .. table.concat(a.missing, ", ")
                    if (a.remaining or 0) > #a.missing then
                        missStr = missStr .. string.format(" (+%d more)", a.remaining - #a.missing)
                    end
                end
                add(string.format("- %s**%s**%s%s%s", tag, a.name, catStr, progStr, missStr))
            end
        end
        add("")
    end

    if include.alts and snap.alts and snap.alts.characters and #snap.alts.characters > 0 then
        local charWord = (snap.alts.count == 1) and "character" or "characters"
        local totalPlayedPart = (snap.alts.totalPlayed and snap.alts.totalPlayed ~= "")
            and (" | Total /played: " .. snap.alts.totalPlayed) or ""
        add(string.format("## Account Roster (%d %s | Total Gold: %s%s)",
            snap.alts.count, charWord, snap.alts.totalGold, totalPlayedPart))
        for _, ch in ipairs(snap.alts.characters) do
            local cleanSpec = self.CleanSpecName and self:CleanSpecName(ch.spec, ch.class) or ch.spec
            local specPart = cleanSpec and (" " .. cleanSpec) or ""
            local realmPart = (ch.realm and ch.realm ~= "") and (" (" .. ch.realm .. ")") or ""
            local profParts = {}
            for _, p in ipairs(ch.professions or {}) do
                table.insert(profParts, string.format("%s %d/%d", p.name, p.rank or 0, p.maxRank or 0))
            end
            local profStr = (#profParts > 0) and (" | " .. table.concat(profParts, ", ")) or ""
            local playedStr = (ch.playedTotal and ch.playedTotal ~= "") and (" | /played: " .. ch.playedTotal) or ""
            local curTag = ch.isCurrent and " *(current)*" or ""
            add(string.format("- **%s**%s — Lv %d %s%s %s | %s | %s%s%s%s",
                ch.name, realmPart, ch.level, ch.race or "", specPart, ch.class or "",
                ch.gold or "0c", (ch.zone and ch.zone ~= "") and ch.zone or "Unknown", profStr, playedStr, curTag))
        end
        if snap.alts.count == 1 then
            add("- *(Log into your other characters once to include them here)*")
        end
        add("")
    end

    if include.altLedger and snap.altLedger and (snap.altLedger.characterCount or 0) > 1 then
        local lg = snap.altLedger
        add(string.format("## Cross-Alt Materials & BoE Ledger (%d characters)", lg.characterCount))
        if lg.boeGear and #lg.boeGear > 0 then
            local bParts = {}
            for _, b in ipairs(lg.boeGear) do
                table.insert(bParts, string.format("%s (%s %s)", b.name, b.owner, b.location))
            end
            add("- **Account BoE Gear:** " .. table.concat(bParts, ", "))
        end
        if lg.materials and #lg.materials > 0 then
            local mParts = {}
            for i = 1, math.min(#lg.materials, 30) do
                local m = lg.materials[i]
                table.insert(mParts, string.format("%s x%d", m.name, m.total))
            end
            add("- **Top Account Materials:** " .. table.concat(mParts, ", "))
        end
        add("")
    end

    if include.interfaceInfo and snap.interfaceInfo then
        local ui = snap.interfaceInfo
        add("## Interface & Addons")
        if ui.enabledAddons and #ui.enabledAddons > 0 then
            local aParts = {}
            for _, a in ipairs(ui.enabledAddons) do
                table.insert(aParts, a.version and (a.name .. " (" .. a.version .. ")") or a.name)
            end
            add(string.format("- **Enabled Addons (%d):** %s", #aParts, table.concat(aParts, ", ")))
        end
        local gCount = (ui.macros and ui.macros.global) and #ui.macros.global or 0
        local cCount = (ui.macros and ui.macros.character) and #ui.macros.character or 0
        if gCount + cCount > 0 then
            add(string.format("- **Macros:** %d account / %d character saved", gCount, cCount))
        end
        if ui.actionBarSpells and #ui.actionBarSpells > 0 then
            add(string.format("- **Slotted Action Bar Abilities (%d):** %s", #ui.actionBarSpells, table.concat(ui.actionBarSpells, ", ")))
        end
        add("")
    end

    if include.completedQuests and snap.completedQuests and snap.completedQuests.ids then
        add(string.format("## Completed Quest IDs (%d)", snap.completedQuests.count or 0))
        local strIDs = {}
        for i, id in ipairs(snap.completedQuests.ids) do
            strIDs[i] = tostring(id)
        end
        add(table.concat(strIDs, ","))
        add("")
    end

    return table.concat(out, "\n")
end

-- Pure-Lua JSON Serializer
local function EscapeJSON(str)
    str = tostring(str)
    str = str:gsub("\\", "\\\\")
    str = str:gsub("\"", "\\\"")
    str = str:gsub("\b", "\\b")
    str = str:gsub("\f", "\\f")
    str = str:gsub("\n", "\\n")
    str = str:gsub("\r", "\\r")
    str = str:gsub("\t", "\\t")
    str = str:gsub("[%z\1-\31]", function(c)
        return string.format("\\u%04x", string.byte(c))
    end)
    return "\"" .. str .. "\""
end

local function IsArray(tbl)
    local count = 0
    for k in pairs(tbl) do
        if type(k) ~= "number" or k <= 0 or math.floor(k) ~= k then
            return false
        end
        count = count + 1
    end
    for i = 1, count do
        if tbl[i] == nil then return false end
    end
    return true
end

local function EncodeValue(val, buf)
    local t = type(val)
    if val == nil then
        table.insert(buf, "null")
    elseif t == "boolean" then
        table.insert(buf, val and "true" or "false")
    elseif t == "number" then
        if val ~= val or val == math.huge or val == -math.huge then
            table.insert(buf, "null")
        else
            table.insert(buf, tostring(val))
        end
    elseif t == "string" then
        table.insert(buf, EscapeJSON(val))
    elseif t == "table" then
        if IsArray(val) then
            table.insert(buf, "[")
            for i = 1, #val do
                if i > 1 then table.insert(buf, ",") end
                EncodeValue(val[i], buf)
            end
            table.insert(buf, "]")
        else
            local keys = {}
            for k in pairs(val) do
                if type(k) == "string" or type(k) == "number" then
                    table.insert(keys, k)
                end
            end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            table.insert(buf, "{")
            for i, k in ipairs(keys) do
                if i > 1 then table.insert(buf, ",") end
                table.insert(buf, EscapeJSON(tostring(k)))
                table.insert(buf, ":")
                EncodeValue(val[k], buf)
            end
            table.insert(buf, "}")
        end
    else
        table.insert(buf, "null")
    end
end

function LE:ToJSON(snap)
    local buf = {}
    EncodeValue(snap, buf)
    return table.concat(buf)
end
