local _, ns = ...

-- Works out what each buff, debuff, weapon oil and stone does to your stats. When an effect starts or ends, every stat is read
-- just before and just after, and the difference is what it gives you. That also catches knock-on effects, such as Strength
-- raising attack power. Results are remembered for each character. An effect that was already running when you logged in and
-- hasn't been seen before gets the game's own amounts instead (Data\Known.lua).
local api, known = ns.api, ns.known

local buffs = { active = {}, names = {}, icons = {}, ends = {}, harmful = {} }
ns.buffs = buffs

local SMALLEST = 0.005
local MAX_REMEMBERED = 400

local reading, previous = {}, {} -- the newest stats and the ones before; swapped rather than made anew
ns.reading = reading
local before = nil -- what was active, and in what gear and form, when `previous` was read

local function Remember(key, effect)
    local saved = ns.char.effects
    if not saved[key] then
        local count = 0
        for _ in pairs(saved) do count = count + 1 end
        if count >= MAX_REMEMBERED then wipe(saved) end
    end
    effect.level = UnitLevel("player")
    saved[key] = effect
end

-- What an effect gives, or nil if it hasn't been measured at this level.
local function Effect(key)
    local effect = ns.char.effects[key]
    return effect and effect.level == UnitLevel("player") and effect or nil
end

-- What's known about the effects running now, and what those that haven't been measured give, now and at the last reading.
local facts, given, givenBefore = {}, {}, {}
local looked, lookedBefore = {}, {} -- the game's own amounts for them, now and at the last reading

