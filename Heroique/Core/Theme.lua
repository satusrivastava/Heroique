local _, ns = ...

local theme = {}
ns.theme = theme

local MEDIA = "Interface\\AddOns\\Heroique\\Media\\"
theme.MEDIA = MEDIA

-- Colours ----------------------------------------------------------------------------------------
-- theme.colors holds the current theme's colours by name (see Data\Themes.lua). The tables are made once and refilled
-- when the theme changes, and everything painted through this file is remembered and painted again, so a theme can be
-- changed live without a /reload.
local colors = {}
theme.colors = colors

local function Fill(target, value)
    local hex, alpha = value, 1
    if type(value) == "table" then hex, alpha = value[1], value[2] end
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    target[1], target[2], target[3], target[4] = tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, alpha
    return target
end

-- A colour of any theme, for the previews in Settings.
function theme.PaletteColor(key, name)
    return Fill({}, ns.PALETTES[key][name])
end

local painted = setmetatable({}, { __mode = "k" })

-- Dark letters on a light card turn into blots under a black shadow or outline, so they go without either. Every label
-- remembers which font it uses, and switches between that font and its plain twin as its colour changes.
local fonts, plainFonts, dressed = {}, {}, setmetatable({}, { __mode = "k" })
theme.fonts = fonts

local function Dress(label)
    local how = dressed[label]
    label:SetFontObject((how.dark and plainFonts or fonts)[how.font])
    if how.justify then label:SetJustifyH(how.justify) end
end

-- Any colour, for text that doesn't take one of the theme's.
local function InkNow(label, r, g, b)
    local how, dark = dressed[label], r * 0.3 + g * 0.59 + b * 0.11 < 0.45
    if how and (how.dark or false) ~= dark then
        how.dark = dark
        Dress(label)
    end
    label:SetTextColor(r, g, b)
end
function theme.InkColor(label, r, g, b)
    -- Its theme colour is over, or giving it that one again would look like nothing changed.
    if painted[label] then painted[label].name = nil end
    InkNow(label, r, g, b)
end

local function PaintNow(region, job)
    local color = colors[job.name]
    if not color then return end
    if job.kind == "text" then
        InkNow(region, color[1], color[2], color[3])
    elseif job.kind == "tint" then
        region:SetVertexColor(color[1], color[2], color[3], job.alpha or 1)
    elseif job.kind == "fade" then
        -- Two colours, or one colour fading out. The first is the top (or left) one.
        local second = colors[job.second] or color
        local first = CreateColor(color[1], color[2], color[3], job.alpha or 1)
        local last = CreateColor(second[1], second[2], second[3], job.secondAlpha or 1)
        region:SetColorTexture(1, 1, 1, 1)
        if job.across then region:SetGradient("HORIZONTAL", first, last) else region:SetGradient("VERTICAL", last, first) end
    else
        region:SetColorTexture(color[1], color[2], color[3], job.alpha or color[4] or 1)
    end
end

local function Remember(region, kind, name, alpha)
    local job = painted[region] or {}
    if job.kind == kind and job.name == name and job.alpha == alpha then return region end
    job.kind, job.name, job.alpha, job.second = kind, name, alpha, nil
    painted[region] = job
    PaintNow(region, job)
    return region
end

-- Flat colour, icon tint and text colour, each by colour name.
function theme.Paint(texture, name, alpha) return Remember(texture, "flat", name, alpha) end
function theme.Tint(texture, name, alpha) return Remember(texture, "tint", name, alpha) end
function theme.Ink(label, name) return Remember(label, "text", name) end

-- The same for a box to type in, which has a font and a colour of its own.
function theme.InkBox(box, font, name)
    dressed[box] = { font = font }
    Dress(box)
    return theme.Ink(box, name)
end

function theme.Fade(texture, name, second, alpha, secondAlpha, across)
    local job = painted[texture] or {}
    job.kind, job.name, job.second = "fade", name, second
    job.alpha, job.secondAlpha, job.across = alpha, secondAlpha, across
    painted[texture] = job
    PaintNow(texture, job)
    return texture
end

function theme.ColorCode(name)
    local color = colors[name] or colors.text
    return ("|cff%02x%02x%02x"):format(color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5)
end

