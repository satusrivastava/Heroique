local _, ns = ...

-- Pieces the panels share: search boxes, long lists, columns of cards, items and notes you can type in.
local theme, ui, L = ns.theme, ns.ui, ns.L

local kit = {}
ns.kit = kit

-- Whether every word typed is in the text. Capitals don't matter.
function kit.Matches(text, words)
    text = text:lower()
    for word in words:lower():gmatch("%S+") do if not text:find(word, 1, true) then return false end end
    return true
end

function kit.RowHeight() return math.floor(24 * theme.TextScale()) end

-- A class's colour, by the name the game uses for it in code ("WARRIOR").
function kit.ClassColor(file)
    local color = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    if color then return color.r, color.g, color.b end
end

-- Friends and who results name the class in your language, so it's looked up from that.
local classes
function kit.ClassFile(name)
    if not classes then
        classes = {}
        for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
            for file, localized in pairs(names) do classes[localized] = file end
        end
    end
    return name and classes[name] or nil
end

-- A name in its class's colour, or in one of the theme's while they're offline.
function kit.InkClass(label, file, offline)
    local r, g, b = kit.ClassColor(file)
    theme.Ink(label, offline and "muted" or "text")
    if r and not offline then theme.InkColor(label, r, g, b) end
end

-- Class colours are made for a dark background. On a theme's light cards they're darkened until they can be read.
local function CardColor(file)
    local r, g, b = kit.ClassColor(file)
    if not r or not theme.lightCards then return r, g, b end
    local light = 0.3 * r + 0.59 * g + 0.11 * b
    local share = math.min(1, 0.32 / math.max(0.01, light))
    return r * share, g * share, b * share
end
function kit.InkCard(label, file)
    local r, g, b = CardColor(file)
    theme.Ink(label, "cardText")
    if r then theme.InkColor(label, r, g, b) end
end

-- A class's name, or someone's, in the colour of the class inside other text. card: for words on a card.
function kit.ClassWords(words, file, card)
    local r, g, b = kit.ClassColor(file)
    if card then r, g, b = CardColor(file) end
    return r and ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, words) or words
end

-- Coloured text on the picked row, which has a strong colour of its own behind it: a little closer to white.
function kit.Lift(label)
    local r, g, b = label:GetTextColor()
    theme.InkColor(label, r + (1 - r) * 0.45, g + (1 - g) * 0.45, b + (1 - b) * 0.45)
end

-- Typing --------------------------------------------------------------------------------------------
-- A click anywhere else gives the keys back to the game, so you don't write in a search box when you meant to walk.
local typing
ns.On("GLOBAL_MOUSE_DOWN", function()
    if typing and typing:HasFocus() and not typing:IsMouseOver() then typing:ClearFocus() end
end)

-- A line to type in. hint is what it says while it's empty.
function kit.Edit(parent, hint, back)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetHeight(26)
    box:SetAutoFocus(false)
    box:SetTextInsets(8, 8, 0, 0)
    theme.Block(box, back or "field")
    box.edge = theme.Border(box, back and "cardLine" or "border")
    box.hint = theme.Label(box, "Body", back and "cardMuted" or "muted")
    box.hint:SetPoint("LEFT", 8, 0)
    box.hint:SetPoint("RIGHT", -8, 0)
    box.hint:SetText(hint or "")
    theme.InkBox(box, "Body", back and "cardText" or "text")
    box:SetScript("OnEditFocusGained", function(self)
        typing = self
        self.edge:Paint(back and "ink" or "accent")
    end)
    box:SetScript("OnEditFocusLost", function(self) self.edge:Paint(back and "cardLine" or "border") end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        if self.Changed then self:Changed() end
    end)
    return box
end

-- A search box with a cross that empties it. changed(words) runs a moment after the last key.
function kit.Search(parent, hint, changed)
    local box = kit.Edit(parent, hint)
    box:SetTextInsets(8, 24, 0, 0)
    box.hint:SetPoint("RIGHT", -24, 0)
    box:SetMaxLetters(60)
    box.words = ""
    box.clear = ui.IconButton(box, "IconClose", 20, function()
        box:SetText("")
        box:ClearFocus()
    end)
    box.clear:SetPoint("RIGHT", -3, 0)
    box.clear:Hide()
    function box:Changed()
        self.words = self:GetText():match("^%s*(.-)%s*$")
        self.clear:SetShown(self:GetText() ~= "")
        ns.Soon(self, 0.08, function() changed(self.words) end)
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return box
end

-- Text to copy -----------------------------------------------------------------------------------------
-- The game lets nobody but the player put something on the clipboard, so a click selects it and Ctrl+C copies.
local MAC = IsMacClient and IsMacClient()
local function CopyTip() return L.PANELS.COPY_TIP:format(MAC and "Cmd+C" or "Ctrl+C") end

