local _, ns = ...

-- The Settings page. Every change shows at once, on the window itself.
--
-- A sheet is a list of controls laid out from a table, so the setup guide can use the very same ones.
local theme, ui, L, stats, api = ns.theme, ns.ui, ns.L, ns.stats, ns.api

local settings = {}
ns.settings = settings

-- Reading and writing "showcase.afk" in the saved settings
local function Get(key)
    local value = ns.db
    for part in key:gmatch("[^.]+") do value = value[part] end
    return value
end

local function Set(key, value)
    local holder, last = ns.db, key
    local parent, child = key:match("^(.-)%.([^.]+)$")
    if parent then holder, last = Get(parent), child end
    holder[last] = value
    ns.Fire("SettingsChanged")
end

-- Controls ---------------------------------------------------------------------------------------
local makers = {}

local function Explain(frame, key)
    local words = L.OPTIONS[key]
    if words and words[2] then ui.Explain(frame, words[1], words[2], "above") end
end

local function Caption(sheet, row, key, color)
    row.caption = theme.Label(row, "Body", color or "text")
    row.caption:SetPoint("LEFT")
    row.caption:SetText(L.OPTIONS[key][1])
    row.hit = CreateFrame("Frame", nil, row)
    row.hit:SetPoint("TOPLEFT")
    row.hit:SetPoint("BOTTOM")
    row.hit:SetWidth(sheet.width * 0.42)
    Explain(row.hit, key)
end

function makers.head(sheet, item)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetHeight(34)
    row.label = theme.Label(row, "Title", "accent")
    row.label:SetPoint("BOTTOMLEFT", 0, 7)
    row.label:SetText(item.text)
    row.rule = theme.Line(row, "panelRule", true)
    row.rule:SetPoint("BOTTOMLEFT", 0, 2)
    row.rule:SetPoint("BOTTOMRIGHT", 0, 2)
    return row
end

function makers.text(sheet, item)
    local row = CreateFrame("Frame", nil, sheet)
    row.label = theme.Label(row, item.font or "Body", item.color or "muted")
    row.label:SetPoint("TOPLEFT", 0, -3)
    row.label:SetWidth(sheet.width)
    row.label:SetWordWrap(true)
    row.label:SetSpacing(2)
    function row:Refresh()
        self.label:SetText(type(item.text) == "function" and item.text() or item.text)
        self:SetHeight(math.ceil(self.label:GetStringHeight()) + 9)
    end
    return row
end

function makers.check(sheet, item)
    -- Some boxes have nothing to do for now. usable says so, and the box and its tooltip then say why.
    local names = L.OPTIONS[item.key]
    local function Idle() return item.usable ~= nil and not item.usable() end
    local check = ui.Check(sheet, function() return Idle() and names.idle or names[1] end, item.get or function() return Get(item.key) end,
        item.set or function(on) Set(item.key, on) end, item.usable)
    if names[2] then
        ui.Explain(check, names[1], function() return names[2] .. (Idle() and "\n\n" .. names.idleTip or "") end, "above")
    end
    check.small = true
    check.room = sheet.width / 2 - 34 -- two to a row, so long words in a large font get a little smaller
    return check
end

function makers.number(sheet, item)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetHeight(30)
    Caption(sheet, row, item.key)
    local get = item.get or function() return Get(item.key) * (item.times or 1) end
    local set = item.set or function(value) Set(item.key, value / (item.times or 1)) end
    row.field = ui.Number(row, get, set, item)
    row.field:SetPoint("LEFT", sheet.width * 0.44, 0)
    function row:Refresh() self.field:Refresh() end
    return row
end

