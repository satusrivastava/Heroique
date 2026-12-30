local _, ns = ...

-- Showcase: the interface steps aside and leaves you, in the world or in a photo studio. Nothing here touches your
-- character: it hides the interface, turns the camera and plays an emote when you press a key for it.
--
-- The interface can only be hidden and brought back outside a fight, so the first blow, and anything else that needs an
-- answer, ends it at once.
local theme, ui, L, api = ns.theme, ns.ui, ns.L, ns.api

local showcase = {}
ns.showcase = showcase

local frame, model
local open, byItself, zoomBefore, startedAt, whispers = false, false, nil, 0, 0

local function Options() return ns.db.showcase end

-- What there is to choose from -------------------------------------------------------------------
local SCENES = { "world", "theme", "night", "black", "white", "green" }
local LIGHTS = {
    { key = "day", from = { -0.6, -0.5, -0.8 }, ambient = 0.75, glow = { 1, 1, 1 }, strength = 0.8, color = { 1, 0.98, 0.92 } },
    { key = "gold", from = { -0.9, -0.7, -0.3 }, ambient = 0.5, glow = { 1, 0.85, 0.7 }, strength = 1, color = { 1, 0.75, 0.42 } },
    { key = "moon", from = { -0.4, 0.7, -0.7 }, ambient = 0.4, glow = { 0.55, 0.65, 1 }, strength = 0.8, color = { 0.65, 0.8, 1 } },
    { key = "fire", from = { -0.8, 0.2, 0.7 }, ambient = 0.35, glow = { 0.8, 0.45, 0.35 }, strength = 1.1, color = { 1, 0.5, 0.2 } },
    { key = "edge", from = { 0.6, 0.9, -0.3 }, ambient = 0.18, glow = { 0.8, 0.85, 1 }, strength = 1.3, color = { 1, 1, 1 } },
}
-- Colours the whole picture is multiplied by.
local FILTERS = { { key = "none" }, { key = "warm", 1, 0.92, 0.78 }, { key = "cold", 0.8, 0.92, 1 }, { key = "dusk", 1, 0.76, 0.72 },
    { key = "night", 0.55, 0.66, 1 }, { key = "forest", 0.82, 1, 0.8 }, { key = "dark", 0.62, 0.62, 0.62 } }
local BORDERS = { "none", "line", "double", "corners", "white" }
-- Emotes work in both places. The studio has poses of its own as well, the ones with a weapon first.
local EMOTES = { "WAVE", "BOW", "CHEER", "FLEX", "ROAR", "DANCE", "LAUGH", "POINT", "TALK", "KNEEL", "SIT" }
local STUDIO_POSES = { "READY", "SWING", "SHOUT", "CAST", "STAND", "WALK", "RUN" }

local function InStudio() return Options().scene ~= "world" end

-- The studio -------------------------------------------------------------------------------------
local function ApplyLight()
    if not model.SetLight or not CreateVector3D then return end
    local light
    for _, choice in ipairs(LIGHTS) do if choice.key == Options().light then light = choice end end
    light = light or LIGHTS[1]
    pcall(model.SetLight, model, true, { omnidirectional = false, point = CreateVector3D(unpack(light.from)),
        ambientIntensity = light.ambient, ambientColor = CreateColor(unpack(light.glow)),
        diffuseIntensity = light.strength, diffuseColor = CreateColor(unpack(light.color)) })
end

local function ApplyScene()
    local kind = Options().scene
    local studio = InStudio()
    frame.studio:SetShown(studio)
    if not studio then return end
    local back = frame.studio
    local plain = ({ black = { 0, 0, 0 }, white = { 1, 1, 1 }, green = { 0, 0.69, 0.25 } })[kind]
    back.plain:SetShown(plain ~= nil)
    if plain then back.plain:SetColorTexture(plain[1], plain[2], plain[3], 1) end
    back.glow:SetShown(kind == "theme" or kind == "night")
    if kind == "night" then
        back.sky:SetColorTexture(1, 1, 1, 1)
        back.sky:SetGradient("VERTICAL", CreateColor(0.09, 0.08, 0.16, 1), CreateColor(0.03, 0.05, 0.12, 1))
    end
    back.sky:SetShown(kind == "night")
    back.floor:SetShown(kind == "theme" or kind == "night" or kind == "black")
    model:Reload()
end

local function BuildStudio()
    local back = CreateFrame("Frame", nil, frame)
    frame.studio = back
    back:SetAllPoints()
    back:SetFrameLevel(1)
    back:SetClipsChildren(true)
    theme.Fade(theme.Block(back, "panelTop", "BACKGROUND", -8), "panelTop", "panelBottom")
    back.sky = theme.Texture(back, "BACKGROUND", -7)
    back.sky:SetAllPoints()
    back.glow = theme.Texture(back, "BACKGROUND", -4)
    back.glow:SetTexture(theme.MEDIA .. "Glow")
    back.glow:SetPoint("CENTER", 0, 10)
    theme.Tint(back.glow, "accent", 0.22)
    back.plain = theme.Texture(back, "BACKGROUND", -3)
    back.plain:SetAllPoints()
    -- A pool of light on the ground, so you stand on something. It follows the camera.
    back.floor = theme.Texture(back, "BACKGROUND", -2)
    back.floor:SetTexture(theme.MEDIA .. "Glow")
    theme.Tint(back.floor, "accent", 0.42)

    model = ui.Studio(back)
    showcase.model = model
    model:SetAllPoints()
    model:SetFrameLevel(3)
    model.Loaded = ApplyLight
    function model:Moved(x, feet, body)
        back.floor:SetPoint("CENTER", self, "CENTER", x, feet)
        back.floor:SetSize(body * 0.95, body * 0.17)
    end
end

local function LayOutStudio(width, height)
    local back = frame.studio
    local size = math.max(width, height)
    back.glow:SetSize(size * 0.9, size * 0.9)
end

