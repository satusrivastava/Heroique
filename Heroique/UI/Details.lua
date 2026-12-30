local _, ns = ...

-- The stats beside your character: who the numbers are for, your goals, and a card for each group of stats.
local theme, ui, L, stats, presets = ns.theme, ns.ui, ns.L, ns.stats, ns.presets

local details = {}
ns.details = details

local PAD, GAP, TOOLS = 16, 8, 28
local INSET, BETWEEN = 10, 24 -- from a card's edge to its text, and between two columns of rows on one card
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local frame, scroll
local cards = {} -- by category ID; "goals" is the one at the top, until you move it
local group -- folds and moves them (UI\Boxes.lua)

local function RowHeight() return math.floor(19 * theme.TextScale() + 0.5) end

-- How much room text needs -----------------------------------------------------------------------
-- The cards are fitted to their text. Widths are remembered until the font changes, so sizing the window stays cheap.
local measures, widths, stamp = {}, {}, nil
local function Wide(text, font)
    local known = widths[font .. text]
    if known then return known end
    if not measures[font] then
        measures[font] = theme.Label(frame, font)
        measures[font]:Hide()
    end
    measures[font]:SetText(text)
    known = theme.TextWidth(measures[font])
    if known > 0 then widths[font .. text] = known end
    return known
end

-- The room for a stat's number, and for the "+12" beside it. Both are taken a little larger than what's there now, so the
-- cards keep their size while numbers change and buffs come and go.
local function Zeros(text) return (text:gsub("%d", "0")) end
local function ValueRoom(stat)
    local room = Wide(Zeros(stats.Value(stat)), "Number")
    if stat.kind == "percent" and not stat.whole then
        room = math.max(room, Wide(Zeros(stats.Format("percent", stat.small and 8.88 or 88.88)), "Number"))
    end
    return room
end
local function ChangeRoom(stat)
    if stat.gear or type(ns.reading[stats.Key(stat)]) ~= "number" or not (ns.db.buffChanges or stats.Comparing()) then return 0 end
    if stat.whole then return Wide("+00%", "NumberSmall") + 5 end
    if stat.kind == "percent" then return Wide("+" .. Zeros(stats.Format("percent", 8.88)), "NumberSmall") + 5 end
    if stat.kind == "speed" then return Wide("+0.00", "NumberSmall") + 5 end
    local _, digits = stats.Value(stat):gsub("%d", "")
    return Wide("+" .. ("0"):rep(math.max(1, math.min(3, digits - 1))), "NumberSmall") + 5
end

-- Rows -------------------------------------------------------------------------------------------
local function NewRow(card)
    local row = CreateFrame("Frame", nil, card)
    row.hover = theme.Texture(row, "BACKGROUND", 1)
    row.hover:SetPoint("TOPLEFT", -6, 0)
    row.hover:SetPoint("BOTTOMRIGHT", 6, 0)
    theme.Paint(row.hover, "cardHover")
    row.hover:Hide()
    row.label = theme.Label(row, "Body", "cardMuted")
    row.label:SetPoint("LEFT")
    row.change = theme.Label(row, "NumberSmall", "good", "RIGHT")
    row.change:SetPoint("RIGHT")
    row.value = theme.Label(row, "Number", "cardText", "RIGHT")
    row.flash = theme.Texture(row, "BACKGROUND", 2)
    row.flash:SetPoint("TOPLEFT", -6, 0)
    row.flash:SetPoint("BOTTOMRIGHT", 6, 0)
    theme.Paint(row.flash, "good")
    row.flash:SetAlpha(0)
    ui.Hover(row, function(t) if row.stat then ns.StatTip(t, row.stat) end end)
    row:HookScript("OnEnter", function() row.hover:Show() end)
    row:HookScript("OnLeave", function() row.hover:Hide() end)
    row:HookScript("OnHide", function() row.hover:Hide() end)
    return row
end

-- A soft pulse behind a number that a buff just changed.
local function Flash(row, better)
    theme.Paint(row.flash, better and "good" or "bad")
    ui.Animate(row.flash, 0.9, function(part) row.flash:SetAlpha(0.28 * (1 - part)) end)
end

-- Puts a stat's number, and what changed about it, at the right end of a row. room is what's left beside the name. When the
-- change doesn't fit, the number itself turns green or red instead, and its tooltip has the rest. Returns the room it took.
local function FillNumber(row, stat, room)
    row.value:SetText(stats.Value(stat))
    row.value:ClearAllPoints()
    local changed = ns.ShowChange(row.change, stat, "good", "bad")
    local taken = row.value:GetUnboundedStringWidth()
    local beside = changed and row.change:GetUnboundedStringWidth() + 5 or 0
    local fits = taken + beside <= room
    row.change:SetShown(changed and fits)
    if changed and fits then row.value:SetPoint("RIGHT", row.change, "LEFT", -5, 0) else row.value:SetPoint("RIGHT") end
    local _, better
    if changed and not fits then
        if stats.Comparing() then _, better = stats.GearChange(stat) else _, better = stats.BuffChange(stat) end
        theme.Ink(row.value, better and "good" or "bad")
    else
        theme.Ink(row.value, "cardText")
    end
    -- The switch changes the numbers too, and that's nothing to flash about.
    local text, side = row.change:GetText() or "", stats.Side()
    if row.stat == stat and row.shownChange and row.shownChange ~= text and row.shownSide == side and text ~= ""
        and not stats.Comparing() then
        _, better = stats.BuffChange(stat)
        Flash(row, better)
    end
    row.stat, row.shownChange, row.shownSide = stat, text, side
    return taken + (fits and beside or 0)
