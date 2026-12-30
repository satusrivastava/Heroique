local _, ns = ...

-- Your character with your gear around it: the left half of the first page.
--
-- The gear slots are the game's own buttons, moved here. Clicking, dragging, right-clicking to use a trinket, runes and
-- whatever other addons add to them all keep working. Heroique only draws on top and around them.
local theme, ui, L, stats = ns.theme, ns.ui, ns.L, ns.stats
local MEDIA = theme.MEDIA

local stage = {}
ns.stage = stage

local SLOT, EDGE, TOP = 37, 12, 11
local GAP = 6 -- the least room between two gear slots, so their edges and glows stay apart
local frame, model
local decorations = {}

-- Gear slots -------------------------------------------------------------------------------------
-- What the quality of an item looks like: { red, green, blue, how strong the glow is }. The same in every theme and stronger than
-- the colors for text, so a set of epics stands out at a glance. Common and poor items keep a thin, quiet edge.
local QUALITY = {
    [2] = { 0.18, 0.74, 0.16, 0.32 }, [3] = { 0.10, 0.48, 0.95, 0.58 }, [4] = { 0.65, 0.26, 0.95, 0.78 }, [5] = { 0.97, 0.51, 0.08, 0.80 },
}
stage.EMPTY = 0.75 -- empty slots are faded
local GLOW = 9 -- how far it reaches past the slot

-- quality: the item's, or nothing for an empty slot.
function stage.ShowQuality(deco, quality)
    local look = ns.db.qualityBorders and quality and QUALITY[math.min(quality, 5)]
    deco.edge:SetShown(not look)
    deco.rich:SetShown(look and true or false)
    deco.glow:SetShown(look and true or false)
    if look then
        deco.rich:SetColor(look[1], look[2], look[3])
        deco.glow:SetVertexColor(look[1], look[2], look[3], look[4])
    else
        local plain = ns.db.qualityBorders and quality and quality < 2
        deco.edge:Paint(plain and "q" .. quality or "border", plain and 0.45 or quality and 1 or 0.8)
    end
end

function stage.Decorate(definition, button)
    local deco = CreateFrame("Frame", nil, button)
    deco:SetAllPoints()
    deco:SetFrameLevel(button:GetFrameLevel() + 3)
    deco.edge = theme.Border(deco, "border", 1, "OVERLAY")
    deco.rich = theme.Border(deco, "border", 2, "OVERLAY")
    -- Behind the slot, on a frame of its own.
    local behind = CreateFrame("Frame", nil, button)
    behind:SetPoint("TOPLEFT", -GLOW, GLOW)
    behind:SetPoint("BOTTOMRIGHT", GLOW, -GLOW)
    behind:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
    deco.glow = theme.Texture(behind, "BORDER")
    deco.glow:SetAllPoints()
    deco.glow:SetTexture(MEDIA .. "SlotGlow")
    -- A socket: a dark rim on both sides of the edge, and shade over the lower half of the icon.
    for _, rim in ipairs({ { 2, 0.85 }, { -1, 0.9 } }) do
        local ring = CreateFrame("Frame", nil, deco)
        ring:SetPoint("TOPLEFT", rim[1], -rim[1])
        ring:SetPoint("BOTTOMRIGHT", -rim[1], rim[1])
        ring:SetFrameLevel(deco:GetFrameLevel())
        theme.Border(ring, "black", 1, "ARTWORK", rim[2])
    end
    theme.Shade(deco, "black", 0, 0.45, "ARTWORK", -2, "bottom", 3)
    local glint = theme.Line(deco, "white", true, 1, "OVERLAY", 0.18)
    glint:SetDrawLayer("OVERLAY", 2)
    glint:SetPoint("TOPLEFT", 1, 0)
    glint:SetPoint("TOPRIGHT", -1, 0)
    deco.level = theme.Label(deco, "Tiny", "text", "RIGHT")
    deco.level:SetPoint("BOTTOMRIGHT", -3, 3)
    -- Worn gear: a line along the bottom that shortens and turns red.
    deco.wear = theme.Line(deco, "panelBad", true, 2, "OVERLAY")
    deco.wear:SetPoint("BOTTOMLEFT", 2, 2)
    return deco
