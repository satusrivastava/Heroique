local _, ns = ...

-- The stats the panel can show. Each one has:
--   key     the reading it shows (Data\Collect.lua), which is also what "+12" from buffs and gear changes are worked out on
--   kind    how it's written: "number", "percent", "decimal" (two places) or "speed"
--   value   for stats that need more than one number, such as a damage range
--   pair    depends on who you fight: the readings are key.."Same" for your own level and key.."Boss" for a boss, or the
--           two named in keys. The switch at the top of the stats decides which one shows (stats.Versus)
--   lower   a smaller number is better, so a rise is painted red
--   when    whether it applies to you at all; stats that don't are left out of the panel, though not of the editor
--   extra   adds rows to its tooltip
--   from    adds the rows that say where it comes from, above what each buff adds
--   whole   a percentage without decimals, nearly always
--   small   a percentage that stays below 10
--   note    a line for its tooltip, when there's something to say
--   twin    the same number under another name, so lists that show everything skip it
-- Names and explanations are in the locale file, under the same ID.
local L = ns.L

local stats = { byID = {}, categories = {}, categoryByID = {} }
ns.stats = stats

-- Writing numbers --------------------------------------------------------------------------------
local function Comma(value)
    local text = ("%d"):format(math.floor(math.abs(value) + 0.5))
    local changed
    repeat text, changed = text:gsub("^(%d+)(%d%d%d)", "%1" .. L.THOUSANDS .. "%2") until changed == 0
    return (value <= -0.5 and "-" or "") .. text
end
stats.Comma = Comma

local function Decimal(value, places)
    local text = ("%." .. places .. "f"):format(value)
    if text:find("%.") then text = text:gsub("0+$", ""):gsub("%.$", "") end
    if text == "-0" then text = "0" end
    if L.DECIMAL ~= "." then text = text:gsub("%.", L.DECIMAL) end
    return text
end
stats.Decimal = Decimal

function stats.Format(kind, value)
    if value ~= value or value == math.huge or value == -math.huge then value = 0 end
    if kind == "percent" then return Decimal(value, 1) .. "%" end
    if kind == "speed" then return ("%.2f"):format(value) end
    if kind == "decimal" then return Decimal(value, 1) end
    return Comma(value)
end

-- A change, always with its sign. Nothing for changes too small to show.
function stats.Change(kind, amount)
    local text = stats.Format(kind, math.abs(amount))
    if not text:find("[1-9]") then return nil end
    return (amount < 0 and "-" or "+") .. text
end

-- "42 min", "1 h 5 min", "30 s"
function stats.Time(seconds)
    seconds = math.max(0, seconds)
    if seconds < 60 then return L.SECONDS:format(seconds) end
    local minutes = math.floor(seconds / 60 + 0.5)
    if minutes < 60 then return L.MINUTES:format(minutes) end
    if minutes % 60 == 0 then return L.HOURS:format(minutes / 60) end
    return L.HOURS_MINUTES:format(math.floor(minutes / 60), minutes % 60)
end

-- Weapons ----------------------------------------------------------------------------------------
-- "Maces", "Two-handed swords": the skill a weapon uses. subclass comes from the item, not from its name.
function stats.WeaponName(hand)
    local s = ns.state
    if hand == "main" then
        if s.cat or s.bear then return L.CLAWS end
        return s.mainSubclass and L.WEAPONS[s.mainSubclass] or s.mainType or L.UNARMED
    elseif hand == "off" then
        return s.offSubclass and L.WEAPONS[s.offSubclass] or s.offType or L.OFF_HAND
    end
    local slot = ns.gear.slots[18]
    return slot and L.WEAPONS[slot.subclassID] or s.rangedType or L.RANGED
end

-- Two hands that hold the same kind of weapon share one skill, so one line is enough.
function stats.SameWeapons()
    return stats.WeaponName("main") == stats.WeaponName("off") and ns.reading.mainSkill == ns.reading.offSkill
end

-- The stats --------------------------------------------------------------------------------------
local function Range(low, high) return ("%s-%s"):format(Comma(low), Comma(high)) end
local function Dual(s) return s.dual end
local function Ranged(s) return s.ranged end
local function Mana(s) return s.hasMana end
local function Shield(s) return s.shield and s.canBlock end
local function Blocks(s) return s.canBlock end -- with or without a shield on
local function NeedsShield(s) return not s.shield and L.NEEDS_SHIELD or nil end

