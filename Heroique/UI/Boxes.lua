local _, ns = ...

-- Boxes you can fold and move. A click on a box's title folds it and a drag moves it: it follows the mouse, an outline shows
-- where it will land and the other boxes make room. Each group of boxes remembers its own order and what's folded.
--
-- A page makes a group once, dresses each of its boxes, and puts them down with group:Place instead of SetPoint:
--   group = ui.BoxGroup("quests", { scroll = scroll, LayOut = function(glide) ... end })
--   group:Dress(box, "story", { title = , tip = })
--   for _, id in ipairs(group:Order(ALL)) do ... group:Place(box, x, y, width, group:Folded(id) and ui.BOX_FOLDED or height, glide) end
-- ALL is every box the page can have, in the usual order, also those with nothing to show now: they keep their place that way.
local theme, ui, L = ns.theme, ns.ui, ns.L

ui.BOX_FOLDED = 30 -- how tall a folded box is: just its title

local Group = {}
local lifted -- the box in your hand, and:
local grabX, grabY, passed -- where you hold it, and the box it was moved past last, until the mouse has left that one

-- The level a box lies at when it isn't in your hand. The game raises a whole window at times, so it's counted from the parent.
local function Lay(box)
    local level = box:GetParent():GetFrameLevel() + box.above
    if box:GetFrameLevel() ~= level then box:SetFrameLevel(level) end
end

local function IndexOf(list, value)
    for index, item in ipairs(list) do if item == value then return index end end
end

-- options: scroll (or content, the frame the boxes are in, on a page that doesn't scroll), LayOut(glide) and, for a page that keeps its own lists, Folds() (the table of folded ids), Boxes() (the
-- boxes on show, in order), Move(id, target, after) and ResetOrder().
function ui.BoxGroup(key, options)
    return setmetatable({ key = key, scroll = options.scroll, content = options.content or options.scroll.content, LayOut = options.LayOut, options = options, boxes = {}, known = {} },
        { __index = Group })
end

local function Saved(group)
    local all = ns.db.boxes
    local saved = all[group.key]
    if type(saved) ~= "table" then
        saved = {}
        all[group.key] = saved
    end
    if type(saved.order) ~= "table" then saved.order = {} end
    if type(saved.folded) ~= "table" then saved.folded = {} end
    return saved
end

local function Folds(group) return group.options.Folds and group.options.Folds() or Saved(group).folded end
function Group:Folded(id) return Folds(self)[id] == true end

