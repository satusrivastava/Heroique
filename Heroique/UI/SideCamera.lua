local _, ns = ...

-- Lets Showcase stand your character beside the gear lists instead of in the middle of the screen, out in the world. The
-- game has a camera setting for that, over the shoulder. It's one of its trial settings, so three things need care:
--   * Two of the game's comfort settings cancel it. They're off only while your character stands aside.
--   * All three are yours. They're put back when Showcase closes, and at the next login if the game stopped before that.
--   * The game asks whether you want its trial camera on. You picked it with a button, so it doesn't ask on top of that.
-- Checked against Blizzard's code for 1.15.9 and against DynamicCam, which uses the same setting in Classic Era. The game
-- doesn't say where on the screen you stand, so how far each race moves is worked out, not measured.
local camera = {}
ns.sideCamera = camera

local SHOULDER = "test_cameraOverShoulder"
local CANCELS = { "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement" }
local ASKS = "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED"
-- The same setting moves some races further than others. For men and women, from CameraOverShoulderFix (MIT License).
local FACTOR = { Human = { 1.26, 1.458 }, Dwarf = { 1.15, 1.428 }, NightElf = { 1.2, 1.38 }, Gnome = { 1.392, 1.403 },
    Orc = { 1, 1.229 }, Scourge = { 1.22, 1.362 }, Tauren = { 0.9, 1.1 }, Troll = { 0.98, 1.25 } }
local SHIFTED, MOUNTED = 0.72, 0.62 -- in animal form, and on a mount, where moving to the right takes far less
local YARD = 0.9 -- from those figures to yards
-- Every value set here ends in these digits. That way a value that was left behind when the game stopped can be told from
-- one you've set yourself.
local MARK = 0.00037

local mover = CreateFrame("Frame") -- not on the interface's own frame, which is hidden during Showcase
mover:Hide()
local before -- your own three values, while they're changed
local wanted, share, rate = 0, 0, 6 -- how far from the middle: where it's going and where it is, 1 being the screen's edge
local lastSet, quiet

local function Get(name) return C_CVar.GetCVar(name) end
local function Set(name, value) pcall(C_CVar.SetCVar, name, value) end

function camera.Available()
    return C_CVar ~= nil and C_CVar.GetCVar ~= nil and C_CVar.SetCVar ~= nil and GetCameraZoom ~= nil and Get(SHOULDER) ~= nil
end

-- The game leaves you in the middle while you have yourself targeted, and nothing can change that.
function camera.Blocked() return UnitIsUnit ~= nil and UnitIsUnit("target", "player") or false end

local function Quiet(on)
    if on and not quiet and UIParent:IsEventRegistered(ASKS) then
        quiet = true
        UIParent:UnregisterEvent(ASKS)
    elseif not on and quiet then
        quiet = false
        UIParent:RegisterEvent(ASKS)
    end
end

-- The setting is a distance in the world, so the same place on the screen takes more of it the further the camera is away.
local function Offset()
    local _, race = UnitRace("player")
    local factor = (FACTOR[race] or FACTOR.Human)[UnitSex("player") == 3 and 2 or 1]
    if IsMounted and IsMounted() then
        factor = MOUNTED
    else
        local _, class = UnitClass("player")
        if (class == "DRUID" or class == "SHAMAN") and GetShapeshiftFormID and GetShapeshiftFormID() then factor = SHIFTED end
    end
    local wide = GetScreenWidth() / math.max(1, GetScreenHeight())
    local view = math.tan(math.rad((tonumber(Get("cameraFov") or "") or 90) / 2)) * wide / math.sqrt(1 + wide * wide)
    -- Minus is to the right.
    return ns.formulas.Clamp(-share * GetCameraZoom() * view * factor * YARD, -14, 14)
end

local function Restore()
    mover:Hide()
    if not before then return end
    Set(SHOULDER, before[SHOULDER] or "0")
    for _, name in ipairs(CANCELS) do if before[name] then Set(name, before[name]) end end
    before, lastSet, share, wanted = nil, nil, 0, 0
    -- The game's question may come a moment after the change.
    C_Timer.After(1, function() if not before then Quiet(false) end end)
end

mover:SetScript("OnUpdate", function(_, elapsed)
    local gap = wanted - share
    if math.abs(gap) > 0.002 and ns.db.animate then share = share + gap * (1 - math.exp(-math.min(elapsed, 0.1) * rate)) else share = wanted end
    if share == 0 and wanted == 0 then return Restore() end
    local offset = math.floor(Offset() * 100 + 0.5) / 100
    if offset == lastSet then return end
    lastSet = offset
    Set(SHOULDER, ("%.5f"):format(offset + (offset < 0 and -MARK or MARK)))
end)

-- Glides to a place on the screen: 0 is the middle, 1 the right edge. Back in the middle, your own settings return.
function camera.Aim(to)
    if not camera.Available() or to == 0 and not before then return end
    if not before then
        before = { [SHOULDER] = Get(SHOULDER) }
        Quiet(true)
        for _, name in ipairs(CANCELS) do
            before[name] = Get(name)
            if before[name] and before[name] ~= "0" then Set(name, "0") end
        end
    end
    wanted = to
    mover:Show()
end

-- No time to glide.
for _, event in ipairs({ "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT" }) do ns.On(event, Restore) end

-- If the game stopped during Showcase, its settings file may still hold these values. Yours are gone then, so they go
-- back to what the game starts with.
ns.On("PLAYER_ENTERING_WORLD", function()
    if before or not camera.Available() then return end
    local left = math.abs(tonumber(Get(SHOULDER)) or 0) * 100000
    if left < 1 or math.floor(left + 0.5) % 1000 ~= 37 then return end
    for _, name in ipairs({ SHOULDER, CANCELS[1], CANCELS[2] }) do
        local usual = C_CVar.GetCVarDefault and C_CVar.GetCVarDefault(name)
        if usual then Set(name, usual) elseif name == SHOULDER then Set(name, "0") end
    end
end)