local function Category(id, list, options)
    local category = options or {}
    category.id, category.stats = id, {}
    for _, stat in ipairs(list) do
        stat.id, stat.category = stat.id or stat[1], id
        stat.key, stat.kind = stat.key or stat[1], stat.kind or stat[2] or "number"
        stats.byID[stat.id] = stat
        table.insert(category.stats, stat.id)
    end
    table.insert(stats.categories, category)
    stats.categoryByID[id] = category
end

-- Splits hit into talents, gear and, in Season of Discovery, runes. What buffs add is listed below these.
local NO_HIT_TALENT = { WARRIOR = true, DRUID = true, PRIEST = true, MAGE = true, WARLOCK = true }
local function HitParts(t, stat, r, s)
    local parts = s.hitFrom[stat.key]
    if not parts then return end
    local gear = math.max(0, (r[stat.key] or 0) - parts.talents - parts.rune - (ns.buffs.total[stat.key] or 0))
    t:Row(L.FROM_TALENTS, stats.Format("percent", parts.talents))
    t:Row(ns.buffs.unsure and L.FROM_GEAR_BUFFS or L.FROM_GEAR_ONLY, stats.Format("percent", gear))
    if parts.rune > 0 then t:Row(L.FROM_RUNES, stats.Format("percent", parts.rune)) end
    if stat.key == "hit" and NO_HIT_TALENT[s.class] then return L.NO_HIT_TALENT end
end

-- Splits an attribute into what you were born with, your gear and your buffs.
local function Attribute(index)
    return function(t, _, r)
        local value, _, raised, lowered = UnitStat("player", index)
        local base = (value or 0) - (raised or 0) - (lowered or 0)
        local key = ({ "str", "agi", "sta", "int", "spi" })[index]
        local fromBuffs = ns.buffs.total[key] or 0
        t:Row(L.FROM_LEVEL, Comma(base))
        t:Row(ns.buffs.unsure and L.FROM_GEAR_ALL or L.FROM_GEAR, stats.Change("number", r[key] - base - fromBuffs) or "0")
    end
end

local STRENGTH_ATTACK = { WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2 }

Category("base", {
    { "health" },
    { "mana", when = Mana },
    { "str", from = Attribute(1), extra = function(t, r, s)
        t:Row(L.GIVES_ATTACK, Comma(r.str * (STRENGTH_ATTACK[s.class] or 1)))
    end },
    { "agi", from = Attribute(2), extra = function(t, r)
        if GetCritChanceFromAgility then
            local crit = tonumber(GetCritChanceFromAgility("player"))
            if crit and crit > 0 then t:Row(L.GIVES_CRIT, stats.Format("percent", crit)) end
        end
        t:Row(L.GIVES_ARMOR, Comma(r.agi * 2))
    end },
    { "sta", from = Attribute(3), extra = function(t, r)
        t:Row(L.GIVES_HEALTH, Comma(math.min(r.sta, 20) + math.max(0, r.sta - 20) * 10))
    end },
    { "int", from = Attribute(4), extra = function(t, r, s)
        if s.hasMana then t:Row(L.GIVES_MANA, Comma(math.min(r.int, 20) + math.max(0, r.int - 20) * 15)) end
    end },
    { "spi", from = Attribute(5) },
    { "armor", extra = function(t, r, s)
        t:Row(L.VERSUS_LEVEL:format(s.level), stats.Format("percent", r.reductionSame))
        t:Row(stats.Words("VERSUS_BOSS"):format(s.boss), stats.Format("percent", r.reductionBoss))
    end },
    { "speed", "percent", whole = true },
    { "itemLevel", "decimal", gear = true, value = function() return Decimal(ns.gear.itemLevel, 1) end },
    { "durability", "percent", gear = true, whole = true, value = function() return ("%d%%"):format(ns.gear.durability) end },
})

