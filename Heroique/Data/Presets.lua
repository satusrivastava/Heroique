local _, ns = ...

-- Which stats matter to whom. A preset is only a list of stats for a role; every number is the character's own. Which list
-- shows follows the talents you really have, your shield and your form. The player's own changes are kept per tree in
-- ns.char.layouts and win over the preset.
local api = ns.api

local presets = {}
ns.presets = presets

-- Stats that a class can't have, such as block for a rogue, leave themselves out.
-- order: the cards, from the top left on. The ones as wide as the window come last. keys: the six numbers under your character. goals: the bars at the top.
local ROLES = {
    dualWield = {
        keys = { "ap", "crit", "hit", "health", "mainDps", "itemLevel" },
        goals = { "abilityHit", "whiteHit", "weaponSkill" },
        order = { "base", "melee", "defense", "swings" },
        cats = {
            swings = { "swingBar", "abilityMiss", "mainMiss", "offMiss", "dodged", "glancing", "mainGlance", "offGlance",
                "critAfter" },
            base = { "str", "agi", "sta", "armor", "health", "speed", "durability" },
            melee = { "ap", "crit", "hit", "mainDamage", "offDamage", "mainSpeed", "offSpeed", "mainSkill", "offSkill" },
            defense = { "reduction", "defense", "dodge", "parry", "block", "blockValue", "critReduced", "missedYou",
                "effective" },
        },
    },
    tank = {
        keys = { "health", "armor2", "effective", "dodge", "parry", "defense" },
        goals = { "defense", "abilityHit", "weaponSkill" },
        order = { "defense", "base", "melee", "incoming" },
        cats = {
            incoming = { "incomingBar", "missed", "dodgePair", "parryPair", "blockPair", "critTaken", "crushing" },
            base = { "str", "agi", "sta", "health", "speed", "durability" },
            defense = { "armor2", "reduction", "defense", "dodge", "parry", "block", "blockValue", "critReduced", "effective" },
            melee = { "ap", "crit", "hit", "mainDamage", "offDamage", "mainSpeed", "mainSkill", "offSkill" },
        },
    },
    cat = {
        keys = { "ap", "crit", "hit", "health", "mainDps", "itemLevel" },
        goals = { "abilityHit" },
        order = { "base", "melee", "defense", "mana5", "swings" },
        cats = {
            swings = { "swingBar", "abilityMiss", "dodged", "critAfter" },
            base = { "str", "agi", "sta", "int", "armor", "speed", "durability" },
            melee = { "ap", "crit", "hit", "mainDamage", "mainDps", "mainSpeed" },
            defense = { "reduction", "defense", "dodge", "parry", "block", "blockValue", "critReduced", "missedYou",
                "effective" },
            mana5 = { "mp5", "mp5Casting" },
        },
    },
    hunter = {
        keys = { "rap", "rcrit", "rhit", "rangedDps", "mana", "itemLevel" },
        goals = { "rangedHit" },
        order = { "base", "ranged", "melee", "defense", "mana5" },
        cats = {
            ranged = { "rap", "rcrit", "rhit", "rangedDamage", "rangedDps", "rangedSpeed", "rangedSkill", "rangedMissBoss" },
            base = { "agi", "sta", "int", "spi", "health", "mana", "armor", "speed", "durability" },
            melee = { "ap", "crit", "hit", "mainDamage", "mainSpeed", "mainSkill" },
            mana5 = { "mp5", "mp5Casting" },
            defense = { "reduction", "defense", "dodge", "parry", "block", "blockValue", "critReduced", "missedYou",
                "effective" },
        },
    },
    caster = {
        keys = { "spellPower", "spellCrit", "spellHit", "mana", "health", "itemLevel" },
        goals = { "spellHit" },
        order = { "base", "spell", "schoolPower", "schoolCrit", "defense", "mana5" },
        cats = {
            spell = { "spellPower", "spellCrit", "spellHit", "spellMissBoss", "penetration" },
            base = { "int", "spi", "sta", "health", "mana", "armor", "speed", "durability" },
            mana5 = { "mp5", "mp5Casting" },
            defense = { "reduction", "defense", "dodge", "parry", "block", "blockValue", "critReduced", "missedYou",
                "effective" },
        },
    },
    healer = {
        keys = { "healing", "spellCrit", "mp5Casting", "mana", "health", "itemLevel" },
        goals = {},
        order = { "base", "spell", "mana5", "defense" },
        cats = {
            spell = { "healing", "spellCrit", "spellPower", "spellHit" },
            base = { "int", "spi", "sta", "health", "mana", "armor", "speed", "durability" },
            mana5 = { "mp5", "mp5Casting", "mp5Spirit", "mp5Gear" },
            defense = { "reduction", "defense", "dodge", "parry", "block", "blockValue", "critReduced", "missedYou",
                "effective" },
        },
    },
}

