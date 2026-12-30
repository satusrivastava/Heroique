local _, ns = ...

-- The right side of the raid page: the whole raid (what you can do with it, buffs, classes, your raid locks), or everything
-- about the one you picked.
local theme, ui, L, api, kit, panels, social, roster = ns.theme, ns.ui, ns.L, ns.api, ns.kit, ns.panels, ns.social, ns.social.roster
local W = L.PANELS.SOCIAL
local C_PartyInfo = C_PartyInfo or {}

local side = {}
social.raidSide = side
local main, remove
local manage, buffs, classes, saved -- the whole raid
local facts, parts = nil, {} -- one of them; a card for each part of roster.Actions

-- The whole raid ----------------------------------------------------------------------------------------------------
local LOOT = { { "free", "LOOT_FREE_FOR_ALL" }, { "round", "LOOT_ROUND_ROBIN" }, { "master", "LOOT_MASTER_LOOTER" }, { "group", "LOOT_GROUP_LOOT" }, { "need", "LOOT_NEED_BEFORE_GREED" } }
local function LootName(id) for _, rule in ipairs(LOOT) do if rule[1] == id then return _G[rule[2]] or W.LOOT_RULES[id] end end end
local function Quality(quality)
    local name, color = _G["ITEM_QUALITY" .. quality .. "_DESC"] or tostring(quality), ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return color and color.hex and not theme.lightCards and color.hex .. name .. "|r" or name
end

