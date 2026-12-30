local _, ns = ...

-- What a buff gives when Heroique hasn't seen it start or end, for the ones you logged in with. Its own amounts come from the
-- game's spell list (Data\BuffStats.lua). What follows from them, such as the crit Agility gives, is worked out with the
-- game's formulas from your stats as they are now: everything is taken off again and the difference is what the buff gives.
local api, data = ns.api, ns.data

local known = {}
ns.known = known

-- The list, by spell. Read once, when the first buff asks for it.
local byID
local function BuildList()
    byID = {}
    for effect, ids in pairs(data.KNOWN_BUFFS) do
        for id in ids:gmatch("%d+") do byID[tonumber(id)] = effect end
    end
    data.KNOWN_BUFFS = nil
end

local byName
local function SameName(name)
    if not byName then
        byName = {}
        for _, id in ipairs(data.WORLD_BUFFS) do
            local own = api.GetSpellName(id)
            if own then byName[own] = id end
        end
    end
    return name and byName[name]
end

-- { { kind, schools, share (true for "10% more"), amount, step, from, to } }, plus own and more for "*" and "?"
local parsed = {}
local function Parse(text)
    local effect = parsed[text]
    if effect then return effect end
    effect = { own = text:find("*", 1, true) ~= nil, more = text:find("?", 1, true) ~= nil }
    for kind, share, schools, amount, rest in text:gmatch("(%a+)(%%?)(%d*)=(%-?[%d.]+)(%S*)") do
        local step, from, to = rest:match("%+(%-?[%d.]+):(%d+):(%d+)")
        effect[#effect + 1] = { kind = kind, share = share ~= "", schools = tonumber(schools), amount = tonumber(amount),
            step = tonumber(step), from = tonumber(from), to = tonumber(to) }
    end
    parsed[text] = effect
    return effect
end

local NOTHING = {}

-- The numbers in the buff's own tooltip settle how strong it is: the caster's talents can raise a class's buff by up to half.
-- Season of Discovery changed many spells, so there only an amount the tooltip confirms counts.
local function Amount(part, own, numbers, strict)
    local amount = part.amount
    if part.step then
        amount = amount + part.step * math.max(0, math.min(UnitLevel("player"), part.to) - part.from)
    end
    local size = math.abs(amount)
    local least, best = part.step and size * 0.7 or size, nil
    for _, number in ipairs(numbers) do
        if math.abs(number - size) < 0.01 then return amount end
        if own and number >= least and number <= size * 1.5 and (not best or number < best) then best = number end
    end
    if best then return amount < 0 and -best or best end
    if strict then return nil end
    return amount
end

