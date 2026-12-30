local _, ns = ...

-- Social: friends, ignored players, who, the guild and the raid in one window. The pages are in Friends.lua, Guild.lua and
-- Raid.lua; this file has the window around them and what they share.
local theme, ui, L, kit, panels = ns.theme, ns.ui, ns.L, ns.kit, ns.panels
local W = L.PANELS.SOCIAL

local social = { pages = {} }
ns.social = social
local ORDER = { "friends", "ignore", "who", "guild", "raid" }
local TABS = { friends = 1, ignore = 1, who = 2, guild = 3, raid = 4 } -- the game's own tab for each

local panel = panels.New({
    id = "social", icon = "IconSocial", key = "TOGGLESOCIAL", stays = true, frames = { { "FriendsFrame", "FriendsFrameCloseButton" } },
    size = { 860, 580 }, least = { 650, 440 }, most = { 1250, 950 }, tabbed = true,
    folds = W.FOLDS, share = { 0.6, 330, 680, 260 },
})
social.panel = panel

-- page: Build(self, frame), Resize(self, width, height), Update(self), Head(self) for the words in the header and, if wanted,
-- Opened(self) and Closed(self).
function social.Page(id, page)
    page.id = id
    social.pages[id] = page
    return page
end

function social.IsOn(id) return panel:IsOpen() and social.now == id end
-- Draws a page again in a moment, if it's the one you look at.
function social.Refresh(id, delay) if social.IsOn(id) then panel:Refresh(delay) end end

-- Whispers, invites and the rest -------------------------------------------------------------------------
function social.Whisper(name)
    if ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(name) elseif ChatFrame_SendTell then ChatFrame_SendTell(name) end
end
function social.Invite(name)
    local invite = InviteToGroup or C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    if invite then invite(name) end
end
-- Without the realm for people on yours.
function social.Short(name) return name and Ambiguate and Ambiguate(name, "none") or name end
function social.Me() return (UnitName("player")) end

-- "3 days" and the like for how long someone has been away.
function social.Ago(years, months, days, hours)
    if (years or 0) > 0 then return W.YEARS:format(years) end
    if (months or 0) > 0 then return W.MONTHS:format(months) end
    if (days or 0) > 0 then return W.DAYS:format(days) end
    if (hours or 0) > 0 then return W.HOURS:format(hours) end
    return W.LESS_THAN_HOUR
end
-- The same from a moment in the past, in seconds.
function social.Since(moment)
    local gone = math.max(0, time() - moment)
    local days = math.floor(gone / 86400)
    return social.Ago(math.floor(days / 365), math.floor(days / 30), days, math.floor(gone / 3600))
end
-- How long that is, to sort by.
function social.Hours(years, months, days, hours) return (((years or 0) * 12 + (months or 0)) * 30.5 + (days or 0)) * 24 + (hours or 0) end

-- The two halves of a page ----------------------------------------------------------------------------------
-- The list on the left. changed() runs when the words in its search box do.
function social.Side(frame, hint, tip, changed)
    local side = kit.Side(frame)
    side.search = kit.Search(side, hint, function()
        side.table.words = side.search.words
        changed()
    end)
    side.search:SetPoint("TOPLEFT", 10, -10)
    side.search:SetPoint("TOPRIGHT", -11, -10)
    if tip then ui.Explain(side.search, hint, tip, "above") end
    side.none = theme.Label(side, "Body", "muted", "CENTER")
    side.none:SetWordWrap(true)
    -- main: the page beside it. bottom: room kept under the list.
    function side:Fit(main, bottom)
        panel:Halves(self, main)
        self.table:ClearAllPoints()
        self.table:SetPoint("TOPLEFT", 0, -44)
        self.table:SetPoint("BOTTOMRIGHT", 0, bottom or 6)
        self.table:Resized()
        self.none:SetPoint("TOPLEFT", self.table, "TOPLEFT", 24, -54)
        self.none:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -24, -54)
    end
    function side:Say(text)
        self.none:SetShown(text ~= nil)
        self.none:SetText(text or "")
    end
    return side
end

