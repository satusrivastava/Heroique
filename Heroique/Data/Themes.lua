local _, ns = ...

-- The themes. Every colour the window uses has a name, and each theme gives every name a value: "#RRGGBB", or
-- { "#RRGGBB", alpha }. Ledger and Midnight Ledger come from Lootique; the rest are Heroique's own.
--   window, panel*    the window and the area behind your character, with text, muted and accent on them
--   header*           the bars at the top and bottom
--   card*             the boxes stats sit in, with their own text colours (Ledger has light cards on dark panels)
--   good, bad         raised and lowered numbers on cards; panelGood and panelBad are the same on panels
ns.PALETTES = {
    midnight = {
        window = "#1E1712", panelTop = "#1C1510", panelBottom = "#140F0B", text = "#EADBC0", muted = "#B3A184",
        accent = "#E9C46A", border = "#5C4630", divider = "#4A3A2A", field = "#140F0B",
        panelRule = { "#E9C46A", 0.45 }, headerTop = "#4E341F", headerBottom = "#140C07", headerRule = "#C9A24F",
        headerText = "#D9C6A3", headerMuted = "#B3A184", wordmark = "#E9C46A", card = "#2A221B",
        cardLine = "#3B3026", cardText = "#EADBC0", cardMuted = "#AE9D80", cardField = "#3A3129",
        cardHeading = "#E9C46A", cardRule = { "#C9A24F", 0.14 }, ink = "#C9A24F", chip = "#C9A24F",
        cardHover = { "#E9C46A", 0.06 }, buttonTop = "#8E2A24", buttonBottom = "#541412", buttonText = "#F6E9CF",
        active = "#5A1C1C", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#E9C46A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#EADBC0", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C9A0F5", q5 = "#FF9A3D",
        good = "#5FCF5F", bad = "#FF6B5B", panelGood = "#5FCF5F", panelBad = "#FF6B5B",
    },
    ledger = {
        window = "#3A3431", panelTop = "#4E3A29", panelBottom = "#35261A", text = "#F4EAD5", muted = "#CBBB9E",
        accent = "#FFD100", border = "#8C7A5B", divider = "#7D6650", field = "#2E2926",
        panelRule = { "#FFD100", 0.45 }, headerTop = "#8A5C35", headerBottom = "#24140A", headerRule = "#F0D488",
        headerText = "#EED9B4", headerMuted = "#CBBB9E", wordmark = "#FFD100", card = "#EECE9D",
        cardLine = "#B8956A", cardText = "#3B2414", cardMuted = "#6E4F33", cardField = "#F8E6C2",
        cardHeading = "#8E2A1C", cardRule = { "#9E2B25", 0.35 }, ink = "#9E2B25", chip = "#A27C4E",
        cardHover = { "#8B1D1D", 0.1 }, buttonTop = "#B0302C", buttonBottom = "#6A1616", buttonText = "#FBEFD6",
        active = "#7A2228", fire = "#96290A", frost = "#155680", nature = "#235E10", shadow = "#5A2A8A",
        arcane = "#9A237F", holy = "#684906", physical = "#8E2A1C", caster = "#1F4E8C", tank = "#6B4A1E",
        q0 = "#9D9D9D", q1 = "#F4EAD5", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C9A0F5", q5 = "#FF9A3D",
        good = "#1B5E15", bad = "#A32018", panelGood = "#7CDB6A", panelBad = "#FF8A78", lightCards = true,
    },
    stormwind = {
        window = "#101A2E", panelTop = "#17264A", panelBottom = "#0B1220", text = "#E8EEFA", muted = "#A3B4D4",
        accent = "#F0CB6B", border = "#3F5688", divider = "#2B3D66", field = "#0B1322",
        panelRule = { "#F0CB6B", 0.45 }, headerTop = "#2F55A4", headerBottom = "#0E1B3B", headerRule = "#E0B95A",
        headerText = "#D5E0F6", headerMuted = "#A9BBDE", wordmark = "#FFE6A3", card = "#192743",
        cardLine = "#2C4070", cardText = "#E8EEFA", cardMuted = "#A3B4D4", cardField = "#22345B",
        cardHeading = "#F0CB6B", cardRule = { "#F0CB6B", 0.18 }, ink = "#F0CB6B", chip = "#E0B95A",
        cardHover = { "#F0CB6B", 0.08 }, buttonTop = "#2F55A4", buttonBottom = "#1B3368", buttonText = "#FFFFFF",
        active = "#27437F", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#E8EEFA", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#5FD36A", bad = "#FF7466", panelGood = "#5FD36A", panelBad = "#FF7466",
    },
    blackrock = {
        window = "#141213", panelTop = "#241719", panelBottom = "#0E0B0C", text = "#EFE6E0", muted = "#B0A09B",
        accent = "#E9D3B0", border = "#5B3A3B", divider = "#3A2A2B", field = "#0D0A0B",
        panelRule = { "#E9D3B0", 0.45 }, headerTop = "#7E1B26", headerBottom = "#1E090C", headerRule = "#B8864F",
        headerText = "#F0D9CC", headerMuted = "#D0B0A6", wordmark = "#F7E4C6", card = "#1F1A1B",
        cardLine = "#3A2E2F", cardText = "#EFE6E0", cardMuted = "#B0A09B", cardField = "#2D2425",
        cardHeading = "#E9D3B0", cardRule = { "#E9D3B0", 0.18 }, ink = "#E9D3B0", chip = "#B8864F",
        cardHover = { "#E9D3B0", 0.08 }, buttonTop = "#8E2230", buttonBottom = "#4F0F18", buttonText = "#FFFFFF",
        active = "#5A1822", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#EFE6E0", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#5FD36A", bad = "#FF7466", panelGood = "#5FD36A", panelBad = "#FF7466",
    },
    moltencore = {
        window = "#19100C", panelTop = "#2B140B", panelBottom = "#0F0705", text = "#FBE9DA", muted = "#C3A08C",
        accent = "#FF9A3F", border = "#6E3417", divider = "#472313", field = "#100805",
        panelRule = { "#FF9A3F", 0.45 }, headerTop = "#A6380F", headerBottom = "#2A0C04", headerRule = "#FFB347",
        headerText = "#FFDDBE", headerMuted = "#E8B795", wordmark = "#FFD98A", card = "#25160F",
        cardLine = "#4C2816", cardText = "#FBE9DA", cardMuted = "#C3A08C", cardField = "#351F14",
        cardHeading = "#FF9A3F", cardRule = { "#FF9A3F", 0.18 }, ink = "#FF9A3F", chip = "#FFB347",
        cardHover = { "#FF9A3F", 0.08 }, buttonTop = "#B8420F", buttonBottom = "#6B2106", buttonText = "#FFFFFF",
        active = "#5E2409", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#FBE9DA", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#8FDB5A", bad = "#FF7466", panelGood = "#8FDB5A", panelBad = "#FF7466",
    },
    winterspring = {
        window = "#0F1B23", panelTop = "#1B3745", panelBottom = "#0A141B", text = "#E6F3F8", muted = "#9DBAC8",
        accent = "#A8E8FF", border = "#3E6A7E", divider = "#27495A", field = "#0A151C",
        panelRule = { "#A8E8FF", 0.45 }, headerTop = "#3E8BA8", headerBottom = "#0F2A38", headerRule = "#D9F5FF",
        headerText = "#E2F5FC", headerMuted = "#B8DAE7", wordmark = "#F4FCFF", card = "#172933",
        cardLine = "#2B4C5C", cardText = "#E6F3F8", cardMuted = "#9DBAC8", cardField = "#213B48",
        cardHeading = "#A8E8FF", cardRule = { "#A8E8FF", 0.18 }, ink = "#A8E8FF", chip = "#D9F5FF",
        cardHover = { "#A8E8FF", 0.08 }, buttonTop = "#2F7C99", buttonBottom = "#17465A", buttonText = "#FFFFFF",
        active = "#1F5468", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#E6F3F8", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#5FD36A", bad = "#FF7466", panelGood = "#5FD36A", panelBad = "#FF7466",
    },
    emeralddream = {
        window = "#0C1B16", panelTop = "#12382B", panelBottom = "#07120E", text = "#E4F4EA", muted = "#9CC0AC",
        accent = "#8CF0B4", border = "#2F6B51", divider = "#1E4837", field = "#08130F",
        panelRule = { "#8CF0B4", 0.45 }, headerTop = "#1C7E5B", headerBottom = "#07251A", headerRule = "#E3C878",
        headerText = "#D8F4E4", headerMuted = "#AED6BF", wordmark = "#F0E2A6", card = "#122820",
        cardLine = "#235040", cardText = "#E4F4EA", cardMuted = "#9CC0AC", cardField = "#1B3B2F",
        cardHeading = "#8CF0B4", cardRule = { "#8CF0B4", 0.18 }, ink = "#8CF0B4", chip = "#E3C878",
        cardHover = { "#8CF0B4", 0.08 }, buttonTop = "#1F7F5C", buttonBottom = "#0E4632", buttonText = "#FFFFFF",
        active = "#175540", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#E4F4EA", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#B6F06A", bad = "#FF7466", panelGood = "#B6F06A", panelBad = "#FF7466",
    },
    netherwind = {
        window = "#150F26", panelTop = "#2B1B57", panelBottom = "#0C0818", text = "#EDE7FB", muted = "#B1A4D6",
        accent = "#7DE3F4", border = "#57409A", divider = "#38296A", field = "#0D0819",
        panelRule = { "#7DE3F4", 0.45 }, headerTop = "#6A3BC0", headerBottom = "#1B0E3C", headerRule = "#C79BFF",
        headerText = "#E9DEFF", headerMuted = "#C6B4EC", wordmark = "#F1E4FF", card = "#1F1638",
        cardLine = "#3E2E70", cardText = "#EDE7FB", cardMuted = "#B1A4D6", cardField = "#2E2152",
        cardHeading = "#7DE3F4", cardRule = { "#7DE3F4", 0.18 }, ink = "#7DE3F4", chip = "#C79BFF",
        cardHover = { "#7DE3F4", 0.08 }, buttonTop = "#6D3FC4", buttonBottom = "#3A1F78", buttonText = "#FFFFFF",
        active = "#42278A", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#EDE7FB", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#5FD36A", bad = "#FF7466", panelGood = "#5FD36A", panelBad = "#FF7466",
    },
    undercity = {
        window = "#15151A", panelTop = "#23242C", panelBottom = "#0C0D10", text = "#ECEDE6", muted = "#A9AAB4",
        accent = "#BDE650", border = "#4C5440", divider = "#343A2F", field = "#0D0E11",
        panelRule = { "#BDE650", 0.45 }, headerTop = "#4A5A2A", headerBottom = "#14180D", headerRule = "#A8CC4A",
        headerText = "#E3E8D4", headerMuted = "#BEC6A8", wordmark = "#DDF58C", card = "#1D1E24",
        cardLine = "#363A36", cardText = "#ECEDE6", cardMuted = "#A9AAB4", cardField = "#2A2B33",
        cardHeading = "#BDE650", cardRule = { "#BDE650", 0.18 }, ink = "#BDE650", chip = "#A8CC4A",
        cardHover = { "#BDE650", 0.08 }, buttonTop = "#55692C", buttonBottom = "#2C3816", buttonText = "#FFFFFF",
        active = "#3F4E22", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#ECEDE6", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#5FD36A", bad = "#FF7466", panelGood = "#5FD36A", panelBad = "#FF7466",
    },
    obsidian = {
        window = "#0E0E10", panelTop = "#1A1A1D", panelBottom = "#08080A", text = "#EDEDF0", muted = "#9B9BA3",
        accent = "#FFFFFF", border = "#34343A", divider = "#27272C", field = "#08080A",
        panelRule = { "#FFFFFF", 0.45 }, headerTop = "#17171A", headerBottom = "#121214", headerRule = "#34343A",
        headerText = "#C9C9D0", headerMuted = "#96969F", wordmark = "#FFFFFF", card = "#161618",
        cardLine = "#29292E", cardText = "#EDEDF0", cardMuted = "#9B9BA3", cardField = "#222226",
        cardHeading = "#FFFFFF", cardRule = { "#FFFFFF", 0.18 }, ink = "#FFFFFF", chip = "#4A4A52",
        cardHover = { "#FFFFFF", 0.08 }, buttonTop = "#2D2D33", buttonBottom = "#232328", buttonText = "#FFFFFF",
        active = "#33333A", fire = "#FF8A5C", frost = "#6FC3FF", nature = "#86D46E", shadow = "#B994F0",
        arcane = "#F08CD8", holy = "#F2D27A", physical = "#E6907C", caster = "#8DB4E8", tank = "#D4AE76",
        q0 = "#9D9D9D", q1 = "#EDEDF0", q2 = "#4FD13A", q3 = "#4A9BFF", q4 = "#C08BFA", q5 = "#FF9A3D",
        good = "#5FD36A", bad = "#FF7466", panelGood = "#5FD36A", panelBad = "#FF7466",
    },
}