Category("melee", {
    { "ap", extra = function(t, r) t:Row(L.GIVES_DPS, Decimal(r.ap / 14, 1)) end },
    { "crit", "percent", extra = function(t, r, s)
        t:Row(stats.Words("VERSUS_BOSS"):format(s.boss), stats.Format("percent", r.critBoss))
        t:Row(L.CRIT_ROOM, stats.Format("percent", r.critRoomBoss))
    end },
    { "hit", "percent", from = HitParts },
    { "mainDamage", value = function(r) return Range(r.mainLow, r.mainHigh) end },
    { "offDamage", value = function(r) return Range(r.offLow, r.offHigh) end, when = Dual },
    { "mainDps", "decimal" },
    { "offDps", "decimal", when = Dual },
    { "mainSpeed", "speed", lower = true },
    { "offSpeed", "speed", lower = true, when = Dual },
    { "mainSkill", label = function(s)
        if s.dual and stats.SameWeapons() then return L.BOTH_SHORT:format(stats.WeaponName("main")) end
        return s.dual and L.MAIN_SHORT:format(stats.WeaponName("main")) or stats.WeaponName("main")
    end, title = function(s)
        if s.dual and stats.SameWeapons() then return L.BOTH_HANDS:format(stats.WeaponName("main")) end
        return s.dual and L.MAIN_HAND_WITH:format(stats.WeaponName("main")) or stats.WeaponName("main")
    end, skill = true },
    { "offSkill", label = function() return L.OFF_SHORT:format(stats.WeaponName("off")) end,
        title = function() return L.OFF_HAND_WITH:format(stats.WeaponName("off")) end,
        when = function(s) return s.dual and not stats.SameWeapons() end, skill = true },
})

-- One weapon, or two of a kind: no need to tell the hands apart.
local function OneSkill(s) return not s.dual or stats.SameWeapons() end

-- What the switch at the top is about: every number here depends on whether it's your own level or a boss.
Category("swings", {
    { "swingBar", bar = "swings" },
    { "abilityMiss", "percent", pair = true, lower = true },
    { "mainMiss", "percent", pair = true, lower = true, label = function(s)
        return OneSkill(s) and L.SWINGS_MISS or L.MAIN_MISS
    end, title = function(s)
        return OneSkill(s) and L.SWINGS_MISS or L.HAND_WITH:format(L.MAIN_MISS, stats.WeaponName("main"))
    end },
    { "offMiss", "percent", pair = true, lower = true, label = function() return L.OFF_MISS end,
        title = function() return L.HAND_WITH:format(L.OFF_MISS, stats.WeaponName("off")) end,
        when = function(s) return s.dual and not stats.SameWeapons() end },
    { "dodged", "percent", pair = true, lower = true },
    { "glancing", "percent", pair = true, lower = true },
    { "mainGlance", "percent", pair = true, label = function(s)
        return OneSkill(s) and L.GLANCE_DAMAGE or L.MAIN_GLANCE
    end, title = function(s)
        return OneSkill(s) and L.GLANCE_DAMAGE or L.HAND_WITH:format(L.MAIN_GLANCE, stats.WeaponName("main"))
    end },
    { "offGlance", "percent", pair = true, label = function() return L.OFF_GLANCE end,
        title = function() return L.HAND_WITH:format(L.OFF_GLANCE, stats.WeaponName("off")) end,
        when = function(s) return s.dual and not stats.SameWeapons() end },
    { id = "critAfter", key = "crit", kind = "percent", pair = true },
    { "critRoom", "percent", pair = true },
}, { wide = true })

Category("ranged", {
    { "rap", when = Ranged, extra = function(t, r) t:Row(L.GIVES_DPS, Decimal(r.rap / 14, 1)) end },
    { "rcrit", "percent", when = Ranged },
    { "rhit", "percent", when = Ranged, from = HitParts },
    { "rangedDamage", value = function(r) return Range(r.rangedLow, r.rangedHigh) end, when = Ranged },
    { "rangedDps", "decimal", when = Ranged },
    { "rangedSpeed", "speed", lower = true, when = Ranged },
    { "rangedSkill", when = Ranged, label = function() return stats.WeaponName("ranged") end, skill = true },
    { "rangedMissBoss", "percent", pair = true, lower = true, when = Ranged,
        keys = { Same = "rangedMissSame", Boss = "rangedMissBoss" } },
})

