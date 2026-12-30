local _, ns = ...

-- Who's in the raid, and everything you can do with them. The page's right side and the right-click menu both show the list
-- from roster.Actions, so neither has something the other lacks.
local L, api, kit, social = ns.L, ns.api, ns.kit, ns.social
local W = L.PANELS.SOCIAL
local C_PartyInfo = C_PartyInfo or {}

local roster = { list = {}, counts = {} }
social.roster = roster
local MARK = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"

function roster.Leads() return UnitIsGroupLeader("player") end
function roster.Helps() return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") end

function roster.Read()
    local list, counts = roster.list, roster.counts
    wipe(list)
    for group = 1, 8 do counts[group] = 0 end
    if not IsInRaid() then return end
    for index = 1, GetNumGroupMembers() do
        local name, rank, group, level, class, file, zone, online, dead, role = GetRaidRosterInfo(index)
        if name then
            list[#list + 1] = { index = index, unit = "raid" .. index, full = name, name = social.Short(name), rank = rank or 0, group = group or 1, level = level or 0,
                class = class or "", file = file, zone = zone or "", online = online, dead = dead, role = role }
            counts[group or 1] = (counts[group or 1] or 0) + 1
        end
    end
    -- Who's in another zone than you. The raid list has its own name for where you are.
    local here, you = GetRealZoneText and GetRealZoneText() or "", nil
    for _, member in ipairs(list) do
        if not you and UnitIsUnit(member.unit, "player") then
            you = member
            if member.zone ~= "" then here = member.zone end
        end
    end
    for _, member in ipairs(list) do member.elsewhere = member ~= you and member.online and member.zone ~= "" and member.zone ~= here end
end

function roster.Find(full)
    for _, member in ipairs(roster.list) do if member.full == full then return member end end
end

-- Questions first: these can't be taken back with one more click.
local function Ask(which, text, button, run)
    StaticPopupDialogs[which] = { text = text, button1 = button, button2 = CANCEL, timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
        OnAccept = function(_, full) run(full) end }
end
Ask("HEROIQUE_RAID_LEADER", W.LEADER_ASK, W.MAKE_LEADER, function(full) C_PartyInfo.PromoteToLeader(full, true) end)
Ask("HEROIQUE_RAID_REMOVE", W.RAID_REMOVE_ASK, W.REMOVE, function(full) C_PartyInfo.UninviteUnit(full, nil, true) end)
Ask("HEROIQUE_RAID_LEAVE", W.LEAVE_ASK, W.LEAVE, function()
    local leave = C_PartyInfo.LeaveParty or LeaveParty
    if leave then leave() end
end)
local function Popup(which, member)
    local popup = StaticPopup_Show(which, member and member.name)
    if popup then popup.data = member and member.full end
end
function roster.Leave() Popup("HEROIQUE_RAID_LEAVE") end

