local addonName, ns = ...

-- What's open, and in which window. Character, Talents, Quests, Professions and Social take turns in one shared window, always
-- in the same spot. A panel can also have a window of its own, which then stays open beside the others. The bar at the bottom
-- (UI\Bar.lua) switches between them.
--
-- The game's own windows still do the opening and closing, unseen. But they follow rules of their own: some push each other
-- aside, some replace each other, and in a fight only the game may put them away. So whether one of them is up says little about
-- what you want to see. What counts is what you did. Every key, button and link for a panel ends in one of a few functions of
-- the game; this file listens to those, keeps its own account of what's open and tidies up behind it when no fight is on.
local ui, L = ns.ui, ns.L

local deck = { BAR = 27, order = { "character", "talents", "quests", "professions", "social" }, members = {} }
ns.deck = deck
local members = deck.members
local GAP = 14 -- between two windows side by side

-- member: a panel that takes part (UI\Window.lua and Panels\Shell.lua). id, window, and:
--   Wanted()                 whether it's Heroique's at all, not the game's own
--   Theirs()                 the game's windows it follows, as a table
--   Open(frame, from, page)  shows it. frame: the game's window behind it, if that's up. from: how wide the panel was that had
--                            the spot until now
--   Close(now), Attach(frame), Replace(), Width(), and with pages also PageNow(), HasPage(page) and GoTo(page)
--   Call()                   has the game open its window; never in a fight
--   stays                    it works without the game's window. Professions don't: closing that one ends them.
--   beside                   in its own window, it stands beside your character until you move it. Then also Wide(), the width
--                            it wants and the least it can do with, and Squeeze(width)
-- The deck adds: open, frame (nil while the game's window is away) and docked.
function deck.Add(member)
    members[member.id] = member
    return member
end

local function Each()
    local index = 0
    return function()
        local member
        repeat
            index = index + 1
            member = members[deck.order[index]]
        until member or index > #deck.order
        return member
    end
end
deck.Each = Each

function deck.IsOwn(member) return ns.db.ownWindows[member.id] == true end

-- The bar is there when there's something to switch to.
function deck.Below()
    if not ns.db.bar then return 0 end
    local count = 0
    for member in Each() do if member:Wanted() then count = count + 1 end end
    return count > 1 and deck.BAR or 0
end

-- Places -----------------------------------------------------------------------------------------
-- The shared window has one place, whoever is in it. A panel in its own window has its own.
function deck.Read(member)
    if deck.IsOwn(member) then return ns.places.Read(ns.db.places[member.id]) end
    return ns.places.Read(ns.db.point)
end

function deck.Write(member)
    if deck.IsOwn(member) then
        ns.db.places[member.id] = ns.places.Write(member.window, ns.db.places[member.id])
    else
        ns.db.point = ns.places.Write(member.window, ns.db.point)
    end
    member.docked = nil
end

-- A frame's sides, in the screen's own units.
function deck.Rect(frame)
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return frame:GetLeft() * scale, frame:GetBottom() * scale, frame:GetRight() * scale, frame:GetTop() * scale
end

-- What the shared window takes up, also while it's closed: a window of its own shouldn't open where that one will.
function deck.Reserved()
    if deck.shared then return { deck.Rect(deck.shared.window) } end
    for member in Each() do
        if member:Wanted() and not deck.IsOwn(member) then
            local scale, window = ns.db.scale, members.character.window
            local width, height = members.character:Width() * scale, (window:GetHeight() + deck.Below()) * scale
            local x, y = ns.places.Read(ns.db.point)
            if not x then x, y = ns.places.Default(width, height) end
            return { x, y - height, x + width, y }
        end
    end
end

-- Beside your character ---------------------------------------------------------------------------
local function Host(member)
    if deck.shared and deck.shared ~= member then return deck.shared end
    local character = members.character
    if character ~= member and character.open then return character end
end

-- Puts a window beside the shared one, on the side with room, and ties it there: it follows when that one moves or folds.
-- Without room it lies over its right side, low enough to leave both headers in reach.
function deck.Dock(member, fresh)
    local window, host, scale = member.window, Host(member), ns.db.scale
    ui.StopAnimation(member.id .. "Dock")
    local oldLeft, _, _, oldTop
    if window:GetLeft() then oldLeft, _, _, oldTop = deck.Rect(window) end
    if not host then
        member.docked = "loose"
        if fresh or not oldLeft then
            oldLeft, oldTop = ns.places.Default(member:Width() * scale, (window:GetHeight() + deck.Below()) * scale)
        end
        return ns.places.Put(window, oldLeft, oldTop, 0, deck.Below())
    end
    local left, _, _, top = deck.Rect(host.window)
    -- The setup guide and the game's rune list open at your character's side, too.
    local taken = 0
    if host == members.character then
        for _, other in ipairs({ ns.setup.frame or false, EngravingFrame or false }) do
            if other and other:IsShown() and other:GetRight() then
                local _, _, far = deck.Rect(other)
                local _, _, edge = deck.Rect(host.window)
                taken = math.max(taken, far - edge)
            end
        end
    end
    local right = left + host:Width() * scale + taken
    local screen, tab = UIParent:GetWidth(), member.share and 11 or 0
    -- Room for all of it on one side, or else for as much as it needs at least.
    local roomRight, roomLeft = (screen - right) / scale - GAP - tab, left / scale - GAP - tab
    local wanted, least = member:Wide()
    local fits = wanted
    if wanted > roomRight and wanted > roomLeft then fits = math.max(roomRight, roomLeft) end
    if fits < least then fits = wanted end
    member:Squeeze(math.floor(fits))
    local wide = (member:Width() + tab) * scale
    local point, relative, x
    if right + GAP * scale + wide <= screen then
        point, relative, x = "TOPLEFT", "TOPRIGHT", GAP + taken / scale
    elseif left - GAP * scale - wide >= 0 then
        point, relative, x = "TOPRIGHT", "TOPLEFT", -GAP
    end
    window:ClearAllPoints()
    if not point then
        member.docked = "over"
        return ns.places.Put(window, screen - wide, top - 46 * scale, 0, deck.Below())
    end
    member.docked = "beside"
    window:SetPoint(point, host.window, relative, x, 0)
    if fresh or not oldLeft then return end
    -- Glides over if it was somewhere else.
    local newLeft, _, _, newTop = deck.Rect(window)
    local byX, byY = (oldLeft - newLeft) / scale, (oldTop - newTop) / scale
    if math.abs(byX) + math.abs(byY) < 3 then return end
    ui.Animate(member.id .. "Dock", 0.26, function(part)
        window:SetPoint(point, host.window, relative, x + byX * (1 - part), byY * (1 - part))
    end)
end

-- After the window they stand beside has changed.
function deck.Redock()
    for member in Each() do
        if member.open and member.beside and deck.IsOwn(member) and not member.window.moving and not member.window.sizing
            and not deck.Read(member) then
            deck.Dock(member)
        end
    end
end

-- Behind the scenes --------------------------------------------------------------------------------
-- The game's windows that are still up although you closed or left their panel. In a fight they have to wait.
local tidying = false
local function PutAway(frame)
    tidying = true
    HideUIPanel(frame)
    tidying = false
end

-- The game fits three of its windows on the screen and drops one for a fourth. That mustn't be your profession, which would end
-- with it, so the others go first; their panels stay open without them.
local function MakeRoom()
    local count, professions = 0, members.professions
    for member in Each() do if member.open and member.frame then count = count + 1 end end
    if not professions or not professions.open then return end
    for member in Each() do
        if count > 2 and member.open and member.frame and member.stays then
            local frame = member.frame
            count, member.frame = count - 1, nil
            PutAway(frame)
            member:Attach(nil)
        end
    end
end

local function Tidy()
    if InCombatLockdown() then return end
    MakeRoom()
    for member in Each() do
        if member:Wanted() and not member.open then
            for _, frame in pairs(member:Theirs()) do
                if frame:IsShown() then
                    if member.Busy and member:Busy() then
                        ns.Soon("deckLater", 1, Tidy)
                    else
                        PutAway(frame)
                    end
                end
            end
        end
    end
end
ns.On("PLAYER_REGEN_ENABLED", function() ns.Soon("deckTidy", 0.1, Tidy) end)

-- Esc closes what's on the game's list of special frames. This one stands in for all of Heroique's windows, as some may be open
-- without the game's own behind them.
local escape
local function Escaped(self)
    if deck.quiet or self:IsShown() then return end
    for member in Each() do if member.open then deck.Shut(member) end end
    deck.Changed()
end

local function Watch()
    if not escape then
        escape = CreateFrame("Frame", addonName .. "EscapeFrame", UIParent)
        escape:Hide()
        escape:SetScript("OnHide", Escaped)
        if UISpecialFrames then table.insert(UISpecialFrames, escape:GetName()) end
    end
    local any = false
    for member in Each() do any = any or member.open or false end
    deck.quiet = true
    escape:SetShown(any)
    deck.quiet = false
end

-- After anything opened, closed or moved over.
function deck.Changed()
    Watch()
    deck.Redock()
    ns.bar.Draw()
    ns.Soon("deckTidy", 0, Tidy)
end

-- Opening and closing ------------------------------------------------------------------------------
function deck.Shut(member, now)
    member.open, member.frame, member.pending = false, nil, nil
    if deck.shared == member then deck.shared = nil end
    member:Close(now)
end

local function Open(member, frame, page)
    local old, from
    if not deck.IsOwn(member) then
        old = deck.shared
        if old and old ~= member then
            from = old.window:GetWidth()
            deck.Shut(old, true)
        end
        deck.before = old
        deck.shared = member
    end
    member.open, member.frame, member.pending = true, frame, nil
    member:Open(frame, from, page)
    if old then ns.bar.Slide(old, member) end
    deck.Changed()
end

function deck.Close(id)
    local member = members[id]
    if not member or not member.open then return end
    deck.Shut(member)
    deck.Changed()
end

-- The game's own window takes over.
function deck.Leave(member)
    if not member.open then return end
    deck.Shut(member, true)
    deck.Changed()
end

local function Up(member)
    for _, frame in pairs(member:Theirs()) do if frame:IsShown() then return frame end end
end

-- Opens a panel or brings it to the front. In a fight that's ours alone; the game's window can stay away.
function deck.Go(id, page)
    local member = members[id]
    if not member or not member:Wanted() then return end
    if not member.open then
        local frame = Up(member)
        if not frame and member.Call and not InCombatLockdown() then member:Call() end
        if not member.open then
            if not frame and not member.stays then return end
            return Open(member, frame, page)
        end
    end
    if page and member.GoTo then member:GoTo(page) end
    member.window:Raise()
end

function deck.Toggle(id, page)
    local member = members[id]
    if not member then return end
    if member.open and (not page or not member.PageNow or member:PageNow() == page) then return deck.Close(id) end
    deck.Go(id, page)
end

-- Listening to the game ----------------------------------------------------------------------------
-- One of its windows came up or went away. What to make of that depends on what else happens in the same instant, so the last word
-- on it waits for the next one: Press, below, or Settle.
local shownAt, shownFrame
local function Whose(frame)
    for member in Each() do
        if member:Wanted() then for _, other in pairs(member:Theirs()) do if other == frame then return member end end end
    end
end
hooksecurefunc("ShowUIPanel", function(frame)
    if not ns.db or not frame or not frame.IsShown or not frame:IsShown() then return end
    shownAt, shownFrame = GetTime(), frame
    -- Asked for while it was still up, unseen, from before.
    local member = Whose(frame)
    if member and not member.open then deck.Shown(member, frame) end
end)

local function Join(member, frame)
    member.frame = frame
    member:Attach(frame)
    ns.Soon("deckTidy", 0, Tidy)
end

local function Settle()
    local changed = false
    for member in Each() do
        local pending = member.pending
        member.fresh, member.went, member.pending = nil, nil, nil
        if pending == "shown" and member.arrived:IsShown() then
            -- Another addon, or a link, had the game open what was open already.
            Join(member, member.arrived)
        elseif pending == "hidden" and member.frame and not member.frame:IsShown() then
            -- Something else took its place. A panel in its own window stays, and so does one that only had to make room for
            -- another of ours. For a vendor or the spellbook the shared window makes way, as the game's own would.
            local replaced = shownAt == member.at
            if member.stays and replaced and (deck.IsOwn(member) or Whose(shownFrame)) then
                member.frame = nil
                member:Attach(nil)
            else
                deck.Shut(member)
                changed = true
            end
        end
    end
    if changed then deck.Changed() end
end

function deck.Shown(member, frame)
    if member.open and member.frame then
        -- Its other window (Enchanting after Tailoring), or the same one again.
        if member.frame ~= frame or member.pending then
            member.frame, member.pending = frame, nil
            member:Open(frame)
        end
        return
    elseif member.open then
        member.pending, member.arrived = "shown", frame
    else
        Open(member, frame)
        member.fresh = true
    end
    ns.Soon("deckSettle", 0, Settle)
end

function deck.Hidden(member, frame)
    if tidying or frame:IsShown() then return end -- or only the whole interface is hidden
    if not member.open then
        member.went = true
    elseif member.frame == frame then
        member.pending, member.at = "hidden", GetTime()
    else
        return
    end
    ns.Soon("deckSettle", 0, Settle)
end

-- You pressed the key for a panel, or its button on the micro menu, and the game has done its part. page: the page that key is
-- for, if it's for one. only: it opens and never closes.
local function Press(member, page, only)
    if member.fresh then
        member.fresh = nil
        if page and page ~= member:PageNow() then member:GoTo(page) end
    elseif member.open and member.pending == "hidden" then
        deck.Close(member.id)
    elseif member.open and member.frame then
        return -- it only turned a page, and ours has followed
    elseif member.open then
        local frame = member.pending == "shown" and member.arrived or nil
        member.pending = nil
        if page and page ~= member:PageNow() then
            if not frame and not member:HasPage(page) then return end
            if frame then Join(member, frame) end
            member:GoTo(page)
        elseif not only then
            deck.Close(member.id)
        elseif frame then
            Join(member, frame)
        end
    else
        -- Closed, but the game's window was still up from a fight. The key turned its page or put it away.
        local frame = Up(member)
        if not frame and not member.went or page and not member:HasPage(page) then return end
        member.went = nil
        Open(member, frame, page)
    end
end

local function Listen(name, id, read)
    if type(_G[name]) ~= "function" then return end
    hooksecurefunc(name, function(...)
        local member = members[id]
        if not member or not ns.db or not member:Wanted() then return end
        if read then
            local page, only = read(member, ...)
            if page ~= false then Press(member, page, only) end
        else
            Press(member)
        end
    end)
end
Listen("ToggleCharacter", "character", function(member, tab, only)
    local page = member:Named(tab)
    if not page then return false end
    return page, only
end)
Listen("ToggleFriendsFrame", "social", function(_, tab) return tab end)
Listen("ToggleQuestLog", "quests")
Listen("ToggleTalentFrame", "talents")

-- A window of its own ------------------------------------------------------------------------------
-- To where it belongs now, from where it is.
local function Move(member)
    local window = member.window
    local left, _, _, top = deck.Rect(window)
    member:Replace()
    local toLeft, _, _, toTop = deck.Rect(window)
    if math.abs(left - toLeft) + math.abs(top - toTop) < 3 then return end
    local scale = ns.db.scale
    ui.Animate(member.id .. "Dock", 0.26, function(part)
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (left + (toLeft - left) * part) / scale, (top + (toTop - top) * part) / scale)
    end, function() member:Replace() end)
