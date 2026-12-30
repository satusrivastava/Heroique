local _, ns = ...

-- Three pages of the Social window: your friends, the people you ignore, and who.
local theme, ui, L, kit, panels, social = ns.theme, ns.ui, ns.L, ns.kit, ns.panels, ns.social
local W = L.PANELS.SOCIAL
local C_FriendList, C_BattleNet = C_FriendList or {}, C_BattleNet or {}

local DOTS = { online = "panelGood", away = "accent", busy = "panelBad", offline = nil }

local function Connected() return BNFeaturesEnabledAndConnected ~= nil and BNFeaturesEnabledAndConnected() and true or false end

local function InkName(label, item)
    if item.request then return theme.Ink(label, "accent") end
    kit.InkClass(label, item.file, not item.online)
end

-- Friends ------------------------------------------------------------------------------------------------
-- Two lists in one: friends by character name, on your realm, and Battle.net friends. Real names from Battle.net are only ever
-- shown, never compared or saved: the game hands them out scrambled. So the search looks at BattleTags and character names.
local friends = social.Page("friends", {})
local side, main, chosen
local now, says, note, ask, status, buttons = nil, nil, nil, nil, nil, {}
local items, online, total = {}, 0, 0

local function Status(afk, dnd) return dnd and "busy" or afk and "away" or "online" end

local function ReadFriends()
    wipe(items)
    online, total = 0, 0
    for index = 1, C_FriendList.GetNumFriends() or 0 do
        local info = C_FriendList.GetFriendInfoByIndex(index)
        if info and info.name then
            total = total + 1
            if info.connected then online = online + 1 end
            items[#items + 1] = { id = "w" .. info.name, name = social.Short(info.name), full = info.name, online = info.connected,
                status = info.connected and Status(info.afk, info.dnd) or "offline", level = info.connected and info.level or nil,
                class = info.className, file = kit.ClassFile(info.className), zone = info.connected and info.area or nil, note = info.notes or "",
                near = info.connected, find = info.name }
        end
    end
    for index = 1, Connected() and BNGetNumFriends() or 0 do
        local info = C_BattleNet.GetFriendAccountInfo and C_BattleNet.GetFriendAccountInfo(index)
        if info then
            local game = info.gameAccountInfo or {}
            local here = game.isOnline and game.clientProgram == (BNET_CLIENT_WOW or "WoW") and game.wowProjectID == WOW_PROJECT_ID
            local near = here and CanGroupWithAccount ~= nil and CanGroupWithAccount(info.bnetAccountID)
            local character = here and game.characterName ~= "" and game.characterName or nil
            total = total + 1
            if game.isOnline then online = online + 1 end
            items[#items + 1] = { id = "b" .. info.bnetAccountID, bn = info.bnetAccountID, game = game, account = info.accountName or info.battleTag or UNKNOWN,
                name = character or info.battleTag and info.battleTag:match("^[^#]+") or "", character = character, tag = info.battleTag,
                online = game.isOnline, status = game.isOnline and Status(info.isAFK or game.isGameAFK, info.isDND or game.isGameBusy) or "offline",
                level = here and tonumber(game.characterLevel) or nil, class = here and game.className or nil,
                file = here and kit.ClassFile(game.className) or nil, near = near or false,
                zone = game.isOnline and (near and game.areaName ~= "" and game.areaName or game.richPresence ~= "" and game.richPresence or W.IN_APP) or nil,
                note = info.note or "", says = info.customMessage ~= "" and info.customMessage or nil, last = info.lastOnlineTime,
                find = (info.battleTag or "") .. " " .. (character or "") }
        end
    end
end

-- Someone on both lists who's playing on your realm shows once, with your Battle.net friends.
local function Merge()
    local here = {}
    for _, item in ipairs(items) do
        if item.bn and item.near and item.character and (not item.game.realmName or item.game.realmName == "" or item.game.realmName == GetRealmName()) then
            here[item.character] = true
        end
    end
    for index = #items, 1, -1 do
        local item = items[index]
        if not item.bn and item.online and here[item.name] then
            table.remove(items, index)
            online, total = online - 1, total - 1
        end
    end
end

