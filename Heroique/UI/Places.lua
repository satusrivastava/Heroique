local _, ns = ...

-- Where Heroique's windows are. Each opens where it was last, and only "Reset position" in Settings moves them back.
--
-- A saved place is { left, top }, how far the window's top left corner is from the bottom left of the screen, and screen, the
-- size the screen had then. With another UI scale or resolution the window is at the same spot on the screen.
--   local x, y = places.Read(saved)                      -- nil when there's no place yet
--   if not x then x, y = places.Default(width, height) end
--   places.Put(window, x, y)                             -- pulled in only as far as it would hang off the screen
--   saved = places.Write(window, saved)                  -- when the player moved it, or it closes without a place
-- Everything is in the screen's own units; width and height too, so times the window's scale.
local places = {}
ns.places = places

local function Screen() return UIParent:GetWidth(), UIParent:GetHeight() end

local function Number(value)
    value = tonumber(value)
    return value and value == value and math.abs(value) < 1e5 and value or nil
end

function places.Read(saved)
    if type(saved) ~= "table" then return end
    local x, y = Number(saved[1]), Number(saved[2])
    if not x or not y then return end
    local width, height = Screen()
    local screen = type(saved.screen) == "table" and saved.screen or nil
    local oldWidth, oldHeight = screen and Number(screen[1]), screen and Number(screen[2])
    if oldWidth and oldHeight and oldWidth > 0 and oldHeight > 0 then
        x, y = x * width / oldWidth, y * height / oldHeight
    else
        saved.screen = { width, height } -- saved before the screen was: from now on it's this one
    end
    return x, y
end

function places.Write(window, saved)
    if not window:GetLeft() then return saved end
    saved = type(saved) == "table" and saved or {}
    local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
    saved[1], saved[2] = window:GetLeft() * scale, window:GetTop() * scale
    saved.screen = { Screen() }
    return saved
end

-- The left side, halfway up. PARTY leaves the party frames in sight and PLAYER your own and your target's, if the screen is
-- tall enough for that; the chat and the action bars are below it then.
local PARTY, PLAYER = 150, 110
function places.Default(width, height)
    local screenWidth, screenHeight = Screen()
    local x = math.max(0, math.min(PARTY, (screenWidth - width) / 2))
    local y = math.min((screenHeight + height) / 2, math.max(screenHeight - PLAYER, height))
    return x, math.min(y, screenHeight)
end

-- room, below: how much has to fit beside and under the window, if anything.
function places.Put(window, x, y, room, below)
    local screenWidth, screenHeight = Screen()
    local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local height = (window:GetHeight() + (below or 0)) * scale
    x = math.max(0, math.min(x, screenWidth - (window:GetWidth() + (room or 0)) * scale))
    y = math.min(screenHeight, math.max(y, math.min(screenHeight, height)))
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ns.theme.Snap(x / scale), ns.theme.Snap(y / scale))
end

-- All windows back to where they start. Their sizes stay.
function ns.ResetPlaces()
    local db = ns.db
    db.point, db.inspectPoint = nil, nil
    for id, place in pairs(db.places) do
        if type(place) == "table" then place[1], place[2], place.screen = nil, nil, nil else db.places[id] = nil end
    end
    ns.Fire("PlacesReset")
    ns.Fire("SettingsChanged")
end

-- Places from before the screen was saved with them belong to the screen you log in with.
ns.On("Login", function()
    places.Read(ns.db.point)
    places.Read(ns.db.inspectPoint)
    for _, place in pairs(ns.db.places) do places.Read(place) end
end)