end

-- Makes what's open fit the settings: one panel in the shared window, the rest in their own.
local function Sort()
    if deck.shared and deck.IsOwn(deck.shared) then deck.shared = nil end
    for member in Each() do
        if member.open and not member:Wanted() then
            deck.Shut(member, true)
        elseif member.open and not deck.IsOwn(member) and member ~= deck.shared then
            if deck.shared then
                deck.Shut(member)
            else
                deck.shared = member
                Move(member)
            end
        end
    end
end

-- Remembers how tall a panel is before it leaves the shared window.
local function KeepHeight(member)
    if member.id == "character" or not member.open then return end
    local place = ns.db.places[member.id]
    if type(place) ~= "table" then
        place = {}
        ns.db.places[member.id] = place
    end
    place[4] = math.floor(member.window:GetHeight() + 0.5)
end

-- own: in its own window or in the shared one. x, y: where its top left corner goes, if you put it somewhere.
function deck.SetOwn(id, own, x, y)
    local member = members[id]
    local was = deck.IsOwn(member)
    if was == own and not x then return end
    if own and not was then KeepHeight(member) end
    ns.db.ownWindows[id] = own
    if x then
        local place = type(ns.db.places[id]) == "table" and ns.db.places[id] or {}
        place[1], place[2], place.screen = x, y, { UIParent:GetWidth(), UIParent:GetHeight() }
        ns.db.places[id] = place
    end
    if not member.open then
        if own then deck.Go(id) end
        return deck.Changed()
    end
    if own then
        -- The shared window goes back to what it showed before, if that was anything.
        local before = not was and deck.before
        if deck.shared == member then deck.shared = nil end
        deck.before = nil
        if before and before ~= member and before.stays and before:Wanted() and not deck.IsOwn(before) then deck.Go(before.id) end
    else
        local old = deck.shared
        if old and old ~= member then deck.Shut(old, true) end
        deck.before, deck.shared = old, member
    end
    Move(member)
    member.window:Raise()
    deck.Changed()
end

-- Back to its usual place beside your character.
function deck.Forget(id)
    local member, place = members[id], ns.db.places[id]
    if type(place) == "table" then place[1], place[2], place.screen = nil, nil, nil end
    if member.open then Move(member) end
    deck.Changed()
end

function deck.IsSeparate()
    for member in Each() do if member:Wanted() and not deck.IsOwn(member) then return false end end
    return true
end

-- All in their own windows, or all together again.
function deck.Separate(on)
    local shared = deck.shared
    if on and shared then KeepHeight(shared) end
    for member in Each() do ns.db.ownWindows[member.id] = on end
    if on and shared then
        deck.shared, deck.before = nil, nil
        deck.Write(shared) -- it's there already
    end
    Sort()
    deck.Changed()
end

ns.On("SettingsChanged", function()
    if not ns.db.replace or not members.character.window.header then return end
    Sort()
    deck.Changed()
end)
for _, event in ipairs({ "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "WindowResized" }) do
    ns.On(event, function() ns.Soon("deckChanged", 0.1, function() if ns.db and ns.db.replace and deck.Any() then deck.Changed() end end) end)
end
function deck.Any()
    for member in Each() do if member.open then return true end end
    return false
end
