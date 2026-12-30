local _, ns = ...

-- What crafted reagents are made from, so a recipe can tell you where a reagent you're short of comes from. Only one step back:
-- a tube takes bars, and where bars come from is Smelting's business. Reagents you gather or loot aren't here, and neither are
-- leather made from smaller leather and essences turned into others.
--
-- [the reagent] = { how many one craft makes, what it takes, how many of it, ... }. All by item ID. The numbers come from
-- AtlasLootClassic (GPL v2, see CREDITS.md) and were checked against the CMaNGOS Classic database. When the profession you have
-- open can make the reagent itself, the game's own word on it is used instead (see Panels\Professions.lua).
ns.MATERIALS = {
    -- Alchemy
    [118] = { 1, 2447, 1, 765, 1, 3371, 1 }, -- Minor Healing Potion: Peacebloom, Silverleaf, Empty Vial
    [929] = { 1, 2453, 1, 2450, 1, 3372, 1 }, -- Healing Potion: Bruiseweed, Briarthorn, Leaded Vial
    [2457] = { 1, 2452, 1, 765, 1, 3371, 1 }, -- Elixir of Minor Agility: Swiftthistle, Silverleaf, Empty Vial
    [2459] = { 1, 2452, 1, 2450, 1, 3371, 1 }, -- Swiftness Potion: Swiftthistle, Briarthorn, Empty Vial
    [3383] = { 1, 785, 1, 2450, 2, 3371, 1 }, -- Elixir of Wisdom: Mageroyal, Briarthorn, Empty Vial
    [3389] = { 1, 3355, 1, 3820, 1, 3372, 1 }, -- Elixir of Defense: Wild Steelbloom, Stranglekelp, Leaded Vial
    [3390] = { 1, 3355, 1, 2452, 1, 3372, 1 }, -- Elixir of Lesser Agility: Wild Steelbloom, Swiftthistle, Leaded Vial
    [3391] = { 1, 2449, 1, 3356, 1, 3372, 1 }, -- Elixir of Ogre's Strength: Earthroot, Kingsblood, Leaded Vial
    [3823] = { 1, 3818, 1, 3355, 1, 3372, 1 }, -- Lesser Invisibility Potion: Fadeleaf, Wild Steelbloom, Leaded Vial
    [3824] = { 1, 3818, 4, 3369, 4, 3372, 1 }, -- Shadow Oil: Fadeleaf, Grave Moss, Leaded Vial
    [3827] = { 1, 3820, 1, 3356, 1, 3372, 1 }, -- Mana Potion: Stranglekelp, Kingsblood, Leaded Vial
    [3829] = { 1, 3358, 4, 3819, 2, 3372, 1 }, -- Frost Oil: Khadgar's Whisker, Wintersbite, Leaded Vial
    [5633] = { 1, 5637, 1, 3356, 1, 3372, 1 }, -- Great Rage Potion: Large Fang, Kingsblood, Leaded Vial
    [6048] = { 1, 3369, 1, 3356, 1, 3372, 1 }, -- Shadow Protection Potion: Grave Moss, Kingsblood, Leaded Vial
    [6370] = { 1, 6358, 2, 3371, 1 }, -- Blackmouth Oil: Oily Blackmouth, Empty Vial
    [6371] = { 1, 6359, 2, 3371, 1 }, -- Fire Oil: Firefin Snapper, Empty Vial
    [8949] = { 1, 3820, 1, 3821, 1, 3372, 1 }, -- Elixir of Agility: Stranglekelp, Goldthorn, Leaded Vial
    [8951] = { 1, 3355, 1, 3821, 1, 3372, 1 }, -- Elixir of Greater Defense: Wild Steelbloom, Goldthorn, Leaded Vial
    [9061] = { 1, 4625, 1, 9260, 1, 3372, 1 }, -- Goblin Rocket Fuel: Firebloom, Volatile Rum, Leaded Vial
    [9210] = { 1, 8845, 2, 4342, 1, 8925, 1 }, -- Ghost Dye: Ghost Mushroom, Purple Dye, Crystal Vial
    [9224] = { 1, 8846, 1, 8845, 1, 8925, 1 }, -- Elixir of Demonslaying: Gromsblood, Ghost Mushroom, Crystal Vial
    [10592] = { 1, 3821, 1, 3818, 1, 3372, 1 }, -- Catseye Elixir: Goldthorn, Fadeleaf, Leaded Vial
    [12360] = { 1, 12359, 1, 12363, 1 }, -- Arcanite Bar: Thorium Bar, Arcane Crystal
    [13423] = { 1, 13422, 1, 3372, 1 }, -- Stonescale Oil: Stonescale Eel, Leaded Vial
    [13510] = { 1, 8846, 30, 13423, 10, 13468, 1, 8925, 1 }, -- Flask of the Titans: Gromsblood, Stonescale Oil, Black Lotus, Crystal Vial
    [13512] = { 1, 13463, 30, 13465, 10, 13468, 1, 8925, 1 }, -- Flask of Supreme Power: Dreamfoil, Mountain Silversage, Black Lotus, Crystal Vial
    [17967] = { 1, 15410, 1 }, -- Refined Scale of Onyxia: Scale of Onyxia
    -- Blacksmithing
    [3470] = { 1, 2835, 2 }, -- Rough Grinding Stone: Rough Stone
    [3478] = { 1, 2836, 2 }, -- Coarse Grinding Stone: Coarse Stone
    [3486] = { 1, 2838, 3 }, -- Heavy Grinding Stone: Heavy Stone
    [6338] = { 1, 2842, 1, 3470, 2 }, -- Silver Rod: Silver Bar, Rough Grinding Stone
    [7071] = { 2, 3575, 1 }, -- Iron Buckle: Iron Bar
    [7966] = { 1, 7912, 4 }, -- Solid Grinding Stone: Solid Stone
    [9060] = { 1, 3860, 5, 3577, 1, 6037, 1 }, -- Inlaid Mithril Cylinder: Mithril Bar, Gold Bar, Truesilver Bar
    [11128] = { 1, 3577, 1, 3478, 2 }, -- Golden Rod: Gold Bar, Coarse Grinding Stone
    [11144] = { 1, 6037, 1, 3486, 1 }, -- Truesilver Rod: Truesilver Bar, Heavy Grinding Stone
    [12644] = { 1, 12365, 4 }, -- Dense Grinding Stone: Dense Stone
    [16206] = { 1, 12360, 3, 12644, 1 }, -- Arcanite Rod: Arcanite Bar, Dense Grinding Stone
    -- Enchanting
    [12655] = { 1, 12359, 1, 11176, 3 }, -- Enchanted Thorium Bar: Thorium Bar, Dream Dust
    [12810] = { 1, 8170, 1, 16202, 1 }, -- Enchanted Leather: Rugged Leather, Lesser Eternal Essence
    -- Engineering
    [4357] = { 1, 2835, 1 }, -- Rough Blasting Powder: Rough Stone
    [4359] = { 1, 2840, 1 }, -- Handful of Copper Bolts: Copper Bar
    [4361] = { 1, 2840, 2, 2880, 1 }, -- Copper Tube: Copper Bar, Weak Flux
    [4363] = { 1, 4359, 2, 2840, 1, 2589, 2 }, -- Copper Modulator: Handful of Copper Bolts, Copper Bar, Linen Cloth
    [4364] = { 1, 2836, 1 }, -- Coarse Blasting Powder: Coarse Stone
    [4368] = { 1, 2318, 6, 818, 2 }, -- Flying Tiger Goggles: Light Leather, Tigerseye
    [4371] = { 1, 2841, 2, 2880, 1 }, -- Bronze Tube: Bronze Bar, Weak Flux
    [4375] = { 1, 2841, 2, 2592, 1 }, -- Whirring Bronze Gizmo: Bronze Bar, Wool Cloth
    [4377] = { 1, 2838, 1 }, -- Heavy Blasting Powder: Heavy Stone
    [4382] = { 1, 2841, 2, 2319, 1, 2592, 1 }, -- Bronze Framework: Bronze Bar, Medium Leather, Wool Cloth
    [4385] = { 1, 2319, 4, 1206, 2, 4368, 1 }, -- Green Tinted Goggles: Medium Leather, Moss Agate, Flying Tiger Goggles
    [4387] = { 1, 3575, 2 }, -- Iron Strut: Iron Bar
    [4389] = { 1, 3575, 1, 10558, 1 }, -- Gyrochronatom: Iron Bar, Gold Power Core
    [4394] = { 2, 3575, 3, 4377, 3, 4404, 1 }, -- Big Iron Bomb: Iron Bar, Heavy Blasting Powder, Silver Contact
    [4404] = { 5, 2842, 1 }, -- Silver Contact: Silver Bar
    [4407] = { 1, 4371, 1, 1529, 1, 3864, 1 }, -- Accurate Scope: Bronze Tube, Jade, Citrine
    [10500] = { 1, 4385, 1, 3864, 2, 7068, 2, 4234, 4 }, -- Fire Goggles: Green Tinted Goggles, Citrine, Elemental Fire, Heavy Leather
    [10502] = { 1, 4304, 4, 7910, 2 }, -- Spellpower Goggles Xtreme: Thick Leather, Star Ruby
    [10505] = { 1, 7912, 2 }, -- Solid Blasting Powder: Solid Stone
    [10507] = { 2, 10505, 1, 4306, 1 }, -- Solid Dynamite: Solid Blasting Powder, Silk Cloth
    [10543] = { 1, 3860, 8, 3864, 1, 7068, 4 }, -- Goblin Construction Helmet: Mithril Bar, Citrine, Elemental Fire
    [10546] = { 1, 10559, 1, 7909, 2, 4304, 2 }, -- Deadly Scope: Mithril Tube, Aquamarine, Thick Leather
    [10558] = { 3, 3577, 1 }, -- Gold Power Core: Gold Bar
    [10559] = { 1, 3860, 3 }, -- Mithril Tube: Mithril Bar
    [10560] = { 1, 3860, 1, 4338, 1, 10505, 1 }, -- Unstable Trigger: Mithril Bar, Mageweave Cloth, Solid Blasting Powder
    [10561] = { 1, 3860, 3 }, -- Mithril Casing: Mithril Bar
    [10576] = { 1, 3860, 14, 7077, 4, 6037, 4, 9060, 2, 9061, 2, 7910, 2 }, -- Mithril Mechanical Dragonling: Mithril Bar, Heart of Fire, Truesilver Bar, Inlaid Mithril Cylinder, Goblin Rocket Fuel, Star Ruby
    [10577] = { 1, 10559, 2, 3860, 4, 10505, 5, 10558, 1, 7068, 1 }, -- Goblin Mortar: Mithril Tube, Mithril Bar, Solid Blasting Powder, Gold Power Core, Elemental Fire
    [10586] = { 2, 10561, 1, 9061, 1, 10507, 6, 10560, 1 }, -- The Big One: Mithril Casing, Goblin Rocket Fuel, Solid Dynamite, Unstable Trigger
    [15992] = { 1, 12365, 2 }, -- Dense Blasting Powder: Dense Stone
    [15994] = { 1, 12359, 3, 14047, 1 }, -- Thorium Widget: Thorium Bar, Runecloth
    [16000] = { 1, 12359, 6 }, -- Thorium Tube: Thorium Bar
    [16006] = { 1, 12360, 1, 14227, 1 }, -- Delicate Arcanite Converter: Arcanite Bar, Ironweb Spider Silk
    [18631] = { 1, 6037, 2, 7067, 2, 7069, 1 }, -- Truesilver Transformer: Truesilver Bar, Elemental Earth, Elemental Air
    -- Leatherworking
    [2312] = { 1, 4231, 1, 2318, 4, 2320, 2 }, -- Fine Leather Gloves: Cured Light Hide, Light Leather, Coarse Thread
    [4231] = { 1, 783, 1, 4289, 1 }, -- Cured Light Hide: Light Hide, Salt
    [4233] = { 1, 4232, 1, 4289, 1 }, -- Cured Medium Hide: Medium Hide, Salt
    [4236] = { 1, 4235, 1, 4289, 3 }, -- Cured Heavy Hide: Heavy Hide, Salt
    [4243] = { 1, 4231, 3, 2318, 6, 2320, 4 }, -- Fine Leather Tunic: Cured Light Hide, Light Leather, Coarse Thread
    [4246] = { 1, 2318, 6, 2320, 2 }, -- Fine Leather Belt: Light Leather, Coarse Thread
    [4255] = { 1, 4234, 9, 2605, 2, 2321, 4 }, -- Green Leather Armor: Heavy Leather, Green Dye, Fine Thread
    [5966] = { 1, 4234, 4, 4236, 1, 4291, 1 }, -- Guardian Gloves: Heavy Leather, Cured Heavy Hide, Silken Thread
    [7387] = { 1, 4234, 10, 4305, 2, 2325, 2, 7071, 1 }, -- Dusky Belt: Heavy Leather, Bolt of Silk Cloth, Black Dye, Iron Buckle
    [8172] = { 1, 8169, 1, 8150, 1 }, -- Cured Thick Hide: Thick Hide, Deeprock Salt
    [15407] = { 1, 8171, 1, 15409, 1 }, -- Cured Rugged Hide: Rugged Hide, Refined Deeprock Salt
    [15409] = { 1, 8150, 1 }, -- Refined Deeprock Salt: Deeprock Salt
    -- Smelting
    [2841] = { 2, 2840, 1, 3576, 1 }, -- Bronze Bar: Copper Bar, Tin Bar
    [3859] = { 1, 3575, 1, 3857, 1 }, -- Steel Bar: Iron Bar, Coal
    -- Tailoring
    [2996] = { 1, 2589, 2 }, -- Bolt of Linen Cloth: Linen Cloth
    [2997] = { 1, 2592, 3 }, -- Bolt of Woolen Cloth: Wool Cloth
    [4305] = { 1, 4306, 4 }, -- Bolt of Silk Cloth: Silk Cloth
    [4339] = { 1, 4338, 5 }, -- Bolt of Mageweave: Mageweave Cloth
    [10026] = { 1, 4339, 3, 8343, 2, 4304, 2 }, -- Black Mageweave Boots: Bolt of Mageweave, Heavy Silken Thread, Thick Leather
    [14044] = { 1, 14048, 5, 7078, 1, 14341, 1 }, -- Cindercloth Cloak: Bolt of Runecloth, Essence of Fire, Rune Thread
    [14048] = { 1, 14047, 5 }, -- Bolt of Runecloth: Runecloth
    [14342] = { 1, 14256, 2 }, -- Mooncloth: Felcloth
}

