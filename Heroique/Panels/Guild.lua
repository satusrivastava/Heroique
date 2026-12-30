local _, ns = ...

-- The guild page of the Social window: everyone in the guild, and the guild itself when nobody's picked.
local theme, ui, L, kit, panels, social = ns.theme, ns.ui, ns.L, ns.kit, ns.panels, ns.social
local W = L.PANELS.SOCIAL
local C_GuildInfo = C_GuildInfo or {}

local page = social.Page("guild", {})
local side, main, buttons = nil, nil, {}
local motd, count, info, events, facts, notes
local members, total, online = {}, 0, 0 -- the member tables are used again at each update
local chosen, arming = "guild", nil

-- Whether the guild key opens this page. The game has a setting for it: its classic guild window lives in this one, the newer
-- one is a window of its own.
function panels.GuildKey(on)
    local cvars = C_CVar or {}
    if on == nil then return (cvars.GetCVarBool or GetCVarBool)("useClassicGuildUI") and true or false end
    (cvars.SetCVar or SetCVar)("useClassicGuildUI", on and "1" or "0")
end

-- Reading ------------------------------------------------------------------------------------------------
local STATES = { [0] = "online", [1] = "away", [2] = "busy" }

local function Read()
    total, online = GetNumGuildMembers()
    total, online = total or 0, online or 0
    local shown = GetGuildRosterShowOffline() and total or online
    local found = 0
    for index = 1, shown do
        local full, rank, place, level, class, zone, note, officer, isOn, state, file, _, _, _, _, _, guid = GetGuildRosterInfo(index)
        if full then
            found = found + 1
            local member = members[found] or {}
            members[found] = member
            member.id, member.full, member.name, member.guid = guid or full, full, Ambiguate and Ambiguate(full, "guild") or full, guid
            member.rank, member.place, member.level, member.class, member.file = rank or "", place or 0, level or 0, class or "", file
            member.zone, member.note, member.officer = zone or "", note or "", officer or ""
            member.online, member.status = isOn and true or false, isOn and (STATES[state] or "online") or "offline"
            member.gone, member.hours = nil, nil
            if not isOn then
                local years, months, days, hours = GetGuildRosterLastOnline(index)
                member.gone, member.hours = social.Ago(years, months, days, hours), social.Hours(years, months, days, hours)
            end
        end
    end
    for index = #members, found + 1, -1 do members[index] = nil end
end

local function Chosen()
    for _, member in ipairs(members) do if member.id == chosen then return member end end
end

-- The game's own rules for who may do what to whom.
local function MayPromote(member)
    local mine = select(3, GetGuildInfo("player")) or 99
    return CanGuildPromote() and member.place > 1 and member.place > mine + 1
end
local function MayDemote(member)
    local mine = select(3, GetGuildInfo("player")) or 99
    return CanGuildDemote() and member.place >= 1 and member.place > mine and member.place ~= GuildControlGetNumRanks() - 1
end
local function MayRemove(member)
    local mine = select(3, GetGuildInfo("player")) or 99
    return CanGuildRemove() and member.place >= 1 and member.place > mine
