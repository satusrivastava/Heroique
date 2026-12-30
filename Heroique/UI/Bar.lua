local _, ns = ...

-- The bar under every window: Character, Talents, Quests, Professions and Social, one click apart. The lit one is what this
-- window shows; a line under a name means it's open in another window. Drag a name off the bar and it gets a window of its own.
local theme, ui, L, deck = ns.theme, ns.ui, ns.L, ns.deck

local bar = {}
ns.bar = bar
local bars = {}
local CHIP, EDGE, SPACE = 19, 6, 3
local REACH = 24 -- how far off the bar a name has to be dragged

-- Pulling a name off ------------------------------------------------------------------------------
local ghost, lifted, dropped

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x / scale, y / scale
end

-- Where a drop would take it: "own", "back" or nowhere.
local function Target()
    for _, one in pairs(bars) do
        if one:IsVisible() and one:IsMouseOver(REACH, -REACH, -REACH, REACH) then
            local shared = deck.shared and deck.shared.window == one.window
            return shared and deck.IsOwn(deck.members[lifted]) and "back" or nil
        end
    end
    local member = deck.members[lifted]
    if not member.open and not member.stays then return "closed" end
    return "own"
end

local Drop
local function Follow(self)
    if not IsMouseButtonDown("LeftButton") then return Drop() end
    local x, y = Cursor()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / ns.db.scale, y / ns.db.scale)
    local target = Target()
    if target == self.target then return end
    self.target = target
    self.hint:SetText(target and L.BAR.DROP[target] or "")
    self.words:SetShown(target ~= nil)
    self.words:SetWidth(self.hint:GetStringWidth() + 20)
end

local function Lift(button)
    if ns.db.locked then return end
    if not ghost then
        ghost = CreateFrame("Frame", nil, UIParent)
        ghost:Hide()
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetHeight(CHIP + 6)
        theme.Block(ghost, "window")
        theme.Border(ghost, "accent")
        ghost.icon = theme.Icon(ghost, "IconShield", 14, "accent")
        ghost.icon:SetPoint("LEFT", 9, 0)
        ghost.label = theme.Label(ghost, "Small", "accent")
        ghost.label:SetPoint("LEFT", 28, 0)
        ghost.words = CreateFrame("Frame", nil, ghost)
        ghost.words:SetPoint("TOP", ghost, "BOTTOM", 0, -4)
        ghost.words:SetHeight(20)
        theme.Block(ghost.words, "window")
        theme.Border(ghost.words, "border")
        ghost.hint = theme.Label(ghost.words, "Small", "text", "CENTER")
        ghost.hint:SetPoint("CENTER")
        ghost:SetScript("OnUpdate", Follow)
    end
    ui.HideTip()
    ui.CloseMenu()
    lifted = button.id
    ghost:SetScale(ns.db.scale)
    ghost.icon:SetTexture(theme.MEDIA .. button.member.icon)
    ghost.label:SetText(L.BAR.NAMES[lifted])
    ghost:SetWidth(28 + math.ceil(ghost.label:GetStringWidth()) + 10)
    ghost.target = false
    Follow(ghost)
    ghost:Show()
end

function Drop()
    if not lifted then return end
    local id, target = lifted, Target()
    lifted, dropped = nil, GetTime()
    ghost:Hide()
    if target == "back" then
        deck.SetOwn(id, false)
    elseif target == "own" then
        -- Its header ends up under the mouse.
        local x, y = Cursor()
        deck.SetOwn(id, true, x - 60 * ns.db.scale, y + 22 * ns.db.scale)
    end
end