-- Gathered or looted far more often than made, so nothing is said about these even when a profession has a recipe for them:
-- leather, essences and other elemental goods, and the bars that alchemists can turn into others.
ns.GATHERED = {
    [2318] = true, [2319] = true, [4234] = true, [4304] = true, [8170] = true,
    [7068] = true, [7076] = true, [7078] = true, [7080] = true, [7082] = true, [12803] = true, [12808] = true,
    [3577] = true, [6037] = true,
}

-- What Enchanting makes that you can hold: [the recipe's spell] = the item. The game has no chat link for such a recipe, only for
-- the item. The numbers come from AtlasLootClassic too and were checked against the CMaNGOS Classic database.
ns.ENCHANTED_GOODS = {
    [7421] = 6218, [7795] = 6339, [13628] = 11130, [13702] = 11145, [20051] = 16207, -- rods
    [14293] = 11287, [14807] = 11288, [14809] = 11289, [14810] = 11290, -- wands
    [25124] = 20744, [25125] = 20745, [25126] = 20746, [25127] = 20747, [25128] = 20750, [25129] = 20749, [25130] = 20748, -- oils
    [15596] = 11811, -- Smoking Heart of the Mountain
    [17180] = 12655, [17181] = 12810, -- Enchanted Thorium, Enchanted Leather
    [22434] = 17968, -- Charged Scale of Onyxia
}
