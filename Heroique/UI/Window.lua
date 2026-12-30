local _, ns = ...

-- The window: header, tabs, pages, folding, moving, sizing and locking.
--
-- The game's own character panel stays in charge of opening and closing. That way the C key, the button on the micro
-- menu, Esc and opening it in a fight all keep working exactly as before. It's invisible and parked off the screen, and
-- Heroique's window follows it (UI\Deck.lua). Heroique never writes to it, and leaves it alone in combat, as the game demands.
local theme, ui, L = ns.theme, ns.ui, ns.L

local HEADER, TABS = 50, 32 -- the header grows with the text size
local LIMITS = { stage = { 356, 480 }, details = { 330, 900 }, height = { 575, 900 } }
local WIDE = 730 -- pages that need room, such as Honor, get at least this much
ns.LIMITS = LIMITS

local window = CreateFrame("Frame", "HeroiqueFrame", UIParent)
ns.window = window
window:Hide()
window:SetFrameStrata("MEDIUM")
window:SetToplevel(true)
window:SetMovable(true)
window:SetResizable(true)
window:EnableMouse(true)
-- Heroique remembers the place itself. The game would keep one of its own beside it, and put the window there at login.
if window.SetDontSavePosition then window:SetDontSavePosition(true) end

local pages, pageByID, pageByFrame = {}, {}, {}
ns.pages = pageByID
local current
local member = ns.deck.Add({ id = "character", window = window, icon = "IconShield", key = "TOGGLECHARACTER0", stays = true })

-- Sizes ------------------------------------------------------------------------------------------
local function Clamp(value, range) return ns.formulas.Clamp(value, range[1], range[2]) end
local function Screen() return UIParent:GetWidth(), UIParent:GetHeight() end

local function Folded() return ns.db.view == "simple" end
function window:IsFolded() return Folded() end

-- Settings always needs the room. Honor folds down to its left side in Simple view.
local function Wide(page) return page ~= nil and page.wide == true and not (page.folds and Folded()) end

-- How wide the stats side is: what the player chose, but at least three columns, or less on a screen too narrow for that. kept
-- is the room for the setup guide beside the window.
local kept = 0
local function LeastStats() return math.min(math.max(LIMITS.details[1], ns.details.LeastWidth()), LIMITS.details[2]) end
function window:StatsWidth()
    local free = math.floor((Screen()) / ns.db.scale - Clamp(ns.db.stageWidth, LIMITS.stage) - kept)
    return math.min(math.max(Clamp(ns.db.detailWidth, LIMITS.details), LeastStats()), math.max(LIMITS.details[1], free))
end

local function PageWidth(page)
    local stage = Clamp(ns.db.stageWidth, LIMITS.stage)
    local full = stage + window:StatsWidth()
    if Wide(page) then return math.max(WIDE, full) end
    return Folded() and stage or full
end

-- Where the window goes (UI\Places.lua). beside: room for the setup guide at its right side.
local beside = 0
local moving = false
local function Place()
    if moving then return end -- it's in your hand
    local x, y = ns.deck.Read(member)
    local below = ns.deck.Below()
    if not x then x, y = ns.places.Default(window:GetWidth() * ns.db.scale, (window:GetHeight() + below) * ns.db.scale) end
    ns.places.Put(window, x, y, beside, below)
end

local function SetWidth(width)
    window:SetWidth(width)
    Place()
end

local function Glide(width)
    local from = window:GetWidth()
    if math.abs(from - width) < 1 then return SetWidth(width) end
    ui.Animate("windowWidth", 0.28, function(part) SetWidth(from + (width - from) * part) end)
end

-- Tells the pages how much room they have. Their contents are laid out once for that size, and while the window glides
-- to it they're only uncovered, so nothing jumps about.
local function LayOutPages()
    for _, page in ipairs(pages) do
        if page.frame then
            page.frame:SetWidth(PageWidth(page))
            if page.Resize then page.Resize(PageWidth(page), window:GetHeight() - HEADER - TABS) end
        end
    end
end