function makers.choice(sheet, item)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetHeight(32)
    Caption(sheet, row, item.key)
    local function Choices() return item.choices() end
    row.box = ui.Dropdown(row, sheet.width * 0.56, function()
        for _, choice in ipairs(Choices()) do if choice[1] == Get(item.key) then return choice[2] end end
        return item.missing and item.missing() or ""
    end, function()
        local items = {}
        for index, choice in ipairs(Choices()) do
            items[index] = choice.header and { text = choice.header, header = true } or { text = choice[2], sample = item.preview,
                font = choice[3], selected = choice[1] == Get(item.key), run = function() Set(item.key, choice[1]) end }
        end
        return items
    end)
    row.box:SetPoint("LEFT", sheet.width * 0.44, 0)
    function row:Refresh()
        self.box:Refresh()
        if item.preview then
            theme.Sample(self.box.label, theme.FontChoice(Get(item.key)).file)
        end
    end
    return row
end

function makers.button(sheet, item)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetHeight(34)
    row.button = ui.Button(row, item.text, 120, item.run, not item.loud)
    row.button:FitText(120)
    row.button:SetPoint("LEFT")
    row.note = theme.Label(row, "Small", "muted")
    row.note:SetPoint("LEFT", row.button, "RIGHT", 10, 0)
    row.note:SetPoint("RIGHT")
    row.note:SetText(item.note or "")
    return row
end

-- The accent: the theme's, your class's or your own.
function makers.accent(sheet)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetHeight(32)
    Caption(sheet, row, "accent")
    row.buttons = {}
    for index, key in ipairs({ "theme", "class", "custom" }) do
        local button = ui.Button(row, L.ACCENTS[key], 60, function()
            if key == "custom" then settings.PickColor() else Set("accent", key) end
        end, true)
        -- Side by side, so they stay apart when larger text makes them wider.
        if index > 1 then button:SetPoint("LEFT", row.buttons[index - 1], "RIGHT", 5, 0) end
        row.buttons[index] = button
        button.key = key
    end
    row.swatch = theme.Texture(row, "ARTWORK")
    row.swatch:SetSize(20, 20)
    row.swatch:SetPoint("LEFT", row.buttons[3], "RIGHT", 7, 0)
    function row:Refresh()
        local wide = 10 + 27 -- the gaps, and the swatch at the end
        for _, button in ipairs(self.buttons) do
            button:SetActive(ns.db.accent == button.key)
            wide = wide + button:FitText(50)
        end
        -- In line with the other controls if there's room, else against the right edge, else on a line of their own.
        local x, room = sheet.width * 0.44, sheet.width - wide
        local below = theme.TextWidth(self.caption) + 12 > room
        self.caption:ClearAllPoints()
        self.buttons[1]:ClearAllPoints()
        if below then
            self.caption:SetPoint("TOPLEFT", 0, -8)
            self.buttons[1]:SetPoint("BOTTOMLEFT", 0, 3)
        else
            self.caption:SetPoint("LEFT")
            self.buttons[1]:SetPoint("LEFT", math.min(x, room), 0)
        end
        self:SetHeight(below and 34 + math.ceil(self.caption:GetStringHeight()) + 8 or 32)
        local color = theme.colors.accent
        self.swatch:SetColorTexture(color[1], color[2], color[3], 1)
    end
    return row
end

function settings.PickColor()
    local before, kind = { unpack(ns.db.customAccent) }, ns.db.accent
    local function Apply(r, g, b)
        ns.db.customAccent = { r, g, b }
        ns.Soon("accent", 0.05, function() Set("accent", "custom") end)
    end
    if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return Set("accent", "custom") end
    ColorPickerFrame:SetupColorPickerAndShow({ r = before[1], g = before[2], b = before[3], hasOpacity = false,
        swatchFunc = function() Apply(ColorPickerFrame:GetColorRGB()) end,
        cancelFunc = function()
            ns.db.customAccent = before
            ns.Soon("accent", 0.05, function() Set("accent", kind) end)
        end })
    Set("accent", "custom")
end