-- Your class's colour as the game has it, or for the highlight colour the one of the class picked there ("own" is yours).
function theme.ClassColor(picked)
    local class = picked
    if not picked or picked == "own" then class = select(2, UnitClass("player")) end
    -- Classic Era gives shamans the paladins' pink. Blue, like the class theme, so the two can be told apart.
    if picked and class == "SHAMAN" then return 0.29, 0.58, 0.88 end
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not color then return nil end
    return color.r, color.g, color.b
end

-- Fonts ------------------------------------------------------------------------------------------
-- Three choices: one font for names and headings, one for text and one for numbers. Fonts that other addons share
-- through LibSharedMedia are offered too, if the player has any; Heroique doesn't include that library or need it.
local standardFont = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local SIZES = {
    Name = { 19, "heading" }, Title = { 14, "heading" }, Hero = { 34, "heading" }, HeroSub = { 15, "text" },
    Body = { 12, "text" }, Small = { 11, "text" }, Value = { 17, "number" }, Number = { 12, "number" },
    NumberSmall = { 11, "number" }, Tiny = { 10, "number" },
    TipTitle = { 16, "heading" }, Tip = { 14, "text" }, TipNumber = { 14, "number" },
}
-- The item level on a gear slot keeps one size, so it always fits. Tooltips have a size setting of their own.
local FIXED, TIPS = { Tiny = true }, { TipTitle = true, Tip = true, TipNumber = true }

theme.FONTS = {
    { key = "game", label = ns.L.FONT_GAME },
    -- Expressway can't be included: its license doesn't allow giving the file to others. It's offered if the player has it.
    { key = "expressway", label = "Expressway", own = true },
    { key = "overpass", label = "Overpass", file = MEDIA .. "Fonts\\Overpass-SemiBold.ttf" },
    { key = "barlow", label = "Barlow", file = MEDIA .. "Fonts\\Barlow-SemiBold.ttf", scale = 1.05, latinOnly = true },
    { key = "roboto", label = "Roboto Condensed", file = MEDIA .. "Fonts\\RobotoCondensed-SemiBold.ttf", scale = 1.05 },
    { key = "oswald", label = "Oswald", file = MEDIA .. "Fonts\\Oswald-Medium.ttf" },
    { key = "titillium", label = "Titillium Web", file = MEDIA .. "Fonts\\TitilliumWeb-SemiBold.ttf", scale = 1.05, latinOnly = true },
    { key = "exo", label = "Exo 2", file = MEDIA .. "Fonts\\Exo2-SemiBold.ttf" },
    { key = "marcellus", label = "Marcellus", file = MEDIA .. "Fonts\\Marcellus-Regular.ttf", scale = 1.1, latinOnly = true },
    { key = "philosopher", label = "Philosopher", file = MEDIA .. "Fonts\\Philosopher-Bold.ttf", scale = 1.1 },
    { key = "cinzel", label = "Cinzel", file = MEDIA .. "Fonts\\Cinzel-SemiBold.ttf", latinOnly = true },
    -- No longer offered, but still there for whoever picked them.
    { key = "narrow", label = "Arial Narrow", file = "Fonts\\ARIALN.TTF", scale = 1.05, retired = true },
    { key = "morpheus", label = "Morpheus", file = "Fonts\\MORPHEUS.TTF", scale = 1.1, latinOnly = true, retired = true },
    { key = "skurri", label = "Skurri", file = "Fonts\\SKURRI.TTF", scale = 1.05, latinOnly = true, retired = true },
}
local fontByKey = {}
for _, choice in ipairs(theme.FONTS) do fontByKey[choice.key] = choice end

-- The game's own font files. Shared font lists always have them, most of them for other languages.
local GAME_FILES = {}
for _, name in ipairs({ "frizqt__", "frizqt___cyr", "arialn", "morpheus", "morpheus_cyr", "skurri", "skurri_cyr", "2002", "2002b",
    "arhei", "arkai_t", "arkai_c", "bhei00m", "bhei01b", "bkai00m", "blei00d", "k_damage", "k_pagetext", "nim_____" }) do
    GAME_FILES[name] = true
end

local function SharedMedia()
    return LibStub and LibStub.GetLibrary and LibStub:GetLibrary("LibSharedMedia-3.0", true) or nil
end

-- The names of the fonts other addons share, and the file behind one of them.
local function SharedNames()
    local shared = SharedMedia()
    local ok, names = pcall(function() return shared and shared:List("font") end)
    return ok and type(names) == "table" and names or {}
end
local function SharedFile(name)
    local shared = SharedMedia()
    local ok, file = pcall(function() return shared and shared:Fetch("font", name, true) end)
    return ok and type(file) == "string" and file or nil
