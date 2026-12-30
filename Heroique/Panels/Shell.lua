local addonName, ns = ...

-- The window each of these panels lives in: Social, Talents, Quest log and Professions. It has a header, tabs, a place and a
-- size it remembers, and the same lock as the character panel.
--
-- It works like the character panel, too. The game's own window opens, closes and talks to the server, invisible and parked off
-- the screen, and ours follows it (UI\Deck.lua). Keys, the micro menu, Esc, vendors and trainers all keep working, in a fight as
-- well. Every panel can be switched back to the game's own window in Settings (ns.db.standard), at any time
-- and without a reload: the game's window is then simply left visible and in its place.
local theme, ui, L = ns.theme, ns.ui, ns.L

local TABS, GAP = 32, 14
local deck = ns.deck
local panels = {}
ns.panels = panels
local all = {}
panels.all = all

local Panel = {}

-- definition: id, icon and key (for the bar), frames (the game's windows it stands in for: { name, name of its close button }),
-- stays and beside (see UI\Deck.lua), size, least and most (each { width, height }), Build(self, body), Resize(self, width,
-- height), Update(self) and, if wanted, Opened(self, frame, fresh), Closed(self) and, for a list with a page beside it that folds away: folds (what the tab for that is called, open and
-- folded) and share (the list's part of the width, its least and most, and the least for the page beside it).
function panels.New(definition)
    setmetatable(definition, { __index = Panel })
    definition.attached, definition.dressed, definition.crosses, definition.closes = {}, {}, {}, {}
    all[#all + 1] = definition
    all[definition.id] = definition
    return deck.Add(definition)
end

-- Whether our own window is wanted, rather than the game's.
function Panel:Wanted() return ns.db.replace and not ns.db.standard[self.id] end
function Panel:IsOpen() return self.window ~= nil and self.window:IsShown() and self.open == true end

-- The game's button under your click ----------------------------------------------------------------
-- Lays one of the game's own buttons over one of ours, unseen, so a click runs the game's own code. Some things only that
-- code may do in a fight. Uncover puts it back exactly as it was.
local covered, hooked = {}, {}

local function Regions(button, handle)
    for _, region in ipairs({ button:GetRegions() }) do handle(region) end
end

function panels.Cover(ours, theirs)
    local was = covered[theirs]
    if not was then
        was = { alpha = theirs:GetAlpha(), strata = theirs:GetFrameStrata(), level = theirs:GetFrameLevel(), points = {}, regions = {} }
        for index = 1, theirs:GetNumPoints() do was.points[index] = { theirs:GetPoint(index) } end
        Regions(theirs, function(region) was.regions[region] = region:GetAlpha() end)
        covered[theirs] = was
        if not hooked[theirs] then
            hooked[theirs] = true
            theirs:HookScript("OnEnter", function()
                local over = covered[theirs] and covered[theirs].ours
                if not over then return end
                GameTooltip:Hide() -- the game's own words for that button
                over:GetScript("OnEnter")(over)
            end)
            theirs:HookScript("OnLeave", function()
                local over = covered[theirs] and covered[theirs].ours
                if over then over:GetScript("OnLeave")(over) end
            end)
        end
    end
    was.ours = ours
    theirs:SetIgnoreParentAlpha(true)
    theirs:SetAlpha(1)
    Regions(theirs, function(region) region:SetAlpha(0) end)
    theirs:SetFrameStrata("HIGH")
    theirs:SetFrameLevel(ours:GetFrameLevel() + 50)
    theirs:ClearAllPoints()
    theirs:SetAllPoints(ours)
end

function panels.Uncover(theirs)
    local was = covered[theirs]
    if not was then return end
    was.ours = nil
    theirs:SetIgnoreParentAlpha(false)
    theirs:SetAlpha(was.alpha)
    Regions(theirs, function(region) region:SetAlpha(was.regions[region] or 1) end)
    theirs:SetFrameStrata(was.strata)
    theirs:SetFrameLevel(was.level)
    theirs:ClearAllPoints()
    for _, point in ipairs(was.points) do theirs:SetPoint(unpack(point)) end
    covered[theirs] = nil
end

-- One click, one action ------------------------------------------------------------------------------
-- Opening a profession and promoting someone are for the game's secure buttons only. There is one of those here. It slips
-- under the mouse while you point at a button of ours that needs it, is told what that button does, and your click does
-- exactly that, once. The game doesn't let addons move such a button in a fight, so it's put away before one starts.
local secure
local function Release()
    if not secure or InCombatLockdown() then return end
    local owner = secure.owner
    secure.owner = nil
    secure:Hide()
    secure:ClearAllPoints()
    if owner then owner:GetScript("OnLeave")(owner) end
end

local function SecureButton()
    if secure then return secure end
    secure = CreateFrame("Button", addonName .. "ActionButton", UIParent, "SecureActionButtonTemplate")
    secure:Hide()
    secure:SetFrameStrata("DIALOG")
    secure:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    secure:RegisterForDrag("LeftButton")
    secure:SetAttribute("useOnKeyDown", false)
    secure:HookScript("OnEnter", function(self) if self.owner then self.owner:GetScript("OnEnter")(self.owner) end end)
    secure:HookScript("OnLeave", Release)
    -- Only the left button does something in the game. The right one, and a drag, are for ours underneath.
    for _, script in ipairs({ "OnDragStart", "OnDragStop" }) do
        secure:SetScript(script, function(self)
            local owner = self.owner or self.dragged
            self.dragged = script == "OnDragStart" and owner or nil
            if owner and owner:GetScript(script) then owner:GetScript(script)(owner) end
        end)
    end
    secure:HookScript("PostClick", function(self, button)
        local owner = self.owner
        if button == "RightButton" then
            if owner and owner.Right then owner:Right() end
            return
        end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if owner and owner.After then owner.After() end
    end)
    return secure
end

local pointed -- the button of ours under the mouse
local function Arm(button)
    if InCombatLockdown() then return end
    local kind, value
    if not button.off and button.Action then kind, value = button.Action() end
    local held = secure and secure.owner == button and secure:IsShown()
    if not kind then
        if held then Release() end
        return
    end
    local over = SecureButton()
    if not held then over.owner = nil end
    -- What it does can have changed under the mouse, such as main tank on and off.
    over:SetAttribute("type1", kind)
    over:SetAttribute("spell", kind == "spell" and value or nil)
    over:SetAttribute("macrotext", kind == "macro" and value or nil)
    if held then return end
    -- By its place on the screen: anchored to our button, that whole window would be locked in a fight.
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    over:ClearAllPoints()
    over:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", button:GetLeft() * scale, button:GetBottom() * scale)
    over:SetSize(button:GetWidth() * scale, button:GetHeight() * scale)
    -- A menu lies above the windows, so for one of its lines this has to be higher still.
    over:SetFrameStrata(button:GetFrameStrata() == "FULLSCREEN_DIALOG" and "TOOLTIP" or "DIALOG")
    over.owner = button
    over:Show()
end

-- button.Action() returns what a click does: "spell", its name, or "macro", the command. Nothing when there's nothing to do.
-- keep: leaves the button's own click alone, for one that has other things to do as well.
function panels.Secure(button, keep)
    button:HookScript("OnEnter", function(self)
        pointed = self
        Arm(self)
    end)
    button:HookScript("OnLeave", function(self) if pointed == self and not (secure and secure.owner == self) then pointed = nil end end)
    button:HookScript("OnHide", function(self)
        if pointed == self then pointed = nil end
        if secure and secure.owner == self then Release() end
    end)
    if not keep then button:SetScript("OnClick", function() if InCombatLockdown() then panels.Say(L.PANELS.FIGHT) end end) end
end
-- What a click does can change with the mouse already there.
function panels.Rearm() if pointed and pointed:IsVisible() then Arm(pointed) end end
ns.On("PLAYER_REGEN_ENABLED", function() ns.Soon("rearm", 0.05, panels.Rearm) end)
ns.On("PLAYER_REGEN_DISABLED", Release)

-- A line in the middle of the screen, where the game puts its own.
function panels.Say(text)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.3, 0.2) else ns.Print(text) end
end

-- The game's window --------------------------------------------------------------------------------
-- Out of sight. In a fight the game doesn't let addons move a window that has raid buttons in it, so that one waits.
local function Frozen(frame) return InCombatLockdown() and frame:IsProtected() end

local function Park(panel, frame)
    if panel.parking or not panel.dressed[frame] or Frozen(frame) then return end
    panel.parking = true
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -3000, 0)
    panel.parking = false
end

-- Puts the game's window away, or gives it back.
local function Dress(panel, frame)
    local wanted = panel:Wanted()
    if (panel.dressed[frame] or false) == wanted then return end
    if Frozen(frame) then
        panel.late = true
        return
    end
    panel.dressed[frame] = wanted
    frame:SetAlpha(wanted and 0 or 1)
    if panel.Dressed then panel:Dressed(frame, wanted) end
    if wanted then
        frame:SetClampedToScreen(false)
        Park(panel, frame)
        if frame:IsShown() then deck.Shown(panel, frame) end
    else
        local cross = panel.crosses[frame]
        if cross then panels.Uncover(cross.theirs) end
        deck.Leave(panel)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
        if frame:IsShown() and UpdateUIPanelPositions and not InCombatLockdown() then UpdateUIPanelPositions(frame) end
    end
end

local function Attach(panel, name, close)
    local frame = _G[name]
    if not frame or panel.attached[name] then return end
    panel.attached[name] = frame
    panel.closes[frame] = close
    hooksecurefunc(frame, "SetPoint", function() Park(panel, frame) end)
    frame:HookScript("OnShow", function() if panel.dressed[frame] then deck.Shown(panel, frame) end end)
    frame:HookScript("OnHide", function() if panel.dressed[frame] then deck.Hidden(panel, frame) end end)
    if panel.Attached then panel:Attached(frame) end
    Dress(panel, frame)
end

local function AttachAll()
    if not ns.db or not ns.db.replace then return end
    for _, panel in ipairs(all) do
        for _, names in ipairs(panel.frames) do Attach(panel, names[1], names[2]) end
    end
end

local function DressAll()
    for _, panel in ipairs(all) do
        panel.late = false
        for _, frame in pairs(panel.attached) do Dress(panel, frame) end
    end
end

-- Building a window ----------------------------------------------------------------------------------
local function BuildHeader(panel)
    local window = panel.window
    local header = CreateFrame("Frame", nil, window)
    window.header = header
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    theme.Fade(theme.Block(header, "headerTop"), "headerTop", "headerBottom")
    local rule = theme.Line(header, "headerRule", true)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        if ns.db.locked or window.sizing then return end
        ui.HideTip()
        ui.StopAnimation(panel.id .. "Dock")
        panel:Settle()
        window.moving = true
        window:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        if not window.moving then return end
        window.moving = false
        window:StopMovingOrSizing()
        panel:SavePlace()
        panel:Place()
        deck.Redock()
    end)
    window.name = theme.Label(header, "Name", "wordmark")
    window.name:SetPoint("TOPLEFT", 14, -7)
    window.about = theme.Label(header, "Small", "headerMuted")
    window.about:SetPoint("BOTTOMLEFT", 14, 8)

    local tools = CreateFrame("Frame", nil, header)
    window.tools = tools
    tools:SetSize(62, 28)
    tools:SetPoint("RIGHT", -12, 0)
    theme.Block(tools, "headerBottom", "BACKGROUND", 0, 0.45)
    theme.Border(tools, "border")
    local gear = ui.IconButton(tools, "IconSettings", 28, function()
        ns.commands.settings()
        if ns.window:IsShown() then ns.settings.Show("panels") end
    end)
    gear:SetPoint("LEFT", 1, 0)
    ui.Explain(gear, L.SETTINGS, nil, "above")