end

function stage.StyleSlot(button, definition)
    -- Only looks: size, icon edges and the old round frame. Nothing here changes what the button does.
    button:SetSize(SLOT, SLOT)
    local name = button:GetName()
    local icon = _G[name .. "IconTexture"]
    if icon then
        icon:ClearAllPoints()
        icon:SetAllPoints()
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    local normal = button.GetNormalTexture and button:GetNormalTexture()
    if normal then normal:SetAlpha(0) end
    if definition.id == 0 then
        -- The ammo slot's own frame is two unnamed pieces of art.
        for _, region in ipairs({ button:GetRegions() }) do
            if region:GetObjectType() == "Texture" and not region:GetName() and region ~= icon
                and region:GetDrawLayer() ~= "HIGHLIGHT" then
                region:SetAlpha(0)
            end
        end
    end
    local back = CreateFrame("Frame", nil, button)
    back:SetPoint("TOPLEFT", -2, 2)
    back:SetPoint("BOTTOMRIGHT", 2, -2)
    back:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
    local shade = theme.Texture(back, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.55)
end

local function UpdateSlot(definition)
    local deco, slot, db = decorations[definition.id], ns.gear.slots[definition.id], ns.db
    if not deco or not slot then return end
    local button = _G[definition.frame]
    if slot.link then
        stage.ShowQuality(deco, slot.quality or 1)
        deco.level:SetText(db.itemLevels and not definition.cosmetic and slot.level or "")
        theme.Ink(deco.level, "text")
    else
        stage.ShowQuality(deco)
        deco.level:SetText("")
    end
    button:SetAlpha(slot.link and 1 or stage.EMPTY)
    local part = slot.maximum and slot.current / slot.maximum or 1
    deco.wear:SetShown(db.durability and part < 0.5)
    if part < 0.5 then
        theme.Paint(deco.wear, part <= 0.2 and "panelBad" or "accent")
        deco.wear:SetWidth(math.max(3, (SLOT - 4) * part))
    end
end

local function BuildSlots()
    for _, definition in ipairs(ns.data.SLOTS) do
        local button = _G[definition.frame]
        if button then
            button:SetParent(frame)
            button:SetFrameLevel(frame:GetFrameLevel() + 6)
            stage.StyleSlot(button, definition)
            decorations[definition.id] = stage.Decorate(definition, button)
            ns.swap.Attach(definition, button)
        end
    end
    -- The game puts its round frame's tint back on every update.
    hooksecurefunc("PaperDollItemSlotButton_Update", function(button)
        local normal = decorations[button:GetID()] and button.GetNormalTexture and button:GetNormalTexture()
        if normal then normal:SetAlpha(0) end
    end)
    -- Season of Discovery: the rune button comes along, and the rune list opens beside this window.
    if RuneFrameControlButton then
        RuneFrameControlButton:SetParent(frame)
        RuneFrameControlButton:SetFrameLevel(frame:GetFrameLevel() + 8)
        RuneFrameControlButton:SetSize(24, 24)
    end
    local function PlaceRunes()
        if not EngravingFrame or stage.runesPlaced then return end
        stage.runesPlaced = true
        EngravingFrame:HookScript("OnShow", function(self)
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", ns.window, "TOPRIGHT", 14, -20)
            ns.deck.Redock()
        end)
        EngravingFrame:HookScript("OnHide", ns.deck.Redock)
    end
    ns.On("ADDON_LOADED", function(name) if name == "Blizzard_EngravingUI" then PlaceRunes() end end)
    PlaceRunes()
end