Category("spell", {
    { "spellPower", when = Mana },
    { "healing", when = Mana },
    { "spellCrit", "percent", when = Mana },
    { "spellHit", "percent", when = Mana, from = HitParts },
    { "spellMissBoss", "percent", pair = true, lower = true, when = Mana,
        keys = { Same = "spellMissSame", Boss = "spellMissBoss" } },
    { "penetration", when = Mana },
    { "haste", "percent", when = function(s) return s.hasMana and GetHaste ~= nil end },
})

local SCHOOLS = { { 2, "holy" }, { 3, "fire" }, { 4, "nature" }, { 5, "frost" }, { 6, "shadow" }, { 7, "arcane" } }
stats.SCHOOL_NAMES = {}
for _, school in ipairs(SCHOOLS) do stats.SCHOOL_NAMES[school[1]] = school[2] end

local function SchoolStats(prefix, kind, more)
    local list = {}
    for _, school in ipairs(SCHOOLS) do
        local stat = { id = prefix .. school[1], key = prefix .. school[1], kind = kind, school = school[2], when = Mana }
        if more then more(stat, school[1]) end
        list[#list + 1] = stat
    end
    return list
end
Category("schoolPower", SchoolStats("power", "number", function(stat, school)
    -- What counts for every school, and what's only for this one.
    stat.extra = function(t, r)
        t:Row(L.ANY_SCHOOL, Comma(r.spellPower))
        t:Row(L.ONLY_SCHOOL:format(L.SCHOOLS[stat.school]), Comma(r["power" .. school] - r.spellPower))
    end
end))
Category("schoolCrit", SchoolStats("scrit", "percent"))
Category("schoolHit", SchoolStats("shit", "percent", function(stat) stat.from = HitParts end))
Category("schoolMiss", SchoolStats("smissBoss", "percent", function(stat, school)
    stat.pair, stat.lower, stat.keys = true, true, { Same = "smissSame" .. school, Boss = "smissBoss" .. school }
end))

Category("mana5", {
    { "mp5", when = Mana, extra = function(t, r)
        t:Row(L.FROM_SPIRIT, Comma(r.mp5Spirit))
        t:Row(L.FROM_GEAR_BUFFS, Comma(r.mp5Gear))
    end },
    { "mp5Casting", when = Mana },
    { "mp5Spirit", when = Mana },
    { "mp5Gear", when = Mana },
})

Category("defense", {
    { id = "armor2", key = "armor", twin = "armor" },
    { "reduction", "percent", pair = true },
    { "defense", extra = function(t, _, s)
        t:Row(stats.Words("NO_CRITS_AT"):format(s.boss), Comma(ns.formulas.DefenseToStopCrits(s.boss)))
    end, skill = true },
    { "dodge", "percent" },
    { "parry", "percent", when = function(s) return s.canParry end },
    { "block", "percent", when = Blocks, note = NeedsShield },
    { "blockValue", when = Blocks, note = NeedsShield },
    { "critReduced", "percent", small = true, extra = function(t, r, s)
        t:Row(L.CRIT_YOU_AT:format(s.level), stats.Format("percent", r.critTakenSame))
        t:Row(L.CRIT_YOU_AT:format(s.boss), stats.Format("percent", r.critTakenBoss))
        t:Row(stats.Words("NO_CRITS_AT"):format(s.boss), Comma(ns.formulas.DefenseToStopCrits(s.boss)))
    end },
    { id = "missedYou", key = "missed", kind = "percent", pair = true, twin = "missed" },
    { "effective", pair = true },
})

Category("incoming", {
    { "incomingBar", bar = "incoming" },
    { "missed", "percent", pair = true },
    { id = "dodgePair", key = "dodge", kind = "percent", pair = true },
    { id = "parryPair", key = "parry", kind = "percent", pair = true, when = function(s) return s.canParry end },
    { id = "blockPair", key = "block", kind = "percent", pair = true, when = Shield },
    { "avoid", "percent", pair = true },
    { "critTaken", "percent", pair = true, lower = true },
    { "crushing", "percent", pair = true, lower = true },
    { id = "reductionPair", key = "reduction", kind = "percent", pair = true, twin = "reduction" },
}, { wide = true })

Category("resist", {
    { "fire", color = "fire" }, { "nature", color = "nature" }, { "frost", color = "frost" },
    { "shadow", color = "shadow" }, { "arcane", color = "arcane" },
})

-- Reading a stat ---------------------------------------------------------------------------------
function stats.Label(stat)
    if stat.label then return stat.label(ns.state) end
    if stat.school then return L.SCHOOLS[stat.school] end
    return L.STATS[stat.id][1]
end

-- For tooltips, where there's room to name the weapon too.
function stats.Title(stat)
    if stat.title then return stat.title(ns.state) end
    return stat.label and stats.Label(stat) or stats.FullName(stat)
end

-- The name on its own, for the editor and the tiles, where the card's title doesn't give it away.
function stats.FullName(stat)
    if stat.school then return L.SCHOOL_STATS[stat.category]:format(L.SCHOOLS[stat.school]) end
    return (stats.Fill(L.STATS[stat.id][3] or L.STATS[stat.id][1]))
end

function stats.Explain(stat)
    if stat.school then return L.SCHOOL_TIPS[stat.category] end
    return L.STATS[stat.id][2]
end

function stats.Applies(stat) return not stat.when or (stat.when(ns.state) and true or false) end

-- Who the numbers are for: "Same" is an enemy of your own level, "Boss" a raid boss.
-- Remembered apart for characters below the top level, who start with enemies of their own level.
local function VersusKey() return ns.state.leveling and "versusLeveling" or "versus" end
function stats.Versus() return ns.db[VersusKey()] end
function stats.Side() return stats.Versus() == "same" and "Same" or "Boss" end
function stats.Target() return ns.state[stats.Versus() == "same" and "level" or "boss"] or UnitLevel("player") end
function stats.SetVersus(versus)
    if stats.Versus() == versus then return end
    ns.db[VersusKey()] = versus
    ns.Fire("StatsChanged")
end

-- Words about raid bosses, or the ones about stronger enemies while you're leveling.
function stats.Words(key) return ns.state.leveling and L.LEVELING[key] or L[key] end

-- Fills the levels in: {level} is yours, {boss} a raid boss's and {target} whichever the switch is on.
function stats.Fill(words)
    return (words:gsub("{level}", ns.state.level or ""):gsub("{boss}", ns.state.boss or ""):gsub("{target}", stats.Target()))
end

function stats.Key(stat, side)
    if not stat.pair then return stat.key end
    side = side or stats.Side()
    return stat.keys and stat.keys[side] or stat.key .. side
end

function stats.Value(stat, side)
    if stat.value then return stat.value(ns.reading) end
    return stats.Format(stat.kind, ns.reading[stats.Key(stat, side)] or 0)
end

-- What buffs add to a stat: text and whether it's a change for the better.
function stats.BuffChange(stat, side)
    if stat.gear or stat.bar or not ns.db.buffChanges then return nil end
    local amount = ns.buffs.total[stats.Key(stat, side)]
    if not amount then return nil end
    return stats.Change(stat.kind, amount), (amount > 0) ~= (stat.lower or false)
end

-- Compare ----------------------------------------------------------------------------------------
-- A copy of your stats without buffs. Swapping gear afterwards shows the difference, and a buff running out in between
-- doesn't count.
local saved
function stats.StartCompare()
    saved = { at = time(), itemLevel = ns.gear.itemLevel }
    for key, value in pairs(ns.reading) do saved[key] = value - (ns.buffs.total[key] or 0) end
    ns.Fire("StatsChanged")
end
function stats.StopCompare()
    saved = nil
    ns.Fire("StatsChanged")
end
function stats.Comparing() return saved ~= nil and saved.at or nil end

-- The change since Compare was pressed: text, whether it's better, and whether the number went up.
function stats.GearChange(stat, side)
    if not saved or stat.bar then return nil end
    local key = stats.Key(stat, side)
    local now, was
    if stat.gear then
        if key ~= "itemLevel" then return nil end
        now, was = ns.gear.itemLevel, saved.itemLevel
    else
        now, was = (ns.reading[key] or 0) - (ns.buffs.total[key] or 0), saved[key] or 0
    end
    local text = stats.Change(stat.kind, now - was)
    if not text then return nil end
    return text:sub(2), (now > was) ~= (stat.lower or false), now > was
end
