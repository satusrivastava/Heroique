local addonName, ns = ...

local L = ns.L

-- Events -----------------------------------------------------------------------------------------
-- ns.On runs a handler for a game event, or for one of Heroique's own messages (sent with ns.Fire).
local handlers = {}
local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, event, ...) ns.Fire(event, ...) end)

function ns.On(event, handler)
    if not handlers[event] then
        handlers[event] = {}
        -- Names in capitals are the game's. An event this client doesn't have is skipped instead of raising an error.
        if event == event:upper() then pcall(eventFrame.RegisterEvent, eventFrame, event) end
    end
    table.insert(handlers[event], handler)
end

function ns.Fire(event, ...)
    local list = handlers[event]
    if not list then return end
    for index = 1, #list do list[index](...) end
end

-- Runs work once, a moment after the last time it was asked for, however many events ask.
local waiting = {}
function ns.Soon(key, delay, work)
    if waiting[key] then return end
    waiting[key] = true
    C_Timer.After(delay, function()
        waiting[key] = nil
        work()
    end)
end

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe9c46a" .. L.TITLE .. "|r  " .. text)
end

-- Saved settings ---------------------------------------------------------------------------------
-- Looks and options are shared by all your characters (HeroiqueDB). Stat lists and honor goals belong to the character
-- (HeroiqueCharDB). schema goes up when the shape of either changes; Upgrade then moves old data across.
local SCHEMA = 9

local DEFAULTS = {
    -- Looks
    theme = "midnight", themeClass = "own", accent = "theme", accentClass = "own", customAccent = { 0.91, 0.77, 0.42 },
    headingFont = "game", textFont = "game", numberFont = "game",
    textScale = 1, tipScale = 1, textOutline = true, textShadow = true,
    backdrop = "glow", opacity = 1, nameColor = "theme",
    -- Window
    view = "detailed", scale = 1, stageWidth = 360, detailWidth = 560, height = 610, locked = false, animate = true,
    replace = true,
    -- What's shown
    header = { title = false, level = true, race = true, class = true, guild = true, guildRank = false, realm = false },
    headerOrder = { "level", "race", "class", "guild", "realm" }, -- the order of the line under your name
    swap = true, tools = true, resistances = true, goals = true, versus = "boss", versusLeveling = "same", buffChanges = true,
    folded = {}, tilesFolded = false,
    itemLevels = true, qualityBorders = true, durability = true,
    followGear = true,
    -- The other panels (Panels\Shell.lua): which ones to leave to the game's own window, and where each of yours is.
    -- inspect is the window for looking at other players (UI\Inspect.lua).
    standard = { social = false, talents = false, quests = false, professions = false, inspect = false }, places = {},
    -- Which panels have a window of their own (UI\Deck.lua), and whether the bar to switch between them shows
    ownWindows = { character = false, talents = false, quests = false, professions = false, social = false }, bar = true, hints = true,
    -- Which of them have their right side folded away, and the raid page's "Not here" box
    foldedWindows = { social = false, quests = false, professions = false }, notHere = true,
    boxes = {}, -- for each page with boxes that fold and move (UI\Boxes.lua): which are folded, and your order
    showcase = { afk = false, turn = true, speed = 1, bars = true, text = "all", guild = true, drawn = true, toolbar = true,
        scene = "world", light = "day", filter = "none", border = "none",
        lists = "apart" }, -- where your gear stands: on both sides of you ("apart") or in one place ("together")
}
ns.STANDARD_HEIGHT = DEFAULTS.height
local CHAR_DEFAULTS = {
    layouts = {}, -- your own stat lists, one for each talent tree
    goals = {}, -- your own goals, one list for each talent tree (Data\Presets.lua)
    honor = { goal = 14, limit = 500000 },
    sets = {}, -- gear sets
    effects = {}, effectGroups = {}, -- what each buff has been measured to give (Data\Buffs.lua)
    favorites = {}, -- recipes with a star
    profession = 0, -- the one you had open last, by the spell that opens it
}

