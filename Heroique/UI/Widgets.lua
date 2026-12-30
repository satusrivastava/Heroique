local _, ns = ...

-- The pieces every page is built from: motion, tooltips, buttons, menus, check boxes, number fields, bars and scrolling.
local theme, L = ns.theme, ns.L

local ui = {}
ns.ui = ui

-- Motion -----------------------------------------------------------------------------------------
-- One frame runs every animation and sleeps when there are none. Each has a key; starting another with the same key takes
-- over from the first, so clicking quickly never leaves two fighting.
local running, finished = {}, {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self, elapsed)
    elapsed = math.min(elapsed, 0.05) -- after a hitch, carry on rather than jump to the end
    for key, job in pairs(running) do
        job.time = job.time + elapsed
        local part = math.min(1, job.time / job.duration)
        job.step(1 - (1 - part) ^ 3) -- quick start, soft landing
        if part >= 1 then
            running[key] = nil
            if job.done then finished[#finished + 1] = job.done end
        end
    end
    for index = 1, #finished do
        local done = finished[index]
        finished[index] = nil
        done()
    end
    if not next(running) then self:Hide() end
end)

-- step(progress) runs every frame with progress from 0 to 1, then done().
function ui.Animate(key, duration, step, done)
    running[key] = nil
    if not (ns.db and ns.db.animate) or duration <= 0 then
        step(1)
        if done then done() end
        return
    end
    running[key] = { time = 0, duration = duration, step = step, done = done }
    step(0)
    driver:Show()
end

function ui.StopAnimation(key) running[key] = nil end

function ui.Fade(frame, shown, duration, alpha)
    alpha = alpha or 1
    if shown then
        if frame.sheet then frame.sheet:Hide() end
        if not frame:IsShown() then frame:SetAlpha(0) end
        frame:Show()
    elseif not frame:IsShown() then
        return
    end
    local from, to = frame:GetAlpha(), shown and alpha or 0
    ui.Animate(frame, duration or 0.16, function(part) frame:SetAlpha(from + (to - from) * part) end, function()
        if not shown then frame:Hide() end
    end)
end

-- Closes a window that stands in for one of the game's. What it shows is already gone from the game while it fades, such as
-- the player you inspected, and pointing at it then would be an error. So a sheet over it keeps the mouse off. The sheet
-- also goes away by itself, whatever happens to the window in the meantime.
function ui.FadeAway(window, duration)
    if not window:IsShown() then return end
    local sheet = window.sheet
    if not sheet then
        sheet = CreateFrame("Frame", nil, window)
        window.sheet = sheet
        sheet:SetAllPoints()
        sheet:EnableMouse(true)
        sheet:EnableMouseWheel(true)
        sheet:SetScript("OnUpdate", function(self, elapsed)
            self.left = self.left - math.min(elapsed, 0.05) -- counted like the fade itself, so it never ends first
            if self.left <= 0 then self:Hide() end
        end)
        sheet:SetScript("OnHide", function(self) self:Hide() end) -- gone with the window, and not back with it
    end
    sheet:SetFrameLevel(window:GetFrameLevel() + 500)
    sheet.left = duration + 0.1
    sheet:Show()
    ui.Fade(window, false, duration)
end

-- Tooltips ---------------------------------------------------------------------------------------
-- Heroique's own, in the colours of the theme. A builder fills it in, and runs again if your stats change under it.
local tip = CreateFrame("Frame", "HeroiqueTooltip", UIParent)
ui.tip = tip
tip:SetFrameStrata("TOOLTIP")
tip:SetClampedToScreen(true)
tip:Hide()
tip.shade = theme.Texture(tip, "BACKGROUND", -1)
tip.shade:SetPoint("TOPLEFT", -3, 3)
tip.shade:SetPoint("BOTTOMRIGHT", 3, -3)
tip.shade:SetColorTexture(0, 0, 0, 0.35)
theme.Block(tip, "window", "BACKGROUND")
theme.Border(tip, "headerRule", 1, "BORDER", 0.85)
tip.lines, tip.used = {}, 0

local function TipLine()
    tip.used = tip.used + 1
    local line = tip.lines[tip.used]
    if not line then
        line = { left = theme.Label(tip, "Tip"), right = theme.Label(tip, "TipNumber", "text", "RIGHT"),
            icon = theme.Texture(tip, "ARTWORK"), rule = theme.Line(tip, "border", true) }
        line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tip.lines[tip.used] = line
    end
    line.left:SetText("") line.right:SetText("")
    line.left:SetWidth(0)
    line.left:SetWordWrap(false)
    theme.SetFont(line.left, "Tip")
    line.icon:Hide() line.rule:Hide()
    line.kind, line.indent = "row", 0
    return line
end

function tip:Title(text, right, color)
    local line = TipLine()
    line.kind = "title"
    theme.SetFont(line.left, "TipTitle")
    theme.Ink(line.left, color or "accent")
    line.left:SetText(text)
    theme.Ink(line.right, "text")
    line.right:SetText(right or "")
end

function tip:Row(left, right, leftColor, rightColor, icon)
    local line = TipLine()
    theme.Ink(line.left, leftColor or "muted")
    theme.Ink(line.right, rightColor or "text")
    line.left:SetText(left)
    line.right:SetText(right or "")
    if icon then
        line.icon:SetTexture(icon)
        line.icon:Show()
        line.indent = math.floor(18 * ns.db.tipScale + 0.5) + 2
    end
end

function tip:Text(text, color)
    local line = TipLine()
    line.kind = "text"
    theme.Ink(line.left, color or "text")
    line.left:SetWordWrap(true)
    line.left:SetText(text)
end