end

local function BuildTabs(panel)
    local tabs = CreateFrame("Frame", nil, panel.window)
    panel.window.tabs = tabs
    tabs:SetPoint("BOTTOMLEFT")
    tabs:SetPoint("BOTTOMRIGHT")
    tabs:SetHeight(TABS)
    theme.Fade(theme.Block(tabs, "headerTop"), "headerTop", "headerBottom")
    local rule = theme.Line(tabs, "headerRule", true)
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")
    tabs.mark = theme.Line(tabs, "accent", true, 2, "OVERLAY")
    tabs.glow = theme.Texture(tabs, "BORDER")
    theme.Fade(tabs.glow, "accent", "accent", 0.16, 0)
    tabs.glow:SetHeight(TABS)
    tabs.list = {}
end

-- For a panel that only sometimes has tabs.
function Panel:SetTabbed(on)
    self.tabbed = on
    if on and not self.window.tabs then BuildTabs(self) end
    if self.window.tabs then self.window.tabs:SetShown(on) end
end

-- The tab that folds the right side in and out, on the outside of the window's right edge as on the character panel.
local function BuildFold(panel)
    local window = panel.window
    local fold = CreateFrame("Button", nil, window)
    window.fold = fold
    fold:SetSize(12, 52)
    fold:SetPoint("LEFT", window, "RIGHT", -1, 0)
    fold:SetFrameLevel(window:GetFrameLevel() + 40)
    theme.Block(fold, "headerBottom")
    theme.Border(fold, "headerRule", 1, "BORDER", 0.7)
    fold.icon = theme.Icon(fold, "IconLeft", 9, "accent")
    fold.icon:SetPoint("CENTER")
    ui.Glow(fold, "accent", 0.25)
    fold:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        panel:Fold(not panel:IsFolded())
    end)
    ui.Explain(fold, function() return panel.folds[panel:IsFolded() and 2 or 1] end, nil, "outside")