-- Slides over so that this much fits beside the window, and back to its own place with 0. On a narrow screen the stats side
-- gives way too. Neither is saved.
function window:MakeRoom(room)
    if kept == room then return end
    kept = room
    LayOutPages()
    Glide(PageWidth(current))
    local from = beside
    ui.Animate("makeRoom", 0.28, function(part)
        beside = from + (room - from) * part
        Place()
    end)
end

-- How tall the window is, whichever panel is in it, and the least it can be. Larger text can need a taller window than the one
-- you chose.
function window:Tall()
    local _, screenHeight = Screen()
    local lowest = math.max(LIMITS.height[1], ns.stage.LeastHeight() + HEADER + TABS)
    return math.max(lowest, math.min(Clamp(ns.db.height, LIMITS.height), screenHeight / ns.db.scale - ns.deck.Below())), lowest
end

function window:ApplySize()
    self:SetScale(ns.db.scale)
    theme.UpdatePixels(self:GetEffectiveScale())
    local _, screenHeight = Screen()
    local tall, lowest = self:Tall()
    ns.details.LeastWidth(true)
    self:SetHeight(tall)
    ui.StopAnimation("windowWidth")
    SetWidth(PageWidth(current))
    LayOutPages()
    if self.SetResizeBounds then
        local screenWidth = Screen()
        local stage = Clamp(ns.db.stageWidth, LIMITS.stage)
        local folded = Folded() and not Wide(current)
        local least = folded and LIMITS.stage[1] or math.max(stage + math.min(LeastStats(), self:StatsWidth()), Wide(current) and WIDE or 0)
        local most = folded and LIMITS.stage[2] or stage + LIMITS.details[2]
        self:SetResizeBounds(least, lowest, math.min(most, screenWidth / ns.db.scale),
            math.max(lowest, math.min(LIMITS.height[2], screenHeight / ns.db.scale - ns.deck.Below())))
    end
end

-- Moving and sizing ------------------------------------------------------------------------------
local function SavePlace() ns.deck.Write(member) end

local sizing, sizedFrom = false, nil
local function StartMoving()
    if ns.db.locked or sizing then return end
    if window:GetWidth() ~= PageWidth(current) then
        ui.StopAnimation("windowWidth")
        SetWidth(PageWidth(current))
    end
    moving = true
    window:StartMoving()
end

-- Also when the window closes while you're still holding it, so the place it had then isn't lost.
local function StopMoving()
    if not moving then return end
    moving = false
    window:StopMovingOrSizing()
    SavePlace()
    Place()
    ns.deck.Redock()
end

local function SaveSize()
    local width, stage = window:GetWidth(), Clamp(ns.db.stageWidth, LIMITS.stage)
    ns.db.height = math.floor(window:GetHeight() + 0.5)
    if Folded() and not Wide(current) then
        ns.db.stageWidth = math.floor(width + 0.5)
    else
        ns.db.detailWidth = math.floor(width - stage + 0.5)
    end
end

local function StopSizing()
    if not sizing then return end
    sizing = false
    window:StopMovingOrSizing()
    -- Just a click on the corner changes nothing.
    if math.abs(window:GetWidth() - sizedFrom[1]) + math.abs(window:GetHeight() - sizedFrom[2]) < 1 then return Place() end
    SavePlace()
    SaveSize()
    window:ApplySize()
    ns.Fire("WindowResized")
end

window:SetScript("OnSizeChanged", function()
    if not sizing then return end
    -- The contents follow the corner while it's dragged, at most 30 times a second.
    ns.Soon("resize", 0.03, function()
        if not sizing then return end
        SaveSize()
        LayOutPages()
        ns.Fire("WindowResized")
    end)
end)

-- A double-click on the corner fits the window to your stats: three columns, and tall enough for all of them if the screen is.
local function FitToStats()
    if ns.db.locked or Folded() or not current or current.id ~= "character" then return end
    ns.db.detailWidth = Clamp(ns.details.BestWidth(), LIMITS.details)
    window:ApplySize()
    ns.db.height = Clamp(math.floor(window:GetHeight() + ns.details.MissingHeight() + 0.5), LIMITS.height)
    window:ApplySize()
    ns.Fire("WindowResized")