-- The right half: a name, a line under it, a column of cards and buttons at the bottom.
-- key: what their folded cards and their order are remembered by.
function social.Details(frame, side, key)
    local main = CreateFrame("Frame", nil, frame)
    main:SetPoint("TOPLEFT", side, "TOPRIGHT")
    main:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT")
    main.name = theme.Label(main, "Title", "accent")
    main.name:SetPoint("TOPLEFT", 16, -13)
    main.small = theme.Label(main, "Small", "muted")
    main.stack = kit.Stack(main, key)
    main.foot = CreateFrame("Frame", nil, main)
    main.foot:SetPoint("BOTTOMLEFT", 16, 14)
    main.foot:SetPoint("BOTTOMRIGHT", -16, 14)
    main.buttons = {}
    -- least: how narrow the button may be. tip(self) or text.
    function main:Button(text, run, tip, least)
        local button = ui.Button(self.foot, text, least or 80, run, true)
        button.least = least or 80
        if tip then ui.Explain(button, text, tip, "above") end
        self.buttons[#self.buttons + 1] = button
        return button
    end
    -- file: the class whose colour the name takes.
    function main:Head(name, small, file, offline)
        self.name:SetText(name)
        theme.Ink(self.name, "accent")
        local r, g, b = kit.ClassColor(file)
        if r and not offline then theme.InkColor(self.name, r, g, b) end
        self.small:SetText(small or "")
    end
    function main:Fit()
        local width = self:GetWidth() - 32
        self.name:SetWidth(width)
        theme.Shrink(self.name, width)
        self.small:SetWidth(width)
        self.small:SetPoint("TOPLEFT", 16, -13 - math.floor(20 * theme.TextScale()))
        local shown = false
        for _, button in ipairs(self.buttons) do shown = shown or button:IsShown() end
        self.foot:SetShown(shown)
        local tall = shown and kit.Flow(self.buttons, self.foot, width) or 0
        self.foot:SetHeight(math.max(1, tall))
        self.stack:ClearAllPoints()
        self.stack:SetPoint("TOPLEFT", 16, -math.floor(42 * theme.TextScale()) - 8)
        ui.PlaceScroll(self.stack, shown and tall + 26 or 16)
        self.stack:LayOut()
    end
    -- New contents come up softly.
    function main:Turn()
        self.stack:Turn()
        for _, part in ipairs({ self.name, self.small }) do
            part:SetAlpha(0)
            ui.Animate(part, 0.18, function(share) part:SetAlpha(share) end)
        end
    end
    return main
end

-- A click on someone in a list. Their page is beside it; with that side folded away, or with the right button, it's the menu.
function social.Click(row, button, items, main)
    local folded = panel:IsFolded()
    if button ~= "RightButton" and not folded then return main and main:Turn() end
    if folded then items[#items + 1] = { text = W.SHOW_DETAILS, run = function() panel:Fold(false) end } end
    if #items > 1 then ui.OpenMenu(row, items, 170) end
end

-- Whether the page beside the list shows all about someone already, so a tooltip would only repeat it.
function social.Shows(id, chosen) return id == chosen and not panel:IsFolded() end

-- Ready to type in a card, wherever it is and whatever's folded.
function social.Write(card)
    panel:Fold(false)
    card.stack.group:SetFolded(card.id, false)
    card.stack:ScrollTo(card.place and card.place[2] or 0)
    card.box:SetFocus()
end

-- A button under a list, as wide as the list.
function social.Below(side, text, run, tip)
    local button = ui.Button(side, text, 100, run, true)
    button:SetPoint("BOTTOMLEFT", 10, 10)
    button:SetPoint("BOTTOMRIGHT", -11, 10)
    button:SetHeight(26)
    if tip then ui.Explain(button, text, tip, "above") end
    return button
end

-- A card with a box to type in and, under it, a line about it. Enter or the button hands the words to run(text).
function social.Ask(id, title, hint, about, button, letters, run)
    local card = kit.Card(id, title)
    card.box = kit.Edit(card.inside, hint, "cardField")
    card.box:SetMaxLetters(letters)
    local function Go()
        local text = strtrim(card.box:GetText())
        if text == "" then return end
        card.box:SetText("")
        card.box:ClearFocus()
        run(text)
    end
    card.box:SetScript("OnEnterPressed", Go)
    card.go = ui.Button(card.inside, button, 60, Go)
    card.about = theme.Label(card.inside, "Small", "cardMuted")
    card.about:SetWordWrap(true)
    card.about:SetSpacing(2)
    card.about:SetText(about)
    function card:Measure(width)
        self.go:FitText(56)
        self.go:SetPoint("TOPRIGHT", -12, -self.top)
        self.box:SetPoint("TOPLEFT", 12, -self.top)
        self.box:SetPoint("RIGHT", self.go, "LEFT", -6, 0)
        self.about:SetPoint("TOPLEFT", 12, -self.top - 34)
        self.about:SetWidth(width - 24)
        return self.top + 34 + math.ceil(self.about:GetStringHeight()) + 12
    end
    return card
end

-- A card with notes you can type in. notes: { { label, hint, letters, set } }; card.notes[n]:Fill(text, allowed) fills one in.
function social.Notes(id, title, notes)
    local card = kit.Card(id, title)
    card.notes = {}
    for index, note in ipairs(notes) do
        local box = kit.Note(card.inside, note[2], note[3], note[4])
        box.words = theme.Label(card.inside, "Small", "cardMuted")
        box.words:SetText(note[1] or "")
        box.about = note[1]
        card.notes[index] = box
    end
    function card:Measure()
        local y = self.top
        for _, box in ipairs(self.notes) do
            box:SetShown(not box.off)
            box.words:SetShown(not box.off and box.about ~= nil)
            if not box.off then
                if box.about then
                    box.words:SetPoint("TOPLEFT", 12, -y)
                    y = y + math.floor(16 * theme.TextScale())
                end
                box:SetPoint("TOPLEFT", 12, -y)
                box:SetPoint("TOPRIGHT", -12, -y)
                y = y + 34
            end
        end
        return y + 4
    end
    return card
end

-- A card with lines of a name and a value.
function social.Facts(id, title, tip)
    local card = kit.Card(id, title, tip)
    card.rows = {}
    function card:Measure(width) return kit.Pairs(self, self.rows, width, self.top - 3) + 8 end
    return card
end

-- Pages -----------------------------------------------------------------------------------------------------
local function Place(id) for index, other in ipairs(ORDER) do if other == id then return index end end end

-- The game's own tab, while a click on it would take the game's window somewhere.
local function Theirs(id)
    local tab = _G["FriendsFrameTab" .. TABS[id]]
    if tab and tab:IsShown() and tab:IsEnabled() then return tab end
end

local function DrawTabs()
    local items = {}
    for _, id in ipairs(ORDER) do
        items[#items + 1] = { id = id, label = W.TABS[id], run = function() social.Show(id) end, theirs = function() return Theirs(id) end }
    end
    panel:SetTabs(items, social.now)
end

function social.Show(id, now)
    local old, page = social.pages[social.now], social.pages[id]
    if not page then return end
    if not page.frame then
        page.frame = CreateFrame("Frame", nil, panel.window.body)
        page.frame:Hide()
        page.frame:SetPoint("TOPLEFT")
        page.frame:SetPoint("BOTTOMRIGHT")
        page:Build(page.frame)
    end
    if social.now == id and page.frame:IsShown() then
        if now then panel:Refresh() end
        return
    end
    if old and old ~= page and old.Closed and old.open then old:Closed() end
    if old and old ~= page then old.open = false end
    social.now, social.wanted, panel.tab = id, nil, id
    ui.HideTip()
    ui.CloseMenu()
    for other, one in pairs(social.pages) do if one.frame and one ~= page and one ~= old then one.frame:Hide() end end
    if not page.open then
        page.open = true
        if page.Opened then page:Opened() end
    end
    page:Resize(panel.width, panel.height)
    page:Update()
    panel:Title(page:Head())
    panel:Turn(old and old ~= page and old.frame or nil, page.frame, old and Place(old.id) < Place(id), now)
    panel:LightTab(now)
end

function panel:Build() end

function panel:Resize(width, height)
    DrawTabs()
    local page = social.pages[social.now]
    if page and page.frame then page:Resize(width, height) end
end

function panel:Update()
    local page = social.pages[social.now]
    if not page or not page.frame then return end
    page:Update()
    self:Title(page:Head())
end

-- Where the game's window is now. It changes when you press a key for one of its pages, or when /who finds someone.
local seen
local function TheirPage()
    local tab = PanelTemplates_GetSelectedTab(FriendsFrame) or 1
    local head = tab == 1 and FriendsTabHeader and PanelTemplates_GetSelectedTab(FriendsTabHeader) or 1
    return tab * 10 + head, tab == 1 and (head == 2 and "ignore" or "friends") or tab == 2 and "who" or tab == 3 and "guild" or "raid"
end

local function FollowTheirs()
    if panel.open and not panel.frame then return end -- on our own: it isn't what you look at
    local place, id = TheirPage()
    if place == seen then return end
    seen = place
    if panel:IsOpen() then social.Show(id) else social.wanted = id end
end

function panel:Opened(_, fresh)
    if not fresh then return end
    local place, id = TheirPage()
    if place ~= seen or not social.now then social.wanted = id end
    seen = place
    social.now = social.wanted or social.now or "friends"
    social.wanted = nil
    -- Built in full before the window fades in.
    local page = social.now
    social.now = nil
    social.Show(page, true)
end

-- For UI\Deck.lua: pages by the number the game gives them.
local BY_TAB = { "friends", "who", "guild", "raid" }
function panel:PageNow() return TABS[social.now] end
function panel:HasPage(tab) return BY_TAB[tab] ~= nil and (tab ~= 3 or IsInGuild()) end
function panel:GoTo(tab) if BY_TAB[tab] and TABS[social.now] ~= tab then social.Show(BY_TAB[tab], not self.window:IsShown()) end end
function panel:Rejoined() seen = TheirPage() end

function panel:Closed()
    local page = social.pages[social.now]
    if page and page.open then
        page.open = false
        if page.Closed then page:Closed() end
        if page.frame then page.frame:Hide() end
    end
end

-- The game's raid page has buttons on it that nobody may move in a fight, and then the window around them is stuck too. So
-- it's also made tiny: wherever the game puts it, there's nothing of it to see or to click by accident.
function panel:Dressed(frame, wanted) frame:SetScale(wanted and 0.01 or 1) end

function panel:Attached()
    hooksecurefunc("FriendsFrame_Update", FollowTheirs)
end