end

local function BuildGrip(panel)
    local window = panel.window
    local grip = CreateFrame("Button", nil, window)
    window.grip = grip
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(window:GetFrameLevel() + 41)
    for index = 1, 3 do
        for step = 1, index do
            local dot = theme.Texture(grip, "ARTWORK")
            dot:SetSize(2, 2)
            dot:SetPoint("BOTTOMRIGHT", -2 - (index - step) * 4, 2 + (step - 1) * 4)
            theme.Paint(dot, "headerMuted")
        end
    end
    ui.Glow(grip, "accent", 0.15)
    local function Stop()
        if not window.sizing then return end
        window.sizing = false
        window:StopMovingOrSizing()
        panel:SavePlace(true)
        panel:LayOut()
        ns.Fire("WindowResized")
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or ns.db.locked then return end
        ui.HideTip()
        panel:Settle()
        window.sizing = true
        window:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", Stop)
    grip:SetScript("OnHide", Stop)
    grip:SetScript("OnDoubleClick", function()
        if ns.db.locked then return end
        ns.Soon("panelFit" .. panel.id, 0.01, function()
            local place = ns.db.places[panel.id]
            if place then place[3], place[4], place[5] = nil, nil, nil end
            if not deck.IsOwn(panel) then ns.db.height = ns.STANDARD_HEIGHT end
            panel:Place()
            panel:LayOut()
        end)
    end)
    ui.Explain(grip, L.RESIZE, L.PANELS.RESIZE_TIP)
    window:SetScript("OnSizeChanged", function()
        if not window.sizing then return end
        ns.Soon("panelSize" .. panel.id, 0.03, function() if window.sizing then panel:LayOut() end end)
    end)