-- Fills in whatever is missing or of the wrong type and leaves everything else alone.
local function FillIn(saved, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(saved[key]) ~= "table" then saved[key] = {} end
            FillIn(saved[key], value)
        elseif type(saved[key]) ~= type(value) then
            saved[key] = value
        end
    end
    return saved
end

-- Changing one of the six numbers saves the whole list for that tree, so a saved list can hold cards nobody has touched. Those
-- follow Heroique's own when it improves. Anything the player has changed stays exactly as it is.
local OLD_ORDERS = {
    ["swings base melee defense"] = "base melee defense swings",
    ["incoming defense base melee"] = "defense base melee incoming",
    ["swings base melee mana5"] = "base melee defense mana5 swings",
    ["ranged base melee mana5 defense"] = "base ranged melee defense mana5",
    ["spell base schoolPower mana5 schoolCrit defense"] = "base spell schoolPower schoolCrit defense mana5",
    ["spell base mana5 defense"] = "base spell mana5 defense",
    ["swings base melee spell mana5"] = "base melee defense spell mana5 swings",
    ["base melee spell mana5 swings"] = "base melee defense spell mana5 swings",
}
local DEFENSE = "reduction defense dodge parry block blockValue critReduced missedYou"
local OLD_DEFENSE = {
    ["reduction dodge parry"] = DEFENSE, ["reduction dodge"] = DEFENSE,
    ["armor2 reduction defense dodge parry block blockValue effective"] =
        "armor2 reduction defense dodge parry block blockValue critReduced effective",
}

local function Words(text)
    local list = {}
    for word in text:gmatch("%S+") do list[#list + 1] = word end
    return list
end

local function UpgradeLayouts(layouts)
    if type(layouts) ~= "table" then return end
    for _, layout in pairs(layouts) do
        if type(layout) == "table" and type(layout.order) == "table" and type(layout.cats) == "table" then
            local order = OLD_ORDERS[table.concat(layout.order, " ")]
            local defense = layout.cats.defense
            if order then layout.order = Words(order) end
            defense = type(defense) == "table" and OLD_DEFENSE[table.concat(defense, " ")] or order and defense == nil and DEFENSE
            if defense then layout.cats.defense = Words(defense) end
        end
    end
end

-- 0.3.7: cards still exactly as they used to start out get what's new on them.
local GROWN = {
    defense = { [DEFENSE] = DEFENSE .. " effective" },
    spell = { ["healing spellCrit spellPower"] = "healing spellCrit spellPower spellHit" },
}
local function GrowLayouts(layouts)
    if type(layouts) ~= "table" then return end
    for _, layout in pairs(layouts) do
        for category, grown in pairs(GROWN) do
            local list = type(layout) == "table" and type(layout.cats) == "table" and layout.cats[category]
            local now = type(list) == "table" and grown[table.concat(list, " ")]
            if now then layout.cats[category] = Words(now) end
        end
    end
end

-- One step per version, oldest first.
local function Upgrade(saved)
    local from = tonumber(saved.schema) or SCHEMA
    if from < 2 then
        -- 0.2.0: the standard window is a little taller, and Showcase no longer has a homeland background.
        if saved.height == 580 then saved.height = nil end
        if type(saved.showcase) == "table" and saved.showcase.scene == "home" then saved.showcase.scene = nil end
    end
    if from < 3 then
        -- 0.3.0: the stats are fitted to their text, so three columns need less room than two did. The window starts at its new
        -- standard width once. Its height, scale and place stay.
        saved.stageWidth, saved.detailWidth = nil, nil
    end
    if from < 4 then UpgradeLayouts(saved.layouts) end -- 0.3.1: Defense also shows defense skill, block and crit reduction
    if from < 5 then
        -- 0.3.3: three fonts made way for better ones. Whoever used them gets the closest.
        local closest = { alegreya = "philosopher", noto = "overpass", atkinson = "overpass" }
        for _, key in ipairs({ "headingFont", "textFont", "numberFont" }) do
            local font = saved[key]
            if type(font) == "string" and font:lower():gsub("[%s_%-]", "") == "shared:expressway" then font = "expressway" end
            saved[key] = closest[font] or font
        end
    end
    if from < 6 and saved.detailWidth == 520 then saved.detailWidth = nil end -- 0.3.4: wider margins, so the same room needs 528
    if from < 7 then GrowLayouts(saved.layouts) end
    if from < 8 and type(saved.ownWindows) == "table" and saved.ownWindows.talents == true then
        -- 0.6.0: every panel starts in the shared window. Talents had its own from the start in 0.5; one that was moved, or that
        -- belongs to a window for each panel, keeps it.
        local own, place = saved.ownWindows, type(saved.places) == "table" and saved.places.talents
        local all = own.character == true and own.quests == true and own.professions == true and own.social == true
        if not all and not (type(place) == "table" and place[1]) then own.talents = false end
    end
    if from < 8 then
        -- 0.6.0: settings that did the same as another one went into it, along with what was chosen.
        if saved.swap ~= nil then saved.swap = saved.swap ~= "off" end -- always steps aside for ItemRack now
        if saved.tiles == false then saved.tilesFolded = true end -- the tab above the six numbers does this
        if saved.inspect == false then
            if type(saved.standard) ~= "table" then saved.standard = {} end
            saved.standard.inspect = true
        end
        saved.tiles, saved.inspect, saved.decimals = nil, nil, nil -- percentages always show one decimal
    end
    if from < 9 then
        -- 0.6.1: the homeland background is gone, back to the usual one. Empty slots always show.
        if saved.backdrop == "home" then saved.backdrop = nil end
        saved.emptySlots = nil
    end
    saved.motif = nil -- 0.8.1: the drawings behind your character are gone
    saved.schema = math.max(from, SCHEMA)
    return saved
end

local function LoadSettings()
    HeroiqueDB = type(HeroiqueDB) == "table" and HeroiqueDB or {}
    HeroiqueCharDB = type(HeroiqueCharDB) == "table" and HeroiqueCharDB or {}
    ns.db = FillIn(Upgrade(HeroiqueDB), DEFAULTS)
    ns.char = FillIn(Upgrade(HeroiqueCharDB), CHAR_DEFAULTS)
    for _, key in ipairs({ "themeClass", "accentClass" }) do if not ns.IsClass(ns.db[key]) then ns.db[key] = "own" end end
    ns.FillClassPalette()
    if not ns.PALETTES[ns.db.theme] then ns.db.theme = DEFAULTS.theme end
    if ns.db.view ~= "simple" then ns.db.view = "detailed" end
    if ns.db.versus ~= "same" then ns.db.versus = "boss" end
    if ns.db.versusLeveling ~= "boss" then ns.db.versusLeveling = "same" end
    local honor = ns.char.honor
    honor.goal = math.max(2, math.min(14, math.floor(honor.goal)))
end

function ns.ResetSettings()
    -- Settings only. Stat lists and honor goals have their own reset buttons, and so have the windows' places and
    -- the boxes.
    local keep = { schema = ns.db.schema, setupDone = true }
    for _, key in ipairs({ "point", "inspectPoint", "places", "ownWindows", "boxes", "folded", "foldedWindows" }) do
        keep[key] = ns.db[key]
    end
    wipe(ns.db)
    for key, value in pairs(keep) do ns.db[key] = value end
    FillIn(ns.db, DEFAULTS)
    ns.Fire("SettingsChanged")
end

-- Every window back at its normal size. Where they are stays.
function ns.ResetSizes()
    for _, key in ipairs({ "scale", "stageWidth", "detailWidth", "height" }) do ns.db[key] = DEFAULTS[key] end
    for _, place in pairs(ns.db.places) do if type(place) == "table" then place[3], place[4], place[5] = nil, nil, nil end end
    for id in pairs(ns.db.foldedWindows) do ns.db.foldedWindows[id] = false end
    ns.Fire("SettingsChanged")
end

ns.On("ADDON_LOADED", function(name)
    if name ~= addonName then return end
    LoadSettings()
    ns.theme.Apply()
    ns.Fire("Ready")
end)

ns.On("PLAYER_LOGIN", function()
    ns.theme.Apply() -- again: other addons' fonts and your class colour are known by now
    ns.Fire("Login")
end)

-- Slash commands ---------------------------------------------------------------------------------
local commands = {}
ns.commands = commands

function commands.on()
    ns.db.replace = true
    ReloadUI()
end

function commands.off()
    ns.db.replace = false
    ReloadUI()
end

function commands.help()
    ns.Print(L.HELP_TITLE)
    for _, line in ipairs(L.HELP_LINES) do DEFAULT_CHAT_FRAME:AddMessage("   " .. line) end
end

SLASH_HEROIQUE1, SLASH_HEROIQUE2 = "/heroique", "/hero"
SlashCmdList.HEROIQUE = function(text)
    local word = strtrim(text or ""):lower()
    local command = commands[word]
    if word == "" then command = commands.open elseif not command then command = commands.help end
    if not ns.db.replace and command ~= commands.on and command ~= commands.help then
        ns.Print(L.MSG_TURNED_OFF)
        return
    end
    command()
end

-- Keybinding names, for the game's own Keybindings page (Bindings.xml).
BINDING_HEADER_HEROIQUE = L.TITLE
BINDING_NAME_HEROIQUE_SHOWCASE = L.BINDING_SHOWCASE
function Heroique_ToggleShowcase()
    if ns.db and ns.db.replace then ns.showcase.Toggle() end
end