-- The player's order with every box in it. One that's new to it goes behind the box it usually follows.
local function FullOrder(group, ids)
    local full, seen = {}, {}
    for _, id in ipairs(Saved(group).order) do
        if type(id) == "string" and not seen[id] then
            full[#full + 1], seen[id] = id, true
        end
    end
    local place = 0
    for _, id in ipairs(ids) do
        if seen[id] then
            place = IndexOf(full, id)
        else
            place = place + 1
            table.insert(full, place, id)
        end
    end
    return full
end

function Group:Order(ids)
    self.known = ids
    if #Saved(self).order == 0 then return ids end
    local wanted, order = {}, {}
    for _, id in ipairs(ids) do wanted[id] = true end
    for _, id in ipairs(FullOrder(self, ids)) do if wanted[id] then order[#order + 1] = id end end
    return order
end

function Group:Moved() return #Saved(self).order > 0 end

local function Boxes(group)
    if group.options.Boxes then return group.options.Boxes() end
    local list = {}
    for _, id in ipairs(group:Order(group.known)) do
        local box = group.boxes[id]
        if box and box.place and box:IsShown() then list[#list + 1] = box end
    end
    return list
end

local function Move(group, id, target, after)
    if group.options.Move then return group.options.Move(id, target, after) end
    local order = FullOrder(group, group.known)
    table.remove(order, IndexOf(order, id))
    table.insert(order, IndexOf(order, target) + (after and 1 or 0), id)
    Saved(group).order = order
end

-- Putting boxes down ---------------------------------------------------------------------------------
local function Put(box, x, y)
    box.atX, box.atY = x, y
    box:SetPoint("TOPLEFT", x, -y)
end

local function PlaceSlot(group)
    local slot, place = group.slot, lifted.place
    slot:SetPoint("TOPLEFT", place[1], -place[2])
    slot:SetSize(place[3], place[4])
end

function Group:Place(box, x, y, width, height, glide)
    local from, was = box.place, box:IsShown()
    local same = from and from[1] == x and from[2] == y and from[4] == height
    if from then from[1], from[2], from[3], from[4] = x, y, width, height else box.place = { x, y, width, height } end
    box:SetWidth(width)
    box:Show()
    if box ~= lifted then Lay(box) end
    if box.inside then -- a frame with the box's contents, if it has one: it fades as the box folds
        local folded = self:Folded(box.boxID)
        if folded ~= box.insideFolded then
            box.insideFolded = folded
            ui.Fade(box.inside, not folded, glide and was and 0.16 or 0)
        end
    end
    if box == lifted then
        ui.StopAnimation(box)
        box:SetHeight(height)
        return PlaceSlot(self)
    end
    if same and was and box.gliding then return end -- already on its way there
    if not glide or not from or not was then
        box.gliding = false
        ui.StopAnimation(box)
        Put(box, x, y)
        box:SetHeight(height)
        return
    end
    local fromX, fromY, fromHeight = box.atX or x, box.atY or y, box:GetHeight()
    box.gliding = true
    ui.Animate(box, 0.24, function(part)
        Put(box, fromX + (x - fromX) * part, fromY + (y - fromY) * part)
        box:SetHeight(fromHeight + (height - fromHeight) * part)
    end, function() box.gliding = false end)
end

-- Dragging -------------------------------------------------------------------------------------------
local function Cursor(content)
    local scale, x, y = content:GetEffectiveScale(), GetCursorPosition()
    return x / scale - content:GetLeft(), content:GetTop() - y / scale
end

local function Inside(box, x, y)
    local place = box.place
    return x >= place[1] and x <= place[1] + place[3] and y >= place[2] and y <= place[2] + place[4]
end

-- The box to move past for the mouse at x, y: the one it's over, or the first or last one beyond either end.
local function Target(list, x, y)
    local bottom = 0
    for _, box in ipairs(list) do
        if box ~= lifted and Inside(box, x, y) then return box end
        bottom = math.max(bottom, box.place[2] + box.place[4])
    end
    local beyond = y < 0 and list[1] or y > bottom and list[#list]
    return beyond ~= lifted and beyond or nil
end

local function Follow(head, elapsed)
    local box, group = lifted, head.group
    local scroll = group.scroll
    -- Near the top or bottom edge the page moves along.
    if scroll then
        local _, down = Cursor(scroll)
        local reach, step = 26, (elapsed or 0) * 420
        if down < reach then scroll:ScrollTo(scroll:GetVerticalScroll() - step, true)
        elseif down > scroll:GetHeight() - reach then scroll:ScrollTo(scroll:GetVerticalScroll() + step, true) end
    end

    local x, y = Cursor(group.content)
    local list, wide = Boxes(group), 0
    local sideways = false
    for _, other in ipairs(list) do
        sideways = sideways or other.place[1] ~= box.place[1]
        wide = math.max(wide, other.place[1] + other.place[3])
    end
    -- With one column it only goes up and down.
    local left = sideways and math.max(0, math.min(x - math.min(grabX, box:GetWidth() - 10), wide - box:GetWidth())) or box.place[1]
    Put(box, left, math.max(-8, y - grabY))
    x = sideways and x or box.place[1] + 1

    if passed and not (passed.place and Inside(passed, x, y)) then passed = nil end
    local target = Target(list, x, y)
    if not target or target == passed then return end
    passed = target
    Move(group, box.boxID, target.boxID, (IndexOf(list, box) or 0) < (IndexOf(list, target) or 0))
    group.LayOut(true)
end

local function Drop(head)
    if not lifted or lifted ~= head.box then return end
    local box, group = lifted, head.group
    lifted, passed = nil, nil
    head:SetScript("OnUpdate", nil)
    group.slot:Hide()
    box.lift:Hide()
    local place = box.place
    local fromX, fromY = box.atX, box.atY
    box.gliding = true
    ui.Animate(box, 0.18, function(part)
        Put(box, fromX + (place[1] - fromX) * part, fromY + (place[2] - fromY) * part)
    end, function()
        box.gliding = false
        if box ~= lifted then Lay(box) end
    end)
end

local function Lift(head)
    local box, group = head.box, head.group
    if lifted or not box.place or #Boxes(group) < 2 then return end
    ui.HideTip()
    ui.CloseMenu()
    if not group.slot then
        group.slot = CreateFrame("Frame", nil, group.content)
        theme.Block(group.slot, "active", "BACKGROUND", 0, 0.3)
        theme.Border(group.slot, "accent", 1, "BORDER", 0.6)
    end
    if not box.lift then
        box.lift = CreateFrame("Frame", nil, box)
        box.lift:SetAllPoints()
        theme.Border(box.lift, "accent", 1, "OVERLAY")
    end
    head.dragged = true
    lifted, passed = box, nil
    local x, y = Cursor(group.content)
    ui.StopAnimation(box)
    if box.gliding then
        box.gliding = false
        box:SetHeight(box.place[4])
    end
    grabX, grabY = x - (box.atX or box.place[1]), y - (box.atY or box.place[2])
    Lay(box)
    group.slot:SetFrameLevel(math.max(1, box:GetFrameLevel() - 1))
    box:SetFrameLevel(box:GetFrameLevel() + 30)
    box.lift:SetFrameLevel(box:GetFrameLevel() + 20)
    box.lift:Show()
    PlaceSlot(group)
    group.slot:Show()
    head:SetScript("OnUpdate", Follow)
end

-- The title ------------------------------------------------------------------------------------------
function Group:SetFolded(id, folded)
    Folds(self)[id] = folded or nil
    self.LayOut(true)
end

function Group:FoldAll(folded)
    local folds = Folds(self)
    for id in pairs(self.boxes) do folds[id] = folded or nil end
    self.LayOut(true)
end

function Group:ResetOrder()
    if self.options.ResetOrder then self.options.ResetOrder() else Saved(self).order = {} end
    self.LayOut(true)
end

-- options: title and tip (text, or functions that return it) for the tooltip. inset: from the box's edge to the arrow.
function Group:Dress(box, id, options)
    options = options or {}
    self.boxes[id], box.boxID = box, id
    box.above = box:GetFrameLevel() - box:GetParent():GetFrameLevel()
    box:SetClipsChildren(true)
    local head = CreateFrame("Button", nil, box)
    box.head, head.box, head.group = head, box, self
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(29)
    head.icon = theme.Icon(head, "IconDown", 8, "cardMuted")
    head.icon:SetPoint("TOPRIGHT", -(options.inset or 11), -12)
    ui.Glow(head, "cardHeading", 0.08)
    head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    head:RegisterForDrag("LeftButton")
    -- Letting go of a box isn't a click on its title.
    head:SetScript("OnMouseDown", function() head.dragged = false end)
    head:SetScript("OnClick", function(_, button)
        if head.dragged then return end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if button == "RightButton" then
            return ui.OpenMenu(head, {
                { text = L.BOX_FOLD_ALL, run = function() self:FoldAll(true) end },
                { text = L.BOX_OPEN_ALL, run = function() self:FoldAll(false) end },
                { text = L.BOX_USUAL_ORDER, run = function() self:ResetOrder() end },
                ui.HintItem(),
            }, 150)
        end
        self:SetFolded(id, not self:Folded(id))
    end)
    head:SetScript("OnDragStart", Lift)
    head:SetScript("OnDragStop", Drop)
    head:SetScript("OnHide", Drop)
    ui.Hover(head, function(t)
        local words = options.tip
        if type(words) == "function" then words = words() end
        if not words and not ns.db.hints then return end
        t:Title(options.title or box.title:GetText())
        if words then t:Text(words) end
        if ns.db.hints then t:Text(self:Folded(id) and L.BOX_UNFOLD or L.BOX_FOLD, "muted") end
    end, "above")
    if box.note then box.note:SetPoint("TOPRIGHT", -26, -11) end
    return head
end

-- The arrow and the line under the title, for whether it's folded now.
function Group:Mark(box)
    local folded = self:Folded(box.boxID)
    box.head.icon:SetRotation(folded and math.pi / 2 or 0)
    if box.rule then box.rule:SetShown(not folded) end
    return folded
end