-- Where the link under the cursor starts and ends in the text, if there is one there.
local function LinkAt(text, cursor)
    for start, word in text:gmatch("()([^%s|]+)") do
        local from = word:find("%a+://") or word:find("www%.") or word:find("[%w%-]+%.%a[%w%.%-]*/")
        if from then
            local link = word:sub(from):gsub("[%.,;:!%?%)%]>'\"]+$", "")
            local first = start + from - 2
            if cursor >= first and cursor <= first + #link then return first, first + #link end
        end
    end
end

-- Makes what's in a box selectable but not changeable for as long as box.locked is set. box.saved is what it says.
local function Copyable(box)
    box:HookScript("OnMouseDown", function(self) self.downX, self.downY = GetCursorPosition() end)
    -- Dragging selects what you drag over. A plain click takes the link under it, or else all of it.
    box:HookScript("OnMouseUp", function(self, button)
        if not self.locked or button ~= "LeftButton" or not self.downX then return end
        local x, y = GetCursorPosition()
        if math.abs(x - self.downX) + math.abs(y - self.downY) > 4 then return end
        self:SetFocus()
        local first, last = LinkAt(self.saved, self:GetCursorPosition())
        if first then self:HighlightText(first, last) else self:HighlightText() end
    end)
    -- Any other key puts the text back and gives the keys back to the game.
    box:HookScript("OnTextChanged", function(self, byPlayer)
        if not self.locked or not byPlayer then return end
        self:SetText(self.saved)
        self:ClearFocus()
    end)
    box:HookScript("OnKeyDown", function(self, key)
        if not self.locked or key ~= "C" or not (IsControlKeyDown() or MAC and IsMetaKeyDown()) then return end
        -- The game copies on this same key press, so the selection has to last a moment longer.
        C_Timer.After(0.1, function() if self.locked then self:ClearFocus() end end)
    end)
    box:HookScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
end
-- A fight needs the keys.
ns.On("PLAYER_REGEN_DISABLED", function() if typing and typing.locked then typing:ClearFocus() end end)

-- A note you change where it stands: click, type, Enter. set(text) saves it. Without a right to change it, it can only be read and copied.
function kit.Note(parent, hint, letters, set)
    local note = kit.Edit(parent, hint, "cardField")
    note:SetMaxLetters(letters)
    note.saved = ""
    Copyable(note)
    note:SetScript("OnEnterPressed", function(self)
        if self.locked then return self:ClearFocus() end
        local text = self:GetText()
        if text ~= self.saved then
            self.saved = text
            set(text)
        end
        self:ClearFocus()
    end)
    note:HookScript("OnEditFocusLost", function(self) if self:GetText() ~= self.saved then self:SetText(self.saved) end end)
    function note:Fill(text, allowed)
        self.locked = not allowed
        self:SetEnabled((allowed or (text or "") ~= "") and true or false)
        self.hint:SetText(allowed and hint or L.PANELS.NO_NOTE)
        self.saved = text or ""
        if not self:HasFocus() then
            self:SetText(self.saved)
            self:SetCursorPosition(0)
        end
    end
    -- The whole note when the line is too short for it.
    local ruler = theme.Label(note, "Body")
    ruler:Hide()
    ui.Hover(note, function(t)
        if note.saved == "" then return end
        ruler:SetText(note.saved)
        if theme.TextWidth(ruler) > note:GetWidth() - 20 then t:Text(note.saved) end
        if note.locked then t:Text(CopyTip(), "muted") end
    end, "above")
    return note
end

