local _, ns = ...

-- Reads every number the panel can show into one flat table, so buffs and gear changes can be worked out for any of them
-- by subtracting one reading from another. ns.state holds what isn't a number to compare: your level, form and weapons.
local api, data, formulas = ns.api, ns.data, ns.formulas

local state = {}
ns.state = state

local function TalentBonus(list, class, school)
    local total = 0
    for _, talent in ipairs(list[class] or {}) do
        if not talent.schools or (school and talent.schools[school]) then
            for rank = #talent.ranks, 1, -1 do
                if api.IsSpellKnown(talent.ranks[rank]) then
                    total = total + rank * talent.each
                    break
                end
            end
        end
    end
    return total
end

-- Talents only change when you spend a point or learn a rank, so their bonuses are worked out then and remembered.
local talents = {}
function ns.ReadTalents()
    local _, class = UnitClass("player")
    talents.meleeHit = TalentBonus(data.MELEE_HIT_TALENTS, class)
    talents.countedHit = TalentBonus(data.COUNTED_HIT_TALENTS, class)
    talents.critTaken = class == "ROGUE" and TalentBonus(data.CRIT_TAKEN_TALENTS, class) or 0
    talents.countedHolyCrit = TalentBonus(data.COUNTED_CRIT_TALENTS, class, data.HOLY)
    talents.spellHit, talents.spellCrit = {}, {}
    for school = 2, 7 do
        talents.spellHit[school] = TalentBonus(data.SPELL_HIT_TALENTS, class, school)
        talents.spellCrit[school] = TalentBonus(data.SPELL_CRIT_TALENTS, class, school)
    end
    state.offHandShare = 0.5 * (1 + TalentBonus(data.OFF_HAND_TALENTS, class) / 100)
    ns.known.ReadTalents()
    state.canDodge = api.IsSpellKnown(81) or class ~= nil and GetDodgeChance and GetDodgeChance() > 0
    state.canParry = api.IsSpellKnown(3127) or api.IsSpellKnown(18848) or api.IsSpellKnown(3124)
    state.canBlock = class == "WARRIOR" or class == "PALADIN" or class == "SHAMAN" or api.IsSpellKnown(107)
end

state.buffMana = {} -- mana every 5 seconds, by the spell that gives it

local function ReadAuras()
    wipe(state.buffMana)
    state.buffMp5, state.fireCrit, state.cat, state.bear = 0, 0, false, false
    api.ForEachAura("HELPFUL", function(aura, index)
        local id = aura.spellId
        if not id then return end
        -- The strength of some depends on who cast them, so it's read from the tooltip.
        local mana = data.MP5_BUFFS[id] or data.MP5_TOOLTIP_BUFFS[id] and data.MP5_TOOLTIP_BUFFS[id] * (api.AuraNumbers(index, "HELPFUL")[1] or 0)
        if mana then state.buffMana[id], state.buffMp5 = mana, state.buffMp5 + mana end
        if id == data.COMBUSTION then state.fireCrit = data.COMBUSTION_CRIT * math.max(1, aura.applications or 1) end
        if data.CAT_FORM[id] then state.cat = true end
        if data.BEAR_FORM[id] then state.bear = true end
    end)
end

local function RuneHit(school)
    if not state.discovery then return 0 end
    for slot = 11, 12 do
        local rune = api.GetRune(slot)
        if rune and data.RUNE_SPELL_HIT[rune] == school then return data.RUNE_SPELL_HIT_AMOUNT end
    end
    return 0
end

local function FeralRuneHit()
    if not (state.discovery and (state.cat or state.bear)) then return 0 end
    return (api.GetRune(11) == data.RUNE_FERAL_HIT or api.GetRune(12) == data.RUNE_FERAL_HIT) and data.RUNE_FERAL_HIT_AMOUNT
        or 0
end

local function Sum(base, positive, negative) return (base or 0) + (positive or 0) + (negative or 0) end