local function Copy(source)
    if type(source) ~= "table" then return source end
    local copy = {}
    for key, value in pairs(source) do copy[key] = Copy(value) end
    return copy
end

-- A two-hander swings one weapon, so nothing about an off hand; those stats hide themselves, only the tiles differ.
ROLES.twoHand = Copy(ROLES.dualWield)
ROLES.twoHand.goals = { "abilityHit", "weaponSkill" }
ROLES.shaman = Copy(ROLES.twoHand)
ROLES.shaman.order = { "base", "melee", "defense", "spell", "mana5", "swings" }
ROLES.shaman.cats.spell = { "spellPower", "spellCrit", "spellHit" }
ROLES.shaman.cats.mana5 = { "mp5", "mp5Casting" }
-- A paladin tanks with spells: Consecration, Holy Shield and Righteous Fury all count spell damage and spell hit.
ROLES.paladinTank = Copy(ROLES.tank)
ROLES.paladinTank.order = { "defense", "base", "melee", "spell", "mana5", "incoming" }
ROLES.paladinTank.cats.base = { "str", "agi", "sta", "int", "health", "mana", "speed", "durability" }
ROLES.paladinTank.cats.spell = { "spellPower", "spellHit", "spellCrit" }
ROLES.paladinTank.cats.mana5 = { "mp5", "mp5Casting" }
ROLES.bear = Copy(ROLES.tank)
ROLES.bear.keys = { "health", "armor2", "effective", "dodge", "ap", "crit" }
ROLES.bear.goals = { "defense", "abilityHit" }

-- The trees of each class, in the order of the talent window. schools: the ones a caster's cards show.
local TREES = {
    WARRIOR = { { role = "twoHand" }, { role = "dualWield" }, { role = "tank" } },
    PALADIN = { { role = "healer", school = 2 }, { role = "paladinTank" }, { role = "shaman" } },
    HUNTER = { { role = "hunter" }, { role = "hunter" }, { role = "hunter" } },
    ROGUE = { { role = "dualWield" }, { role = "dualWield" }, { role = "dualWield" } },
    PRIEST = { { role = "healer", school = 2 }, { role = "healer", school = 2 }, { role = "caster", schools = { 6, 2 } } },
    SHAMAN = { { role = "caster", schools = { 4, 3, 5 } }, { role = "shaman" }, { role = "healer", school = 4 } },
    MAGE = { { role = "caster", schools = { 7, 5, 3 } }, { role = "caster", schools = { 3, 5, 7 } },
        { role = "caster", schools = { 5, 3, 7 } } },
    WARLOCK = { { role = "caster", schools = { 6, 3 } }, { role = "caster", schools = { 6, 3 } },
        { role = "caster", schools = { 3, 6 } } },
    DRUID = { { role = "caster", schools = { 7, 4 } }, { role = "cat" }, { role = "healer", school = 4 }, { role = "bear" } },
}

local function Class() return (select(2, UnitClass("player"))) end

function presets.Count() return #(TREES[Class()] or {}) end

function presets.Label(index)
    if Class() == "DRUID" and index == 4 then return ns.L.BEAR end
    if Class() == "DRUID" and index == 2 then return ns.L.CAT end
    return (api.GetTalentTab(index)) or ns.L.PRESET:format(index)
end

-- Without a single talent point: the list that suits leveling, where the first tree would be for healers.
local UNTRAINED = { PALADIN = 3, PRIEST = 3, SHAMAN = 2 }
local SHIELD_MEANS_TANK = 10 -- below this level every warrior may carry a shield, and nobody tanks

-- The tree whose stats to show: the one most of your points are in, unless your shield or form says otherwise.
function presets.Current()
    local class = Class()
    if ns.db.followGear then
        if class == "WARRIOR" and ns.state.shield and UnitLevel("player") >= SHIELD_MEANS_TANK then return 3 end
        if class == "DRUID" and ns.state.bear then return 4 end
        if class == "DRUID" and ns.state.cat then return 2 end
    end
    local best, most = UNTRAINED[class] or 1, 0
    for index = 1, math.min(3, presets.Count()) do
        local _, points = api.GetTalentTab(index)
        if points > most then best, most = index, points end
    end
    return best