-- Your character ---------------------------------------------------------------------------------
local function BuildModel()
    model = ui.Model(frame, function(self) self:SetUnit("player", false) end)
    stage.model = model
    model:SetFrameLevel(frame:GetFrameLevel() + 2)
    ui.Hover(model, function(t)
        if stage.seenModelTip then return end
        t:Title(L.MODEL)
        t:Text(L.MODEL_TIP)
    end, "above")
    model:HookScript("OnMouseDown", function()
        stage.seenModelTip = true
        ui.HideTip()
    end)
    local function Reload() ns.Soon("model", 0.1, function() model:Reload() end) end
    ns.On("UNIT_MODEL_CHANGED", function(unit) if unit == "player" then Reload() end end)
    ns.On("PLAYER_EQUIPMENT_CHANGED", Reload)
end

-- What's behind you ------------------------------------------------------------------------------
-- A little light from above. Used here, for your pet and for whoever you inspect. There's no floor or shadow on the ground: the
-- feet are somewhere else for every race, size and movement, so it looked as if you were flying.
-- light:Place(width, height): the space it falls into.
function stage.Light(back)
    local light = { beam = theme.Texture(back, "BORDER", 2) }
    light.beam:SetTexture(MEDIA .. "Beam")
    -- r, g, b: your class's color, when that's the background you picked.
    function light:Refresh(r, g, b)
        -- Ledger's strong yellow needs less of it.
        local strength = theme.lightCards and 0.03 or 0.06
        theme.Tint(self.beam, "accent", strength)
        if r then self.beam:SetVertexColor(r, g, b, strength) end
    end
    function light:SetShown(shown) self.beam:SetShown(shown) end
    function light:Place(width, height)
        self.beam:SetSize(width * 0.86, height * 1.05)
        self.beam:SetPoint("TOP", back)
    end
    light:Refresh()
    ns.On("ThemeChanged", function() light:Refresh() end)
    return light
end

local function BuildBackdrop()
    local back = CreateFrame("Frame", nil, frame)
    frame.back = back
    back:SetAllPoints()
    back:SetFrameLevel(frame:GetFrameLevel())
    back:SetClipsChildren(true)
    back.panel = theme.Texture(back, "BACKGROUND", -5)
    back.panel:SetAllPoints()
    theme.Fade(back.panel, "panelTop", "panelBottom")
    back.glow = theme.Texture(back, "BORDER", 1)
    back.glow:SetTexture(MEDIA .. "Glow")
    back.light = stage.Light(back)
    back.vignette = theme.Texture(back, "ARTWORK", 1)
    back.vignette:SetTexture(MEDIA .. "Vignette")
    back.vignette:SetAllPoints()
    back.vignette:SetVertexColor(0, 0, 0, 0.55)
end

function stage.UpdateBackdrop()
    local back, db = frame.back, ns.db
    local kind = db.backdrop
    back:SetAlpha(db.opacity)
    back.glow:SetShown(kind == "glow" or kind == "class")
    if kind == "class" then
        local r, g, b = theme.ClassColor()
        theme.Tint(back.glow, "accent", 0.32)
        back.glow:SetVertexColor(r or 1, g or 1, b or 1, 0.32)
    else
        theme.Tint(back.glow, "accent", 0.2)
    end
    if kind == "class" then back.light:Refresh(theme.ClassColor()) else back.light:Refresh() end
    back.light:SetShown(kind ~= "plain")
    back.vignette:SetShown(kind ~= "plain")
end

-- Resistances and the six numbers ----------------------------------------------------------------
-- The game's own resistance icons, cut out of one picture. They make one thin line at the very bottom, under everything
-- else, so no menu that opens from a gear slot can cover them.
local RESIST_ART = "Interface\\PaperDollInfoFrame\\UI-Character-ResistanceIcons"
local RESIST = { { "fire", 0, 0.11328125, "panelFire" }, { "nature", 0.11328125, 0.2265625, "panelNature" },
    { "frost", 0.33984375, 0.453125, "panelFrost" }, { "shadow", 0.453125, 0.56640625, "panelShadow" },
    { "arcane", 0.2265625, 0.33984375, "panelArcane" } }

local RESIST_HEIGHT = 20

