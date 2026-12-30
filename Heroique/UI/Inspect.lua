local _, ns = ...

-- Inspecting other players in the same style. As with your own panel, the game's window stays in charge: it opens, closes
-- and asks the server; this one follows it. Everything here is either what the game shows for that player or added up from
-- the gear they wear, and the window says which.
local theme, ui, L, stats, api, ranks = ns.theme, ns.ui, ns.L, ns.stats, ns.api, ns.ranks

local inspect = {}
ns.inspect = inspect

local STAGE, SIDE, HEADER, HEIGHT = 340, 262, 50, 500
local SLOT, EDGE, TOP = 37, 12, 12
local window, model, scroll
local slots, cards, decorations = {}, {}, {}
local CARDS = { "gear", "stats", "honor" }
local group

-- Reading ----------------------------------------------------------------------------------------
-- The order stats are listed in. The names are the game's own, so they're already in your language.
local ORDER = { "RESISTANCE0_NAME", "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
    "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_CRIT_RATING_SHORT",
    "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT",
    "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "RESISTANCE2_NAME", "RESISTANCE3_NAME",
    "RESISTANCE4_NAME", "RESISTANCE5_NAME", "RESISTANCE6_NAME" }
local place = {}
for index, key in ipairs(ORDER) do place[key] = index end

local function ReadGear(unit)
    local result = { slots = {}, stats = {}, itemLevel = 0, pending = false }
    local total, places, twoHanded = 0, 0, false
    for _, definition in ipairs(ns.data.SLOTS) do
        local link = definition.id ~= 0 and GetInventoryItemLink(unit, definition.id)
        local slot = { link = link or nil }
        result.slots[definition.id] = slot
        if link then
            local name, _, quality = api.GetItemInfo(link)
            slot.name, slot.quality = name, quality
            if name then slot.level = api.GetItemLevel(link) else result.pending = true end
            if definition.id == 16 and select(4, api.GetItemInfoInstant(link)) == "INVTYPE_2HWEAPON" then twoHanded = true end
            for key, amount in pairs(api.GetItemStats(link) or {}) do
                if _G[key] and type(amount) == "number" and not key:find("DAMAGE_PER_SECOND") then
                    result.stats[key] = (result.stats[key] or 0) + amount
                end
            end
        end
        if not definition.cosmetic then
            places, total = places + 1, total + (slot.level or 0)
        end
    end
    if twoHanded then total = total + (result.slots[16].level or 0) end
    result.itemLevel = places > 0 and total / places or 0
    return result
end

-- Cards ------------------------------------------------------------------------------------------
local function FillCard(id, rows, y, glide)
    local card = cards[id]
    if not card then
        card = ui.Card(scroll.content, L.INSPECT_CARDS[id][1])
        card.rows = {}
        group:Dress(card, id, { tip = L.INSPECT_CARDS[id][2] })
        cards[id] = card
    end
    if #rows == 0 then
        card:Hide()
        return y
    end
    local height = math.floor(19 * theme.TextScale())
    local width = scroll.content:GetWidth()
    for index, data in ipairs(rows) do
        local row = card.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, card)
            row.label = theme.Label(row, "Body", "cardMuted")
            row.label:SetPoint("LEFT")
            row.change = theme.Label(row, "NumberSmall", "good", "RIGHT")
            row.change:SetPoint("RIGHT")
            row.value = theme.Label(row, "Number", "cardText", "RIGHT")
            ui.Hover(row, function(t)
                if not row.data.tip then return end
                t:Title(row.data[1], row.data[2])
                row.data.tip(t)
            end)
            card.rows[index] = row
        end
        row.data = data
        row.label:SetText(data[1])
        row.value:SetText(data[2])
        -- The arrow is how they compare with you.
        local difference = data.difference
        local shown = difference and math.abs(difference) >= (data.least or 0.5)
        if shown then
            local color = theme.colors[difference > 0 and "good" or "bad"]
            row.change:SetText(("|T%s:9:9:0:0:32:32:0:32:0:32:%d:%d:%d|t%s"):format(
                theme.MEDIA .. (difference > 0 and "IconUp" or "IconDown"), color[1] * 255, color[2] * 255, color[3] * 255,
                stats.Format(data.kind or "number", math.abs(difference))))
            theme.Ink(row.change, difference > 0 and "good" or "bad")
        else
            row.change:SetText("")
        end
        row.value:ClearAllPoints()
        row.value:SetPoint("RIGHT", data.compared and -50 or 0, 0)
        row.label:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
        -- Long rank names at a large text size: the name and the value both get a little smaller.
        local room = width - 22 - (data.compared and 50 or 0) - 6
        local value = theme.TextWidth(row.value)
        local share = math.min(value, room * value / math.max(1, value + theme.TextWidth(row.label)))
        theme.Shrink(row.value, share)
        theme.Shrink(row.label, room - share)
        row:SetPoint("TOPLEFT", 11, -(35 + (index - 1) * height))
        row:SetSize(width - 22, height)
        row:Show()
    end
    for index = #rows + 1, #card.rows do card.rows[index]:Hide() end
    local tall = group:Mark(card) and ui.BOX_FOLDED or 35 + #rows * height + 8
    group:Place(card, 0, y, width, tall, glide)
    return y + tall + 10
