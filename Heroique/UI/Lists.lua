local _, ns = ...

-- Reputation and Skills: a card for each group, a bar for each line. Clicking a line opens what you can do with it.
local theme, ui, L, stats = ns.theme, ns.ui, ns.L, ns.stats

local PAD, GAP = 16, 10
local AT_WAR = "Interface\\Buttons\\UI-CheckBox-SwordCheck"

local function NewLine(card)
    local line = CreateFrame("Button", nil, card)
    line.glow = ui.Glow(line, "cardHeading", 0.07)
    line.glow:SetPoint("TOPLEFT", -6, 0)
    line.glow:SetPoint("BOTTOMRIGHT", 6, 0)
    line.value = theme.Label(line, "Number", "cardText", "RIGHT")
    line.value:SetPoint("TOPRIGHT", 0, -4)
    line.note = theme.Label(line, "Small", "cardMuted", "RIGHT")
    line.note:SetPoint("RIGHT", line.value, "LEFT", -8, 0)
    line.mark = theme.Texture(line, "ARTWORK")
    line.mark:SetSize(13, 13)
    line.label = theme.Label(line, "Body", "cardText")
    line.label:SetPoint("TOPLEFT", 0, -4)
    line.label:SetPoint("RIGHT", line.note, "LEFT", -20, 0)
    line.mark:SetPoint("RIGHT", line.note, "LEFT", -5, 0)
    line.bar = ui.Bar(line, 7)
    line.bar:SetPoint("BOTTOMLEFT", 0, 5)
    line.bar:SetPoint("BOTTOMRIGHT", 0, 5)
    line:SetScript("OnClick", function(self)
        local items = self.entry.menu and self.entry.menu()
        if items then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ui.OpenMenu(self, items, 230)
        end
    end)
    ui.Hover(line, function(t) line.entry.tip(t, line.entry) end)
    return line
end

local function FillLine(line, entry)
    line.entry = entry
    line.label:SetText(entry.label)
    line.value:SetText(entry.value or "")
    line.note:SetText(entry.note or "")
    line.bar:SetShown(entry.part ~= nil)
    if entry.part then line.bar:SetPart(entry.part, entry.color) end
    line.mark:SetShown(entry.mark ~= nil)
    if entry.mark then
        line.mark:SetTexture(entry.mark)
        theme.Tint(line.mark, entry.mark == AT_WAR and "white" or "cardHeading")
    end
end

