local _, ns = ...

-- Spell, enchant and item IDs the game doesn't add up for you. The talent, buff and set IDs were checked against
-- Extended Character Stats by BreakBB and contributors (MIT License, see CREDITS.md).
local data = {}
ns.data = data

data.TOP_LEVEL = 60
data.HOLY, data.FIRE, data.NATURE, data.FROST, data.SHADOW, data.ARCANE = 2, 3, 4, 5, 6, 7

-- Talents ----------------------------------------------------------------------------------------
-- Each rank's spell, lowest first. "each" is what one rank adds, in percent.
data.MELEE_HIT_TALENTS = {
    ROGUE = { { ranks = { 13705, 13832, 13843, 13844, 13845 }, each = 1 } }, -- Precision
    SHAMAN = { { ranks = { 16180, 16196, 16198 }, each = 1 } }, -- Nature's Guidance
}
-- Talents the game has already counted in the hit it reports. Only the tooltips need them, to tell them from gear.
data.COUNTED_HIT_TALENTS = {
    HUNTER = { { ranks = { 19290, 19294, 24283 }, each = 1 } }, -- Surefooted
    PALADIN = { { ranks = { 20189, 20192, 20193 }, each = 1 } }, -- Precision
}
data.SPELL_HIT_TALENTS = {
    MAGE = {
        { ranks = { 29438, 29439, 29440 }, each = 2, schools = { [3] = true, [5] = true } }, -- Elemental Precision
        { ranks = { 11222, 12839, 12840, 12841, 12842 }, each = 2, schools = { [7] = true } }, -- Arcane Focus
    },
    PRIEST = { { ranks = { 15260, 15327, 15328, 15329, 15330 }, each = 2, schools = { [6] = true } } }, -- Shadow Focus
    SHAMAN = { { ranks = { 16180, 16196, 16198 }, each = 1 } }, -- Nature's Guidance
}
data.SPELL_CRIT_TALENTS = {
    MAGE = {
        { ranks = { 15058, 15059, 15060 }, each = 1 }, -- Arcane Instability
        { ranks = { 11115, 11367, 11368 }, each = 2, schools = { [3] = true } }, -- Critical Mass
    },
    PRIEST = { { ranks = { 14889, 15008, 15009, 15010, 15011 }, each = 1, schools = { [2] = true } } }, -- Holy Specialization
    WARLOCK = { { ranks = { 18130, 18131, 18132, 18133, 18134 }, each = 1, schools = { [3] = true } } }, -- Devastation
}
-- These raise the crit of a whole school, so the game counts them in the school's own number.
data.COUNTED_CRIT_TALENTS = {
    PALADIN = { { ranks = { 5923, 5924, 5925, 5926, 25829 }, each = 1, schools = { [2] = true } } }, -- Holy Power
}

-- Sleight of Hand makes melee and ranged attacks against you less likely to crit.
data.CRIT_TAKEN_TALENTS = { ROGUE = { { ranks = { 30892, 30893 }, each = 1 } } }

-- Gear -------------------------------------------------------------------------------------------
data.BENEDICTION, data.BENEDICTION_HOLY_CRIT = 18608, 2
data.RANGED_HIT_SCOPE, data.RANGED_HIT_FROM_SCOPE = 2523, 3 -- Biznicks 247x128 Accurascope

-- Mana per 5 seconds from enchants and weapon oils, by enchantment ID.
data.MP5_ENCHANTS = {
    [2565] = 4, [2590] = 4, -- bracers; Zul'Gurub leg and head enchant
    [2715] = 4, -- Resilience of the Scourge
    [2624] = 4, [2625] = 8, [2629] = 12, -- Minor, Lesser and Brilliant Mana Oil
}

-- Set bonuses. need: pieces worn.
data.MP5_SETS = {
    { class = "DRUID", need = 2, mp5 = 4, items = { 19613, 19838, 19839, 19840, 19955 } }, -- Haruspex's Garb
    { class = "SHAMAN", need = 2, mp5 = 4, items = { 19609, 19828, 19829, 19830, 19956 } }, -- Augur's Regalia
    { class = "PALADIN", need = 2, mp5 = 4, items = { 19588, 19825, 19826, 19827, 19952 } }, -- Freethinker's Armor
    { need = 2, mp5 = 3, items = { 15045, 15046, 20296 } }, -- Green Dragon Mail
    { need = 3, mp5 = 12, items = { 19690, 19691, 19692 } }, -- Bloodsoul Embrace
}
data.TEN_STORMS = { 16943, 16944, 16945, 16946, 16947, 16948, 16949, 16950 }
data.TEN_STORMS_NEED, data.TEN_STORMS_NATURE_CRIT = 5, 3