end

-- Layouts ----------------------------------------------------------------------------------------
local built = {}

-- An Arcane mage throws Frostbolts or Fireballs, whichever the rest of the talents went into, so that school comes first.
local FROST_FIRST, FIRE_FIRST = { 5, 7, 3 }, { 3, 7, 5 }
local function Schools(tree, index)
    if Class() ~= "MAGE" or index ~= 1 then return tree.schools end
    local _, fire = api.GetTalentTab(2)
    local _, frost = api.GetTalentTab(3)
    return frost > fire and FROST_FIRST or fire > 0 and FIRE_FIRST or tree.schools
end

local function Preset(index)
    local tree = TREES[Class()][index]
    local schools = Schools(tree, index)
    if built[index] and built[index].schools == schools then return built[index] end
    local layout = Copy(ROLES[tree.role])
    layout.schools = schools
    if schools then
        layout.cats.schoolPower, layout.cats.schoolCrit = {}, {}
        for place, school in ipairs(schools) do
            layout.cats.schoolPower[place] = "power" .. school
            layout.cats.schoolCrit[place] = "scrit" .. school
        end
        -- The tiles show the main school, where talents such as Shadow Focus count.
        for place, id in ipairs(layout.keys) do
            layout.keys[place] = ({ spellPower = "power", spellCrit = "scrit", spellHit = "shit" })[id] or id
            if layout.keys[place] ~= id then layout.keys[place] = layout.keys[place] .. schools[1] end
        end
        layout.school = schools[1]
    elseif tree.school then
        for place, id in ipairs(layout.keys) do if id == "spellCrit" then layout.keys[place] = "scrit" .. tree.school end end
        layout.school = tree.school
    end
    built[index] = layout
    return layout
end

-- What the panel shows now. Cards and stats Heroique no longer knows are skipped, so an old saved list can't break it.
function presets.Layout(index)
    index = index or presets.Current()
    local own = ns.char.layouts[index]
    return own or Preset(index), own ~= nil
end

function presets.Role(index) return TREES[Class()][index or presets.Current()].role end
function presets.Goals(index) return Preset(index or presets.Current()).goals end
function presets.School(index) return Preset(index or presets.Current()).school end

-- The layout to change: the player's own copy, made from the preset the first time.
function presets.Editable()
    local index = presets.Current()
    if not ns.char.layouts[index] then
        local copy = Copy(Preset(index))
        ns.char.layouts[index] = { order = copy.order, cats = copy.cats, keys = copy.keys }
    end
    return ns.char.layouts[index]
end

function presets.Reset()
    ns.char.layouts[presets.Current()] = nil
    ns.Fire("LayoutChanged")
end

-- Moving cards on the panel. The goals stand at the top and aren't on the list until they, or something above them, are moved.
function presets.GoalsMoved()
    for _, id in ipairs(presets.Layout().order) do if id == "goals" then return true end end
    return false
end