-- Lists ----------------------------------------------------------------------------------------------
-- A row that can be picked: lit under the mouse, filled and marked at its side when it's the open one.
function kit.Row(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.back = theme.Block(row, "active", "BACKGROUND", 0, 0.75)
    row.back:Hide()
    row.mark = theme.Line(row, "accent", false, 2, "OVERLAY")
    row.mark:SetPoint("TOPLEFT")
    row.mark:SetPoint("BOTTOMLEFT")
    row.mark:Hide()
    ui.Glow(row, "accent", 0.12)
    function row:SetPicked(picked)
        self.back:SetShown(picked)
        self.mark:SetShown(picked)
    end
    return row
end

-- A list of any length that only ever has as many rows as fit. make(parent) builds a row, fill(row, item, index) says what's
-- on it, picked(item, button, row) hears a click.
function kit.List(parent, make, fill, picked)
    local list = ui.Scroll(parent)
    list.items, list.rows, list.step = {}, {}, 24
    local function Draw(all)
        local step, view = list.step, list:GetHeight()
        if view <= 0 or list.changing then return end
        local pool = math.ceil(view / step) + 1
        local first = math.floor(list:GetVerticalScroll() / step + 0.001) + 1
        for index = first, first + pool - 1 do
            local place = (index - 1) % pool + 1
            local row = list.rows[place]
            if not row then
                row = make(list.content)
                row:HookScript("OnClick", function(self, button)
                    if not self.item then return end
                    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                    picked(self.item, button, self)
                end)
                list.rows[place] = row
                row.index = nil
            end
            local item = list.items[index]
            if all or row.index ~= index or row.item ~= item then
                row.index, row.item = index, item
                row:SetShown(item ~= nil)
                if item then
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -(index - 1) * step)
                    row:SetSize(list.content:GetWidth(), step)
                    fill(row, item, index)
                end
            end
        end
        for place = pool + 1, #list.rows do
            local row = list.rows[place]
            row.index, row.item = nil, nil
            row:Hide()
        end
    end
    list:HookScript("OnVerticalScroll", function() Draw() end)
    -- Three rows at a time, and never half a one at the top.
    list:SetScript("OnMouseWheel", function(self, delta)
        self:Wheel((math.floor(self.target / self.step + 0.5) - delta * 3) * self.step)
    end)
    local function FitRows() list.content:SetWidth(math.max(1, list:GetWidth())) end
    function list:Resized()
        FitRows()
        Draw(true)
    end
    -- keep: whether it's the same list with news, so your place in it stays.
    function list:SetItems(items, keep)
        self.items = items
        self.step = kit.RowHeight()
        if not keep then self.target = 0 end
        self.changing = true -- a new height scrolls, and that asks for the rows too; once is enough
        self:SetContentHeight(#items * self.step)
        FitRows()
        self.changing = false
        Draw(true)
    end
    function list:Redraw() Draw(true) end
    -- Scrolls just far enough to show a row.
    function list:Reveal(index, now)
        local top, bottom = (index - 1) * self.step, index * self.step
        if top < self.target then
            self:ScrollTo(top, now)
        elseif bottom > self.target + self:GetHeight() then
            self:ScrollTo(bottom - self:GetHeight(), now)
        end
    end
    return list
end

-- The heading of a group in a list, with an arrow that says whether it's folded.
-- inset: for a part of the group above it.
function kit.FillHead(row, title, count, folded, inset)
    row.arrow:SetPoint("LEFT", 9 + (inset or 0), 0)
    row.head:SetPoint("LEFT", 24 + (inset or 0), 0)
    row.arrow:Show()
    row.arrow:SetRotation(folded and math.pi / 2 or 0)
    row.head:Show()
    row.head:SetText(title)
    row.count:Show()
    row.count:SetText(count or "")
end

function kit.AddHead(row)
    row.arrow = theme.Icon(row, "IconDown", 8, "accent")
    row.arrow:SetPoint("LEFT", 9, 0)
    row.head = theme.Label(row, "Body", "accent")
    row.head:SetPoint("LEFT", 24, 0)
    row.count = theme.Label(row, "Small", "muted", "RIGHT")
    row.count:SetPoint("RIGHT", -10, 0)
    row.head:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
end

function kit.HideHead(row)
    row.arrow:Hide()
    row.head:Hide()
    row.count:Hide()
end

-- A list with columns you can sort by. columns: { id, label, width, grow (its share of what's left), least (the table has to be this
-- wide for it to show), right, text(item), sort(item), ink(label, item) }. The first one is the name. dot(item) names the colour of
-- the dot before it, or nothing. Groups are { id, title, items }; without a title there's no heading. An item with a pin has one
-- line of text and stays at the top. key: what the folded groups are remembered by. Set frame.Tip(tip, item, seen) to fill in a
-- row's tooltip; seen(column) says whether all of that column can already be read in the row.
function kit.Table(parent, key, columns, dot, picked, sortBy, down)
    local frame = CreateFrame("Frame", nil, parent)
    frame.columns, frame.groups = columns, {}
    local folds = ui.BoxGroup(key, { content = frame, LayOut = function() frame:SetGroups(frame.groups, true) end })
    -- A group with shut starts out folded, so for that one it's opening it that gets noted.
    local function Folded(group) if group.shut then return not folds:Folded(group.id .. "Open") end return folds:Folded(group.id) end
    local groupOf = {}
    frame.sortBy, frame.down, frame.words = sortBy or columns[1].id, down or false, ""
    local LEFT, GAP = 24, 10
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    local rule = theme.Line(head, "divider", true)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")

    local function Make(content)
        local row = kit.Row(content)
        kit.AddHead(row)
        row.dot = theme.Icon(row, "IconDot", 10, "muted")
        row.dot:SetPoint("LEFT", 9, 0)
        row.cells = {}
        for _, column in ipairs(columns) do
            row.cells[column.id] = theme.Label(row, "Body", "text", column.right and "RIGHT" or "LEFT")
            row.cells[column.id]:SetMaxLines(1) -- long notes end in dots; the page beside the list has all of it
        end
        row.pin = theme.Label(row, "Body", "accent")
        row.pin:SetPoint("LEFT", LEFT, 0)
        row.pin:SetPoint("RIGHT", -10, 0)
        local function Seen(id)
            local cell = row.cells[id]
            return cell ~= nil and cell:IsShown() and cell:GetUnboundedStringWidth() <= cell:GetWidth() + 0.5
        end
        ui.Hover(row, function(t) if frame.Tip and row.item and row.item.items == nil then frame.Tip(t, row.item, Seen) end end)
        return row
    end
    local function Fill(row, item)
        local kind = item.items and "head" or item.pin and "pin" or "row"
        row:SetPicked(kind ~= "head" and frame.chosen ~= nil and item.id == frame.chosen)
        row.pin:SetShown(kind == "pin")
        if kind == "head" then kit.FillHead(row, item.title, item.count or #item.items, Folded(item) and frame.words == "", item.under and 15) else kit.HideHead(row) end
        local mark = kind ~= "head" and dot and dot(item)
        row.dot:SetShown(mark and true or false)
        if mark then theme.Tint(row.dot, mark) end
        if kind == "pin" then row.pin:SetText(item.pin) end
        for _, column in ipairs(columns) do
            local cell = row.cells[column.id]
            cell:SetShown(kind == "row" and column.x ~= nil)
            if kind == "row" and column.x then
                cell:ClearAllPoints()
                cell:SetPoint("LEFT", column.x, 0)
                cell:SetWidth(column.room)
                cell:SetText(column.text(item) or "")
                theme.Ink(cell, "muted")
                if column.ink then column.ink(cell, item) end
                if item.id == frame.chosen then kit.Lift(cell) end
            end
        end
    end
    local list = kit.List(frame, Make, Fill, function(item, button, row)
        if item.items then return folds:SetFolded(item.shut and item.id .. "Open" or item.id, item.shut and Folded(item) or not item.shut and not Folded(item)) end
        picked(item, button, row)
    end)
    frame.list = list
    list:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
    list:SetPoint("BOTTOMRIGHT", -1, 0)

    -- Headings: a click sorts by that column, another turns the order around.
    for index, column in ipairs(columns) do
        local button = CreateFrame("Button", nil, head)
        column.head = button
        button.label = theme.Label(button, "Small", "muted", column.right and "RIGHT" or "LEFT")
        button.label:SetText(column.label)
        button.arrow = theme.Icon(button, "IconDown", 7, "accent")
        ui.Glow(button, "accent", 0.1)
        button:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            if frame.sortBy == column.id then frame.down = not frame.down else frame.sortBy, frame.down = column.id, column.down or false end
            frame:Heads()
            frame:SetGroups(frame.groups, false)
        end)
        if index == 1 then column.first = true end
    end

    function frame:Heads()
        for _, column in ipairs(columns) do
            local button, on = column.head, column.id == self.sortBy
            theme.Ink(button.label, on and "accent" or "muted")
            button.arrow:SetShown(on)
            button.arrow:SetRotation(self.down and math.pi or 0)
            local width = math.min(column.room or 1, math.ceil(button.label:GetUnboundedStringWidth()) + 1)
            button.label:SetWidth(width)
            button.label:ClearAllPoints()
            button.arrow:ClearAllPoints()
            if column.right then
                button.label:SetPoint("RIGHT", 0, 0)
                button.arrow:SetPoint("RIGHT", button.label, "LEFT", -3, 0)
            else
                button.label:SetPoint("LEFT", 0, 0)
                button.arrow:SetPoint("LEFT", button.label, "RIGHT", 4, 0)
            end
        end
    end

    -- Shares the width out between the columns that fit.
    function frame:Resized()
        local text, width = theme.TextScale(), self:GetWidth()
        head:SetHeight(math.floor(22 * text))
        local room, grow = width - LEFT - 14, 0
        for _, column in ipairs(columns) do
            column.on = not column.off and (not column.least or width >= column.least * text)
            if column.on then
                room = room - math.floor(column.width * text) - GAP
                grow = grow + (column.grow or 0)
            end
        end
        local x = LEFT
        for _, column in ipairs(columns) do
            column.x = nil
            column.head:SetShown(column.on)
            if column.on then
                column.x = x
                column.room = math.max(10, math.floor(math.floor(column.width * text) + (grow > 0 and math.max(0, room) * (column.grow or 0) / grow or 0)))
                column.head:ClearAllPoints()
                column.head:SetPoint("LEFT", head, "LEFT", x, 0)
                column.head:SetSize(column.room, head:GetHeight() - 2)
                x = x + column.room + GAP
            end
        end
        self:Heads()
        list:Resized()
    end

    local function Key(item, column)
        local key = column.sort and column.sort(item) or column.text(item)
        if type(key) == "string" then key = key:lower() end
        return key
    end
    -- Sorts each group, then puts them under each other. A group can be part of another (under) and fold away with it, and one
    -- with head shows its title even when it's empty.
    function frame:SetGroups(groups, keep)
        self.groups = groups
        local column, items = nil, {}
        for _, one in ipairs(columns) do if one.id == self.sortBy then column = one end end
        for _, group in ipairs(groups) do groupOf[group.id] = group end
        for _, group in ipairs(groups) do
            for _, item in ipairs(group.items) do
                item.key = Key(item, column)
                item.first = column == columns[1] and item.key or Key(item, columns[1])
            end
            table.sort(group.items, function(a, b)
                if (a.pin ~= nil) ~= (b.pin ~= nil) then return a.pin ~= nil end
                local one, two = a.key, b.key
                if one ~= two then
                    -- Whatever isn't known goes last, whichever way it's sorted.
                    if one == nil or one == "" then return false elseif two == nil or two == "" then return true end
                    if type(one) ~= type(two) then return type(one) == "number" end
                    if self.down then return one > two end
                    return one < two
                end
                if a.first ~= b.first then return tostring(a.first) < tostring(b.first) end
                return tostring(a.id) < tostring(b.id)
            end)
            local away = group.under and self.words == "" and Folded(groupOf[group.under])
            if group.title and not away and (#group.items > 0 or group.head) then items[#items + 1] = group end
            if not away and (not group.title or self.words ~= "" or not Folded(group)) then
                for _, item in ipairs(group.items) do items[#items + 1] = item end
            end
        end
        list:SetItems(items, keep)
        self.count = #items
    end
    function frame:Pick(id)
        self.chosen = id
        list:Redraw()
    end
    return frame
end

-- The dark strip at a window's left where the list goes, with a line at its right side.
function kit.Side(parent)
    local side = CreateFrame("Frame", nil, parent)
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT")
    theme.Fade(theme.Block(side, "panelTop"), "panelTop", "panelBottom")
    local line = theme.Line(side, "divider", false)
    line:SetPoint("TOPRIGHT")
    line:SetPoint("BOTTOMRIGHT")
    return side
end

-- Cards ----------------------------------------------------------------------------------------------
-- How far a column can be scrolled. When something in it folds up, it glides back as far as it has to.
function kit.Reach(scroll, height, glide)
    if not glide then return scroll:SetContentHeight(height) end
    scroll.height = height
    scroll.content:SetHeight(math.max(1, height, scroll.content:GetHeight()))
    scroll:ScrollTo(scroll.target)
end

-- A scrolling column of cards the player can fold and put in their own order (see UI\Boxes.lua). Each card has Measure(width),
-- which lays out what's in it and returns the height it needs; a card with nothing to say sets shown to false. key: what the
-- folded ones and the order are remembered by.
function kit.Stack(parent, key)
    local stack = ui.Scroll(parent)
    stack.blocks, stack.ids = {}, {}
    local group = ui.BoxGroup(key, { scroll = stack, LayOut = function(glide) stack:LayOut(glide) end })
    stack.group = group
    function stack:Add(block)
        self.blocks[block.id] = block
        self.ids[#self.ids + 1] = block.id
        block:SetParent(self.content)
        block.shown, block.stack = true, self
        group:Dress(block, block.id, { tip = block.tip })
        return block
    end
    -- glide: a card was folded, opened or moved, so the others glide along.
    function stack:LayOut(glide)
        local width = math.max(60, self:GetWidth() - ui.BarRoom(16))
        self.content:SetWidth(width)
        local y = 0
        for _, id in ipairs(group:Order(self.ids)) do
            local block = self.blocks[id]
            if block.shown then
                local height = group:Mark(block) and ui.BOX_FOLDED or block:Measure(width)
                group:Place(block, 0, y, width, height, glide)
                y = y + height + 10
            else
                block:Hide()
            end
        end
        kit.Reach(self, math.max(0, y - 10), glide)
    end
    function stack:Resized() self:LayOut() end
    -- Other cards: back to the top, and they fade in. That's the content, as the scroll frame's own animation is the scrolling.
    function stack:Turn()
        self:ScrollTo(0, true)
        self.content:SetAlpha(0)
        ui.Fade(self.content, true, 0.16)
    end
    return stack
end

-- Buttons ----------------------------------------------------------------------------------------------
local GAP, TALL, BOX = 6, 26, 19
-- A quiet button with a small box in front of its words, for something that's on or off. button.box can be hidden, and then
-- the whole button lights up when it's on.
function kit.Toggle(parent, text, run)
    local button = ui.Button(parent, text, 60, run, true)
    local box = CreateFrame("Frame", nil, button)
    button.box = box
    box:SetSize(13, 13)
    theme.Block(box, "field")
    theme.Border(box, "border")
    button.tick = theme.Icon(box, "IconCheck", 11, "accent", "OVERLAY")
    button.tick:SetPoint("CENTER")
    local function Place(down)
        local extra, wide = box:IsShown() and BOX or 0, button:GetWidth()
        theme.Shrink(button.label, wide - 12 - extra)
        button.label:SetPoint("LEFT", 6 + extra, down and -1 or 0)
        box:SetPoint("LEFT", math.max(6, (wide - extra - math.min(theme.TextWidth(button.label), wide - 12 - extra)) / 2), 0)
    end
    button:SetScript("OnMouseDown", function() Place(true) end)
    button:SetScript("OnMouseUp", function() Place() end)
    button:SetScript("OnSizeChanged", function() Place() end)
    function button:SetText(newText)
        self.label:SetText(newText)
        Place()
    end
    function button:Set(on)
        self.tick:SetShown(on and true or false)
        self:SetActive(on and not box:IsShown() and true or false)
    end
    Place()
    return button
end

-- Lays the visible buttons out in columns of the same width, as many as their words allow or as asked for. Returns where the
-- next thing below them goes.
function kit.Grid(buttons, room, x, y, columns)
    local shown, widest = {}, 1
    for _, button in ipairs(buttons) do
        if button:IsShown() then
            shown[#shown + 1] = button
            widest = math.max(widest, theme.TextWidth(button.label) + 14 + (button.box and button.box:IsShown() and BOX or 0))
        end
    end
    if #shown == 0 then return y end
    columns = columns or math.max(1, math.min(#shown, math.floor((room + GAP) / (widest + GAP))))
    -- One left alone on the last line looks lost: a column less spreads them better, if that takes no extra line.
    if #shown % columns == 1 and math.ceil(#shown / math.max(1, columns - 1)) == math.ceil(#shown / columns) then columns = math.max(1, columns - 1) end
    local wide = (room - (columns - 1) * GAP) / columns
    for index, button in ipairs(shown) do
        local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", x + theme.Snap(column * (wide + GAP)), -y - line * (TALL + GAP))
        button:SetSize(theme.Snap(wide), TALL)
    end
    return y + math.ceil(#shown / columns) * (TALL + GAP)
end

-- A card for a stack. tip: a line that says more about it than the title does. What goes in it goes in card.inside.
function kit.Card(id, title, tip)
    local card = ui.Card(UIParent, title)
    card.id, card.tip, card.top = id, tip, 37
    card.inside = CreateFrame("Frame", nil, card)
    card.inside:SetAllPoints()
    return card
end

-- A card with a piece of text.
function kit.TextCard(id, title, tip)
    local card = kit.Card(id, title, tip)
    card.words = theme.Label(card.inside, "Body", "cardText")
    card.words:SetWordWrap(true)
    card.words:SetSpacing(3)
    card.words:SetPoint("TOPLEFT", 12, -card.top)
    function card:Say(text)
        self.words:SetText(text or "")
        self.shown = (text or "") ~= ""
    end
    function card:Measure(width)
        self.words:SetWidth(width - 24)
        return card.top + math.ceil(self.words:GetStringHeight()) + 12
    end
    return card
end

-- The same with text the player can select and copy. The label stays hidden and only measures.
function kit.CopyCard(id, title, tip)
    local card = kit.TextCard(id, title, tip)
    card.words:Hide()
    local box = CreateFrame("EditBox", nil, card.inside)
    card.box, box.saved, box.locked = box, "", true
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    theme.InkBox(box, "Body", "cardText")
    box:SetSpacing(3)
    box:SetPoint("TOPLEFT", 12, -card.top)
    box:SetScript("OnEditFocusGained", function(self) typing = self end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    Copyable(box)
    ui.Hover(box, function(t) t:Text(CopyTip(), "muted") end, "above")
    -- fixed: a line of our own, such as "There's no message today.", that nobody needs to copy.
    function card:Say(text, fixed)
        text = text or ""
        self.shown = text ~= ""
        box:EnableMouse(not fixed)
        -- The same text again must not undo what's selected.
        if text == box.saved then return end
        box.saved, self.tall = text, nil
        self.words:SetText(text)
        box:ClearFocus()
        box:SetText(text)
        box:SetCursorPosition(0)
    end
    function card:Measure(width)
        if self.wide ~= width then self.wide, self.tall = width, nil end
        self.words:SetWidth(width - 24)
        self.high = math.max(math.ceil(self.words:GetStringHeight()), self.tall or 0)
        box:SetSize(width - 24, self.high)
        return self.top + self.high + 12
    end
    -- The box may break its lines a little differently and need one more.
    box:SetScript("OnSizeChanged", function(_, _, height)
        if not card.high or height <= card.high + 1 then return end
        card.tall = math.ceil(height)
        ns.Soon(card, 0, function() card.stack:LayOut() end)
    end)
    return card
end

-- Lines with a name on the left and a value on the right, made as they're needed.
function kit.Pair(card, index)
    card.pairs = card.pairs or {}
    local pair = card.pairs[index]
    if not pair then
        pair = CreateFrame("Frame", nil, card.inside)
        pair.label = theme.Label(pair, "Body", "cardMuted")
        pair.label:SetPoint("LEFT")
        pair.value = theme.Label(pair, "Body", "cardText", "RIGHT")
        pair.value:SetPoint("RIGHT")
        -- What's too long for the line can be read in full.
        ui.Hover(pair, function(t)
            if pair.value:GetUnboundedStringWidth() <= pair.value:GetWidth() + 0.5 then return end
            t:Title(pair.label:GetText())
            t:Text(pair.value:GetText())
        end)
        card.pairs[index] = pair
    end
    return pair
end

-- rows: { { name, value, colour } }. Returns where the next thing below them goes.
function kit.Pairs(card, rows, width, y)
    local height = math.floor(20 * theme.TextScale())
    for index, data in ipairs(rows) do
        local pair = kit.Pair(card, index)
        pair:SetPoint("TOPLEFT", 12, -y)
        pair:SetSize(width - 24, height)
        pair.label:SetText(data[1])
        pair.value:SetText(data[2])
        theme.Ink(pair.value, data[3] or "cardText")
        local name = theme.TextWidth(pair.label)
        theme.Shrink(pair.value, width - 24 - name - 10)
        pair.value:SetWidth(math.max(1, math.min(width - 24 - name - 10, pair.value:GetUnboundedStringWidth() + 2)))
        pair:Show()
        y = y + height
    end
    for index = #rows + 1, #(card.pairs or {}) do card.pairs[index]:Hide() end
    return y
end

-- How many there are of each class: its name, a bar and the number, all in the class's color.
-- card.rows: lines above them. card.classes: { name, file, on, all }. With all, the faded part of a bar is everyone and the
-- bright part is on; without it there's just the one number. tip(t, class) fills in a line's tooltip.
function kit.ClassCard(id, title, tip, hover)
    local card = kit.Card(id, title, tip)
    card.rows, card.classes, card.lines = {}, {}, {}
    local function Make(index)
        local line = CreateFrame("Frame", nil, card.inside)
        line.name = theme.Label(line, "Body", "cardText")
        line.name:SetPoint("LEFT")
        line.value = theme.Label(line, "NumberSmall", "cardText", "RIGHT")
        line.value:SetPoint("RIGHT")
        line.all = theme.Texture(line, "ARTWORK")
        line.on = theme.Texture(line, "OVERLAY")
        line.shine, line.shadow = theme.Gloss(line.on, "OVERLAY")
        card.lines[index] = line
        ui.Hover(line, function(t) hover(t, line.class) end)
        return line
    end
    function card:Measure(width)
        local y = self.top - 3
        if #self.rows > 0 then y = kit.Pairs(self, self.rows, width, y) + 6 end
        local tall, most, names, numbers = math.floor(20 * theme.TextScale()), 1, 0, 0
        for index, class in ipairs(self.classes) do
            local line = self.lines[index] or Make(index)
            line.class = class
            line:SetPoint("TOPLEFT", 12, -y)
            line:SetSize(width - 24, tall)
            line.name:SetText(class.name)
            kit.InkCard(line.name, class.file)
            line.value:SetText(class.all and L.OF:format(class.on, class.all) or class.on)
            most = math.max(most, class.all or class.on)
            names, numbers = math.max(names, theme.TextWidth(line.name)), math.max(numbers, theme.TextWidth(line.value))
            line:Show()
            y = y + tall
        end
        for index = #self.classes + 1, #self.lines do self.lines[index]:Hide() end
        -- The bars share what the longest name and the longest number leave.
        names = math.min(math.ceil(names), math.floor((width - 24) * 0.45))
        local room = math.max(10, width - 24 - names - math.ceil(numbers) - 22)
        for index, class in ipairs(self.classes) do
            local line = self.lines[index]
            line.name:SetWidth(names + 1)
            theme.Shrink(line.name, names + 1)
            local r, g, b = kit.ClassColor(class.file)
            if not r then r, g, b = 0.6, 0.6, 0.6 end
            for _, part in ipairs({ "all", "on" }) do
                local value = class[part] or 0
                line[part]:SetPoint("LEFT", names + 12, 0)
                line[part]:SetSize(math.max(1, room * value / most), 7)
                line[part]:SetColorTexture(r, g, b, part == "all" and 0.3 or 1)
                line[part]:SetShown(value > 0)
            end
            line.shine:SetShown(line.on:IsShown())
            line.shadow:SetShown(line.on:IsShown())
        end
        return y + 8
    end
    return card
end

-- A row of buttons under the cards, as wide as their words and never over each other: what doesn't fit goes to a second line.
-- buttons: made with ui.Button. Returns the height they take.
function kit.Flow(buttons, parent, width)
    local x, y, tall = 0, 0, 28
    for _, button in ipairs(buttons) do
        if button:IsShown() then
            local wide = math.min(width, button:FitText(button.least or 70))
            button:SetWidth(wide)
            if x > 0 and x + wide > width then x, y = 0, y + tall + 6 end
            button:SetHeight(tall)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 0)
            button.line = y
            x = x + wide + 8
        end
    end
    for _, button in ipairs(buttons) do
        if button:IsShown() then
            local _, _, _, left = button:GetPoint(1)
            button:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", left, y - button.line)
        end
    end
    return y + tall
end

-- Items ----------------------------------------------------------------------------------------------
-- The game's own tooltip, for items, recipes and talents. fill(tooltip) names what it's about.
local tipOwner
function kit.ItemTip(owner, fill, anchor)
    tipOwner = owner
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    fill(GameTooltip)
    GameTooltip:Show()
end

function kit.HideItemTip(owner)
    if not tipOwner or owner and owner ~= tipOwner then return end
    if GameTooltip:IsOwned(tipOwner) then GameTooltip:Hide() end
    tipOwner = nil
end

-- Shift-click puts a link in chat and ctrl-click tries the item on, as everywhere in the game. When you aren't typing anywhere
-- that takes a link, chat opens with the link in it; you still send it yourself.
function kit.LinkClick(link)
    if link and HandleModifiedItemClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then
        -- A plain name can go in chat, but there's nothing to try on.
        if not link:find("|H", 1, true) and not IsModifiedClick("CHATLINK") then return end
        if HandleModifiedItemClick(link) then return true end
        local chat = IsModifiedClick("CHATLINK") and (ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat)
        if not chat then return end
        chat(link)
        return true
    end
end

-- An icon with a name and an amount beside it.
function kit.Item(parent, size)
    size = size or 30
    local item = CreateFrame("Button", nil, parent)
    item:SetHeight(size + 2)
    item.box = CreateFrame("Frame", nil, item)
    item.box:SetSize(size, size)
    item.box:SetPoint("LEFT", 1, 0)
    item.icon = theme.Texture(item.box, "ARTWORK")
    item.icon:SetAllPoints()
    item.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    item.edge = theme.Border(item.box, "cardLine", 1, "OVERLAY")
    item.amount = theme.Label(item.box, "Tiny", "white", "RIGHT")
    item.amount:SetPoint("BOTTOMRIGHT", -2, 2)
    item.name = theme.Label(item, "Body", "cardText")
    item.name:SetWordWrap(true)
    item.name:SetMaxLines(2)
    item.name:SetPoint("LEFT", item.box, "RIGHT", 8, 0)
    item.note = theme.Label(item, "Number", "cardMuted", "RIGHT")
    item.note:SetPoint("RIGHT", -2, 0)
    item.name:SetPoint("RIGHT", item.note, "LEFT", -6, 0)
    local glow = ui.Glow(item, "cardHeading", 0.08)
    glow:SetPoint("TOPLEFT", -3, 2)
    glow:SetPoint("BOTTOMRIGHT", 3, -2)
    item:HookScript("OnEnter", function(self) if self.tip then kit.ItemTip(self, self.tip) end end)
    item:HookScript("OnLeave", function(self) kit.HideItemTip(self) end)
    item:HookScript("OnHide", function(self) kit.HideItemTip(self) end)
    item:SetScript("OnClick", function(self) kit.LinkClick(self.link) end)
    -- quality colours the frame; the name keeps the card's colour, which can be read on light cards too.
    function item:Fill(icon, name, amount, quality)
        self.icon:SetTexture(icon or 134400) -- the question mark, until the game knows the item
        self.name:SetText(name or L.PANELS.LOADING)
        self.amount:SetText(amount and amount > 1 and ns.stats.Comma(amount) or "")
        self.edge:Paint(quality and quality > 1 and theme.colors["q" .. quality] and "q" .. quality or "cardLine")
    end
    return item
end
