local _, ns = ...

-- The quest log: every quest you have on the left, all about the one you picked on the right.
--
-- Following a quest goes through the game's own functions, looked up at the moment you click. Questie puts its own in their
-- place, so what you tick here shows in Questie's list just as well.
local theme, ui, L, api, kit, panels, stats = ns.theme, ns.ui, ns.L, ns.api, ns.kit, ns.panels, ns.stats
local W = L.PANELS.QUESTS

local panel = panels.New({
    id = "quests", icon = "IconQuests", key = "TOGGLEQUESTLOG", stays = true, frames = { { "QuestLogFrame", "QuestLogFrameCloseButton" } },
    size = { 760, 560 }, least = { 600, 420 }, most = { 1100, 900 },
    folds = W.FOLDS, share = { 0.4, 250, 380, 340 },
})

-- Reading ----------------------------------------------------------------------------------------------
local quests, chosen = {}, nil -- your quests by place in the log; the ID of the one on the right
local folded = {} -- zones folded here; the game's own list stays open, as it can't read quests in a folded one
local search, side, list, main

local function Unfold()
    for index = 1, GetNumQuestLogEntries() do
        local _, _, _, header, collapsed = GetQuestLogTitle(index)
        if header and collapsed then return ExpandQuestHeader(0) end
    end
end

-- "Rethban Ore: 3/5" as a name and a count.
local function Split(text)
    local name, have, need = text:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
    if name then return name, tonumber(have), tonumber(need) end
    return text
end

