local _, ns = ...

-- A character you can turn, zoom and put back. Used for you, your pet and whoever you inspect. It always stands in the
-- middle: only turning and zooming change the view, and both start afresh each time the window opens. The free camera of
-- the photo studio is in UI\Studio.lua.
local ui = ns.ui
local Clamp = ns.formulas.Clamp
local FACING = 0.45

-- load(model) puts someone in it. zoomMost: how close the wheel goes (0 is the whole body, 1 the face).
function ui.Model(parent, load, zoomMost)
    local model = CreateFrame("PlayerModel", nil, parent)
    local view = { facing = FACING, zoom = 0 }
    model.view = view
    zoomMost = zoomMost or 0.9
    -- Three separate motions, so zooming doesn't stop a turn.
    local turning, zooming, returning = {}, {}, {}

    local function Apply()
        model:SetPosition(0, model.away or 0, 0) -- see Overlap.lua
        -- Without the second argument the game plays its own little turn to the new angle, on top of this one.
        model:SetRotation(view.facing, false)
        model:SetPortraitZoom(view.zoom)
    end
    model.Apply = Apply

    -- After the frame changes size the game keeps aiming the camera for the old one until it's told to look again.
    local function Aim()
        if model.RefreshCamera then model:RefreshCamera() end
        Apply()
    end

    function model:Reload()
        if not self:IsVisible() then return end
        load(self)
        Apply()
    end

    local function StopAll()
        ui.StopAnimation(turning)
        ui.StopAnimation(zooming)
        ui.StopAnimation(returning)
    end

    function model:ResetView(now)
        StopAll()
        self.wanted = 0
        local facing, zoom = view.facing, view.zoom
        ui.Animate(returning, now and 0 or 0.4, function(part)
            view.facing, view.zoom = facing + (FACING - facing) * part, zoom * (1 - part)
            Apply()
        end)
    end

    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    model:SetScript("OnShow", function(self) self:Reload() end)
    model:SetScript("OnSizeChanged", function(self) if self:IsVisible() then Aim() end end)
    -- The camera settings are lost each time the game loads a model.
    model:SetScript("OnModelLoaded", Aim)

    model:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.held, self.fromX = true, (GetCursorPosition())
        ui.StopAnimation(returning)
        ui.StopAnimation(turning)
        local now = GetTime()
        if self.lastClick and now - self.lastClick < 0.3 then
            self.lastClick, self.held = nil, false
            return self:ResetView()
        end
        self.lastClick, self.speed = now, 0
        self:SetScript("OnUpdate", function(this, elapsed)
            local x = GetCursorPosition()
            local dx = x - this.fromX
            this.fromX = x
            if elapsed > 0 then this.speed = this.speed * 0.6 + dx * 0.012 / elapsed * 0.4 end
            if dx == 0 then return end
            view.facing = view.facing + dx * 0.012
            Apply()
        end)
    end)
    model:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not self.held then return end
        self.held = false
        self:SetScript("OnUpdate", nil)
        if math.abs(self.speed or 0) > 0.4 then
            -- Let go while turning and the character coasts to a stop.
            local speed, facing = Clamp(self.speed, -8, 8), view.facing
            ui.Animate(turning, 0.7, function(part)
                view.facing = facing + speed * 0.22 * part
                Apply()
            end)
        end
    end)
    model:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        self.held = false
        StopAll()
        self.wanted, view.facing, view.zoom = 0, FACING, 0
    end)
    model:SetScript("OnMouseWheel", function(self, delta)
        self.wanted = Clamp((self.wanted or view.zoom) + delta * 0.12, 0, zoomMost)
        local from, to = view.zoom, self.wanted
        ui.StopAnimation(returning)
        ui.Animate(zooming, 0.25, function(part)
            view.zoom = from + (to - from) * part
            Apply()
        end)
    end)
    ui.WatchModel(model)
    return model
end