end

local function FillRow(row, stat, width)
    local name = stats.Label(stat)
    row.label:SetText(name)
    theme.Ink(row.label, stat.color and not theme.lightCards and stat.color or "cardMuted")
    -- Names stay one size: a change that doesn't fit beside one colors the number instead.
    local taken = FillNumber(row, stat, width - 6 - Wide(name, "Body"))
    row.label:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
    theme.Shrink(row.label, width - taken - 6)
end

-- The stacked bars -------------------------------------------------------------------------------
-- Every white swing at an enemy, or every attack from one, split up by what happens to it.
local PARTS = {
    swings = { { "Miss", "chip", "mainMiss" }, { "Dodged", "physical", "dodged" }, { "Glancing", "holy", "glancing" },
        { "Hit", "caster", "swingHit" }, { "Crit", "good", "swingCrit" } },
    incoming = { { "Missed", "chip", "missed" }, { "Dodge", "good", "dodge" }, { "Parry", "caster", "parry" },
        { "Block", "tank", "block" }, { "CritTaken", "bad", "critTaken" }, { "Crushing", "shadow", "crushing" },
        { "HitTaken", "physical" } },
}

-- One roll decides, so each kind only gets the room the ones before it leave.
local function Shares(kind)
    local list, room, side = {}, 100, stats.Side()
    for index, part in ipairs(PARTS[kind]) do
        local share = part[3] and math.min(room, ns.reading[part[3] .. side] or 0) or room
        list[index], room = share, room - share
    end
    return list
end

local function NewStack(card, kind)
    local stack = CreateFrame("Frame", nil, card)
    stack.bar = CreateFrame("Frame", nil, stack)
    stack.bar:SetHeight(12)
    stack.bar:SetPoint("TOPLEFT", 0, -4)
    stack.bar:SetPoint("TOPRIGHT", 0, -4)
    theme.Block(stack.bar, "cardField")
    stack.parts, stack.legend, stack.now = {}, {}, {}
    for index, part in ipairs(PARTS[kind]) do
        local texture = theme.Texture(stack.bar, "ARTWORK")
        theme.Paint(texture, part[2])
        stack.parts[index] = texture
        local dot = theme.Texture(stack, "ARTWORK")
        dot:SetSize(7, 7)
        theme.Paint(dot, part[2])
        local label = theme.Label(stack, "Small", "cardMuted")
        stack.legend[index] = { dot = dot, label = label }
        stack.now[index] = 0
    end
    theme.Gloss(stack.bar)
    theme.Border(stack.bar, "black", 1, "OVERLAY", 0.7)
    local function Draw()
        local x, width = 0, stack.bar:GetWidth()
        for index, texture in ipairs(stack.parts) do
            local size = width * stack.now[index] / 100
            texture:SetShown(size > 0.5)
            texture:SetPoint("TOPLEFT", x, 0)
            texture:SetSize(math.max(0.5, size), 12)
            x = x + size
        end
    end
    stack.bar:SetScript("OnSizeChanged", Draw)
    function stack:Fill()
        local wanted, from = Shares(kind), {}
        for index = 1, #wanted do from[index] = self.now[index] end
        ui.Animate(self, self:IsVisible() and 0.35 or 0, function(part)
            for index = 1, #wanted do self.now[index] = from[index] + (wanted[index] - from[index]) * part end
            Draw()
        end)
        -- The key under the bar wraps when the card is narrow. Kinds that can't happen are left out.
        local x, y, width = 0, 20, self:GetWidth()
        for index, entry in ipairs(self.legend) do
            local shown = wanted[index] > 0.004
            entry.dot:SetShown(shown)
            entry.label:SetShown(shown)
            if shown then
                entry.label:SetText(L.PARTS[PARTS[kind][index][1]] .. " " .. stats.Format("decimal", wanted[index]) .. "%")
                local size = entry.label:GetUnboundedStringWidth() + 11
                if x > 0 and x + size > width then x, y = 0, y + 15 end
                entry.dot:SetPoint("TOPLEFT", x, -y - 3)
                entry.label:SetPoint("TOPLEFT", x + 11, -y)
                x = x + size + 10
            end
        end
        self.needed = y + 17
    end
    ui.Hover(stack, function(t)
        t:Title(L.STATS[kind == "swings" and "swingBar" or "incomingBar"][1])
        t:Text(stats.Fill(L.STATS[kind == "swings" and "swingBar" or "incomingBar"][2]))
        t:Rule()
        for index, share in ipairs(Shares(kind)) do
            if share > 0.004 then
                t:Row(L.PARTS[PARTS[kind][index][1]], stats.Format("percent", share), "text")
            end
        end
    end)
    return stack