local function Read()
    Unfold()
    wipe(quests)
    local zone = ""
    for index = 1, (GetNumQuestLogEntries()) do
        local title, level, tag, header, _, complete, _, id = GetQuestLogTitle(index)
        if header then
            zone = title or ""
        elseif title then
            local quest = { index = index, id = id and id ~= 0 and id or title, title = title, level = level or 0, tag = tag, zone = zone,
                failed = complete and complete < 0, done = complete and complete > 0, tracked = IsQuestWatched(index) and true or false }
            local goals = GetNumQuestLeaderBoards(index) or 0
            quest.goals = goals
            if goals > 0 and not quest.done then
                local met = 0
                for goal = 1, goals do if select(3, GetQuestLogLeaderBoard(goal, index)) then met = met + 1 end end
                quest.met = met
            end
            for member = 1, (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0) do
                if IsUnitOnQuest(index, "party" .. member) then quest.group = (quest.group or 0) + 1 end
            end
            quests[#quests + 1] = quest
        end
    end
end

local function Chosen()
    for _, quest in ipairs(quests) do if quest.id == chosen then return quest end end
end

local function Rows()
    local items, head = {}, nil
    for _, quest in ipairs(quests) do
        if search.words == "" or kit.Matches(quest.title .. " " .. quest.zone .. " " .. (quest.tag or ""), search.words) then
            if not head or head.title ~= quest.zone then
                head = { title = quest.zone, count = 0 }
                items[#items + 1] = head
            end
            head.count = head.count + 1
            if search.words ~= "" or not folded[quest.zone] then items[#items + 1] = quest end
        end
    end
    return items
end

local function LevelColor(level)
    local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    if color then return color.r, color.g, color.b end
    return 1, 0.82, 0
end

-- "60", "60+" for a group quest, "60D" and "60R" for a dungeon and a raid.
local function LevelText(quest)
    local mark = ""
    if quest.tag and quest.tag ~= "" then
        mark = quest.tag == (DUNGEON or LFG_TYPE_DUNGEON) and "D" or quest.tag == RAID and "R" or quest.tag == PVP and "P" or "+"
    end
    return quest.level .. mark
end

-- What you can do ----------------------------------------------------------------------------------------
local function Track(quest)
    if IsQuestWatched(quest.index) then
        if QUEST_WATCH_LIST and GetQuestIDFromLogIndex then
            local id = GetQuestIDFromLogIndex(quest.index)
            for index = #QUEST_WATCH_LIST, 1, -1 do if QUEST_WATCH_LIST[index].id == id then table.remove(QUEST_WATCH_LIST, index) end end
        end
        RemoveQuestWatch(quest.index)
    else
        if quest.goals == 0 then return panels.Say(QUEST_WATCH_NO_OBJECTIVES or W.NOTHING_TO_TRACK) end
        local most = MAX_WATCHABLE_QUESTS or 5
        if GetNumQuestWatches() >= most then return panels.Say(QUEST_WATCH_TOO_MANY and QUEST_WATCH_TOO_MANY:format(most) or W.TOO_MANY:format(most)) end
        if AutoQuestWatch_Insert then AutoQuestWatch_Insert(quest.index, QUEST_WATCH_NO_EXPIRE or -1) else AddQuestWatch(quest.index) end
    end
    -- The game's own list of tracked quests. In a fight it catches up by itself at the next change.
    if QuestWatch_Update and not InCombatLockdown() then QuestWatch_Update() end
    panel:Refresh()
end

local function CanShare(quest)
    SelectQuestLogEntry(quest.index)
    return GetQuestLogPushable() and IsInGroup()
end

local function Share(quest)
    if CanShare(quest) then QuestLogPushQuest() end
end

-- The game's own question, with the same words, before anything is given up.
local function Abandon(quest)
    SelectQuestLogEntry(quest.index)
    SetAbandonQuest()
    local items = GetAbandonQuestItems and GetAbandonQuestItems()
    if items then
        StaticPopup_Hide("ABANDON_QUEST")
        StaticPopup_Show("ABANDON_QUEST_WITH_ITEMS", GetAbandonQuestName(), items)
    else
        StaticPopup_Hide("ABANDON_QUEST_WITH_ITEMS")
        StaticPopup_Show("ABANDON_QUEST", GetAbandonQuestName())
    end
end

local function Menu(quest)
    local list = { { text = quest.title, header = true },
        { text = W.TRACK, selected = quest.tracked, run = function() Track(quest) end },
        { text = W.SHARE, color = not CanShare(quest) and "muted" or nil, run = CanShare(quest) and function() Share(quest) end or nil },
        { text = W.ABANDON_MORE, color = "panelBad", run = function() Abandon(quest) end } }
    if panel:IsFolded() then table.insert(list, 2, { text = W.READ, run = function() panel:Fold(false) end }) end
    return list
end

-- The list ------------------------------------------------------------------------------------------------
local function MakeRow(parent)
    local row = kit.Row(parent)
    kit.AddHead(row)
    row.level = theme.Label(row, "Number", "text", "RIGHT")
    row.level:SetPoint("LEFT", 8, 0)
    row.title = theme.Label(row, "Body", "text")
    row.title:SetMaxLines(1)
    row.star = theme.Icon(row, "IconStar", 11, "accent")
    row.star:SetPoint("RIGHT", -9, 0)
    row.state = theme.Label(row, "Small", "muted", "RIGHT")
    row.done = theme.Icon(row, "IconCheck", 12, "panelGood")
    ui.Hover(row, function(t)
        local quest = row.item
        if not quest or quest.count then return end
        -- The page beside the list already has everything about the picked quest, except who else is on it.
        local open = quest.id == chosen and not panel:IsFolded()
        if open and not quest.group then return end
        t:Title(quest.title, LevelText(quest))
        if not open and quest.tag and quest.tag ~= "" then t:Row(W.KIND, quest.tag) end
        if open then -- nothing to repeat
        elseif quest.done then
            t:Text(W.DONE_TIP, "panelGood")
        elseif quest.failed then
            t:Text(W.FAILED, "panelBad")
        else
            for goal = 1, quest.goals do
                local text, _, met = GetQuestLogLeaderBoard(goal, quest.index)
                if text and text ~= "" then
                    local name, have, need = Split(text)
                    t:Row(name, have and L.OF:format(have, need) or met and W.DONE or "", nil, met and "panelGood" or "text")
                end
            end
        end
        if quest.group then
            if not open then t:Rule() end
            local names = {}
            for member = 1, GetNumSubgroupMembers() do
                if IsUnitOnQuest(quest.index, "party" .. member) then names[#names + 1] = UnitName("party" .. member) end
            end
            t:Row(W.WITH_YOU, table.concat(names, ", "))
        end
        t:Text(W.ROW_TIP, "muted")
    end)
    return row
end

local function FillRow(row, item)
    local head = item.count ~= nil
    row:SetPicked(not head and item.id == chosen)
    for _, part in ipairs({ "level", "title", "star", "state", "done" }) do row[part]:SetShown(not head) end
    if head then return kit.FillHead(row, item.title, item.count, folded[item.title] and search.words == "") end
    kit.HideHead(row)
    local wide = math.floor(38 * theme.TextScale())
    row.level:SetWidth(wide)
    row.level:SetText(LevelText(item))
    theme.Shrink(row.level, wide)
    theme.InkColor(row.level, LevelColor(item.level))
    if item.id == chosen then kit.Lift(row.level) end
    row.title:SetText(item.title)
    row.title:SetPoint("LEFT", 8 + wide + 8, 0)
    theme.Ink(row.title, "text")
    local right = -10
    row.star:SetShown(item.tracked)
    if item.tracked then right = right - 17 end
    row.done:SetShown(item.done or false)
    row.state:SetText(item.failed and W.FAILED_SHORT or item.done and "" or item.met and L.OF:format(item.met, item.goals) or "")
    theme.Ink(row.state, item.failed and "panelBad" or "muted")
    if item.id == chosen then kit.Lift(row.state) end
    row.done:SetPoint("RIGHT", right, 0)
    row.state:SetPoint("RIGHT", right, 0)
    if item.group then row.state:SetText((row.state:GetText() or "") .. "  " .. theme.ColorCode("accent") .. "+" .. item.group .. "|r") end
    row.title:SetPoint("RIGHT", item.done and row.done or row.state, "LEFT", -6, 0)
end

-- The page on the right --------------------------------------------------------------------------------------
local stack, top, goals, story, prizes, buttons, empty

-- The game fills in names such as $N itself. What's left is only the blank lines at the ends.
local function Tidy(text) return text and strtrim(text) or "" end

local function DrawPrizes(quest)
    local sections = {}
    local function Section(title, count, info, kind)
        if count < 1 then return end
        local section = { title = title, items = {} }
        for index = 1, count do
            local name, icon, amount, quality, usable = info(index)
            section.items[index] = { name = name, icon = icon, amount = amount, quality = quality, usable = usable, kind = kind, index = index }
        end
        sections[#sections + 1] = section
    end
    local choices = GetNumQuestLogChoices() or 0
    Section(choices == 1 and W.YOU_GET or W.CHOOSE, choices, GetQuestLogChoiceInfo, "choice")
    Section(choices > 0 and W.YOU_ALSO_GET or W.YOU_GET, GetNumQuestLogRewards() or 0, GetQuestLogRewardInfo, "reward")
    prizes.sections = sections
    prizes.money = GetQuestLogRewardMoney() or 0
    -- Spells: what a quest teaches you or casts on you.
    prizes.spells = {}
    if C_QuestInfoSystem and C_QuestInfoSystem.GetQuestRewardSpells and type(quest.id) == "number" then
        for _, id in ipairs(C_QuestInfoSystem.GetQuestRewardSpells(quest.id) or {}) do
            local info = C_QuestInfoSystem.GetQuestRewardSpellInfo(quest.id, id)
            if info and info.texture then prizes.spells[#prizes.spells + 1] = { name = info.name, icon = info.texture, spell = id } end
        end
    end
    if #prizes.spells > 0 then sections[#sections + 1] = { title = W.YOU_LEARN, items = prizes.spells } end
    prizes.shown = #sections > 0 or prizes.money > 0
end

local function Draw()
    local quest = Chosen()
    stack:SetShown(quest ~= nil)
    top:SetShown(quest ~= nil)
    buttons:SetShown(quest ~= nil)
    empty:SetShown(quest == nil)
    if not quest then
        empty:SetText(#quests == 0 and W.NONE or W.PICK)
        return
    end
    SelectQuestLogEntry(quest.index)
    local text, summary = GetQuestLogQuestText()
    top.title:SetText(quest.title)
    local small = { L.LEVEL:format(quest.level) }
    if quest.tag and quest.tag ~= "" then small[#small + 1] = quest.tag end
    small[#small + 1] = quest.zone
    top.small:SetText(table.concat(small, "  ·  "))
    top.state:SetText(quest.failed and W.FAILED or quest.done and W.DONE_TIP or "")
    theme.Ink(top.state, quest.failed and "panelBad" or "panelGood")
    theme.Shrink(top.title, main:GetWidth() - 32)

    goals.summary = Tidy(summary)
    goals.rows = {}
    for goal = 1, GetNumQuestLeaderBoards(quest.index) do
        local line, _, met = GetQuestLogLeaderBoard(goal, quest.index)
        if line and line ~= "" then
            local name, have, need = Split(line)
            goals.rows[#goals.rows + 1] = { name = name, have = have, need = need, met = met }
        end
    end
    local money = GetQuestLogRequiredMoney() or 0
    if money > 0 then
        goals.rows[#goals.rows + 1] = { name = W.BRING_MONEY, text = api.Money(money), met = GetMoney() >= money }
    end
    goals.time = GetQuestLogTimeLeft()
    goals.shown = goals.summary ~= "" or #goals.rows > 0 or goals.time ~= nil
    story:Say(Tidy(text))
    DrawPrizes(quest)
    stack:LayOut()

    buttons.track:SetText(quest.tracked and W.UNTRACK or W.TRACK)
    buttons.track:FitText(84)
    buttons.track:SetActive(quest.tracked)
    local share = GetQuestLogPushable() and IsInGroup()
    buttons.share.off = not share
    buttons.share:SetAlpha(share and 1 or 0.45)
end

local function Choose(quest)
    if not quest or quest.id == chosen then return end
    chosen = quest.id
    ui.HideTip()
    list:Redraw()
    Draw()
    stack:Turn()
    top:SetAlpha(0)
    ui.Fade(top, true, 0.16)
end

local function Fill(keep)
    local items = Rows()
    list:SetItems(items, keep)
    side.none:SetShown(#items == 0 and #quests > 0)
    if not Chosen() then
        chosen = nil
        -- The first one in the log, as the game does.
        for _, item in ipairs(items) do
            if item.id then
                chosen = item.id
                break
            end
        end
        list:Redraw()
    end
    Draw()
end

-- Building it ------------------------------------------------------------------------------------------------
local function BuildGoals()
    goals = stack:Add(kit.TextCard("goals", W.GOALS))
    goals.lines = {}
    goals.shown = false -- until a quest is picked
    function goals:Measure(width)
        self.words:SetText(self.summary)
        self.words:SetWidth(width - 24)
        local y = self.top
        if self.summary ~= "" then y = y + math.ceil(self.words:GetStringHeight()) + 10 end
        local text = self.time and W.TIME_LEFT:format(SecondsToTime and SecondsToTime(self.time) or L.SECONDS:format(self.time))
        if not self.clock then self.clock = theme.Label(self.inside, "Body", "bad") end
        self.clock:SetText(text or "")
        self.clock:SetPoint("TOPLEFT", 12, -y)
        if text then y = y + math.floor(20 * theme.TextScale()) end
        local tall = math.floor(20 * theme.TextScale())
        for index, row in ipairs(self.rows) do
            local line = self.lines[index]
            if not line then
                line = CreateFrame("Frame", nil, self.inside)
                line.tick = theme.Icon(line, "IconCheck", 12, "good")
                line.tick:SetPoint("LEFT", 0, 0)
                line.dot = theme.Texture(line, "ARTWORK")
                line.dot:SetSize(5, 5)
                line.dot:SetPoint("LEFT", 4, 0)
                theme.Paint(line.dot, "ink")
                line.value = theme.Label(line, "Number", "cardText", "RIGHT")
                line.value:SetPoint("RIGHT")
                line.name = theme.Label(line, "Body", "cardText")
                line.name:SetPoint("LEFT", 20, 0)
                line.bar = ui.Bar(line, 5)
                self.lines[index] = line
            end
            line.tick:SetShown(row.met and true or false)
            line.dot:SetShown(not row.met)
            line.name:SetText(row.name)
            theme.Ink(line.name, row.met and "cardMuted" or "cardText")
            line.value:SetText(row.text or row.have and L.OF:format(row.have, row.need) or "")
            theme.Ink(line.value, row.met and "good" or "cardText")
            local room = width - 24 - 20 - theme.TextWidth(line.value) - 10
            line.name:SetWidth(room)
            theme.Shrink(line.name, room)
            line:SetPoint("TOPLEFT", 12, -y)
            local counted = row.have ~= nil and row.need > 1
            line:SetSize(width - 24, tall)
            line.bar:SetShown(counted)
            y = y + tall
            if counted then
                line.bar:SetPoint("TOPLEFT", 20, -tall)
                line.bar:SetPoint("TOPRIGHT", 0, -tall)
                line.bar:SetPart(row.have / row.need, row.met and "good" or "ink")
                y = y + 10
            end
            line:Show()
        end
        for index = #self.rows + 1, #self.lines do self.lines[index]:Hide() end
        return y + 10
    end
end

local function BuildPrizes()
    prizes = stack:Add(kit.Card("prizes", W.PRIZES))
    prizes.items, prizes.heads, prizes.shown = {}, {}, false
    prizes.coins = theme.Label(prizes.inside, "Body", "cardText")
    function prizes:Measure(width)
        local y, used = self.top, 0
        local columns = width >= 380 and 2 or 1
        local wide = (width - 24 - (columns - 1) * 12) / columns
        for number, section in ipairs(self.sections) do
            local head = self.heads[number]
            if not head then
                head = theme.Label(self.inside, "Body", "cardMuted")
                self.heads[number] = head
            end
            head:SetText(section.title)
            head:SetPoint("TOPLEFT", 12, -y)
            head:Show()
            y = y + math.floor(20 * theme.TextScale())
            for index, data in ipairs(section.items) do
                used = used + 1
                local item = self.items[used] or kit.Item(self.inside, 28)
                self.items[used] = item
                item.data = data
                item.tip = function(tooltip)
                    -- The game answers for the quest that's picked in its log.
                    local quest = Chosen()
                    if not quest then return end
                    SelectQuestLogEntry(quest.index)
                    if item.data.spell then tooltip:SetSpellByID(item.data.spell) else tooltip:SetQuestLogItem(item.data.kind, item.data.index) end
                end
                item.link = data.kind and GetQuestLogItemLink(data.kind, data.index) or nil
                item:Fill(data.icon, data.name, data.amount, data.quality)
                -- Red for what your class can't use, as the game shows it.
                if data.usable == false then item.icon:SetVertexColor(0.9, 0.2, 0.2) else item.icon:SetVertexColor(1, 1, 1) end
                item:SetPoint("TOPLEFT", 12 + ((index - 1) % columns) * (wide + 12), -y - math.floor((index - 1) / columns) * 34)
                item:SetWidth(wide)
                item:Show()
            end
            y = y + math.ceil(#section.items / columns) * 34 + 6
        end
        for number = #self.sections + 1, #self.heads do self.heads[number]:Hide() end
        for index = used + 1, #self.items do self.items[index]:Hide() end
        self.coins:SetShown(self.money > 0)
        if self.money > 0 then
            self.coins:SetText(W.MONEY:format(api.Money(self.money)))
            self.coins:SetPoint("TOPLEFT", 12, -y)
            y = y + math.floor(20 * theme.TextScale())
        end
        return y + 6
    end
end

function panel:Build(body)
    side = kit.Side(body)
    search = kit.Search(side, W.SEARCH, function() Fill() end)
    search:SetPoint("TOPLEFT", 10, -10)
    search:SetPoint("TOPRIGHT", -11, -10)
    list = kit.List(side, MakeRow, FillRow, function(item, button, row)
        if item.count then
            folded[item.title] = not folded[item.title] or nil
            return Fill(true)
        end
        if IsModifiedClick("CHATLINK") and ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow() then
            return ChatFrameUtil.InsertLink(GetQuestLink and type(item.id) == "number" and GetQuestLink(item.id) or item.title)
        end
        if IsShiftKeyDown() then return Track(item) end
        Choose(item)
        if button == "RightButton" then return ui.OpenMenu(row, Menu(item), 190) end
        panel:Fold(false) -- to read it
    end)
    list:SetPoint("TOPLEFT", 0, -44)
    list:SetPoint("BOTTOMRIGHT", -1, 6)
    side.none = theme.Label(side, "Body", "muted", "CENTER")
    side.none:SetPoint("TOP", list, "TOP", 0, -30)
    side.none:SetText(L.NOTHING_FOUND)

    main = CreateFrame("Frame", nil, body)
    main:SetPoint("TOPLEFT", side, "TOPRIGHT")
    main:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT")
    empty = theme.Label(main, "Body", "muted", "CENTER")
    empty:SetPoint("CENTER")

    top = CreateFrame("Frame", nil, main)
    top:SetPoint("TOPLEFT", 16, -12)
    top:SetPoint("TOPRIGHT", -16, -12)
    top.title = theme.Label(top, "Name", "accent")
    top.title:SetPoint("TOPLEFT")
    top.small = theme.Label(top, "Small", "muted")
    top.small:SetPoint("BOTTOMLEFT")
    top.state = theme.Label(top, "Small", "panelGood", "RIGHT")
    top.state:SetPoint("BOTTOMRIGHT")
    top.small:SetPoint("RIGHT", top.state, "LEFT", -8, 0)

    stack = kit.Stack(main, "quests")
    stack:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -12)
    ui.PlaceScroll(stack, 54)
    BuildGoals()
    story = stack:Add(kit.TextCard("story", W.STORY))
    BuildPrizes()

    buttons = CreateFrame("Frame", nil, main)
    buttons:SetPoint("BOTTOMLEFT", 16, 14)
    buttons:SetPoint("BOTTOMRIGHT", -16, 14)
    buttons:SetHeight(28)
    local function With(run) return function(self)
        local quest = Chosen()
        if quest and not self.off then run(quest) end
    end end
    buttons.track = ui.Button(buttons, W.TRACK, 110, With(Track), true)
    buttons.track:SetPoint("LEFT")
    buttons.share = ui.Button(buttons, W.SHARE, 90, With(Share), true)
    buttons.share:SetPoint("LEFT", buttons.track, "RIGHT", 8, 0)
    ui.Hover(buttons.share, function(t) if buttons.share.off then t:Text(W.CANT_SHARE) end end, "above")
    buttons.abandon = ui.Button(buttons, W.ABANDON, 90, With(Abandon), true)
    buttons.abandon:SetPoint("RIGHT")
end

function panel:Resize()
    self:Halves(side, main)
    top:SetHeight(math.floor(38 * theme.TextScale()))
    for _, button in ipairs({ buttons.track, buttons.share, buttons.abandon }) do button:FitText(84) end
    list:Resized()
    stack:LayOut()
end

function panel:Update()
    Read()
    local _, count = GetNumQuestLogEntries()
    self:Title(W.TITLE, W.COUNT:format(count or #quests, MAX_QUESTLOG_QUESTS or 20))
    Fill(true)
end

-- Follows the quest another addon, or a click in the list of tracked quests, picks in the game's log.
local function FollowPick()
    Read()
    local index = GetQuestLogSelection()
    for _, quest in ipairs(quests) do if quest.index == index then chosen = quest.id end end
end

function panel:Attached()
    if not QuestLog_SetSelection then return end
    hooksecurefunc("QuestLog_SetSelection", function()
        if not panel:IsOpen() then return end
        FollowPick()
        panel:Refresh()
    end)
end

panel:Follow({ "QUEST_LOG_UPDATE", "QUEST_WATCH_UPDATE", "QUEST_WATCH_LIST_CHANGED", "UNIT_QUEST_LOG_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_LEVEL_UP",
    "GET_ITEM_INFO_RECEIVED" }, 0.15)

-- A quest against the clock counts down while you look at it.
local function Count()
    if not panel:IsOpen() or not goals or not goals.time then return end
    local left = GetQuestLogTimeLeft()
    if left then goals.clock:SetText(W.TIME_LEFT:format(SecondsToTime and SecondsToTime(left) or L.SECONDS:format(left))) end
end

function panel:Opened(_, fresh)
    self.clock = self.clock or C_Timer.NewTicker(1, Count)
    if fresh then
        FollowPick()
        for index, item in ipairs(Rows()) do if item.id == chosen then list.wanted = index end end
        ns.Soon("questReveal", 0, function() if list.wanted then list:Reveal(list.wanted, true) end end)
    end
end

function panel:Closed()
    search:ClearFocus()
    if self.clock then
        self.clock:Cancel()
        self.clock = nil
    end
end