-- Buffs ------------------------------------------------------------------------------------------
data.MP5_BUFFS = {
    [16609] = 10, [355366] = 10, -- Warchief's Blessing
    [18194] = 8, [24363] = 12, -- food and Mageblood Potion
    [25694] = 3, [25941] = 6, -- Well Fed
    [28824] = 28, [28795] = 28, [28804] = 24, -- tier 3 procs
}
-- Buffs whose size depends on the caster's rank and talents, so the number is read from the buff's own tooltip.
-- The value turns "every 2 seconds" into "every 5 seconds".
data.MP5_TOOLTIP_BUFFS = {
    [5677] = 2.5, [10491] = 2.5, [10493] = 2.5, [10494] = 2.5, [24853] = 2.5, -- Mana Spring Totem
    [19742] = 1, [19850] = 1, [19852] = 1, [19853] = 1, [19854] = 1, [25290] = 1, -- Blessing of Wisdom
    [25894] = 1, [25918] = 1, -- Greater Blessing of Wisdom
}
data.COMBUSTION, data.COMBUSTION_CRIT = 28682, 10

data.CAT_FORM = { [768] = true }
data.BEAR_FORM = { [5487] = true, [9634] = true }

-- Season of Discovery: the ring runes that add spell hit, by enchantment ID and school, and the feral one for melee.
data.RUNE_SPELL_HIT = { [7514] = 7, [7515] = 3, [7516] = 5, [7517] = 4, [7518] = 6, [7519] = 2 }
data.RUNE_SPELL_HIT_AMOUNT = 6
data.RUNE_FERAL_HIT, data.RUNE_FERAL_HIT_AMOUNT = 7520, 3

-- Buffs ------------------------------------------------------------------------------------------
-- Buffs and debuffs that never change a stat, by spell ID. They're passed over everywhere, as if you didn't have them.
data.NO_STATS = {
    [349981] = true, -- Supercharged Chronoboon Displacer
    [17670] = true, -- Argent Dawn Commission
    [436412] = true, -- Discoverer's Delight (Season of Discovery)
    [24755] = true, -- Trick or Treat
    [11196] = true, -- Recently Bandaged
    [6788] = true, -- Weakened Soul
    [25771] = true, -- Forbearance
    [26013] = true, -- Deserter
    [2479] = true, -- Honorless Target
    [130] = true, [1706] = true, -- Slow Fall, Levitate
    [131] = true, [7178] = true, [5697] = true, -- Water Breathing (spell, elixir), Unending Breath
    [546] = true, -- Water Walking
    [132] = true, [2970] = true, [11743] = true, -- Detect Lesser, normal and Greater Invisibility
    [20707] = true, [20762] = true, [20763] = true, [20764] = true, [20765] = true, -- Soulstone Resurrection
}

-- Slots ------------------------------------------------------------------------------------------
-- The game's own slot buttons, in the order the panel shows them.
data.SLOTS = {
    { id = 1, frame = "CharacterHeadSlot", side = "left" },
    { id = 2, frame = "CharacterNeckSlot", side = "left" },
    { id = 3, frame = "CharacterShoulderSlot", side = "left" },
    { id = 15, frame = "CharacterBackSlot", side = "left" },
    { id = 5, frame = "CharacterChestSlot", side = "left" },
    { id = 4, frame = "CharacterShirtSlot", side = "left", cosmetic = true },
    { id = 19, frame = "CharacterTabardSlot", side = "left", cosmetic = true },
    { id = 9, frame = "CharacterWristSlot", side = "left" },
    { id = 10, frame = "CharacterHandsSlot", side = "right" },
    { id = 6, frame = "CharacterWaistSlot", side = "right" },
    { id = 7, frame = "CharacterLegsSlot", side = "right" },
    { id = 8, frame = "CharacterFeetSlot", side = "right" },
    { id = 11, frame = "CharacterFinger0Slot", side = "right" },
    { id = 12, frame = "CharacterFinger1Slot", side = "right" },
    { id = 13, frame = "CharacterTrinket0Slot", side = "right" },
    { id = 14, frame = "CharacterTrinket1Slot", side = "right" },
    { id = 16, frame = "CharacterMainHandSlot", side = "bottom" },
    { id = 17, frame = "CharacterSecondaryHandSlot", side = "bottom" },
    { id = 18, frame = "CharacterRangedSlot", side = "bottom" },
    { id = 0, frame = "CharacterAmmoSlot", side = "bottom", cosmetic = true },
}