-- page.Read() fills page.groups with { title, collapsed, toggle, entries = { label, value, note, part, color, mark, tip, menu } }.
local function ListPage(page)
    local scroll, empty
    local cards = {}

    local function Card(index)
        local card = cards[index]
        if card then return card end
        card = ui.Card(scroll.content)
        card.lines = {}
        card:SetClipsChildren(true)
        local head = CreateFrame("Button", nil, card)
        head:SetPoint("TOPLEFT")
        head:SetPoint("TOPRIGHT")
        head:SetHeight(29)
        head.icon = theme.Icon(head, "IconDown", 8, "cardMuted")
        head.icon:SetPoint("TOPRIGHT", -11, -12)
        ui.Glow(head, "cardHeading", 0.08)
        head:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            card.group.toggle()
        end)
        card.head = head
        cards[index] = card
        return card
    end

    function page.Build(parent)
        scroll = ui.Scroll(parent)
        scroll:SetPoint("TOPLEFT", PAD, -PAD)
        ui.PlaceScroll(scroll, PAD)
        empty = theme.Label(parent, "Body", "muted", "CENTER")
        empty:SetPoint("CENTER")
        empty:SetText(page.empty)
    end

    function page.Resize() if page.frame and page.frame:IsShown() then page.Draw() end end

    function page.Update()
        page.Read()
        page.Draw()
    end

    function page.Draw()
        if not page.groups then return end
        local width = scroll:GetWidth()
        if width < 50 then return end
        local room = width - ui.BarRoom(PAD)
        local columns = room >= 600 and 2 or 1
        local columnWidth = (room - (columns - 1) * GAP) / columns
        local rowHeight = math.floor(32 * theme.TextScale())
        local bottoms = { 0, columns > 1 and 0 or nil }
        for index, group in ipairs(page.groups) do
            local card = Card(index)
            card.group = group
            card.title:SetText(group.title)
            card.head.icon:SetRotation(group.collapsed and math.pi / 2 or 0)
            card.rule:SetShown(not group.collapsed)
            local y = 33
            for place, entry in ipairs(group.entries) do
                local line = card.lines[place] or NewLine(card)
                card.lines[place] = line
                local height = entry.part and rowHeight or math.floor(21 * theme.TextScale())
                line:SetPoint("TOPLEFT", 11, -y)
                line:SetSize(columnWidth - 22, height)
                FillLine(line, entry)
                line:Show()
                y = y + height
            end
            for place = #group.entries + 1, #card.lines do card.lines[place]:Hide() end
            local height = #group.entries > 0 and y + 7 or 30
            local column = 1
            for other = 2, columns do if bottoms[other] < bottoms[column] - 0.5 then column = other end end
            card:SetSize(columnWidth, height)
            card:SetPoint("TOPLEFT", (column - 1) * (columnWidth + GAP), -bottoms[column])
            card:Show()
            bottoms[column] = bottoms[column] + height + GAP
        end
        for index = #page.groups + 1, #cards do cards[index]:Hide() end
        empty:SetShown(#page.groups == 0)
        scroll.content:SetWidth(width)
        scroll:SetContentHeight(math.max(0, bottoms[1], bottoms[2] or 0) - GAP + 2)
    end

    ns.AddPage(page)
    return page
end

local function Refresher(page, events)
    for _, event in ipairs(events) do
        ns.On(event, function()
            ns.Soon("page" .. page.id, 0.05, function()
                if page.frame and page.frame:IsVisible() then page.Update() end
            end)
        end)
    end
end

-- Reputation -------------------------------------------------------------------------------------
local COLORS = { "bad", "bad", "physical", "chip", "good", "good", "good", "holy" }

local reputation = ListPage({ id = "reputation", blizzard = "ReputationFrame", label = L.TAB_REPUTATION, folds = true,
    empty = L.NO_REPUTATION })

local function Standing(id)
    return GetText and GetText("FACTION_STANDING_LABEL" .. id, UnitSex("player")) or _G["FACTION_STANDING_LABEL" .. id] or ""
end

local function ReputationTip(t, entry)
    t:Title(entry.label, entry.standing)
    if entry.description and entry.description ~= "" then t:Text(entry.description) end
    t:Rule()
    if entry.id < 8 then
        t:Row(L.TO_STANDING:format(Standing(entry.id + 1)), stats.Comma(entry.maximum - entry.current))
    end
    if entry.watched then t:Text(L.REP_WATCHED, "muted") end
    if entry.war then t:Text(L.REP_AT_WAR, "panelBad") end
    t:Text(L.CLICK_OPTIONS, "muted")
end

-- The game's own switches. They go by place in its list, so the place is looked up again when you choose.
local function FactionIndex(factionID, name)
    for index = 1, GetNumFactions() do
        local other, _, _, _, _, _, _, _, isHeader, _, _, _, _, id = GetFactionInfo(index)
        if (factionID and id == factionID or not factionID and other == name) and not isHeader then return index end
    end
end

local function ReputationMenu(entry)
    local function With(run)
        return function()
            local index = FactionIndex(entry.factionID, entry.label)
            if index then run(index) end
            reputation.Update()
        end
    end
    local items = { { text = L.REP_WATCH, selected = entry.watched, run = With(function(index)
        SetWatchedFactionIndex(entry.watched and 0 or index)
    end) } }
    if entry.canWar then
        items[#items + 1] = { text = L.REP_WAR, selected = entry.war, run = With(function(index) FactionToggleAtWar(index) end) }
    end
    items[#items + 1] = { text = L.REP_INACTIVE, selected = entry.inactive, run = With(function(index)
        if entry.inactive then SetFactionActive(index) else SetFactionInactive(index) end
    end) }
    return items
end

function reputation.Read()
    local groups, group = {}, nil
    for index = 1, GetNumFactions() do
        local name, description, standing, low, high, value, war, canWar, isHeader, collapsed, _, watched, _, factionID =
            GetFactionInfo(index)
        if isHeader then
            group = { title = name, collapsed = collapsed, entries = {}, toggle = function()
                if collapsed then ExpandFactionHeader(index) else CollapseFactionHeader(index) end
                reputation.Update()
            end }
            groups[#groups + 1] = group
        elseif name then
            if not group then
                group = { title = L.TAB_REPUTATION, entries = {}, toggle = function() end }
                groups[#groups + 1] = group
            end
            local entry = { label = name, description = description, id = standing, standing = Standing(standing),
                current = value - low, maximum = high - low, war = war, canWar = canWar, watched = watched, factionID = factionID,
                inactive = IsFactionInactive and IsFactionInactive(index), tip = ReputationTip }
            entry.note = entry.standing
            entry.value = L.OF:format(stats.Comma(entry.current), stats.Comma(entry.maximum))
            entry.part = entry.maximum > 0 and entry.current / entry.maximum or 1
            entry.color = COLORS[standing] or "chip"
            entry.mark = watched and theme.MEDIA .. "IconStar" or war and AT_WAR or nil
            entry.menu = function() return ReputationMenu(entry) end
            group.entries[#group.entries + 1] = entry
        end
    end
    reputation.groups = groups
end
Refresher(reputation, { "UPDATE_FACTION" })

-- Skills -----------------------------------------------------------------------------------------
local skills = ListPage({ id = "skills", blizzard = "SkillFrame", label = L.TAB_SKILLS, folds = true,
    empty = L.NO_SKILLS })

local function SkillTip(t, entry)
    t:Title(entry.label, entry.value)
    if entry.description and entry.description ~= "" then t:Text(entry.description) end
    if entry.bonus ~= 0 then
        t:Rule()
        t:Row(L.SKILL_LEARNED, stats.Comma(entry.rank))
        t:Row(L.SKILL_BONUS, stats.Change("number", entry.bonus) or "0", nil, entry.bonus > 0 and "panelGood" or "panelBad")
    end
    if entry.abandon then t:Text(L.CLICK_OPTIONS, "muted") end
end

local function SkillIndex(name)
    for index = 1, GetNumSkillLines() do
        local other, header = GetSkillLineInfo(index)
        if other == name and not header then return index end
    end
end

function skills.Read()
    local groups, group = {}, nil
    for index = 1, GetNumSkillLines() do
        local name, header, expanded, rank, extra, modifier, maximum, abandon, _, _, _, _, description = GetSkillLineInfo(index)
        if header then
            local collapsed = not expanded
            group = { title = name, collapsed = collapsed, entries = {}, toggle = function()
                if collapsed then ExpandSkillHeader(index) else CollapseSkillHeader(index) end
                skills.Update()
            end }
            groups[#groups + 1] = group
        elseif name and group then
            rank, maximum = rank or 0, maximum or 0
            local bonus = (tonumber(extra) or 0) + (tonumber(modifier) or 0)
            local entry = { label = name, rank = rank, bonus = bonus, description = description, abandon = abandon, tip = SkillTip }
            -- Languages and armor you either know or don't: nothing to count.
            if maximum > 1 then
                local shown = stats.Comma(rank)
                if bonus ~= 0 then
                    shown = shown .. " " .. theme.ColorCode(bonus > 0 and "good" or "bad") .. stats.Change("number", bonus) .. "|r"
                end
                entry.value = L.OF:format(shown, stats.Comma(maximum))
                entry.part, entry.color = rank / maximum, rank >= maximum and "good" or "ink"
            end
            if abandon then
                entry.menu = function()
                    return { { text = L.UNLEARN, color = "panelBad", run = function()
                        local place = SkillIndex(name)
                        if place then StaticPopup_Show("UNLEARN_SKILL", name, nil, place) end
                    end } }
                end
            end
            group.entries[#group.entries + 1] = entry
        end
    end
    skills.groups = groups
end
Refresher(skills, { "SKILL_LINES_CHANGED", "CHARACTER_POINTS_CHANGED" })