-- Over the picture -------------------------------------------------------------------------------
local function ApplyFilter()
    local tint
    for _, filter in ipairs(FILTERS) do if filter.key == Options().filter and filter[1] then tint = filter end end
    frame.filter:SetShown(tint ~= nil)
    if tint then frame.filter:SetColorTexture(tint[1], tint[2], tint[3], 1) end
end

local function ApplyBorder()
    local kind, over = Options().border, frame.over
    for _, edge in ipairs(over.edges) do edge:SetShown(false) end
    over.edges[1]:SetShown(kind == "line" or kind == "double")
    over.edges[2]:SetShown(kind == "double")
    for _, line in ipairs(over.corners) do line:SetShown(kind == "corners") end
    for _, side in ipairs(over.white) do side:SetShown(kind == "white") end
end

-- The lines keep the same distance from the black bars as from the edge of the screen.
local function PlaceBorder(bar)
    local over = frame.over
    for index, inset in ipairs({ 22, 28 }) do
        over.boxes[index]:SetPoint("TOPLEFT", inset, -inset - bar)
        over.boxes[index]:SetPoint("BOTTOMRIGHT", -inset, inset + bar)
    end
    for _, line in ipairs(over.corners) do
        line:SetPoint(line.corner, line.corner:find("LEFT") and 24 or -24, (24 + bar) * (line.corner:find("TOP") and -1 or 1))
    end
end

local function BuildOver()
    local over = CreateFrame("Frame", nil, frame)
    frame.over = over
    over:SetAllPoints()
    over:SetFrameLevel(10)
    frame.filter = theme.Texture(over, "BACKGROUND", -8)
    frame.filter:SetAllPoints()
    frame.filter:SetBlendMode("MOD")
    frame.vignette = theme.Texture(over, "BACKGROUND", -7)
    frame.vignette:SetTexture(theme.MEDIA .. "Vignette")
    frame.vignette:SetAllPoints()
    frame.vignette:SetVertexColor(0, 0, 0, 0.55)

    -- Picture frames
    over.boxes, over.edges = {}, {}
    for index = 1, 2 do
        over.boxes[index] = CreateFrame("Frame", nil, over)
        over.edges[index] = theme.Border(over.boxes[index], "accent", 1, "ARTWORK", index == 1 and 0.9 or 0.5)
    end
    over.corners = {}
    for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        for across = 1, 2 do
            local line = theme.Line(over, "accent", across == 1, 2, "ARTWORK", 0.95)
            line.corner = corner
            if across == 1 then line:SetWidth(70) else line:SetHeight(70) end
            over.corners[#over.corners + 1] = line
        end
    end
    over.white = {}
    for index, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 26 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 74 }, { "TOPLEFT", "BOTTOMLEFT", 26 },
        { "TOPRIGHT", "BOTTOMRIGHT", 26 } }) do
        local texture = theme.Texture(over, "ARTWORK", 3)
        texture:SetColorTexture(0.96, 0.95, 0.92, 1)
        texture:SetPoint(side[1])
        texture:SetPoint(side[2])
        if index <= 2 then texture:SetHeight(side[3]) else texture:SetWidth(side[3]) end
        over.white[index] = texture
    end

    -- Lines at every third, to place yourself by. They're never in the photo.
    over.grid = {}
    for index = 1, 4 do
        local line = theme.Line(over, "text", index <= 2, 1, "OVERLAY", 0.35)
        over.grid[index] = line
    end

    -- Black bars that slide in from above and below
    frame.bars = {}
    for index = 1, 2 do
        local bar = theme.Texture(over, "ARTWORK", 1)
        bar:SetColorTexture(0, 0, 0, 1)
        frame.bars[index] = bar
    end
end

local function LayOutOver(width, height)
    local grid = frame.over.grid
    for index = 1, 2 do
        grid[index]:SetPoint("TOPLEFT", 0, -height * index / 3)
        grid[index]:SetWidth(width)
        grid[index + 2]:SetPoint("TOPLEFT", width * index / 3, 0)
        grid[index + 2]:SetHeight(height)
    end
end

local function BarHeight() return math.floor(frame:GetHeight() * 0.075) end
-- The white card has edges of its own, so the bars stay away while it's up.
local function BarsOn() return Options().bars and Options().border ~= "white" end
local function SlideBars(shown, now)
    local from, to = frame.barPart or 0, shown and 1 or 0
    ui.Animate("showcaseBars", now and 0 or 0.6, function(part)
        frame.barPart = from + (to - from) * part
        local height = math.max(0.5, BarHeight() * frame.barPart)
        frame.bars[1]:SetPoint("TOPLEFT")
        frame.bars[1]:SetPoint("TOPRIGHT")
        frame.bars[2]:SetPoint("BOTTOMLEFT")
        frame.bars[2]:SetPoint("BOTTOMRIGHT")
        for _, bar in ipairs(frame.bars) do
            bar:SetHeight(height)
            bar:SetShown(frame.barPart > 0.01)
        end
        PlaceBorder(BarHeight() * frame.barPart)
    end)
end

-- Your name and your gear ------------------------------------------------------------------------
local LEFT, RIGHT = { 1, 2, 3, 15, 5, 9, 16, 17 }, { 10, 6, 7, 8, 11, 12, 13, 14, 18 }
local ROW, ICON, LINE = 46, 36, 330
local BESIDE = LINE - 262 -- what a line needs besides the item's name

-- The game's own item tooltip is hidden along with the interface, so Showcase has one of its own.
local itemTip
local function HideItemTip() if itemTip then itemTip:Hide() end end
local function ShowItemTip(line)
    if frame.shooting or ui.MenuOpen() then return end
    itemTip = itemTip or CreateFrame("GameTooltip", "HeroiqueShowcaseTooltip", frame, "GameTooltipTemplate")
    itemTip:SetFrameStrata("TOOLTIP")
    itemTip:SetOwner(line, "ANCHOR_NONE")
    itemTip:ClearAllPoints()
    if line.faces == "LEFT" then
        -- Clear of both lists when they stand together.
        itemTip:SetPoint("TOPLEFT", line, "TOPLEFT", (frame.text.lean > 0.5 and frame.text.listsEnd - line.home or line:GetWidth()) + 6, 0)
    else
        itemTip:SetPoint("TOPRIGHT", line, "TOPLEFT", -6, 0)
    end
    if itemTip:SetInventoryItem("player", line.slotID) then itemTip:Show() else itemTip:Hide() end