end

function window:ApplyLock()
    self.grip:SetShown(not ns.db.locked)
end

-- Building it ------------------------------------------------------------------------------------
local function BuildFrame()
    local shade = CreateFrame("Frame", nil, window)
    shade:SetAllPoints()
    shade:SetFrameLevel(window:GetFrameLevel())
    window.shade = shade
    -- A soft edge around the window, then the window itself.
    window.rings = {}
    for index = 1, 4 do
        local ring = theme.Texture(shade, "BACKGROUND", -8)
        window.rings[index] = ring
        ring:SetPoint("TOPLEFT", -index * 2, index * 2)
        ring:SetPoint("BOTTOMRIGHT", index * 2, -index * 2 - 1)
        ring:SetColorTexture(0, 0, 0, 0.1)
    end
    theme.Block(shade, "window", "BACKGROUND", -6)

    HEADER = theme.HeaderHeight()
    local header = CreateFrame("Frame", nil, window)
    window.header = header
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER)
    theme.Fade(theme.Block(header, "headerTop"), "headerTop", "headerBottom")
    local rule = theme.Line(header, "headerRule", true)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", StartMoving)
    header:SetScript("OnDragStop", StopMoving)
    header:SetScript("OnHide", StopMoving)

    window.name = theme.Label(header, "Name", "wordmark")
    window.name:SetPoint("TOPLEFT", 14, -7)
    window.about = theme.Label(header, "Small", "headerMuted")
    window.about:SetPoint("BOTTOMLEFT", 14, 8)

    local tabs = CreateFrame("Frame", nil, window)
    window.tabs = tabs
    tabs:SetPoint("BOTTOMLEFT")
    tabs:SetPoint("BOTTOMRIGHT")
    tabs:SetHeight(TABS)
    theme.Fade(theme.Block(tabs, "headerTop"), "headerTop", "headerBottom")
    rule = theme.Line(tabs, "headerRule", true)
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")
    tabs.mark = theme.Line(tabs, "accent", true, 2, "OVERLAY")
    tabs.mark:SetPoint("TOP", 0, 0)
    tabs.glow = theme.Texture(tabs, "BORDER")
    theme.Fade(tabs.glow, "accent", "accent", 0.16, 0)
    tabs.glow:SetPoint("TOP")
    tabs.glow:SetPoint("BOTTOM")

    local body = CreateFrame("Frame", nil, window)
    window.body = body
    body:SetPoint("TOPLEFT", 0, -HEADER)
    body:SetPoint("BOTTOMRIGHT", 0, TABS)
    -- Your character's page isn't cut off at the edges: other addons hang menus on the gear slots. The other pages are.
    window.clip = CreateFrame("Frame", nil, body)
    window.clip:SetAllPoints()
    window.clip:SetClipsChildren(true)

    local frame = CreateFrame("Frame", nil, window)
    frame:SetAllPoints()
    frame:SetFrameLevel(window:GetFrameLevel() + 30)
    theme.Border(frame, "headerRule", 1, "OVERLAY", 0.75)
end

local function Section(right, count)
    local section = CreateFrame("Frame", nil, window.header)
    section:SetSize(count * 30 + 2, 28)
    section:SetPoint("RIGHT", window.header, "RIGHT", right, 0)
    theme.Block(section, "headerBottom", "BACKGROUND", 0, 0.45)
    theme.Border(section, "border")
    return section
end