-- What's known about a buff: a list of { kind, schools, share, amount }, an empty one if it gives no stats, or nil.
-- index, filter: where it sits in the game's list, for its tooltip.
local seen = {}
function known.Look(key, id, name, stacks, index, filter)
    if seen[key] then return seen[key] end
    if not byID then BuildList() end
    local text = byID[data.SAME_BUFF[id] or id]
    if not text and id > data.LAST_KNOWN_SPELL then
        local same = SameName(name)
        text = same and byID[same]
        if not text then return nil end
    end
    local result, ready = {}, true
    if text then
        local effect = Parse(text)
        local strict = ns.state.discovery
        local numbers = (effect.own or strict) and api.AuraNumbers(index, filter) or NOTHING
        ready = not effect.own or #numbers > 0 -- without a tooltip yet, it's asked for again next time
        for _, part in ipairs(effect) do
            local amount = Amount(part, effect.own, numbers, strict)
            if amount then
                result[#result + 1] = { kind = part.kind, schools = part.schools, share = part.share, amount = amount * math.max(1, stacks) }
            else
                result.more = true
            end
        end
        result.more = result.more or effect.more
    end
    if ready then seen[key] = result end
    return result
end

-- The same for a stone or an oil. hand: which weapon it's on; only the main hand's mana oil is counted.
function known.Enchant(id, hand)
    local text = data.KNOWN_ENCHANTS[id]
    if not text then return nil end
    local key = "enchant" .. hand .. id
    if not seen[key] then
        local result = {}
        for index, part in ipairs(Parse(text)) do result[index] = part end
        local mana = hand == "main" and data.MP5_ENCHANTS[id]
        if mana then result[#result + 1] = { kind = "mp5", amount = mana } end
        seen[key] = result
    end
    return seen[key]
end

-- A class buff that's cast again can come from someone else, with other talents.
function known.Forget(active)
    for key in pairs(seen) do if not active[key] and not key:find("^enchant") then seen[key] = nil end end
end

-- The game's formulas ------------------------------------------------------------------------------
-- Agility for 1% crit and 1% dodge at level 1 and at 60, and Intellect for 1% spell crit: a fixed part and one for each level.
-- From the CMaNGOS classic server, like the list of buffs.
local AGILITY_CRIT = { WARRIOR = { 3.9, 20 }, PALADIN = { 4.6, 20 }, HUNTER = { 3.5, 53 }, ROGUE = { 2.2, 29 }, PRIEST = { 11, 20 },
    SHAMAN = { 4.6, 20 }, MAGE = { 12.9, 20 }, WARLOCK = { 8.4, 20 }, DRUID = { 4.6, 20 } }
local AGILITY_DODGE = { ROGUE = { 1.1, 14.5 }, HUNTER = { 1.8, 26.5 } }
local INTELLECT_CRIT = { PALADIN = { 14.77, 0.65 }, PRIEST = { 10.03, 0.82 }, SHAMAN = { 11.51, 0.8 }, MAGE = { 14.77, 0.65 },
    WARLOCK = { 11.3, 0.82 }, DRUID = { 12.41, 0.79 } }
local STRENGTH_ATTACK = { WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2 }
local AGILITY_ATTACK = { ROGUE = 1, HUNTER = 1 }
local SPIRIT_MANA = { PRIEST = 0.25, MAGE = 0.25 } -- every two seconds, for each point

local function ByLevel(pair, level) return pair[1] + (pair[2] - pair[1]) * (level - 1) / 59 end

local ATTRIBUTES = { "str", "agi", "sta", "int", "spi" }
local SCHOOLS = { { 1, "armor" }, { 4, "fire" }, { 8, "nature" }, { 16, "frost" }, { 32, "shadow" }, { 64, "arcane" } }
local function Has(schools, bit) return math.floor(schools / bit) % 2 == 1 end

-- What attributes, health and mana are multiplied by: your talents and every buff that adds a share.
local fromTalents = {}
local function ReadShareSpells(list)
    local highest = {} -- the lower ranks of a talent don't count as well
    for id, text in pairs(list) do
        if api.IsSpellKnown(id) then
            for _, part in ipairs(Parse(text)) do
                if math.abs(part.amount) > math.abs(highest[part.kind] or 0) then highest[part.kind] = part.amount end
            end
        end
    end
    for kind, amount in pairs(highest) do fromTalents[kind] = (fromTalents[kind] or 1) * (1 + amount / 100) end
end

function known.ReadTalents()
    wipe(fromTalents)
    ReadShareSpells(data.SHARE_TALENTS)
    ReadShareSpells(data.SHARE_RACIALS)
end

local share = {}
local function ReadShares(effects)
    wipe(share)
    for key, value in pairs(fromTalents) do share[key] = value end
    for _, effect in pairs(effects) do
        for _, part in ipairs(effect) do
            if part.share then
                if part.kind == "all" then
                    for _, key in ipairs(ATTRIBUTES) do share[key] = (share[key] or 1) * (1 + part.amount / 100) end
                elseif part.kind ~= "res" and part.kind ~= "dmg" then
                    share[part.kind] = (share[part.kind] or 1) * (1 + part.amount / 100)
                end
            elseif part.kind == "haste" then
                share.haste = (share.haste or 1) * (1 + part.amount / 100)
            elseif part.kind == "rhaste" then
                share.rhaste = (share.rhaste or 1) * (1 + part.amount / 100)
            end
        end
    end
end

-- Taking things off a copy of your stats. Each function also takes off what follows from it.
local function AttackPower(r, amount)
    r.ap = r.ap - amount
    -- 14 attack power are one damage a second, at the weapon's own speed.
    local more = (ns.state.damageShare or 1) * amount / 14 * (share.haste or 1)
    r.mainLow, r.mainHigh = r.mainLow - more * r.mainSpeed, r.mainHigh - more * r.mainSpeed
    if ns.state.dual then
        more = more * ns.state.offHandShare
        r.offLow, r.offHigh = r.offLow - more * r.offSpeed, r.offHigh - more * r.offSpeed
    end
end

local function RangedPower(r, amount)
    if not ns.state.ranged then return end
    r.rap = r.rap - amount
    local more = amount / 14 * (share.rhaste or 1) * r.rangedSpeed
    r.rangedLow, r.rangedHigh = r.rangedLow - more, r.rangedHigh - more
end

local function SpellCrit(r, amount, schools)
    for school = 2, 7 do
        if Has(schools, 2 ^ (school - 1)) then r["scrit" .. school] = r["scrit" .. school] - amount end
    end
end

local function Armor(r, amount) r.armor = r.armor - amount end

local function Dodge(r, amount) if ns.state.canDodge then r.dodge = r.dodge - amount end end

local take = {}
function take.str(r, amount)
    local class = ns.state.class
    r.str = r.str - amount
    AttackPower(r, amount * (STRENGTH_ATTACK[class] or 1) * (share.ap or 1))
    if ns.state.shield and ns.state.canBlock then r.blockValue = r.blockValue - amount / 20 end
end
function take.agi(r, amount)
    local class, level = ns.state.class, ns.state.level
    r.agi = r.agi - amount
    Armor(r, amount * 2)
    if AGILITY_ATTACK[class] or class == "DRUID" and ns.state.cat then AttackPower(r, amount * (share.ap or 1)) end
    RangedPower(r, amount * (class == "HUNTER" and 2 or 1))
    local rate = AGILITY_CRIT[class]
    if rate then
        local crit = amount / ByLevel(rate, level)
        r.crit = r.crit - crit
        if ns.state.ranged then r.rcrit = r.rcrit - crit end
        Dodge(r, amount / ByLevel(AGILITY_DODGE[class] or rate, level))
    end
end
function take.sta(r, amount)
    r.sta = r.sta - amount
    r.health = r.health - amount * 10 * (share.hp or 1)
end
take["int"] = function(r, amount)
    r.int = r.int - amount
    if ns.state.hasMana then r.mana = r.mana - amount * 15 * (share.mana or 1) end
    local rate = INTELLECT_CRIT[ns.state.class]
    if rate then SpellCrit(r, amount / (rate[1] + rate[2] * ns.state.level), 126) end
end
function take.spi(r, amount)
    r.spi = r.spi - amount
    if not ns.state.hasMana or r.mp5Spirit <= 0 then return end
    local less = amount * (SPIRIT_MANA[ns.state.class] or 0.2) / 2 * 5
    local whileCasting = r.mp5SpiritCasting / r.mp5Spirit
    r.mp5Spirit = r.mp5Spirit - less
    r.mp5SpiritCasting = r.mp5SpiritCasting - less * whileCasting
end
function take.mp5(r, amount) if ns.state.hasMana then r.mp5Gear = r.mp5Gear - amount end end
function take.hp(r, amount) r.health = r.health - amount end
function take.mana(r, amount) if ns.state.hasMana then r.mana = r.mana - amount end end
function take.ap(r, amount) AttackPower(r, amount * (share.ap or 1)) end
take.rap = RangedPower
function take.mcrit(r, amount) r.crit = r.crit - amount end
function take.crit(r, amount)
    r.crit = r.crit - amount
    if ns.state.ranged then r.rcrit = r.rcrit - amount end
end
take.scrit = SpellCrit
function take.hit(r, amount)
    r.hit = r.hit - amount
    if ns.state.ranged then r.rhit = r.rhit - amount end
end
function take.shit(r, amount) for school = 2, 7 do r["shit" .. school] = r["shit" .. school] - amount end end
function take.heal(r, amount) r.healing = r.healing - amount end
function take.dmg(r, amount, schools)
    for school = 2, 7 do
        if Has(schools, 2 ^ (school - 1)) then r["power" .. school] = r["power" .. school] - amount end
    end
    if Has(schools, 1) then
        local more = amount * (ns.state.damageShare or 1)
        r.mainLow, r.mainHigh = r.mainLow - more, r.mainHigh - more
        if ns.state.dual then
            more = more * ns.state.offHandShare
            r.offLow, r.offHigh = r.offLow - more, r.offHigh - more
        end
        if ns.state.ranged then r.rangedLow, r.rangedHigh = r.rangedLow - amount, r.rangedHigh - amount end
    end
end
-- A stone on one weapon.
function take.weapon(r, amount, _, hand)
    local low, high = hand .. "Low", hand .. "High"
    amount = amount * (ns.state.damageShare or 1) * (hand == "off" and ns.state.offHandShare or 1)
    r[low], r[high] = r[low] - amount, r[high] - amount
end
function take.res(r, amount, schools)
    for _, school in ipairs(SCHOOLS) do
        if Has(schools, school[1]) then r[school[2]] = r[school[2]] - amount end
    end
end
function take.dodge(r, amount) Dodge(r, amount) end
function take.parry(r, amount) if ns.state.canParry then r.parry = r.parry - amount end end
function take.block(r, amount) if ns.state.canBlock and ns.state.shield then r.block = r.block - amount end end
function take.bv(r, amount) if ns.state.canBlock and ns.state.shield then r.blockValue = r.blockValue - amount end end
function take.defense(r, amount)
    r.defense = r.defense - amount
    take.dodge(r, amount * 0.04)
    take.parry(r, amount * 0.04)
    take.block(r, amount * 0.04)
end
function take.haste(r, amount)
    r.mainSpeed, r.offSpeed = r.mainSpeed * (1 + amount / 100), r.offSpeed * (1 + amount / 100)
end
function take.rhaste(r, amount) r.rangedSpeed = r.rangedSpeed * (1 + amount / 100) end

-- The highest of the buffs that don't add up, for each kind.
local function Highest(effects, kind, bit)
    local most, holder = 0, nil
    for key, effect in pairs(effects) do
        for _, part in ipairs(effect) do
            if part.kind == kind and (not bit or Has(part.schools, bit)) and (part.amount > most or part.amount == most and holder and key < holder) then
                most, holder = part.amount, key
            end
        end
    end
    return most, holder
end

local function Part(r, now, key, part, effects)
    local kind, amount = part.kind, part.amount
    if part.share then
        local rest = 1 - 1 / (1 + amount / 100)
        if amount <= -100 then return end
        if kind == "all" then
            for _, attribute in ipairs(ATTRIBUTES) do take[attribute](r, now[attribute] * rest) end
        elseif kind == "hp" then r.health = r.health - now.health * rest
        elseif kind == "ap" then AttackPower(r, now.ap * rest)
        elseif kind == "mana" then take.mana(r, now.mana * rest)
        elseif kind == "dmg" then
            for _, side in ipairs({ "mainLow", "mainHigh", "offLow", "offHigh", "rangedLow", "rangedHigh" }) do r[side] = r[side] - now[side] * rest end
        elseif kind == "res" then
            for _, school in ipairs(SCHOOLS) do
                if Has(part.schools, school[1]) then r[school[2]] = r[school[2]] - now[school[2]] * rest end
            end
        else take[kind](r, now[kind] * rest) end
    elseif kind == "all" then
        for _, attribute in ipairs(ATTRIBUTES) do take[attribute](r, amount * (share[attribute] or 1)) end
    elseif kind == "best" then
        for _, school in ipairs(SCHOOLS) do
            if Has(part.schools, school[1]) and select(2, Highest(effects, "best", school[1])) == key then
                r[school[2]] = r[school[2]] - amount
            end
        end
    elseif kind == "speed" then
        if amount < 0 or select(2, Highest(effects, "speed")) == key then r.speed = r.speed - amount end
    elseif share[kind] and kind ~= "ap" and kind ~= "haste" and kind ~= "rhaste" and kind ~= "hp" and kind ~= "mana" then
        take[kind](r, amount * share[kind])
    else
        take[kind](r, amount, part.schools, key:match("^off") or "main")
    end
end

-- For those of effects (by key, from Look and Enchant) that Wanted(key) says yes to, what each gives to every stat in reading:
-- { [key] = { [stat] = amount } }. They're taken off one after another, the ones that raise others by a share first. That way
-- a buff shows the amount in its own tooltip, and together they come to exactly what you'd lose without them.
local left, earlier, order = {}, {}, {}
local function IsShare(part) return part.share or part.kind == "haste" or part.kind == "rhaste" end

local function TakeShare(part)
    local by = 1 + part.amount / 100
    if part.kind == "all" then
        for _, key in ipairs(ATTRIBUTES) do share[key] = share[key] and share[key] / by end
    elseif share[part.kind] then
        share[part.kind] = share[part.kind] / by
    end
end

function known.Work(effects, reading, Wanted)
    ReadShares(effects)
    local results = {}
    wipe(order)
    for key in pairs(effects) do
        if Wanted(key) then results[key], order[#order + 1] = {}, key end
    end
    table.sort(order)
    for stat, value in pairs(reading) do left[stat], earlier[stat] = value, value end
    for _, shares in ipairs({ true, false }) do
        for _, key in ipairs(order) do
            local any = false
            for _, part in ipairs(effects[key]) do
                if (IsShare(part) and true or false) == shares then
                    any = true
                    Part(left, earlier, key, part, effects)
                    if shares and part.amount > -100 then TakeShare(part) end
                end
            end
            if any then
                ns.Derive(left)
                local result = results[key]
                for stat in pairs(reading) do
                    local amount = earlier[stat] - left[stat]
                    if amount == amount and math.abs(amount) < math.huge and math.abs(amount) >= 0.005 then
                        result[stat] = (result[stat] or 0) + amount
                    end
                    earlier[stat] = left[stat]
                end
            end
        end
    end
    return results
end