end

-- "Express Way" and "expressway" are the same font.
local function Plain(name) return (name:lower():gsub("[%s_%-]", "")) end
local function BaseName(file) return (file:lower():match("([^\\/]+)$") or ""):gsub("%.%a+$", "") end

-- Languages none of the fonts here can write.
local function OwnLettersOnly()
    local locale = GetLocale()
    return locale == "koKR" or locale == "zhCN" or locale == "zhTW"
end

-- Expressway from another addon, or else the player's own copy in the game's Fonts folder.
local OWN_EXPRESSWAY = "Fonts\\Expressway.ttf"
local ownExpressway -- whether that copy is there; looked for once, since the game only sees new files after a restart
local function Expressway()
    for _, name in ipairs(SharedNames()) do
        if Plain(name) == "expressway" then return SharedFile(name) end
    end
    if ownExpressway == nil then
        local probe = CreateFont("HeroiqueFontProbe")
        local ok, loaded = pcall(probe.SetFont, probe, OWN_EXPRESSWAY, 12, "")
        ownExpressway = ok and loaded and true or false
    end
    return ownExpressway and OWN_EXPRESSWAY or nil
end

-- Heroique's fonts that suit this client's language, then the ones other addons share. Whatever the player has picked is
-- always among them, even if it's no longer offered or its addon is off.
function theme.FontChoices()
    local list, seen, labels = {}, {}, {}
    for _, choice in ipairs(theme.FONTS) do
        labels[Plain(choice.label)] = true
        if not choice.retired and theme.FontAvailable(choice.key) then
            list[#list + 1] = choice
            seen[choice.key] = true
        end
    end
    local files = {}
    for _, name in ipairs(SharedNames()) do
        local file = SharedFile(name)
        local known = file and (files[file:lower()] or labels[Plain(name)] or GAME_FILES[BaseName(file)] and not OwnLettersOnly())
        if file and not known then
            files[file:lower()] = true
            list[#list + 1] = { key = "shared:" .. name, label = name, shared = true }
            seen["shared:" .. name] = true
        end
    end
    local place = 2
    for _, key in ipairs({ ns.db.headingFont, ns.db.textFont, ns.db.numberFont }) do
        if not seen[key] then
            local name = type(key) == "string" and key:match("^shared:(.+)$")
            seen[key] = true
            if fontByKey[key] or name then
                table.insert(list, place, fontByKey[key] or { key = key, label = name })
                place = place + 1
            end
        end
    end
    return list
end

function theme.FontChoice(key)
    local choice = fontByKey[key]
    if choice and choice.own then return { key = key, label = choice.label, file = Expressway() } end
    if choice then return choice end
    local name = type(key) == "string" and key:match("^shared:(.+)$")
    local file = name and SharedFile(name)
    if file then return { key = key, label = name, file = file } end
    return fontByKey.game
end

-- Whether a font is there and has the letters this client's language needs.
function theme.FontAvailable(key)
    local choice = fontByKey[key]
    if not choice then return false end
    if choice.key == "game" then return true end
    if OwnLettersOnly() or choice.latinOnly and GetLocale() == "ruRU" then return false end
    return not choice.own or Expressway() ~= nil
end

for name in pairs(SIZES) do
    fonts[name], plainFonts[name] = CreateFont("HeroiqueFont" .. name), CreateFont("HeroiquePlainFont" .. name)
end

local function SetFont(font, choice, height, outline, shadow)
    -- The game's font goes on first, so a file that fails to load still leaves readable text.
    font:SetFont(standardFont, height, outline)
    if choice.file then font:SetFont(choice.file, height, outline) end
    font:SetShadowOffset(shadow and 1 or 0, shadow and -1 or 0)
    font:SetShadowColor(0, 0, 0, shadow and 0.7 or 0)
end

local function ApplyFonts()
    local db = ns.db
    local chosen = { heading = db.headingFont, text = db.textFont, number = db.numberFont }
    for part, key in pairs(chosen) do
        chosen[part] = theme.FontChoice((fontByKey[key] and not theme.FontAvailable(key)) and "game" or key)
    end
    for name, size in pairs(SIZES) do
        local choice = chosen[size[2]]
        local scale = FIXED[name] and 1 or TIPS[name] and db.tipScale or db.textScale
        local height = math.floor(size[1] * scale * (choice.scale or 1) + 0.5)
        local outline = (FIXED[name] or name:find("^Hero") or db.textOutline) and "OUTLINE" or ""
        SetFont(fonts[name], choice, height, outline, db.textShadow)
        SetFont(plainFonts[name], choice, height, "", false)
    end
end

-- A label that shows what a font looks like. It keeps that font for good, so nothing else may use the label.
function theme.Sample(label, file)
    local _, height = fonts.Body:GetFont()
    label:SetFont(standardFont, height, "")
    if file then label:SetFont(file, height, "") end
end

-- How much larger than standard the text is: rows and cards grow by the same amount.
function theme.TextScale() return math.max(1, ns.db.textScale) end

-- The strip at the top of a window: a name with a line under it.
function theme.HeaderHeight() return 50 + math.floor(44 * (theme.TextScale() - 1)) end

-- The width of a label's text at its full size, even while it's drawn smaller. Measured at that size: the game rounds letters
-- to whole pixels, so smaller ones aren't smaller by exactly as much.
function theme.TextWidth(label)
    local scale = label.GetTextScale and label:GetTextScale() or 1
    if scale == 1 then return label:GetUnboundedStringWidth() end
    label:SetTextScale(1)
    local width = label:GetUnboundedStringWidth()
    label:SetTextScale(scale)
    return width
end

-- Changes whenever the size of the text on the cards does, for whoever remembers how wide text is.
function theme.FontStamp()
    local stamp = ""
    for _, name in ipairs({ "Title", "Body", "Number", "Small" }) do
        local file, height, flags = fonts[name]:GetFont()
        stamp = stamp .. tostring(file) .. tostring(height) .. tostring(flags)
    end
    return stamp
end

-- Text a little too long for its place is drawn smaller instead of being cut off. Remembered, so it's fitted again when
-- the player picks another font or size. The same words in the same room are left as they are, so text never changes size
-- just because a list is drawn again.
local fitted = setmetatable({}, { __mode = "k" })
function theme.Shrink(label, room, again)
    if not label.SetTextScale then return end
    local last, text = fitted[label], label:GetText()
    if not last then
        last = {}
        fitted[label] = last
    elseif not again and last.room == room and last.text == text then
        return
    end
    last.room, last.text = room, text
    local width = theme.TextWidth(label)
    label:SetTextScale(room > 0 and width > room and math.max(0.7, math.floor(room / width * 100) / 100) or 1)
end

-- Applies the theme, accent and fonts from the settings, and repaints everything already on screen.
function theme.Apply()
    ns.FillClassPalette()
    local palette = ns.PALETTES[ns.db.theme] or ns.PALETTES.midnight
    for name, value in pairs(palette) do
        if type(value) == "table" or (type(value) == "string" and value:sub(1, 1) == "#") then
            colors[name] = Fill(colors[name] or {}, value)
        end
    end
    theme.lightCards = palette.lightCards
    -- Your own accent goes on the dark parts. Light cards keep their own ink, where pale colours can't be read.
    if ns.db.accent ~= "theme" then
        local r, g, b
        if ns.db.accent == "class" then
            r, g, b = theme.ClassColor(ns.db.accentClass)
        elseif ns.db.accent == "custom" then
            r, g, b = ns.db.customAccent[1], ns.db.customAccent[2], ns.db.customAccent[3]
        end
        if r and colors.accent then
            for _, name in ipairs(theme.lightCards and { "accent", "wordmark" } or { "accent", "wordmark", "cardHeading", "ink" }) do
                colors[name][1], colors[name][2], colors[name][3] = r, g, b
            end
        end
    end
    ApplyFonts()
    for region, job in pairs(painted) do PaintNow(region, job) end
    for label, last in pairs(fitted) do theme.Shrink(label, last.room, true) end
    ns.Fire("ThemeChanged")
end

-- Building blocks --------------------------------------------------------------------------------
function theme.Texture(parent, layer, sublevel)
    return parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
end

function theme.Block(parent, name, layer, sublevel, alpha)
    local texture = theme.Texture(parent, layer, sublevel)
    texture:SetAllPoints()
    return theme.Paint(texture, name, alpha)
end

function theme.Icon(parent, file, size, name, layer)
    local texture = theme.Texture(parent, layer or "ARTWORK")
    texture:SetTexture(MEDIA .. file)
    texture:SetSize(size, size)
    return theme.Tint(texture, name)
end

-- Lines are drawn exactly one screen pixel wide (or two, or three) at any scale. Anything else blurs or vanishes.
local lines = setmetatable({}, { __mode = "k" })
local pixel, unit = 1, 1 -- how thick a line is, and one pixel of the screen

local function Thickness(line, settings)
    -- A hair over: the game rounds both sides of a line to whole pixels, and one that falls right between two would be gone.
    local size = settings.size * pixel * 1.003
    if settings.across then line:SetHeight(size) else line:SetWidth(size) end
end

-- A distance rounded to whole pixels of the screen, so that boxes beside each other get the same lines.
function theme.Snap(distance) return math.floor(distance / unit + 0.5) * unit end
function theme.UpdatePixels(scale)
    local _, height = GetPhysicalScreenSize()
    if not height or height <= 0 or not scale or scale <= 0 then return end
    unit = 768 / height / scale
    pixel = unit
    -- Small windows on large screens: one pixel would be too thin to see.
    pixel = pixel * math.max(1, math.floor(1 / pixel + 0.25))
    for line, settings in pairs(lines) do Thickness(line, settings) end
end

-- One line. across: left to right rather than top to bottom.
function theme.Line(parent, name, across, size, layer, alpha)
    local line = theme.Texture(parent, layer or "BORDER")
    lines[line] = { across = across, size = size or 1 }
    Thickness(line, lines[line])
    return theme.Paint(line, name, alpha)
end

-- A square border made of four lines.
function theme.Border(parent, name, size, layer, alpha)
    local edges = {}
    for index, points in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
        { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = theme.Line(parent, name, index <= 2, size, layer, alpha)
        edge:SetPoint(points[1])
        edge:SetPoint(points[2])
        edges[index] = edge
    end
    function edges:Paint(newName, newAlpha)
        for _, edge in ipairs(self) do theme.Paint(edge, newName, newAlpha) end
    end
    function edges:SetColor(r, g, b)
        for _, edge in ipairs(self) do
            painted[edge] = nil
            edge:SetColorTexture(r, g, b, 1)
        end
    end
    function edges:SetShown(shown)
        for _, edge in ipairs(self) do edge:SetShown(shown) end
    end
    return edges
end

-- Light and shade over a flat colour. from and to: how strong at the top and at the bottom (or left and right, with across).
-- part: "top" or "bottom" covers only that half. inset: how far it stays from the edges.
function theme.Shade(region, name, from, to, layer, sublevel, part, inset, across)
    local parent = region.CreateTexture and region or region:GetParent()
    local shade = theme.Texture(parent, layer, sublevel)
    inset = inset or 0
    shade:SetPoint("TOPLEFT", region, part == "bottom" and "LEFT" or "TOPLEFT", inset, part == "bottom" and 0 or -inset)
    shade:SetPoint("BOTTOMRIGHT", region, part == "top" and "RIGHT" or "BOTTOMRIGHT", -inset, part == "top" and 0 or inset)
    return theme.Fade(shade, name, name, from, to, across)
end

-- A lit line along the top edge and a dark one along the bottom, just inside the border.
function theme.Bevel(parent, light, dark)
    for index, side in ipairs({ "TOP", "BOTTOM" }) do
        local line = theme.Line(parent, index == 1 and "white" or "black", true, 1, "BORDER", index == 1 and light or dark)
        line:SetDrawLayer("BORDER", -1)
        line:SetPoint(side .. "LEFT", 1, index == 1 and -1 or 1)
        line:SetPoint(side .. "RIGHT", -1, index == 1 and -1 or 1)
    end
end

-- Rounds off a bar: a faint light on its upper half and a shade on its lower one. fill: the coloured part, or the whole bar.
function theme.Gloss(fill, layer, sublevel)
    return theme.Shade(fill, "white", 0.12, 0, layer or "ARTWORK", sublevel or 2, "top"),
        theme.Shade(fill, "black", 0.04, 0.42, layer or "ARTWORK", sublevel or 2, "bottom")
end

function theme.Label(parent, font, name, justify)
    local label = parent:CreateFontString(nil, "OVERLAY")
    dressed[label] = { font = font or "Body", justify = justify or "LEFT" }
    Dress(label)
    label:SetWordWrap(false)
    return theme.Ink(label, name or "text")
end

-- Another of the theme's fonts for a label that's already there.
function theme.SetFont(label, font)
    if dressed[label].font == font then return end
    dressed[label].font = font
    if fitted[label] then fitted[label].text = nil end -- fitted again at the next chance
    Dress(label)
    if painted[label] then PaintNow(label, painted[label]) end
end