local function MakeManage()
    manage = main.stack:Add(kit.Card("manage", W.MANAGE))
    local inside = manage.inside
    -- Someone to invite: Enter or the button.
    manage.box = kit.Edit(inside, W.INVITE_HINT, "cardField")
    manage.box:SetMaxLetters(60)
    local function Invite()
        local name = strtrim(manage.box:GetText())
        manage.box:SetText("")
        manage.box:ClearFocus()
        if name ~= "" then social.Invite(name) end
    end
    manage.box:SetScript("OnEnterPressed", Invite)
    manage.invite = ui.Button(inside, W.INVITE, 60, Invite, true)
    manage.everyone = kit.Toggle(inside, W.ALL_ASSIST, function() C_PartyInfo.SetEveryoneIsAssistant(not IsEveryoneAssistant()) end)
    ui.Explain(manage.everyone, W.ALL_ASSIST, W.ALL_ASSIST_TIP, "above")
    manage.party = ui.Button(inside, W.TO_PARTY, 60, function()
        local convert = C_PartyInfo.ConvertToParty or ConvertToParty
        if convert then convert() end
    end, true)
    manage.leave = ui.Button(inside, W.LEAVE, 60, roster.Leave, true)
    manage.loot = theme.Label(inside, "Body", "cardMuted")
    manage.loot:SetText(W.LOOT)
    manage.rule = ui.Dropdown(inside, 100, function() return LootName((api.GetLoot())) end, function()
        local now, items = api.GetLoot(), {}
        for _, rule in ipairs(LOOT) do
            items[#items + 1] = { text = LootName(rule[1]), selected = rule[1] == now, run = function()
                api.SetLoot(rule[1], rule[1] == "master" and UnitName("player") or nil)
            end }
        end
        return items
    end)
    manage.quality = ui.Dropdown(inside, 80, function() return Quality(GetLootThreshold()) end, function()
        local items = {}
        for quality = 2, 4 do items[#items + 1] = { text = Quality(quality), selected = quality == GetLootThreshold(), run = function() SetLootThreshold(quality) end } end
        return items
    end)
    manage.rows = {}
    function manage:Measure(width)
        local y, room = self.top, width - 24
        if self.invite:IsShown() then
            self.invite:FitText(56)
            self.invite:SetPoint("TOPRIGHT", -12, -y)
            self.box:SetPoint("TOPLEFT", 12, -y)
            self.box:SetPoint("RIGHT", self.invite, "LEFT", -6, 0)
            y = y + 32
        end
        y = kit.Grid({ self.everyone, self.party, self.leave }, room, 12, y)
        if self.rule:IsShown() then
            local name = math.ceil(theme.TextWidth(self.loot)) + 12
            local wide = self.quality:IsShown() and math.floor((room - name - 6) * 0.42) or 0
            self.loot:SetPoint("TOPLEFT", 12, -y - 7)
            self.rule:SetPoint("TOPLEFT", 12 + name, -y)
            self.rule:SetWidth(room - name - (wide > 0 and wide + 6 or 0))
            self.quality:SetPoint("TOPRIGHT", -12, -y)
            self.quality:SetWidth(math.max(1, wide))
            self.rule:Refresh()
            self.quality:Refresh()
            y = y + 30
        end
        return kit.Pairs(self, self.rows, width, y) + (#self.rows > 0 and 6 or 4)
    end
end

local function DrawManage()
    local leads, helps = roster.Leads(), roster.Helps()
    local loot, looter = api.GetLoot()
    manage.title:SetText(helps and W.MANAGE or W.YOUR_RAID)
    manage.box:SetShown(helps)
    manage.invite:SetShown(helps)
    manage.everyone:SetShown(leads)
    manage.everyone:Set(IsEveryoneAssistant and IsEveryoneAssistant())
    manage.party:SetShown(leads and #roster.list <= 5)
    local picks = leads and loot ~= nil
    manage.loot:SetShown(picks)
    manage.rule:SetShown(picks)
    manage.quality:SetShown(picks and loot ~= "free")
    local rows = {}
    if loot and not picks then rows[1] = { W.LOOT, LootName(loot) .. (loot ~= "free" and ", " .. Quality(GetLootThreshold()) or "") } end
    if loot == "master" then
        for _, member in ipairs(roster.list) do if member.index == looter then rows[#rows + 1] = { W.MASTER_LOOTER, kit.ClassWords(member.name, member.file, true) } end end
    end
    manage.rows = rows
end

-- Buffs: how many have each, and who doesn't.
local function MakeBuffs()
    buffs = main.stack:Add(kit.Card("buffs", W.BUFFS, W.BUFFS_TIP))
    buffs.rows, buffs.lines, buffs.away = {}, {}, 0
    buffs.far = theme.Label(buffs.inside, "Small", "cardMuted")
    function buffs:Measure(width)
        local y, tall = self.top - 3, math.floor(20 * theme.TextScale())
        for index, row in ipairs(self.rows) do
            local line = self.lines[index]
            if not line then
                line = CreateFrame("Frame", nil, self.inside)
                line.name = theme.Label(line, "Body", "cardMuted")
                line.name:SetPoint("LEFT")
                line.count = theme.Label(line, "Body", "cardText", "RIGHT")
                line.count:SetPoint("RIGHT")
                line.who = theme.Label(line, "Small", "cardMuted", "RIGHT")
                line.who:SetPoint("RIGHT", line.count, "LEFT", -7, 0)
                self.lines[index] = line
                ui.Hover(line, function(t)
                    local now = line.row
                    t:Title(now.title, L.OF:format(now.have, now.need))
                    if #now.missing == 0 then return t:Text(W.ALL_HAVE) end
                    local names = {}
                    for n, member in ipairs(now.missing) do names[n] = kit.ClassWords(member.name, member.file) end
                    t:Text(W.WITHOUT:format(table.concat(names, ", ")))
                end, "above")
            end
            line.row = row
            line:SetPoint("TOPLEFT", 12, -y)
            line:SetSize(width - 24, tall)
            line.name:SetText(row.title)
            line.count:SetText(L.OF:format(row.have, row.need))
            theme.Ink(line.count, row.have == row.need and "good" or "bad")
            -- Their names as well, when those fit.
            local names = {}
            for n, member in ipairs(row.missing) do names[n] = member.name end
            line.who:SetText(table.concat(names, ", "))
            line.name:SetWidth(math.min(theme.TextWidth(line.name) + 2, width - 24 - theme.TextWidth(line.count) - 8))
            line.who:SetShown(#names > 0 and theme.TextWidth(line.name) + theme.TextWidth(line.count) + theme.TextWidth(line.who) + 20 <= width - 24)
            line:Show()
            y = y + tall
        end
        for index = #self.rows + 1, #self.lines do self.lines[index]:Hide() end
        self.far:SetShown(self.away > 0)
        if self.away > 0 then
            self.far:SetText(W.FAR:format(self.away))
            self.far:SetPoint("TOPLEFT", 12, -y - 4)
            y = y + math.floor(18 * theme.TextScale())
        end
        return y + 8
    end
end

local function ReadClasses()
    local counts, rows = {}, {}
    for _, member in ipairs(roster.list) do
        local row = counts[member.class]
        if not row then
            row = { name = member.class, file = member.file, on = 0 }
            counts[member.class] = row
            rows[#rows + 1] = row
        end
        row.on = row.on + 1
        row[#row + 1] = member.name
    end
    table.sort(rows, function(a, b) return a.on > b.on or a.on == b.on and a.name < b.name end)
    classes.classes = rows
end

local function ReadSaved()
    local rows = {}
    local function Add(name, reset) rows[#rows + 1] = { name, reset and reset > 0 and SecondsToTime(reset, true, nil, 2) or "" } end
    for index = 1, GetNumSavedInstances and GetNumSavedInstances() or 0 do
        local name, _, reset, _, locked, extended = GetSavedInstanceInfo(index)
        if name and (locked or extended) then Add(name, reset) end
    end
    for index = 1, GetNumSavedWorldBosses and GetNumSavedWorldBosses() or 0 do
        local name, _, reset = GetSavedWorldBossInfo(index)
        if name then Add(name, reset) end
    end
    if #rows == 0 then rows[1] = { W.NOT_SAVED, "" } end
    saved.rows = rows
end

-- One of them ---------------------------------------------------------------------------------------------------------
-- A card with a button for each action of one part. Buttons are made as they're needed and used again for the next person.
local function MakePart(id, title, tip)
    local card = main.stack:Add(kit.Card(id, title, tip))
    card.buttons = {}
    parts[id] = card
    local function Make(index)
        local button = kit.Toggle(card.inside, "", function(self)
            local action = self.action
            if action.command then
                if InCombatLockdown() and (action.fight or not action.off) then panels.Say(L.PANELS.FIGHT) end
            elseif not action.off and not (action.on and action.part == "move") then
                action.run()
                social.Refresh("raid", 0.3)
            end
        end)
        button.icon = theme.Texture(button, "ARTWORK")
        button.icon:SetSize(16, 16)
        button.icon:SetPoint("CENTER")
        button.Action = function()
            local action = button.action
            if action and action.command and not action.off then return "macro", action.command end
        end
        button.After = function() social.Refresh("raid", 0.3) end
        panels.Secure(button, true)
        ui.Hover(button, function(t)
            local action = button.action
            if not action.off and not action.tip then return end
            t:Title(action.tip or action.text)
            if action.off then t:Text(action.off) end
        end, "above")
        card.buttons[index] = button
        return button
    end
    function card:Take(list)
        for index, action in ipairs(list) do
            local button = self.buttons[index] or Make(index)
            button.action = action
            button.box:SetShown(id == "role" and action.on ~= nil)
            button:SetText(action.text)
            button.icon:SetTexture(action.icon)
            button.icon:SetShown(action.icon ~= nil)
            button:Set(action.on)
            button:SetAlpha(action.off and (action.fight or not action.on) and 0.45 or 1)
            button:Show()
        end
        for index = #list + 1, #self.buttons do self.buttons[index]:Hide() end
        self.shown = #list > 0
        local waiting = {}
        for _, action in ipairs(list) do if action.fight then waiting[#waiting + 1] = action.text end end
        self.waiting = #waiting > 0 and table.concat(waiting, ", ") or nil
    end
    -- In the title's line, so nothing moves under the mouse when a fight starts.
    function card:SayFight(width)
        self.note:SetText(self.waiting and W.FIGHT_NOTE:format(self.waiting) or "")
        if self.waiting and theme.TextWidth(self.note) + theme.TextWidth(self.title) + 50 > width then self.note:SetText(W.FIGHT_SHORT) end
    end
    function card:Measure(width)
        self:SayFight(width)
        return kit.Grid(self.buttons, width - 24, 12, self.top) + 6
    end
    return card
end

-- The groups and the raid marks: a line of eight each, with its name in front where there's room.
local function MakeMove()
    local card = MakePart("move", W.MOVE, W.MOVE_TIP)
    local names = { theme.Label(card.inside, "Body", "cardMuted"), theme.Label(card.inside, "Body", "cardMuted") }
    names[1]:SetText(W.GROUP_LABEL)
    names[2]:SetText(W.MARK)
    function card:Measure(width)
        local y, room = self.top, width - 24
        local left = math.ceil(math.max(theme.TextWidth(names[1]), theme.TextWidth(names[2]))) + 12
        if room - left < 210 then left = 0 end
        for line, name in ipairs(names) do
            local eight = {}
            for index = line * 8 - 7, line * 8 do eight[#eight + 1] = self.buttons[index] end
            name:SetShown(left > 0)
            name:SetPoint("TOPLEFT", 12, -y - 7)
            y = kit.Grid(eight, room - left, 12 + left, y, 8)
        end
        return y + 6
    end
end

local function DrawOne(member)
    local small = { L.LEVEL:format(member.level) .. " " .. kit.ClassWords(member.class, member.online and member.file) }
    small[2] = not member.online and W.OFFLINE or member.dead and W.DEAD or member.zone ~= "" and member.zone or nil
    if member.rank > 0 then small[#small + 1] = W.RANKS_IN_RAID[member.rank] end
    if W.ROLES[member.role or ""] then small[#small + 1] = W.ROLES[member.role] end
    main:Head(member.name, table.concat(small, "  ·  "), member.file, not member.online)
    local lists = { ["do"] = {}, role = {}, move = {}, remove = {} }
    for _, action in ipairs(roster.Actions(member)) do table.insert(lists[action.part == "mark" and "move" or action.part], action) end
    for id, card in pairs(parts) do card:Take(lists[id]) end
    remove.action = lists.remove[1]
    -- Without a rank there's little to press, so there's room for the plain facts.
    facts.shown = not roster.Helps()
    facts.rows = { { W.GROUP_LABEL, tostring(member.group) }, { W.STATUS, not member.online and W.OFFLINE or member.dead and W.DEAD or W.STATES.online,
        not member.online and "cardMuted" or member.dead and "bad" or "good" }, { W.ZONE, member.online and member.zone or "" }, { W.RANK, W.RANKS_IN_RAID[member.rank] } }
end

local function DrawRaid(inRaid)
    local away, dead, gone = 0, 0, 0
    local said, asked = { ready = 0, notready = 0, waiting = 0 }, false
    for _, member in ipairs(roster.list) do
        if not member.online then away = away + 1 elseif member.dead then dead = dead + 1 end
        if member.elsewhere then gone = gone + 1 end
        local answer = roster.Ready(member)
        if said[answer or ""] then said[answer], asked = said[answer] + 1, true end
    end
    local words = {}
    local function Say(text, count) if count > 0 then words[#words + 1] = text:format(count) end end
    if asked then
        Say(W.SAID.ready, said.ready)
        Say(W.SAID.notready, said.notready)
        Say(W.SAID.waiting, said.waiting)
    else
        Say(W.N_OFFLINE, away)
        Say(W.N_DEAD, dead)
        Say(W.N_ELSEWHERE, gone)
    end
    main:Head(inRaid and W.OVERVIEW or W.TABS.raid, not inRaid and W.NO_RAID_LINE or #words > 0 and table.concat(words, "  ·  ") or W.RAID_FINE)
    if inRaid then
        DrawManage()
        ReadClasses()
        buffs.rows, buffs.away = ns.raidBuffs.Read(roster.list)
    end
    ReadSaved()
end

-- member: who's picked, or nil for the whole raid.
function side.Draw(inRaid, member)
    local whole = member == nil
    remove.action = nil
    if whole then
        for _, card in pairs(parts) do card.shown = false end
        facts.shown = false
        DrawRaid(inRaid)
    else
        DrawOne(member)
    end
    manage.shown, classes.shown, saved.shown = whole and inRaid, whole and inRaid, whole
    buffs.shown = whole and inRaid and #buffs.rows > 0
    remove:SetShown(remove.action ~= nil)
    main:Fit()
end

function side.Build(frame, left)
    main = social.Details(frame, left, "raid")
    side.main = main
    MakeManage()
    MakeBuffs()
    classes = main.stack:Add(kit.ClassCard("classes", W.CLASSES, nil, function(t, class)
        t:Title(kit.ClassWords(class.name, class.file), class.on)
        t:Text(table.concat(class, ", "))
    end))
    saved = main.stack:Add(social.Facts("saved", W.SAVED_RAIDS, W.SAVED_RAIDS_TIP))
    MakePart("do", W.ACTIONS)
    MakePart("role", W.ROLE)
    MakeMove()
    facts = main.stack:Add(social.Facts("character", W.CHARACTER))
    -- As wide as the page and by itself at the bottom, away from the rest. It asks before anyone is removed.
    remove = main:Button(W.RAID_REMOVE, function(self) if self.action then self.action.run() end end, nil, 5000)
    theme.Ink(remove.label, "panelBad")
    return main
end