end

-- Cards ------------------------------------------------------------------------------------------
local function NewCard(id)
    local card = ui.Card(scroll.content, L.CATEGORIES[id])
    card.id, card.rows, card.list = id, {}, {}
    card.title:SetPoint("TOPLEFT", INSET, -9)
    card.rule:SetPoint("TOPLEFT", INSET, -29)
    card.rule:SetPoint("TOPRIGHT", -INSET, -29)
    group:Dress(card, id, { title = L.CATEGORIES[id], inset = INSET,
        tip = function() return id == "goals" and stats.Words("GOALS_TIP") or L.CATEGORY_TIPS[id] end })
    return card
end

-- Says beside a card's title whose level its numbers are for.
local function FillNote(card)
    card.note:SetText(L.VS_LEVEL:format(stats.Target()))
    theme.Ink(card.note, "cardMuted")
end

-- How narrow a card can be with every name at full size (least), and how wide it would like to be, with room beside its
-- numbers for what buffs add (want).
local function Measure(card, least, want)
    local title = Wide(L.CATEGORIES[card.id], "Title") + INSET + 28
    card.rowLeast, card.rowWant = least, want
    card.least, card.want = math.max(title, least + INSET * 2), math.max(title, want + INSET * 2)
end

-- Picks a card's stats: the ones ticked that mean something to you. Returns whether there are any.
local function GatherStats(card, category, ids)
    local list, least, want = card.list, 0, 0
    wipe(list)
    card.bar = nil
    for _, id in ipairs(ids) do
        local stat = stats.byID[id]
        if stat and stat.category == category and stats.Applies(stat) then
            if stat.bar then
                card.bar = stat.bar
            else
                list[#list + 1] = stat
                local room = Wide(stats.Label(stat), "Body") + 6 + ValueRoom(stat)
                least, want = math.max(least, room), math.max(want, room + ChangeRoom(stat))
            end
        end
    end
    Measure(card, least, want)
    card.full = 43 + #list * RowHeight()
    return #list > 0 or card.bar ~= nil
end

local function FillStatCard(card, width, most)
    local height, inner, y = RowHeight(), width - INSET * 2, 35
    if card.wide then FillNote(card) end
    if card.stack then card.stack:SetShown(card.bar ~= nil) end
    if card.bar then
        card.stack = card.stack or NewStack(card, card.bar)
        card.stack:SetPoint("TOPLEFT", INSET, -y)
        card.stack:SetWidth(inner)
        card.stack:Fill()
        card.stack:SetHeight(card.stack.needed)
        y = y + card.stack.needed + 4
    end
    -- A card with room to spare has more than one column of rows, read from top to bottom.
    local list = card.list
    local need = card.wide and card.rowLeast or card.rowWant
    local columns = math.max(1, math.min(most, #list, math.floor((inner + BETWEEN) / (need + BETWEEN))))
    local long, rowWidth = math.max(1, math.ceil(#list / columns)), math.floor((inner - BETWEEN * (columns - 1)) / columns)
    for index, stat in ipairs(list) do
        local row = card.rows[index] or NewRow(card)
        card.rows[index] = row
        local column = math.floor((index - 1) / long)
        row:SetPoint("TOPLEFT", INSET + column * (rowWidth + BETWEEN), -y - (index - 1 - column * long) * height)
        row:SetSize(rowWidth, height)
        FillRow(row, stat, rowWidth)
        row:Show()
    end
    for index = #list + 1, #card.rows do card.rows[index]:Hide() end
    return y + (#list > 0 and long * height or 0) + 8
end

-- Spell schools ----------------------------------------------------------------------------------
-- Damage, crit, hit and resists by school would be four cards with the same names on them. With two or more of them ticked
-- they share one table: a line for each school and a column for each number.
local SCHOOL_CARDS = { schoolPower = true, schoolCrit = true, schoolHit = true, schoolMiss = true }

local function NewCell(card)
    local cell = CreateFrame("Frame", nil, card)
    cell.value = theme.Label(cell, "Number", "cardText", "RIGHT")
    cell.change = theme.Label(cell, "NumberSmall", "good", "RIGHT")
    cell.change:SetPoint("RIGHT")
    cell.flash = theme.Texture(cell, "BACKGROUND", 2)
    cell.flash:SetPoint("TOPLEFT", 4, 0)
    cell.flash:SetPoint("BOTTOMRIGHT", 4, 0)
    theme.Paint(cell.flash, "good")
    cell.flash:SetAlpha(0)
    cell.hover = theme.Texture(cell, "BACKGROUND", 1)
    cell.hover:SetPoint("TOPLEFT", 4, 0)
    cell.hover:SetPoint("BOTTOMRIGHT", 4, 0)
    theme.Paint(cell.hover, "cardHover")
    cell.hover:Hide()
    ui.Hover(cell, function(t) if cell.stat then ns.StatTip(t, cell.stat) end end)
    cell:HookScript("OnEnter", function() cell.hover:Show() end)
    cell:HookScript("OnLeave", function() cell.hover:Hide() end)
    cell:HookScript("OnHide", function() cell.hover:Hide() end)
    return cell
end

-- card.list holds the columns, card.schools the lines and card.cells[school][column] the stat in each place.
local function GatherSchools(card, layout)
    local columns, schools, places = card.list, card.schools or {}, card.places or {}
    card.schools, card.places, card.cells, card.heads = schools, places, card.cells or {}, card.heads or {}
    wipe(columns)
    wipe(schools)
    wipe(places)
    local name, value, change = 0, 0, 0
    for _, category in ipairs(layout.order) do
        if SCHOOL_CARDS[category] then
            local any = false
            for _, id in ipairs(layout.cats[category] or {}) do
                local stat = stats.byID[id]
                if stat and stat.category == category and stats.Applies(stat) then
                    if not any then
                        any = true
                        columns[#columns + 1] = category
                        value = math.max(value, Wide(L.SCHOOL_COLUMNS[category], "Small"))
                    end
                    if not places[stat.school] then
                        places[stat.school] = {}
                        schools[#schools + 1] = stat.school
                        name = math.max(name, Wide(L.SCHOOLS[stat.school], "Body"))
                    end
                    places[stat.school][#columns] = stat
                    value, change = math.max(value, ValueRoom(stat)), math.max(change, ChangeRoom(stat))
                end
            end
        end
    end
    card.name = name
    Measure(card, name + #columns * (value + 12), name + #columns * (value + change + 12))
    card.full = 43 + math.floor(15 * theme.TextScale()) + #schools * RowHeight()
    return #schools > 0
end

local function FillSchools(card, width)
    local height, inner, columns = RowHeight(), width - INSET * 2, #card.list
    local head = math.floor(15 * theme.TextScale())
    local cellWidth = math.floor((inner - card.name) / columns)
    for index = 1, math.max(columns, #card.heads) do
        local label = card.heads[index] or theme.Label(card, "Small", "cardMuted", "RIGHT")
        card.heads[index] = label
        label:SetShown(index <= columns)
        if index <= columns then
            label:SetText(L.SCHOOL_COLUMNS[card.list[index]])
            label:SetPoint("TOPRIGHT", -INSET - (columns - index) * cellWidth, -34)
        end
    end
    for line = 1, math.max(#card.schools, #card.cells) do
        local cells, school = card.cells[line] or {}, card.schools[line]
        card.cells[line] = cells
        cells.label = cells.label or theme.Label(card, "Body", "cardMuted")
        cells.label:SetShown(school ~= nil)
        local y = 34 + head + (line - 1) * height
        if school then
            cells.label:SetText(L.SCHOOLS[school])
            cells.label:SetPoint("LEFT", card, "TOPLEFT", INSET, -y - height / 2)
        end
        for index = 1, math.max(columns, #cells) do
            local stat = school and index <= columns and card.places[school][index]
            local cell = cells[index] or NewCell(card)
            cells[index] = cell
            cell:SetShown(stat and true or false)
            if stat then
                cell:SetPoint("TOPRIGHT", -INSET - (columns - index) * cellWidth, -y)
                cell:SetSize(cellWidth, height)
                FillNumber(cell, stat, cellWidth - 8)
            end
        end
    end
    return 34 + head + #card.schools * height + 9
end

-- Goals ------------------------------------------------------------------------------------------
local function NewGoal(card)
    local goal = CreateFrame("Button", nil, card)
    ui.Glow(goal, "cardHeading", 0.08)
    goal:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        details.SetEditing(true)
    end)
    goal.label = theme.Label(goal, "Body", "cardMuted")
    goal.label:SetPoint("LEFT", 0, 0)
    goal.text = theme.Label(goal, "Number", "cardText", "RIGHT")
    goal.text:SetPoint("RIGHT", 0, 0)
    goal.tick = theme.Icon(goal, "IconCheck", 12, "good")
    goal.bar = ui.Bar(goal, 11)
    ui.Hover(goal, function(t)
        if not goal.goal then return end
        details.GoalTip(t, goal.goal)
        t:Rule()
        t:Text(L.GOAL_CLICK, "muted")
    end)
    return goal
end

local function GoalName(goal)
    if goal.stat then return goal.stat.skill and stats.Title(goal.stat) or stats.FullName(goal.stat) end
    local name = L.GOALS[goal.id][1]
    if goal.id == "weaponSkill" then
        local weapon = stats.WeaponName(goal.hand or "main")
        if goal.hand ~= "ranged" and ns.state.dual and not stats.SameWeapons() then
            return (goal.hand == "off" and L.OFF_HAND_WITH or L.MAIN_HAND_WITH):format(weapon)
        end
        return L.SKILL_WITH:format(weapon)
    elseif goal.school then
        return L.SCHOOL_STATS.schoolHit:format(L.SCHOOLS[stats.SCHOOL_NAMES[goal.school]])
    end
    return name
end

details.GoalName = GoalName

function details.GoalTip(t, goal)
    local missing = goal.need - goal.have
    t:Title(GoalName(goal), stats.Format(goal.kind, goal.have))
    t:Text(stats.Fill(goal.stat and stats.Explain(goal.stat) or goal.id == "weaponSkill" and stats.Words("SKILL_GOAL")
        or L.GOALS[goal.id][2]))
    t:Rule()
    local most = ns.state.leveling and goal.id == "weaponSkill"
    if goal.own then t:Row(L.YOUR_TARGET, stats.Format(goal.kind, goal.need)) end
    if goal.enough then
        t:Row(most and L.MOST_AT:format(ns.state.level) or L.ENOUGH:format(stats.Target()), stats.Format(goal.kind, goal.enough))
    end
    if missing > 0.004 then
        t:Row(L.STILL_TO_GO, stats.Format(goal.kind, missing), nil, "panelBad")
    else
        t:Row(goal.own and L.TARGET_REACHED or L.GOAL_REACHED, "", "panelGood")
    end
    if goal.optional and not goal.own and missing > 0.004 then t:Text(L.WHITE_HIT_NOTE, "muted") end
    local stat = stats.byID[goal.key]
    if stat and (stat.from or (ns.buffs.total[goal.key] and ns.db.buffChanges)) then
        t:Rule()
        ns.SourceRows(t, stat)
    end
end

local function FillGoals(card, width)
    FillNote(card)
    local follows, melee = false, false
    for _, goal in ipairs(card.goalList) do
        follows = follows or goal.follows
        melee = melee or goal.id == "abilityHit" or goal.id == "whiteHit" or goal.id == "weaponSkill"
    end
    if not follows then card.note:SetText("") end -- a number of your own is the same against everyone
    local inner = width - INSET * 2
    card.goals = card.goals or {}
    card.foot = card.foot or theme.Label(card, "Small", "cardMuted")
    local list, y = card.goalList, 36
    local height = math.floor(24 * theme.TextScale())
    local labelWidth, textWidth = 60, 60
    for index, goal in ipairs(list) do
        local row = card.goals[index] or NewGoal(card)
        card.goals[index] = row
        row.goal = goal
        row.label:SetText(GoalName(goal))
        row.text:SetText(L.OF:format(stats.Format(goal.kind, goal.have), stats.Format(goal.kind, goal.need)))
        labelWidth = math.max(labelWidth, theme.TextWidth(row.label))
        textWidth = math.max(textWidth, row.text:GetUnboundedStringWidth())
    end
    -- In a wide window the goals sit two by two, so the bars don't grow longer than they're useful.
    local columns = #list > 1 and inner >= (labelWidth + textWidth + 170) * 2 + BETWEEN and 2 or 1
    local long, goalWidth = math.ceil(#list / columns), math.floor((inner - BETWEEN * (columns - 1)) / columns)
    labelWidth = math.min(labelWidth, goalWidth * 0.4)
    for index, goal in ipairs(list) do
        local row = card.goals[index]
        local done = goal.have >= goal.need - 0.004
        local column = math.floor((index - 1) / long)
        row:SetPoint("TOPLEFT", INSET + column * (goalWidth + BETWEEN), -y - (index - 1 - column * long) * height)
        row:SetSize(goalWidth, height)
        row.label:SetWidth(labelWidth + 1)
        theme.Shrink(row.label, labelWidth + 1)
        row.tick:SetPoint("RIGHT", -textWidth - 6, 0)
        row.tick:SetShown(done)
        row.bar:SetPoint("LEFT", labelWidth + 12, 0)
        row.bar:SetPoint("RIGHT", -textWidth - 24, 0)
        local from = goal.from or 0
        row.bar:SetPart((goal.have - from) / math.max(0.01, goal.need - from), done and "good" or "ink")
        theme.Ink(row.text, done and "good" or "cardText")
        row:Show()
    end
    y = y + long * height
    for index = #list + 1, #card.goals do card.goals[index]:Hide() end
    -- Two kinds of weapon: say which skill counts for what.
    local mixed = melee and ns.state.dual and not stats.SameWeapons()
    card.foot:SetShown(mixed)
    if mixed and #list > 0 then
        card.foot:SetText(L.ABILITY_SKILL:format(stats.WeaponName("main"), ns.reading.mainSkill))
        card.foot:SetPoint("TOPLEFT", INSET, -y - 3)
        card.foot:SetWidth(inner)
        card.foot:SetWordWrap(true)
        y = y + math.ceil(card.foot:GetStringHeight()) + 5
    end
    return y + 7
end

-- Laying out the cards ---------------------------------------------------------------------------
-- How the cards are laid out: the goals, your swings and other wide cards take the whole width. The cards between two wide
-- ones form a band: they stand side by side, in as many columns as fit with every name at full size. They're dealt out in your
-- own order, each to the shortest column so far, and the last card of each column reaches down to the same line.
local MOST_COLUMNS = 4
local shown = {} -- every card on show, in order
local bands, bandCount = {}, 0 -- each: its cards in order, columns, and per column least, want, width, tall, last, bottom

local function Total(list, count)
    local total = 0
    for index = 1, count do total = total + list[index] end
    return total
end

-- Deals a band's cards out to so many columns, and returns how much room those need at least. Folded cards count at their
-- full height, so folding one never sends the others to another column.
local function Deal(band, columns)
    local tall, least, want = band.tall, band.least, band.want
    band.columns = columns
    for index = 1, columns do tall[index], least[index], want[index] = 0, 0, 0 end
    for _, card in ipairs(band) do
        local column = 1
        for index = 2, columns do if tall[index] < tall[column] - 0.5 then column = index end end
        card.column = column
        tall[column] = tall[column] + card.full + GAP
        least[column], want[column] = math.max(least[column], card.least), math.max(want[column], card.want)
    end
    return Total(least, columns)
end

-- Collects the cards that stand side by side into bands. fit(band) picks the number of columns for one.
local function MakeBands(fit)
    bandCount = 0
    local open
    for _, card in ipairs(shown) do
        if card.wide then
            open = nil
        else
            if not open then
                bandCount = bandCount + 1
                open = bands[bandCount] or { least = {}, want = {}, width = {}, tall = {}, last = {}, bottom = {} }
                bands[bandCount] = open
                for index = #open, 1, -1 do open[index] = nil end
            end
            open[#open + 1], card.band = card, open
        end
    end
    for index = 1, bandCount do fit(bands[index]) end
    -- As many columns in one band as in the next, so the whole side reads as one grid.
    local common = MOST_COLUMNS
    for index = 1, bandCount do if #bands[index] > 2 then common = math.min(common, math.max(2, bands[index].columns)) end end
    for index = 1, bandCount do
        local band = bands[index]
        if band.columns > common then
            if band.room then band.room = band.room + GAP * (band.columns - common) end
            Deal(band, common)
        end
    end
    -- Bands with as many columns share their edges, so the cards line up from top to bottom too.
    for index = 1, bandCount do
        local band = bands[index]
        for other = 1, index - 1 do
            local above = bands[other]
            if above.columns == band.columns then
                local together = 0
                for column = 1, band.columns do together = together + math.max(above.least[column], band.least[column]) end
                if not band.room or together + band.columns <= band.room then
                    for column = 1, band.columns do
                        local least, want = math.max(above.least[column], band.least[column]), math.max(above.want[column], band.want[column])
                        for change = 1, index do
                            local same = bands[change]
                            if same.columns == band.columns then same.least[column], same.want[column] = least, want end
                        end
                    end
                end
                break
            end
        end
    end
end

-- Equal columns when they all have what they want. Otherwise the ones with longer text get more of the room.
local function ShareOut(band)
    local columns, least, want, width, free = band.columns, band.least, band.want, band.width, band.room
    local allLeast, allWant = Total(least, columns), Total(want, columns)
    if allWant >= free then
        local part = allWant > allLeast and math.max(0, (free - allLeast) / (allWant - allLeast)) or 0
        local squeeze = math.min(1, free / allLeast)
        for index = 1, columns do width[index] = (least[index] + (want[index] - least[index]) * part) * squeeze end
    else
        local open, left, again = columns, free, true
        for index = 1, columns do width[index] = nil end
        while again do
            again = false
            for index = 1, columns do
                if not width[index] and want[index] > left / open then
                    width[index], open, left, again = want[index], open - 1, left - want[index], true
                end
            end
        end
        for index = 1, columns do width[index] = width[index] or left / open end
    end
    -- Whole numbers, so every edge is sharp. The last column takes what's left over.
    for index = 1, columns - 1 do width[index] = math.floor(width[index] + 0.5) end
    width[columns] = free - Total(width, columns - 1)
end

-- Places a band's cards below y and returns where the next card goes.
local function PlaceBand(band, y, glide)
    local columns, bottom, last = band.columns, band.bottom, band.last
    ShareOut(band)
    for index = 1, columns do bottom[index], last[index] = y, nil end
    local rows = (columns == 1 or columns == #band and columns < 3) and 2 or 1
    for _, card in ipairs(band) do
        local column = card.column
        card.atY, card.atHeight = bottom[column], card.Fill(card, band.width[column], rows)
        if group:Folded(card.id) then card.atHeight = ui.BOX_FOLDED end
        bottom[column], last[column] = card.atY + card.atHeight + GAP, card
    end
    local lowest = math.max(unpack(bottom, 1, columns))
    for index = 1, columns do
        local card = last[index]
        if not group:Folded(card.id) then card.atHeight = card.atHeight + lowest - bottom[index] end
    end
    for _, card in ipairs(band) do
        local x = Total(band.width, card.column - 1) + (card.column - 1) * GAP
        group:Place(card, x, card.atY, band.width[card.column], card.atHeight, glide)
    end
    return lowest
end

local function Card(id, fill, wide)
    local card = cards[id] or NewCard(id)
    cards[id] = card
    card.Fill, card.wide = fill, wide
    return card
end

-- Fills the list of cards to show, each measured.
local function GatherCards()
    wipe(shown)
    local layout, schoolCards = presets.Layout(), 0
    local function AddGoals()
        if not ns.db.goals then return end
        local card = Card("goals", FillGoals, true)
        card.goalList = presets.ReadGoals()
        if #card.goalList > 0 then shown[#shown + 1] = card end
    end
    if not presets.GoalsMoved() then AddGoals() end
    for _, category in ipairs(layout.order) do
        if SCHOOL_CARDS[category] and layout.cats[category] and #layout.cats[category] > 0 then schoolCards = schoolCards + 1 end
    end
    for _, category in ipairs(layout.order) do
        local ids, known = layout.cats[category], stats.categoryByID[category]
        if category == "goals" then
            AddGoals()
        elseif SCHOOL_CARDS[category] and schoolCards > 1 then
            if schoolCards < 9 then -- the table stands where the first of its cards would
                schoolCards = 9
                local card = Card("schools", FillSchools)
                if GatherSchools(card, layout) then shown[#shown + 1] = card end
                card.wide = #card.list > 2
            end
        elseif ids and known then
            local card = Card(category, FillStatCard, known.wide)
            if GatherStats(card, category, ids) then shown[#shown + 1] = card end
        end
    end
end

-- The narrowest this side may be: three columns, or as many as there are cards for, with every name at full size.
local narrowest = 0
local function Narrowest()
    MakeBands(function(band)
        band.room = nil
        Deal(band, math.min(3, #band))
    end)
    local least = 0
    for index = 1, bandCount do
        local band = bands[index]
        least = math.max(least, Total(band.least, band.columns) + (GAP + 2) * band.columns - GAP) -- 2: widths are rounded
    end
    return math.ceil(least) + PAD * 2
end

-- For the window, which asks when its size is worked out.
function details.LeastWidth(again)
    if again and scroll and ns.reading.health then
        GatherCards()
        narrowest = Narrowest()
    end
    return narrowest
end

local function LayOutCards(glide)
    local width = scroll:GetWidth()
    if width < 50 then return end
    local room = math.floor(width - ui.BarRoom(PAD))
    local font = theme.FontStamp()
    if font ~= stamp then
        stamp = font
        wipe(widths)
    end
    for _, card in pairs(cards) do card.used = false end
    GatherCards()
    -- More stats or longer numbers than when the window got its size: it grows, but never shrinks while you look at it.
    if Narrowest() > narrowest then
        ns.Soon("statsWidth", 0.05, function() ns.window:ApplySize() end)
    end
    MakeBands(function(band)
        for columns = math.min(MOST_COLUMNS, #band), 1, -1 do
            band.room = room - GAP * (columns - 1)
            if Deal(band, columns) + columns <= band.room then break end -- a pixel each: widths are rounded
        end
    end)
    local y, placed = 0, nil
    for _, card in ipairs(shown) do
        card.used = true
        local folded = group:Mark(card)
        if card.wide then
            local height = card.Fill(card, room, 3)
            if folded then height = ui.BOX_FOLDED end
            group:Place(card, 0, y, room, height, glide)
            y = y + height + GAP
        elseif card.band ~= placed then
            placed = card.band
            y = PlaceBand(placed, y, glide)
        end
    end
    for _, card in pairs(cards) do if not card.used then card:Hide() end end
    scroll.content:SetWidth(width)
    scroll:SetContentHeight(math.max(0, y - GAP + 2))
    details.empty:SetShown(y == 0)
end

-- One table can stand for several cards, so moving it moves them all.
local function Members(id)
    if id ~= "schools" then return { id } end
    local list = {}
    for _, category in ipairs(presets.Layout().order) do if SCHOOL_CARDS[category] then list[#list + 1] = category end end
    return list
end

local function MoveCard(id, target, after) presets.MoveCards(Members(id), Members(target), after) end

-- The row at the top -----------------------------------------------------------------------------
local function UpdateCompare()
    local since = stats.Comparing()
    frame.compare:SetText(since and L.COMPARE_STOP or L.COMPARE)
    frame.compare:SetActive(since ~= nil)
    frame.compare:FitText(74)
    frame.banner:SetShown(since ~= nil)
    if since then frame.banner.label:SetText(L.COMPARING:format(date("%H:%M", since))) end
end

local function PlaceTools()
    frame.edit:SetPoint("TOPRIGHT", -PAD, -12)
    frame.compare:SetPoint("RIGHT", frame.edit, "LEFT", -8, 0)
    frame.versus:SetPoint("TOPLEFT", PAD, -12)
    frame.versus:FitTo(frame:GetWidth() - PAD * 2 - frame.edit:GetWidth() - frame.compare:GetWidth() - 18)
    local top = 12 + TOOLS + 8
    if frame.banner:IsShown() then top = top + 24 end
    scroll:SetPoint("TOPLEFT", PAD, -top)
    ui.PlaceScroll(scroll, 10)
end

-- How wide this side has to be to show three columns, or as many as there are cards for, with room for what buffs add.
function details.BestWidth()
    GatherCards()
    MakeBands(function(band)
        band.room = nil
        Deal(band, math.min(3, #band))
    end)
    local best = 0
    for index = 1, bandCount do
        local band = bands[index]
        local least, want = Total(band.least, band.columns), Total(band.want, band.columns)
        best = math.max(best, least + (want - least) * 0.75 + GAP * (band.columns - 1))
    end
    return math.ceil(best) + PAD * 2
end

-- How much taller the window would have to be to show every card without scrolling. Less than 0 when there's room to spare.
function details.MissingHeight() return scroll.height - scroll:GetHeight() end

function details.Build(parent)
    frame = CreateFrame("Frame", nil, parent)
    details.frame = frame
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("BOTTOMLEFT")

    -- One switch for everything: the goals, your swings, attacks on you and every other number the enemy's level changes.
    frame.versus = ui.Switch(frame, {
        { "same", function() return L.VS_LEVEL:format(ns.state.level or 0) end, function() return L.VS_SHORT:format(ns.state.level or 0) end },
        { "boss", function() return L.VS_LEVEL:format(ns.state.boss or 0) end, function() return L.VS_SHORT:format(ns.state.boss or 0) end,
            SKULL },
    }, stats.Versus, stats.SetVersus)
    for index, part in ipairs(frame.versus.parts) do
        ui.Explain(part, function() return stats.Words("VS_TITLE")[index]:format(index == 1 and ns.state.level or ns.state.boss or 0) end,
            function() return stats.Fill(stats.Words("VS_TIP")[index]) end, "above")
    end

    frame.edit = ui.Button(frame, L.EDIT, 84, function() details.SetEditing(true) end)
    frame.edit:FitText(74)
    frame.compare = ui.Button(frame, L.COMPARE, 80, function()
        if stats.Comparing() then stats.StopCompare() else stats.StartCompare() end
    end)
    ui.Explain(frame.compare, L.COMPARE, L.COMPARE_TIP, "above")

    frame.banner = CreateFrame("Frame", nil, frame)
    frame.banner:SetPoint("TOPLEFT", PAD, -12 - TOOLS - 4)
    frame.banner:SetPoint("RIGHT", -PAD, 0)
    frame.banner:SetHeight(22)
    theme.Block(frame.banner, "active")
    frame.banner.label = theme.Label(frame.banner, "Small", "buttonText")
    frame.banner.label:SetPoint("LEFT", 8, 0)
    frame.banner.label:SetPoint("RIGHT", -8, 0)
    frame.banner:Hide()

    scroll = ui.Scroll(frame)
    details.scroll = scroll
    -- The order is the one in Edit stats, one for each talent tree.
    group = ui.BoxGroup("stats", { scroll = scroll, LayOut = function(glide) details.Update(glide) end,
        Folds = function() return ns.db.folded end, Boxes = function() return shown end,
        Move = MoveCard, ResetOrder = presets.ResetOrder })
    details.empty = theme.Label(frame, "Body", "muted", "CENTER")
    details.empty:SetPoint("CENTER")
    details.empty:SetText(L.NOTHING_SHOWN)
    details.empty:Hide()
    PlaceTools()
end

function details.Resize(width)
    if not frame then return end
    frame:SetWidth(width)
    if frame:IsVisible() then details.Update() end
end

function details.Update(glide)
    if not frame or not ns.reading.health then return end
    UpdateCompare()
    PlaceTools()
    LayOutCards(glide)
end

-- Swaps the cards for the editor and back.
function details.SetEditing(editing)
    ns.editor.Show(editing)
    ui.Fade(frame, not editing, 0.16)
    if not editing then details.Update() end
end

-- The first page: your character and, unfolded, the stats ----------------------------------------
local page = { id = "character", blizzard = "PaperDollFrame", label = L.TAB_CHARACTER,
    followStats = true, folds = true }

function page.Build(parent)
    ns.stage.Build(parent)
    -- The stats are laid out at their full width and uncovered as the window glides open, so nothing reflows on the way.
    local cover = CreateFrame("Frame", nil, parent)
    page.cover = cover
    cover:SetClipsChildren(true)
    cover:SetPoint("TOP")
    cover:SetPoint("BOTTOM")
    cover:SetPoint("LEFT", ns.stage.frame, "RIGHT")
    cover:SetPoint("RIGHT", ns.window, "RIGHT")
    local line = theme.Line(cover, "divider", false)
    line:SetPoint("TOPLEFT")
    line:SetPoint("BOTTOMLEFT")
    details.Build(cover)
    ns.editor.Build(cover)
end

function page.Resize(_, height)
    local stage = ns.formulas.Clamp(ns.db.stageWidth, ns.LIMITS.stage[1], ns.LIMITS.stage[2])
    local width = ns.window:StatsWidth()
    ns.stage.Resize(stage, height)
    details.Resize(width)
    ns.editor.Resize(width)
    page.cover:SetShown(ns.db.view ~= "simple")
end

function page.Fold(folded)
    if folded then
        ui.Fade(page.cover, false, 0.26)
    else
        ui.Fade(page.cover, true, 0.3)
        details.Update()
    end
end

function page.Update()
    ns.stage.Update()
    if ns.db.view ~= "simple" then
        if ns.editor.IsShown() then ns.editor.Update() else details.Update() end
    end
end

ns.AddPage(page)
