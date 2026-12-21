local _, LE = ...

local CHECKBOX_DEFS = {
    { key = "overview",        label = "Overview" },
    { key = "stats",           label = "Stats & Res" },
    { key = "buffs",           label = "Active Buffs" },
    { key = "gear",            label = "Gear & Stats" },
    { key = "equipmentSets",   label = "Equip Sets" },
    { key = "talents",         label = "Talents/Dual" },
    { key = "legacyTraits",    label = "Legacy Traits" },
    { key = "riding",          label = "Riding Skill" },
    { key = "pvp",             label = "PvP & Honor" },
    { key = "flightPaths",     label = "Flight Paths" },
    { key = "professions",     label = "Professions" },
    { key = "recipes",         label = "Recipes" },
    { key = "camping",         label = "Camping BPs" },
    { key = "cooldowns",       label = "Cooldowns" },
    { key = "spells",          label = "Utility Spells" },
    { key = "lockouts",        label = "Lockouts" },
    { key = "activeQuests",    label = "Active Quests" },
    { key = "exploration",     label = "All Zones" },
    { key = "bags",            label = "Bags & Value" },
    { key = "bank",            label = "Cached Bank" },
    { key = "guildBank",       label = "Guild Bank" },
    { key = "mailbox",         label = "Mailbox" },
    { key = "auctions",        label = "Auctions" },
    { key = "reputations",     label = "Reputations" },
    { key = "currencies",      label = "Currencies" },
    { key = "collections",     label = "Collections" },
    { key = "wardrobe",        label = "Wardrobe" },
    { key = "titles",          label = "Titles" },
    { key = "achievements",    label = "Achievements" },
    { key = "alts",            label = "Alt Summary" },
    { key = "altLedger",       label = "Alt Ledger" },
    { key = "interfaceInfo",   label = "UI & Addons" },
    { key = "completedQuests", label = "Completed IDs" },
}

-- =========================================================================
-- DRAGGABLE MINIMAP BUTTON (ZERO DEPENDENCIES, ROUND & SQUARE SUPPORT)
-- =========================================================================
function LE:GetMinimapPrefs()
    local prefs = self:GetPrefs()
    if type(prefs.minimap) ~= "table" then
        prefs.minimap = { hide = false, angle = 225 }
    end
    if type(prefs.minimap.angle) ~= "number" then
        prefs.minimap.angle = 225
    end
    if prefs.minimap.hide == nil then
        prefs.minimap.hide = false
    end
    return prefs.minimap
end

function LE:UpdateMinimapButtonPosition()
    local btn = self.minimapButton
    if not btn or not Minimap then return end

    local mp = self:GetMinimapPrefs()
    local angle = math.rad(mp.angle or 225)
    local cosA, sinA = math.cos(angle), math.sin(angle)
    local radius = ((Minimap:GetWidth() or 140) / 2) + 6

    local shape = (type(GetMinimapShape) == "function" and GetMinimapShape()) or "ROUND"
    local x, y
    if shape == "SQUARE" then
        local diag = math.sqrt(2) * radius
        x = math.max(-radius, math.min(cosA * diag, radius))
        y = math.max(-radius, math.min(sinA * diag, radius))
    else
        x = cosA * radius
        y = sinA * radius
    end

    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function LE:BuildCacheSummaryLine()
    local db = self:GetCharDB()
    local bankInfo = db.bank and "Bk:OK" or "Bk:--"
    local gbInfo = db.guildBank and "GB:OK" or "GB:--"
    local mailInfo = db.mailbox and ("M:" .. (db.mailbox.mailCount or 0)) or "M:--"
    local ahInfo = db.auctions and ("AH:" .. (db.auctions.activeCount or 0)) or "AH:--"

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
    local fpInfo = fpCount > 0 and ("FP:" .. fpCount) or "FP:--"

    local profCount = 0
    for _ in pairs(db.recipes or {}) do profCount = profCount + 1 end
    local profInfo = profCount > 0 and ("Rec:" .. profCount) or "Rec:--"

    local altCount = 0
    for _ in pairs((LuckyExportDB and LuckyExportDB.chars) or {}) do altCount = altCount + 1 end

    return "|cff89CFF0" .. bankInfo .. " " .. gbInfo .. " " .. mailInfo .. " " .. ahInfo .. "|r | " ..
        "|cffB388FF" .. fpInfo .. " " .. profInfo .. "|r | " ..
        "|cffFFFFFFAlts:" .. altCount .. "|r"
end