end

local function BuildWindow(panel)
    local window = CreateFrame("Frame", addonName .. panel.id:gsub("^%l", string.upper) .. "Frame", UIParent)
    panel.window = window
    window:Hide()
    window:SetFrameStrata("MEDIUM")
    window:SetToplevel(true)
    window:SetMovable(true)
    window:SetResizable(true)
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    window:SetDontSavePosition(true) -- its place is ours to remember, not the game's
    window:SetScale(ns.db.scale)
    local shade = CreateFrame("Frame", nil, window)
    window.shade = shade
    shade:SetAllPoints()
    shade:SetFrameLevel(window:GetFrameLevel())
    window.rings = {}
    for index = 1, 4 do
        local ring = theme.Texture(shade, "BACKGROUND", -8)
        window.rings[index] = ring
        ring:SetPoint("TOPLEFT", -index * 2, index * 2)
        ring:SetPoint("BOTTOMRIGHT", index * 2, -index * 2 - 1)
        ring:SetColorTexture(0, 0, 0, 0.1)
    end
    theme.Block(shade, "window", "BACKGROUND", -6)
    shade:SetAlpha(ns.db.opacity)
    BuildHeader(panel)
    if panel.tabbed then BuildTabs(panel) end
    local body = CreateFrame("Frame", nil, window)
    window.body = body
    body:SetClipsChildren(true)
    local edge = CreateFrame("Frame", nil, window)
    edge:SetAllPoints()
    edge:SetFrameLevel(window:GetFrameLevel() + 30)
    theme.Border(edge, "headerRule", 1, "OVERLAY", 0.75)
    if panel.share then BuildFold(panel) end
    BuildGrip(panel)
    ns.bar.Build(panel)
    panel:Place() -- before its contents, so they're built for the size they'll have
    panel:Fit()
    panel:Build(body)
end

-- A cross for each of the game's windows this panel can stand in for, with that window's own close button on top, and a plain
-- one for when none of them is up.
local function Cross(panel, frame)
    local key = frame or "none"
    for other, cross in pairs(panel.crosses) do
        cross:SetShown(other == key)
        if other ~= key and cross.theirs then panels.Uncover(cross.theirs) end
    end
    local cross = panel.crosses[key]
    local theirs = frame and (_G[panel.closes[frame]] or frame.CloseButton)
    if not cross then
        cross = ui.IconButton(panel.window.tools, "IconClose", 28, function() deck.Close(panel.id) end)
        cross:SetPoint("LEFT", 31, 0)
        cross.theirs = theirs
        ui.Explain(cross, L.CLOSE, nil, "above")
        panel.crosses[key] = cross
    end
    if theirs then
        panels.Cover(cross, theirs)
        theirs:Show()
    end
end

-- Place and size ---------------------------------------------------------------------------------------
-- The whole window's, also while its right side is folded away.
function Panel:Size()
    local scale, place = ns.db.scale, ns.db.places[self.id]
    local width, height = self.size[1], self.size[2]
    -- Beside your character it's as tall, so the two line up.
    if self.beside and deck.IsOwn(self) and not deck.Read(self) then height = ns.window:Tall() end
    if type(place) == "table" then width, height = tonumber(place[3]) or width, tonumber(place[4]) or height end
    -- Larger text needs more room.
    local text = theme.TextScale()
    local least = { self.least[1] * math.min(text, 1.25), self.least[2] * math.min(text, 1.15) }
    local screenWidth, screenHeight = UIParent:GetWidth() / scale, UIParent:GetHeight() / scale
    width = math.min(screenWidth, math.max(least[1], math.min(width, self.most[1])))
    -- In the shared window every panel is as tall as the others, so the bar stays where it is.
    if not deck.IsOwn(self) then return width, (ns.window:Tall()), least end
    height = math.min(screenHeight - deck.Below(), math.max(least[2], math.min(height, self.most[2])))
    return width, height, least
end

-- For UI\Deck.lua: a panel beside your character makes do with less where the screen is narrow.
function Panel:Wide()
    local full, _, least = self:Size()
    if self:IsFolded() then return self:SideWidth(full), self:SideWidth(full) end
    return full, least[1]
end
function Panel:Squeeze(width)
    if self:IsFolded() or math.abs(self.window:GetWidth() - width) < 1 then return end
    self:Settle()
    self.full = width
    self.window:SetWidth(width)
    if self.window:IsShown() then self:LayOut() end
end

-- How wide it is, or will be once it has stopped sliding.
function Panel:Width() return self.goal or self.window:GetWidth() end

