local _, ns = ...

-- The first-time guide: a few short steps in a page attached to the right side of your panel, which changes as you choose. It
-- moves, closes and opens again with the panel, at the step where you were. It can be skipped at any point and opened again
-- from Settings.
local theme, ui, L, api = ns.theme, ns.ui, ns.L, ns.api

local setup = {}
ns.setup = setup

local WIDTH, PAD, GAP = 400, 20, 14 -- the gap has room for the tab that folds the stats
local frame, step
local running = false -- open, or waiting for the panel to come back

-- Addons whose jobs Heroique does too. Named only if they're running.
local REPLACED = { "ExtendedCharacterStats", "Ranker" }

local function Doubles()
    local names = {}
    for _, name in ipairs(REPLACED) do
        if api.IsAddOnLoaded(name) then names[#names + 1] = (api.GetAddOnMetadata(name, "Title") or name):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    end
    return names
end

local STEPS = {
    { "theme", function() return { { "text", text = L.GUIDE.theme[2] }, { "themes", columns = 4 }, ns.settings.ThemeClass(), { "accent" }, ns.settings.AccentClass() } end },
    { "text", function()
        local list = ns.settings.Fonts()
        table.insert(list, 1, { "text", text = L.GUIDE.text[2] })
        return list
    end },
    { "name", function()
        local list = ns.settings.Header()
        table.insert(list, 1, { "text", text = L.GUIDE.name[2] })
        list[#list + 1] = { "choice", key = "nameColor", choices = function()
            return { { "theme", L.NAME_COLORS.theme }, { "class", L.NAME_COLORS.class } }
        end }
        return list
    end },
    { "size", function()
        local list = ns.settings.Size()
        table.insert(list, 1, { "text", text = L.GUIDE.size[2] })
        return list
    end },
    { "gear", function()
        return { { "text", text = function() return ns.swap.ItemRackOn() and L.GUIDE.itemrack or L.GUIDE.gear[2] end },
            { "check", key = "itemLevels" }, { "check", key = "durability" }, { "check", key = "resistances" },
            { "text", text = L.GUIDE.stats }, { "check", key = "buffChanges" },
            { "text", text = L.GUIDE.showcase }, { "check", key = "showcase.afk" }, { "check", key = "showcase.guild" } }
    end },
    { "done", function()
        return { { "text", text = L.GUIDE.done[2], color = "text" },
            { "text", color = "accent", when = function() return #Doubles() > 0 end, text = function()
                return L.GUIDE.doubles:format(table.concat(Doubles(), L.AND))
            end } }
    end },
}

local function Finish()
    ns.db.setupDone = true
    running = false
    ui.CloseMenu()
    ui.Fade(frame, false, 0.18)
    -- The panel goes back to where it was before it made room.
    ns.window:MakeRoom(0)
end

local function Show(index)
    local before = step
    step = index
    local id = STEPS[index][1]
    frame.title:SetText(L.GUIDE[id][1])
    frame.count:SetText(L.STEP_OF:format(index, #STEPS))
    for dot, texture in ipairs(frame.dots) do theme.Paint(texture, dot <= index and "accent" or "border") end
    local sheet = frame.sheets[index]
    if not sheet then
        sheet = ns.settings.Sheet(frame.scroll.content, WIDTH - PAD * 2, STEPS[index][2]())
        frame.sheets[index] = sheet
    end
    for other, page in pairs(frame.sheets) do if other ~= index then page:Hide() end end
    sheet:Show()
    frame.scroll:SetContentHeight(sheet:Refresh())
    frame.back:SetShown(index > 1)
    frame.skip:SetShown(index < #STEPS)
    frame.next:SetText(index == #STEPS and L.GUIDE_FINISH or L.NEXT)
    if before == index then
        sheet:SetPoint("TOPLEFT")
        return
    end
    frame.scroll:ScrollTo(0, true)
    -- The next step comes in from the right, the one before from the left.
    local from = before and before > index and -24 or 24
    sheet:SetAlpha(0)
    ui.Animate("guideStep", 0.24, function(part)
        sheet:SetAlpha(part)
        sheet:SetPoint("TOPLEFT", from * (1 - part), 0)
    end)
end

-- As tall as the panel and the bar under it, and always at its side.
local function Fit()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", ns.window, "TOPRIGHT", GAP, 0)
    frame:SetPoint("BOTTOMLEFT", ns.window, "BOTTOMRIGHT", GAP, -ns.deck.Below())
end

local function Build()
    frame = CreateFrame("Frame", "HeroiqueSetupFrame", ns.window)
    setup.frame = frame
    frame:Hide()
    frame:SetWidth(WIDTH)
    frame:EnableMouse(true)
    Fit()
    for _, script in ipairs({ "OnShow", "OnHide" }) do frame:HookScript(script, function() ns.deck.Redock() end) end
    -- Where a screen is too narrow for both, it lies over the far side of the panel.
    frame:SetClampedToScreen(true)
    frame:SetFrameLevel(ns.window:GetFrameLevel() + 60)
    for index = 1, 4 do
        local ring = theme.Texture(frame, "BACKGROUND", -8)
        ring:SetPoint("TOPLEFT", -index * 2, index * 2)
        ring:SetPoint("BOTTOMRIGHT", index * 2, -index * 2 - 1)
        ring:SetColorTexture(0, 0, 0, 0.1)
    end
    theme.Block(frame, "window", "BACKGROUND", -6)
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(theme.HeaderHeight())
    frame.head = head
    theme.Fade(theme.Block(head, "headerTop"), "headerTop", "headerBottom")
    local rule = theme.Line(head, "headerRule", true)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    frame.icon = theme.Texture(head, "ARTWORK")
    frame.icon:SetTexture(theme.MEDIA .. "Heroique")
    frame.icon:SetSize(34, 34)
    frame.icon:SetPoint("LEFT", PAD - 4, 0)
    frame.title = theme.Label(head, "Name", "wordmark")
    frame.title:SetPoint("TOPLEFT", PAD + 40, -7)
    frame.title:SetPoint("RIGHT", -PAD, 0)
    frame.count = theme.Label(head, "Small", "headerMuted")
    frame.count:SetPoint("BOTTOMLEFT", PAD + 40, 8)

    frame.scroll = ui.Scroll(frame)
    frame.scroll:SetPoint("TOPLEFT", head, "BOTTOMLEFT", PAD, -12)
    frame.scroll:SetPoint("BOTTOMRIGHT", -8, 58)
    frame.scroll.content:SetWidth(WIDTH - PAD * 2)
    frame.sheets, frame.dots = {}, {}

    frame.next = ui.Button(frame, L.NEXT, 96, function() if step == #STEPS then Finish() else Show(step + 1) end end)
    frame.next:SetPoint("BOTTOMRIGHT", -PAD, 18)
    frame.back = ui.Button(frame, L.BACK, 80, function() Show(step - 1) end, true)
    frame.back:SetPoint("RIGHT", frame.next, "LEFT", -8, 0)
    frame.skip = ui.Button(frame, L.SKIP, 80, Finish, true)
    frame.skip:SetPoint("BOTTOMLEFT", PAD, 18)
    for index = 1, #STEPS do
        local dot = theme.Texture(head, "ARTWORK")
        dot:SetSize(16, 3)
        dot:SetPoint("BOTTOMRIGHT", -PAD - (#STEPS - index) * 21, 15)
        frame.dots[index] = dot
    end
    local edge = CreateFrame("Frame", nil, frame)
    edge:SetAllPoints()
    edge:SetFrameLevel(frame:GetFrameLevel() + 30)
    theme.Border(edge, "headerRule", 1, "OVERLAY", 0.75)
end

local function Appear(at)
    Show(at)
    ui.Fade(frame, true, 0.2)
    ns.window:MakeRoom(GAP + WIDTH)
end

function setup.Open()
    if not frame then Build() end
    step = nil
    running = true
    if ns.window.page and ns.window.page.id == "settings" then ns.window:ShowPage("character") end
    Appear(1)
end

ns.On("WindowOpened", function()
    if running then
        -- Closed with the panel halfway through: carry on there.
        local at = step or 1
        step = nil
        return Appear(at)
    end
    if ns.db.setupDone or InCombatLockdown() then return end
    C_Timer.After(0.3, function()
        if ns.window:IsShown() and not ns.db.setupDone and not running then setup.Open() end
    end)
end)
ns.On("ThemeChanged", function()
    if not frame or not frame:IsShown() then return end
    frame.head:SetHeight(theme.HeaderHeight())
    Show(step)
end)

ns.On("SettingsChanged", function() if frame then Fit() end end)

-- The panel changed size: the page fills it again.
ns.On("WindowResized", function() if frame and frame:IsShown() then Show(step) end end)

function ns.commands.setup()
    ns.deck.Go("character")
    if ns.window:IsShown() then setup.Open() end
end