local function BuildResistances()
    local row = CreateFrame("Frame", nil, frame)
    frame.resist = row
    row:SetFrameLevel(frame:GetFrameLevel() + 5)
    row.cells = {}
    for index, school in ipairs(RESIST) do
        local cell = CreateFrame("Frame", nil, row)
        cell.icon = theme.Texture(cell, "ARTWORK")
        cell.icon:SetTexture(RESIST_ART)
        cell.icon:SetTexCoord(0.1, 0.9, school[2] + 0.012, school[3] - 0.012)
        cell.icon:SetSize(16, 16)
        cell.icon:SetPoint("RIGHT", cell, "CENTER", -3, 0)
        cell.value = theme.Label(cell, "Number", school[4])
        cell.value:SetPoint("LEFT", cell, "CENTER", 3, 0)
        ui.Glow(cell, "accent", 0.1)
        cell.key = school[1]
        ui.Hover(cell, function(t) ns.StatTip(t, stats.byID[school[1]]) end, "above")
        row.cells[index] = cell
    end
end

local function BuildTiles()
    local box = CreateFrame("Frame", nil, frame)
    frame.tiles = box
    box:SetFrameLevel(frame:GetFrameLevel() + 5)
    box:SetClipsChildren(true)
    box.tiles = {}
    for index = 1, 6 do
        local tile = CreateFrame("Button", nil, box)
        tile:SetHeight(41)
        tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        theme.Fade(theme.Block(tile, "accent"), "accent", "accent", 0.1, 0, true)
        theme.Shade(tile, "black", 0.40, 0.10, "BACKGROUND", -1, nil, 0, true)
        theme.Border(tile, "border", 1, "BORDER", 0.55)
        theme.Bevel(tile, 0.04, 0.4)
        local bar = theme.Line(tile, "accent", false, 2, "ARTWORK")
        bar:SetPoint("TOPLEFT")
        bar:SetPoint("BOTTOMLEFT")
        tile.label = theme.Label(tile, "Small", "muted")
        tile.label:SetPoint("TOPLEFT", 10, -4)
        tile.label:SetPoint("RIGHT", -2, 0)
        tile.value = theme.Label(tile, "Value", "text")
        tile.value:SetPoint("BOTTOMLEFT", 10, 3)
        tile.change = theme.Label(tile, "NumberSmall", "panelGood")
        tile.change:SetPoint("BOTTOMLEFT", tile.value, "BOTTOMRIGHT", 5, 1)
        ui.Glow(tile, "accent", 0.1)
        ui.Hover(tile, function(t)
            if not tile.stat then return end
            ns.StatTip(t, tile.stat)
            t:Rule()
            t:Text(L.TILE_TIP, "muted")
        end, "above")
        tile:SetScript("OnClick", function(self) stage.OpenTileMenu(self, index) end)
        box.tiles[index] = tile
    end

    -- The tab that folds the six away, like the one that folds the stats side.
    local fold = CreateFrame("Button", nil, frame)
    frame.tileFold = fold
    fold:SetSize(52, 11)
    fold:SetFrameLevel(frame:GetFrameLevel() + 7)
    theme.Block(fold, "headerBottom")
    theme.Border(fold, "headerRule", 1, "BORDER", 0.7)
    fold.icon = theme.Icon(fold, "IconDown", 9, "accent")
    fold.icon:SetPoint("CENTER")
    ui.Glow(fold, "accent", 0.25)
    fold:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        stage.FoldTiles(not ns.db.tilesFolded)
    end)
    ui.Explain(fold, function() return ns.db.tilesFolded and L.TILES_UNFOLD or L.TILES_FOLD end, nil, "above")
end

function stage.FoldTiles(folded)
    ns.db.tilesFolded = folded
    ui.HideTip()
    local from, to = stage.tilePart or 1, folded and 0 or 1
    ui.Animate("tileFold", 0.28, function(part)
        stage.tilePart = from + (to - from) * part
        stage.Resize(stage.width, stage.height)
    end)