-- Menu ----------------------------------------------------------------------------------------------
local function Items(id)
    local member, items = deck.members[id], { { header = true, text = L.BAR.NAMES[id] } }
    local own = deck.IsOwn(member)
    items[2] = own and { text = L.BAR.PUT_BACK, run = function() deck.SetOwn(id, false) end }
        or { text = L.BAR.OWN, run = function() deck.SetOwn(id, true) end }
    if member.beside and own and deck.Read(member) then
        items[3] = { text = L.BAR.BESIDE, run = function() deck.Forget(id) end }
    end
    items[#items + 1] = { header = true, text = L.BAR.ALL }
    items[#items + 1] = { text = L.BAR.TOGETHER, run = function() deck.Separate(false) end }
    items[#items + 1] = { text = L.BAR.SEPARATE, selected = deck.IsSeparate(), run = function() deck.Separate(true) end }
    items[#items + 1] = ui.HintItem()
    return items
end

-- Building ------------------------------------------------------------------------------------------
local function Click(self, button)
    if button == "RightButton" then return ui.OpenMenu(self, Items(self.id), 200, true) end
    if self.here and self.member.Home and self.member:Home() then return end
    if lifted or dropped == GetTime() then return end -- the end of a drag, not a click
    -- Open in its own window: its name closes that, on any bar.
    if self.member.open and deck.IsOwn(self.member) then return deck.Close(self.id) end
    if self.here then return end
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    if self.member.Reach and not self.member:Reach() then return end
    deck.Go(self.id)
end

local function Name(one, id)
    local member = deck.members[id]
    local button = CreateFrame("Button", nil, one)
    button.id, button.member = id, member
    button:SetHeight(CHIP)
    button.icon = theme.Icon(button, member.icon, 14, "headerMuted")
    button.label = theme.Label(button, "Small", "headerText")
    button.label:SetPoint("LEFT", 27, 0)
    button.line = theme.Line(button, "accent", true, 2, "OVERLAY")
    button.line:SetPoint("BOTTOMLEFT", 6, -2)
    button.line:SetPoint("BOTTOMRIGHT", -6, -2)
    ui.Glow(button, "accent", 0.1)
    ui.Hover(button, function(t)
        if lifted then return end
        local why = member.Why and member:Why()
        if not why and not ns.db.hints then return end
        t:Title(L.BAR.NAMES[id], member.key and GetBindingKey and GetBindingText and GetBindingText(GetBindingKey(member.key) or "", "KEY_") or nil)
        if why then t:Text(why) end
        if not ns.db.hints then return end
        local tip = L.BAR.TIP
        if button.here then
            tip = member.Away and member:Away() and L.BAR.HOME_TIP or deck.IsOwn(member) and L.BAR.CLOSE_TIP or L.BAR.HERE_TIP
        elseif member.open then
            tip = deck.IsOwn(member) and L.BAR.OPEN_TIP or L.BAR.SHARED_TIP
        elseif deck.IsOwn(member) then
            tip = member.beside and not deck.Read(member) and L.BAR.BESIDE_TIP or L.BAR.OPENS_TIP
        end
        t:Text(tip)
        t:Text(L.HINTS_HOW, "muted")
    end, "above")
    if member.Secure then member:Secure(button) end -- opening it takes one of the game's own buttons
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", Click)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", Lift)
    button:SetScript("OnDragStop", Drop)
    button:HookScript("OnHide", function(self)
        if lifted ~= self.id then return end
        lifted = nil
        ghost:Hide()
    end)
    return button
end

-- Hangs under a window, so nothing in the window has to move for it. window.header hears drags, window.rings is its soft edge.
function bar.Build(member)
    local window = member.window
    local one = CreateFrame("Frame", nil, window)
    bars[member.id], window.bar = one, one
    one.window, one.member, one.names = window, member, {}
    one:SetPoint("TOPLEFT", window, "BOTTOMLEFT")
    one:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT")
    one:SetHeight(deck.BAR)
    one:SetFrameLevel(window:GetFrameLevel() + 32)
    theme.Block(one, "panelBottom")
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local line = theme.Line(one, "headerRule", false)
        line:SetPoint("TOP" .. side)
        line:SetPoint("BOTTOM" .. side)
        line:SetAlpha(0.75)
    end
    local under = theme.Line(one, "headerRule", true)
    under:SetPoint("BOTTOMLEFT")
    under:SetPoint("BOTTOMRIGHT")
    under:SetAlpha(0.75)
    -- The window moves by the free part of its bar, too.
    one:EnableMouse(true)
    one:RegisterForDrag("LeftButton")
    one:SetScript("OnDragStart", function() window.header:GetScript("OnDragStart")(window.header) end)
    one:SetScript("OnDragStop", function() window.header:GetScript("OnDragStop")(window.header) end)

    local chip = CreateFrame("Frame", nil, one)
    one.chip = chip
    chip:SetHeight(CHIP)
    chip.fill = theme.Texture(chip, "BACKGROUND")
    chip.fill:SetAllPoints()
    theme.Paint(chip.fill, "accent", 0.16)
    theme.Border(chip, "accent", 1, "BORDER", 0.45)

    for _, id in ipairs(deck.order) do one.names[id] = Name(one, id) end
    for _, name in pairs(one.names) do name:SetFrameLevel(chip:GetFrameLevel() + 2) end

    one.own = ui.IconButton(one, "IconPopOut", 22, function() deck.SetOwn(member.id, not deck.IsOwn(member)) end)
    one.own:SetPoint("RIGHT", -24, 0)
    ui.Explain(one.own, function() return deck.IsOwn(member) and L.BAR.PUT_BACK or L.BAR.OWN end,
        function() return ns.db.hints and (deck.IsOwn(member) and L.BAR.PUT_BACK_TIP or L.BAR.OWN_TIP):format(L.BAR.NAMES[member.id]) or nil end, "above")
end

-- Drawing ---------------------------------------------------------------------------------------------
local function SetChip(one, x, width)
    one.chip.x, one.chip.width = x, width
    one.chip:ClearAllPoints()
    one.chip:SetPoint("LEFT", x, 0)
    one.chip:SetWidth(width)
end

local function DrawOne(one)
    local window, member, below = one.window, one.member, deck.Below()
    one:SetShown(below > 0)
    if window.grip then
        window.grip:ClearAllPoints()
        window.grip:SetPoint("BOTTOMRIGHT", below > 0 and one or window, "BOTTOMRIGHT", -2, below > 0 and 3 or 2)
        window.grip:SetFrameLevel(window:GetFrameLevel() + 41)
    end
    for index, ring in ipairs(window.rings) do ring:SetPoint("BOTTOMRIGHT", index * 2, -index * 2 - 1 - below) end
    if below == 0 then return end
    -- Pictures alone when the names don't fit.
    local room, wide = member:Width() - EDGE - 52, 0
    for _, id in ipairs(deck.order) do
        local name = one.names[id]
        name:SetShown(name.member:Wanted() and (name.member.open or not name.member.Listed or name.member:Listed()))
        if name:IsShown() then
            name.label:SetText(L.BAR.NAMES[id])
            name.wide = 27 + math.ceil(theme.TextWidth(name.label)) + 9
            wide = wide + name.wide + SPACE
        end
    end
    local bare, x, lit = wide > room, EDGE, nil
    for _, id in ipairs(deck.order) do
        local name = one.names[id]
        if name:IsShown() then
            local here = name.member == member
            name.here = here
            local on = here and not (member.Away and member:Away())
            local elsewhere = name.member.open and not here
            name.icon:SetPoint("LEFT", bare and 9 or 8, 0)
            name.label:SetShown(not bare)
            name:SetWidth(bare and 32 or name.wide)
            name:ClearAllPoints()
            name:SetPoint("LEFT", x, 0)
            theme.Tint(name.icon, (on or elsewhere) and "accent" or "headerMuted")
            theme.Ink(name.label, (on or elsewhere) and "accent" or "headerText")
            name.line:SetShown(elsewhere)
            if on then lit = name end
            name.x = x
            x = x + name:GetWidth() + SPACE
        end
    end
    one.chip:SetShown(lit ~= nil)
    if lit then
        if one.chip.x ~= lit.x or one.chip.width ~= lit:GetWidth() then
            ui.StopAnimation(one.chip)
            SetChip(one, lit.x, lit:GetWidth())
        end
    else
        ui.StopAnimation(one.chip)
    end
    local own = deck.IsOwn(member)
    if one.own.is ~= own then
        one.own.is = own
        one.own.icon:SetTexture(theme.MEDIA .. (own and "IconPutBack" or "IconPopOut"))
    end
end

function bar.Draw()
    for _, one in pairs(bars) do if one.member.open then DrawOne(one) end end
    ns.panels.Rearm()
end
bar.DrawOne = function(member) if bars[member.id] then DrawOne(bars[member.id]) end end

-- One panel has made way for another in the same spot: the light slides over from there.
function bar.Slide(old, new)
    local from, to = bars[old.id], bars[new.id]
    if not from or not to or not from.chip:IsShown() or not from.chip.x then return end
    DrawOne(to)
    if not to.chip:IsShown() then return end
    local x, width, toX, toWidth = from.chip.x, from.chip.width, to.chip.x, to.chip.width
    ui.Animate(to.chip, 0.24, function(part) SetChip(to, x + (toX - x) * part, width + (toWidth - width) * part) end)
end

ns.On("ThemeChanged", function() ns.Soon("bar", 0.05, bar.Draw) end)
