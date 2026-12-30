local _, ns = ...

-- The photo studio: your character on a camera you move yourself, with weapons drawn or put away, in any pose. Drag to
-- turn, right-drag to move, and the wheel zooms in on whatever the mouse points at. Double-click puts it all back.
local ui, api = ns.ui, ns.api
local Clamp = ns.formulas.Clamp

local FACING = 0.45
-- The game's camera takes in more or less of the character depending on the shape of the frame. This distance fits all of
-- it, with room for your name below, on any screen.
local WHOLE = 0.676
-- How close and how far the wheel goes, 1 being the whole character. At the farthest it takes up about a quarter of the height.
local NEAREST, FARTHEST = 0.2, 3
-- How far a character moves on screen for each step in the game's own measure. The figures are the ones the game's dressing
-- room uses, for men and women of each race. Large races move less, because the camera stands further back.
local STEP = { Human = { 38, 45 }, Orc = { 30, 37 }, Dwarf = { 44, 47 }, NightElf = { 30, 33 }, Scourge = { 35, 36 },
    Tauren = { 31, 32 }, Gnome = { 52, 60 }, Troll = { 27, 31 } }

-- Poses ------------------------------------------------------------------------------------------
-- Numbers of the animations every character has. The ones for a fight depend on the weapon: bare hands, one hand, two
-- hands, or a staff or polearm.
local POSES = { STAND = 0, WALK = 4, RUN = 5, SHOUT = 55, CAST = 51, WAVE = 67, BOW = 66, CHEER = 68, FLEX = 82, ROAR = 74,
    DANCE = 69, LAUGH = 70, POINT = 84, TALK = 60, KNEEL = 115, SIT = 97,
    READY = { none = 25, one = 26, two = 27, pole = 28 }, SWING = { none = 16, one = 17, two = 18, pole = 19 } }
local TWO_HANDED = { [1] = "two", [5] = "two", [8] = "two", [6] = "pole", [10] = "pole", [20] = "pole" }

local function Grip()
    local itemID = GetInventoryItemID("player", 16)
    if not itemID then return "none" end
    local _, _, _, _, _, class, kind = api.GetItemInfoInstant(itemID)
    return class == 2 and TWO_HANDED[kind] or "one"
end