function Panel:IsFolded() return self.share ~= nil and ns.db.foldedWindows[self.id] and true or false end

-- How wide the list is in a window of this width. Folded, that's the whole window, so the list never moves.
function Panel:SideWidth(full)
    local share, place = self.share, ns.db.places[self.id]
    local part = type(place) == "table" and tonumber(place[5])
    if not part or not (part > 0.1 and part < 0.95) then part = share[1] end
    return math.floor(math.max(share[2], math.min(share[3], full - share[4], full * part)) + 0.5)
end

-- How far the corner can be dragged.
function Panel:Bounds(least, width, height)
    local window, scale, share = self.window, ns.db.scale, self.share
    if not window.SetResizeBounds then return end
    local narrow, wide = least[1], math.min(self.most[1], UIParent:GetWidth() / scale)
    if self:IsFolded() then narrow, wide = share[2], math.min(share[3], wide - share[4]) end
    local low, high = least[2], self.most[2]
    if not deck.IsOwn(self) then
        local _, lowest = ns.window:Tall()
        low, high = lowest, ns.LIMITS.height[2]
    end
    window:SetResizeBounds(math.min(narrow, width), math.min(low, height), math.max(width, wide),
        math.max(height, math.min(high, UIParent:GetHeight() / scale - deck.Below())))
end

-- Puts the window's top left corner where it belongs, or as near to it as this width leaves room for.
function Panel:Stand(width)
    local window, scale = self.window, ns.db.scale
    window:SetWidth(width)
    if self.docked == "beside" then return end -- it hangs on the window next to it
    local x = math.max(0, math.min(self.x, UIParent:GetWidth() - (width + (self.share and 11 or 0)) * scale))
    local y = math.min(UIParent:GetHeight(), math.max(self.y, (window:GetHeight() + deck.Below()) * scale))
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", theme.Snap(x / scale), theme.Snap(y / scale))
end