function LE:InitMinimapButton()
    if not Minimap then return end

    if not self.minimapButton then
        local btn = CreateFrame("Button", "LuckyExportMinimapButton", Minimap)
        btn:SetSize(31, 31)
        btn:SetFrameStrata("MEDIUM")
        btn:SetFrameLevel(8)
        btn:SetMovable(true)
        btn:EnableMouse(true)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:RegisterForDrag("LeftButton")
        btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetSize(21, 21)
        bg:SetPoint("CENTER", btn, "CENTER", 0, 0)
        bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(21, 21)
        icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
        icon:SetTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
        icon:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375)
        if btn.CreateMaskTexture and icon.AddMaskTexture then
            pcall(function()
                local mask = btn:CreateMaskTexture()
                mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                mask:SetAllPoints(icon)
                icon:AddMaskTexture(mask)
            end)
        end

        local border = btn:CreateTexture(nil, "OVERLAY")
        border:SetSize(53, 53)
        border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

        btn:SetScript("OnDragStart", function(selfBtn)
            selfBtn.isDragging = true
            GameTooltip:Hide()
            selfBtn:SetScript("OnUpdate", function()
                local cx, cy = Minimap:GetCenter()
                local scale = Minimap:GetEffectiveScale() or 1
                local mx, my = GetCursorPosition()
                mx, my = mx / scale, my / scale
                if cx and cy then
                    local deg = math.deg(math.atan2(my - cy, mx - cx))
                    LE:GetMinimapPrefs().angle = deg
                    LE:UpdateMinimapButtonPosition()
                end
            end)
        end)

        btn:SetScript("OnDragStop", function(selfBtn)
            selfBtn:SetScript("OnUpdate", nil)
            selfBtn.isDragging = false
        end)

        btn:SetScript("OnClick", function(_, mouseBtn)
            if mouseBtn == "RightButton" then
                if IsShiftKeyDown and IsShiftKeyDown() then
                    LE:SetMinimapButtonHidden(true)
                    LE:Print("Minimap button hidden. Type |cff7C3AED/le minimap|r or toggle it inside |cff7C3AED/le|r to show it again.")
                    return
                end
                if InCombatLockdown and InCombatLockdown() then
                    LE:Print("Wait until you leave combat before saving & reloading.")
                    return
                end
                LE:SaveFullSnapshot()
                LE:Print("Full snapshot captured. Reloading UI to flush LuckyExport.lua to disk...")
                ReloadUI()
            else
                if InCombatLockdown and InCombatLockdown() then
                    LE:Print("Wait until you leave combat to open LuckyExport.")
                    return
                end
                if IsShiftKeyDown and IsShiftKeyDown() and LE.ToggleViewer then
                    LE:ToggleViewer()
                else
                    LE:ToggleUI()
                end
            end
        end)

        btn:SetScript("OnEnter", function(selfBtn)
            if selfBtn.isDragging then return end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
            GameTooltip:SetText("LuckyExport v" .. LE.VERSION .. " — " .. LE:GetFullPlayerName(), 0.54, 0.81, 0.94)
            GameTooltip:AddLine(LE:BuildCacheSummaryLine(), 1, 1, 1)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cff89CFF0Left-Click:|r Open Export Window", 1, 1, 1)
            GameTooltip:AddLine("|cff89CFF0Shift + Left-Click:|r Open In-Game Viewer", 1, 1, 1)
            GameTooltip:AddLine("|cffB388FFRight-Click:|r Save Full Snapshot & Reload", 1, 1, 1)
            GameTooltip:AddLine("|cffCCCCCCShift + Right-Click:|r Hide Minimap Button", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("|cffCCCCCCDrag:|r Move Around Minimap", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)

        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        self.minimapButton = btn
    end

    self:UpdateMinimapButtonPosition()
    local mp = self:GetMinimapPrefs()
    if mp.hide then
        self.minimapButton:Hide()
    else
        self.minimapButton:Show()
    end
end

function LE:SetMinimapButtonHidden(hidden)
    local mp = self:GetMinimapPrefs()
    mp.hide = hidden and true or false

    if not self.minimapButton and Minimap then
        self:InitMinimapButton()
    end
    if self.minimapButton then
        if mp.hide then
            self.minimapButton:Hide()
        else
            self:UpdateMinimapButtonPosition()
            self.minimapButton:Show()
        end
    end
    if self.frame and self.frame.minimapCheck then
        self.frame.minimapCheck:SetChecked(not mp.hide)
    end
end

function LE:ToggleMinimapButton()
    local mp = self:GetMinimapPrefs()
    local nextHidden = not mp.hide
    self:SetMinimapButtonHidden(nextHidden)
    if nextHidden then
        self:Print("Minimap button hidden. Type |cff7C3AED/le minimap|r or toggle it inside |cff7C3AED/le|r to restore.")
    else
        self:Print("Minimap button shown.")
    end
end

-- =========================================================================
-- MAIN EXPORT WINDOW
-- =========================================================================
local function CreateMainFrame()
    local f = CreateFrame("Frame", "LuckyExportFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(780, 680)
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

    table.insert(UISpecialFrames, "LuckyExportFrame")

    local titleIcon = f:CreateTexture(nil, "OVERLAY")
    titleIcon:SetSize(18, 18)
    titleIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -3)
    titleIcon:SetTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
    titleIcon:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375)

    if f.TitleText then
        f.TitleText:SetText("LuckyExport v" .. LE.VERSION .. " — " .. LE:GetFullPlayerName())
    end

    local prefs = LE:GetPrefs()

    -- Format & Preset Buttons
    local mdBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    mdBtn:SetSize(130, 22)
    mdBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -32)
    mdBtn:SetText("Markdown")

    local jsonBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    jsonBtn:SetSize(92, 22)
    jsonBtn:SetPoint("LEFT", mdBtn, "RIGHT", 4, 0)
    jsonBtn:SetText("Full JSON")

    local allOnBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    allOnBtn:SetSize(64, 22)
    allOnBtn:SetPoint("LEFT", jsonBtn, "RIGHT", 8, 0)
    allOnBtn:SetText("All On")

    local compactBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    compactBtn:SetSize(82, 22)
    compactBtn:SetPoint("LEFT", allOnBtn, "RIGHT", 4, 0)
    compactBtn:SetText("Compact")

    local statusText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusText:SetPoint("LEFT", compactBtn, "RIGHT", 10, 0)
    statusText:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    statusText:SetJustifyH("LEFT")
    f.statusText = statusText

    local function UpdateFormatButtons()
        local isMD = (LE:GetPrefs().format ~= "json")
        mdBtn:SetEnabled(not isMD)
        jsonBtn:SetEnabled(isMD)
    end

    mdBtn:SetScript("OnClick", function()
        LE:GetPrefs().format = "markdown"
        UpdateFormatButtons()
        LE:RefreshExport()
    end)

    jsonBtn:SetScript("OnClick", function()
        LE:GetPrefs().format = "json"
        UpdateFormatButtons()
        LE:RefreshExport()
    end)

    -- Category Checkboxes (6 columns x 6 rows)
    f.checkboxes = {}
    local cols = 6
    local colWidth = 124
    for i, def in ipairs(CHECKBOX_DEFS) do
        local row = math.floor((i - 1) / cols)
        local col = (i - 1) % cols

        local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (col * colWidth), -60 - (row * 22))
        cb:SetChecked(prefs.include[def.key] == true)

        local label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", cb, "RIGHT", 1, 0)
        label:SetText(def.label)

        cb:SetScript("OnClick", function(self)
            LE:GetPrefs().include[def.key] = self:GetChecked() and true or false
            LE:RefreshExport()
        end)

        f.checkboxes[def.key] = cb
    end

    -- Dedicated Minimap Button Show/Hide Toggle (bottom-right of checkbox grid, independent of export presets)
    local minimapCB = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    minimapCB:SetSize(20, 20)
    minimapCB:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (4 * colWidth), -60 - (5 * 22))
    minimapCB:SetChecked(not LE:GetMinimapPrefs().hide)

    local minimapLabel = minimapCB:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    minimapLabel:SetPoint("LEFT", minimapCB, "RIGHT", 2, 0)
    minimapLabel:SetText("|cff89CFF0Show Minimap Button|r")

    minimapCB:SetScript("OnClick", function(self)
        LE:SetMinimapButtonHidden(not self:GetChecked())
    end)
    minimapCB:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Show / Hide Minimap Button", 0.54, 0.81, 0.94)
        GameTooltip:AddLine("Uncheck to hide the LuckyExport minimap icon. You can also toggle it anytime with /le minimap.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    minimapCB:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    f.minimapCheck = minimapCB

    allOnBtn:SetScript("OnClick", function()
        local inc = LE:GetPrefs().include
        for _, def in ipairs(CHECKBOX_DEFS) do
            inc[def.key] = true
            if f.checkboxes[def.key] then f.checkboxes[def.key]:SetChecked(true) end
        end
        LE:RefreshExport()
    end)

    compactBtn:SetScript("OnClick", function()
        local inc = LE:GetPrefs().include
        local heavy = {
            completedQuests = true, recipes = true, interfaceInfo = true,
            exploration = true, altLedger = true, wardrobe = true,
        }
        for _, def in ipairs(CHECKBOX_DEFS) do
            local val = not heavy[def.key]
            inc[def.key] = val
            if f.checkboxes[def.key] then f.checkboxes[def.key]:SetChecked(val) end
        end
        LE:RefreshExport()
    end)

    -- Scrollable Export Box
    local boxBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
    boxBg:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -198)
    boxBg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 46)
    boxBg:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    boxBg:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    boxBg:SetBackdropBorderColor(0.54, 0.81, 0.94, 0.7)

    local scrollFrame = CreateFrame("ScrollFrame", "LuckyExportScrollFrame", boxBg, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", boxBg, "TOPLEFT", 8, -8)
    scrollFrame:SetPoint("BOTTOMRIGHT", boxBg, "BOTTOMRIGHT", -28, 8)

    local editBox = CreateFrame("EditBox", "LuckyExportEditBox", scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetMaxBytes(0)
    editBox:SetMaxLetters(0)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetWidth(700)
    editBox:SetScript("OnEscapePressed", function() f:Hide() end)
    scrollFrame:SetScrollChild(editBox)

    f.scrollFrame = scrollFrame
    f.editBox = editBox

    -- Bottom Action Buttons
    local refreshBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refreshBtn:SetSize(84, 24)
    refreshBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 14)
    refreshBtn:SetText("Refresh")
    refreshBtn:SetScript("OnClick", function()
        if RequestRaidInfo then pcall(RequestRaidInfo) end
        LE:RefreshExport()
    end)

    local selectBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    selectBtn:SetSize(136, 24)
    selectBtn:SetPoint("LEFT", refreshBtn, "RIGHT", 6, 0)
    selectBtn:SetText("Select All (Ctrl+C)")
    selectBtn:SetScript("OnClick", function()
        editBox:SetFocus()
        editBox:HighlightText()
    end)

    local playedBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    playedBtn:SetSize(102, 24)
    playedBtn:SetPoint("LEFT", selectBtn, "RIGHT", 6, 0)
    playedBtn:SetText("Grab /played")
    playedBtn:SetScript("OnClick", function()
        if RequestTimePlayed then
            RequestTimePlayed()
        end
    end)

    local saveReloadBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    saveReloadBtn:SetSize(116, 24)
    saveReloadBtn:SetPoint("LEFT", playedBtn, "RIGHT", 6, 0)
    saveReloadBtn:SetText("Save & Reload")
    saveReloadBtn:SetScript("OnClick", function()
        if InCombatLockdown and InCombatLockdown() then
            LE:Print("Wait until you leave combat before saving & reloading.")
            return
        end
        LE:SaveFullSnapshot()
        ReloadUI()
    end)
    saveReloadBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Save Full Snapshot & Reload UI", 0.54, 0.81, 0.94)
        GameTooltip:AddLine("Writes 100% of your character data into SavedVariables/LuckyExport.lua for direct file upload or Viewer inspection.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    saveReloadBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local viewerBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    viewerBtn:SetSize(96, 24)
    viewerBtn:SetPoint("LEFT", saveReloadBtn, "RIGHT", 6, 0)
    viewerBtn:SetText("Visual Viewer")
    viewerBtn:SetScript("OnClick", function()
        f:Hide()
        if LE.ToggleViewer then
            LE:ToggleViewer(true)
        end
    end)
    viewerBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Open In-Game Character Viewer", 0.54, 0.81, 0.94)
        GameTooltip:AddLine("Preview your exported character and all saved alts in a tabbed, searchable dashboard right inside WoW (/le view).", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    viewerBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local countText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 20)
    countText:SetJustifyH("RIGHT")
    f.countText = countText

    UpdateFormatButtons()
    return f
end

function LE:UpdateCacheStatus()
    if not self.frame or not self.frame.statusText then return end
    self.frame.statusText:SetText(self:BuildCacheSummaryLine())
end

function LE:RefreshExport()
    if not self.frame then return end
    local prefs = self:GetPrefs()
    local snap = self:BuildSnapshot(prefs.include)
    self:SaveFullSnapshot()

    local text
    if prefs.format == "json" then
        text = self:ToJSON(snap)
    else
        text = self:ToMarkdown(snap, prefs.include)
    end

    self.frame.editBox:SetText(text)
    self.frame.editBox:SetCursorPosition(0)
    self.frame.scrollFrame:SetVerticalScroll(0)
    if self.frame.TitleText then
        self.frame.TitleText:SetText("LuckyExport v" .. LE.VERSION .. " — " .. self:GetFullPlayerName())
    end
    self.frame.countText:SetText(string.format("%d chars | Saved", #text))
    if self.frame.minimapCheck then
        self.frame.minimapCheck:SetChecked(not self:GetMinimapPrefs().hide)
    end
    self:UpdateCacheStatus()
end

function LE:ToggleUI()
    if not self.frame then
        self.frame = CreateMainFrame()
    end
    if self.frame:IsShown() then
        self.frame:Hide()
    else
        if self.viewerFrame and self.viewerFrame:IsShown() then
            self.viewerFrame:Hide()
        end
        if RequestRaidInfo then pcall(RequestRaidInfo) end
        self.frame:Show()
        if self.frame.Raise then self.frame:Raise() end
        self:RefreshExport()
        self.frame.editBox:SetFocus()
        self.frame.editBox:HighlightText()
    end
end