-- Class colors: as dark as Midnight Ledger, with the class's colour in the bars, titles, lines and buttons. Everything comes
-- from two colours: { the class's colour, calmed down so it doesn't glow, the deeper tone the bars are made of }.
local CLASSES = {
    WARRIOR = { "#C79F75", "#A5713F" }, PALADIN = { "#E58FB4", "#C04A7E" }, HUNTER = { "#A3C873", "#668F35" },
    ROGUE = { "#E3D766", "#A8932A" }, PRIEST = { "#DDE1EA", "#8890A2" }, SHAMAN = { "#4B93E0", "#1560B8" },
    MAGE = { "#5BBFDD", "#1F87A8" }, WARLOCK = { "#9A99E6", "#5F5DC0" }, DRUID = { "#E58A3C", "#BF5A0C" },
}

local function Parts(hex)
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end

-- from, with some of the other colour in it (0 to 1).
local function Mix(from, to, part)
    local r, g, b = Parts(from)
    local r2, g2, b2 = Parts(to)
    return ("#%02X%02X%02X"):format(r + (r2 - r) * part + 0.5, g + (g2 - g) * part + 0.5, b + (b2 - b) * part + 0.5)
end

-- The colour at a given brightness (0 to 255), so the bars are equally dark for every class.
local function Dim(color, brightness)
    local r, g, b = Parts(color)
    return Mix("#000000", color, math.min(1, brightness / (r * 0.3 + g * 0.59 + b * 0.11)))
