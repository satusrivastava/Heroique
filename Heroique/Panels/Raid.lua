local _, ns = ...

-- The raid page of the Social window: the eight groups, who's ready and who isn't here. What's beside them is in RaidSide.lua,
-- and what you can do with someone in RaidMembers.lua.
local theme, ui, L, kit, panels, social, roster = ns.theme, ns.ui, ns.L, ns.kit, ns.panels, ns.social, ns.social.roster
local W = L.PANELS.SOCIAL
local C_PartyInfo = C_PartyInfo or {}

local page = social.Page("raid", {})
local grid, main
local groups, slots, raid = {}, {}, roster.list -- the eight boxes; a button per member; what's known about each
local boxes -- the group they're in, which folds and moves them
local IDS = { "group1", "group2", "group3", "group4", "group5", "group6", "group7", "group8", "away" }
local away -- the box with everyone who isn't here, its buttons in away.slots and the places they are in away.heads
local chosen -- a name, as places in the raid change

local READY = { ready = "Interface\\RaidFrame\\ReadyCheck-Ready", notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting" }
local LEADER, ASSISTANT = "Interface\\GroupFrame\\UI-Group-LeaderIcon", "Interface\\GroupFrame\\UI-Group-AssistantIcon"
local ROLES = { MAINTANK = "Interface\\GroupFrame\\UI-Group-MainTankIcon", MAINASSIST = "Interface\\GroupFrame\\UI-Group-MainAssistIcon" }

local function Chosen() return roster.Find(chosen) end

-- One member ------------------------------------------------------------------------------------------------
local moving -- the member you drag, and the name that follows the mouse
local ghost

local function Drop()
    local member, target = moving, nil
    moving = nil
    social.Refresh("raid", 0.3) -- for what happened in the meantime
    if ghost then ghost:Hide() end
    for _, card in ipairs(groups) do card.edge:Paint("border") end
    -- The raid may have changed while it was on the mouse, and with it everyone's place in the list.
    roster.Read()
    local name = member and member.full
    member = nil
    for _, one in ipairs(raid) do if one.full == name then member = one end end
    if not member then return end
    for _, slot in ipairs(slots) do if slot:IsVisible() and slot:IsMouseOver() then target = slot.member.full end end
    for _, one in ipairs(raid) do if one.full == target and one ~= member then target = one end end
    if type(target) ~= "table" then target = nil end
    if target and target.group ~= member.group then return SwapRaidSubgroup(member.index, target.index) end
    for number, card in ipairs(groups) do
        if card:IsMouseOver() and number ~= member.group then
            if card.count >= 5 then return panels.Say(W.GROUP_FULL) end
            return SetRaidSubgroup(member.index, number)
        end
    end
end

local function Drag(slot)
    if not roster.Helps() then return end
    moving = slot.member
    ui.HideTip()
    if not ghost then
        ghost = CreateFrame("Frame", nil, UIParent)
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetSize(110, 20)
        theme.Block(ghost, "active")
        theme.Border(ghost, "accent")
        ghost.name = theme.Label(ghost, "Body", "text", "CENTER")
        ghost.name:SetPoint("CENTER")
        ghost:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local scale = self:GetEffectiveScale()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale + 20, y / scale - 14)
            for number, card in ipairs(groups) do card.edge:Paint(moving and card:IsMouseOver() and number ~= moving.group and "accent" or "border") end
        end)
    end
    ghost:SetScale(ns.db.scale)
    ghost.name:SetText(moving.name)
    kit.InkClass(ghost.name, moving.file)
    ghost:Show()
end