end

-- Every stat your class can use, to pick one from. The cards you have on the right come first. choose(id) runs with the one
-- picked, Selected(id) says which one has a tick, and Fits(stat), if given, leaves others out.
function stage.StatItems(choose, Selected, Fits)
    local items, used = {}, {}
    local function Add(id)
        local category = stats.categoryByID[id]
        if used[id] or not category then return end
        used[id] = true
        local first = true
        for _, statID in ipairs(category.stats) do
            local stat = stats.byID[statID]
            if not stat.bar and not stat.twin and stats.Applies(stat) and (not Fits or Fits(stat)) then
                if first then items[#items + 1], first = { text = L.CATEGORIES[id], header = true }, false end
                items[#items + 1] = { text = stats.FullName(stat), note = stats.Value(stat), selected = Selected and Selected(statID),
                    words = L.STATS[statID] and L.STATS[statID][1] .. " " .. (L.SEARCH_WORDS[statID] or "") or nil,
                    run = function() choose(statID) end }
            end
        end
    end
    for _, id in ipairs(ns.presets.Layout().order) do Add(id) end
    for _, category in ipairs(stats.categories) do Add(category.id) end
    return items
end

local function TileItems(index)
    local key = ns.presets.Layout().keys[index]
    local twin = key and stats.byID[key] and stats.byID[key].twin
    return stage.StatItems(function(id) stage.SetTile(index, id) end, function(id) return id == key or id == twin end)
end

-- A stat that's already on another box trades places with this one.
function stage.SetTile(index, id)
    local keys = ns.presets.Editable().keys
    for other, key in ipairs(keys) do if key == id and other ~= index then keys[other] = keys[index] end end
    keys[index] = id
    ns.Fire("LayoutChanged")
end

function stage.OpenTileMenu(tile, index)
    ui.OpenMenu(tile, TileItems(index), 250, false, { search = L.SEARCH_STATS,
        foot = { text = L.TILES_RESET, run = ns.presets.KeysChanged() and ns.presets.ResetKeys or nil } })
end

-- A number that changed because of a buff ("+50") or, while comparing, because of gear (an arrow and "50").
function ns.ShowChange(label, stat, good, bad, side)
    if stats.Comparing() then
        local text, better, up = stats.GearChange(stat, side)
        local color = theme.colors[better and good or bad]
        label:SetText(text and ("|T%s:9:9:0:0:32:32:0:32:0:32:%d:%d:%d|t%s"):format(MEDIA .. (up and "IconUp" or "IconDown"),
            color[1] * 255, color[2] * 255, color[3] * 255, text) or "")
        theme.Ink(label, better and good or bad)
        return text ~= nil
    end
    local text, better = stats.BuffChange(stat, side)
    label:SetText(text or "")
    theme.Ink(label, better and good or bad)
    return text ~= nil
end

-- Helm, cloak and gear sets ----------------------------------------------------------------------
-- They share the bottom line with the resistances, where no menu from a gear slot opens over them.
local function ToolButton(icon, title, text, run)
    local box = frame.tools
    local button = CreateFrame("Button", "HeroiqueTool" .. #box.buttons + 1, box)
    button:SetSize(20, 20)
    button:SetPoint("LEFT", #box.buttons * 25, 0)
    button.icon = theme.Texture(button, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexture("Interface\\Icons\\" .. icon)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    theme.Border(button, "border", 1, "OVERLAY")
    ui.Glow(button, "accent", 0.2)
    button:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        run(self)
    end)
    ui.Explain(button, title, text, "above")
    box.buttons[#box.buttons + 1] = button
    return button
end

local function BuildTools()
    local box = CreateFrame("Frame", nil, frame)
    frame.tools = box
    box:SetSize(70, 20)
    box:SetFrameLevel(frame:GetFrameLevel() + 7)
    box.buttons = {}
    if ShowingHelm and ShowHelm and ShowingCloak and ShowCloak then
        for _, part in ipairs({ { ShowingHelm, ShowHelm, "INV_Helmet_03", L.HELM },
            { ShowingCloak, ShowCloak, "INV_Misc_Cape_18", L.CLOAK } }) do
            local button
            button = ToolButton(part[3], function() return part[1]() and part[4][1] or part[4][2] end, nil, function()
                part[2](not part[1]())
                C_Timer.After(0.3, function() button:Refresh() end) -- the game takes a moment to answer
            end)
            function button:Refresh()
                local on = part[1]() and true or false
                self.icon:SetDesaturated(not on)
                self.icon:SetAlpha(on and 1 or 0.45)
            end
        end
    end
    ToolButton("INV_Chest_Chain", L.SETS, ns.swap.SetsTip, ns.swap.OpenSets)
    box:SetWidth(#box.buttons * 25 - 5)
end

-- Laying it out ----------------------------------------------------------------------------------
local function PlaceSlots(height, lowest)
    -- The columns end above the weapons, so a menu from the last slot in one doesn't cover them. In a low window there's no
    -- room for that, and the last slots stand beside the weapons.
    local pitch = math.min(46, (lowest - 4 - SLOT - TOP) / 7)
    if pitch < SLOT + GAP then pitch = math.min(46, (lowest - TOP) / 7) end
    local left, right, bottom = 0, 0, {}
    local width = frame:GetWidth()
    for _, definition in ipairs(ns.data.SLOTS) do
        local button = _G[definition.frame]
        if button then
            button:ClearAllPoints()
            if definition.side == "left" then
                button:SetPoint("TOPLEFT", frame, "TOPLEFT", EDGE, -(TOP + left * pitch))
                left = left + 1
            elseif definition.side == "right" then
                button:SetPoint("TOPLEFT", frame, "TOPLEFT", width - EDGE - SLOT, -(TOP + right * pitch))
                right = right + 1
            elseif definition.id ~= 0 or not (UnitHasRelicSlot and UnitHasRelicSlot("player")) then
                bottom[#bottom + 1] = button
            else
                button:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -100, 0) -- relics leave no room for ammo
            end
        end
    end
    local x = (width - (#bottom * (SLOT + GAP) - GAP)) / 2
    for index, button in ipairs(bottom) do
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", x + (index - 1) * (SLOT + GAP), -lowest)
    end
    if RuneFrameControlButton then
        RuneFrameControlButton:ClearAllPoints()
        RuneFrameControlButton:SetPoint("TOPRIGHT", frame, "TOPLEFT", width - EDGE - SLOT - 6, -TOP)
    end
end

-- The least height this side needs with everything open.
function stage.LeastHeight()
    local db, size = ns.db, theme.TextScale()
    local least = TOP + 7 * (SLOT + GAP) + SLOT + 4 + SLOT + 9
    if db.resistances or db.tools then least = least + 1 + math.floor(RESIST_HEIGHT * size) end
    least = least + 20 + math.floor(41 * size) * 2 + 5
    return math.ceil(least) + 1
end

function stage.Resize(width, height)
    if not frame then return end
    frame:SetWidth(width)
    stage.width, stage.height = width, height
    local db, y = ns.db, height - 9
    -- From the bottom up: the line of resistances and small buttons, the six numbers with their tab, then the weapons.
    frame.resist:SetShown(db.resistances)
    if db.resistances or db.tools then
        local tall = math.floor(RESIST_HEIGHT * theme.TextScale())
        local room = width - EDGE * 2 - (db.tools and frame.tools:GetWidth() + 8 or 0)
        y = height - 5 - tall
        frame.tools:SetPoint("RIGHT", frame, "TOPLEFT", width - EDGE, -y - tall / 2)
        frame.resist:SetPoint("TOPLEFT", EDGE, -y)
        frame.resist:SetSize(room, tall)
        local cellWidth = room / #frame.resist.cells
        for index, cell in ipairs(frame.resist.cells) do
            cell:SetSize(cellWidth, tall)
            cell:SetPoint("TOPLEFT", (index - 1) * cellWidth, 0)
        end
        y = y - 5
    end
    local open = stage.tilePart or (db.tilesFolded and 0 or 1)
    frame.tiles:SetShown(open > 0.01)
    local tall = math.floor(41 * theme.TextScale()) -- room for larger text
    local full = tall * 2 + 5
    y = y - full * open
    frame.tiles:SetAlpha(open)
    frame.tiles:SetPoint("TOPLEFT", EDGE, -y)
    frame.tiles:SetSize(width - EDGE * 2, math.max(1, full * open))
    local tileWidth = (width - EDGE * 2 - 16) / 3
    for index, tile in ipairs(frame.tiles.tiles) do
        tile:SetSize(tileWidth, tall)
        tile:SetPoint("TOPLEFT", ((index - 1) % 3) * (tileWidth + 8), -math.floor((index - 1) / 3) * (tall + 5))
    end
    y = y - 4 * open - 11
    frame.tileFold:SetPoint("TOPLEFT", (width - 52) / 2, -y)
    frame.tileFold.icon:SetRotation(math.pi * (1 - open))
    y = y - 5
    PlaceSlots(height, y - SLOT)

    local modelBottom = y - SLOT - 4
    model:ClearAllPoints()
    model:SetPoint("TOPLEFT", EDGE + SLOT + 4, -8)
    model:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -(EDGE + SLOT + 4), -modelBottom)
    local back, size = frame.back, math.min(width * 1.15, modelBottom * 1.25)
    back.glow:SetSize(size, size)
    back.glow:SetPoint("CENTER", back, "TOP", 0, -modelBottom * 0.52)
    back.light:Place(width, modelBottom - 14)
end

function stage.Build(parent)
    frame = CreateFrame("Frame", "HeroiqueStage", parent)
    stage.frame = frame
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("BOTTOMLEFT")
    frame:SetWidth(380)
    BuildBackdrop()
    BuildModel()
    BuildSlots()
    BuildResistances()
    BuildTiles()
    BuildTools()
end

function stage.Update()
    if not frame then return end
    for _, definition in ipairs(ns.data.SLOTS) do UpdateSlot(definition) end
    local any = false
    for _, cell in ipairs(frame.resist.cells) do if (ns.reading[cell.key] or 0) ~= 0 then any = true end end
    for _, cell in ipairs(frame.resist.cells) do
        cell.value:SetText(stats.Format("number", ns.reading[cell.key] or 0))
        cell.icon:SetDesaturated(not any)
    end
    frame.resist:SetAlpha(any and 1 or 0.55)
    local keys = ns.presets.Layout().keys
    for index, tile in ipairs(frame.tiles.tiles) do
        local stat = stats.byID[keys[index]]
        tile.stat = stat
        tile:SetAlpha(stat and 1 or 0)
        if stat then
            tile.label:SetText(stat.skill and stats.Label(stat) or stats.FullName(stat))
            -- A name much too long for the tile gives way to the short one its card uses. Otherwise it's drawn a little smaller.
            local room = tile:GetWidth() - 12
            if theme.TextWidth(tile.label) > room * (stat.category == "mana5" and 1.3 or 1) then tile.label:SetText(stats.Label(stat)) end
            theme.Shrink(tile.label, room)
            tile.value:SetText(stats.Value(stat))
            -- The number and its change shrink together when both don't fit.
            local size, beside = theme.TextWidth(tile.value), 0
            if ns.ShowChange(tile.change, stat, "panelGood", "panelBad") then beside = theme.TextWidth(tile.change) end
            local part = math.min(1, (room - (beside > 0 and 5 or 0)) / (size + beside))
            theme.Shrink(tile.value, size * part)
            theme.Shrink(tile.change, beside * part)
        end
    end
    frame.tools:SetShown(ns.db.tools)
    for _, button in ipairs(frame.tools.buttons) do if button.Refresh then button:Refresh() end end
end

ns.On("ThemeChanged", function() if frame then stage.UpdateBackdrop() end end)