end

-- Which side of its line the icon is on.
local function Face(line, side)
    if line.faces == side then return end
    line.faces = side
    local other, inward = side == "LEFT" and "RIGHT" or "LEFT", side == "LEFT" and 1 or -1
    line:ClearAllPoints()
    for _, part in ipairs({ line.edge, line.frameOf, line.name, line.note }) do part:ClearAllPoints() end
    line.edge:SetPoint("TOP" .. side)
    line.edge:SetPoint("BOTTOM" .. side)
    line.frameOf:SetPoint(side, inward * 8, 0)
    line.name:SetPoint("BOTTOM" .. side, line.frameOf, other, inward * 10, 1)
    line.note:SetPoint("TOP" .. side, line.frameOf, other, inward * 10, -3)
end

local function BuildText()
    local text = CreateFrame("Frame", nil, frame)
    frame.text = text
    -- lean: 0 with your gear on both sides of you, 1 with the lists side by side and you next to them.
    text.lean = 0
    text:SetAllPoints()
    text:SetFrameLevel(12)
    -- A soft shade behind the name, so it reads on any background. It lies under the picture frames.
    text.shade = theme.Texture(frame.over, "BACKGROUND", -6)
    text.shade:SetPoint("BOTTOMLEFT")
    text.shade:SetPoint("BOTTOMRIGHT")
    text.shade:SetColorTexture(1, 1, 1, 1)
    text.shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.62), CreateColor(0, 0, 0, 0))
    text.name = theme.Label(text, "Hero", "text", "CENTER")
    text.about = theme.Label(text, "HeroSub", "text", "CENTER")
    text.about:SetPoint("TOP", text.name, "BOTTOM", 0, -4)
    text.about:SetAlpha(0.85)
    -- The six numbers from under your character, in a row below your name.
    text.stats = {}
    for index = 1, 6 do
        local cell = CreateFrame("Frame", nil, text)
        cell:SetSize(118, 40)
        cell.value = theme.Label(cell, "Value", "text", "CENTER")
        cell.value:SetPoint("TOP")
        cell.label = theme.Label(cell, "Body", "text", "CENTER")
        cell.label:SetPoint("TOP", cell.value, "BOTTOM", 0, -3)
        if index > 1 then
            cell.line = theme.Texture(cell, "ARTWORK")
            cell.line:SetPoint("LEFT", 0, 0)
            cell.line:SetSize(1, 26)
            cell.line:SetColorTexture(1, 1, 1, 0.18)
        end
        text.stats[index] = cell
    end
    text.clock = theme.Label(text, "HeroSub", "text", "RIGHT")
    text.whispers = theme.Label(text, "HeroSub", "accent", "LEFT")
    text.lines = {}
    -- Your gear in two columns: icon, name and item level on a dark strip that fades towards you.
    for column, list in ipairs({ LEFT, RIGHT }) do
        for index, slotID in ipairs(list) do
            local line = CreateFrame("Frame", nil, text)
            line:SetSize(LINE, ROW - 4)
            line.plate = theme.Texture(line, "BACKGROUND", -2)
            line.plate:SetAllPoints()
            line.plate:SetColorTexture(1, 1, 1, 1)
            -- A thin line in the item's color along the outer edge.
            line.edge = theme.Texture(line, "BORDER")
            line.edge:SetWidth(2)
            local frameOf = CreateFrame("Frame", nil, line)
            line.frameOf = frameOf
            frameOf:SetSize(ICON, ICON)
            line.icon = theme.Texture(frameOf, "ARTWORK")
            line.icon:SetAllPoints()
            line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            line.border = theme.Border(frameOf, "border", 1, "OVERLAY")
            line.name = theme.Label(line, "HeroSub", "text")
            line.note = theme.Label(line, "Body", "text")
            line.note:SetTextColor(0.78, 0.76, 0.72)
            line.slotID, line.column, line.index, line.reveal = slotID, column, index, 0
            Face(line, column == 1 and "LEFT" or "RIGHT")
            line:SetScript("OnEnter", ShowItemTip)
            line:SetScript("OnLeave", HideItemTip)
            text.lines[#text.lines + 1] = line
        end
    end
end

local function FillText()
    local text, options = frame.text, Options()
    -- White backgrounds need dark letters, and backgrounds of one color no shade.
    local ink = options.scene == "white" and { 0.12, 0.1, 0.09 } or { 0.97, 0.94, 0.88 }
    for _, label in ipairs({ text.name, text.about, text.clock }) do theme.InkColor(label, ink[1], ink[2], ink[3]) end
    text.plain = options.scene == "white" or options.scene == "green"
    -- On a bright background the strips behind your gear don't fade, or the names at their ends would get lost.
    text.dark, text.clear = CreateColor(0.03, 0.03, 0.04, text.plain and 0.94 or 0.82), CreateColor(0.03, 0.03, 0.04, text.plain and 0.86 or 0.06)
    text.name:SetText(ns.db.header.title and UnitPVPName and UnitPVPName("player") or UnitName("player") or "")
    local about = L.LEVEL:format(UnitLevel("player")) .. " " .. (UnitRace("player")) .. " " .. (UnitClass("player"))
    local guild = GetGuildInfo("player")
    if options.guild and guild then about = L.NAME_AND_GUILD:format(about, guild) end
    text.about:SetText(about)
    local keys, count = ns.presets.Layout().keys, 0
    for index, cell in ipairs(text.stats) do
        local stat = ns.stats.byID[keys[index]]
        cell:SetShown(stat ~= nil)
        if stat then
            count = count + 1
            cell.place = count
            cell.value:SetText(ns.stats.Value(stat))
            cell.label:SetText(ns.stats.FullName(stat))
            if theme.TextWidth(cell.label) > 110 then cell.label:SetText(ns.stats.Label(stat)) end
            theme.InkColor(cell.value, ink[1], ink[2], ink[3])
            theme.InkColor(cell.label, ink[1] * 0.8, ink[2] * 0.8, ink[3] * 0.8)
            theme.Shrink(cell.value, 110)
            theme.Shrink(cell.label, 110)
        end
    end
    for _, cell in ipairs(text.stats) do
        cell:SetPoint("TOP", text.about, "BOTTOM", ((cell.place or 1) - (count + 1) / 2) * 118, -14)
        if cell.line then cell.line:SetShown(cell.place ~= 1) end
    end
    local shown = { 0, 0 }
    for _, line in ipairs(text.lines) do
        local slot = ns.gear.slots[line.slotID]
        local has = slot and slot.link and slot.name
        line:SetShown(has ~= nil and has ~= false)
        if has then
            line.place = shown[line.column]
            shown[line.column] = shown[line.column] + 1
            line.name:SetText(slot.name)
            -- The game's own item colors, whatever the theme: the strip is always dark.
            local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[slot.quality or 1]
            local r, g, b = 1, 1, 1
            if color then r, g, b = color.r, color.g, color.b end
            theme.InkColor(line.name, r, g, b)
            line.edge:SetColorTexture(r, g, b, 0.9)
            line.border:SetColor(r * 0.8, g * 0.8, b * 0.8)
            line.icon:SetTexture(GetInventoryItemTexture("player", line.slotID))
            line.note:SetText(slot.level and slot.level > 1 and L.SLOT_LEVEL:format(L.SLOTS[line.slotID], slot.level) or L.SLOTS[line.slotID])
        end
    end
    text.counts, text.cells = shown, count
end

-- Where a line of your gear stands: at its place, or on the way to it while it appears or changes sides.
local function PutLine(line)
    local text = frame.text
    -- The right list fades out on its side of the screen, turns around and fades in beside the left one.
    local turned = line.column == 2 and math.min(1, math.abs(text.lean - 0.5) * 2.4) or 1
    line:SetAlpha(line.reveal * turned)
    local late = (1 - line.reveal) * 16
    if line.column == 1 then
        line:SetPoint("TOPLEFT", text, "BOTTOMLEFT", line.home - late, line.y)
    elseif line.faces == "LEFT" then
        line:SetPoint("TOPLEFT", text, "BOTTOMLEFT", line.home + late + (1 - turned) * 40, line.y)
    else
        line:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT", -line.home + late + (1 - turned) * 40, line.y)
    end
end

local function Together() return Options().lists == "together" and Options().text == "all" end

-- Dresses the lines for one of the two layouts and works out how wide they are in it.
local function FitLines(together)
    local text, width = frame.text, frame:GetWidth()
    local margin = math.max(40, width * 0.045)
    -- Apart there's room for any name. Together, the lists leave more than half of the screen to you.
    local most = together and ns.formulas.Clamp(width * 0.22, 236, LINE) or LINE
    local wide = { 0, 0 }
    for _, line in ipairs(text.lines) do
        if line.place then
            theme.Shrink(line.name, most - BESIDE)
            theme.Shrink(line.note, most - BESIDE)
            wide[line.column] = math.max(wide[line.column], theme.TextWidth(line.name), theme.TextWidth(line.note))
        end
    end
    for column = 1, 2 do wide[column] = together and math.min(most, wide[column] + BESIDE + 14) or LINE end
    text.listsEnd = margin + wide[1] + 14 + wide[2]
    for _, line in ipairs(text.lines) do
        Face(line, (line.column == 1 or together) and "LEFT" or "RIGHT")
        local left = line.faces == "LEFT"
        line.plate:SetGradient("HORIZONTAL", left and text.dark or text.clear, left and text.clear or text.dark)
        line:SetWidth(wide[line.column])
        line.home = margin + (line.column == 2 and together and wide[1] + 14 or 0)
    end
    text.fitted = together
end

-- Puts everything where it belongs between the two layouts, your character too.
local function Lean(lean)
    local text = frame.text
    text.lean = lean
    if text.fitted ~= (lean > 0.5) then FitLines(lean > 0.5) end
    for _, line in ipairs(text.lines) do if line.place then PutLine(line) end end
    local aside = text.aside * lean
    if not InStudio() and not ns.sideCamera.Available() then aside = 0 end
    -- Your name and numbers stay on the screen, however far you step aside.
    local reach = math.max(0, frame:GetWidth() / 2 - text.half - 24)
    text.name:SetPoint("BOTTOM", math.min(aside, reach), text.nameY)
    model:StepAside(aside)
    frame.studio.glow:SetPoint("CENTER", aside, 10)
end

-- Goes to the layout you've picked. The world's camera glides there by itself.
local function Arrange(now)
    local text = frame.text
    local from, to = text.lean, Together() and 1 or 0
    ns.sideCamera.Aim(to == 1 and not InStudio() and text.aside / (frame:GetWidth() / 2) or 0)
    if to == 1 and not InStudio() and not now and ns.sideCamera.Blocked() then showcase.Say(L.TARGETS_SELF) end
    ui.Animate("showcaseLists", (now or from == to) and 0 or 0.8, function(part) Lean(from + (to - from) * part) end)
end

local function PlaceText()
    local text, height = frame.text, frame:GetHeight()
    local bar = BarsOn() and BarHeight() or 0
    local lift = Options().border == "white" and 62 or 0
    text.nameY = math.max(bar, lift) + height * 0.03 + (Options().text == "all" and 80 or 30)
    text.half = Options().text == "all" and math.max(1, text.cells) * 59 or 170
    model.over = math.max(bar, lift > 0 and 26 or 0) + height * 0.025
    model.under = Options().text == "none" and model.over or math.max(bar, lift) + height * 0.03 + (Options().text == "all" and 122 or 72)
    text.clock:SetPoint("TOPRIGHT", -46, -(bar + 42))
    text.whispers:SetPoint("TOPLEFT", 46, -(bar + 42))
    text.shade:SetHeight(math.max(bar, lift) + height * 0.03 + 210)
    -- Both columns start at the same height, clear of the clock above and your name below.
    local rows = math.max(1, text.counts[1], text.counts[2])
    local pitch = math.min(ROW, height * 0.66 / rows)
    local top = height * 0.53 + rows * pitch / 2
    for _, line in ipairs(text.lines) do
        if line.place then
            line:SetHeight(pitch - 4)
            line.y = top - line.place * pitch
        end
    end
    -- With the lists together you stand in the middle of what's left of the screen.
    FitLines(true)
    text.aside = math.min(text.listsEnd / 2, frame:GetWidth() * 0.27)
    FitLines(text.lean > 0.5)
    Lean(text.lean)
end

-- The words drift in one after another.
local function ShowText(now)
    local kind, text = Options().text, frame.text
    local names, gear = kind ~= "none", kind == "all"
    -- Your gear answers to the mouse only while it shows, and lets clicks through, so you can still drag the camera there.
    for _, line in ipairs(text.lines) do
        line:SetMouseClickEnabled(false)
        line:SetMouseMotionEnabled(gear)
    end
    if not gear then HideItemTip() end
    ui.Animate("showcaseText", now and 0 or 1, function(part)
        local function Ease(delay) return ns.formulas.Clamp((part - delay) / 0.4, 0, 1) end
        text.name:SetAlpha(names and Ease(0) or 0)
        text.about:SetAlpha(names and Ease(0.1) * 0.85 or 0)
        for index, cell in ipairs(text.stats) do cell:SetAlpha(gear and Ease(0.15 + index * 0.05) or 0) end
        text.shade:SetAlpha(names and not text.plain and Ease(0) or 0)
        for _, line in ipairs(text.lines) do
            if line.place then
                local share = gear and Ease(0.1 + line.place * 0.055) or 0
                line.reveal = share
                PutLine(line)
            end
        end
    end)
    text.clock:SetShown(kind ~= "none")
    text.whispers:SetShown(kind ~= "none")
end

local function Clock()
    if not open then return end
    local minutes = math.floor((GetTime() - startedAt) / 60)
    frame.text.clock:SetText(UnitIsAFK("player") and minutes > 0 and L.AWAY:format(date("%H:%M"), minutes) or date("%H:%M"))
    frame.text.whispers:SetText(whispers == 0 and "" or whispers == 1 and L.ONE_WHISPER or L.WHISPERS:format(whispers))
end

-- The camera -------------------------------------------------------------------------------------
local function Turn(on)
    if MoveViewLeftStop then MoveViewLeftStop() end
    if on and not InStudio() and MoveViewLeftStart then MoveViewLeftStart(0.035 * Options().speed) end
end

local function Zoom(distance)
    if not GetCameraZoom or not CameraZoomIn or not CameraZoomOut then return end
    local away = GetCameraZoom() - distance
    if away > 0.1 then CameraZoomIn(away) elseif away < -0.1 then CameraZoomOut(-away) end
end

-- The toolbar ------------------------------------------------------------------------------------
local tools = {}
local lastX, lastY, restingSince = 0, 0, 0 -- where the mouse was last seen, and since when

local function Choices(names, list, option, apply)
    return function()
        local items = {}
        for index, choice in ipairs(list) do
            local key = type(choice) == "table" and choice.key or choice
            items[index] = { text = names[key], selected = Options()[option] == key, keepOpen = false, run = function()
                Options()[option] = key
                apply()
                showcase.UpdateTools()
            end }
        end
        return items
    end
end

local function Emote(index)
    local emote = EMOTES[index]
    if not emote then return end
    if InStudio() then model:Pose(emote) else api.PerformEmote(emote) end
end

local function PoseItems()
    local items = {}
    if InStudio() then
        for _, pose in ipairs(STUDIO_POSES) do
            if pose ~= "CAST" or UnitPowerMax("player", 0) > 0 then
                items[#items + 1] = { text = L.POSES[pose], selected = model.pose == pose, run = function() model:Pose(pose) end }
            end
        end
    end
    for index, emote in ipairs(EMOTES) do
        items[#items + 1] = { text = L.POSES[emote], note = index <= 6 and tostring(index) or nil,
            selected = InStudio() and model.pose == emote, run = function() Emote(index) end }
    end
    return items
end

local function CameraItems()
    local items = {}
    for index, aim in ipairs({ "whole", "upper", "face" }) do
        items[index] = { text = L.CAMERA[aim], run = function() model:LookAt(aim) end }
    end
    items[4] = { text = L.CAMERA.reset, run = function() model:ResetView() end }
    return items
end

-- In the studio this only changes the picture. In the world you draw your weapons, as the key for it does.
local function ToggleWeapons()
    if InStudio() then
        Options().drawn = not Options().drawn
        model:Draw(Options().drawn)
        showcase.UpdateTools()
    elseif ToggleSheath then
        ToggleSheath()
        C_Timer.After(0.3, showcase.UpdateTools)
    end
end

local function WeaponsDrawn()
    if InStudio() then return Options().drawn end
    return GetSheathState ~= nil and (GetSheathState() or 1) > 1
end

local function SetTurning(on)
    Options().turn = on
    Turn(on)
    showcase.UpdateTools()
end

local function CycleText()
    Options().text = ({ all = "name", name = "none", none = "all" })[Options().text] or "all"
    PlaceText()
    ShowText()
    Arrange()
    showcase.UpdateTools()
end

-- Asking for them side by side while they're hidden brings them back.
local function SwitchLists()
    Options().lists = Together() and "apart" or "together"
    if Options().text ~= "all" then
        Options().text = "all"
        PlaceText()
        ShowText()
    end
    Arrange()
    showcase.UpdateTools()
end

local function SceneChanged()
    ApplyScene()
    Turn(Options().turn)
    FillText()
    PlaceText()
    Arrange(true)
    ShowText(true)
    if frame.lastScene and InStudio() and frame.lastScene == "world" then showcase.Say(L.STUDIO_KEYS) end
    frame.lastScene = Options().scene
    frame.vignette:SetShown(not ({ white = true, green = true, black = true })[Options().scene])
end

local function TakePhoto()
    if frame.shooting then return end
    frame.shooting = true
    ui.CloseMenu()
    ui.HideTip()
    HideItemTip()
    frame.tools:Hide()
    frame.hint:Hide()
    for _, line in ipairs(frame.over.grid) do line:Hide() end
    -- One frame for the tools to be gone, then the picture.
    C_Timer.After(0.1, function() if open then Screenshot() end end)
    C_Timer.After(1.5, function() showcase.PhotoDone() end)
end

function showcase.PhotoDone(saved)
    if not frame or not frame.shooting then return end
    frame.shooting = false
    if not open then return end
    frame.tools:SetShown(frame.toolsAwake)
    showcase.UpdateTools()
    if saved ~= nil then showcase.Say(saved and L.PHOTO_SAVED or L.PHOTO_FAILED) end
end

function showcase.Say(words)
    frame.hint:SetText(words)
    frame.hint:Show()
    ui.Animate("showcaseHint", 5, function(part)
        -- the curve runs fast first, so most of the five seconds are the last tenth of it
        frame.hint:SetAlpha(part < 0.97 and math.min(1, part * 6) or math.max(0, (1 - part) / 0.03))
    end, function() frame.hint:Hide() end)
end

-- Hides the buttons until the mouse goes to the bottom of the screen, or keeps them again. Remembered for next time.
local function KeepTools(keep)
    Options().toolbar = keep
    ui.CloseMenu()
    ui.HideTip()
    if keep then
        restingSince = GetTime()
        ui.StopAnimation("showcaseHint")
        frame.hint:Hide()
    else
        frame.leftEdge, frame.toolsAwake = false, false
        ui.Fade(frame.tools, false, 0.25)
        showcase.Say(L.TOOLS_HIDDEN)
    end
    showcase.UpdateTools()
end

local function BuildTools()
    local bar = CreateFrame("Frame", nil, frame)
    frame.tools = bar
    bar:SetFrameLevel(20)
    bar:SetHeight(34)
    bar:EnableMouse(true)
    theme.Block(bar, "window", "BACKGROUND", 0, 0.92)
    theme.Border(bar, "headerRule", 1, "BORDER", 0.7)
    local function Add(key, run)
        local button = ui.Button(bar, L.PHOTO[key][1], 70, run, true)
        local function Words() return key == "HIDE" and not Options().toolbar and L.KEEP_TOOLS or L.PHOTO[key] end
        if L.PHOTO[key][2] then ui.Explain(button, function() return Words()[1] end, function() return Words()[2] end, "above") end
        tools[key] = button
        tools[#tools + 1] = button
        return button
    end
    local function Menu(items) return function(self) ui.OpenMenu(self, items(), 170, true) end end
    Add("SCENE", Menu(Choices(L.SCENES, SCENES, "scene", SceneChanged)))
    Add("CAMERA", Menu(CameraItems))
    Add("POSE", Menu(PoseItems))
    Add("WEAPONS", ToggleWeapons)
    Add("LIGHT", Menu(Choices(L.LIGHTS, LIGHTS, "light", ApplyLight)))
    Add("FILTER", Menu(Choices(L.FILTERS, FILTERS, "filter", ApplyFilter)))
    Add("FRAME", Menu(Choices(L.BORDERS, BORDERS, "border", function()
        ApplyBorder()
        SlideBars(BarsOn())
        PlaceText()
        ShowText(true)
    end)))
    Add("STILL", function()
        model.still = not model.still
        if model.SetPaused then model:SetPaused(model.still) end
        showcase.UpdateTools()
    end)
    Add("TURN", function() SetTurning(not Options().turn) end)
    Add("BARS", function()
        Options().bars = not Options().bars
        SlideBars(BarsOn())
        PlaceText()
        ShowText(true)
        showcase.UpdateTools()
    end)
    Add("GRID", function()
        frame.gridOn = not frame.gridOn
        showcase.UpdateTools()
    end)
    Add("TEXT", CycleText)
    Add("LISTS", SwitchLists)
    Add("PHOTO", TakePhoto)
    Add("HIDE", function() KeepTools(not Options().toolbar) end)
    Add("CLOSE", function() showcase.Close() end)
    -- Says that the buttons are about to fade. It sits on their bar, so it fades along with them.
    bar.note = theme.Label(bar, "Small", "text", "CENTER")
    bar.note:SetPoint("BOTTOM", bar, "TOP", 0, 6)
    bar.note:SetText(L.TOOLS_FADE)
    bar.note:SetAlpha(0)
    frame.hint = theme.Label(frame.text, "HeroSub", "text", "CENTER")
    frame.hint:SetPoint("BOTTOM", 0, 66)
    frame.hint:Hide()
end

function showcase.UpdateTools()
    if not open then return end
    local studio = InStudio()
    tools.LIGHT:SetShown(studio)
    tools.CAMERA:SetShown(studio)
    tools.WEAPONS:SetShown(studio and model.SetSheathed ~= nil or not studio and ToggleSheath ~= nil)
    tools.WEAPONS:SetActive(WeaponsDrawn())
    tools.STILL:SetShown(studio and model.SetPaused ~= nil)
    tools.TURN:SetShown(not studio and MoveViewLeftStart ~= nil)
    tools.POSE:SetText(studio and L.PHOTO.POSE[1] or L.EMOTE)
    tools.HIDE:SetText(Options().toolbar and L.PHOTO.HIDE[1] or L.KEEP_TOOLS[1])
    tools.STILL:SetActive(model.still or false)
    tools.TURN:SetActive(Options().turn)
    tools.BARS:SetActive(Options().bars)
    tools.GRID:SetActive(frame.gridOn or false)
    tools.TEXT:SetActive(Options().text ~= "none")
    tools.LISTS:SetActive(Together())
    for _, line in ipairs(frame.over.grid) do line:SetShown(frame.gridOn or false) end
    local x = 5
    for _, button in ipairs(tools) do
        if button:IsShown() then
            button:FitText(44)
            button:SetPoint("LEFT", x, 0)
            x = x + button:GetWidth() + 4
        end
    end
    frame.tools:SetWidth(x + 1)
    -- On a narrow screen the whole bar is drawn a little smaller.
    frame.tools:SetScale(math.min(1, (frame:GetWidth() - 16) / (x + 1)))
    frame.tools:SetPoint("BOTTOM", 0, 8)
end

-- With the buttons hidden, they come up while the mouse is at the bottom of the screen. Right after hiding them the mouse
-- is still there, so it has to leave first. A drag that ends up there doesn't count.
local EDGE = 50
local function AtEdge(y)
    local there = y / frame:GetEffectiveScale() < EDGE or frame.toolsAwake and frame.tools:IsMouseOver()
    if not there then frame.leftEdge = true end
    local dragging = not frame.toolsAwake and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton"))
    return there and frame.leftEdge and not dragging
end

-- The tools wake up when the mouse moves and leave when it rests. The note says so shortly before.
local RESTS, WARNS = 4, 1.2
local function ShowNote(shown)
    local note = frame.tools.note
    if note.shown == shown then return end
    note.shown = shown
    local from = note:GetAlpha()
    ui.Animate("showcaseNote", 0.3, function(part) note:SetAlpha(from + ((shown and 1 or 0) - from) * part) end)
end
local function WatchMouse(self, elapsed)
    self.wait = (self.wait or 0) + elapsed
    if self.wait < 0.1 then return end
    self.wait = 0
    -- In the world, the camera stops circling as soon as you take hold of it, and carries on a little after you let go.
    if not InStudio() and Options().turn then
        local held = (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) and not frame.tools:IsMouseOver()
        if held then
            if not frame.holding then Turn(false) end
            frame.holding = GetTime()
        elseif frame.holding and GetTime() - frame.holding > 4 then
            frame.holding = nil
            Turn(true)
        end
    end
    local x, y = GetCursorPosition()
    if math.abs(x - lastX) + math.abs(y - lastY) > 3 or frame.tools:IsMouseOver() or ui.MenuOpen() then
        lastX, lastY, restingSince = x, y, GetTime()
    end
    local rested = GetTime() - restingSince
    local awake = rested < RESTS
    -- Once the bar is on its way out the note goes with it; it's put away when the bar comes back.
    if Options().toolbar and awake then ShowNote(rested > WARNS and frame.toolsAwake) elseif not Options().toolbar then ShowNote(false) end
    if not Options().toolbar then awake = AtEdge(y) or frame.toolsAwake and ui.MenuOpen() or false end
    if frame.toolsAwake ~= awake and not frame.shooting then
        frame.toolsAwake = awake
        ui.Fade(frame.tools, awake, awake and 0.2 or 0.6)
    end
end

-- Keys -------------------------------------------------------------------------------------------
-- Walking, jumping and turning the camera go on as usual. A key that would open or cast something ends Showcase first, so
-- nothing happens behind a hidden interface.
local STAYS = { "^MOVE", "^TURN", "^STRAFE", "^PITCH", "^JUMP", "^TOGGLERUN", "^TOGGLEAUTORUN", "^CAMERA", "^SITORSTAND",
    "^TOGGLESHEATH", "^SCREENSHOT", "^FLIPCAMERA", "^NEXTVIEW", "^PREVVIEW", "^MASTERVOLUME", "^TOGGLEMUSIC", "^TOGGLESOUND" }

local function OnKey(self, key)
    if InCombatLockdown() then return end
    local ours = true
    if key == "ESCAPE" then
        showcase.Close()
    elseif key == "SPACE" then
        CycleText()
    elseif key == "R" and not InStudio() then
        SetTurning(not Options().turn)
    elseif key == "P" then
        TakePhoto()
    elseif key == "G" then
        SwitchLists()
    elseif key == "H" then
        KeepTools(not Options().toolbar)
    elseif key:find("^[1-6]$") then
        Emote(tonumber(key))
    else
        ours = false
        if not key:find("SHIFT") and not key:find("CTRL") and not key:find("ALT") and not key:find("META") then
            local action = GetBindingAction and GetBindingAction(key) or ""
            local stays = false
            for _, pattern in ipairs(STAYS) do if action:find(pattern) then stays = true end end
            if action == "TOGGLEUI" or action == "HEROIQUE_SHOWCASE" then
                ours = true
                showcase.Close()
            elseif action == "TOGGLESHEATH" and InStudio() then
                ours = true
                ToggleWeapons()
            elseif not stays and (action ~= "" or key == "ENTER") then
                showcase.Close()
            end
        end
    end
    self:SetPropagateKeyboardInput(not ours)
end

-- Opening and closing ----------------------------------------------------------------------------
local function Build()
    frame = CreateFrame("Frame", "HeroiqueShowcaseFrame")
    showcase.frame = frame
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN")
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("BOTTOMRIGHT")
    BuildStudio()
    BuildOver()
    BuildText()
    BuildTools()
    frame:SetScript("OnKeyDown", OnKey)
    frame:SetScript("OnUpdate", WatchMouse)
    -- Anything that brings the interface back, such as a cutscene ending, ends Showcase too.
    UIParent:HookScript("OnShow", function() if open then showcase.Close() end end)
end

function showcase.IsOpen() return open end

function showcase.Open(away)
    if open then return end
    if InCombatLockdown() then
        if not away then ns.Print(L.NO_SHOWCASE_IN_COMBAT) end
        return
    end
    if not frame then Build() end
    open, byItself, startedAt, whispers = true, away or false, GetTime(), 0
    ns.gear.Read()
    frame:SetScale(UIParent:GetEffectiveScale())
    UIParent:Hide()
    ui.SetHost(frame)
    frame:SetAlpha(0)
    frame:Show()
    frame:EnableKeyboard(true)
    frame:SetPropagateKeyboardInput(true)
    LayOutStudio(frame:GetWidth(), frame:GetHeight())
    LayOutOver(frame:GetWidth(), frame:GetHeight())
    model.still, frame.gridOn = false, false
    model.drawn = Options().drawn
    if model.SetPaused then model:SetPaused(false) end
    FillText()
    frame.text.lean = Together() and 1 or 0
    PlaceText()
    model:ResetView(true)
    SceneChanged()
    ApplyFilter()
    ApplyBorder()
    frame.barPart = 0
    SlideBars(BarsOn())
    ShowText()
    showcase.UpdateTools()
    zoomBefore = GetCameraZoom and GetCameraZoom() or nil
    frame.holding = nil
    if not InStudio() then
        Zoom(6)
        -- Opened by your own click or key, you draw your weapons as well.
        if not away and Options().drawn and ToggleSheath and not WeaponsDrawn() then ToggleSheath() end
    end
    Clock()
    frame.ticker = frame.ticker or C_Timer.NewTicker(10, Clock)
    lastX, lastY = GetCursorPosition()
    restingSince, frame.toolsAwake, frame.leftEdge = GetTime(), Options().toolbar, false
    frame.tools:SetAlpha(1)
    frame.tools:SetShown(Options().toolbar)
    ui.Fade(frame, true, 0.5)
    showcase.Say(not Options().toolbar and L.TOOLS_HIDDEN or InStudio() and L.STUDIO_KEYS or L.SHOWCASE_KEYS)
end

function showcase.Close()
    if not open then return end
    open = false
    if MoveViewLeftStop then MoveViewLeftStop() end
    ns.sideCamera.Aim(0)
    if zoomBefore then Zoom(zoomBefore) end
    if frame.ticker then
        frame.ticker:Cancel()
        frame.ticker = nil
    end
    for _, key in ipairs({ "showcaseBars", "showcaseText", "showcaseLists", "showcaseHint" }) do ui.StopAnimation(key) end
    ui.StopAnimation(frame)
    ui.StopAnimation(frame.tools)
    frame.shooting = false
    HideItemTip()
    frame:EnableKeyboard(false)
    frame:Hide()
    ui.SetHost(UIParent)
    UIParent:Show()
end

function showcase.Toggle()
    if open then showcase.Close() else showcase.Open() end
end
ns.commands.showcase = showcase.Toggle

-- Things that need you ---------------------------------------------------------------------------
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "READY_CHECK", "PARTY_INVITE_REQUEST", "GUILD_INVITE_REQUEST", "CONFIRM_SUMMON",
    "DUEL_REQUESTED", "DUEL_TO_THE_DEATH_REQUESTED", "QUEST_DETAIL", "QUEST_ACCEPT_CONFIRM", "INSTANCE_LOCK_START", "INSTANCE_BOOT_START",
    "RESURRECT_REQUEST", "TRADE_SHOW", "PLAYER_DEAD", "PLAYER_CAMPING", "PLAYER_QUITING", "PLAYER_LEAVING_WORLD",
    "PLAYER_LOGOUT", "CINEMATIC_START", "PLAY_MOVIE", "LOOT_BIND_CONFIRM", "START_LOOT_ROLL" }) do
    ns.On(event, function() if open then showcase.Close() end end)
end
ns.On("UPDATE_BATTLEFIELD_STATUS", function(index)
    if open and GetBattlefieldStatus and GetBattlefieldStatus(index) == "confirm" then showcase.Close() end
end)
for _, event in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }) do
    ns.On(event, function()
        if not open then return end
        whispers = whispers + 1
        Clock()
    end)