local Draw
local function MakeSlot(list, index, parent)
    local slot = CreateFrame("Button", nil, parent)
    slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    slot:RegisterForDrag("LeftButton")
    slot.back = theme.Block(slot, "panelBottom")
    slot.edge = theme.Border(slot, "accent", 1, "OVERLAY")
    slot.sign = theme.Texture(slot, "ARTWORK")
    slot.sign:SetPoint("RIGHT", -3, 0)
    slot.role = theme.Texture(slot, "ARTWORK")
    slot.class = theme.Texture(slot, "ARTWORK") -- a line in the class's color
    slot.class:SetPoint("TOPLEFT")
    slot.class:SetPoint("BOTTOMLEFT")
    slot.class:SetWidth(3)
    slot.mark = theme.Texture(slot, "ARTWORK")
    slot.mark:SetPoint("LEFT", 8, 0)
    slot.state = theme.Label(slot, "Small", "muted", "RIGHT")
    slot.name = theme.Label(slot, "Body", "text")
    slot.group = theme.Label(slot, "Small", "muted", "RIGHT")
    slot.group:SetPoint("RIGHT", -6, 0)
    ui.Glow(slot, "accent", 0.12)
    ui.Hover(slot, function(t)
        local member = slot.member
        if not member or moving or social.Shows(member.full, chosen) then return end
        t:Title(member.name, W.STATES[member.online and "online" or "offline"])
        t:Text(L.LEVEL:format(member.level) .. " " .. kit.ClassWords(member.class, member.file))
        if member.online and member.zone ~= "" then t:Row(W.ZONE, member.zone) end
        if member.online and member.dead then t:Text(W.DEAD, "panelBad") end
        if member.rank > 0 then t:Text(member.rank == 2 and W.IS_LEADER or W.IS_ASSISTANT) end
        if member.role and W.ROLES[member.role] then t:Text(W.ROLES[member.role]) end
        local status = roster.Ready(member)
        if status and W.READY[status] then t:Text(W.READY[status], status == "ready" and "panelGood" or status == "notready" and "panelBad" or nil) end
        t:Text(roster.Helps() and W.DRAG_TIP or W.MORE_TIP, "muted")
    end)
    slot:SetScript("OnDragStart", Drag)
    slot:SetScript("OnDragStop", Drop)
    slot:SetScript("OnHide", function(self) if moving and moving == self.member then Drop() end end)
    slot:SetScript("OnClick", function(self, button)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        local again = social.Shows(self.member.full, chosen) and button == "LeftButton"
        chosen = not again and self.member.full or nil -- a second click goes back to the whole raid
        ui.HideTip()
        Draw()
        social.Click(self, button, roster.Menu(self.member), main)
    end)
    list[index] = slot
    return slot
end

-- The line in the class's color and the name, with room for what's right of it.
local function FillName(slot, member, left, right)
    slot.name:SetText(member.name)
    slot.name:SetPoint("LEFT", left, 0)
    slot.name:SetPoint("RIGHT", -right, 0)
    theme.Shrink(slot.name, slot:GetWidth() - left - right)
    kit.InkClass(slot.name, member.file, not member.online)
    local r, g, b = kit.ClassColor(member.file)
    slot.class:SetColorTexture(r or 0.6, g or 0.6, b or 0.6, member.online and not member.dead and 1 or 0.4)
    slot.name:SetAlpha(member.online and member.dead and 0.65 or 1)
    for _, edge in ipairs(slot.edge) do edge:SetShown(member.full == chosen) end
end

local function FillSlot(slot, member, height)
    slot.member = member
    local mark = roster.Mark(member)
    slot.mark:SetTexture(mark)
    slot.mark:SetShown(mark ~= nil)
    slot.mark:SetSize(height - 7, height - 7)
    local left, right = mark and height + 4 or 9, 4
    local status = roster.Ready(member)
    local sign = status and READY[status] or member.rank == 2 and LEADER or member.rank == 1 and not (IsEveryoneAssistant and IsEveryoneAssistant()) and ASSISTANT or nil
    slot.sign:SetTexture(sign)
    slot.sign:SetShown(sign ~= nil)
    slot.sign:SetSize(height - 5, height - 5)
    if sign then right = right + height - 3 end
    local role = ROLES[member.role]
    slot.role:SetTexture(role)
    slot.role:SetShown(role ~= nil)
    slot.role:SetSize(height - 6, height - 6)
    slot.role:SetPoint("RIGHT", -right, 0)
    if role then right = right + height - 4 end
    -- Dead is always said. Offline is when there's room: the name's grey as well.
    local state = not member.online and W.OFFLINE or member.dead and W.DEAD or nil
    slot.state:SetText(state or "")
    slot.name:SetText(member.name)
    local wide = state and math.ceil(theme.TextWidth(slot.state)) + 6 or 0
    local fits = state ~= nil and (member.online or left + theme.TextWidth(slot.name) + wide + right <= slot:GetWidth())
    slot.state:SetShown(fits)
    if fits then
        theme.Ink(slot.state, member.online and "panelBad" or "muted")
        slot.state:SetPoint("RIGHT", -right, 0)
        right = right + wide
    end
    FillName(slot, member, left, right)