function tip:Rule()
    if self.used == 0 or self.lines[self.used].kind == "rule" then return end
    local line = TipLine()
    line.kind = "rule"
    line.rule:Show()
end

local PAD, MIN_WIDTH, TEXT_WIDTH, MAX_WIDTH = 12, 190, 300, 420
local function LayOutTip()
    local size = math.max(1, ns.db.tipScale)
    local width = MIN_WIDTH * size
    for index = 1, tip.used do
        local line = tip.lines[index]
        if line.kind == "text" then
            width = math.max(width, math.min(TEXT_WIDTH * size, line.left:GetStringWidth() + 2))
        elseif line.kind ~= "rule" then
            local right = line.right:GetStringWidth()
            width = math.max(width, line.indent + line.left:GetStringWidth() + (right > 0 and right + 18 or 0) + 2)
        end
    end
    width = math.min(MAX_WIDTH * size, width)
    local y = PAD
    for index = 1, tip.used do
        local line = tip.lines[index]
        line.left:ClearAllPoints() line.right:ClearAllPoints()
        if line.kind == "rule" then
            line.rule:ClearAllPoints()
            line.rule:SetPoint("TOPLEFT", PAD, -y - 4)
            line.rule:SetPoint("TOPRIGHT", -PAD, -y - 4)
            y = y + 9
        else
            if line.kind == "text" then line.left:SetWidth(width) end
            line.left:SetPoint("TOPLEFT", PAD + line.indent, -y)
            line.right:SetPoint("TOPRIGHT", -PAD, -y)
            if line.kind == "row" then
                line.left:SetWidth(math.max(20, width - line.indent - (line.right:GetStringWidth() > 0
                    and line.right:GetStringWidth() + 10 or 0)))
            end
            if line.indent > 0 then
                line.icon:SetSize(line.indent - 4, line.indent - 4)
                line.icon:ClearAllPoints()
                line.icon:SetPoint("TOPLEFT", PAD, -y + 1)
            end
            -- Empty text has no height, so a row is as tall as whichever side says something.
            y = y + math.ceil(math.max(line.left:GetStringHeight(), line.right:GetStringHeight()))
                + (line.kind == "title" and 6 or 5)
        end
    end
    for index = tip.used + 1, #tip.lines do
        local line = tip.lines[index]
        line.left:SetText("") line.right:SetText("") line.icon:Hide() line.rule:Hide()
    end
    tip:SetSize(width + PAD * 2, y + PAD - 4)
end

local function PlaceTip(owner, side)
    tip:ClearAllPoints()
    if side == "above" then
        tip:SetPoint("BOTTOM", owner, "TOP", 0, 6)
    else
        local right = (owner:GetRight() or 0) * owner:GetEffectiveScale()
        local screen = UIParent:GetWidth() * UIParent:GetEffectiveScale()
        local fits = right + 8 + tip:GetWidth() * tip:GetEffectiveScale() <= screen
        -- "outside" stays off the window for as long as there's room beside it.
        if not fits or side ~= "outside" and right > screen * 0.7 then
            tip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -8, 4)
        else
            tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 4)
        end
    end
end

function ui.ShowTip(owner, build, side)
    tip.used = 0
    tip:SetScale(ns.db.scale)
    tip.owner, tip.build, tip.side = owner, build, side
    build(tip)
    if tip.used == 0 then
        ui.HideTip()
        return
    end
    LayOutTip()
    PlaceTip(owner, side)
    if not tip:IsShown() then tip:SetAlpha(0) end
    ui.Fade(tip, true, 0.1)
end

function ui.HideTip(owner)
    if owner and tip.owner ~= owner then return end
    ui.StopAnimation(tip)
    tip.owner, tip.build = nil, nil
    tip:Hide()
end

local function RefreshTip()
    if tip:IsShown() and tip.owner and tip.owner:IsVisible() then ui.ShowTip(tip.owner, tip.build, tip.side) end
end
ns.On("StatsChanged", RefreshTip)
ns.On("StatsSame", RefreshTip)

-- Shows a tooltip while the mouse is over a frame. build(tip) adds the lines.
function ui.Hover(frame, build, side)
    frame:EnableMouse(true)
    frame:HookScript("OnEnter", function(self) ui.ShowTip(self, build, side) end)
    frame:HookScript("OnLeave", function(self) ui.HideTip(self) end)
    frame:HookScript("OnHide", function(self) ui.HideTip(self) end)
end

-- The words of a text that may be a function. The function can return nothing, for nothing to show.
local function Words(text)
    if type(text) == "function" then return text() end
    return text
end

-- The common case: a title and a sentence. Either can be a function.
function ui.Explain(frame, title, text, side)
    ui.Hover(frame, function(t)
        t:Title(Words(title))
        local words = Words(text)
        if words then t:Text(words) end
    end, side)
end

-- The line in a right-click menu that hides the tips about clicking and dragging, or brings them back.
function ui.HintItem()
    return { text = ns.db.hints and L.HINTS_HIDE or L.HINTS_SHOW, color = "muted", run = function()
        ns.db.hints = not ns.db.hints
        ns.Fire("SettingsChanged")
    end }
end

-- Buttons ----------------------------------------------------------------------------------------
-- A layer that fades in under the mouse.
local function Glow(button, name, alpha)
    local glow = theme.Texture(button, "ARTWORK", -1)
    glow:SetAllPoints()
    theme.Paint(glow, name)
    glow:SetAlpha(0)
    button:HookScript("OnEnter", function()
        ui.Animate(glow, 0.12, function(part) glow:SetAlpha(alpha * part) end)
    end)
    button:HookScript("OnLeave", function()
        local from = glow:GetAlpha()
        ui.Animate(glow, 0.2, function(part) glow:SetAlpha(from * (1 - part)) end)
    end)
    return glow