-- What's under your name, side by side in your order. Each one follows the mouse and the others make room.
function makers.order(sheet, item)
    local row = CreateFrame("Frame", nil, sheet)
    local chips, held, grabbed = {}, nil, 0
    row.chips = chips
    row.label = theme.Label(row, "Small", "muted")
    row.label:SetPoint("TOPLEFT", 0, -6)
    row.label:SetText(L.OPTIONS[item.key][1])

    -- The ones that show, in order.
    local function Shown()
        local list = {}
        for _, id in ipairs(ns.HeaderOrder()) do if ns.db.header[id] then list[#list + 1] = id end end
        return list
    end

    local function Place(now)
        local x = 0
        for _, id in ipairs(Shown()) do
            local chip = chips[id]
            local from, to = chip.x or x, x
            chip.home = to
            if chip ~= held then
                ui.Animate(chip, (now or from == to) and 0 or 0.15, function(part)
                    chip.x = from + (to - from) * part
                    chip:SetPoint("BOTTOMLEFT", chip.x, 5)
                end)
            end
            x = x + chip:GetWidth() + 6
        end
        return x - 6
    end

    -- Swaps the held one with its neighbor once it's more than halfway over it.
    local function Follow(chip)
        local x = GetCursorPosition() / row:GetEffectiveScale() - (row:GetLeft() or 0) - grabbed
        chip.x = ns.formulas.Clamp(x, 0, math.max(0, sheet.width - chip:GetWidth()))
        chip:SetPoint("BOTTOMLEFT", chip.x, 5)
        local list, order = Shown(), ns.HeaderOrder()
        for index, id in ipairs(list) do
            local other = chips[id]
            local middle = other.home + other:GetWidth() / 2
            local left = other.home < chip.home and chip.x < middle
            local right = other.home > chip.home and chip.x + chip:GetWidth() > middle
            if other ~= chip and (left or right) then
                -- To this place among the ones that show. What doesn't show stays where it was.
                for place, mine in ipairs(list) do if mine == chip.id then table.remove(list, place) break end end
                table.insert(list, index, chip.id)
                local take = 0
                for place, any in ipairs(order) do
                    if ns.db.header[any] then
                        take = take + 1
                        order[place] = list[take]
                    end
                end
                Place()
                return ns.window:UpdateHeader()
            end
        end
    end

    local function Drop(chip)
        if held ~= chip then return end
        held = nil
        chip:SetScript("OnUpdate", nil)
        chip:SetFrameLevel(row:GetFrameLevel() + 1)
        chip.edge:Paint("border")
        Place()
        ns.Fire("SettingsChanged")
    end

    for _, id in ipairs(ns.HeaderOrder()) do
        local chip = CreateFrame("Frame", nil, row)
        chips[id], chip.id = chip, id
        theme.Block(chip, "field")
        chip.edge = theme.Border(chip, "border")
        chip.label = theme.Label(chip, "Body", "text", "CENTER")
        chip.label:SetPoint("CENTER")
        chip:EnableMouse(true)
        chip:RegisterForDrag("LeftButton")
        chip:SetScript("OnEnter", function(self) self.edge:Paint("accent") end)
        chip:SetScript("OnLeave", function(self) if held ~= self then self.edge:Paint("border") end end)
        chip:SetScript("OnDragStart", function(self)
            ui.StopAnimation(self)
            held, grabbed = self, GetCursorPosition() / row:GetEffectiveScale() - (self:GetLeft() or 0)
            self:SetFrameLevel(row:GetFrameLevel() + 5)
            self:SetScript("OnUpdate", Follow)
        end)
        chip:SetScript("OnDragStop", Drop)
        chip:SetScript("OnHide", Drop)
    end

    function row:Refresh()
        if held then return end
        local list = Shown()
        -- With one thing there, or none, there's nothing to put in order.
        self:SetShown(#list > 1)
        for id, chip in pairs(chips) do chip:SetShown(ns.db.header[id]) end
        if #list < 2 then return self:SetHeight(1) end
        local height = math.floor(22 * math.max(1, theme.TextScale()))
        for _, id in ipairs(list) do
            local chip = chips[id]
            chip.label:SetText(L.OPTIONS["header." .. id][1])
            theme.Shrink(chip.label, (sheet.width + 6) / #list - 26)
            chip:SetSize(math.ceil(chip.label:GetStringWidth()) + 20, height)
        end
        Place(true)
        self:SetHeight(height + math.ceil(self.label:GetStringHeight()) + 17)
    end
    return row
end

-- A small window in each theme's colours
function makers.themes(sheet, item)
    local grid = CreateFrame("Frame", nil, sheet)
    local columns = item.columns or 5
    local gap = 8
    local width = (sheet.width - (columns - 1) * gap) / columns
    local height = math.floor(math.min(74, width * 0.62))
    grid.tiles = {}
    for index, data in ipairs(ns.THEMES) do
        local tile = CreateFrame("Button", nil, grid)
        tile:SetSize(width, height + 18)
        tile.pieces = {}
        tile:SetPoint("TOPLEFT", ((index - 1) % columns) * (width + gap), -math.floor((index - 1) / columns) * (height + 26) - 4)
        local function Piece(color, x, y, w, h, layer)
            local texture = theme.Texture(tile, "ARTWORK", layer or 0)
            local c = theme.PaletteColor(data.key, color)
            texture:SetColorTexture(c[1], c[2], c[3], 1)
            texture:SetPoint("TOPLEFT", x * width, -y * height)
            texture:SetSize(w * width, h * height)
            tile.pieces[#tile.pieces + 1] = { texture, color }
            return texture
        end
        Piece("window", 0, 0, 1, 1)
        Piece("headerTop", 0, 0, 1, 0.2, 1)
        Piece("headerRule", 0, 0.2, 1, 0.02, 2)
        Piece("panelTop", 0, 0.22, 0.42, 0.78, 1)
        Piece("wordmark", 0.05, 0.075, 0.3, 0.055, 2)
        Piece("accent", 0.17, 0.42, 0.08, 0.34, 2)
        for line = 0, 1 do
            Piece("card", 0.47, 0.3 + line * 0.34, 0.48, 0.28, 1)
            Piece("cardHeading", 0.51, 0.35 + line * 0.34, 0.2, 0.05, 2)
            Piece("cardText", 0.51, 0.45 + line * 0.34, 0.38, 0.03, 2)
            Piece("ink", 0.51, 0.51 + line * 0.34, 0.26, 0.035, 2)
        end
        local box = CreateFrame("Frame", nil, tile)
        box:SetPoint("TOPLEFT")
        box:SetSize(width, height)
        tile.edge = theme.Border(box, "border", 1, "OVERLAY")
        tile.mark = theme.Border(box, "accent", 2, "OVERLAY")
        tile.label = theme.Label(tile, "Small", "muted", "CENTER")
        tile.label:SetPoint("BOTTOMLEFT")
        tile.label:SetPoint("BOTTOMRIGHT")
        tile.label:SetText(data.label)
        tile:SetScript("OnEnter", function(self) if ns.db.theme ~= data.key then self.edge:Paint("accent") end end)
        tile:SetScript("OnLeave", function(self) self.edge:Paint("border") end)
        tile:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            Set("theme", data.key)
        end)
        tile.key = data.key
        grid.tiles[index] = tile
    end
    grid:SetHeight(math.ceil(#ns.THEMES / columns) * (height + 26) + 2)
    function grid:Refresh()
        -- The names are all one size: as large as the longest one allows.
        local widest = 1
        for _, tile in ipairs(self.tiles) do widest = math.max(widest, theme.TextWidth(tile.label)) end
        for _, tile in ipairs(self.tiles) do
            if tile.label.SetTextScale then tile.label:SetTextScale(math.min(1, math.floor(width / widest * 100) / 100)) end
            if tile.key == "yourclass" then
                for _, piece in ipairs(tile.pieces) do
                    local c = theme.PaletteColor(tile.key, piece[2])
                    piece[1]:SetColorTexture(c[1], c[2], c[3], 1)
                end
            end
            local chosen = ns.db.theme == tile.key
            tile.mark:SetShown(chosen)
            theme.Ink(tile.label, chosen and "accent" or "muted")
        end
    end
    return grid
end

-- What the fonts look like together
function makers.sample(sheet)
    local box = CreateFrame("Frame", nil, sheet)
    box:SetHeight(74)
    theme.Block(box, "card")
    theme.Border(box, "cardLine")
    ui.Raise(box)
    box.heading = theme.Label(box, "Name", "cardHeading")
    box.heading:SetPoint("TOPLEFT", 12, -8)
    box.words = theme.Label(box, "Body", "cardMuted")
    box.words:SetPoint("TOPLEFT", 12, -36)
    box.words:SetText(L.SAMPLE_TEXT)
    box.level = theme.Label(box, "Small", "cardMuted")
    box.level:SetPoint("TOPLEFT", 12, -53)
    box.level:SetText(L.SAMPLE_SMALL)
    box.value = theme.Label(box, "Value", "cardText", "RIGHT")
    box.value:SetPoint("TOPRIGHT", -12, -12)
    box.number = theme.Label(box, "Number", "good", "RIGHT")
    box.number:SetPoint("TOPRIGHT", -12, -38)
    function box:Refresh()
        local scale = theme.TextScale()
        self.words:SetPoint("TOPLEFT", 12, -36 * scale)
        self.level:SetPoint("TOPLEFT", 12, -53 * scale)
        self.number:SetPoint("TOPRIGHT", -12, -53 * scale)
        theme.Shrink(self.words, sheet.width - 24)
        theme.Shrink(self.level, sheet.width - 80)
        self.heading:SetText(UnitName("player") or "")
        self.value:SetText(stats.Comma(1482))
        self.number:SetText("+50")
        self:SetHeight(math.floor(74 * theme.TextScale()))
    end
    return box
end

-- A sheet of controls ----------------------------------------------------------------------------
function settings.Sheet(parent, width, items)
    local sheet = CreateFrame("Frame", nil, parent)
    sheet.width = width
    sheet:SetWidth(width)
    sheet.controls = {}
    for _, item in ipairs(items) do
        if not item.when or item.when() then
            local control = makers[item[1]](sheet, item)
            sheet.controls[#sheet.controls + 1] = control
            control.item = item
        end
    end
    function sheet:Refresh()
        local y, column = 0, 0
        for _, control in ipairs(self.controls) do
            -- Some only show while another setting asks for them.
            local shown = not control.item.shown or control.item.shown()
            control:SetShown(shown)
            if shown and control.Refresh then control:Refresh() end
            control:ClearAllPoints()
            if not shown then -- takes no room
            elseif control.small then
                -- Check boxes sit two to a row.
                control:SetPoint("TOPLEFT", column * width / 2, -y)
                if column == 1 then y = y + 25 end
                column = 1 - column
            else
                if column == 1 then y, column = y + 25, 0 end
                control:SetPoint("TOPLEFT", 0, -y)
                control:SetWidth(width)
                y = y + control:GetHeight()
            end
        end
        if column == 1 then y = y + 25 end
        self:SetHeight(math.max(1, y))
        return y
    end
    return sheet
end

-- What's on each sheet ---------------------------------------------------------------------------
local function FontChoices()
    local list, headed = {}, false
    for _, choice in ipairs(theme.FontChoices()) do
        if choice.shared and not headed then
            list[#list + 1], headed = { header = L.FONT_SHARED }, true
        end
        list[#list + 1] = { choice.key, choice.label, theme.FontChoice(choice.key).file }
    end
    return list
end

local function Named(names, keys)
    return function()
        local list = {}
        for index, key in ipairs(keys) do list[index] = { key, names[key] } end
        return list
    end
end

local function OpenPanelFirst(run)
    return function()
        ns.window:ShowPage("character")
        run()
    end
end

-- Whose colours the class theme shows, and whose the highlight colour is. Each only shows while it does something.
function settings.ThemeClass()
    return { "choice", key = "themeClass", choices = ns.ClassChoices, shown = function() return ns.db.theme == "yourclass" end }
end

function settings.AccentClass()
    return { "choice", key = "accentClass", choices = ns.ClassChoices, shown = function() return ns.db.accent == "class" end }
end

function settings.Fonts()
    return { { "choice", key = "headingFont", choices = FontChoices, preview = true }, { "choice", key = "textFont", choices = FontChoices, preview = true },
        { "choice", key = "numberFont", choices = FontChoices, preview = true },
        { "number", key = "textScale", times = 100, low = 80, high = 140, step = 5, suffix = "%" },
        { "number", key = "tipScale", times = 100, low = 80, high = 160, step = 5, suffix = "%" }, { "check", key = "textShadow" },
        { "check", key = "textOutline" }, { "text", text = " ", font = "Tiny" }, { "sample" } }
end

-- Without a PvP rank the game has no title to put in front of your name.
local function HasTitle()
    return UnitPVPName ~= nil and (UnitPVPName("player") or UnitName("player")) ~= UnitName("player")
end

function settings.Header()
    return { { "check", key = "header.guild" }, { "check", key = "header.guildRank" }, { "check", key = "header.level" },
        { "check", key = "header.race" }, { "check", key = "header.class" }, { "check", key = "header.title", usable = HasTitle }, { "check", key = "header.realm" },
        { "order", key = "headerOrder" } }
end

function settings.Size()
    return { { "number", key = "scale", times = 100, low = 60, high = 150, step = 5, suffix = "%" },
        { "number", key = "stageWidth", low = ns.LIMITS.stage[1], high = ns.LIMITS.stage[2], step = 10 }, { "check", key = "locked" },
        { "check", key = "animate" } }
end

local function Join(...)
    local all = {}
    for _, list in ipairs({ ... }) do for _, item in ipairs(list) do all[#all + 1] = item end end
    return all
end

local SECTIONS = {
    { "looks", function()
        return { { "head", text = L.HEADS.theme }, { "themes" }, settings.ThemeClass(), { "head", text = L.HEADS.colors }, { "accent" }, settings.AccentClass(),
            { "choice", key = "nameColor", choices = Named(L.NAME_COLORS, { "theme", "class" }) },
            { "head", text = L.HEADS.behind }, { "text", text = L.BEHIND_TEXT }, { "choice", key = "backdrop", choices = Named(L.BACKDROPS, { "glow", "class", "plain" }) },
            { "number", key = "opacity", times = 100, low = 30, high = 100, step = 5, suffix = "%" } }
    end },
    { "text", function() return Join({ { "head", text = L.HEADS.fonts } }, settings.Fonts(),
        not theme.FontAvailable("expressway") and theme.FontAvailable("overpass") and { { "text", text = " ", font = "Tiny" }, { "text", text = L.EXPRESSWAY_HELP } } or {}) end },
    { "window", function()
        return Join({ { "head", text = L.HEADS.size } }, settings.Size(), { { "text", text = L.SIZE_HINT },
            { "button", text = L.POSITION_RESET, note = L.POSITION_RESET_NOTE, run = ns.ResetPlaces },
            { "button", text = L.SIZE_RESET, note = L.SIZE_RESET_NOTE, run = ns.ResetSizes },
            { "head", text = L.HEADS.windows }, { "check", key = "bar" }, { "check", key = "hints" }, { "check", key = "separate", get = function() return ns.deck.IsSeparate() end,
                set = function(on) ns.deck.Separate(on) end }, { "text", text = L.BAR.SETTINGS } })
    end },
    { "character", function()
        return Join({ { "head", text = L.HEADS.name } }, settings.Header(), { { "head", text = L.HEADS.slots }, { "check", key = "itemLevels" },
            { "check", key = "qualityBorders" }, { "check", key = "durability" }, { "check", key = "swap" },
            { "text", text = function() return ns.swap.ItemRackOn() and L.ITEMRACK_ON or L.ITEMRACK_OFF end },
            { "head", text = L.HEADS.below }, { "check", key = "resistances" }, { "check", key = "tools" } })
    end },
    { "panels", function()
        return { { "head", text = L.HEADS.panels }, { "text", text = L.PANELS.CHOOSE },
            { "check", key = "standard.social" }, { "check", key = "standard.talents" }, { "check", key = "standard.quests" },
            { "check", key = "standard.professions" }, { "check", key = "standard.inspect" }, { "text", text = L.PANELS.CHOOSE_NOTE },
            { "head", text = L.HEADS.guildKey }, { "check", key = "guildKey", get = function() return ns.panels.GuildKey() end,
                set = function(on) ns.panels.GuildKey(on) end }, { "text", text = L.PANELS.GUILD_KEY } }
    end },
    { "stats", function()
        return { { "head", text = L.HEADS.stats }, { "check", key = "buffChanges" }, { "check", key = "followGear" },
            { "button", text = L.EDIT, note = L.EDIT_NOTE, run = OpenPanelFirst(function()
                ns.window:SetView("detailed")
                ns.details.SetEditing(true)
            end) },
            { "head", text = L.HEADS.buffs }, { "text", text = L.BUFFS_TEXT },
            { "button", text = L.FORGET_BUFFS, note = L.FORGET_BUFFS_NOTE, run = function()
                ns.buffs.Clear()
                ns.Print(L.BUFFS_FORGOTTEN)
            end } }
    end },
    { "showcase", function()
        return { { "head", text = L.HEADS.showcase }, { "text", text = L.SHOWCASE_TEXT },
            { "button", text = L.SHOWCASE_OPEN, loud = true, run = function() ns.showcase.Open() end },
            { "check", key = "showcase.afk" }, { "check", key = "showcase.guild" },
            { "number", key = "showcase.speed", times = 100, low = 25, high = 300, step = 25, suffix = "%" },
            { "text", text = L.SHOWCASE_REST }, { "text", text = L.SHOWCASE_KEY_HINT } }
    end },
    { "more", function()
        return { { "head", text = L.HEADS.guide }, { "button", text = L.GUIDE_AGAIN, note = L.GUIDE_NOTE, run = function() ns.setup.Open() end },
            { "head", text = L.HEADS.reset }, { "button", text = L.RESET_ALL, note = L.RESET_ALL_NOTE, run = function()
                StaticPopup_Show("HEROIQUE_RESET_ALL")
            end },
            { "button", text = L.STANDARD_PANEL, note = L.STANDARD_PANEL_NOTE, run = function() StaticPopup_Show("HEROIQUE_TURN_OFF") end },
            { "head", text = L.HEADS.commands }, { "text", text = table.concat(L.HELP_LINES, "\n") },
            { "head", text = L.HEADS.about }, { "text", text = function()
                return L.ABOUT:format(api.GetAddOnMetadata("Heroique", "Version") or "")
            end } }
    end },
}

StaticPopupDialogs.HEROIQUE_RESET_ALL = {
    text = L.RESET_ALL_ASK, button1 = YES, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function() ns.ResetSettings() end,
}
StaticPopupDialogs.HEROIQUE_TURN_OFF = {
    text = L.TURN_OFF_ASK, button1 = YES, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function() ns.commands.off() end,
}

-- The page ---------------------------------------------------------------------------------------
local NAV, PAD = 150, 20
local page = { id = "settings", wide = true }
local nav, scroll, chosen
local sheets = {}

function page.Build(parent)
    nav = CreateFrame("Frame", nil, parent)
    nav:SetPoint("TOPLEFT")
    nav:SetPoint("BOTTOMLEFT")
    nav:SetWidth(NAV)
    theme.Fade(theme.Block(nav, "panelTop"), "panelTop", "panelBottom")
    local line = theme.Line(nav, "divider", false)
    line:SetPoint("TOPRIGHT")
    line:SetPoint("BOTTOMRIGHT")
    nav.mark = theme.Line(nav, "accent", false, 2, "OVERLAY")
    nav.mark:SetHeight(32)
    nav.buttons = {}
    for index, section in ipairs(SECTIONS) do
        local button = CreateFrame("Button", nil, nav)
        button:SetSize(NAV, 32)
        button:SetPoint("TOPLEFT", 0, -10 - (index - 1) * 32)
        button.label = theme.Label(button, "Body", "muted")
        button.label:SetPoint("LEFT", 16, 0)
        button.label:SetText(L.SECTIONS[section[1]])
        ui.Glow(button, "accent", 0.1)
        button:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            settings.Show(section[1])
        end)
        nav.buttons[section[1]] = button
        button.index = index
    end
    scroll = ui.Scroll(parent)
    scroll:SetPoint("TOPLEFT", nav, "TOPRIGHT", PAD, -8)
    scroll:SetPoint("BOTTOMRIGHT", -6, 12)
end

function settings.Show(id)
    local before = chosen
    chosen = id
    local width = math.min(560, page.width - NAV - PAD * 2)
    for _, section in ipairs(SECTIONS) do
        if section[1] == id and not (sheets[id] and sheets[id].width == width) then
            -- Built when first opened, and again only if the window got wider or narrower.
            if sheets[id] then sheets[id]:Hide() end
            sheets[id] = settings.Sheet(scroll.content, width, section[2]())
            sheets[id]:SetPoint("TOPLEFT")
        end
    end
    for name, button in pairs(nav.buttons) do theme.Ink(button.label, name == id and "accent" or "muted") end
    for name, sheet in pairs(sheets) do if name ~= id then sheet:Hide() end end
    local target = -10 - (nav.buttons[id].index - 1) * 32
    local from = nav.mark.y or target
    ui.Animate("settingsMark", 0.2, function(part)
        nav.mark.y = from + (target - from) * part
        nav.mark:SetPoint("TOPLEFT", 0, nav.mark.y)
    end)
    local sheet = sheets[id]
    sheet:Show()
    scroll.content:SetWidth(width)
    scroll:SetContentHeight(sheet:Refresh())
    if before ~= id then
        scroll:ScrollTo(0, true)
        ui.StopAnimation(sheet)
        sheet:SetAlpha(0)
        ui.Fade(sheet, true, 0.18)
    end
end

function page.Resize(width)
    page.width = width
    if chosen and page.frame and page.frame:IsVisible() then settings.Show(chosen) end
end

function page.Update() if page.width then settings.Show(chosen or "looks") end end

ns.AddPage(page)
ns.On("WindowResized", function()
    if page.frame and page.frame:IsVisible() and chosen and sheets[chosen] then sheets[chosen]:Refresh() end
end)

function ns.commands.settings()
    ns.deck.Go("character", "settings")
end

-- An entry in the game's own Options > AddOns that leads here
ns.On("Login", function()
    if not Settings or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then return end
    local panel = CreateFrame("Frame")
    panel:Hide()
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L.TITLE)
    local words = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    words:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    words:SetWidth(540)
    words:SetJustifyH("LEFT")
    words:SetText(ns.db.replace and L.GAME_OPTIONS or L.MSG_TURNED_OFF)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(200, 24)
    button:SetPoint("TOPLEFT", words, "BOTTOMLEFT", 0, -14)
    button:SetText(ns.db.replace and L.OPEN_SETTINGS or L.TURN_ON)
    button:SetScript("OnClick", function()
        if ns.db.replace then ns.commands.settings() else ns.commands.on() end
    end)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, L.TITLE))
end)
