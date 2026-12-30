local _, ns = ...

-- Classic Era combat math as plain functions: numbers in, numbers out, nothing read from the game. Percentages are 0 to
-- 100. The melee table follows the community's attack table research (github.com/magey/classic-warrior/wiki/Attack-table).
local math_max, math_min = math.max, math.min

local formulas = {}
ns.formulas = formulas

local function Clamp(value, low, high) return math_max(low, math_min(high, value)) end
formulas.Clamp = Clamp

-- Your melee and ranged attacks ------------------------------------------------------------------
-- skill: your skill with the weapon. A target's defense is five times its level.
function formulas.BaseMiss(skill, targetLevel)
    local gap = targetLevel * 5 - skill
    return math_max(0, gap > 10 and 5 + gap * 0.2 or 5 + gap * 0.1)
end

-- More than 10 skill behind (a level 63 boss at 300 skill), the first 1% of hit from gear does nothing.
function formulas.IgnoredHit(skill, targetLevel)
    return Clamp((targetLevel * 5 - skill - 10) * 0.2, 0, 1)
end

-- The hit from gear and talents it takes to never miss. dualWield adds the 19% white swings suffer with two weapons.
function formulas.HitNeeded(skill, targetLevel, dualWield)
    return formulas.BaseMiss(skill, targetLevel) + formulas.IgnoredHit(skill, targetLevel) + (dualWield and 19 or 0)
end

function formulas.Miss(skill, targetLevel, hit, dualWield)
    local useful = math_max(0, hit - formulas.IgnoredHit(skill, targetLevel))
    return Clamp(formulas.BaseMiss(skill, targetLevel) + (dualWield and 19 or 0) - useful, 0, 100)
end

function formulas.TargetDodge(skill, targetLevel)
    return math_max(0, 5 + (targetLevel * 5 - skill) * 0.1)
end

-- Weapon skill above five times your own level doesn't make glancing blows rarer, only stronger.
function formulas.GlancingChance(skill, playerLevel, targetLevel)
    return Clamp(10 + (targetLevel * 5 - math_min(skill, playerLevel * 5)) * 2, 0, 100)
end

-- The share of a normal hit a glancing blow does on average.
function formulas.GlancingDamage(skill, targetLevel)
    local gap = targetLevel * 5 - skill
    local low = Clamp(1.3 - 0.05 * gap, 0.01, 0.91)
    local high = Clamp(1.2 - 0.03 * gap, 0.2, 0.99)
    return (low + high) / 2 * 100
end

-- What a target above your level takes off your crit chance.
function formulas.CritPenalty(playerLevel, targetLevel)
    local levels = math_max(0, targetLevel - playerLevel)
    return levels + (levels >= 3 and 1.8 or 0)
end

-- Where white swings land. One roll decides everything, so crits only get the room the others leave.
function formulas.SwingTable(skill, playerLevel, targetLevel, hit, crit, dualWield)
    local result = { miss = formulas.Miss(skill, targetLevel, hit, dualWield) }
    local room = 100 - result.miss
    result.dodge = math_min(room, formulas.TargetDodge(skill, targetLevel))
    room = room - result.dodge
    result.glancing = math_min(room, formulas.GlancingChance(skill, playerLevel, targetLevel))
    room = room - result.glancing
    result.critRoom = room
    result.crit = Clamp(crit - formulas.CritPenalty(playerLevel, targetLevel), 0, room)
    result.hit = room - result.crit
    return result
end

-- Spells -----------------------------------------------------------------------------------------
function formulas.SpellBaseMiss(playerLevel, targetLevel)
    local levels = targetLevel - playerLevel
    if levels <= 2 then return math_max(1, 4 + levels) end
    return 6 + 11 * (levels - 2)
end

-- 1% always remains.
function formulas.SpellHitNeeded(playerLevel, targetLevel)
    return math_max(0, formulas.SpellBaseMiss(playerLevel, targetLevel) - 1)
end

function formulas.SpellMiss(playerLevel, targetLevel, hit)
    return Clamp(formulas.SpellBaseMiss(playerLevel, targetLevel) - hit, 1, 99)
end

-- Attacks against you ----------------------------------------------------------------------------
-- The character sheet counts dodge, parry and block against your own level. Each level above it takes 0.2% off each.
function formulas.Avoid(sheetChance, playerLevel, attackerLevel)
    if sheetChance <= 0 then return 0 end
    return math_max(0, sheetChance - (attackerLevel - playerLevel) * 0.2)
end

function formulas.AttackerMiss(defense, attackerLevel)
    return Clamp(5 + (defense - attackerLevel * 5) * 0.04, 0, 100)
end

-- What defense above five times your own level takes off everyone's chance to crit you.
function formulas.CritReduced(defense, playerLevel) return math_max(0, (defense - playerLevel * 5) * 0.04) end

function formulas.AttackerCrit(defense, attackerLevel)
    return Clamp(5 - (defense - attackerLevel * 5) * 0.04, 0, 100)
end

function formulas.DefenseToStopCrits(attackerLevel) return attackerLevel * 5 + 125 end

-- Creatures three or more levels above you can land crushing blows. Defense over your level's cap doesn't help.
function formulas.Crushing(defense, playerLevel, attackerLevel)
    if attackerLevel - playerLevel < 3 then return 0 end
    return math_max(0, (attackerLevel * 5 - math_min(defense, playerLevel * 5)) * 2 - 15)
end