end
ui.Glow = Glow

-- Buttons as wide as their words, measured again when the font changes.
local growing = setmetatable({}, { __mode = "k" })
ns.On("ThemeChanged", function() for button, least in pairs(growing) do button:FitText(least) end end)

function ui.Button(parent, text, width, run, quiet)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width or 80, 26)
    button.back = theme.Texture(button, "BACKGROUND")
    button.back:SetAllPoints()
    if quiet then theme.Paint(button.back, "field") else theme.Fade(button.back, "buttonTop", "buttonBottom") end
    button.edge = theme.Border(button, "border")
    if not quiet then
        theme.Shade(button, "black", 0, 0.30, "BACKGROUND", 2, "bottom", 1)
        theme.Bevel(button, 0.12, 0.5)
    end
    button.label = theme.Label(button, "Body", quiet and "text" or "buttonText", "CENTER")
    button.label:SetPoint("LEFT", 6, 0)
    button.label:SetPoint("RIGHT", -6, 0)
    button.label:SetText(text)
    Glow(button, "accent", 0.16)
    button:SetScript("OnMouseDown", function(self) self.label:SetPoint("LEFT", 6, -1) end)
    button:SetScript("OnMouseUp", function(self) self.label:SetPoint("LEFT", 6, 0) end)
    button:SetScript("OnClick", function(self, ...)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        run(self, ...)
    end)
    local function Fit(self) theme.Shrink(self.label, self:GetWidth() - 12) end
    function button:SetText(newText)
        self.label:SetText(newText)
        Fit(self)
    end
    function button:FitText(least)
        growing[self] = least or 60
        local wide = math.max(growing[self], math.ceil(theme.TextWidth(self.label)) + 24)
        self:SetWidth(wide)
        Fit(self)
        return wide
    end
    button:SetScript("OnSizeChanged", Fit)
    -- A pressed-in look, for a button that switches something on.
    function button:SetActive(active)
        self.edge:Paint(active and "accent" or "border")
        if active then theme.Paint(self.back, "active")
        elseif quiet then theme.Paint(self.back, "field") else theme.Fade(self.back, "buttonTop", "buttonBottom") end
    end
    return button
end

function ui.IconButton(parent, icon, size, run)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    button.icon = theme.Icon(button, icon, math.floor(size * 0.62), "headerText")
    button.icon:SetPoint("CENTER")
    button.mark = theme.Line(button, "accent", true, 2, "OVERLAY")
    button.mark:SetPoint("BOTTOMLEFT")
    button.mark:SetPoint("BOTTOMRIGHT")
    button.mark:Hide()
    Glow(button, "accent", 0.14)
    button:SetScript("OnClick", function(self, ...)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        run(self, ...)
    end)
    function button:SetActive(active)
        self.mark:SetShown(active)
        theme.Tint(self.icon, active and "accent" or "headerText")
    end
    return button
end