-- Where hit comes from, for its tooltip: talents and runes are known, buffs are measured, and the rest is gear.
state.hitFrom = {}
local function HitFrom(key, fromTalents, rune)
    local parts = state.hitFrom[key] or {}
    state.hitFrom[key] = parts
    parts.talents, parts.rune = fromTalents, rune
end

local lastSpirit, lastCasting = 0, 0

-- What follows from the numbers the game gives. Also used to work out what a buff gives (Data\Known.lua).
function ns.Derive(r)
    local level, boss = state.level, state.boss
    r.mainDamage = (r.mainLow + r.mainHigh) / 2
    r.mainDps = r.mainSpeed > 0 and r.mainDamage / r.mainSpeed or 0
    r.offDamage = (r.offLow + r.offHigh) / 2
    r.offDps = r.offSpeed > 0 and r.offDamage / r.offSpeed or 0
    for suffix, target in pairs({ Same = level, Boss = boss }) do
        r["abilityMiss" .. suffix] = formulas.Miss(r.mainSkill, target, r.hit, false)
        r["mainMiss" .. suffix] = formulas.Miss(r.mainSkill, target, r.hit, state.dual)
        r["offMiss" .. suffix] = state.dual and formulas.Miss(r.offSkill, target, r.hit, true) or 0
        r["dodged" .. suffix] = formulas.TargetDodge(r.mainSkill, target)
        r["glancing" .. suffix] = formulas.GlancingChance(r.mainSkill, level, target)
        r["offGlancing" .. suffix] = state.dual and formulas.GlancingChance(r.offSkill, level, target) or 0
        r["mainGlance" .. suffix] = formulas.GlancingDamage(r.mainSkill, target)
        r["offGlance" .. suffix] = state.dual and formulas.GlancingDamage(r.offSkill, target) or 0
        r["crit" .. suffix] = math.max(0, r.crit - formulas.CritPenalty(level, target))
        local swings = formulas.SwingTable(r.mainSkill, level, target, r.hit, r.crit, state.dual)
        r["critRoom" .. suffix] = swings.critRoom + formulas.CritPenalty(level, target)
        r["swingHit" .. suffix], r["swingCrit" .. suffix] = swings.hit, swings.crit
    end
    r.rangedDamage = (r.rangedLow + r.rangedHigh) / 2
    r.rangedDps = r.rangedSpeed > 0 and r.rangedDamage / r.rangedSpeed or 0
    r.rangedMissSame = state.ranged and formulas.Miss(r.rangedSkill, level, r.rhit, false) or 0
    r.rangedMissBoss = state.ranged and formulas.Miss(r.rangedSkill, boss, r.rhit, false) or 0
    r.spellPower, r.spellCrit, r.spellHit = math.huge, math.huge, math.huge
    for school = 2, 7 do
        local hit = r["shit" .. school]
        r["smissSame" .. school] = formulas.SpellMiss(level, level, hit)
        r["smissBoss" .. school] = formulas.SpellMiss(level, boss, hit)
        r.spellPower, r.spellCrit = math.min(r.spellPower, r["power" .. school]), math.min(r.spellCrit, r["scrit" .. school])
        r.spellHit = math.min(r.spellHit, hit)
    end
    r.spellMissSame, r.spellMissBoss = formulas.SpellMiss(level, level, r.spellHit), formulas.SpellMiss(level, boss, r.spellHit)
    r.mp5 = r.mp5Spirit + r.mp5Gear
    r.mp5Casting = r.mp5SpiritCasting + r.mp5Gear
    r.reductionSame = api.GetArmorReduction(r.armor, level) * 100
    r.reductionBoss = api.GetArmorReduction(r.armor, boss) * 100
    r.critReduced = formulas.CritReduced(r.defense, level) + talents.critTaken
    for suffix, attacker in pairs({ Same = level, Boss = boss }) do
        r["missed" .. suffix] = formulas.AttackerMiss(r.defense, attacker)
        r["dodge" .. suffix] = formulas.Avoid(r.dodge, level, attacker)
        r["parry" .. suffix] = formulas.Avoid(r.parry, level, attacker)
        r["block" .. suffix] = formulas.Avoid(r.block, level, attacker)
        r["avoid" .. suffix] = math.min(100, r["missed" .. suffix] + r["dodge" .. suffix] + r["parry" .. suffix])
        r["critTaken" .. suffix] = math.max(0, formulas.AttackerCrit(r.defense, attacker) - talents.critTaken)
        r["crushing" .. suffix] = formulas.Crushing(r.defense, level, attacker)
        r["effective" .. suffix] = r.health / math.max(0.25, 1 - r["reduction" .. suffix] / 100)
    end
    return r