end

local function CompareTip(theirs, mine, kind)
    return function(t)
        t:Row(L.THEIRS, stats.Format(kind, theirs))
        t:Row(L.YOURS, stats.Format(kind, mine))
    end
end

local function GearRows(theirs, mine)
    return { { L.STATS.itemLevel[1], stats.Format("decimal", theirs.itemLevel), difference = theirs.itemLevel - mine.itemLevel,
        least = 0.05, kind = "decimal", compared = true, tip = CompareTip(theirs.itemLevel, mine.itemLevel, "decimal") } }
end

local function StatRows(theirs, mine)
    local keys = {}
    for key, amount in pairs(theirs.stats) do if amount ~= 0 then keys[#keys + 1] = key end end
    table.sort(keys, function(a, b)
        local first, second = place[a] or 99, place[b] or 99
        if first ~= second then return first < second end
        return a < b
    end)
    local rows = {}
    for index, key in ipairs(keys) do
        local amount, own = theirs.stats[key], mine.stats[key] or 0
        rows[index] = { _G[key], stats.Comma(amount), difference = amount - own, compared = true, tip = CompareTip(amount, own, "number") }
    end
    return rows
end

local function HonorRows()
    local unit = InspectFrame.unit
    local rank = UnitPVPRank and GetPVPRankInfo and select(2, GetPVPRankInfo(UnitPVPRank(unit))) or 0
    local rows = { { L.INSPECT_RANK, rank > 0 and ranks.Name(rank) or L.NO_RANK, tip = rank > 0 and function(t)
        t:Text(L.RANK:format(rank))
    end or nil } }
    if HasInspectHonorData and HasInspectHonorData() then
        local _, _, _, _, weekHK, weekHonor, lastHK, lastHonor, _, lifeHK, lifeDK, highest = GetInspectHonorData()
        local best = (highest or 0) > 0 and select(2, GetPVPRankInfo(highest)) or 0
        for _, data in ipairs({ { L.INSPECT_WEEK_HONOR, weekHonor, weekHK }, { L.INSPECT_LAST_HONOR, lastHonor, lastHK } }) do
            rows[#rows + 1] = { data[1], stats.Comma(data[2] or 0), tip = function(t)
                t:Row(L.HONOR_ROWS.HK, stats.Comma(data[3] or 0))
            end }
        end
        rows[#rows + 1] = { L.HONOR_ROWS.LIFE_HK, stats.Comma(lifeHK or 0) }
        rows[#rows + 1] = { L.HONOR_ROWS.LIFE_DK, stats.Comma(lifeDK or 0) }
        if best > 0 then rows[#rows + 1] = { L.HONOR_ROWS.HIGHEST, ranks.Name(best) } end
    end
    return rows
end

-- Filling it in ----------------------------------------------------------------------------------
local function UpdateHeader(unit)
    window.name:SetText(GetUnitName(unit, true) or "")
    local _, class = UnitClass(unit)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    theme.Ink(window.name, "wordmark")
    if ns.db.nameColor == "class" and color then theme.InkColor(window.name, color.r, color.g, color.b) end
    local level = UnitLevel(unit) or 0
    local parts = { strtrim((level > 0 and L.LEVEL:format(level) or L.LEVEL_UNKNOWN) .. " " .. (UnitRace(unit) or "") .. " "
        .. (UnitClass(unit) or "")) }
    local guild, rank = GetGuildInfo(unit)
    if guild then parts[2] = ns.db.header.guildRank and rank and L.GUILD_RANK:format(rank, guild) or guild end
    window.about:SetText(table.concat(parts, "  ·  "))
    theme.Shrink(window.name, STAGE + SIDE - 64)
    theme.Shrink(window.about, STAGE + SIDE - 64)
    -- Larger text needs a taller header; the window grows by the same amount.
    local height = theme.HeaderHeight()
    window.header:SetHeight(height)
    window.stage:SetPoint("TOPLEFT", 0, -height)
    window.side:SetPoint("TOPLEFT", STAGE, -height)
    window:SetHeight(HEIGHT - HEADER + height)
end

local function UpdateSlot(definition, slot)
    local deco, button = decorations[definition.id], slots[definition.id]
    if not deco then return end
    ns.stage.ShowQuality(deco, slot.link and (slot.quality or 1) or nil)
    deco.level:SetText(ns.db.itemLevels and not definition.cosmetic and slot.level or "")
    deco.wear:Hide()
    button:SetAlpha(slot.link and 1 or ns.stage.EMPTY)
end

function inspect.Update(glide)
    local unit = InspectFrame and InspectFrame.unit
    if not window or not window:IsShown() or not unit or not UnitExists(unit) then return end
    UpdateHeader(unit)
    local theirs, mine = ReadGear(unit), ReadGear("player")
    inspect.pending = theirs.pending or mine.pending
    for _, definition in ipairs(ns.data.SLOTS) do
        if definition.id ~= 0 then UpdateSlot(definition, theirs.slots[definition.id]) end
    end
    scroll.content:SetWidth(SIDE - 28)
    local rows = { gear = GearRows(theirs, mine), stats = StatRows(theirs, mine), honor = HonorRows() }
    local y = 0
    for _, id in ipairs(group:Order(CARDS)) do y = FillCard(id, rows[id], y, glide) end
    scroll:SetContentHeight(y - 8)
end

-- Building it ------------------------------------------------------------------------------------
local function Build()
    window = CreateFrame("Frame", "HeroiqueInspectFrame", UIParent)
    inspect.window = window
    window:Hide()
    window:SetFrameStrata("MEDIUM")
    window:SetToplevel(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    window:SetSize(STAGE + SIDE, HEIGHT)
    window:SetPoint("CENTER") -- until it's put in its place
    for index = 1, 4 do
        local ring = theme.Texture(window, "BACKGROUND", -8)
        ring:SetPoint("TOPLEFT", -index * 2, index * 2)
        ring:SetPoint("BOTTOMRIGHT", index * 2, -index * 2 - 1)
        ring:SetColorTexture(0, 0, 0, 0.1)
    end
    theme.Block(window, "window", "BACKGROUND", -6)

    local header = CreateFrame("Frame", nil, window)
    window.header = header
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER)
    theme.Fade(theme.Block(header, "headerTop"), "headerTop", "headerBottom")
    local rule = theme.Line(header, "headerRule", true)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    if window.SetDontSavePosition then window:SetDontSavePosition(true) end -- Heroique remembers the place itself
    local moving = false
    header:SetScript("OnDragStart", function()
        if ns.db.locked then return end
        moving = true
        window:StartMoving()
    end)
    local function Stop()
        if not moving then return end
        moving = false
        window:StopMovingOrSizing()
        ns.db.inspectPoint = ns.places.Write(window, ns.db.inspectPoint)
    end
    window.StopMoving = Stop
    header:SetScript("OnDragStop", Stop)
    header:SetScript("OnHide", Stop)
    window.name = theme.Label(header, "Name", "wordmark")
    window.name:SetPoint("TOPLEFT", 14, -7)
    window.name:SetPoint("RIGHT", -50, 0)
    window.about = theme.Label(header, "Small", "headerMuted")
    window.about:SetPoint("BOTTOMLEFT", 14, 8)
    window.about:SetPoint("RIGHT", -50, 0)

    window.cross = ui.CloseCross(header, InspectFrame, InspectFrameCloseButton or InspectFrame.CloseButton,
        function() ui.FadeAway(window, 0.12) end)
    window.cross:SetPoint("RIGHT", -12, 0)

    local stage = CreateFrame("Frame", "HeroiqueInspectStage", window)
    window.stage = stage
    stage:SetPoint("TOPLEFT", 0, -HEADER)
    stage:SetPoint("BOTTOMLEFT")
    stage:SetWidth(STAGE)
    local back = CreateFrame("Frame", nil, stage)
    back:SetAllPoints()
    back:SetFrameLevel(stage:GetFrameLevel())
    back:SetClipsChildren(true)
    theme.Fade(theme.Block(back, "panelTop"), "panelTop", "panelBottom")
    local glow = theme.Texture(back, "BORDER")
    glow:SetTexture(theme.MEDIA .. "Glow")
    glow:SetSize(420, 420)
    glow:SetPoint("CENTER", 0, 10)
    theme.Tint(glow, "accent", 0.2)

    ns.stage.Light(back):Place(STAGE, HEIGHT - HEADER - TOP - SLOT - 20)

    model = ui.Model(stage, function(self)
        if not InspectFrame.unit then return end
        local seen = self:SetUnit(InspectFrame.unit, false)
        window.far:SetShown(seen == false)
    end)
    model:SetFrameLevel(stage:GetFrameLevel() + 2)
    model:SetPoint("TOPLEFT", EDGE + SLOT + 4, -8)
    model:SetPoint("BOTTOMRIGHT", -(EDGE + SLOT + 4), TOP + SLOT + 6)
    window.far = theme.Label(stage, "Body", "muted", "CENTER")
    window.far:SetPoint("CENTER", model)
    window.far:SetWidth(180)
    window.far:SetWordWrap(true)
    window.far:SetText(L.TOO_FAR)

    local left, right, bottom, pitch = 0, 0, 0, 45
    local rows = HEIGHT - HEADER - TOP - SLOT
    for _, definition in ipairs(ns.data.SLOTS) do
        local button = _G[definition.frame:gsub("^Character", "Inspect")]
        if button and definition.id ~= 0 then
            button:SetParent(stage)
            button:SetFrameLevel(stage:GetFrameLevel() + 6)
            ns.stage.StyleSlot(button, definition)
            decorations[definition.id], slots[definition.id] = ns.stage.Decorate(definition, button), button
            button:ClearAllPoints()
            if definition.side == "left" then
                button:SetPoint("TOPLEFT", EDGE, -(TOP + left * pitch))
                left = left + 1
            elseif definition.side == "right" then
                button:SetPoint("TOPLEFT", STAGE - EDGE - SLOT, -(TOP + right * pitch))
                right = right + 1
            else
                button:SetPoint("TOPLEFT", (STAGE - 3 * SLOT - 12) / 2 + bottom * (SLOT + 6), -rows)
                bottom = bottom + 1
            end
        end
    end

    local side = CreateFrame("Frame", nil, window)
    window.side = side
    side:SetPoint("TOPLEFT", STAGE, -HEADER)
    side:SetPoint("BOTTOMRIGHT")
    side:SetClipsChildren(true)
    local line = theme.Line(side, "divider", false)
    line:SetPoint("TOPLEFT")
    line:SetPoint("BOTTOMLEFT")
    scroll = ui.Scroll(side)
    group = ui.BoxGroup("inspect", { scroll = scroll, LayOut = function(glide) inspect.Update(glide) end })
    scroll:SetPoint("TOPLEFT", 14, -14)
    scroll:SetPoint("BOTTOMRIGHT", -4, 14)
    local edge = CreateFrame("Frame", nil, window)
    edge:SetAllPoints()
    edge:SetFrameLevel(window:GetFrameLevel() + 30)
    theme.Border(edge, "headerRule", 1, "OVERLAY", 0.75)
end

-- Where it was last. The first time it stands beside your own panel if that's open and there's room.
local function Place()
    local scale, main, places = ns.db.scale, ns.window, ns.places
    window:SetScale(scale)
    local x, y = places.Read(ns.db.inspectPoint)
    if not x then
        x, y = places.Default(window:GetWidth() * scale, window:GetHeight() * scale)
        if main:IsShown() and (main:GetRight() + 14 + window:GetWidth()) * scale < UIParent:GetWidth() then
            x, y = (main:GetRight() + 14) * scale, main:GetTop() * scale
        end
    end
    places.Put(window, x, y)
end

local function Attach()
    if inspect.attached or not InspectFrame then return end
    inspect.attached = true
    Build()
    InspectFrame:SetAlpha(0)
    InspectFrame:SetClampedToScreen(false)
    -- The game places its panels itself; each time, this one goes straight back off the screen.
    local moving = false
    local function Park()
        if moving then return end
        moving = true
        InspectFrame:ClearAllPoints()
        InspectFrame:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -200, 200)
        moving = false
    end
    hooksecurefunc(InspectFrame, "SetPoint", Park)
    Park()
    InspectFrame:HookScript("OnShow", function()
        Place()
        window.cross.Restore()
        window.far:Hide()
        ui.Fade(window, true, 0.18)
        model:Reload()
        scroll:ScrollTo(0, true)
        inspect.Update()
        -- Honor comes separately and only when asked for, the same request the game's own Honor tab makes.
        if RequestInspectHonorData and HasInspectHonorData and not HasInspectHonorData() then
            C_Timer.After(0.3, function() if InspectFrame:IsShown() then RequestInspectHonorData() end end)
        end
    end)
    InspectFrame:HookScript("OnHide", function()
        window.StopMoving()
        if not ns.places.Read(ns.db.inspectPoint) then ns.db.inspectPoint = ns.places.Write(window) end
        -- The game's slot buttons fill their tooltip in again on every frame, and there's no one to read it from any more. With
        -- another owner it's no longer theirs.
        for _, button in pairs(slots) do
            if GameTooltip:IsOwned(button) then
                GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
                GameTooltip:Hide()
                ResetCursor()
                break
            end
        end
        ui.FadeAway(window, 0.12)
    end)
end

local function Soon() ns.Soon("inspect", 0.1, inspect.Update) end
ns.On("ADDON_LOADED", function(name)
    if name == "Blizzard_InspectUI" and ns.db and ns.db.replace and not ns.db.standard.inspect then Attach() end
end)
ns.On("Login", function() if ns.db.replace and not ns.db.standard.inspect and api.IsAddOnLoaded("Blizzard_InspectUI") then Attach() end end)
ns.On("INSPECT_READY", function(guid)
    if window and window:IsShown() and InspectFrame.unit and UnitGUID(InspectFrame.unit) == guid then Soon() end
end)
ns.On("INSPECT_HONOR_UPDATE", function() if window and window:IsShown() then Soon() end end)
ns.On("UNIT_INVENTORY_CHANGED", function(unit)
    if window and window:IsShown() and unit == InspectFrame.unit then
        Soon()
        ns.Soon("inspectModel", 0.2, function() if window:IsShown() then model:Reload() end end)
    end
end)
ns.On("GET_ITEM_INFO_RECEIVED", function() if window and window:IsShown() and inspect.pending then Soon() end end)
ns.On("ThemeChanged", function() if window and window:IsShown() then Soon() end end)
-- Another size, another screen, or back to where it starts.
for _, event in ipairs({ "SettingsChanged", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    ns.On(event, function() ns.Soon("inspectPlace", 0.1, function() if window and window:IsShown() then Place() end end) end)
end