-- WoW friends and Battle.net friends apart: who's online first, then everyone else in a part of its own.
local function FriendGroups()
    local words, requests, wow, bnet = side.search.words, {}, { on = {}, off = {} }, { on = {}, off = {} }
    for index = 1, Connected() and BNGetNumFriendInvites() or 0 do
        local id, name = BNGetFriendInviteInfo(index)
        if id and words == "" then requests[#requests + 1] = { id = "r" .. id, invite = id, request = true, account = name or UNKNOWN, name = "", status = "online" } end
    end
    for _, item in ipairs(items) do
        if words == "" or kit.Matches(item.find .. " " .. (item.zone or "") .. " " .. (item.class or "") .. " " .. item.note, words) then
            local part = item.bn and bnet or wow
            local list = item.online and part.on or part.off
            list[#list + 1] = item
        end
    end
    local groups = {}
    if words == "" then
        groups[1] = { id = "me", items = { { id = "me", pin = W.YOU:format(social.Me()), name = "", status = Status(UnitIsAFK("player"), UnitIsDND("player")) } } }
    end
    groups[#groups + 1] = { id = "requests", title = W.REQUESTS, items = requests }
    for _, part in ipairs({ { "wow", W.WOW_FRIENDS, wow }, { "bnet", W.BNET_FRIENDS, bnet } }) do
        local id, title, list = part[1], part[2], part[3]
        local all = #list.on + #list.off
        groups[#groups + 1] = { id = id, title = title, items = list.on, head = all > 0, count = L.OF:format(#list.on, all) }
        groups[#groups + 1] = { id = id .. "Offline", title = W.OFFLINE, items = list.off, under = id, shut = true }
    end
    return groups
end

local function FindFriend(id)
    for _, group in ipairs(side.table.groups) do for _, item in ipairs(group.items) do if item.id == id then return item end end end
    for _, item in ipairs(items) do if item.id == id then return item end end
end

local function CanInvite(item)
    if not item.online or not item.near then return false end
    return not IsInGroup() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end
local function InviteFriend(item)
    if not CanInvite(item) then return end
    if not item.bn then return social.Invite(item.full) end
    if FriendsFrame_InviteOrRequestToJoin and item.game.playerGuid then
        FriendsFrame_InviteOrRequestToJoin(item.game.playerGuid, item.game.gameAccountID)
    elseif C_BattleNet.InviteFriend then
        C_BattleNet.InviteFriend(item.game.gameAccountID)
    end
end
local function WhisperFriend(item)
    if not item.bn then return social.Whisper(item.full) end
    if ChatFrameUtil and ChatFrameUtil.SendBNetTell then ChatFrameUtil.SendBNetTell(item.account) elseif ChatFrame_SendBNetTell then ChatFrame_SendBNetTell(item.account) end
end

StaticPopupDialogs.HEROIQUE_REMOVE_FRIEND = {
    text = W.REMOVE_ASK, button1 = W.REMOVE, button2 = CANCEL, timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
    OnAccept = function(_, item)
        if item.bn then BNRemoveFriend(item.bn) else C_FriendList.RemoveFriend(item.full) end
    end,
}

local function AskRemove(item)
    local popup = StaticPopup_Show("HEROIQUE_REMOVE_FRIEND", item.bn and item.account or item.name)
    if popup then popup.data = item end
end

local function FriendMenu(item)
    if item.request then
        return { { text = item.account, header = true }, { text = W.ACCEPT, run = function() BNAcceptFriendInvite(item.invite) end },
            { text = W.DECLINE, run = function() BNDeclineFriendInvite(item.invite) end } }
    end
    return { { text = item.bn and item.account or item.name, header = true },
        { text = W.WHISPER, color = not (item.online or item.bn) and "muted" or nil, run = (item.online or item.bn) and function() WhisperFriend(item) end or nil },
        { text = W.INVITE, color = not CanInvite(item) and "muted" or nil, run = CanInvite(item) and function() InviteFriend(item) end or nil },
        { text = W.REMOVE_MORE, color = "panelBad", run = function() AskRemove(item) end } }
end

-- Your character's own, as others see it.
local function MyStatus() return Status(UnitIsAFK("player"), UnitIsDND("player")) end

-- The game keeps your Battle.net status to its own window, so this does what typing /afk or /dnd does: the first time turns it
-- on, the next one off. Your Battle.net friends see it too.
local function SetMyStatus(id)
    local mine = MyStatus()
    if id == mine then return end
    local kind = (id == "online" and mine or id) == "busy" and "DND" or "AFK"
    local Send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    Send("", kind)
    social.Refresh("friends", 0.4)
end

-- What's on the right.
local function DrawFriend()
    local item = FindFriend(chosen)
    if not item then chosen, item = "me", { id = "me", pin = true } end
    local me = item.id == "me"
    local request = item.request or false
    status.shown, ask.shown = me, me
    now.shown, note.shown, says.shown = not me, not me and not request, false
    if me then
        main:Head(social.Me(), W.FRIENDS_ONLINE:format(online, total), select(2, UnitClass("player")))
        local mine = MyStatus()
        for id, button in pairs(status.choices) do button:SetActive(id == mine) end
    elseif request then
        main:Head(item.account, W.REQUEST_LINE)
        now.title:SetText(W.REQUEST)
        now.rows = { { W.REQUEST_ABOUT, "" } }
    else
        local small = {}
        if item.bn and item.character then small[#small + 1] = item.character end
        if item.level and item.level > 0 then small[#small + 1] = L.LEVEL:format(item.level) .. (item.class and " " .. kit.ClassWords(item.class, item.online and item.file) or "") end
        if #small == 0 then small[1] = item.online and W.ONLINE or W.OFFLINE end
        main:Head(item.bn and item.account or item.name, table.concat(small, "  ·  "), not item.bn and item.file or nil, not item.online)
        now.title:SetText(W.NOW)
        now.rows = { { W.STATUS, W.STATES[item.status], item.status == "online" and "good" or item.status == "busy" and "bad" or nil } }
        local rows = now.rows
        if item.zone then rows[#rows + 1] = { item.bn and not item.near and W.PLAYING or W.ZONE, item.zone } end
        if item.bn and item.character and item.game.realmName and item.game.realmName ~= "" then rows[#rows + 1] = { W.REALM, item.game.realmName } end
        if item.tag then rows[#rows + 1] = { W.BATTLETAG, item.tag } end
        if not item.online and item.last and item.last > 0 then rows[#rows + 1] = { W.LAST_SEEN, W.AGO:format(social.Since(item.last)) } end
        says:Say(item.says)
        note.notes[1]:Fill(item.note, true)
        note.notes[1]:SetMaxLetters(item.bn and 127 or 48)
    end
    local friend = not me and not request
    buttons.whisper:SetShown(friend and (item.online or item.bn ~= nil))
    buttons.invite:SetShown(friend and item.online or false)
    buttons.invite:SetAlpha(friend and CanInvite(item) and 1 or 0.45)
    buttons.remove:SetShown(friend)
    buttons.accept:SetShown(request)
    buttons.decline:SetShown(request)
    main:Fit()
end

local function ChooseFriend(id)
    if chosen == id then return end
    chosen = id
    side.table:Pick(id)
    DrawFriend()
    main:Turn()
end

local function AddOne()
    ChooseFriend("me")
    social.Write(ask)
end

local function MyMenu()
    local list, mine = { { text = social.Me(), header = true } }, MyStatus()
    for _, id in ipairs({ "online", "away", "busy" }) do
        list[#list + 1] = { text = W.STATES[id], selected = id == mine, run = function() SetMyStatus(id) end }
    end
    list[#list + 1] = { text = W.ADD_FRIEND_MORE, run = AddOne }
    return list
end

-- What a row leaves out: the class, and whatever there's no room for.
local function FriendTip(t, item, seen)
    if item.id == "me" then
        t:Title(social.Me(), W.STATES[MyStatus()])
        return t:Text(W.YOU_TIP, "muted")
    elseif item.request then
        t:Title(item.account)
        t:Text(W.REQUEST_LINE)
        return t:Text(W.REQUEST_TIP, "muted")
    end
    if social.Shows(item.id, chosen) then return end
    t:Title(item.bn and item.account or item.name, W.STATES[item.status])
    local who = item.level and item.level > 0 and L.LEVEL:format(item.level) .. (item.class and " " .. kit.ClassWords(item.class, item.file) or "") or nil
    if item.character then t:Row(item.character, who or "") elseif who then t:Text(who) end
    if item.zone and not seen("zone") then t:Row(item.bn and not item.near and W.PLAYING or W.ZONE, item.zone) end
    if item.bn and item.character and item.game.realmName and item.game.realmName ~= "" then t:Row(W.REALM, item.game.realmName) end
    if not item.online and item.last and item.last > 0 then t:Row(W.LAST_SEEN, W.AGO:format(social.Since(item.last))) end
    if item.says then t:Text(item.says) end
    if item.note ~= "" and not seen("note") then t:Text(item.note) end
    t:Text(W.MORE_TIP, "muted")
end

local function FillFriends(keep)
    local groups = FriendGroups()
    -- Without a single note, the other columns get that room.
    local notes = false
    for _, item in ipairs(items) do notes = notes or item.note ~= "" end
    local column = side.table.columns[4]
    if (column.off or false) == notes then
        column.off = not notes
        if side.table.done then side.table:Resized() end
    end
    side.table:SetGroups(groups, keep)
    local found = false
    for _, group in ipairs(groups) do found = found or #group.items > 0 and group.id ~= "me" end
    side:Say(not found and (side.search.words ~= "" and L.NOTHING_FOUND or W.NO_FRIENDS) or nil)
end

function friends:Build(frame)
    side = social.Side(frame, W.SEARCH_FRIENDS, W.SEARCH_FRIENDS_TIP, function() FillFriends() end)
    side.table = kit.Table(side, "friendsList", {
        { id = "name", label = W.NAME, width = 120, grow = 2, text = function(item)
            if item.request then return item.account end
            if item.bn then return item.character and item.account .. " (" .. item.character .. ")" or item.account end
            return item.name
        end, sort = function(item)
            -- The game hides Battle.net names from addons, so those go by their BattleTag.
            return item.bn and item.tag or item.name
        end, ink = InkName },
        { id = "level", label = W.LEVEL, width = 30, right = true, down = true, text = function(item) return item.level and item.level > 0 and item.level or "" end,
            sort = function(item) return item.level end, ink = function(label, item) theme.Ink(label, item.online and "text" or "muted") end },
        { id = "zone", label = W.WHERE, width = 104, grow = 3, text = function(item)
            return item.zone or not item.online and item.last and item.last > 0 and W.AGO:format(social.Since(item.last)) or ""
        end, sort = function(item) return item.zone or item.last and item.last > 0 and time() - item.last or nil end },
        { id = "note", label = W.NOTE, width = 70, grow = 3, least = 470, text = function(item) return item.note end },
    }, function(item) return DOTS[item.status] end, function(item, button, row)
        ChooseFriend(item.id)
        social.Click(row, button, item.id == "me" and MyMenu() or FriendMenu(item))
    end)
    side.table.Tip = FriendTip
    side.add = social.Below(side, W.ADD_FRIEND, AddOne)

    main = social.Details(frame, side, "friends")
    status = main.stack:Add(kit.Card("status", W.YOUR_STATUS))
    status.choices = {}
    for index, id in ipairs({ "online", "away", "busy" }) do
        local button = ui.Button(status.inside, W.STATES[id], 60, function()
            SetMyStatus(id)
        end, true)
        status.choices[id] = button
        button.place = index - 1
    end
    function status:Measure(width)
        local wide = math.floor((width - 24 - 12) / 3)
        for _, button in pairs(self.choices) do
            button:SetPoint("TOPLEFT", 12 + button.place * (wide + 6), -self.top)
            button:SetWidth(wide)
        end
        return self.top + 26 + 12
    end
    ask = main.stack:Add(social.Ask("add", W.ADD_FRIEND, W.ADD_FRIEND_HINT, W.ADD_FRIEND_ABOUT, W.ADD, 60, function(text)
        local tag, realID
        if Connected() then tag, realID = (select(2, BNGetInfo())), (select(7, BNGetInfo())) end
        if tag and text:find("#", 1, true) or realID and text:find("@", 1, true) then BNSendFriendInvite(text, "") else C_FriendList.AddFriend(text) end
    end))
    now = main.stack:Add(social.Facts("now", W.NOW))
    says = main.stack:Add(kit.CopyCard("says", W.SAYS))
    note = main.stack:Add(social.Notes("note", W.NOTE, { { nil, W.NOTE_HINT, 48, function(text)
        local item = FindFriend(chosen)
        if not item then return end
        if item.bn then BNSetFriendNote(item.bn, text) else C_FriendList.SetFriendNotes(item.full, text) end
        item.note = text
        social.Refresh("friends", 0.2)
    end } }))
    local function With(run) return function(self)
        local item = FindFriend(chosen)
        if item then run(item, self) end
    end end
    buttons.whisper = main:Button(W.WHISPER, With(WhisperFriend))
    buttons.invite = main:Button(W.INVITE, With(InviteFriend))
    buttons.remove = main:Button(W.REMOVE_MORE, With(AskRemove))
    theme.Ink(buttons.remove.label, "panelBad")
    buttons.accept = main:Button(W.ACCEPT, With(function(item) BNAcceptFriendInvite(item.invite) end))
    buttons.decline = main:Button(W.DECLINE, With(function(item) BNDeclineFriendInvite(item.invite) end))
    chosen = "me"
    side.table.chosen = "me"
end

function friends:Resize()
    side.table.done = true
    side:Fit(main, 44)
    main:Fit()
end

function friends:Update()
    ReadFriends()
    Merge()
    FillFriends(true)
    DrawFriend()
end
function friends:Head() return W.TABS.friends, W.FRIENDS_ONLINE:format(online, total) end
function friends:Opened()
    if C_FriendList.ShowFriends then C_FriendList.ShowFriends() end -- asks the game for news
end
function friends:Closed() side.search:ClearFocus() end

for _, event in ipairs({ "FRIENDLIST_UPDATE", "BN_FRIEND_LIST_SIZE_CHANGED", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_INVITE_LIST_INITIALIZED", "BN_FRIEND_INVITE_ADDED",
    "BN_FRIEND_INVITE_REMOVED", "BN_CUSTOM_MESSAGE_CHANGED", "BN_CUSTOM_MESSAGE_LOADED", "BN_INFO_CHANGED", "BN_CONNECTED", "BN_DISCONNECTED", "PLAYER_FLAGS_CHANGED",
    "GROUP_ROSTER_UPDATE" }) do
    ns.On(event, function() social.Refresh("friends", 0.2) end)
end

-- Ignored ---------------------------------------------------------------------------------------------------
local ignore = social.Page("ignore", {})
local ignored = {}

local function Forgive(item)
    if item.block then BNSetBlocked(item.block, false) else C_FriendList.DelIgnore(item.name) end
end

function ignore:Build(frame)
    self.side = social.Side(frame, W.SEARCH_NAMES, nil, function() self:Fill() end)
    self.side.table = kit.Table(self.side, "ignoredList", { { id = "name", label = W.NAME, width = 120, grow = 1, text = function(item) return item.name end,
        sort = function(item) return item.plain end, ink = function(label) theme.Ink(label, "text") end } }, nil, function(item, button, row)
        self.chosen = item.id
        self.side.table:Pick(item.id)
        self:Draw()
        social.Click(row, button, { { text = item.name, header = true }, { text = W.STOP_IGNORING, run = function() Forgive(item) end } }, self.main)
    end)
    self.main = social.Details(frame, self.side, "ignored")
    self.add = self.main.stack:Add(social.Ask("add", W.IGNORE_SOMEONE, W.IGNORE_HINT, W.IGNORE_ABOUT, W.IGNORE, 48, function(text) C_FriendList.AddIgnore(text) end))
    self.stop = self.main:Button(W.STOP_IGNORING, function()
        for _, item in ipairs(ignored) do if item.id == self.chosen then Forgive(item) end end
    end)
    social.Below(self.side, W.IGNORE_SOMEONE, function() social.Write(self.add) end)
end
function ignore:Resize()
    self.side:Fit(self.main, 44)
    self.main:Fit()
end
function ignore:Fill(keep)
    local found, words = {}, self.side.search.words
    for _, item in ipairs(ignored) do if words == "" or item.plain and kit.Matches(item.plain, words) then found[#found + 1] = item end end
    self.side.table:SetGroups({ { id = "all", items = found } }, keep)
    self.side:Say(#ignored == 0 and W.NOBODY_IGNORED or #found == 0 and L.NOTHING_FOUND or nil)
end
function ignore:Draw()
    local one
    for _, item in ipairs(ignored) do if item.id == self.chosen then one = item end end
    self.main:Head(one and one.name or W.IGNORED_HEAD, one and W.IGNORED_LINE or W.IGNORED_PICK)
    self.stop:SetShown(one ~= nil)
    self.main:Fit()
end
function ignore:Update()
    wipe(ignored)
    for index = 1, C_FriendList.GetNumIgnores() or 0 do
        local name = C_FriendList.GetIgnoreName(index)
        if name and name ~= UNKNOWN then ignored[#ignored + 1] = { id = "i" .. name, name = name, plain = name } end
    end
    for index = 1, BNGetNumBlocked and Connected() and BNGetNumBlocked() or 0 do
        local id, name = BNGetBlockedInfo(index)
        if id then ignored[#ignored + 1] = { id = "b" .. id, name = name or UNKNOWN, block = id } end
    end
    self:Fill(true)
    self:Draw()
end
function ignore:Head() return W.TABS.ignore, W.IGNORED_COUNT:format(#ignored) end
function ignore:Closed() self.side.search:ClearFocus() end
for _, event in ipairs({ "IGNORELIST_UPDATE", "BN_BLOCK_LIST_UPDATED" }) do ns.On(event, function() social.Refresh("ignore", 0.1) end) end

-- Who ---------------------------------------------------------------------------------------------------------
local who = social.Page("who", {})
local people, count = {}, 0

-- The game only looks people up when you press a key or a button for it, and answers once every few seconds.
local function Ask(text)
    text = strtrim(text or "")
    who.asked = GetTime()
    if Enum and Enum.SocialWhoOrigin then C_FriendList.SendWho(text, Enum.SocialWhoOrigin.Social) else C_FriendList.SendWho(text) end
    who:Draw()
    C_Timer.After(6, function() if who.asked and GetTime() - who.asked > 5 then who.asked = nil social.Refresh("who") end end)
end

local function IsFriend(item) return C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo(item.full) ~= nil end
local function PersonMenu(item)
    local friend = IsFriend(item)
    return { { text = item.name, header = true }, { text = W.WHISPER, run = function() social.Whisper(item.full) end },
        { text = W.INVITE, run = function() social.Invite(item.full) end },
        { text = W.ADD_AS_FRIEND, color = friend and "muted" or nil, run = not friend and function() C_FriendList.AddFriend(item.full) end or nil },
        { text = W.IGNORE, run = function() C_FriendList.AddIgnore(item.full) end } }
end

function who:Build(frame)
    self.side = social.Side(frame, W.WHO_HINT, W.WHO_TIP, function() end)
    local box = self.side.search
    -- This box asks the game instead of narrowing the list, so it waits for Enter.
    function box:Changed()
        self.words = ""
        self.clear:SetShown(self:GetText() ~= "")
    end
    box:SetMaxLetters(120)
    self.go = ui.Button(self.side, W.SEARCH, 70, function()
        Ask(box:GetText())
        box:ClearFocus()
    end)
    self.go:SetPoint("TOPRIGHT", -11, -10)
    box:SetPoint("TOPRIGHT", self.go, "TOPLEFT", -6, 0)
    box:SetScript("OnEnterPressed", function(edit)
        Ask(edit:GetText())
        edit:ClearFocus()
    end)
    self.side.table = kit.Table(self.side, "whoList", {
        { id = "name", label = W.NAME, width = 100, grow = 2, text = function(item) return item.name end, ink = function(label, item) kit.InkClass(label, item.file) end },
        { id = "level", label = W.LEVEL, width = 30, right = true, down = true, text = function(item) return item.level end,
            ink = function(label) theme.Ink(label, "text") end },
        { id = "zone", label = W.WHERE, width = 90, grow = 2, text = function(item) return item.zone end },
        { id = "guild", label = W.GUILD, width = 80, grow = 2, least = 400, text = function(item) return item.guild end },
    }, nil, function(item, button, row)
        self.chosen = item.id
        self.side.table:Pick(item.id)
        self:Draw()
        social.Click(row, button, PersonMenu(item), self.main)
    end)
    self.side.table.Tip = function(t, item, seen)
        if social.Shows(item.id, self.chosen) then return end
        t:Title(item.name)
        t:Text(L.LEVEL:format(item.level) .. " " .. item.race .. " " .. kit.ClassWords(item.class, item.file))
        if item.zone ~= "" and not seen("zone") then t:Row(W.ZONE, item.zone) end
        if item.guild ~= "" and not seen("guild") then t:Row(W.GUILD, item.guild) end
        t:Text(W.MORE_TIP, "muted")
    end
    self.main = social.Details(frame, self.side, "who")
    self.facts = self.main.stack:Add(social.Facts("character", W.CHARACTER))
    self.help = self.main.stack:Add(social.Facts("help", W.WHO_HELP))
    self.help.rows = {}
    for index, line in ipairs(W.WHO_LINES) do self.help.rows[index] = { line[1], (line[2]:gsub("%%(%u+)", function(tag) return _G["WHO_TAG_" .. tag] or W.WHO_TAGS[tag] end)) } end
    -- Under the list, so it's there whichever side you look at.
    social.Below(self.side, W.WHO_NEAR, function()
        local text = WhoFrame_GetDefaultWhoCommand and WhoFrame_GetDefaultWhoCommand() or ""
        box:SetText(text)
        Ask(text)
    end, W.WHO_NEAR_TIP)
    local function With(run) return function(button)
        for _, item in ipairs(people) do if item.id == self.chosen then return run(item, button) end end
    end end
    self.one = {
        self.main:Button(W.WHISPER, With(function(item) social.Whisper(item.full) end), nil, 60),
        self.main:Button(W.INVITE, With(function(item) social.Invite(item.full) end), nil, 60),
        self.main:Button(W.ADD_AS_FRIEND, With(function(item) if not IsFriend(item) then C_FriendList.AddFriend(item.full) end end), nil, 60),
        self.main:Button(W.IGNORE, With(function(item) C_FriendList.AddIgnore(item.full) end), nil, 60),
    }
end
function who:Resize()
    self.go:FitText(60)
    self.side:Fit(self.main, 44)
    self.main:Fit()
end
function who:Draw()
    local one
    for _, item in ipairs(people) do if item.id == self.chosen then one = item end end
    if one then
        self.main:Head(one.name, L.LEVEL:format(one.level) .. " " .. one.race .. " " .. kit.ClassWords(one.class, one.file), one.file)
        self.facts.rows = { { W.ZONE, one.zone }, { W.GUILD, one.guild ~= "" and one.guild or W.NO_GUILD } }
    else
        self.main:Head(W.TABS.who, W.WHO_LINE)
    end
    self.facts.shown = one ~= nil
    for _, button in ipairs(self.one) do button:SetShown(one ~= nil) end
    self.one[3]:SetAlpha(one and IsFriend(one) and 0.45 or 1)
    self.side:Say(self.asked and #people == 0 and W.LOOKING or #people == 0 and (self.done and W.WHO_NOBODY or W.WHO_EMPTY) or nil)
    self.main:Fit()
end
function who:Update()
    wipe(people)
    local shown, all = C_FriendList.GetNumWhoResults()
    count = all or shown or 0
    for index = 1, shown or 0 do
        local info = C_FriendList.GetWhoInfo(index)
        if info and info.fullName then
            people[#people + 1] = { id = info.fullName, name = social.Short(info.fullName), full = info.fullName, level = info.level or 0, race = info.raceStr or "",
                class = info.classStr or "", file = info.filename, zone = info.area or "", guild = info.fullGuildName or "" }
        end
    end
    self.side.table:SetGroups({ { id = "all", items = people } }, true)
    self:Draw()
end
function who:Head() return W.TABS.who, #people > 0 and (count > #people and W.WHO_SOME:format(#people, count) or W.WHO_COUNT:format(count)) or W.WHO_LINE end
-- Answers come to this list, not to chat, while it's open.
function who:Opened() C_FriendList.SetWhoToUi(true) end
function who:Closed()
    C_FriendList.SetWhoToUi(false)
    self.side.search:ClearFocus()
end
ns.On("WHO_LIST_UPDATE", function()
    who.asked, who.done = nil, true
    if social.IsOn("who") then
        who.side.table.list.target = 0
        social.panel:Refresh(0.02)
    end
end)