local function BuildButtons()
    local tools = Section(-12, 2)
    local views = Section(-12 - 62 - 6, 3)
    window.viewButtons = {}
    for index, view in ipairs({ { "simple", "IconSimple" }, { "detailed", "IconDetailed" }, { "showcase", "IconShowcase" } }) do
        local button = ui.IconButton(views, view[2], 28, function()
            if view[1] == "showcase" then ns.showcase.Toggle() else window:SetView(view[1]) end
        end)
        button:SetPoint("LEFT", 1 + (index - 1) * 30, 0)
        ui.Explain(button, L.VIEWS[view[1]][1], L.VIEWS[view[1]][2], "above")
        window.viewButtons[view[1]] = button
    end
    window.settingsButton = ui.IconButton(tools, "IconSettings", 28, function()
        window:ShowPage(current and current.id == "settings" and window.lastPage or "settings")
    end)
    window.settingsButton:SetPoint("LEFT", 1, 0)
    ui.Explain(window.settingsButton, L.SETTINGS, nil, "above")

    window.closeCross = ui.CloseCross(tools, CharacterFrame, CharacterFrameCloseButton, function() ns.deck.Close("character") end)
    window.closeCross:SetPoint("LEFT", 31, 0)

    -- The tab that folds the right side in and out. It hangs on the outside of the window's right edge, open or folded, so it's
    -- always in the same spot and never over your stats.
    local fold = CreateFrame("Button", nil, window)
    window.fold = fold
    fold:SetSize(12, 52)
    fold:SetPoint("LEFT", window, "RIGHT", -1, 0)
    fold:SetClampedToScreen(true)
    fold:SetFrameLevel(window:GetFrameLevel() + 40)
    theme.Block(fold, "headerBottom")
    theme.Border(fold, "headerRule", 1, "BORDER", 0.7)
    fold.icon = theme.Icon(fold, "IconLeft", 9, "accent")
    fold.icon:SetPoint("CENTER")
    ui.Glow(fold, "accent", 0.25)
    fold:SetScript("OnClick", function() window:SetView(Folded() and "detailed" or "simple") end)
    ui.Explain(fold, function()
        local names = current and L.FOLDS[current.id] or L.FOLDS.character
        return Folded() and names[2] or names[1]
    end, nil, "outside")

    local grip = CreateFrame("Button", nil, window)
    window.grip = grip
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(window:GetFrameLevel() + 41)
    for index = 1, 3 do
        for step = 1, index do
            local dot = theme.Texture(grip, "ARTWORK")
            dot:SetSize(2, 2)
            dot:SetPoint("BOTTOMRIGHT", -2 - (index - step) * 4, 2 + (3 - index) * 4 * 0 + (step - 1) * 4)
            theme.Paint(dot, "headerMuted")
        end
    end
    ui.Glow(grip, "accent", 0.15)
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or ns.db.locked then return end
        ui.StopAnimation("windowWidth")
        ui.HideTip()
        sizing, sizedFrom = true, { window:GetWidth(), window:GetHeight() }
        window:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", StopSizing)
    grip:SetScript("OnHide", StopSizing)
    -- A moment later, once the button is up and the drag that goes with it has ended.
    grip:SetScript("OnDoubleClick", function() ns.Soon("fitToStats", 0.01, FitToStats) end)
    ui.Explain(grip, L.RESIZE, L.RESIZE_TIP)
end