end

function ns.Collect(r)
    local gear = ns.gear
    local level = UnitLevel("player")
    local boss = level + 3
    local _, class = UnitClass("player")
    if not talents.spellHit then ns.ReadTalents() end
    state.level, state.boss, state.class = level, boss, class
    state.leveling = level < ns.data.TOP_LEVEL -- raid bosses don't matter yet; "boss" is then just an enemy 3 levels up
    state.discovery = api.IsSeasonOfDiscovery()
    ReadAuras()

    -- Attributes
    r.health = UnitHealthMax("player") or 0
    state.hasMana = class ~= "WARRIOR" and class ~= "ROGUE"
    r.mana = state.hasMana and (UnitPowerMax("player", 0) or 0) or 0
    for index, key in ipairs({ "str", "agi", "sta", "int", "spi" }) do
        local _, effective = UnitStat("player", index)
        r[key] = effective or 0
    end
    r.armor = select(2, UnitArmor("player")) or 0
    r.speed = api.Number(function() return (select(2, GetUnitSpeed("player"))) end) / 7 * 100

    -- Melee
    r.ap = Sum(UnitAttackPower("player"))
    r.crit = api.Number(GetCritChance)
    local feralRune = FeralRuneHit()
    r.hit = api.Number(GetHitModifier) + talents.meleeHit + feralRune
    HitFrom("hit", talents.meleeHit + talents.countedHit, feralRune)
    local mainLow, mainHigh, offLow, offHigh, _, _, damageShare = UnitDamage("player")
    state.damageShare = damageShare and damageShare > 0 and damageShare or 1
    local mainSpeed, offSpeed = UnitAttackSpeed("player")
    state.dual = offSpeed ~= nil and offSpeed > 0
    state.shield = api.HasShield()
    r.mainLow, r.mainHigh, r.mainSpeed = mainLow or 0, mainHigh or 0, mainSpeed or 0
    r.offLow, r.offHigh, r.offSpeed = state.dual and offLow or 0, state.dual and offHigh or 0, state.dual and offSpeed or 0

    -- Weapon skill, one number per hand. In animal form the claws always count as fully trained.
    local mainBase, mainBonus, offBase, offBonus = UnitAttackBothHands("player")
    local feral = state.cat or state.bear
    r.mainSkill = feral and level * 5 or Sum(mainBase, mainBonus)
    r.offSkill = state.dual and Sum(offBase, offBonus) or 0
    state.mainType, state.offType = gear.slots[16] and gear.slots[16].subType, state.dual and gear.slots[17].subType or nil
    state.mainSubclass, state.offSubclass = gear.slots[16] and gear.slots[16].subclassID, state.dual and gear.slots[17].subclassID
    if feral then state.mainType = nil end

    -- Ranged. Relics sit in the same slot but don't shoot.
    local rangedSlot = gear.slots[18]
    state.ranged = rangedSlot and rangedSlot.itemID ~= nil and rangedSlot.classID == 2 or false
    local rangedSpeed, rangedLow, rangedHigh = UnitRangedDamage("player")
    if not state.ranged then rangedSpeed, rangedLow, rangedHigh = 0, 0, 0 end
    r.rap = state.ranged and Sum(UnitRangedAttackPower("player")) or 0
    r.rcrit = state.ranged and api.Number(GetRangedCritChance) or 0
    r.rhit = state.ranged and api.Number(GetHitModifier)
        + (rangedSlot.enchant == data.RANGED_HIT_SCOPE and data.RANGED_HIT_FROM_SCOPE or 0) or 0
    HitFrom("rhit", talents.countedHit, 0)
    r.rangedLow, r.rangedHigh, r.rangedSpeed = rangedLow or 0, rangedHigh or 0, rangedSpeed or 0
    r.rangedSkill = state.ranged and Sum(UnitRangedAttack("player")) or 0
    state.rangedType = state.ranged and rangedSlot.subType or nil

    -- Spells, by school. The general number is what every school gets.
    local spellHit, haste = api.Number(GetSpellHitModifier), GetHaste and api.Number(GetHaste) or 0
    r.haste = haste
    r.healing = api.Number(GetSpellBonusHealing)
    r.penetration = api.Number(GetSpellPenetration)
    local leastHit = math.huge
    for school = 2, 7 do
        local power = api.Number(GetSpellBonusDamage, school)
        local crit = api.Number(GetSpellCritChance, school) + talents.spellCrit[school]
        local rune = RuneHit(school)
        local hit = spellHit + talents.spellHit[school] + rune
        HitFrom("shit" .. school, talents.spellHit[school], rune)
        if hit < leastHit then
            leastHit = hit
            HitFrom("spellHit", talents.spellHit[school], rune)
        end
        if school == data.HOLY then
            -- Holy Power and Benediction should already be in the number: Holy then stands out above the other schools by as
            -- much. Whatever part of them doesn't show there is added.
            local bonus = talents.countedHolyCrit
            if gear.slots[16] and gear.slots[16].itemID == data.BENEDICTION then bonus = bonus + data.BENEDICTION_HOLY_CRIT end
            if bonus > 0 then
                local others = math.huge
                for other = 3, 7 do others = math.min(others, api.Number(GetSpellCritChance, other)) end
                crit = crit + math.max(0, bonus - math.max(0, api.Number(GetSpellCritChance, school) - others))
            end
        elseif school == data.FIRE then
            crit = crit + state.fireCrit
        elseif school == data.NATURE and class == "SHAMAN" and gear.CountWorn(data.TEN_STORMS) >= data.TEN_STORMS_NEED then
            crit = crit + data.TEN_STORMS_NATURE_CRIT
        end
        r["power" .. school], r["scrit" .. school], r["shit" .. school] = power, crit, hit
    end

    -- Mana every 5 seconds. The game's own numbers leave out what gear and buffs add.
    local spirit, casting = 0, 0
    if state.hasMana and GetManaRegen then spirit, casting = GetManaRegen() end
    spirit, casting = tonumber(spirit) or 0, tonumber(casting) or 0
    -- For a moment after a cast the game answers 0 here; the last real answer is the right one.
    if spirit < 0.1 then spirit = lastSpirit else lastSpirit = spirit end
    if casting < 0.1 and spirit < 0.1 then casting = lastCasting else lastCasting = casting end
    local oil = 0
    if GetWeaponEnchantInfo then
        local hasOil, _, _, oilID = GetWeaponEnchantInfo()
        oil = hasOil and data.MP5_ENCHANTS[oilID] or 0
    end
    r.mp5Gear = state.hasMana and gear.mp5 + oil + state.buffMp5 or 0
    r.mp5Spirit = spirit * 5
    r.mp5SpiritCasting = casting * 5

    -- Defense
    r.defense = Sum(UnitDefense("player"))
    r.dodge = state.canDodge and api.Number(GetDodgeChance) or 0
    r.parry = state.canParry and api.Number(GetParryChance) or 0
    r.block = state.canBlock and state.shield and api.Number(GetBlockChance) or 0
    r.blockValue = state.canBlock and state.shield and api.Number(GetShieldBlock) or 0

    -- Resistances
    for index, key in pairs({ [2] = "fire", [3] = "nature", [4] = "frost", [5] = "shadow", [6] = "arcane" }) do
        local _, total = UnitResistance("player", index)
        r[key] = total or 0
    end
    return ns.Derive(r)
end