-- What you can do with someone, in order. Only what your rank allows is in it.
-- { part, id, text, on (a tick), off (why it can't be done now), fight (it's off because of the fight), run or command (for the
-- game's own button), icon }
-- part: "do", "role", "move", "mark" or "remove".
function roster.Actions(member)
    local list = {}
    local full, me = member.full, UnitIsUnit(member.unit, "player")
    local leads, helps = roster.Leads(), roster.Helps()
    local fight = InCombatLockdown()
    local function Add(part, id, text, action)
        action.part, action.id, action.text = part, id, text
        -- What only the game's own button may do has to wait until the fight is over.
        if action.command and fight and not action.off then action.off, action.fight = W.IN_FIGHT, true end
        list[#list + 1] = action
    end
    -- The raid may have changed since the list was drawn, and with it everyone's number.
    local function Now(run) return function()
        roster.Read()
        local now = roster.Find(full)
        if now then run(now) end
    end end
    local gone = not member.online and W.IS_OFFLINE or nil
    local far = gone or not UnitIsVisible(member.unit) and W.TOO_FAR or nil
    if not me then
        Add("do", "whisper", W.WHISPER, { off = gone, run = function() social.Whisper(full) end })
        Add("do", "target", W.TARGET, { off = gone, command = (SLASH_TARGET_EXACT1 or "/targetexact") .. " " .. full })
        Add("do", "inspect", W.INSPECT, { off = far, run = Now(function(now) if InspectUnit then InspectUnit(now.unit) end end) })
        Add("do", "trade", W.TRADE, { off = far, run = Now(function(now) InitiateTrade(now.unit) end) })
        Add("do", "follow", W.FOLLOW, { off = far, run = function() FollowUnit(full, true) end })
        if not (C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo(full)) then
            Add("do", "friend", W.ADD_AS_FRIEND, { run = function() C_FriendList.AddFriend(full) end })
        end
        if CanGuildInvite and CanGuildInvite() and not (UnitIsInMyGuild and UnitIsInMyGuild(member.unit)) then
            Add("do", "guild", W.INVITE_GUILD, { off = gone, run = function()
                local invite = C_GuildInfo and C_GuildInfo.Invite or GuildInvite
                if invite then invite(full) end
            end })
        end
    end
    if leads and not me then
        local everyone = IsEveryoneAssistant and IsEveryoneAssistant()
        Add("role", "leader", W.MAKE_LEADER, { off = gone, run = function() Popup("HEROIQUE_RAID_LEADER", member) end })
        Add("role", "assistant", W.ASSISTANT, { on = member.rank > 0, off = everyone and W.ALL_ARE or nil, run = Now(function(now)
            if now.rank > 0 then C_PartyInfo.DemoteAssistant(full, true) else C_PartyInfo.PromoteToAssistant(full, true) end
        end) })
    end
    if helps then
        -- These two can only be set by the game's own commands (see panels.Secure).
        local tank, assist = member.role == "MAINTANK", member.role == "MAINASSIST"
        Add("role", "tank", W.ROLES.MAINTANK, { on = tank, command = (tank and (SLASH_MAINTANKOFF2 or "/maintankoff") or SLASH_MAINTANKON2 or "/maintank") .. " " .. full })
        Add("role", "main", W.ROLES.MAINASSIST, { on = assist, command = (assist and (SLASH_MAINASSISTOFF2 or "/mainassistoff") or SLASH_MAINASSISTON2 or "/mainassist") .. " " .. full })
    end
    local loot, looter = api.GetLoot()
    if leads and loot then
        local on = loot == "master" and looter == member.index
        -- Someone always hands it out, so it's given to another or switched off with the loot rule, never unticked here.
        Add("role", "looter", W.MASTER_LOOTER, { on = on, off = gone or on and W.LOOTER_STAYS or nil, run = function() api.SetLoot("master", full) end })
    end
    if helps then
        for group = 1, 8 do
            local here = member.group == group
            Add("move", "group" .. group, tostring(group), { on = here, off = not here and (roster.counts[group] or 0) >= 5 and W.GROUP_FULL_TIP or nil, tip = W.GROUP:format(group),
                run = Now(function(now) if now.group ~= group then SetRaidSubgroup(now.index, group) end end) })
        end
        local mark = GetRaidTargetIndex(member.unit)
        for index = 1, 8 do
            Add("mark", "mark" .. index, "", { on = mark == index, off = gone, icon = MARK .. index, tip = _G["RAID_TARGET_" .. index],
                run = Now(function(now) SetRaidTarget(now.unit, GetRaidTargetIndex(now.unit) == index and 0 or index) end) })
        end
    end
    if not me and (leads or helps and member.rank == 0) then
        Add("remove", "remove", W.RAID_REMOVE, { run = function() Popup("HEROIQUE_RAID_REMOVE", member) end })
    end
    return list
end

function roster.Mark(member)
    local mark = GetRaidTargetIndex(member.unit)
    return mark and MARK .. mark or nil
end

-- The same as a right-click menu.
function roster.Menu(member)
    local items = { { text = member.name, header = true }, most = 20 }
    local part, picks
    for _, action in ipairs(roster.Actions(member)) do
        local able = not action.off and not (action.on and action.part == "move")
        if action.part == "move" or action.part == "mark" then
            if part ~= action.part then
                picks = {}
                items[#items + 1] = { text = action.part == "move" and W.GROUP_LABEL or W.MARK, picks = picks, rule = action.part == "move" }
            end
            picks[#picks + 1] = { text = action.icon and "" or action.text, icon = action.icon, selected = action.on, run = able and action.run or nil }
        else
            items[#items + 1] = { text = action.text, selected = action.on, rule = part ~= nil and part ~= action.part, run = able and action.run or nil, note = action.fight and W.NOT_NOW or nil,
                color = action.part == "remove" and "panelBad" or not able and "muted" or nil,
                action = able and action.command and function() return "macro", action.command end or nil,
                after = function() social.Refresh("raid", 0.3) end }
        end
        part = action.part
    end
    return items
end

-- What someone said to the last ready check, for a little while after it ended ------------------------------------------
local results, resultsEnd = {}, nil
function roster.Ready(member)
    local now = GetReadyCheckStatus and GetReadyCheckStatus(member.unit)
    if now then
        results[member.full], resultsEnd = now, nil
        return now
    end
    return resultsEnd and GetTime() < resultsEnd and results[member.full] or nil
end
function roster.ReadyStarts()
    wipe(results)
    resultsEnd = nil
end
function roster.ReadyEnds(seconds) resultsEnd = GetTime() + seconds end