local function Facts(key, id, name, stacks, index, filter)
    local effect = known.Look(key, id, name, stacks, index, filter)
    looked[key] = effect or false
    -- Mana every 5 seconds and Combustion are counted when your stats are read (Data\Collect.lua).
    local mana = ns.state.buffMana[id]
    if not mana and id ~= ns.data.COMBUSTION then return effect end
    local all = { more = effect and effect.more, unpack(effect or {}) }
    if mana then all[#all + 1] = { kind = "mp5", amount = mana } end
    if id == ns.data.COMBUSTION then all[#all + 1] = { kind = "scrit", schools = 4, amount = ns.state.fireCrit } end
    return all
end

-- What an effect gives, measured or else known.
local function Give(key) return Effect(key) or given[key] end

local function Unmeasured(key) return not Effect(key) end

local function ReadActive()
    local active = {}
    wipe(facts)
    looked, lookedBefore = lookedBefore, looked
    wipe(looked)
    wipe(buffs.names) wipe(buffs.icons) wipe(buffs.ends) wipe(buffs.harmful)
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        api.ForEachAura(filter, function(aura, index)
            if not aura.spellId or ns.data.NO_STATS[aura.spellId] then return end
            local stacks = aura.applications or 0
            local key = stacks > 1 and aura.spellId .. "x" .. stacks or tostring(aura.spellId)
            active[key] = true
            buffs.names[key], buffs.icons[key] = aura.name, aura.icon
            buffs.ends[key] = aura.expirationTime and aura.expirationTime > 0 and aura.expirationTime or nil
            buffs.harmful[key] = filter == "HARMFUL"
            facts[key] = Facts(key, aura.spellId, aura.name, stacks, index, filter)
        end)
    end
    if GetWeaponEnchantInfo then
        local main, mainLeft, _, mainID, off, offLeft, _, offID = GetWeaponEnchantInfo()
        if main and mainID then
            local key = "main" .. mainID
            active[key], buffs.names[key] = true, ns.L.WEAPON_EFFECT_MAIN
            buffs.icons[key], buffs.ends[key] = GetInventoryItemTexture("player", 16), GetTime() + (mainLeft or 0) / 1000
            facts[key] = known.Enchant(mainID, "main")
            looked[key] = facts[key] or false
        end
        if off and offID then
            local key = "off" .. offID
            active[key], buffs.names[key] = true, ns.L.WEAPON_EFFECT_OFF
            buffs.icons[key], buffs.ends[key] = GetInventoryItemTexture("player", 17), GetTime() + (offLeft or 0) / 1000
            facts[key] = known.Enchant(offID, "off")
            looked[key] = facts[key] or false
        end
    end
    known.Forget(active)
    return active
end

-- Effects that started or ended together are measured as one until all but one of them is known. Only the ones the game's spell
-- list doesn't have need that.
local function AddToEffect(target, source, sign)
    for stat, amount in pairs(source) do
        if stat ~= "level" then target[stat] = (target[stat] or 0) + amount * sign end
    end
end

-- worked: amounts that were worked out went into it, and those can be off by a rounding.
local function Tidy(effect, worked)
    for stat, amount in pairs(effect) do
        if stat ~= "level" and math.abs(amount) < (worked and 1 or SMALLEST) then effect[stat] = nil end
    end
    return effect
end

-- Takes effects that have become known out of the groups, and drops groups that no longer match what's active.
local function SettleGroups(active)
    local groups = ns.char.effectGroups
    for index = #groups, 1, -1 do
        local group = groups[index]
        local unknown, count, worked = nil, 0, false
        for key in pairs(group.keys) do
            local effect = Effect(key) or facts[key] and not facts[key].more and given[key]
            if effect then
                AddToEffect(group.effect, effect, -1)
                worked = worked or not Effect(key)
                group.keys[key] = nil
            elseif not active[key] then
                count = -math.huge -- one ended unmeasured, so the rest can't be told apart any more
            else
                unknown, count = key, count + 1
            end
        end
        if count == 1 then Remember(unknown, Tidy(group.effect, worked)) end
        if count <= 1 then table.remove(groups, index) end
    end
end

local function Measure(active, wasActive, new, old)
    local unknown, changed, single = {}, 0, nil
    local rest = {}
    for stat, value in pairs(new) do
        local amount = value - (old[stat] or 0)
        if amount == amount and math.abs(amount) < math.huge then rest[stat] = amount end
    end
    local function Look(key, sign)
        changed, single = changed + 1, { key = key, sign = sign }
        local effect = Effect(key)
        if effect then AddToEffect(rest, effect, -sign) else unknown[#unknown + 1] = { key = key, sign = sign } end
    end
    for key in pairs(active) do if not wasActive[key] then Look(key, 1) end end
    for key in pairs(wasActive) do if not active[key] then Look(key, -1) end end
    if changed == 0 then return end

    if changed == 1 or #unknown == 1 then
        -- One change on its own is measured again each time, so the number keeps up with your gear.
        local one = unknown[1] or single
        if changed == 1 and not unknown[1] then AddToEffect(rest, Effect(one.key), one.sign) end
        local effect = {}
        AddToEffect(effect, rest, one.sign)
        Remember(one.key, Tidy(effect))
    elseif #unknown > 1 then
        -- Several at once, as from a Chronoboon. What's known about them comes off first.
        local group, left = { keys = {}, effect = rest }, 0
        for _, one in ipairs(unknown) do
            local effect = given[one.key] or givenBefore[one.key]
            if effect and not (facts[one.key] and facts[one.key].more) then
                AddToEffect(rest, effect, -one.sign)
            elseif one.sign < 0 then
                return
            else
                group.keys[one.key], left = true, left + 1
            end
        end
        if left == 0 then return end
        Tidy(rest, left < #unknown)
        table.insert(ns.char.effectGroups, group)
    end
end

local function Differs(one, two)
    for key, value in pairs(one) do if two[key] ~= value then return true end end
    return false
end

-- Called for every new reading. setup: your gear, form, level and talents. While that stays the same, only buffs can have
-- changed your stats. Says whether anything is different from the last reading.
local lastSetup
function buffs.Update(collect, setup)
    reading, previous = previous, reading
    ns.reading = reading
    collect(reading)
    local active = ReadActive()
    if setup == lastSetup and not Differs(reading, previous) and not Differs(looked, lookedBefore) and not Differs(lookedBefore, looked) then
        before = { active = active, setup = setup }
        return false
    end
    lastSetup = setup
    given, givenBefore = known.Work(facts, reading, Unmeasured), given
    if before and before.setup == setup then Measure(active, before.active, reading, previous) end
    before = { active = active, setup = setup }
    buffs.active = active
    SettleGroups(active)
    buffs.Total()
    return true
end

-- Drops the last reading, so a change that happened unwatched isn't blamed on the next buff.
function buffs.Forget() before = nil end

-- Starts measuring from scratch, for the button in Settings.
function buffs.Clear()
    wipe(ns.char.effects)
    wipe(ns.char.effectGroups)
    before, lastSetup = nil, nil
    buffs.Refresh()
end

-- Everything your buffs add to each stat, in buffs.total. buffs.unsure is true while something is running that hasn't been
-- measured and isn't in the game's list either, so what it adds can't be told apart from your gear.
buffs.total, buffs.unsure = {}, false
local grouped = {} -- effects that are part of a group and have no amounts of their own
function buffs.Total()
    wipe(buffs.total)
    wipe(grouped)
    buffs.unsure = false
    for _, group in ipairs(ns.char.effectGroups) do
        AddToEffect(buffs.total, group.effect, 1)
        for key in pairs(group.keys) do grouped[key] = true end
    end
    for key in pairs(buffs.active) do
        local effect = Give(key)
        if not grouped[key] then
            if effect then AddToEffect(buffs.total, effect, 1) end
            if not effect or not Effect(key) and facts[key].more then buffs.unsure = true end
        end
    end
    Tidy(buffs.total)
end

function buffs.Name(key) return buffs.names[key] or ns.L.UNKNOWN_EFFECT end

-- The effects behind one stat's total, biggest first: { name, icon, amount, left (seconds, or nil), harmful }.
function buffs.Breakdown(stat)
    local list = {}
    for key in pairs(buffs.active) do
        local effect = not grouped[key] and Give(key)
        local amount = effect and effect[stat]
        if amount then
            list[#list + 1] = { name = buffs.Name(key), icon = buffs.icons[key], amount = amount,
                left = buffs.ends[key] and buffs.ends[key] - GetTime() or nil, harmful = buffs.harmful[key] }
        end
    end
    for _, group in ipairs(ns.char.effectGroups) do
        if group.effect[stat] and math.abs(group.effect[stat]) >= SMALLEST then
            local names, icon = {}, nil
            for key in pairs(group.keys) do names[#names + 1], icon = buffs.Name(key), buffs.icons[key] end
            table.sort(names)
            list[#list + 1] = { name = table.concat(names, ", "), icon = icon, amount = group.effect[stat], together = true }
        end
    end
    table.sort(list, function(a, b)
        if a.amount ~= b.amount then return math.abs(a.amount) > math.abs(b.amount) end
        return a.name < b.name
    end)
    return list
end

-- Any of these can change a stat. Several arrive for every buff, so they're answered together a moment later.
local WATCHED = { "UNIT_AURA", "UNIT_STATS", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER", "UNIT_RESISTANCES",
    "UNIT_DAMAGE", "UNIT_RANGEDDAMAGE", "UNIT_ATTACK_SPEED", "UNIT_ATTACK", "UNIT_DEFENSE", "UNIT_MAXHEALTH",
    "UNIT_MAXPOWER", "UNIT_INVENTORY_CHANGED" }
local OTHER = { "PLAYER_DAMAGE_DONE_MODS", "SKILL_LINES_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "UPDATE_INVENTORY_DURABILITY" }
local TALENT_EVENTS = { "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED",
    "RUNE_UPDATED" }

local gearDirty, talentsDirty, talentRound = true, true, 0

-- opening: the panel is about to show, so it needs today's numbers in a fight too.
function buffs.Refresh(opening)
    if not UnitExists("player") then return end
    -- In a fight with the panel closed nobody is looking, so nothing is read until it ends or the panel opens.
    if InCombatLockdown() and not opening and not (ns.window and ns.window:IsShown()) then
        buffs.Forget()
        return
    end
    local gearRead = gearDirty
    if gearDirty then
        gearDirty = false
        ns.gear.Read()
        ns.Fire("GearChanged")
    end
    if talentsDirty then
        talentsDirty = false
        ns.ReadTalents()
    end
    local form = GetShapeshiftForm and GetShapeshiftForm() or 0
    local setup = ns.gear.signature .. "/" .. form .. "/" .. UnitLevel("player") .. "/" .. talentRound
    -- Much of what gets here changes nothing, such as a buff that was only renewed. Then just an open tooltip has news: the
    -- time that's left.
    local changed = buffs.Update(ns.Collect, setup)
    ns.Fire((changed or gearRead) and "StatsChanged" or "StatsSame")
end

local function Soon() ns.Soon("stats", 0.3, buffs.Refresh) end

-- Whether a saved buff is one of those that never change a stat. Stacks are saved as "spell ID x count".
local function NoStats(key) return ns.data.NO_STATS[tonumber(tostring(key):match("^%d+"))] end

-- Drops anything in the saved list that isn't shaped as expected, so damaged saved data costs a few buffs and not the panel.
-- Buffs that never change a stat go too: earlier versions could save them together with a real one.
local function CheckSaved()
    for key, effect in pairs(ns.char.effects) do
        if type(effect) ~= "table" or NoStats(key) then ns.char.effects[key] = nil end
    end
    local groups = ns.char.effectGroups
    for index = #groups, 1, -1 do
        local group = groups[index]
        if type(group) ~= "table" or type(group.keys) ~= "table" or type(group.effect) ~= "table" then
            table.remove(groups, index)
        else
            for key in pairs(group.keys) do if NoStats(key) then group.keys[key] = nil end end
        end
    end
end

ns.On("Login", function()
    CheckSaved()
    for _, event in ipairs(WATCHED) do
        ns.On(event, function(unit) if unit == "player" then Soon() end end)
    end
    for _, event in ipairs(OTHER) do ns.On(event, Soon) end
    for _, event in ipairs(TALENT_EVENTS) do
        ns.On(event, function()
            talentRound, talentsDirty = talentRound + 1, true
            Soon()
        end)
    end
    local function GearChanged()
        gearDirty = true
        Soon()
    end
    ns.On("PLAYER_EQUIPMENT_CHANGED", GearChanged)
    ns.On("UPDATE_INVENTORY_DURABILITY", GearChanged)
    ns.On("UNIT_INVENTORY_CHANGED", function(unit) if unit == "player" then GearChanged() end end)
    ns.On("GET_ITEM_INFO_RECEIVED", function() if ns.gear.pending then GearChanged() end end)
    Soon()
end)
