local _, ns = ...

-- The game draws all characters in windows with one shared sense of depth. Where two of them overlap, the one behind cuts holes
-- into the one in front, even though a window lies between them. So of two that overlap only the front one is drawn, and the
-- dressing room opens beside Heroique's windows instead of under them.
local ui = ns.ui

local EDGE = 0.12 -- the sides of a model's frame stay empty, so frames may overlap by this share without harm
local AWAY = 30 -- this far to the side a character is out of its frame. Hiding the frame could lose what's being tried on.
local GAP = 14
-- The game's own: the dressing room, the one at the auction house, the stable, the tabard designer and creatures in quests.
local THEIRS = { "DressUpModelFrame", "SideDressUpModel", "PetStableModel", "TabardModel", "QuestNPCModel" }
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local figures = {} -- { model, window, ours, away, shown, x, y, z }
local watch = CreateFrame("Frame")
watch:Hide()

local function Window(model)
    local frame = model
    while frame:GetParent() and frame:GetParent() ~= UIParent do frame = frame:GetParent() end
    return frame
end

local function SetAway(figure, away)
    local model = figure.model
    if figure.ours then
        if figure.away ~= away then
            model.away = away and AWAY or 0
            model.Apply()
        end
    elseif away then
        if not figure.away then figure.x, figure.y, figure.z = model:GetPosition() end
        model:SetPosition(figure.x or 0, AWAY, figure.z or 0) -- each time, as the game puts it back with another character
    elseif figure.away then
        model:SetPosition(figure.x or 0, figure.y or 0, figure.z or 0)
    end
    figure.away = away
end

local function Rect(frame, edge)
    local left, bottom, width, height = frame:GetRect()
    if not left then return end
    local scale = frame:GetEffectiveScale()
    local inset = width * (edge or 0)
    return (left + inset) * scale, bottom * scale, (left + width - inset) * scale, (bottom + height) * scale
end

local function Overlap(a, b, edge)
    local left, bottom, right, top = Rect(a, edge)
    local left2, bottom2, right2, top2 = Rect(b, edge)
    return left and left2 and left < right2 and left2 < right and bottom < top2 and bottom2 < top
end

local function Under(a, b)
    local first, second = STRATA[a.window:GetFrameStrata()] or 3, STRATA[b.window:GetFrameStrata()] or 3
    if first ~= second then return first < second end
    local level, level2 = a.window:GetFrameLevel(), b.window:GetFrameLevel()
    if level ~= level2 then return level < level2 end
    return a.shown < b.shown
end

local seen = {}
local function Look()
    wipe(seen)
    for _, figure in ipairs(figures) do
        if figure.model:IsVisible() then
            figure.window = Window(figure.model)
            seen[#seen + 1] = figure
        elseif figure.away then
            SetAway(figure, false)
        end
    end
    for _, figure in ipairs(seen) do
        local covered = false
        for _, other in ipairs(seen) do
            if other ~= figure and other.window ~= figure.window and Under(figure, other) and Overlap(figure.model, other.model, EDGE) then
                covered = true
            end
        end
        if covered or figure.away then SetAway(figure, covered) end
    end
    watch:SetShown(#seen > 1) -- with one character there's nothing to watch
end

-- Windows are moved and raised while they're up, so it's looked at again as long as there are two.
local waited = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited < 0.05 then return end
    waited = 0
    Look()
end)

local turn = 0 -- counts up, so it's known who came last
local function Add(model, ours)
    local figure = { model = model, ours = ours, away = false, shown = #figures / 1000 }
    figures[#figures + 1] = figure
    model:HookScript("OnShow", function()
        turn = turn + 1
        figure.shown = turn
        waited = 1 -- looks in the very next frame
        watch:Show()
    end)
    if model:IsVisible() then watch:Show() end
end
function ui.WatchModel(model) Add(model, true) end

-- The dressing room ------------------------------------------------------------------------------
local moving = false
local function StepAside()
    local room = DressUpFrame
    if moving or not room or not room:IsShown() then return end
    local taken, meets = {}, false
    local function Take(window)
        if not window or not window:IsShown() or not window:GetLeft() then return end
        taken[#taken + 1] = window
        meets = meets or Overlap(room, window)
    end
    for member in ns.deck.Each() do Take(member.window) end
    Take(ns.inspect.window)
    if not meets then return end
    local _, low, _, high = Rect(room)
    local left, _, right = Rect(room)
    local wide, tall, scale = right - left, high - low, room:GetEffectiveScale()
    local screen, gap = UIParent:GetWidth() * UIParent:GetEffectiveScale(), GAP * UIParent:GetEffectiveScale()
    local best, bestY
    for _, window in ipairs(taken) do
        local from, _, to, top = Rect(window)
        for _, spot in ipairs({ to + gap, from - gap - wide }) do
            local y = math.max(tall, top)
            local free = spot >= 0 and spot + wide <= screen
            for _, other in ipairs(taken) do
                local left2, bottom2, right2, top2 = Rect(other)
                if spot < right2 and spot + wide > left2 and y > bottom2 and y - tall < top2 then free = false end
            end
            if free and (not best or math.abs(spot - left) < math.abs(best - left)) then best, bestY = spot, y end
        end
    end
    if not best then return end -- no room beside them: it stays, and only the character in front is drawn
    moving = true
    room:ClearAllPoints()
    room:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", best / scale, bestY / scale)
    moving = false
end
local function Soon() ns.Soon("dressingRoom", 0, StepAside) end

local added = {}
local function AddTheirs(name)
    local model = _G[name]
    if added[name] or not model or not model.GetPosition or not model.SetPosition then return end
    added[name] = true
    Add(model)
end
ns.On("ADDON_LOADED", function(name) if name == "Blizzard_InspectUI" then AddTheirs("InspectModelFrame") end end)
ns.On("Login", function()
    for _, name in ipairs(THEIRS) do AddTheirs(name) end
    if ns.api.IsAddOnLoaded("Blizzard_InspectUI") then AddTheirs("InspectModelFrame") end
    if not DressUpFrame then return end
    -- The game places it when it opens, and again whenever another of its windows comes or goes.
    hooksecurefunc(DressUpFrame, "SetPoint", function() if not moving then Soon() end end)
    DressUpFrame:HookScript("OnShow", Soon)
end)
ns.On("WindowOpened", Soon)
