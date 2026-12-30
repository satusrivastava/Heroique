local _, ns = ...

-- Choosing which goals and stats to show: tick them, drag them into your own order, type your own targets, and star the six
-- stats that sit under your character. Every talent tree keeps its own lists.
local theme, ui, L, stats, presets = ns.theme, ns.ui, ns.L, ns.stats, ns.presets

local editor = {}
ns.editor = editor

local ROW, PAD = 23, 16
local frame, scroll
local rows, used = {}, 0
local dragged

local function IndexOf(list, value)
    for index, item in ipairs(list) do if item == value then return index end end
end

-- Puts something just ticked where it belongs: after whatever comes before it in the standard order. The rest of the list
-- keeps the order the player gave it.
local function AddInPlace(list, value, standard, fallback)
    local place
    for _, item in ipairs(standard) do
        if item == value then break end
        place = IndexOf(list, item) or place
    end
    table.insert(list, (place or fallback or 0) + 1, value)
end

-- Cards that stand side by side go before the ones as wide as the window, unless the player has dragged them elsewhere.
local function AddCard(order, category)
    local wide, standard = stats.categoryByID[category].wide, {}
    for _, other in ipairs(stats.categories) do
        if (other.wide or false) == (wide or false) then standard[#standard + 1] = other.id end
    end
    AddInPlace(order, category, standard, wide and #order or 0)
end

local function Changed() ns.Fire("LayoutChanged") end

local function ToggleStat(category, id)
    local layout = presets.Editable()
    local list = layout.cats[category]
    if not list then
        layout.cats[category] = { id }
        if not IndexOf(layout.order, category) then AddCard(layout.order, category) end
    else
        local index = IndexOf(list, id)
        if index then table.remove(list, index) else AddInPlace(list, id, stats.categoryByID[category].stats) end
        if not IndexOf(layout.order, category) then AddCard(layout.order, category) end
    end
    Changed()
end

local function ToggleCard(category)
    local layout = presets.Editable()
    local index = IndexOf(layout.order, category)
    if index then
        table.remove(layout.order, index)
    else
        AddCard(layout.order, category)
        if not layout.cats[category] or #layout.cats[category] == 0 then
            layout.cats[category] = {}
            for place, id in ipairs(stats.categoryByID[category].stats) do layout.cats[category][place] = id end
        end
    end
    Changed()
end

-- Six stars at most: a seventh takes the place of the last one.
local function ToggleKey(id)
    local keys = presets.Editable().keys
    local index = IndexOf(keys, id)
    if index then
        if #keys > 1 then table.remove(keys, index) end
    elseif #keys >= 6 then
        keys[6] = id
    else
        keys[#keys + 1] = id
    end
    Changed()
end

-- Goals ------------------------------------------------------------------------------------------
local function RowOfGoal(place)
    for index = 1, used do if rows[index].kind == "goal" and rows[index].place == place then return rows[index] end end
end

local function OpenGoalMenu(owner)
    local taken = {}
    for _, entry in ipairs((presets.GoalList())) do if type(entry) == "table" and entry.stat then taken[entry.stat] = true end end
    ui.OpenMenu(owner, ns.stage.StatItems(function(id)
        local row = RowOfGoal(presets.AddStatGoal(stats.byID[id]))
        if not row then return end
        -- Ready to type the number, except in a fight, where the keys are needed for something else.
        local view = scroll:GetHeight()
        if row.y + ROW > scroll:GetVerticalScroll() + view then scroll:ScrollTo(row.y + ROW * 2 - view) end
        if not InCombatLockdown() then row.target:SetFocus() end
    end, nil, function(stat) return presets.CanBeGoal(stat) and not taken[stat.id] end), 250, false, { search = L.SEARCH_STATS })
end

local HIGHEST = 100000
-- The box with a goal's target. Typing a number makes it the player's own; clearing the box brings the usual one back.
local function NewTarget(row)
    local box = CreateFrame("EditBox", nil, row)
    box:SetSize(58, 19)
    box:SetPoint("RIGHT", -28, 0)
    box:SetAutoFocus(false)
    box:SetFontObject(theme.fonts.NumberSmall)
    box:SetJustifyH("CENTER")
    box:SetMaxLetters(8)
    theme.Block(box, "field")
    box.edge = theme.Border(box, "border")
    box:SetScript("OnEditFocusGained", function(self)
        self.goal, self.place, self.dropped = row.goal, row.place, false
        self:SetText(stats.Decimal(self.goal.need, 2))
        self:HighlightText()
        self.edge:Paint("accent")
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        self.edge:Paint("border")
        -- "1,500" is a big number and "7,5" a small one.
        local goal, text = self.goal, self:GetText():gsub(",(%d%d%d)", "%1"):gsub(",", "."):gsub("[^%d%.]", "")
        self.goal = nil
        local number = tonumber(text)
        if goal and not self.dropped then
            if number and number > 0 then
                number = math.min(number, HIGHEST)
                -- Pressing Enter on the number that was there already doesn't make it your own.
                if math.abs(number - goal.need) > 0.006 then return presets.SetGoalNumber(self.place, number, goal.kind) end
            elseif goal.own and not goal.stat and text == "" then
                return presets.SetGoalNumber(self.place, nil)
            end
        end
        editor.Update()
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        self.dropped = true
        self:ClearFocus()
    end)
    ui.Explain(box, L.TARGET, function() return row.goal and row.goal.stat and L.TARGET_STAT_TIP or L.TARGET_TIP end)
    return box
end

-- Dragging ---------------------------------------------------------------------------------------
-- The row follows the mouse; the others make room. Stats stay on their card, and dragging a card's title moves the card.
local function DropTarget(row)
    local _, y = GetCursorPosition()
    y = scroll.content:GetTop() - y / scroll.content:GetEffectiveScale()
    local best
    for index = 1, used do
        local other = rows[index]
        if other.movable and other.kind == row.kind and (row.kind == "card" or other.category == row.category) then
            if y >= other.y - 2 then best = other end
            best = best or other
        end
    end
    return best
end

local function StartDrag(row)
    if not row.movable then return end
    dragged = row
    ui.HideTip()
    row:SetFrameLevel(scroll.content:GetFrameLevel() + 30)
    row.lift:Show()
    row:SetScript("OnUpdate", function(self)
        local _, y = GetCursorPosition()
        y = scroll.content:GetTop() - y / scroll.content:GetEffectiveScale() - ROW / 2
        self:SetPoint("TOPLEFT", 0, -y)
        -- Near the top or bottom edge the list moves along.
        local view, place = scroll:GetHeight(), y - scroll:GetVerticalScroll()
        if place < 10 then scroll:ScrollTo(scroll:GetVerticalScroll() - 5, true)
        elseif place > view - 34 then scroll:ScrollTo(scroll:GetVerticalScroll() + 5, true) end
        local target = DropTarget(self)
        frame.marker:SetShown(target ~= nil and target ~= self)
        if target and target ~= self then
            local below = target.y > self.y
            frame.marker:SetPoint("TOPLEFT", 4, -(target.y + (below and target.block or 0)))
        end
    end)
end

local function StopDrag(row)
    if dragged ~= row then return end
    dragged = nil
    row:SetScript("OnUpdate", nil)
    row.lift:Hide()
    row:SetFrameLevel(scroll.content:GetFrameLevel() + 2)
    frame.marker:Hide()
    local target = DropTarget(row)
    if target and target ~= row then
        if row.kind == "goal" then
            presets.MoveGoal(row.place, target.place)
            return editor.Update()
        end
        local layout = presets.Editable()
        local list = row.kind == "card" and layout.order or layout.cats[row.category]
        local value, before = row.kind == "card" and row.category or row.id, target.kind == "card" and target.category or target.id
        local from, to = IndexOf(list, value), IndexOf(list, before)
        if from and to then
            table.remove(list, from)
            table.insert(list, to, value)
        end
        Changed()
    end
    editor.Update()
end

-- Rows -------------------------------------------------------------------------------------------
local function NewRow()
    local row = CreateFrame("Button", nil, scroll.content)
    row:SetHeight(ROW)
    row:RegisterForDrag("LeftButton")
    row.lift = theme.Block(row, "active", "BACKGROUND", 1)
    row.lift:Hide()
    ui.Glow(row, "accent", 0.08)
    row.box = CreateFrame("Frame", nil, row)
    row.box:SetSize(14, 14)
    theme.Block(row.box, "field")
    row.edge = theme.Border(row.box, "border")
    row.tick = theme.Icon(row.box, "IconCheck", 12, "accent", "OVERLAY")
    row.tick:SetPoint("CENTER")
    row.label = theme.Label(row, "Body")
    row.label:SetPoint("LEFT", row.box, "RIGHT", 8, 0)
    row.value = theme.Label(row, "NumberSmall", "muted", "RIGHT")
    row.grip = CreateFrame("Frame", nil, row)
    row.grip:SetSize(12, 12)
    row.grip:SetPoint("RIGHT", -6, 0)
    for line = 0, 2 do
        local bar = theme.Texture(row.grip, "ARTWORK")
        bar:SetSize(11, 1.5)
        bar:SetPoint("TOP", 0, -2 - line * 4)
        theme.Paint(bar, "muted", 0.7)
    end
    row.star = CreateFrame("Button", nil, row)
    row.star:SetSize(20, 20)
    row.star:SetPoint("RIGHT", -24, 0)
    row.star.icon = theme.Icon(row.star, "IconStarEmpty", 13, "muted")
    row.star.icon:SetPoint("CENTER")
    row.star:SetScript("OnClick", function() ToggleKey(row.id) end)
    ui.Explain(row.star, L.STAR, L.STAR_TIP)
    row.target = NewTarget(row)
    row.reset = CreateFrame("Button", nil, row)
    row.reset.label = theme.Label(row.reset, "Small", "muted", "RIGHT")
    row.reset.label:SetPoint("RIGHT", -6, 0)
    row.reset.label:SetText(L.RESET)
    row.reset:SetSize(60, ROW)
    row.reset:SetPoint("RIGHT")
    row.reset:SetScript("OnEnter", function(self) theme.Ink(self.label, "text") end)
    row.reset:SetScript("OnLeave", function(self) theme.Ink(self.label, "muted") end)
    row.reset:SetScript("OnClick", function() presets.ResetGoals() end)
    ui.Explain(row.reset, L.RESET, L.RESET_GOALS_TIP, "above")
    row:SetScript("OnClick", function(self)
        if self.kind == "goals" then
            ns.db.goals = not ns.db.goals
            Changed()
        elseif self.kind == "add" then
            OpenGoalMenu(self)
        elseif self.kind == "goal" then
            if self.place then presets.RemoveGoal(self.place) else presets.AddGoal(self.id) end
        elseif self.kind == "card" then ToggleCard(self.category) else ToggleStat(self.category, self.id) end
    end)
    row:SetScript("OnDragStart", StartDrag)
    row:SetScript("OnDragStop", StopDrag)
    row:SetScript("OnHide", function(self) if dragged == self then StopDrag(self) end end)
    ui.Hover(row, function(t)
        if dragged then return end
        if row.kind == "goals" then
            t:Title(L.CATEGORIES.goals)
            t:Text(stats.Words("GOALS_TIP"))
            t:Text(ns.db.goals and L.HIDE_GOALS or L.SHOW_GOALS, "muted")
        elseif row.kind == "add" then
            t:Title(L.ADD_GOAL)
            t:Text(L.ADD_GOAL_TIP)
        elseif row.kind == "goal" then
            if row.goal then ns.details.GoalTip(t, row.goal) else t:Title(row.label:GetText()) end
            t:Rule()
            t:Text(row.place and L.DRAG_GOAL or L.SHOW_GOAL, "muted")
        elseif row.kind == "card" then
            t:Title(L.CATEGORIES[row.category])
            if L.CATEGORY_TIPS[row.category] then t:Text(L.CATEGORY_TIPS[row.category]) end
            t:Text(row.movable and L.DRAG_CARD or L.SHOW_CARD, "muted")
        else
            local stat = stats.byID[row.id]
            if stat.bar then
                t:Title(L.STATS[row.id][1])
                t:Text(stats.Fill(L.STATS[row.id][2]))
            else
                ns.StatTip(t, stat)
            end
            t:Rule()
            t:Text(row.movable and L.DRAG_STAT or L.SHOW_STAT, "muted")
        end
    end)
    return row
end

local function AddRow(kind, category, id, y, shown, movable)
    used = used + 1
    local row = rows[used] or NewRow()
    rows[used] = row
    row.kind, row.category, row.id, row.y, row.movable, row.block = kind, category, id, y, movable, ROW
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", scroll.content, "RIGHT", -ui.BarRoom(PAD), 0)
    row:SetFrameLevel(scroll.content:GetFrameLevel() + 2)
    local card = kind == "card" or kind == "goals"
    row.place, row.goal = nil, nil
    theme.Shrink(row.label, math.huge)
    row.box:SetShown(kind ~= "add")
    row.target:Hide()
    row.reset:Hide()
    row.value:SetPoint("RIGHT", row.star, "LEFT", -6, 0)
    row.box:SetPoint("LEFT", card and 4 or 20, 0)
    row.tick:SetShown(shown)
    theme.SetFont(row.label, card and "Title" or "Body")
    theme.Ink(row.label, card and "accent" or shown and "text" or "muted")
    row.grip:SetShown(movable)
    row.star:SetShown(kind == "stat")
    if category == "goals" and not card then
        row.label:SetText(id)
        row.value:SetText("")
    elseif card then
        row.label:SetText(L.CATEGORIES[category])
        row.value:SetText("")
    else
        local stat = stats.byID[id]
        local applies = stats.Applies(stat)
        row.label:SetText(stat.bar and L.STATS[id][1] or stat.label and applies and stats.Label(stat) or stats.FullName(stat))
        row.value:SetText(stat.bar and "" or applies and stats.Value(stat) or L.NOT_FOR_YOU)
        row.star:SetShown(not stat.bar and not stat.pair)
        local starred = IndexOf(presets.Layout().keys, id) ~= nil
        row.star.icon:SetTexture(theme.MEDIA .. (starred and "IconStar" or "IconStarEmpty"))
        theme.Tint(row.star.icon, starred and "accent" or "muted")
    end
    row:Show()
    return row
end

-- In a narrow window with large text a long name gets a little smaller rather than running into its number.
local function FitName(row, right)
    theme.Shrink(row.label, scroll:GetWidth() - ui.BarRoom(PAD) - 42 - right - row.value:GetStringWidth() - 8)
end

-- A goal on the list (entry), or one that could be (id).
local function AddGoalRow(entry, place, id, y)
    local shown = presets.ReadGoal(entry or { id = id })
    local goal, known = shown[1], entry and stats.byID[entry.stat]
    local name = #shown < 2 and goal and ns.details.GoalName(goal) or known and stats.FullName(known)
        or (L.GOALS[entry and entry.id or id] or {})[1] or ""
    local row = AddRow("goal", "goals", name, y, entry ~= nil, entry ~= nil)
    row.id, row.place, row.goal = entry and entry.id or id, place, goal
    row.value:SetText(goal and stats.Format(goal.kind, goal.have) or L.NOT_FOR_YOU)
    if entry and goal then
        row.target:Show()
        row.target:SetText(stats.Format(goal.kind, goal.need))
        row.target:SetCursorPosition(0)
        local color = theme.colors[goal.own and "accent" or "muted"]
        row.target:SetTextColor(color[1], color[2], color[3])
    end
    row.value:SetPoint("RIGHT", row.target, "LEFT", -8, 0)
    FitName(row, 94)
end

function editor.Update()
    if not frame or not frame:IsShown() or dragged then return end
    -- Not while a target is being typed: the rows would change under it. The box asks for this again when it's done.
    for index = 1, used do if rows[index].target:HasFocus() then return end end
    used = 0
    local layout, own = presets.Layout()
    local index = presets.Current()
    frame.title:SetText(L.EDITING:format(L.SPEC:format(presets.Label(index), (UnitClass("player")))))
    local room = frame:GetWidth() - PAD * 2 - frame.done:GetWidth() - frame.reset:GetWidth() - 16
    theme.Shrink(frame.title, room)
    theme.Shrink(frame.help, room)
    frame.reset:SetAlpha(own and 1 or 0.4)
    frame.reset:EnableMouse(own)
    local list, ownGoals = presets.GoalList()
    local y = ROW + 2
    AddRow("goals", "goals", nil, 0, ns.db.goals, false).reset:SetShown(ownGoals and ns.db.goals)
    if ns.db.goals then
        for place, entry in ipairs(list) do
            AddGoalRow(type(entry) == "table" and entry or {}, place, nil, y)
            y = y + ROW
        end
        for _, id in ipairs(presets.MoreGoals()) do
            AddGoalRow(nil, nil, id, y)
            y = y + ROW
        end
        theme.Ink(AddRow("add", "goals", L.ADD_GOAL, y, false, false).label, "accent")
        y = y + ROW + 8
    end
    local function ListCard(category, shown)
        local top = AddRow("card", category, nil, y, shown, shown)
        local from = y
        y = y + ROW + 2
        if shown then
            local list = layout.cats[category] or {}
            for _, id in ipairs(list) do
                local stat = stats.byID[id]
                if stat and stat.category == category then
                    FitName(AddRow("stat", category, id, y, true, true), 50)
                    y = y + ROW
                end
            end
            for _, id in ipairs(stats.categoryByID[category].stats) do
                if not IndexOf(list, id) then
                    FitName(AddRow("stat", category, id, y, false, false), 50)
                    y = y + ROW
                end
            end
            y = y + 8
        end
        top.block = y - from - (shown and 8 or 0)
    end
    for _, category in ipairs(layout.order) do if stats.categoryByID[category] then ListCard(category, true) end end
    for _, category in ipairs(stats.categories) do
        if not IndexOf(layout.order, category.id) then ListCard(category.id, false) end
    end
    for rest = used + 1, #rows do rows[rest]:Hide() end
    scroll.content:SetWidth(scroll:GetWidth())
    scroll:SetContentHeight(y + 4)
end

StaticPopupDialogs.HEROIQUE_RESET_STATS = {
    text = L.RESET_STATS_ASK, button1 = YES, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3, OnAccept = function() presets.Reset() end,
}

function editor.Build(parent)
    frame = CreateFrame("Frame", nil, parent)
    editor.frame = frame
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("BOTTOMLEFT")
    frame:Hide()
    frame.done = ui.Button(frame, L.DONE, 74, function() ns.details.SetEditing(false) end)
    frame.done:SetPoint("TOPRIGHT", -PAD, -12)
    frame.reset = ui.Button(frame, L.RESET, 74, function() StaticPopup_Show("HEROIQUE_RESET_STATS") end, true)
    frame.reset:SetPoint("RIGHT", frame.done, "LEFT", -8, 0)
    ui.Explain(frame.reset, L.RESET, L.RESET_STATS_TIP, "above")
    frame.title = theme.Label(frame, "Title", "accent")
    frame.title:SetPoint("TOPLEFT", PAD, -12)
    frame.title:SetPoint("RIGHT", frame.reset, "LEFT", -8, 0)
    frame.help = theme.Label(frame, "Small", "muted")
    frame.help:SetPoint("TOPLEFT", PAD, -30)
    frame.help:SetPoint("RIGHT", frame.reset, "LEFT", -8, 0)
    frame.help:SetText(L.EDIT_HELP)
    scroll = ui.Scroll(frame)
    scroll:SetPoint("TOPLEFT", PAD - 4, -52)
    ui.PlaceScroll(scroll, 10)
    frame.marker = theme.Line(scroll.content, "accent", true, 2, "OVERLAY")
    frame.marker:SetPoint("RIGHT", scroll.content, "RIGHT", -ui.BarRoom(PAD), 0)
    frame.marker:Hide()
end

function editor.Resize(width)
    if not frame then return end
    frame:SetWidth(width)
    editor.Update()
end

function editor.IsShown() return frame ~= nil and frame:IsShown() and frame:GetAlpha() > 0.01 and editor.editing end

function editor.Show(shown)
    editor.editing = shown
    if shown then
        frame:SetAlpha(0)
        frame:Show()
        editor.Update()
        scroll:ScrollTo(0, true)
    end
    ui.Fade(frame, shown, 0.18)
end