-- Puts these cards, together, before the first or after the last of the others.
function presets.MoveCards(ids, others, after)
    local layout = presets.Editable()
    if not presets.GoalsMoved() then table.insert(layout.order, 1, "goals") end
    local moving, target, order = {}, {}, {}
    for _, id in ipairs(ids) do moving[id] = true end
    for _, id in ipairs(others) do target[id] = true end
    local place
    for _, id in ipairs(layout.order) do
        if not moving[id] then
            if target[id] and not after and not place then place = #order + 1 end
            order[#order + 1] = id
            if target[id] and after then place = #order + 1 end
        end
    end
    if not place then return end
    for index, id in ipairs(ids) do table.insert(order, place + index - 1, id) end
    layout.order = order
end

-- The usual order, with cards the player added at the end. What's on the cards stays.
function presets.ResetOrder()
    local own = ns.char.layouts[presets.Current()]
    if not own then return end
    local has, order = {}, {}
    for _, id in ipairs(own.order) do has[id] = true end
    has.goals = nil
    for _, id in ipairs(Preset(presets.Current()).order) do
        if has[id] then order[#order + 1], has[id] = id, nil end
    end
    for _, id in ipairs(own.order) do if has[id] then order[#order + 1], has[id] = id, nil end end
    own.order = order
end

-- The six numbers under your character, back to the ones Heroique picked. The rest of the list stays as it is.
function presets.DefaultKeys() return Preset(presets.Current()).keys end
function presets.KeysChanged()
    local keys, default = presets.Layout().keys, presets.DefaultKeys()
    for index = 1, math.max(#keys, #default) do if keys[index] ~= default[index] then return true end end
    return false
end
function presets.ResetKeys()
    if not presets.KeysChanged() then return end
    presets.Editable().keys = Copy(presets.DefaultKeys())
    ns.Fire("LayoutChanged")
end

-- Goals ------------------------------------------------------------------------------------------
-- Each goal: what you have, and what's enough against a boss and against your own level. need is whichever of the two the
-- switch is on.
local goals = {}

function goals.abilityHit(r, s)
    local f = ns.formulas
    return { id = "abilityHit", have = r.hit, boss = f.HitNeeded(r.mainSkill, s.boss), same = f.HitNeeded(r.mainSkill, s.level),
        kind = "percent", key = "hit" }
end
function goals.whiteHit(r, s)
    if not s.dual then return nil end
    local f = ns.formulas
    return { id = "whiteHit", have = r.hit, boss = f.HitNeeded(r.mainSkill, s.boss, true),
        same = f.HitNeeded(r.mainSkill, s.level, true), kind = "percent", key = "hit", optional = true }
end
function goals.weaponSkill(r, s, hand)
    if s.cat or s.bear then return nil end
    if s.leveling then
        local key = hand == "off" and "offSkill" or hand == "ranged" and "rangedSkill" or "mainSkill"
        return { id = "weaponSkill", hand = hand, have = r[key], boss = s.level * 5, same = s.level * 5, kind = "number", key = key }
    end
    -- 5 over your level's cap turns the 35% damage lost on glancing blows into 15%, and makes the last 1% of hit count.
    return { id = "weaponSkill", hand = hand, have = hand == "off" and r.offSkill or r.mainSkill, from = s.level * 5 - 20,
        boss = s.level * 5 + 5, same = s.level * 5, kind = "number", key = hand == "off" and "offSkill" or "mainSkill" }
end
function goals.rangedHit(r, s)
    if not s.ranged then return nil end
    if s.leveling then return goals.weaponSkill(r, s, "ranged") end
    local f = ns.formulas
    return { id = "rangedHit", have = r.rhit, boss = f.HitNeeded(r.rangedSkill, s.boss), same = f.HitNeeded(r.rangedSkill, s.level),
        kind = "percent", key = "rhit" }
end
function goals.spellHit(r, s)
    local f, school = ns.formulas, presets.School()
    local key = school and "shit" .. school or "spellHit"
    return { id = "spellHit", have = r[key], boss = f.SpellHitNeeded(s.level, s.boss), same = f.SpellHitNeeded(s.level, s.level),
        kind = "percent", key = key, school = school }
end
function goals.defense(r, s)
    local f = ns.formulas
    return { id = "defense", have = r.defense, from = s.level * 5, boss = f.DefenseToStopCrits(s.boss),
        same = f.DefenseToStopCrits(s.level), kind = "number", key = "defense" }
end

-- Hit and defense goals are about raid bosses. Below level 60 only your weapon skills are worth a bar, unless you pick more.
local WHILE_LEVELING = { weaponSkill = true, rangedHit = true }

-- The player's own goals are a list for each tree in ns.char.goals. An entry is one of the goals above, { id = "abilityHit" },
-- or any stat, { stat = "fire", need = 200, kind = "number" }. need is a number the player typed. Without one, a goal above works
-- it out from the switch. kind is what the number was typed for: the ranged goal is a skill while leveling and hit after that,
-- so an old number must not carry over.
local BUILT_IN = { "abilityHit", "whiteHit", "weaponSkill", "rangedHit", "spellHit", "defense" }
local NO_MELEE = { PRIEST = true, MAGE = true, WARLOCK = true }
local SUITS = {
    abilityHit = function(class) return not NO_MELEE[class] end,
    whiteHit = function(class) return class == "WARRIOR" or class == "ROGUE" or class == "HUNTER" end,
    weaponSkill = function(class) return not NO_MELEE[class] end,
    rangedHit = function(class) return class == "HUNTER" or class == "WARRIOR" or class == "ROGUE" end,
    spellHit = function(class) return class ~= "WARRIOR" and class ~= "ROGUE" end,
    defense = function(class) return not NO_MELEE[class] and class ~= "ROGUE" and class ~= "HUNTER" end,
}

-- The goals for the tree you're in: the list, and whether it's the player's own.
function presets.GoalList()
    local own = ns.char.goals[presets.Current()]
    if type(own) == "table" then return own, true end
    local list = {}
    for _, id in ipairs(presets.Goals()) do
        if not ns.state.leveling or WHILE_LEVELING[id] then list[#list + 1] = { id = id } end
    end
    return list, false
end

local function EditableGoals()
    local list, own = presets.GoalList()
    if not own then ns.char.goals[presets.Current()] = list end
    return list
end

-- The goals above that suit your class and aren't on the list, for ticking.
function presets.MoreGoals()
    local taken, more = {}, {}
    for _, entry in ipairs((presets.GoalList())) do if type(entry) == "table" and entry.id then taken[entry.id] = true end end
    for _, id in ipairs(BUILT_IN) do
        if not taken[id] and SUITS[id](Class()) then more[#more + 1] = id end
    end
    return more
end

-- Whether a stat can be a goal: one number, and the higher the better.
function presets.CanBeGoal(stat)
    return not stat.bar and not stat.lower and (not stat.value or stat.key == "itemLevel")
end

function presets.StatNumber(stat)
    if stat.key == "itemLevel" then return ns.gear.itemLevel or 0 end
    return ns.reading[ns.stats.Key(stat)] or 0
end

-- A first number to aim for, a little above what you have: 1,482 makes 1,500 and 28.4% makes 30%.
local function FirstNumber(stat)
    local have = math.max(0, presets.StatNumber(stat))
    local digits = #tostring(math.floor(have))
    local step = stat.kind == "percent" and 5 or math.max(1, 5 * 10 ^ (digits - 2))
    return (math.floor(have / step) + 1) * step
end

function presets.AddGoal(id)
    table.insert(EditableGoals(), { id = id })
    ns.Fire("LayoutChanged")
end
function presets.AddStatGoal(stat)
    local list = EditableGoals()
    list[#list + 1] = { stat = stat.id, need = FirstNumber(stat), kind = stat.kind }
    ns.Fire("LayoutChanged")
    return #list
end
function presets.RemoveGoal(place)
    table.remove(EditableGoals(), place)
    ns.Fire("LayoutChanged")
end
function presets.MoveGoal(from, to)
    local list = EditableGoals()
    if not list[from] or not list[to] then return end
    table.insert(list, to, table.remove(list, from))
    ns.Fire("LayoutChanged")
end
-- Without a number, a goal goes back to the one worked out for it.
function presets.SetGoalNumber(place, need, kind)
    local entry = EditableGoals()[place]
    if not entry then return end
    entry.need, entry.kind = need, need and kind or nil
    ns.Fire("LayoutChanged")
end
function presets.ResetGoals()
    ns.char.goals[presets.Current()] = nil
    ns.Fire("LayoutChanged")
end

-- What an entry of the list shows: nothing if it doesn't apply to you now, and two bars for two kinds of weapon.
function presets.ReadGoal(entry)
    local r, s, found = ns.reading, ns.state, {}
    if type(entry) ~= "table" then return found end
    local typed = tonumber(entry.need)
    if entry.stat then
        local stat = ns.stats.byID[entry.stat]
        if stat and typed and typed > 0 and presets.CanBeGoal(stat) and ns.stats.Applies(stat) then
            found[1] = { id = "stat", stat = stat, have = presets.StatNumber(stat), need = typed, own = true, kind = stat.kind,
                key = ns.stats.Key(stat), follows = stat.pair }
        end
        return found
    end
    if not goals[entry.id] then return found end
    if entry.id == "weaponSkill" and s.dual and not ns.stats.SameWeapons() then
        found[1] = goals.weaponSkill(r, s, "main")
        found[#found + 1] = goals.weaponSkill(r, s, "off")
    else
        found[1] = goals[entry.id](r, s, "main")
    end
    for _, goal in ipairs(found) do
        goal.have = goal.have or 0
        goal.enough = ns.stats.Side() == "Same" and goal.same or goal.boss
        goal.own = typed ~= nil and typed > 0 and entry.kind == goal.kind
        goal.need = goal.own and typed or goal.enough
        goal.follows = not goal.own and goal.same ~= goal.boss
        -- The bar starts at what everyone has. A number of your own near or below that needs a bar from the start.
        if goal.from and goal.need < goal.from + 5 then goal.from = nil end
    end
    return found
end

function presets.ReadGoals()
    local list = {}
    for _, entry in ipairs((presets.GoalList())) do
        for _, goal in ipairs(presets.ReadGoal(entry)) do list[#list + 1] = goal end
    end
    return list
end