-- Two or more choices side by side with the chosen one lit, so one click changes it. choices: { key, text(), short(), icon }.
-- FitTo(room) uses the short words when the long ones don't fit.
function ui.Switch(parent, choices, get, set)
    local switch = CreateFrame("Frame", nil, parent)
    switch:SetHeight(26)
    theme.Block(switch, "field")
    switch.edge = theme.Border(switch, "border", 1, "OVERLAY")
    switch.lit = theme.Texture(switch, "BORDER")
    theme.Fade(switch.lit, "buttonTop", "buttonBottom")
    switch.under = theme.Line(switch, "accent", true, 2, "ARTWORK")
    switch.parts = {}
    for index, choice in ipairs(choices) do
        local part = CreateFrame("Button", nil, switch)
        part.choice = choice
        part.label = theme.Label(part, "Body", "text", "CENTER")
        if choice.icon then
            part.icon = theme.Texture(part, "ARTWORK")
            part.icon:SetTexture(choice.icon)
            part.icon:SetSize(14, 14)
            part.label:SetPoint("CENTER", 8, 0)
            part.icon:SetPoint("RIGHT", part.label, "LEFT", -3, 0)
        else
            part.label:SetPoint("CENTER")
        end
        Glow(part, "accent", 0.12)
        part:SetScript("OnClick", function()
            if get() == choice[1] then return end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            set(choice[1])
            switch:Refresh()
        end)
        switch.parts[index] = part
    end
    local function Light(part, now)
        local x, width = part.x or 0, part:GetWidth()
        if switch.x == x and switch.width == width then return end
        local fromX, fromWidth = switch.x or x, switch.width or width
        ui.Animate(switch, now and 0 or 0.18, function(progress)
            switch.x, switch.width = fromX + (x - fromX) * progress, fromWidth + (width - fromWidth) * progress
            switch.lit:SetPoint("TOPLEFT", switch.x, 0)
            switch.lit:SetSize(switch.width, 26)
            switch.under:SetPoint("BOTTOMLEFT", switch.x, 0)
            switch.under:SetWidth(switch.width)
        end)
    end
    function switch:Refresh(now)
        for _, part in ipairs(self.parts) do
            local chosen = get() == part.choice[1]
            theme.Ink(part.label, chosen and "buttonText" or "muted")
            if part.icon then part.icon:SetAlpha(chosen and 1 or 0.55) end
            if chosen then Light(part, now) end
        end
    end
    function switch:FitTo(room)
        local function Lay(which, share)
            local x = 0
            for _, part in ipairs(self.parts) do
                part.label:SetText(part.choice[which]())
                local width = math.ceil(theme.TextWidth(part.label)) + (part.icon and 17 or 0) + 20
                if share then
                    width = share
                    theme.Shrink(part.label, width - (part.icon and 17 or 0) - 8)
                else
                    theme.Shrink(part.label, width)
                end
                part.x = x
                part:ClearAllPoints()
                part:SetPoint("TOPLEFT", x, 0)
                part:SetSize(width, 26)
                x = x + width
            end
            return x
        end
        local width = Lay(2)
        if width > room then width = Lay(3) end
        if width > room then width = Lay(3, math.floor(room / #self.parts)) end
        local resized = math.abs(self:GetWidth() - width) > 0.5
        self:SetWidth(width)
        self:Refresh(resized)
    end
    return switch
end

-- A cross that closes one of the game's own panels. The cross you see is Heroique's. The game's close button lies on top of
-- it without showing, because only the game may close its panels in a fight. If the game's button ever ends up out of reach,
-- the cross does the closing itself, which addons are allowed to do outside a fight; close() then puts Heroique's window
-- away. Call Restore each time the window opens, in case another addon has moved the game's button since.
function ui.CloseCross(parent, panel, button, close)
    local cross = ui.IconButton(parent, "IconClose", 28, function()
        if panel:IsShown() and not InCombatLockdown() then HideUIPanel(panel) end
        if not panel:IsShown() or InCombatLockdown() then close() end
    end)
    function cross.Restore()
        if not button then return end
        button:SetIgnoreParentAlpha(true)
        button:SetAlpha(1)
        for _, part in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
            local texture = button["Get" .. part .. "Texture"] and button["Get" .. part .. "Texture"](button)
            if texture then texture:SetAlpha(0) end
        end
        button:SetFrameStrata("HIGH")
        button:SetFrameLevel(cross:GetFrameLevel() + 50)
        button:EnableMouse(true)
        button:ClearAllPoints()
        button:SetAllPoints(cross)
        button:Show()
    end
    -- Out of the way, while the game's panel is still up behind a window of ours that isn't.
    function cross.Release() if button then button:Hide() end end
    ui.Explain(cross, L.CLOSE, nil, "above")
    if button then
        cross.Restore()
        button:HookScript("OnEnter", function() cross:GetScript("OnEnter")(cross) end)
        button:HookScript("OnLeave", function() cross:GetScript("OnLeave")(cross) end)
    end
    return cross
end

-- Menus ------------------------------------------------------------------------------------------
-- One list, shared by every dropdown. Rows: { text, note, selected, run, header, color, sample, font }. sample: the name
-- of a font, to be written in that font.
local menu, catcher
local ROW = 22

local SEARCH = 30

local function BuildMenu()
    -- Covers the screen behind the list, so a click anywhere else closes it.
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyDown")
    catcher:SetScript("OnClick", function() ui.CloseMenu() end)
    catcher:Hide()
    menu = CreateFrame("Frame", nil, catcher)
    menu:SetFrameLevel(catcher:GetFrameLevel() + 5)
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    theme.Block(menu, "window")
    theme.Border(menu, "headerRule")
    menu.scroll = ui.Scroll(menu)
    menu.rows = {}

    -- For long lists: a box to type in at the top.
    local box = CreateFrame("EditBox", nil, menu)
    menu.search = box
    box:SetPoint("TOPLEFT", 6, -6)
    box:SetPoint("TOPRIGHT", -6, -6)
    box:SetHeight(24)
    box:SetAutoFocus(false)
    box:SetFontObject(theme.fonts.Body)
    box:SetTextInsets(8, 24, 0, 0)
    box:SetMaxLetters(40)
    theme.Block(box, "field")
    box.edge = theme.Border(box, "border")
    box.hint = theme.Label(box, "Body", "muted")
    box.hint:SetPoint("LEFT", 8, 0)
    box.clear = ui.IconButton(box, "IconClose", 20, function() box:SetText("") end)
    box.clear:SetPoint("RIGHT", -2, 0)
    box:SetScript("OnTextChanged", function(self)
        local words = self:GetText()
        self.hint:SetShown(words == "")
        self.clear:SetShown(words ~= "")
        if menu.Fill then menu.Fill(words) end
    end)
    box:SetScript("OnEditFocusGained", function(self) self.edge:Paint("accent") end)
    box:SetScript("OnEditFocusLost", function(self) self.edge:Paint("border") end)
    box:SetScript("OnEscapePressed", function() ui.CloseMenu() end)
    -- Enter takes the first match.
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if self:GetText() == "" then return end
        for _, row in ipairs(menu.rows) do if row:IsShown() and row.run then return row:Click() end end
    end)
    menu.none = theme.Label(menu, "Body", "muted", "CENTER")
    menu.none:SetPoint("TOP", 0, -SEARCH - 16)

    -- One line that stays at the bottom while the rest scrolls.
    menu.foot = CreateFrame("Button", nil, menu)
    menu.foot:SetPoint("BOTTOMLEFT", 1, 1)
    menu.foot:SetPoint("BOTTOMRIGHT", -1, 1)
    menu.foot:SetHeight(ROW + 6)
    menu.foot.rule = theme.Line(menu.foot, "border", true)
    menu.foot.rule:SetPoint("TOPLEFT")
    menu.foot.rule:SetPoint("TOPRIGHT")
    menu.foot.label = theme.Label(menu.foot, "Body", "accent")
    menu.foot.label:SetPoint("LEFT", 24, 0)
    Glow(menu.foot, "accent", 0.16)
    menu.foot:SetScript("OnClick", function(self)
        if not self.run then return end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        local run = self.run
        ui.CloseMenu()
        run()
    end)
end

local function MenuRow(index)
    local row = menu.rows[index]
    if row then return row end
    row = CreateFrame("Button", nil, menu.scroll.content)
    row:SetHeight(ROW)
    row.label = theme.Label(row, "Body")
    row.label:SetPoint("LEFT", 24, 0)
    row.note = theme.Label(row, "Small", "muted", "RIGHT")
    row.note:SetPoint("RIGHT", -10, 0)
    row.tick = theme.Icon(row, "IconCheck", 12, "accent")
    row.tick:SetPoint("LEFT", 7, 0)
    row.rule = theme.Line(row, "border", true)
    row.rule:SetPoint("TOPLEFT", 8, 0)
    row.rule:SetPoint("TOPRIGHT", -8, 0)
    row.picks = {}
    Glow(row, "accent", 0.16)
    row:SetScript("OnClick", function(self)
        if self.Action then
            -- The game's own button does this one, and it can't be there in a fight.
            if InCombatLockdown() then
                ui.CloseMenu()
                ns.panels.Say(L.PANELS.FIGHT)
            end
            return
        end
        local run = self.run
        if not run then return end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if not self.keepOpen then ui.CloseMenu() end
        run()
    end)
    menu.rows[index] = row
    return row
end

function ui.CloseMenu()
    if not catcher then return end
    menu.search:ClearFocus()
    catcher:Hide()
end

function ui.MenuOpen() return catcher ~= nil and catcher:IsShown() end

-- Tooltips and menus belong to the game's interface, which Showcase hides; while it's open they move to its own screen.
function ui.SetHost(host)
    if not menu then BuildMenu() end
    ui.CloseMenu()
    ui.HideTip()
    for frame, strata in pairs({ [tip] = "TOOLTIP", [catcher] = "FULLSCREEN_DIALOG" }) do
        frame:SetParent(host)
        frame:SetFrameStrata(strata)
    end
    catcher:SetAllPoints(host)
    menu:SetFrameLevel(catcher:GetFrameLevel() + 5)
end

-- Whether every word typed is in the text. Capitals don't matter.
local function Matches(text, words)
    text = text:lower()
    for word in words:lower():gmatch("%S+") do if not text:find(word, 1, true) then return false end end
    return true
end

-- A row of small buttons in a menu. picks: { text or icon, selected, run }; without run it's greyed out.
local PICK = 20
local function FillPicks(row, item)
    local picks = item.picks or {}
    -- Two such rows start at the same place, unless a name is too long for that.
    local x = item.text ~= "" and math.max(math.floor(78 * theme.TextScale()), math.ceil(row.label:GetStringWidth()) + 34) or 24
    for index, pick in ipairs(picks) do
        local button = row.picks[index]
        if not button then
            button = CreateFrame("Button", nil, row)
            button:SetSize(PICK, ROW - 5)
            theme.Block(button, "field")
            button.edge = theme.Border(button, "border")
            button.label = theme.Label(button, "Small", "text", "CENTER")
            button.label:SetPoint("CENTER")
            button.icon = theme.Texture(button, "ARTWORK")
            button.icon:SetSize(13, 13)
            button.icon:SetPoint("CENTER")
            Glow(button, "accent", 0.2)
            button:SetScript("OnClick", function(self)
                if not self.run then return end
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                local run = self.run
                ui.CloseMenu()
                run()
            end)
            row.picks[index] = button
        end
        button.run = pick.run
        button.label:SetText(pick.text or "")
        button.icon:SetTexture(pick.icon)
        button.icon:SetShown(pick.icon ~= nil)
        button.edge:Paint(pick.selected and "accent" or "border")
        theme.Ink(button.label, pick.selected and "accent" or "text")
        button:SetAlpha((pick.run or pick.selected) and 1 or 0.4)
        button:SetPoint("LEFT", x, 0)
        button:Show()
        x = x + PICK + 3
    end
    for index = #picks + 1, #row.picks do row.picks[index]:Hide() end
    return x + 7
end

local function FillRow(index, item)
    local row = MenuRow(index)
    row.run, row.keepOpen = item.run, item.keepOpen
    -- What only the game's own button may do (see panels.Secure).
    row.Action, row.After = item.action, item.action and function()
        ui.CloseMenu()
        if item.after then item.after() end
    end or nil
    if item.action and not row.secure then
        row.secure = true
        ns.panels.Secure(row, true)
    end
    row.rule:SetShown(item.rule and true or false)
    theme.SetFont(row.label, item.header and "Small" or "Body")
    theme.Ink(row.label, item.header and "accent" or item.color or "text")
    row.label:SetText(item.text)
    -- A font's name is written in that font, on a label of its own: once a label has been given a font file, the next menu
    -- to use the row would be stuck with it.
    row.label:SetShown(not item.sample)
    if item.sample and not row.sample then
        row.sample = theme.Label(row, "Body")
        row.sample:SetPoint("LEFT", 24, 0)
    end
    if row.sample then row.sample:SetShown(item.sample or false) end
    if item.sample then
        theme.Sample(row.sample, item.font)
        row.sample:SetText(item.text)
    end
    row.note:SetText(item.note or "")
    row.tick:SetShown(item.selected and true or false)
    row:EnableMouse(item.run ~= nil or item.action ~= nil)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
    row:SetPoint("RIGHT", menu.scroll.content, "RIGHT")
    row:Show()
    local picks = FillPicks(row, item)
    if item.picks then return picks end
    return (item.sample and row.sample or row.label):GetStringWidth() + row.note:GetStringWidth() + 54
end

-- The rows that match what's typed, under the headings they belong to. A heading that matches brings all its rows.
local function Found(items, words)
    if words:match("^%s*$") then return items end
    local found, header, shown = {}, nil, false
    for _, item in ipairs(items) do
        if item.header then
            header, shown = item, false
        elseif Matches((header and header.text or "") .. " " .. item.text .. " " .. (item.words or ""), words) then
            if header and not shown then found[#found + 1], shown = header, true end
            found[#found + 1] = item
        end
    end
    return found
end

-- options: search (what the empty search box says; no box without it) and foot ({ text, run }, a line that stays at the
-- bottom; greyed out without run). items.most: how many rows show before it scrolls.
function ui.OpenMenu(owner, items, width, above, options)
    if not menu then BuildMenu() end
    if catcher:IsShown() and menu.owner == owner then return ui.CloseMenu() end
    menu.owner = owner
    ui.HideTip()
    local search, foot = options and options.search, options and options.foot
    local top, bottom = search and SEARCH + 5 or 5, foot and ROW + 9 or 5
    local widest = width or owner:GetWidth()
    for index, item in ipairs(items) do widest = math.max(widest, FillRow(index, item)) end
    menu.foot:SetShown(foot ~= nil)
    if foot then
        menu.foot.label:SetText(foot.text)
        theme.Ink(menu.foot.label, foot.run and "accent" or "muted")
        menu.foot.run = foot.run
        menu.foot:EnableMouse(foot.run ~= nil)
        widest = math.max(widest, menu.foot.label:GetStringWidth() + 40)
    end
    local height = math.min(#items, search and 13 or items.most or 14) * ROW + top + bottom
    menu:SetScale(ns.db.scale)
    menu:SetSize(widest, height)
    menu.scroll:SetPoint("TOPLEFT", 1, -top)
    menu.scroll:SetPoint("BOTTOMRIGHT", -1, bottom)
    menu.scroll.content:SetWidth(widest - 2)
    menu:ClearAllPoints()
    -- Down from the button, or up if only that side has room.
    local host = catcher:GetEffectiveScale()
    local scale = owner:GetEffectiveScale() / host
    local below, over = (owner:GetBottom() or 0) * scale, catcher:GetHeight() - (owner:GetTop() or 0) * scale
    local tall = height * menu:GetEffectiveScale() / host + 6
    if above or (tall > below and over > below) then
        menu:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 4)
    else
        menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    end
    menu.Fill = nil
    menu.search:SetShown(search ~= nil)
    menu.search:SetText("")
    local function Fill(words)
        local found = search and Found(items, words) or items
        for index, item in ipairs(found) do FillRow(index, item) end
        for index = #found + 1, #menu.rows do menu.rows[index]:Hide() end
        menu.none:SetShown(#found == 0)
        if #found == 0 then menu.none:SetText(L.NOTHING_FOUND) end
        menu.scroll:SetContentHeight(#found * ROW)
        menu.scroll:ScrollTo(0, true)
    end
    catcher:Show()
    Fill("")
    if search then
        local color = theme.colors.text
        menu.search:SetTextColor(color[1], color[2], color[3])
        menu.search.hint:SetText(search)
        menu.search.hint:Show()
        menu.search.clear:Hide()
        menu.Fill = Fill
        -- Ready to type, except in a fight, where the keys are needed for something else.
        if not InCombatLockdown() then menu.search:SetFocus() end
    end
    ui.Fade(menu, true, 0.12)
end

-- items() returns the rows, text() what the closed box says.
function ui.Dropdown(parent, width, text, items)
    local box = CreateFrame("Button", nil, parent)
    box:SetSize(width, 26)
    theme.Block(box, "field")
    box.edge = theme.Border(box, "border")
    box.label = theme.Label(box, "Body")
    box.label:SetPoint("LEFT", 9, 0)
    box.arrow = theme.Icon(box, "IconDown", 9, "muted")
    box.arrow:SetPoint("RIGHT", -8, 0)
    box.note = theme.Label(box, "Small", "muted", "RIGHT")
    box.note:SetPoint("RIGHT", box.arrow, "LEFT", -6, 0)
    Glow(box, "accent", 0.1)
    box:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ui.OpenMenu(self, items())
    end)
    -- The label comes first: the note beside it only shows where there's room for all of it.
    local function Fit(self)
        local room = self:GetWidth() - 9 - 9 - 8 - 6
        local label = math.ceil(theme.TextWidth(self.label)) + 1
        self.note:SetShown(label + 6 + self.note:GetUnboundedStringWidth() <= room)
        self.label:SetWidth(math.max(1, math.min(label, room)))
        theme.Shrink(self.label, room)
    end
    function box:Refresh()
        local label, note = text()
        self.label:SetText(label or "")
        self.note:SetText(note or "")
        Fit(self)
    end
    box:SetScript("OnSizeChanged", Fit)
    return box
end

-- Check boxes and number fields ------------------------------------------------------------------
-- text can be a function. usable: for a box that may have nothing to do at the moment. It's greyed out until there is, and
-- can only be unticked.
function ui.Check(parent, text, get, set, usable)
    local check = CreateFrame("Button", nil, parent)
    check:SetHeight(22)
    check.box = CreateFrame("Frame", nil, check)
    check.box:SetSize(15, 15)
    check.box:SetPoint("LEFT", 0, 0)
    theme.Block(check.box, "field")
    check.edge = theme.Border(check.box, "border")
    check.tick = theme.Icon(check.box, "IconCheck", 13, "accent", "OVERLAY")
    check.tick:SetPoint("CENTER")
    check.label = theme.Label(check, "Body")
    check.label:SetPoint("LEFT", check.box, "RIGHT", 8, 0)
    check:HookScript("OnEnter", function(self) self.edge:Paint("accent") end)
    check:HookScript("OnLeave", function(self) self.edge:Paint("border") end)
    function check:Refresh()
        local works = not usable or usable()
        self.tick:SetShown(get() and true or false)
        self.label:SetText(Words(text))
        if self.room then theme.Shrink(self.label, self.room) end
        self:SetAlpha(works and 1 or 0.45)
        self:SetWidth(23 + math.ceil(self.label:GetStringWidth()) + 6)
    end
    check:SetScript("OnClick", function(self)
        local on = not get()
        if on and usable and not usable() then return end
        PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        set(on)
        self:Refresh()
    end)
    check:Refresh()
    return check
end

-- A number to type in, with - and + beside it. options: low, high, step, suffix, width.
function ui.Number(parent, get, set, options)
    local field = CreateFrame("Frame", nil, parent)
    local boxWidth = options.width or 52
    field:SetSize(boxWidth + 52, 24)
    local box = CreateFrame("EditBox", nil, field)
    field.box = box
    box:SetSize(boxWidth, 24)
    box:SetPoint("LEFT", 26, 0)
    box:SetAutoFocus(false)
    box:SetFontObject(theme.fonts.Number)
    box:SetJustifyH("CENTER")
    theme.Block(box, "field")
    local edge = theme.Border(box, "border")
    local function Clean(value) return ns.formulas.Clamp(value, options.low, options.high) end
    function field:Refresh()
        if box:HasFocus() then return end
        box:SetText(ns.stats.Comma(get()) .. (options.suffix or ""))
        local color = theme.colors.text
        box:SetTextColor(color[1], color[2], color[3])
        box:SetCursorPosition(0)
    end
    local function Commit()
        local digits = box:GetText():gsub("[^%d]", "")
        local value = tonumber(digits)
        box:ClearFocus()
        if value then set(Clean(value)) end
        field:Refresh()
    end
    box:SetScript("OnEditFocusGained", function(self)
        self:SetText(tostring(math.floor(get() + 0.5)))
        self:HighlightText()
        edge:Paint("accent")
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        edge:Paint("border")
        field:Refresh()
    end)
    box:SetScript("OnEnterPressed", Commit)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    for _, side in ipairs({ { "LEFT", "-", -1 }, { "RIGHT", "+", 1 } }) do
        local button = ui.Button(field, side[2], 24, function()
            local value, step = math.floor(get() + 0.5), options.step or 1
            -- From 103 with a step of 5, + goes to 105 and - to 100.
            value = side[3] > 0 and (math.floor(value / step) + 1) * step or (math.ceil(value / step) - 1) * step
            set(Clean(value))
            field:Refresh()
        end, true)
        button:SetSize(24, 24)
        button:SetPoint(side[1])
    end
    return field
end

-- Bars -------------------------------------------------------------------------------------------
-- A track with a fill that glides to its value.
function ui.Bar(parent, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(height or 10)
    theme.Block(bar, "cardField")
    bar.fill = theme.Texture(bar, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    theme.Shade(bar, "black", 0.45, 0.05, "BACKGROUND", 2)
    bar.shine, bar.shadow = theme.Gloss(bar.fill)
    theme.Border(bar, "black", 1, "OVERLAY", 0.7)
    bar.part = 0
    local function Draw(part)
        bar.part = part
        local width = bar:GetWidth() * part
        local shown = width > 0.5
        bar.fill:SetShown(shown)
        bar.shine:SetShown(shown)
        bar.shadow:SetShown(shown)
        bar.fill:SetWidth(math.max(0.5, width))
    end
    bar:SetScript("OnSizeChanged", function() Draw(bar.part) end)
    function bar:SetPart(part, color)
        theme.Paint(self.fill, color or "ink")
        part = ns.formulas.Clamp(part, 0, 1)
        local from = self.part
        if math.abs(from - part) < 0.001 or not self:IsVisible() then
            ui.StopAnimation(self)
            return Draw(part)
        end
        ui.Animate(self, 0.35, function(progress) Draw(from + (part - from) * progress) end)
    end
    return bar
end

-- Scrolling --------------------------------------------------------------------------------------
-- A list that glides under the mouse wheel. Its slim bar shows while you scroll, while you point at the right edge, and for a
-- moment when there turns out to be more to see. The rest of the time both sides of the page look the same.
-- The bar stands in the middle of the margin on the right, which is as wide as the one on the left: BAR is how far the
-- scroll frame stays from the edge for that, and ui.BarRoom what its contents leave free.
local BAR = 5
function ui.BarRoom(margin) return margin - BAR end
function ui.PlaceScroll(scroll, bottom) scroll:SetPoint("BOTTOMRIGHT", -BAR, bottom) end

function ui.Scroll(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll.content = CreateFrame("Frame", nil, scroll)
    scroll.content:SetSize(10, 10)
    scroll:SetScrollChild(scroll.content)
    scroll:EnableMouseWheel(true)
    scroll.target, scroll.height = 0, 0

    local track = CreateFrame("Frame", nil, scroll)
    track:SetWidth(3)
    track:SetPoint("TOPRIGHT", -2, -2)
    track:SetPoint("BOTTOMRIGHT", -2, 2)
    track:SetFrameLevel(scroll:GetFrameLevel() + 20)
    track:SetAlpha(0)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(3)
    thumb:SetHitRectInsets(-4, -4, 0, 0)
    thumb:EnableMouse(false)
    local paint = theme.Block(thumb, "muted", "ARTWORK", 0, 0.55)
    scroll.track = track

    local function Range() return math.max(0, scroll.height - scroll:GetHeight()) end
    local lit, near, last = false, false, 0
    local function Rest()
        if not lit then return end
        if near or thumb.held or GetTime() - last < 0.85 then return ns.Soon(track, 0.3, Rest) end
        lit = false
        thumb:EnableMouse(false)
        ui.Animate(track, 0.4, function(part) track:SetAlpha(1 - part) end)
    end
    -- Shows the bar for a moment.
    function scroll:ShowBar()
        last = GetTime()
        if Range() <= 1 or lit then return end
        lit = true
        thumb:EnableMouse(true)
        local from = track:GetAlpha()
        ui.Animate(track, 0.12, function(part) track:SetAlpha(from + (1 - from) * part) end)
        ns.Soon(track, 0.9, Rest)
    end
    -- The strip along the edge that brings it up. It only feels the mouse; clicks go to what's under it.
    local strip = CreateFrame("Frame", nil, scroll)
    strip:SetWidth(9)
    strip:SetPoint("TOPRIGHT")
    strip:SetPoint("BOTTOMRIGHT")
    strip:SetFrameLevel(scroll:GetFrameLevel() + 19)
    -- What's under it still lights up. The game only allows that outside a fight; without it the strip stays out of the way.
    if not InCombatLockdown() then
        strip:EnableMouse(true)
        strip:SetMouseClickEnabled(false)
        strip:SetPropagateMouseMotion(true)
    end
    local function Near(on)
        near = on
        scroll:ShowBar()
    end
    strip:SetScript("OnEnter", function() Near(true) end)
    strip:SetScript("OnLeave", function() Near(false) end)
    thumb:SetScript("OnEnter", function()
        Near(true)
        theme.Paint(paint, "accent", 0.8)
    end)
    thumb:SetScript("OnLeave", function()
        Near(false)
        if not thumb.held then theme.Paint(paint, "muted", 0.55) end
    end)
    local function Draw()
        local range, view = Range(), scroll:GetHeight()
        track:SetShown(range > 1)
        strip:SetShown(range > 1)
        if range > 1 and not scroll.more then scroll:ShowBar() end -- there's more than you see
        scroll.more = range > 1
        if range <= 1 or view <= 0 then return end
        local length = math.max(24, (view - 4) * view / scroll.height)
        thumb:SetHeight(length)
        thumb:SetPoint("TOP", 0, -(view - 4 - length) * scroll:GetVerticalScroll() / range)
    end
    function scroll:ScrollTo(offset, now)
        self.target = ns.formulas.Clamp(offset, 0, Range())
        local from, to = self:GetVerticalScroll(), self.target
        if now or math.abs(from - to) < 0.5 then
            ui.StopAnimation(self)
            self:SetVerticalScroll(to)
            return Draw()
        end
        ui.Animate(self, 0.22, function(part)
            self:SetVerticalScroll(from + (to - from) * part)
            Draw()
        end)
    end
    -- An answer to the mouse wheel.
    function scroll:Wheel(offset)
        self:ScrollTo(offset)
        self:ShowBar()
    end
    function scroll:SetContentHeight(height)
        self.height = height
        self.content:SetHeight(math.max(1, height))
        self:ScrollTo(self.target, true)
    end
    scroll:SetScript("OnMouseWheel", function(self, delta) self:Wheel(self.target - delta * 66) end)
    scroll:SetScript("OnShow", function(self) self:ShowBar() end)
    scroll:SetScript("OnSizeChanged", function(self)
        self:ScrollTo(self.target, true)
        if self.Resized then self:Resized() end
    end)
    thumb:SetScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        self.held, self.from, self.start = true, scroll:GetVerticalScroll(), y / self:GetEffectiveScale()
        self:SetScript("OnUpdate", function()
            local _, now = GetCursorPosition()
            local moved = self.start - now / self:GetEffectiveScale()
            local free = scroll:GetHeight() - 4 - self:GetHeight()
            if free > 0 then scroll:ScrollTo(self.from + moved * Range() / free, true) end
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self)
        self.held = false
        self:SetScript("OnUpdate", nil)
        if not self:IsMouseOver() then theme.Paint(paint, "muted", 0.55) end
        scroll:ShowBar()
    end)
    return scroll
end

-- A card with a title, a rule under it and room for whatever a page puts in it.
-- Lifts a box off the page with shade rather than light, so that dark themes stay as dark as they are.
function ui.Raise(box)
    theme.Shade(box, "black", 0, 0.24, "BACKGROUND", 3)
    theme.Bevel(box, 0.05, 0.5)
    local drop = theme.Texture(box, "BACKGROUND", -3)
    drop:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 1, 0)
    drop:SetPoint("BOTTOMRIGHT", 1, -4)
    theme.Fade(drop, "black", "black", 0.5, 0)
end

function ui.Card(parent, title)
    local card = CreateFrame("Frame", nil, parent)
    theme.Block(card, "card")
    card.edge = theme.Border(card, "cardLine")
    ui.Raise(card)
    -- The strip behind the title.
    local strip = theme.Texture(card, "BACKGROUND", 4)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", -1, -29)
    theme.Fade(strip, "black", "black", 0.30, 0.10, true)
    card.title = theme.Label(card, "Title", "cardHeading")
    card.title:SetPoint("TOPLEFT", 11, -9)
    card.title:SetText(title or "")
    card.note = theme.Label(card, "Small", "cardMuted", "RIGHT")
    card.note:SetPoint("TOPRIGHT", -11, -11)
    card.rule = theme.Line(card, "cardRule", true)
    theme.Fade(card.rule, "cardHeading", "cardHeading", 0.45, 0.04, true)
    card.rule:SetPoint("TOPLEFT", 11, -29)
    card.rule:SetPoint("TOPRIGHT", -11, -29)
    return card
end