-- Header text ------------------------------------------------------------------------------------
local PARTS = { "level", "race", "class", "guild", "realm" }
local ABOUT = {}
for index, id in ipairs(PARTS) do ABOUT[id] = index end
-- Your order for the line under your name. Anything missing from it, or that doesn't belong, is put right first.
function ns.HeaderOrder()
    local order, seen = ns.db.headerOrder, {}
    for index = #order, 1, -1 do
        local id = order[index]
        if not ABOUT[id] or seen[id] then table.remove(order, index) else seen[id] = true end
    end
    for _, id in ipairs(PARTS) do if not seen[id] then order[#order + 1] = id end end
    return order
end

function window:UpdateHeader()
    if not self.name then return end
    local show = ns.db.header
    self.name:SetText(show.title and UnitPVPName and UnitPVPName("player") or UnitName("player") or "")
    local r, g, b
    if ns.db.nameColor == "class" then r, g, b = theme.ClassColor() end
    theme.Ink(self.name, "wordmark")
    if r then theme.InkColor(self.name, r, g, b) end

    local guild, rank = GetGuildInfo("player")
    local words = { level = show.level and L.LEVEL:format(UnitLevel("player")), class = show.class and (UnitClass("player")),
        guild = show.guild and guild and (show.guildRank and rank and L.GUILD_RANK:format(rank, guild) or guild), realm = show.realm and GetRealmName() }
    local parts = {}
    local function About(race)
        wipe(parts)
        words.race = race and (UnitRace("player"))
        local before
        for _, id in ipairs(ns.HeaderOrder()) do
            if words[id] then
                -- Level, race and class read as one when they follow each other: Level 60 Human Warrior.
                if before and ABOUT[id] <= 3 and ABOUT[before] < ABOUT[id] then
                    parts[#parts] = parts[#parts] .. " " .. words[id]
                else
                    parts[#parts + 1] = words[id]
                end
                before = id
            end
        end
        self.about:SetText(table.concat(parts, "  ·  "))
    end
    local room = PageWidth(current) - 14 - 12 - 62 - 6 - 92 - 12
    About(show.race)
    -- In the narrow window your race is the first thing to go.
    if show.race and theme.TextWidth(self.about) + 2 > room then About(false) end
    theme.Shrink(self.name, room - 2)
    theme.Shrink(self.about, room - 2)
    self.name:ClearAllPoints()
    if #parts > 0 then self.name:SetPoint("TOPLEFT", 14, -7) else self.name:SetPoint("LEFT", 14, 0) end
    -- Long names give way to the buttons.
    self.name:SetWidth(math.min(room, self.name:GetUnboundedStringWidth() + 2))
    self.about:SetWidth(math.min(room, self.about:GetUnboundedStringWidth() + 2))
end

-- Tabs and pages ---------------------------------------------------------------------------------
-- page: id, frame name of the game's page it belongs to (or none), label, wide, Build(frame), Resize(width, height),
-- Update(), Available(). Pages are built the first time they're opened.
function ns.AddPage(page)
    pages[#pages + 1] = page
    pageByID[page.id] = page
    if page.blizzard then pageByFrame[page.blizzard] = page end
end

local function UpdateTabs(now)
    local x = 6
    for _, page in ipairs(pages) do
        if page.blizzard then
            local tab = page.tab
            if not tab then
                tab = CreateFrame("Button", nil, window.tabs)
                page.tab = tab
                tab.label = theme.Label(tab, "Body", "headerText", "CENTER")
                tab.label:SetPoint("CENTER", 0, 0)
                ui.Glow(tab, "accent", 0.1)
                -- Goes through the game's own page switch, so its panel and Heroique always show the same page.
                tab:SetScript("OnClick", function()
                    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
                    if current == page then return end
                    member:GoTo(page.id)
                end)
            end
            -- The Pet tab stays while its page is open, even if the pet just left.
            local available = current == page or not page.Available or page.Available()
            tab:SetShown(available)
            if available then
                tab.label:SetText(page.label)
                tab:SetSize(math.ceil(tab.label:GetUnboundedStringWidth()) + (Folded() and 18 or 30), TABS)
                tab:ClearAllPoints()
                tab:SetPoint("LEFT", x, 0)
                tab.x = x
                x = x + tab:GetWidth()
            end
            theme.Ink(tab.label, current == page and "accent" or "headerText")
        end
    end
    -- The marker slides to the open tab.
    local mark, glow = window.tabs.mark, window.tabs.glow
    local tab = current and current.tab
    mark:SetShown(tab ~= nil)
    glow:SetShown(tab ~= nil)
    if not tab or not tab.x then return end
    local fromX, fromWidth = mark.x or tab.x, mark.width or tab:GetWidth()
    local toX, toWidth = tab.x, tab:GetWidth()
    local function Move(part)
        mark.x, mark.width = fromX + (toX - fromX) * part, fromWidth + (toWidth - fromWidth) * part
        mark:SetPoint("LEFT", window.tabs, "LEFT", mark.x, 0)
        mark:SetWidth(mark.width)
        glow:SetPoint("LEFT", window.tabs, "LEFT", mark.x, 0)
        glow:SetWidth(mark.width)
    end
    if now then
        ui.StopAnimation("tabMark")
        Move(1)
    else
        ui.Animate("tabMark", 0.24, Move)
    end
end

local function BuildPage(page)
    if page.frame then return end
    local frame = CreateFrame("Frame", nil, page.id == "character" and window.body or window.clip)
    frame:Hide()
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("BOTTOMLEFT")
    frame:SetWidth(PageWidth(page))
    page.frame = frame
    page.Build(frame)
end

function window:ShowPage(id, now)
    local page = pageByID[id] or pageByID.character
    if page.Available and not page.Available() then page = pageByID.character end
    if page == current and page.frame and page.frame:IsShown() then return end
    ui.CloseMenu()
    BuildPage(page)
    local old = current
    current = page
    window.page = page
    if page.blizzard then window.lastPage = page.id end
    page.frame:SetWidth(PageWidth(page))
    if page.Resize then page.Resize(PageWidth(page), window:GetHeight() - HEADER - TABS) end
    if page.Update then page.Update() end

    -- The old page fades while the new one drifts in from the side it's on.
    if old and old ~= page and old.frame then ui.Fade(old.frame, false, now and 0 or 0.12) end
    local from = old and old.order and page.order and page.order < old.order and -14 or 14
    if now or not old then from = 0 end
    page.frame:SetFrameLevel(window.body:GetFrameLevel() + 2)
    ui.Fade(page.frame, true, now and 0 or 0.22)
    ui.Animate("pageSlide", now and 0 or 0.24, function(part)
        page.frame:SetPoint("TOPLEFT", from * (1 - part), 0)
        page.frame:SetPoint("BOTTOMLEFT", from * (1 - part), 0)
    end)

    if now then
        ui.StopAnimation("windowWidth")
        SetWidth(PageWidth(page))
    else
        Glide(PageWidth(page))
    end
    self:UpdateChrome(now)
    ns.bar.DrawOne(member)
    ns.deck.Redock()
end

-- Buttons, tabs, header and the folding tab, for whatever is open now.
function window:UpdateChrome(now)
    for view, button in pairs(self.viewButtons) do button:SetActive(view == ns.db.view) end
    self.settingsButton:SetActive(current ~= nil and current.id == "settings")
    self.fold:SetShown(current ~= nil and current.folds == true)
    self.fold.icon:SetRotation(Folded() and math.pi or 0)
    self:UpdateHeader()
    UpdateTabs(now)
end

function window:SetView(view)
    if current and not current.blizzard then self:ShowPage("character") end
    if ns.db.view == view then return end
    ns.db.view = view
    LayOutPages()
    if current and current.Fold then current.Fold(view == "simple") end
    Glide(PageWidth(current))
    self:UpdateChrome()
    ns.bar.DrawOne(member)
    ns.deck.Redock()
end

-- Following the game's panel ---------------------------------------------------------------------
-- These are for UI\Deck.lua, which knows when.
function member:Wanted() return ns.db.replace end
function member:Theirs() return { CharacterFrame } end
function member:Width() return PageWidth(current) end
function member:Replace() window:ApplySize() end

function member:Named(frameName) return pageByFrame[frameName] and pageByFrame[frameName].id end
function member:PageNow() return current and current.blizzard and current.id or window.lastPage or "character" end
function member:HasPage(id)
    local page = pageByID[id]
    return page ~= nil and (not page.Available or page.Available())
end
-- Goes through the game's own page switch where there is one, so its panel and Heroique always show the same page.
function member:GoTo(id)
    local page = pageByID[id]
    if page and page.blizzard then CharacterFrame_ShowSubFrame(page.blizzard) end
    window:ShowPage(id)
end

-- In Settings none of the bar's names is lit, and yours leads back.
function member:Away() return current ~= nil and current.id == "settings" end
function member:Home()
    if not self:Away() then return false end
    window:ShowPage(window.lastPage or "character")
    return true
end

function member:Call()
    local shown = false
    for frameName in pairs(pageByFrame) do shown = shown or _G[frameName] and _G[frameName]:IsShown() end
    if not shown then CharacterFrame_ShowSubFrame("PaperDollFrame") end
    ShowUIPanel(CharacterFrame)
end

function member:Attach(frame)
    if not frame then return window.closeCross.Release() end
    window.closeCross.Restore()
    CharacterFrame_ShowSubFrame(pageByID[self:PageNow()].blizzard)
end

function member:Open(frame, from, page)
    if frame then window.closeCross.Restore() else window.closeCross.Release() end
    ns.buffs.Refresh(true)
    window:ApplySize()
    local shown
    for frameName, one in pairs(pageByFrame) do
        local theirs = _G[frameName]
        if frame and theirs and theirs:IsShown() then shown = one.id end
    end
    current = nil
    for _, one in ipairs(pages) do if one.frame then one.frame:Hide() end end
    window:ShowPage(page or shown or window.lastPage or "character", true)
    if frame and page and page ~= shown and pageByID[page].blizzard then self:GoTo(page) end
    window:ApplySize()
    if from then
        -- It takes over the spot from another panel: only what's inside comes up, and the window slides to its own width.
        ui.StopAnimation(window)
        window:SetAlpha(1)
        window:Show()
        window.body:SetAlpha(0)
        ui.Fade(window.body, true, 0.18)
        local to = window:GetWidth()
        SetWidth(from)
        Glide(to)
    else
        ui.Fade(window, true, 0.14)
    end
    window:Raise()
    ns.Fire("WindowOpened")
end

function member:Close(now)
    window.closeCross.Release()
    ui.HideTip()
    ui.CloseMenu()
    StopSizing()
    StopMoving()
    -- A window nobody has moved yet keeps its place from now on, too.
    if not ns.deck.Read(self) and beside == 0 then SavePlace() end
    ui.Fade(window, false, now and 0 or 0.1)
end

local parked = false
local function Park()
    if parked then return end -- SetPoint below would call this again
    parked = true
    CharacterFrame:ClearAllPoints()
    CharacterFrame:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -3000, 0)
    parked = false
end

ns.On("Ready", function()
    if not ns.db.replace then return end
    BuildFrame()
    BuildButtons()
    for index, page in ipairs(pages) do page.order = index end
    ns.bar.Build(member)

    CharacterFrame:SetAlpha(0)
    CharacterFrame:SetClampedToScreen(false)
    hooksecurefunc(CharacterFrame, "SetPoint", Park)
    Park()
    CharacterFrame:HookScript("OnShow", function() ns.deck.Shown(member, CharacterFrame) end)
    CharacterFrame:HookScript("OnHide", function() ns.deck.Hidden(member, CharacterFrame) end)
    hooksecurefunc("CharacterFrame_ShowSubFrame", function(name)
        local page = pageByFrame[name]
        if page and member.open and member.frame then window:ShowPage(page.id) end
    end)
    window:ApplySize()
    window:ApplyLock()
    BuildPage(pageByID.character)
end)

local function Refresh()
    if window:IsShown() and current and current.Update then current.Update() end
end
ns.On("StatsChanged", function() if current and current.followStats then Refresh() end end)
ns.On("LayoutChanged", Refresh)
ns.On("ThemeChanged", function()
    if not window.header then return end
    window.shade:SetAlpha(ns.db.opacity)
    HEADER = theme.HeaderHeight()
    window.header:SetHeight(HEADER)
    window.body:SetPoint("TOPLEFT", 0, -HEADER)
    window:UpdateChrome(true)
    LayOutPages()
    Refresh()
end)
ns.On("SettingsChanged", function()
    if not window.header then return end
    ns.theme.Apply()
    window:ApplySize()
    window:ApplyLock()
end)
for _, event in ipairs({ "PLAYER_GUILD_UPDATE", "PLAYER_LEVEL_UP", "UNIT_NAME_UPDATE", "PLAYER_PVP_RANK_CHANGED" }) do
    ns.On(event, function() if window:IsShown() then window:UpdateHeader() end end)
end
for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    ns.On(event, function() if window.header then ns.Soon("scale", 0.1, function() window:ApplySize() end) end end)
end

function ns.commands.open() ns.deck.Toggle("character", "character") end