end
-- Changed gear shows up in the studio too.
ns.On("UNIT_MODEL_CHANGED", function(unit)
    if open and unit == "player" and InStudio() then ns.Soon("studio", 0.2, function() if open then model:Reload() end end) end
end)
ns.On("GearChanged", function()
    if not open then return end
    FillText()
    PlaceText()
    ShowText(true)
end)
ns.On("StatsChanged", function() if open then ns.Soon("showcaseStats", 0.3, function() if open then FillText() end end) end end)
ns.On("PLAYER_TARGET_CHANGED", function()
    if open and Together() and not InStudio() and ns.sideCamera.Blocked() then showcase.Say(L.TARGETS_SELF) end
end)
ns.On("SCREENSHOT_SUCCEEDED", function() showcase.PhotoDone(true) end)
ns.On("SCREENSHOT_FAILED", function() showcase.PhotoDone(false) end)

-- Going away from the keyboard, if you've asked for it -------------------------------------------
local BUSY = { "AuctionFrame", "TradeFrame", "MailFrame", "MerchantFrame", "BankFrame", "TradeSkillFrame", "CraftFrame",
    "GuildBankFrame", "MovieFrame", "CinematicFrame" }

local function CanStartAlone()
    if InCombatLockdown() or not UIParent:IsShown() then return false end
    if (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player")) then return false end
    for _, name in ipairs(BUSY) do
        local other = _G[name]
        if type(other) == "table" and other.IsShown and other:IsShown() then return false end
    end
    return true
end

ns.On("PLAYER_FLAGS_CHANGED", function(unit)
    if unit ~= "player" or not ns.db then return end
    if UnitIsAFK("player") then
        if ns.db.replace and Options().afk and not open and CanStartAlone() then showcase.Open(true) end
    elseif open and byItself then
        showcase.Close()
    end
end)