end

function ns.ClassPalette(class)
    local bright, deep = unpack(CLASSES[class] or CLASSES.WARRIOR)
    local text, muted = Mix("#E9E5DF", bright, 0.08), Mix("#A8A39C", bright, 0.16)
    local palette = {
        window = Mix("#121113", deep, 0.07), panelTop = Mix("#100F11", deep, 0.10), panelBottom = Mix("#0D0C0E", deep, 0.03),
        text = text, muted = muted, accent = bright, border = Mix("#1B1A1C", deep, 0.42), divider = Mix("#1B1A1C", deep, 0.26),
        field = Mix("#0B0A0C", deep, 0.04), panelRule = { bright, 0.45 }, headerTop = Dim(deep, 58), headerBottom = Dim(deep, 13),
        headerRule = Mix(bright, "#000000", 0.18), headerText = Mix(text, bright, 0.15), headerMuted = Mix("#B9B4AD", bright, 0.2),
        wordmark = bright, card = Mix("#1D1C1E", deep, 0.09), cardLine = Mix("#262527", deep, 0.16), cardText = text,
        cardMuted = muted, cardField = Mix("#2A292B", deep, 0.12), cardHeading = bright, cardRule = { bright, 0.14 },
        ink = Mix(bright, "#000000", 0.12), chip = Mix(bright, "#000000", 0.12), cardHover = { bright, 0.06 },
        buttonTop = Dim(deep, 66), buttonBottom = Dim(deep, 34), buttonText = "#F4F1EC", active = Dim(deep, 48),
    }
    -- What doesn't depend on the class: spell schools, item quality, raised and lowered.
    for name, value in pairs(ns.PALETTES.obsidian) do
        if palette[name] == nil then palette[name] = value end
    end
    palette.q1 = text
    return palette