end

-- The boxes -----------------------------------------------------------------------------------------------------
-- Who isn't here: offline, or in another zone than you. By where they are, most people first and those offline last.
local function Away()
    local places, byName = {}, {}
    for _, member in ipairs(raid) do
        local where = not member.online and W.OFFLINE or member.elsewhere and member.zone or nil
        if where then
            local place = byName[where]
            if not place then
                place = { name = where, offline = not member.online }
                byName[where] = place
                places[#places + 1] = place
            end
            place[#place + 1] = member
        end
    end
    table.sort(places, function(a, b)
        if a.offline ~= b.offline then return b.offline end
        if #a ~= #b then return #a > #b end
        return a.name < b.name
    end)
    return places
end

-- Fills the box in and returns how tall it has to be.
local function FillAway(wide, tall, top)
    local y, used, count = top, 0, 0
    local places = Away()
    for number, place in ipairs(places) do
        local head = away.heads[number]
        if not head then
            head = theme.Label(away.inside, "Small", "muted")
            away.heads[number] = head
        end
        head:SetPoint("TOPLEFT", 11, -y - 3)
        head:SetWidth(wide - 22)
        head:SetText(place.name)
        head:Show()
        y = y + math.floor(17 * theme.TextScale())
        table.sort(place, function(a, b)
            if a.group ~= b.group then return a.group < b.group end
            return a.name < b.name
        end)
        for _, member in ipairs(place) do
            used, count = used + 1, count + 1
            local slot = away.slots[used] or MakeSlot(away.slots, used, away.inside)
            slot.member = member
            slot:SetPoint("TOPLEFT", 5, -y)
            slot:SetSize(wide - 10, tall)
            slot.sign:Hide()
            slot.role:Hide()
            slot.mark:Hide()
            slot.state:Hide()
            slot.group:SetText(W.GROUP:format(member.group))
            slot.name:SetText(member.name)
            -- Shorter next to a long name.
            if theme.TextWidth(slot.name) + theme.TextWidth(slot.group) + 21 > wide - 10 then slot.group:SetText(W.GROUP_SHORT:format(member.group)) end
            FillName(slot, member, 9, math.ceil(theme.TextWidth(slot.group)) + 12)
            slot:Show()
            y = y + tall + 2
        end
        y = y + 4
    end
    for index = used + 1, #away.slots do away.slots[index]:Hide() end
    for index = #places + 1, #away.heads do away.heads[index]:Hide() end
    away.count = count
    away.none:SetShown(count == 0)
    return y + 1
end

-- Lays the boxes out in columns. A folded one lets those below it move up. glide: one was just folded, opened or moved.
local function LayGrid(glide)
    local width = grid:GetWidth() - ui.BarRoom(14)
    grid.content:SetWidth(width)
    local columns = math.max(2, math.min(4, math.floor((width + 8) / 128)))
    -- In whole pixels of the screen, so every box gets the same lines.
    local gap = theme.Snap(8)
    local wide = theme.Snap(math.floor((width - (columns - 1) * gap) / columns) - 0.5)
    local text = theme.TextScale()
    local tall, top = math.floor(20 * text), theme.Snap(24 * text)
    -- As tall as shows all of them at once: a little closer together when it's tight, with more room when there's some left.
    local rows = math.ceil((ns.db.notHere and 9 or 8) / columns)
    local close = math.floor(((grid:GetHeight() + gap) / rows - gap - top - 5) / 5 - 2)
    if close >= math.floor(17 * text) then tall = math.min(close, math.floor(25 * text)) end
    local height = theme.Snap(top + 5 * (tall + 2) + 5)
    for _, box in ipairs(groups) do box.count, box.needs = 0, height end
    local used = 0
    for index, member in ipairs(raid) do
        local box = groups[member.group]
        if box and box.count < 5 then
            local slot = slots[index] or MakeSlot(slots, index, box.inside)
            if slot:GetParent() ~= box.inside then slot:SetParent(box.inside) end
            slot:ClearAllPoints()
            slot:SetPoint("TOPLEFT", 5, -top - box.count * (tall + 2))
            slot:SetSize(wide - 10, tall)
            box.count = box.count + 1
            FillSlot(slot, member, tall)
            slot:Show()
            used = index
        end
    end
    for index = used + 1, #slots do slots[index]:Hide() end

    if ns.db.notHere then
        away.needs = math.max(height, theme.Snap(FillAway(wide, tall, top)))
    else
        away:Hide()
    end
    local ends, number = { 0, 0, 0, 0 }, 0
    for _, id in ipairs(boxes:Order(IDS)) do
        local box = boxes.boxes[id]
        if box ~= away or ns.db.notHere then
            number = number + 1
            local column, needs = (number - 1) % columns + 1, boxes:Mark(box) and top or box.needs
            box.head:SetHeight(top)
            box.head.icon:SetPoint("TOPRIGHT", -8, -math.floor((top - 8) / 2))
            box.many:SetText(box.count > 0 and box.count or "")
            box:SetAlpha(box.count > 0 and 1 or 0.55)
            boxes:Place(box, (column - 1) * (wide + gap), ends[column], wide, needs, glide)
            ends[column] = ends[column] + needs + gap
        end
    end
    kit.Reach(grid, math.max(unpack(ends)) - gap, glide)
end

-- number: a group's, or nothing for the box with everyone who isn't here.
local function MakeBox(id, title, tip, number)
    local box = CreateFrame("Frame", nil, grid.content)
    theme.Block(box, "field")
    box.edge = theme.Border(box, "border", 1, "OVERLAY")
    box.inside = CreateFrame("Frame", nil, box)
    box.inside:SetAllPoints()
    -- Folded, its tooltip says who's in it.
    local head = boxes:Dress(box, id, { title = title, tip = function()
        if not boxes:Folded(id) then return tip end
        local names = {}
        for _, member in ipairs(raid) do if member.group == number then names[#names + 1] = member.name end end
        for _, place in ipairs(number and {} or Away()) do names[#names + 1] = W.AWAY_LINE:format(place.name, #place) end
        return #names > 0 and table.concat(names, number and ", " or "\n") or tip
    end })
    theme.Tint(head.icon, "accent")
    box.name = theme.Label(head, "Small", "accent")
    box.name:SetPoint("LEFT", 9, 0)
    box.name:SetText(title)
    box.many = theme.Label(head, "NumberSmall", "muted", "RIGHT")
    box.many:SetPoint("RIGHT", -22, 0)
    box.count = 0
    return box
end

function Draw()
    local inRaid = IsInRaid()
    LayGrid()
    grid:SetShown(inRaid)
    page.none:SetShown(not inRaid)
    page.none:SetText(IsInGroup() and (roster.Leads() and W.PARTY_LEADER or W.PARTY) or W.NO_RAID)
    local member = Chosen()
    if not member then chosen = nil end
    page.side.ready:SetShown(inRaid and roster.Helps() and true or false)
    page.side.away:SetShown(inRaid)
    page.side.away:Refresh()
    page.side.convert:SetShown(not inRaid and IsInGroup() and roster.Leads() and true or false)
    social.raidSide.Draw(inRaid, member)
    panels.Rearm()
end

function page:Build(frame)
    local side = kit.Side(frame)
    self.side = side
    grid = ui.Scroll(side)
    grid:SetPoint("TOPLEFT", 14, -14)
    boxes = ui.BoxGroup("raidGroups", { scroll = grid, LayOut = function(glide) LayGrid(glide) end })
    for number = 1, 8 do groups[number] = MakeBox(IDS[number], W.GROUP:format(number), nil, number) end
    away = MakeBox("away", W.NOT_HERE, W.NOT_HERE_TIP)
    away.slots, away.heads = {}, {}
    away.none = theme.Label(away.inside, "Small", "muted", "CENTER")
    away.none:SetPoint("CENTER", 0, -8)
    away.none:SetText(W.ALL_HERE)
    side.away = ui.Check(side, W.NOT_HERE, function() return ns.db.notHere end, function(on)
        ns.db.notHere = on
        LayGrid()
        if on then
            away:SetAlpha(0)
            ui.Fade(away, true, 0.2, away.count > 0 and 1 or 0.55)
            grid:ScrollTo(grid.height)
        end
    end)
    side.away:SetPoint("BOTTOMLEFT", 14, 12)
    ui.Explain(side.away, W.NOT_HERE, W.NOT_HERE_TICK, "above")
    -- Under the groups, so they're there whichever side you look at.
    side.ready = ui.Button(side, W.READY_CHECK, 100, function() C_PartyInfo.DoReadyCheck() end)
    side.convert = ui.Button(side, W.CONVERT, 100, function()
        local convert = C_PartyInfo.ConvertToRaid or ConvertToRaid
        if convert then convert() end
    end)
    ui.Explain(side.convert, W.CONVERT, W.CONVERT_TIP, "above")
    for _, button in ipairs({ side.ready, side.convert }) do button:SetPoint("BOTTOMRIGHT", -14, 10) end
    self.none = theme.Label(side, "Body", "muted", "CENTER")
    self.none:SetWordWrap(true)
    self.none:SetSpacing(3)

    main = social.raidSide.Build(frame, side)
end

function page:Resize()
    social.panel:Halves(self.side, main)
    ui.PlaceScroll(grid, 46)
    self.side.ready:FitText(90)
    self.side.convert:FitText(90)
    self.none:SetPoint("LEFT", 40, 20)
    self.none:SetPoint("RIGHT", -40, 20)
    LayGrid()
    main:Fit()
end
function page:Update()
    roster.Read()
    Draw()
end
function page:Head() return W.TABS.raid, IsInRaid() and W.RAID_COUNT:format(#raid) or W.NO_RAID_LINE end
-- The game doesn't always say when someone goes to another zone, or comes near enough to see their buffs, so while you look at
-- the page it's checked now and then.
local function Look()
    if moving or not social.IsOn("raid") then return end
    for _, member in ipairs(raid) do
        local _, _, _, _, _, _, zone, online, dead = GetRaidRosterInfo(member.index)
        if (zone or "") ~= member.zone or online ~= member.online or dead ~= member.dead or online and not dead and ns.raidBuffs.Moved(member) then return social.Refresh("raid", 0) end
    end
end

function page:Opened()
    ns.raidBuffs.Changed() -- buffs aren't followed while the page is closed
    if RequestRaidInfo then RequestRaidInfo() end
    if not self.clock then self.clock = C_Timer.NewTicker(4, Look) end
end
function page:Closed()
    if self.clock then
        self.clock:Cancel()
        self.clock = nil
    end
    moving = nil
    if ghost then ghost:Hide() end
end

for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "UPDATE_INSTANCE_INFO", "READY_CHECK_CONFIRM", "UNIT_CONNECTION", "ZONE_CHANGED_NEW_AREA",
    "RAID_TARGET_UPDATE", "PARTY_LOOT_METHOD_CHANGED" }) do
    ns.On(event, function() if not moving then social.Refresh("raid", 0.1) end end)
end
-- A few of the buttons can't be used in a fight, and say so.
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do ns.On(event, function() if not moving then social.Refresh("raid", 0.1) end end) end
-- Buffs come and go all the time in a raid, so only whoever's changed is looked at again, once a second, while no one is picked.
ns.On("UNIT_AURA", function(unit)
    if not page.open or not social.IsOn("raid") or type(unit) ~= "string" or unit:sub(1, 4) ~= "raid" then return end
    local member = raid[tonumber(unit:sub(5)) or 0]
    if not member or member.unit ~= unit then return end
    ns.raidBuffs.Changed(member.full)
    if not chosen then ns.Soon("raidBuffs", 1, function() social.Refresh("raid", 0) end) end
end)
ns.On("READY_CHECK", function()
    roster.ReadyStarts()
    social.Refresh("raid", 0.1)
end)
ns.On("READY_CHECK_FINISHED", function()
    roster.ReadyEnds(10)
    social.Refresh("raid", 0.05)
    C_Timer.After(10.2, function() social.Refresh("raid") end)
end)