end
local function IsMe(member) return member.name == social.Me() end
local function MayInvite(member)
    return member.online and not IsMe(member) and (not IsInGroup() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player"))
end

local function Menu(member)
    local talk = member.online and not IsMe(member)
    local friend = C_FriendList and C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo(member.name)
    return { { text = member.name, header = true },
        { text = W.WHISPER, color = not talk and "muted" or nil, run = talk and function() social.Whisper(member.full) end or nil },
        { text = W.INVITE, color = not MayInvite(member) and "muted" or nil, run = MayInvite(member) and function() social.Invite(member.full) end or nil },
        { text = W.ADD_AS_FRIEND, color = (friend or IsMe(member)) and "muted" or nil,
            run = not friend and not IsMe(member) and function() C_FriendList.AddFriend(member.full) end or nil } }
end

-- The right side ---------------------------------------------------------------------------------------------
local EVENTS = { invite = "GUILDEVENT_TYPE_INVITE", join = "GUILDEVENT_TYPE_JOIN", promote = "GUILDEVENT_TYPE_PROMOTE", demote = "GUILDEVENT_TYPE_DEMOTE",
    remove = "GUILDEVENT_TYPE_REMOVE", quit = "GUILDEVENT_TYPE_QUIT" }

-- What happened lately, newest first.
local function ReadEvents()
    wipe(events.rows)
    if not GetNumGuildEvents then return end
    for index = GetNumGuildEvents(), 1, -1 do
        local kind, first, second, rank, years, months, days, hours = GetGuildEventInfo(index)
        local text = EVENTS[kind] and _G[EVENTS[kind]]
        if text then
            -- The game's own sentence, which takes one name, two, or two and a rank.
            events.rows[#events.rows + 1] = { (text:format(first or UNKNOWN, second or UNKNOWN, rank or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")),
                social.Ago(years, months, days, hours) }
        end
        if #events.rows >= 12 then break end
    end
end

local function ReadClasses()
    local classes, list, high = {}, {}, 0
    local top = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    for _, member in ipairs(members) do
        if member.file then
            local class = classes[member.file]
            if not class then
                class = { file = member.file, name = member.class, all = 0, on = 0 }
                classes[member.file] = class
                list[#list + 1] = class
            end
            class.all = class.all + 1
            if member.online then class.on = class.on + 1 end
            if member.level >= top then high = high + 1 end
        end
    end
    table.sort(list, function(a, b) return a.all > b.all or a.all == b.all and a.name < b.name end)
    -- With offline members hidden the game only lists who's online, so there's no telling how many there are in all.
    if #members < total then for _, class in ipairs(list) do class.all = nil end end
    count.classes = list
    count.rows = { { W.ONLINE, L.OF:format(online, total) } }
    if #members == total then count.rows[2] = { W.AT_TOP:format(top), tostring(high) } end
end

local function Message()
    local message = C_GuildInfo.GetMOTD and C_GuildInfo.GetMOTD() or GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
    if message == "" then return W.NO_MOTD, true end
    return message
end

local function Draw()
    local member = Chosen()
    if not member then chosen = "guild" end
    if arming ~= chosen then arming = nil end
    side.table.chosen = chosen
    local guild, myRank = GetGuildInfo("player")
    local whole = member == nil
    motd.shown, count.shown, info.shown, events.shown = whole, whole, whole, whole
    facts.shown, notes.shown = not whole, not whole
    if whole then
        main:Head(guild or "", myRank and W.YOUR_RANK:format(myRank) or "")
        motd:Say(Message())
        ReadClasses()
        info:Say(C_GuildInfo.GetInfoText and C_GuildInfo.GetInfoText() or GetGuildInfoText and GetGuildInfoText() or "")
        ReadEvents()
        events.shown = #events.rows > 0
    else
        main:Head(member.name, L.LEVEL:format(member.level) .. " " .. kit.ClassWords(member.class, member.online and member.file) .. "  ·  " .. member.rank, member.file, not member.online)
        facts.rows = { { W.STATUS, W.STATES[member.status], member.status == "online" and "good" or member.status == "busy" and "bad" or nil } }
        if member.zone ~= "" then facts.rows[#facts.rows + 1] = { W.ZONE, member.zone } end
        if member.gone then facts.rows[#facts.rows + 1] = { W.LAST_SEEN, W.AGO:format(member.gone) } end
        facts.rows[#facts.rows + 1] = { W.RANK, member.rank }
        notes.notes[1]:Fill(member.note, CanEditPublicNote())
        local see = C_GuildInfo.CanViewOfficerNote and C_GuildInfo.CanViewOfficerNote()
        notes.notes[2].off = not see
        if see then notes.notes[2]:Fill(member.officer, C_GuildInfo.CanEditOfficerNote and C_GuildInfo.CanEditOfficerNote()) end
    end
    local armed = arming ~= nil
    buttons.add:SetShown(whole and CanGuildInvite() and true or false)
    buttons.motd:SetShown(whole and CanEditMOTD() and true or false)
    buttons.ranks:SetShown(whole and IsGuildLeader() and GuildFrameControlButton ~= nil and GuildFrameControlButton:IsVisible() or false)
    buttons.whisper:SetShown(not whole and not armed and member.online and not IsMe(member))
    buttons.invite:SetShown(not whole and not armed and member.online and not IsMe(member))
    buttons.invite:SetAlpha(member and MayInvite(member) and 1 or 0.45)
    buttons.promote:SetShown(not whole and not armed and MayPromote(member) and true or false)
    buttons.demote:SetShown(not whole and not armed and MayDemote(member) and true or false)
    buttons.remove:SetShown(not whole and not armed and MayRemove(member) and true or false)
    buttons.keep:SetShown(armed)
    buttons.sure:SetShown(armed)
    if armed then buttons.sure:SetText(W.GUILD_REMOVE_SURE:format(member.name)) end
    main:Fit()
end

local function Choose(id)
    if chosen == id then return end
    chosen = id
    side.table:Pick(id)
    Draw()
    main:Turn()
end

-- For the guild itself, at the top of the list.
local function GuildMenu()
    local list = { { text = (GetGuildInfo("player")) or "", header = true } }
    if CanGuildInvite() then list[2] = { text = W.GUILD_INVITE_MORE, run = function() StaticPopup_Show("ADD_GUILDMEMBER") end } end
    if CanEditMOTD() then list[#list + 1] = { text = W.CHANGE_MOTD_MORE, run = function() StaticPopup_Show("SET_GUILDMOTD") end } end
    local offline = GetGuildRosterShowOffline() and true or false
    list[#list + 1] = { text = W.SHOW_OFFLINE, selected = offline, run = function()
        SetGuildRosterShowOffline(not offline)
        social.panel:Refresh()
    end }
    return list
end

-- What a row leaves out: the class, and whatever there's no room for.
local function MemberTip(t, item, seen)
    if social.Shows(item.id, chosen) then return end
    if item.pin then
        t:Title(item.pin, W.GUILD_ONLINE:format(online, total))
        t:Text(Message())
        return t:Text(W.MORE_TIP, "muted")
    end
    t:Title(item.name, W.STATES[item.status])
    t:Text(L.LEVEL:format(item.level) .. " " .. kit.ClassWords(item.class, item.file))
    if not seen("rank") then t:Row(W.RANK, item.rank) end
    if item.gone then t:Row(W.LAST_SEEN, W.AGO:format(item.gone)) end
    if item.zone ~= "" and (item.gone or not seen("zone")) then t:Row(W.ZONE, item.zone) end
    if item.note ~= "" and not seen("note") then t:Row(W.NOTE, item.note) end
    if item.officer ~= "" then t:Row(W.OFFICER_NOTE, item.officer) end
    t:Text(W.MORE_TIP, "muted")
end

local function Fill(keep)
    local here, away, words = {}, {}, side.search.words
    for _, member in ipairs(members) do
        if words == "" or kit.Matches(member.name .. " " .. member.class .. " " .. member.rank .. " " .. member.zone .. " " .. member.note .. " " .. member.level, words) then
            local group = member.online and here or away
            group[#group + 1] = member
        end
    end
    local both = GetGuildRosterShowOffline()
    local groups = { { id = "online", title = both and W.ONLINE or nil, items = here }, { id = "offline", title = W.OFFLINE, items = away } }
    if words == "" then table.insert(groups, 1, { id = "me", items = { { id = "guild", pin = (GetGuildInfo("player")) or "", name = "" } } }) end
    side.table:SetGroups(groups, keep)
    side:Say(#here + #away == 0 and (words ~= "" and L.NOTHING_FOUND or W.LOADING_GUILD) or nil)
end

-- Building ----------------------------------------------------------------------------------------------------
local DOTS = { online = "panelGood", away = "accent", busy = "panelBad" }

-- A log: a sentence and, in small, how long ago.
local function BuildEvents()
    events = main.stack:Add(kit.Card("lately", W.LATELY, W.LATELY_TIP))
    events.rows, events.lines = {}, {}
    function events:Measure(width)
        local y = self.top - 2
        for index, data in ipairs(self.rows) do
            local line = self.lines[index]
            if not line then
                line = { words = theme.Label(self.inside, "Small", "cardText"), age = theme.Label(self.inside, "Small", "cardMuted", "RIGHT") }
                line.words:SetWordWrap(true)
                self.lines[index] = line
            end
            line.age:SetText(data[2])
            line.age:SetPoint("TOPRIGHT", -12, -y)
            line.words:SetText(data[1])
            line.words:SetPoint("TOPLEFT", 12, -y)
            line.words:SetWidth(width - 24 - theme.TextWidth(line.age) - 12)
            line.words:Show()
            line.age:Show()
            y = y + math.ceil(line.words:GetStringHeight()) + 6
        end
        for index = #self.rows + 1, #self.lines do
            self.lines[index].words:Hide()
            self.lines[index].age:Hide()
        end
        return y + 8
    end
end

local function SetNote(public)
    return function(text)
        local member = Chosen()
        if not member or not member.guid or not C_GuildInfo.SetNote then return end
        C_GuildInfo.SetNote(member.guid, text, public)
        if public then member.note = text else member.officer = text end
        side.table.list:Redraw()
    end
end

function page:Build(frame)
    self.outside = theme.Label(frame, "Body", "muted", "CENTER")
    self.outside:SetPoint("CENTER")
    self.outside:SetText(W.NO_GUILD_TEXT)
    self.inside = CreateFrame("Frame", nil, frame)
    self.inside:SetAllPoints()
    side = social.Side(self.inside, W.SEARCH_GUILD, W.SEARCH_GUILD_TIP, function() Fill() end)
    side.table = kit.Table(side, "guildList", {
        { id = "name", label = W.NAME, width = 96, grow = 1.5, text = function(item) return item.name end, ink = function(label, item) kit.InkClass(label, item.file, not item.online) end },
        { id = "level", label = W.LEVEL, width = 30, right = true, down = true, text = function(item) return item.level end,
            ink = function(label, item) theme.Ink(label, item.online and "text" or "muted") end },
        { id = "zone", label = W.WHERE, width = 90, grow = 2, text = function(item) return item.gone and W.AGO:format(item.gone) or item.zone end,
            sort = function(item) return item.hours or item.zone end },
        { id = "rank", label = W.RANK, width = 70, grow = 1, least = 400, text = function(item) return item.rank end, sort = function(item) return item.place end },
        { id = "note", label = W.NOTE, width = 70, grow = 2, least = 480, text = function(item) return item.note end },
    }, function(item) return DOTS[item.status] end, function(item, button, row)
        Choose(item.id)
        social.Click(row, button, item.pin and GuildMenu() or Menu(item))
    end)
    side.table.Tip = MemberTip
    side.offline = ui.Check(side, W.SHOW_OFFLINE, function() return GetGuildRosterShowOffline() end, function(on)
        SetGuildRosterShowOffline(on)
        social.panel:Refresh()
    end)
    side.offline:SetPoint("BOTTOMLEFT", 12, 9)

    main = social.Details(self.inside, side, "guild")
    motd = main.stack:Add(kit.CopyCard("motd", W.MOTD))
    count = main.stack:Add(kit.ClassCard("members", W.MEMBERS, function() return #members < total and W.MEMBERS_ON_TIP or W.MEMBERS_TIP end, function(t, class)
        if not class.all then return end
        t:Title(kit.ClassWords(class.name, class.file))
        t:Row(W.ONLINE, class.on)
        t:Row(W.IN_ALL, class.all)
    end))
    info = main.stack:Add(kit.CopyCard("about", W.ABOUT_GUILD))
    BuildEvents()
    facts = main.stack:Add(social.Facts("member", W.MEMBER))
    notes = main.stack:Add(social.Notes("notes", W.NOTES, { { W.PUBLIC_NOTE, W.NOTE_HINT, 31, SetNote(true) }, { W.OFFICER_NOTE, W.NOTE_HINT, 31, SetNote(false) } }))

    local function With(run) return function()
        local member = Chosen()
        if member then run(member) end
    end end
    buttons.add = main:Button(W.GUILD_INVITE, function() StaticPopup_Show("ADD_GUILDMEMBER") end)
    buttons.motd = main:Button(W.CHANGE_MOTD, function() StaticPopup_Show("SET_GUILDMOTD") end)
    buttons.ranks = main:Button(W.RANKS, function() end)
    buttons.whisper = main:Button(W.WHISPER, With(function(member) social.Whisper(member.full) end))
    buttons.invite = main:Button(W.INVITE, With(function(member) if MayInvite(member) then social.Invite(member.full) end end))
    -- Ranks and removing are for the game's own commands, one for each click (see panels.Secure).
    local function Command(button, slash, plain)
        button.Action = function()
            local member = Chosen()
            if member then return "macro", (_G[slash] or plain) .. " " .. member.full end
        end
        button.After = function()
            arming = nil
            social.Refresh("guild", 0.3)
        end
        panels.Secure(button)
    end
    buttons.promote = main:Button(W.PROMOTE, function() end)
    Command(buttons.promote, "SLASH_GUILD_PROMOTE1", "/gpromote")
    buttons.demote = main:Button(W.DEMOTE, function() end)
    Command(buttons.demote, "SLASH_GUILD_DEMOTE1", "/gdemote")
    buttons.remove = main:Button(W.REMOVE_MORE, function()
        arming = chosen
        Draw()
    end)
    buttons.keep = main:Button(W.KEEP, function()
        arming = nil
        Draw()
    end)
    buttons.sure = main:Button(W.REMOVE, function() end, W.GUILD_REMOVE_TIP)
    Command(buttons.sure, "SLASH_GUILD_UNINVITE1", "/gremove")
    -- The guild leader's window for ranks and rights is the game's own, opened by the game's own button.
    buttons.ranks:HookScript("OnEnter", function(self)
        if self.under or not GuildFrameControlButton or not GuildFrameControlButton:IsVisible() then return end
        self.under = true
        panels.Cover(self, GuildFrameControlButton)
        if not self.hooked then
            self.hooked = true
            GuildFrameControlButton:HookScript("OnLeave", function()
                if not self.under then return end
                self.under = nil
                panels.Uncover(GuildFrameControlButton)
            end)
        end
    end)
    side.table.chosen = chosen
end

-- That window normally opens beside the game's own, which is off the screen.
ns.On("Login", function()
    if not GuildControlPopupFrame then return end
    GuildControlPopupFrame:HookScript("OnShow", function(self)
        if not social.panel:IsOpen() then return end
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", social.panel.window, "TOPRIGHT", 6, 0)
        self:SetClampedToScreen(true)
    end)
end)

function page:Resize()
    side:Fit(main, 38)
    main:Fit()
end

function page:Update()
    local inside = IsInGuild()
    self.inside:SetShown(inside)
    self.outside:SetShown(not inside)
    if not inside then return end
    Read()
    side.offline:Refresh()
    Fill(true)
    Draw()
end

function page:Head()
    local guild = GetGuildInfo("player")
    if not IsInGuild() then return W.TABS.guild, "" end
    return guild or W.TABS.guild, W.GUILD_ONLINE:format(online, total)
end

function page:Opened()
    if not IsInGuild() then return end
    if C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end -- asks the game for news
    if QueryGuildEventLog then QueryGuildEventLog() end
end
function page:Closed()
    arming = nil
    side.search:ClearFocus()
end

for _, event in ipairs({ "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "GUILD_MOTD", "GUILD_EVENT_LOG_UPDATE", "GUILD_RANKS_UPDATE" }) do
    ns.On(event, function() social.Refresh("guild", 0.2) end)
end