-- Where the window goes: where you left it, or else a free spot, beside whatever else is open. fresh: it's just opening.
function Panel:Place(fresh)
    local window, scale = self.window, ns.db.scale
    if window.moving or window.sizing then return end
    local full, height, least = self:Size()
    self:Settle()
    self.full = full
    local width = self:IsFolded() and self:SideWidth(full) or full
    window:SetScale(scale)
    theme.UpdatePixels(window:GetEffectiveScale())
    window:SetSize(width, height)
    window:SetClampRectInsets(0, self.share and 11 or 0, 0, -deck.Below()) -- the fold tab and the bar stay on the screen too
    self:Bounds(least, width, height)
    local x, y = deck.Read(self)
    if not x and self.beside and deck.IsOwn(self) then return deck.Dock(self, fresh) end
    self.docked = nil
    if not x then
        local wide, tall, screen = width * scale, (height + deck.Below()) * scale, UIParent:GetWidth()
        x, y = ns.places.Default(wide, tall)
        if deck.IsOwn(self) then
            local others = { deck.Reserved() }
            local function Add(frame) if frame and frame ~= window and frame:IsShown() and frame:GetLeft() then others[#others + 1] = { deck.Rect(frame) } end end
            Add(ns.window)
            Add(ns.inspect and ns.inspect.window)
            for _, panel in ipairs(all) do Add(panel.window) end
            local first, spots = x, { x }
            x = nil
            for _, other in ipairs(others) do
                spots[#spots + 1] = other[3] + GAP
                spots[#spots + 1] = other[1] - GAP - wide
            end
            for _, spot in ipairs(spots) do
                local free = spot >= 0 and spot + wide <= screen
                for _, other in ipairs(others) do
                    if spot < other[3] and spot + wide > other[1] and y > other[2] and y - tall < other[4] then free = false end
                end
                if free then
                    x = spot
                    break
                end
            end
            -- No room beside them: a little lower and to the right, so both title bars can be reached.
            if not x then x, y = first + 46 * #others, y - 46 * #others end
        end
    end
    self.x, self.y = x, y
    self:Stand(width)
end

-- For UI\Deck.lua: into its place, at its size.
function Panel:Replace()
    self:Place()
    self:LayOut()
end

function Panel:SavePlace(size)
    local window = self.window
    if not window:GetLeft() then return end
    -- Made wider while it stands beside your character, it still stands there.
    if not size or not self.docked then deck.Write(self) end
    self.x, self.y = deck.Read(self)
    if not size then return end
    local place = type(ns.db.places[self.id]) == "table" and ns.db.places[self.id] or {}
    ns.db.places[self.id] = place
    place[3] = math.floor((self:IsFolded() and self.full or window:GetWidth()) + 0.5)
    local height = math.floor(window:GetHeight() + 0.5)
    if deck.IsOwn(self) then place[4] = height else ns.db.height = height end
    -- Made wider or narrower while folded: the list keeps that width when its other side comes back.
    if self:IsFolded() and math.abs(self.side - self:SideWidth(place[3])) > 1 then place[5] = self.side / place[3] end
end

-- The header grows with the text; the body takes what's left.
function Panel:Fit()
    local window = self.window
    local header, tabs = theme.HeaderHeight(), self.tabbed and TABS or 0
    window.header:SetHeight(header)
    window.body:ClearAllPoints()
    window.body:SetPoint("TOPLEFT", 0, -header)
    window.body:SetPoint("BOTTOMRIGHT", 0, tabs)
    self.width, self.height = self.goal or window:GetWidth(), window:GetHeight() - header - tabs
    if not self.share then return end
    local folded = self:IsFolded()
    if folded and window.sizing then
        -- The list takes what you drag; the page beside it keeps its width for when it comes back.
        self.side = math.floor(self.width + 0.5)
        self.full = math.min(self.most[1], UIParent:GetWidth() / ns.db.scale, self.side + self.rest)
    else
        if not folded then self.full = self.width end
        self.side = self:SideWidth(self.full)
        self.rest = self.full - self.side
    end
    window.fold.icon:SetRotation(folded and math.pi or 0)
end

-- Folding ------------------------------------------------------------------------------------------------
-- Puts a page's two sides next to each other. main hangs on side's right edge and is out of sight while it's folded.
function Panel:Halves(side, main)
    side:SetWidth(self.side)
    main:SetWidth(self.full - self.side)
    self.main = main
    if self.goal then return end -- on its way in or out
    ui.StopAnimation(main)
    main:SetAlpha(1)
    main:SetShown(not self:IsFolded())
end

-- Slides the right side out from behind the window's edge, or back.
function Panel:Fold(on)
    if not self.share or self:IsFolded() == on then return end
    ns.db.foldedWindows[self.id] = on
    if not self:IsOpen() then return end
    local window, main = self.window, self.main
    ui.HideTip()
    ui.CloseMenu()
    ns.kit.HideItemTip()
    if window.sizing or window.moving then
        window.sizing, window.moving = false, false
        window:StopMovingOrSizing()
    end
    local from, to = window:GetWidth(), on and self.side or self.full
    self.goal = to
    self:LayOut() -- as it will be; nothing but the window's edge has to move
    if main then ui.Fade(main, not on, on and 0.2 or 0.28) end
    if self.Folded then self:Folded(on) end
    ns.bar.DrawOne(self)
    deck.Redock()
    ui.Animate(self.id .. "Fold", 0.28, function(part)
        self:Stand(from + (to - from) * part)
        self:MoveTabs(part)
    end, function() self:Settle(true) end)
end

-- The end of the slide, or as if it had ended.
function Panel:Settle(draw)
    if not self.goal then return end
    ui.StopAnimation(self.id .. "Fold")
    self:Stand(self.goal)
    self.goal = nil
    local _, height, least = self:Size()
    self:Bounds(least, self.window:GetWidth(), height)
    self:LayOut()
end

function Panel:LayOut()
    self:Fit()
    if self.Resize then self:Resize(self.width, self.height) end
    self:Title()
    self:LightTab(true)
end

-- The two lines in the header. Long ones give way to the buttons.
function Panel:Title(name, about)
    local window = self.window
    if name then window.name:SetText(name) end
    if about then window.about:SetText(about) end
    local room = (self.goal or window:GetWidth()) - 14 - 62 - 12 - 12 - (self.kept or 0)
    for _, label in ipairs({ window.name, window.about }) do
        theme.Shrink(label, room - 2)
        label:SetWidth(math.max(1, math.min(room, label:GetUnboundedStringWidth() + 2)))
    end
end

-- Tabs -------------------------------------------------------------------------------------------------
local tabHooked = {}
-- items: { id, label, icon, dot (a mark beside its name, in this color of the theme), title and tip (for its tooltip, if it has something to add), run, right (for a right-click), theirs (the game's own tab), action (see panels.Secure) }
function Panel:SetTabs(items, chosen)
    local tabs = self.window.tabs
    local x = 6
    local room = (self.goal or self.window:GetWidth()) - 12 - 20
    local pictures = true
    for index, item in ipairs(items) do
        local tab = tabs.list[index]
        if not tab then
            tab = CreateFrame("Button", nil, tabs)
            tab:SetHeight(TABS)
            tab.icon = theme.Texture(tab, "ARTWORK")
            tab.icon:SetSize(16, 16)
            tab.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            tab.icon:SetPoint("LEFT", 12, 0)
            tab.dot = theme.Icon(tab, "IconDot", 10, "accent")
            tab.dot:SetPoint("LEFT", 11, 0)
            tab.label = theme.Label(tab, "Body", "headerText", "CENTER")
            ui.Glow(tab, "accent", 0.1)
            -- Its name only shows here when the tab has no room for all of it.
            ui.Hover(tab, function(t)
                local item = tab.item
                if item.title or tab.wanted > tab:GetWidth() + 1 then t:Title(item.title or item.label) end
                if item.tip then t:Text(item.tip) end
            end, "above")
            -- item.theirs() gives the game's own tab, when a click on it would do something: it lies on top while you point at
            -- ours, so the game keeps up with where you are.
            tab:HookScript("OnEnter", function()
                local theirs = tab.item.theirs and tab.item.theirs()
                if not theirs or tab.under == theirs then return end
                tab.under = theirs
                panels.Cover(tab, theirs)
                if not tabHooked[theirs] then
                    tabHooked[theirs] = true
                    theirs:HookScript("OnClick", function()
                        for _, one in ipairs(tabs.list) do
                            if one.under == theirs then
                                one.item.run()
                                -- The game turns off the tab of the page you're on, and one that's off never hears the mouse leave.
                                if not theirs:IsEnabled() then
                                    one.under = nil
                                    panels.Uncover(theirs)
                                    one:GetScript("OnLeave")(one)
                                end
                                return
                            end
                        end
                    end)
                    theirs:HookScript("OnLeave", function()
                        for _, one in ipairs(tabs.list) do
                            if one.under == theirs then
                                one.under = nil
                                panels.Uncover(theirs)
                            end
                        end
                    end)
                end
            end)
            if self.secureTabs then
                tab.Action = function()
                    if tab.item.id ~= self.tab then return tab.item.action() end
                end
                panels.Secure(tab)
            else
                tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                tab:SetScript("OnClick", function(_, button)
                    local run = tab.item.run
                    if button == "RightButton" then run = tab.item.right end
                    if not run then return end
                    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
                    run()
                end)
            end
            tabs.list[index] = tab
        end
        tab.item = item
        tab.icon:SetShown(item.icon ~= nil)
        if item.icon then tab.icon:SetTexture(item.icon) end
        tab.dot:SetShown(item.dot and true or false)
        if item.dot then theme.Tint(tab.dot, item.dot) end
        tab.label:SetText(item.label)
        tab.before = item.icon and 20 or item.dot and 13 or 0
        tab.wanted = math.ceil(theme.TextWidth(tab.label)) + 28 + tab.before
        pictures = pictures and item.icon ~= nil
        x = x + tab.wanted
        tab:Show()
    end
    for index = #items + 1, #tabs.list do tabs.list[index]:Hide() end
    -- More tabs than fit: they all give up the same share. Without room for words, a picture has to do.
    local share = math.min(1, room / math.max(1, x - 6))
    local bare = pictures and share < 0.72
    x = 6
    for index in ipairs(items) do
        local tab = tabs.list[index]
        local width = bare and math.floor(math.min(40, room / #items)) or math.floor(tab.wanted * share)
        local from = self.goal and tab.x -- where it slides from
        tab.from = { from or x, from and tab:GetWidth() or width, from and tab.label:GetAlpha() or bare and 0 or 1 }
        tab.to = { x, width, bare and 0 or 1 }
        if not bare then
            tab.label:ClearAllPoints()
            tab.label:SetPoint("LEFT", tab.before > 0 and tab.before + 6 or 6, 0)
            tab.label:SetPoint("RIGHT", -6, 0)
            theme.Shrink(tab.label, width - 12 - tab.before)
        end
        x = x + width
    end
    self.tab = chosen
    self.tabItems = items
    self:MoveTabs(self.goal and 0 or 1)
end

-- Puts the tabs part of the way to where they're going.
function Panel:MoveTabs(part)
    if not self.tabbed or not self.tabItems then return end
    for index in ipairs(self.tabItems) do
        local tab = self.window.tabs.list[index]
        local from, to = tab.from, tab.to
        tab.x = from[1] + (to[1] - from[1]) * part
        local width = from[2] + (to[2] - from[2]) * part
        tab:SetWidth(width)
        tab:ClearAllPoints()
        tab:SetPoint("LEFT", tab.x, 0)
        tab.icon:SetPoint("LEFT", math.min(12, (width - 16) / 2), 0)
        tab.label:SetAlpha(from[3] + (to[3] - from[3]) * part)
    end
    if self.goal then self:LightTab(true) end
end

-- Lights the open tab; the marker slides to it.
function Panel:LightTab(now)
    if not self.tabbed or not self.tabItems then return end
    local tabs, open = self.window.tabs, nil
    for index, item in ipairs(self.tabItems) do
        local tab = tabs.list[index]
        if item.id == self.tab then open = tab end
        theme.Ink(tab.label, item.id == self.tab and "accent" or "headerText")
    end
    local mark, glow = tabs.mark, tabs.glow
    mark:SetShown(open ~= nil)
    glow:SetShown(open ~= nil)
    if not open then return end
    local fromX, fromWidth, toX, toWidth = mark.x or open.x, mark.width or open:GetWidth(), open.x, open:GetWidth()
    ui.Animate(mark, now and 0 or 0.24, function(part)
        mark.x, mark.width = fromX + (toX - fromX) * part, fromWidth + (toWidth - fromWidth) * part
        mark:SetPoint("TOPLEFT", tabs, "TOPLEFT", mark.x, 0)
        mark:SetWidth(mark.width)
        glow:SetPoint("TOPLEFT", tabs, "TOPLEFT", mark.x, 0)
        glow:SetWidth(mark.width)
    end)
end

-- Fades one page out while the next drifts in from its side.
function Panel:Turn(old, new, forward, now)
    if old and old ~= new then ui.Fade(old, false, now and 0 or 0.12) end
    ui.Fade(new, true, now and 0 or 0.2)
    local from = (now or not old) and 0 or forward and 14 or -14
    ui.Animate(self.id .. "Turn", now and 0 or 0.24, function(part)
        new:SetPoint("TOPLEFT", from * (1 - part), 0)
        new:SetPoint("BOTTOMRIGHT", from * (1 - part), 0)
    end)
end

-- Opening and closing ----------------------------------------------------------------------------------
-- UI\Deck.lua knows when; these do it.
function Panel:Theirs()
    local list = {}
    for name, frame in pairs(self.attached) do if self.dressed[frame] then list[name] = frame end end
    return list
end

-- Has the game open its window.
function Panel:Call()
    local frame = self.attached[self.frames[1][1]]
    if frame then ShowUIPanel(frame) end
end

function Panel:Open(frame, from, page)
    if not self.window then BuildWindow(self) end
    local window, fresh = self.window, not self.showing
    self.showing = true
    Cross(self, frame)
    if fresh then self:Place(true) end
    theme.UpdatePixels(window:GetEffectiveScale())
    window.grip:SetShown(not ns.db.locked)
    if self.Opened then self:Opened(frame, fresh) end
    if page and self.GoTo then self:GoTo(page) end
    self:LayOut()
    if self.Update then self:Update() end
    if not fresh then return ui.Fade(window, true, 0.14) end
    if from then self:Arrive(from) else ui.Fade(window, true, 0.14) end
    window:Raise()
end

-- Takes over the spot from another panel. Only what's inside comes up; the window slides from that one's width to its own.
function Panel:Arrive(from)
    local window, to = self.window, self.window:GetWidth()
    ui.StopAnimation(window)
    if window.sheet then window.sheet:Hide() end
    window:SetAlpha(1)
    window:Show()
    window.body:SetAlpha(0)
    ui.Fade(window.body, true, 0.18)
    if math.abs(from - to) < 1 then return end
    self.goal = to
    ui.Animate(self.id .. "Fold", 0.24, function(part) self:Stand(from + (to - from) * part) end, function() self:Settle() end)
end

-- The game's window behind it came up later, or went away while this one stays.
function Panel:Attach(frame)
    Cross(self, frame)
    if frame and self.Rejoined then self:Rejoined() end
end

function Panel:Close(now)
    local window = self.window
    if not window or not self.showing then return end
    self.showing = false
    ui.HideTip()
    ui.CloseMenu()
    ns.kit.HideItemTip()
    -- Closed in the middle of a drag: it stays where you had it.
    local moving, sizing = window.moving, window.sizing
    window.moving, window.sizing = false, false
    window:StopMovingOrSizing()
    -- A window nobody has moved yet keeps its place from now on, too, unless that's beside your character.
    if moving or sizing or not self.docked and not deck.Read(self) then self:SavePlace(sizing) end
    if self.Closed then self:Closed() end
    -- The game's buttons go back to its own window, which may still be up, unseen.
    for _, cross in pairs(self.crosses) do if cross.theirs then panels.Uncover(cross.theirs) end end
    if window.tabs then
        for _, tab in ipairs(window.tabs.list) do
            if tab.under then
                panels.Uncover(tab.under)
                tab.under = nil
            end
        end
    end
    ui.FadeAway(window, now and 0 or 0.1)
end

-- Draws it again in a moment, however often that's asked for.
function Panel:Refresh(delay)
    ns.Soon("panel" .. self.id, delay or 0.05, function() if self:IsOpen() then self:Update() end end)
end

-- Refreshes the panel whenever the game says one of these things.
function Panel:Follow(events, delay)
    for _, event in ipairs(events) do
        ns.On(event, function() if self:IsOpen() then self:Refresh(delay) end end)
    end
end

-- Events -------------------------------------------------------------------------------------------------
ns.On("Ready", AttachAll)
ns.On("Login", AttachAll)
ns.On("ADDON_LOADED", AttachAll) -- some of the game's windows only load when they're first opened

ns.On("PLAYER_REGEN_ENABLED", function()
    for _, panel in ipairs(all) do
        if panel.late then DressAll() end
        for _, frame in pairs(panel.attached) do Park(panel, frame) end
    end
end)

local function Redraw()
    for _, panel in ipairs(all) do
        if panel.window then
            panel.window.shade:SetAlpha(ns.db.opacity)
            panel.window.grip:SetShown(not ns.db.locked)
            if panel:IsOpen() then
                panel:Place()
                panel:LayOut()
                if panel.Update then panel:Update() end
            end
        end
    end
end
ns.On("ThemeChanged", function() if ns.db and ns.db.places then ns.Soon("panelsRedraw", 0.02, Redraw) end end)
ns.On("SettingsChanged", function()
    DressAll()
    ns.Soon("panelsRedraw", 0.02, Redraw)
end)
for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    ns.On(event, function() ns.Soon("panelsRedraw", 0.1, Redraw) end)
end