end

-- Fills in the theme for the class picked in Settings, or for your own.
local filled
function ns.FillClassPalette()
    local class = ns.db.themeClass
    if class == "own" then class = select(2, UnitClass("player")) end
    if ns.PALETTES.yourclass and filled == class then return end
    filled, ns.PALETTES.yourclass = class, ns.ClassPalette(class)
end

-- Every class by name, with your own first, for the list in Settings.
function ns.ClassChoices()
    local list = {}
    for class in pairs(CLASSES) do
        list[#list + 1] = { class, LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class:sub(1, 1) .. class:sub(2):lower() }
    end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    table.insert(list, 1, { "own", ns.L.OWN_CLASS })
    return list
end

function ns.IsClass(class) return class == "own" or CLASSES[class] ~= nil end

-- The same in every theme: white, for pictures that keep their own colours, white and black for light and shade, and the resistance numbers, which always sit
-- on the dark part of the window.
for _, palette in pairs(ns.PALETTES) do
    palette.panelFire, palette.panelNature, palette.panelFrost = "#FF8A5C", "#86D46E", "#6FC3FF"
    palette.panelShadow, palette.panelArcane, palette.white = "#B994F0", "#F08CD8", "#FFFFFF"
    palette.black = "#000000"
end

-- The order Settings lists them in, with their names.
ns.THEMES = {
    { key = "midnight", label = "Midnight Ledger" },
    { key = "ledger", label = "Ledger" },
    { key = "stormwind", label = "Stormwind" },
    { key = "blackrock", label = "Blackrock" },
    { key = "moltencore", label = "Molten Core" },
    { key = "winterspring", label = "Winterspring" },
    { key = "emeralddream", label = "Emerald Dream" },
    { key = "netherwind", label = "Netherwind" },
    { key = "undercity", label = "Undercity" },
    { key = "obsidian", label = "Obsidian" },
    { key = "yourclass", label = "Class colors" },
}