-- The camera -------------------------------------------------------------------------------------
function ui.Studio(parent)
    -- The dressing room's kind of model can hold its weapons. The plain kind always carries them on its back.
    local made, model = pcall(CreateFrame, "DressUpModel", nil, parent)
    if not made or not model then model = CreateFrame("PlayerModel", nil, parent) end

    -- face: 0 aims at the whole body, 1 at the head. scale: the distance, 1 being the whole body. y, z: how far the
    -- character stands to the right and up. goal is where the camera is going, view where it is.
    local view, goal = {}, {}
    model.view, model.goal = view, goal
    model.pose, model.drawn = "READY", true
    -- over, under: how much of the picture is taken at the top and at the bottom. aside: how far right of the middle the
    -- character's place is.
    model.aside = 0

    local function Size() return math.max(1, model:GetWidth()), math.max(1, model:GetHeight()) end

    local function Step()
        local _, race = UnitRace("player")
        local steps = STEP[race] or STEP.Human
        return steps[UnitSex and UnitSex("player") == 3 and 2 or 1]
    end

    -- Screen units covered by one step of SetPosition.
    local function Reach(at)
        local _, height = Size()
        return Step() / 38 * 0.395 * height * 4 ^ at.face / at.scale
    end

    local function Apply()
        local width, height = Size()
        local distance = WHOLE * math.sqrt(1 + (width / height) ^ 2) * view.scale
        if model.SetCamDistanceScale then
            model:SetPortraitZoom(view.face)
            model:SetCamDistanceScale(distance)
        else
            model:SetPortraitZoom(Clamp(view.face - math.log(view.scale) / math.log(4), 0, 1))
        end
        model:SetPosition(0, view.y, view.z)
        model:SetRotation(view.facing, false)
        -- Where the feet are now, and how tall the whole character is on screen.
        if model.Moved then
            local reach = Reach(view)
            local body = 1.95 * 38 / Step() * reach
            model:Moved(view.y * reach, view.z * reach - body * (0.5 + 0.4 * view.face), body)
        end
    end

    -- Keeps the character in the picture. While all of it fits, all of it stays in, from head to toe. Closer up, the body
    -- always covers the middle, with more room to move the closer the camera is.
    local function Hold()
        local width, height = Size()
        local reach = Reach(goal)
        local body = 1.95 * 38 / Step() * reach
        local edge, below = height * 0.47, body * (0.5 + 0.4 * goal.face)
        local slack = Clamp((body - edge * 2) * 0.5, 0, height * 0.35)
        local low, high = -edge, edge - body -- where the feet may be
        if low > high then low, high = high - slack, low + slack end
        goal.z = Clamp(goal.z, (low + below) / reach, (high + below) / reach)
        local side = math.max(width * 0.24, body * 0.2) / reach
        local place = model.aside / reach
        goal.y = Clamp(goal.y, place - side, place + side)
    end

    local function Pointer()
        local x, y = GetCursorPosition()
        local scale = model:GetEffectiveScale()
        local centerX, centerY = model:GetCenter()
        return x / scale - (centerX or 0), y / scale - (centerY or 0)
    end

    -- Everything glides to where it's going, however it was asked to: the wheel, the mouse or the menu.
    local function Follow(self, elapsed)
        if self.held then
            local x, y = Pointer()
            local dx, dy = x - self.fromX, y - self.fromY
            self.fromX, self.fromY = x, y
            if self.held == "LeftButton" then
                goal.facing = goal.facing + dx * 0.01
                if elapsed > 0 then self.speed = self.speed * 0.7 + dx * 0.01 / elapsed * 0.3 end
            elseif dx ~= 0 or dy ~= 0 then
                -- Moving sticks to the mouse.
                local reach, y0, z0 = Reach(view), goal.y, goal.z
                goal.y, goal.z = goal.y + dx / reach, goal.z + dy / reach
                Hold()
                view.y, view.z = view.y + goal.y - y0, view.z + goal.z - z0
            end
        end
        local share, moving = 1 - math.exp(-elapsed * 13), false
        for key, to in pairs(goal) do
            local gap = to - view[key]
            if math.abs(gap) > 0.0006 then
                view[key] = view[key] + gap * share
                moving = true
            else
                view[key] = to
            end
        end
        Apply()
        if not moving and not self.held then self:SetScript("OnUpdate", nil) end
    end
    local function Go() model:SetScript("OnUpdate", Follow) end

    -- What the camera looks at -------------------------------------------------------------------
    local function Aim(kind)
        local _, height = Size()
        local body = 1.95 * 38 / Step()
        local function At(face, scale, z) return { face = face, scale = scale, y = model.aside / Reach({ face = face, scale = scale }), z = z } end
        if kind == "face" then return At(0.8, 1.2, 0) end
        if kind == "upper" then return At(0, 0.5, -body * 0.22) end
        -- From head to toe between the top of the picture and your name. At scale 1 the body takes up 0.77 of the height.
        local over, under = model.over or 0, model.under or 0
        local scale = Clamp(0.77 * height / math.max(height * 0.3, height - over - under), 0.8, 1.5)
        return At(0, scale, (under - over) / 2 / Reach({ face = 0, scale = scale }))
    end

    -- Moves the character's place, and the character with it.
    function model:StepAside(units)
        local by = units - self.aside
        if by == 0 then return end
        self.aside = units
        if not view.scale then return end
        goal.y, view.y = goal.y + by / Reach(goal), view.y + by / Reach(view)
        Apply()
    end

    function model:LookAt(kind)
        for key, value in pairs(Aim(kind)) do goal[key] = value end
        Go()
    end

    -- From the front, all of you. now: without the glide, for when the studio opens.
    function model:ResetView(now)
        -- The short way round, however often it was turned.
        view.facing = view.facing and FACING + (view.facing - FACING + math.pi) % (2 * math.pi) - math.pi or FACING
        goal.facing = FACING
        for key, value in pairs(Aim("whole")) do goal[key] = value end
        if now or not view.scale then
            for key, value in pairs(goal) do view[key] = value end
        end
        Go()
    end

    function model:Zoom(steps, x, y)
        local before = Reach(goal)
        local range = 4 ^ goal.face
        goal.scale = Clamp(goal.scale * 0.84 ^ steps, NEAREST * range, FARTHEST * range)
        -- What's under the mouse stays under it.
        local after = Reach(goal)
        goal.y = goal.y + (x or 0) * (1 / after - 1 / before)
        goal.z = goal.z + (y or 0) * (1 / after - 1 / before)
        -- Zooming out brings the character back to its place, so it never ends up lost at the edge.
        if steps < 0 then
            local whole = Aim("whole")
            local share = Clamp((goal.scale / range - 0.7) * 0.5, 0, 0.35)
            goal.y = goal.y + (self.aside / after - goal.y) * share
            if goal.face < 0.01 then goal.z = goal.z + (whole.z * Reach(whole) / after - goal.z) * share end
        end
        Hold()
        Go()
    end

    -- Weapons and poses --------------------------------------------------------------------------
    function model:Draw(drawn)
        self.drawn = drawn
        if self.SetSheathed then self:SetSheathed(not drawn) end
        if type(POSES[self.pose]) == "table" then self:Pose(self.pose) end
    end

    local function Has(number) return not model.HasAnimation or model:HasAnimation(number) end

    function model:Pose(name)
        self.pose = POSES[name] and name or "STAND"
        local number = POSES[self.pose]
        if type(number) == "table" then number = number[self.drawn and Grip() or "none"] end
        self:SetAnimation(Has(number) and number or 0)
    end

    function model:Reload()
        if not self:IsVisible() then return end
        self:SetUnit("player", false)
        if self.SetSheathed then self:SetSheathed(not self.drawn) end
        Apply()
    end

    -- The camera, the weapons and the pose are lost each time the game loads the character.
    model:SetScript("OnModelLoaded", function(self)
        if self.RefreshCamera then self:RefreshCamera() end
        if not view.scale then return end
        if self.UndressSlot then
            if ShowingHelm and not ShowingHelm() then self:UndressSlot(1) end
            if ShowingCloak and not ShowingCloak() then self:UndressSlot(15) end
        end
        self:Draw(self.drawn)
        self:Pose(self.pose)
        Apply()
        if self.Loaded then self:Loaded() end
    end)
    -- A wave plays once. It starts again, so there's time for the picture.
    model:SetScript("OnAnimFinished", function(self) self:Pose(self.pose) end)
    model:SetScript("OnShow", function(self) if view.scale then self:Reload() end end)
    model:SetScript("OnHide", function(self)
        self.held = nil
        self:SetScript("OnUpdate", nil)
    end)

    -- The mouse ----------------------------------------------------------------------------------
    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseDown", function(self, button)
        if self.held or (button ~= "LeftButton" and button ~= "RightButton") then return end
        local now = GetTime()
        if button == "LeftButton" and self.lastClick and now - self.lastClick < 0.3 then
            self.lastClick = nil
            return self:ResetView()
        end
        self.lastClick = button == "LeftButton" and now or nil
        self.held, self.speed = button, 0
        self.fromX, self.fromY = Pointer()
        Go()
    end)
    model:SetScript("OnMouseUp", function(self, button)
        if button ~= self.held then return end
        self.held = nil
        -- Let go while turning and it coasts to a stop.
        if button == "LeftButton" then goal.facing = goal.facing + Clamp(self.speed, -8, 8) * 0.12 end
    end)
    model:SetScript("OnMouseWheel", function(self, delta) self:Zoom(delta, Pointer()) end)
    return model
end
