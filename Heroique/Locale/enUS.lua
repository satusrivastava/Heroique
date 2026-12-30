local _, ns = ...

-- Every word the player can see. %s and %d are filled in by the addon and have to stay, in the same order. {level} and
-- {boss} become your level and a raid boss's, and {target} whichever of the two the numbers are set to.
local L = {}
ns.L = L

L.TITLE = "Heroique"
L.THOUSANDS, L.DECIMAL = ",", "."
L.DATE = "%d %b"
L.OF = "%s / %s"
L.RANGE = "%s-%s"
L.AND = " and "

-- Time
L.SECONDS, L.MINUTES, L.HOURS, L.HOURS_MINUTES = "%d s", "%d min", "%d h", "%d h %d min"
L.TIME_ONE = { day = "1 day", hour = "1 hour", minute = "1 minute" }
L.TIME_MANY = { day = "%d days", hour = "%d hours", minute = "%d minutes" }

-- Chat
L.MSG_TURNED_OFF = "Heroique is off and you're using the game's own character panel. Type /heroique on to bring it back."
L.HELP_TITLE = "Commands:"
L.HELP_LINES = {
    "/heroique opens your character panel",
    "/heroique settings opens the settings",
    "/heroique honor opens the honor planner",
    "/heroique showcase hides the interface and shows your character",
    "/heroique setup runs the setup guide",
    "/heroique off and /heroique on switch between Heroique and the game's own panel",
}
L.BINDING_SHOWCASE = "Showcase"

-- The window
L.LEVEL, L.LEVEL_UNKNOWN = "Level %d", "Level ??"
L.GUILD_RANK = "%s of %s"
L.VIEWS = {
    simple = { "Simple", "Only the essentials: your character and gear, or your rank and this week's honor." },
    detailed = { "Detailed", "Adds every stat that matters to you, and the planner on the Honor tab." },
    showcase = { "Showcase", "Hides the interface and shows your character. Has tools for taking photos." },
}
L.SETTINGS = "Settings"
L.CLOSE = "Close"
L.FOLDS = { character = { "Hide stats", "Show stats" }, honor = { "Hide the planner", "Show the planner" },
    reputation = { "Make it narrow", "Make it wide" }, skills = { "Make it narrow", "Make it wide" }, pet = { "Make it narrow", "Make it wide" } }
L.RESIZE, L.RESIZE_TIP = "Resize", "Drag to make the window larger or smaller. Double-click to fit it to your stats.\n\nYou can lock its size and place in Settings."
L.TAB_CHARACTER = "Character"
L.TAB_PET = "Pet"
L.TAB_REPUTATION = "Reputation"
L.TAB_SKILLS = "Skills"
L.TAB_HONOR = "Honor"

-- Your character
L.MODEL = "Your character"
L.MODEL_TIP = "Drag to turn. Scroll to zoom. Double-click to put it back."
L.NOTHING_WORN, L.REPAIR_COST = "Everything is in perfect shape.", "Repairing it all"
L.TILE_TIP = "Click to show a different stat here."
L.TILES_FOLD, L.TILES_UNFOLD = "Hide the six stats", "Show the six stats"
L.TILES_RESET = "Reset all six to default"
L.SEARCH_STATS = "Search stats"
L.NOTHING_FOUND = "No match"
-- Other words players use for a stat, so the search finds it. Names and card titles are searched already.
L.SEARCH_WORDS = { health = "hp life", mana = "mp", str = "str", agi = "agi", sta = "stam", int = "int", spi = "spi", speed = "run",
    itemLevel = "ilvl gear score", durability = "repair", ap = "ap", crit = "crit critical", hit = "miss", mainDamage = "mh weapon", offDamage = "oh weapon",
    mainDps = "mh damage per second", offDps = "oh damage per second", mainSpeed = "mh", offSpeed = "oh", mainSkill = "mh",
    offSkill = "oh", abilityMiss = "yellow special", mainMiss = "mh white", offMiss = "oh white", critRoom = "crit cap", critAfter = "boss",
    rap = "rap ap bow gun", rcrit = "critical bow gun", rhit = "miss bow gun", spellPower = "sp spell power", healing = "heal hp5",
    spellCrit = "critical", spellHit = "miss resist", penetration = "pen", mp5 = "mp5 regen", mp5Casting = "mp5 regen", reduction = "mitigation armor",
    defense = "def", effective = "ehp", avoid = "avoidance", critTaken = "crit immune", critReduced = "crit immune reduction defense", missedYou = "miss", crushing = "crush", }
L.HELM = { "Helm shown", "Helm hidden" }
L.CLOAK = { "Cloak shown", "Cloak hidden" }
L.SLOTS = { [0] = "Ammo", "Head", "Neck", "Shoulders", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Ring",
    "Ring", "Trinket", "Trinket", "Back", "Main hand", "Off hand", "Ranged", "Tabard" }

-- Changing gear
L.TAKE_OFF = "Take it off"
L.NOTHING_FITS = "%s: nothing else in your bags"
L.NO_SWAP_IN_COMBAT = "Only weapons can be changed in combat."
L.BAGS_FULL = "Your bags are full. Make some room first."
L.SETS = "Gear sets"
L.SETS_TIP = "Save what you're wearing and put it all back on with one click."
L.SETS_TIP_ITEMRACK = "Opens your ItemRack sets."
L.ITEMRACK_SETS = "ItemRack's set list couldn't be opened from here. Use ItemRack's own button instead."
L.NO_SETS_IN_COMBAT = "Gear sets can't be changed in combat."
L.SET_MISSING = "Couldn't find everything for %s. Missing: %s."
L.SET_SAVED = "%s is saved with the gear you're wearing."
L.SET_NAME = "Name this gear set:"
L.SET_DELETE_ASK = "Delete the gear set %s? Your gear stays where it is."
L.WEARING = "wearing"
L.NO_SETS = "No gear sets yet"
L.SET_NEW, L.SET_UPDATE = "Save what I'm wearing...", "Replace with what I'm wearing..."
L.SET_RENAME, L.SET_DELETE = "Rename...", "Delete..."

-- Buffs and gear changes
L.WEAPON_EFFECT_MAIN, L.WEAPON_EFFECT_OFF = "Main hand oil, stone or poison", "Off hand oil, stone or poison"
L.UNKNOWN_EFFECT = "Unknown effect"
L.TOGETHER = "%s (together)"
L.WITHOUT_BUFFS, L.WITHOUT_BUFFS_AT = "Without buffs", "Without buffs, against level %d"
L.NO_BUFFS = "No buffs change this right now"
L.GEAR_CHANGE = "Since you pressed Compare"

-- Stats page
L.SPEC = "%s %s"
L.PRESET = "Tree %d"
L.CAT, L.BEAR = "Cat", "Bear"
L.EDIT = "Edit stats"
L.COMPARE, L.COMPARE_STOP = "Compare", "Stop comparing"
L.COMPARE_TIP = "Click, then change your gear. Arrows show what each stat gained or lost. Buffs don't count."
L.COMPARING = "Comparing with the gear you wore at %s"
L.BOX_FOLD = "Click to fold this box, drag to move it, right-click for more."
L.BOX_UNFOLD = "Click to open this box, drag to move it, right-click for more."
L.BOX_FOLD_ALL, L.BOX_OPEN_ALL, L.BOX_USUAL_ORDER = "Fold all", "Open all", "Back to the usual order"
L.HINTS_HIDE, L.HINTS_SHOW = "Hide these tips", "Show tips"
L.HINTS_HOW = "Right-click to hide these tips or bring them back."
L.NOTHING_SHOWN = "No stats picked. Click Edit stats to choose some."
L.NEEDS_SHIELD = "You need a shield equipped to block."
L.VS_LEVEL, L.VS_SHORT = "vs level %d", "vs %d"
L.VS_TITLE = { "Against level %d", "Against a level %d boss" }
L.VS_TIP = {
    "Shows every number for enemies of your own level. Good for farming, dungeons and PvP.",
    "Shows every number for raid bosses. They count as level {boss}, so you miss them more often and they hit you harder.",
}
L.GOALS_TIP = "How close you are to the numbers that matter most to you. The switch above sets who they're for."
L.SKILL_GOAL = "Training takes you to 5 for each of your levels. Race and gear can add more: the first 5 make glancing blows on a boss do 85% of their damage instead of 65%, and save you some hit."
-- The same words for characters who aren't level 60 yet
L.LEVELING = {
    VS_TITLE = { "Against level %d", "Against level %d" },
    VS_TIP = {
        "Shows every number for enemies of your own level.",
        "Shows every number for enemies 3 levels above you. You miss them more often and they hit you harder.",
    },
    VERSUS_BOSS = "Against level %d",
    NO_CRITS_AT = "Needed so a level %d enemy can't crit you",
    GOALS_TIP = "How your weapon skills keep up with your level. Goals for raid bosses show up here at level 60.",
    SKILL_GOAL = "Your weapon skill can go up to 5 for each of your levels, and rises as you hit things. While it's low you miss a lot, so catch up after you switch to another kind of weapon.",
}
L.ENOUGH, L.MOST_AT = "Enough against level %d", "Most at level %d"
L.STILL_TO_GO, L.GOAL_REACHED = "Still to go", "You have enough"
L.YOUR_TARGET, L.TARGET_REACHED = "Your target", "You've reached your target"
L.GOAL_CLICK = "Click to choose your goals and targets."
L.WHITE_HIT_NOTE = "Few players go this far. Once your abilities can't miss, other stats often do more."
L.SKILL_WITH = "%s skill"
L.ABILITY_SKILL = "Abilities use your main hand: %s, skill %d."

-- The editor
L.EDITING = "%s stats"
L.EDIT_HELP = "Tick to show, drag to move"
L.DONE, L.RESET = "Done", "Reset"
L.RESET_STATS_TIP = "Goes back to the stats Heroique picked for these talents."
L.RESET_STATS_ASK = "Go back to the stats Heroique picked for these talents? Your own list will be lost."
L.ADD_GOAL, L.ADD_GOAL_TIP = "Add a goal...", "Pick any stat and type the number you want to reach, such as 200 Fire resistance."
L.HIDE_GOALS, L.SHOW_GOALS = "Click to hide your goals.", "Click to show your goals."
L.DRAG_GOAL, L.SHOW_GOAL = "Drag to move this goal. Click to remove it.", "Click to add this goal."
L.TARGET, L.TARGET_STAT_TIP = "Your target", "Click and type the number you want to reach."
L.TARGET_TIP = "This number follows the switch between levels. Click and type your own to keep it the same for both. Clear the box to let it follow the switch again."
L.RESET_GOALS_TIP = "Goes back to the goals Heroique picked for these talents."
L.STAR, L.STAR_TIP = "Under your character", "Starred stats sit under your character. There's room for six."
L.NOT_FOR_YOU = "not for you"
L.DRAG_CARD, L.SHOW_CARD = "Drag to move this card. Click to hide it.", "Click to show this card."
L.DRAG_STAT, L.SHOW_STAT = "Drag to move this stat. Click to hide it.", "Click to show this stat."

-- Weapons, by the number the game gives each kind
L.WEAPONS = { [0] = "Axes", [1] = "Two-handed axes", [2] = "Bows", [3] = "Guns", [4] = "Maces", [5] = "Two-handed maces", [6] = "Polearms",
    [7] = "Swords", [8] = "Two-handed swords", [10] = "Staves", [13] = "Fist weapons", [15] = "Daggers", [16] = "Thrown",
    [18] = "Crossbows", [19] = "Wands", [20] = "Fishing pole" }
L.CLAWS, L.UNARMED = "Claws", "Unarmed"
L.OFF_HAND, L.RANGED = "Off hand", "Ranged"
L.BOTH_HANDS, L.MAIN_HAND_WITH, L.OFF_HAND_WITH = "%s, both hands", "Main hand: %s", "Off hand: %s"
L.BOTH_SHORT, L.MAIN_SHORT, L.OFF_SHORT = "%s (both)", "Main: %s", "Off: %s"
L.SWINGS_MISS, L.MAIN_MISS, L.OFF_MISS = "Swings miss", "Main hand misses", "Off hand misses"
L.GLANCE_DAMAGE, L.MAIN_GLANCE, L.OFF_GLANCE = "Glancing damage", "Main hand glances for", "Off hand glances for"
L.HAND_WITH = "%s (%s)"

-- Rows inside tooltips
L.ANY_SCHOOL, L.ONLY_SCHOOL = "For every school", "Only for %s"
L.FROM_LEVEL, L.FROM_GEAR, L.FROM_GEAR_ALL = "Your own", "From gear and talents", "From gear, talents and buffs"
L.FROM_TALENTS, L.FROM_GEAR_ONLY, L.FROM_RUNES = "From talents", "From gear", "From runes"
L.NO_HIT_TALENT = "Your class has no talent that adds melee hit."
L.GIVES_ATTACK, L.GIVES_CRIT, L.GIVES_ARMOR = "Attack power it gives", "Critical strike it gives", "Armor it gives"
L.GIVES_HEALTH, L.GIVES_MANA, L.GIVES_DPS = "Health it gives", "Mana it gives", "Damage per second it adds"
L.VERSUS_LEVEL, L.VERSUS_BOSS = "Against level %d", "Against a level %d boss"
L.CRIT_ROOM = "Most a swing can use there"
L.FROM_SPIRIT, L.FROM_GEAR_BUFFS = "From Spirit", "From gear and buffs"
L.CRIT_YOU_AT = "A level %d enemy crits you"
L.NO_CRITS_AT = "Needed so a level %d boss can't crit you"

-- Cards
L.CATEGORIES = { goals = "Goals", base = "General", melee = "Melee", swings = "Your swings", ranged = "Ranged", spell = "Spells",
    schoolPower = "Damage by school", schoolCrit = "Crit by school", schoolHit = "Hit by school", schoolMiss = "Miss by school",
    mana5 = "Mana per 5 sec", defense = "Defense", incoming = "Attacks on you", resist = "Resistances",
    schools = "Spell schools" }
L.SCHOOL_COLUMNS = { schoolPower = "Damage", schoolCrit = "Crit", schoolHit = "Hit", schoolMiss = "Resisted" }
L.CATEGORY_TIPS = {
    swings = "What happens to your attacks. The switch above sets who you're fighting.",
    incoming = "What happens when something attacks you from the front. The switch above sets who's attacking.",
    schoolMiss = "The chance the target resists the whole spell.",
}
L.PARTS = { Miss = "Miss", Dodged = "Dodged", Glancing = "Glancing", Hit = "Hit", Crit = "Crit", Missed = "Miss", Dodge = "Dodge",
    Parry = "Parry", Block = "Block", CritTaken = "Crit", Crushing = "Crushing", HitTaken = "Hit" }
L.GOALS = {
    abilityHit = { "Ability hit", "Enough hit so your abilities never miss an enemy of level {target}." },
    whiteHit = { "Every swing", "Enough hit so even your ordinary swings with two weapons never miss an enemy of level {target}." },
    weaponSkill = { "Weapon skill" },
    rangedHit = { "Ranged hit", "Enough hit so your shots never miss an enemy of level {target}." },
    spellHit = { "Spell hit", "Enough hit for spells to land on an enemy of level {target} as often as they can. 1% always gets away." },
    defense = { "Defense", "Enough Defense so an enemy of level {target} can't crit you." },
}

-- Each stat: its name, what it does, and a longer name for where the card's title doesn't say what it is
L.STATS = {
    health = { "Health", "How much damage you can take." },
    mana = { "Mana", "What your spells cost." },
    str = { "Strength", "Raises attack power, and what your shield blocks." },
    agi = { "Agility", "Raises critical strike, dodge and armor. For some classes, attack power too." },
    sta = { "Stamina", "Raises health." },
    int = { "Intellect", "Raises mana and the critical strike chance of your spells." },
    spi = { "Spirit", "Raises how fast you regain health and mana." },
    armor = { "Armor", "Takes damage off physical attacks." },
    speed = { "Run speed", "How fast you move. 100% is running.", "Movement speed" },
    itemLevel = { "Item level", "The average of everything you wear. Empty slots count as zero. Shirts and tabards don't count." },
    durability = { "Durability", "How worn your gear is. At zero, an item stops working until it's repaired." },
    ap = { "Attack power", "14 attack power adds 1 damage per second to your swings.", "Melee attack power" },
    crit = { "Crit", "The chance for a melee attack to do double damage.", "Melee crit" },
    hit = { "Hit", "Takes this much off your chance to miss.", "Melee hit" },
    mainDamage = { "Main hand", "What one swing does before armor.", "Main hand damage" },
    offDamage = { "Off hand", "What one swing does before armor.", "Off hand damage" },
    mainDps = { "Main DPS", "Damage per second from ordinary swings, before armor and misses.", "Main hand DPS" },
    offDps = { "Off DPS", "Damage per second from ordinary swings, before armor and misses.", "Off hand DPS" },
    mainSpeed = { "Main speed", "Seconds between swings.", "Main hand speed" },
    offSpeed = { "Off speed", "Seconds between swings.", "Off hand speed" },
    mainSkill = { "Main hand skill", "Your skill with the weapon in your main hand. Your abilities use it too. More skill means fewer misses and stronger glancing blows.", "Main hand weapon skill" },
    offSkill = { "Off hand skill", "Your skill with the weapon in your off hand. It only counts for swings of that hand.", "Off hand weapon skill" },
    swingBar = { "Swings at a glance", "Every ordinary swing at an enemy of level {target} from behind, split by what happens to it." },
    abilityMiss = { "Abilities miss", "The chance your abilities miss." },
    mainMiss = { "Main hand misses", "The chance an ordinary swing misses. Two weapons miss far more often than one." },
    offMiss = { "Off hand misses", "The chance an off hand swing misses. It uses that weapon's own skill." },
    dodged = { "Dodged", "The chance the target dodges. Hit doesn't help, weapon skill does." },
    glancing = { "Glancing", "The chance an ordinary swing glances off for less damage. Only from enemies of your level or higher. Abilities never glance." },
    mainGlance = { "Main hand glancing damage", "How much of a normal hit a glancing blow does. Weapon skill raises it." },
    offGlance = { "Off hand glancing damage", "How much of a normal hit a glancing blow does. Weapon skill raises it." },
    critAfter = { "Crit", "Your crit chance after what the target's level takes off.", "Crit against level {target}" },
    critRoom = { "Room for crits", "The most crit an ordinary swing can use. Misses, dodges and glancing blows take their share first." },
    rap = { "Attack power", "14 attack power adds 1 damage per second to your shots.", "Ranged attack power" },
    rcrit = { "Crit", "The chance for a shot to do double damage.", "Ranged crit" },
    rhit = { "Hit", "Takes this much off your chance to miss.", "Ranged hit" },
    rangedDamage = { "Damage", "What one shot does before armor.", "Ranged damage" },
    rangedDps = { "DPS", "Damage per second from ordinary shots, before armor and misses.", "Ranged DPS" },
    rangedSpeed = { "Speed", "Seconds between shots.", "Ranged speed" },
    rangedSkill = { "Weapon skill", "Your skill with your ranged weapon. More skill means fewer misses.", "Ranged weapon skill" },
    rangedMissBoss = { "Miss", "The chance a shot misses.", "Ranged miss" },
    spellPower = { "Spell damage", "Added to your damaging spells. Slow spells get more of it than quick ones." },
    healing = { "Healing", "Added to your healing spells. Slow spells get more of it than quick ones.", "Bonus healing" },
    spellCrit = { "Crit", "The chance for a spell to do half again as much.", "Spell crit" },
    spellHit = { "Hit", "Takes this much off the chance your spells are resisted.", "Spell hit" },
    spellMissBoss = { "Resisted", "The chance the target resists the whole spell.", "Spell resisted" },
    penetration = { "Penetration", "Ignores this much of the target's resistance.", "Spell penetration" },
    haste = { "Haste", "How much faster you cast.", "Spell haste" },
    mp5 = { "Not casting", "MP5, the mana you get every 5 seconds, once you haven't cast for 5 seconds.", "MP5 not casting" },
    mp5Casting = { "While casting", "MP5, the mana you get every 5 seconds, while you keep casting.", "MP5 while casting" },
    mp5Spirit = { "From Spirit", "Stops for 5 seconds each time you cast, unless a talent says otherwise.", "MP5 from Spirit" },
    mp5Gear = { "From gear", "Keeps going while you cast.", "MP5 from gear" },
    armor2 = { "Armor", "Takes damage off physical attacks." },
    reduction = { "Mitigation", "What your armor takes off each hit.", "Damage reduced by armor" },
    defense = { "Defense", "Every point takes a little off the chance to be hit and crit, and adds a little dodge, parry and block." },
    dodge = { "Dodge", "The chance to dodge an attack." },
    parry = { "Parry", "The chance to parry an attack from the front." },
    block = { "Block", "The chance to block an attack from the front with your shield." },
    blockValue = { "Block value", "The damage a block takes off." },
    critReduced = { "Crit reduced", "What your defense and talents take off an enemy's chance to crit you. Each point of defense above 5 for each of your levels takes off 0.04%.", "Incoming crit reduced" },
    missedYou = { "Missed", "The chance an attack misses you outright. Defense raises it.", "Attacks that miss you" },
    effective = { "Effective HP", "How much physical damage it takes to kill you, counting armor but no luck.", "Effective health" },
    incomingBar = { "Attacks at a glance", "Every ordinary attack from an enemy of level {target} in front of you, split by what happens to it." },
    missed = { "They miss", "The chance an attack misses you outright.", "Attacks that miss you" },
    dodgePair = { "You dodge", "The chance to dodge an attack.", "Dodge against level {target}" },
    parryPair = { "You parry", "The chance to parry an attack from the front.", "Parry against level {target}" },
    blockPair = { "You block", "The chance to block an attack from the front.", "Block against level {target}" },
    avoid = { "Avoided altogether", "Misses, dodges and parries added up.", "Attacks avoided" },
    critTaken = { "They crit", "The chance to be hit for double damage.", "Chance to be crit" },
    crushing = { "Crushing blows", "The chance to be hit for half again as much. Only enemies three levels above you or more can do it." },
    reductionPair = { "Damage reduced", "What your armor takes off each hit." },
    fire = { "Fire", "Lowers the damage you take from Fire spells.", "Fire resistance" },
    nature = { "Nature", "Lowers the damage you take from Nature spells.", "Nature resistance" },
    frost = { "Frost", "Lowers the damage you take from Frost spells.", "Frost resistance" },
    shadow = { "Shadow", "Lowers the damage you take from Shadow spells.", "Shadow resistance" },
    arcane = { "Arcane", "Lowers the damage you take from Arcane spells.", "Arcane resistance" },
}
L.SCHOOLS = { holy = "Holy", fire = "Fire", nature = "Nature", frost = "Frost", shadow = "Shadow", arcane = "Arcane" }
L.SCHOOL_STATS = { schoolPower = "%s damage", schoolCrit = "%s crit", schoolHit = "%s hit", schoolMiss = "%s resisted" }
L.SCHOOL_TIPS = {
    schoolPower = "Added to your damaging spells of this school. Spell damage that counts for every school is included.",
    schoolCrit = "The chance for a spell of this school to crit, talents included.",
    schoolHit = "Takes this much off the chance a spell of this school is resisted, talents included.",
    schoolMiss = "The chance the target resists the whole spell.",
}

-- Reputation and skills
L.NO_REPUTATION, L.NO_SKILLS = "You haven't met any factions yet.", "You haven't learned any skills yet."
L.TO_STANDING = "To %s"
L.CLICK_OPTIONS = "Click for more."
L.REP_WATCH, L.REP_WAR, L.REP_INACTIVE = "Show on the experience bar", "At war", "Move to inactive"
L.REP_WATCHED, L.REP_AT_WAR = "Shown on your experience bar.", "You're at war with them."
L.SKILL_LEARNED, L.SKILL_BONUS = "Learned", "From gear, race and buffs"
L.UNLEARN = "Unlearn..."

-- Pet
L.NO_PET = "You don't have a pet out."
L.PET_CARDS = { care = "Care", stats = "Stats", fight = "In a fight" }
L.PET_XP, L.PET_XP_TIP = "Experience", "Your pet can't grow past your own level."
L.PET_HAPPINESS, L.PET_HAPPINESS_TIP = "Mood", "It does %d%% of its normal damage in this mood. Feed it to cheer it up."
L.PET_MOODS = { "Unhappy", "Content", "Happy" }
L.PET_LOYALTY = "Loyalty"
L.PET_LOYALTY_TIP = "A loyal pet earns more training points."
L.PET_LOYALTY_UP, L.PET_LOYALTY_DOWN = "It's growing more loyal.", "It's losing loyalty. Feed it before it runs away."
L.PET_TRAINING, L.PET_TRAINING_TIP = "Training points", "Spend them with Beast Training."
L.PET_EATS, L.PET_EATS_TIP = "Eats", "The kinds of food it accepts."
L.PET_STR_TIP, L.PET_AGI_TIP, L.PET_STA_TIP = "Raises its attack power.", "Raises its critical strike, dodge and armor.", "Raises its health."
L.PET_AP_TIP = "Raises the damage of its attacks."
L.PET_DAMAGE, L.PET_DAMAGE_TIP = "Damage", "About %s damage per second before armor."
L.PET_SPEED, L.PET_SPEED_TIP = "Attack speed", "Seconds between attacks."
L.PET_ARMOR_TIP = "Takes %.1f%% off physical damage from a level %d attacker."

-- Honor
L.RANK, L.RANK_AT, L.RANK_NAMED = "Rank %d", "rank %d, %d%%", "%d: %s"
L.NO_RANK, L.NO_RANK_YET, L.TOP_RANK = "No rank", "15 honorable kills in a week start you off", "There's no higher rank"
L.RANK_PROGRESS = "Rank %d, %d%% of the way to %s"
L.RANK_TIP = "Your rank changes once a week, at the reset, by how much honor you earned that week."
L.HONOR_SECTIONS = { week = "This week", today = "Today", last = "Last week", life = "Lifetime" }
L.HONOR_ROWS = { HK = "Honorable kills", DK = "Dishonorable kills", HONOR = "Honor", SESSION = "This session", HIGHEST = "Highest rank", AFTER = "After the reset",
    LIFE_HK = "Lifetime honorable kills", LIFE_DK = "Lifetime dishonorable kills" }
L.HONOR_TIPS = {
    HK = "You need %d in a week for your honor to count.",
    DK = "Killing civilians of the other faction. Each one costs you rank progress.",
    DK_WEEK = "The game doesn't keep this number, so Heroique counts them as they happen.",
    DK_SINCE = "Counting started on %s, so anything earlier this week is missing.",
    HONOR = "What you've earned since the last weekly reset.",
    AFTER = "Your rank once this week's honor counts. Switch to Detailed to plan your way to a higher one.",
}
L.NOT_YET = "-"
L.SINCE = "(since %s)"
L.AN_HOUR = "%s an hour"
L.GOAL_RANK = "Goal: rank %d, %s"
L.LIMIT, L.LIMIT_ITEM, L.LIMIT_MOST = "Up to %s honor a week", "%s honor", "the most that counts"
L.LIMIT_TITLE, L.LIMIT_TIP = "How much you want to play", "The most honor you'd like to earn in one week. Your path stays under it."
L.WHAT_IF, L.WHAT_BACK = "What if...", "Back to mine"
L.WHAT_IF_TITLE = "What if"
L.WHAT_IF_TIP = "Try another rank or another amount of honor and see where it would take you. Nothing about your character changes."
L.WHAT_RANK, L.WHAT_PERCENT, L.WHAT_HONOR = "If I were rank", "at", "and earned this much honor"
L.AFTER_RESET = "After the reset you'll be rank %d, %s, at %d%%"
L.WHAT_AFTER = "You'd be rank %d, %s, at %d%%"
L.RESETS_IN = "resets in %s"
L.NEED_KILLS = "You need %d honorable kills this week for your honor to count. You have %d."
L.MORE_HONOR = "%s more honor takes you to %s."
L.AT_PACE = "That's about %s (at %s honor an hour)."
L.WEEK_DONE = "You've earned all the rank progress one week can give."
L.LEVEL_LIMIT = "Your level doesn't allow a higher rank yet."
L.NOTHING_LEFT = "There's nothing more to earn."
L.STEP_TITLE = "%s honor"
L.STEP_TIP = "Reach this before the reset and you'll be %s, %s."
L.PACE_TITLE = "At your pace"
L.PACE_EARNED, L.PACE_PLAYED, L.PACE_RATE = "Honor this session", "Time played this session", "Your pace"
L.PACE_MISSING, L.PACE_TIME = "Honor to go", "Time at your pace"
L.PACE_WAIT = "Your pace shows after ten minutes and some honor."
L.LESS_THAN_A_MINUTE = "less than a minute"
L.RESULT_BOX, L.PATH_BOX = "After the reset", "Your path"
L.RESULT_TIP = "Where this week's honor takes you when the week ends, and how much more honor the next steps need."
L.PATH_TIP = "The honor to earn each week to get to the rank you picked above."
L.PATH_TITLE = "Your path to rank %d, %s"
L.PATH_WEEKS, L.PATH_ONE_WEEK = "%d weeks", "1 week"
L.PATH_LEVEL = "Your level doesn't allow rank %d yet. Your limit rises with every level."
L.PATH_LIMIT = "This much honor a week isn't enough for rank %d. Allow yourself more above."
L.PATH_THERE = "You're already there."
L.THIS_WEEK, L.WEEK = "This week", "Week %d"
L.WEEK_HONOR, L.WEEK_FROM, L.WEEK_TO = "Honor to earn", "You start at", "You end at"

-- Inspecting
L.TOO_FAR = "Too far away to see. Their gear is still listed."
L.INSPECT_CARDS = {
    gear = { "Gear", "The arrows compare them with you." },
    stats = { "From their gear", "Added up from the items they wear. Enchants, talents and buffs aren't in it, because the game doesn't tell. The arrows compare with the same sum for your own gear." },
    honor = { "Honor" },
}
L.THEIRS, L.YOURS = "Theirs", "Yours"
L.INSPECT_RANK, L.INSPECT_WEEK_HONOR, L.INSPECT_LAST_HONOR = "Rank", "Honor this week", "Honor last week"

-- Showcase
L.NO_SHOWCASE_IN_COMBAT = "Showcase can't open in combat."
L.NAME_AND_GUILD = "%s, %s"
L.SLOT_LEVEL = "%s, item level %d"
L.AWAY = "%s, away for %d min"
L.ONE_WHISPER, L.WHISPERS = "1 new whisper", "%d new whispers"
L.SHOWCASE_KEYS = "Space: words      R: turning      P: photo      1 to 6: emotes      H: buttons      Esc: back to the game"
L.STUDIO_KEYS = "Drag: turn      Right-drag: move      Wheel: zoom      Double-click: start over      H: buttons      Esc: back to the game"
L.TOOLS_HIDDEN = "Move the mouse to the bottom of the screen, or press H, to get the buttons back"
L.TOOLS_FADE = "The buttons fade when the mouse rests. Move it to bring them back."
L.PHOTO_SAVED, L.PHOTO_FAILED = "Saved in your Screenshots folder", "The photo couldn't be saved. Try again."
L.TARGETS_SELF = "The game keeps you in the middle while you have yourself targeted. Clear your target to step aside."
L.EMOTE = "Emote"
L.KEEP_TOOLS = { "Keep", "Keeps these buttons, so they show whenever you move the mouse. The H key does the same." }
L.PHOTO = {
    SCENE = { "Scene", "Stand in the world, or in a studio with a background of your choice." },
    POSE = { "Pose", "Strike a pose. The first six are also on keys 1 to 6." },
    CAMERA = { "Camera", "Drag to turn, right-drag to move, and use the wheel to zoom in on what the mouse points at. Pick a view here, or double-click your character to start over." },
    WEAPONS = { "Weapons" },
    LIGHT = { "Light" },
    FILTER = { "Filter" },
    FRAME = { "Frame" },
    STILL = { "Hold still" },
    TURN = { "Turn", "The camera circles slowly around you. The R key does the same." },
    BARS = { "Bars", "Black bars above and below, like in a film." },
    GRID = { "Grid", "Lines to help you line up the picture. They don't show in the photo." },
    TEXT = { "Words", "Your name, gear and six main stats, only your name, or nothing. Space does the same." },
    LISTS = { "Side by side", "Both gear lists on the left, and you in the open space beside them. The G key does the same." },
    PHOTO = { "Take photo", "Saves a screenshot without these buttons. The P key does the same." },
    HIDE = { "Hide", "Hides these buttons. Move the mouse to the bottom of the screen to see them again. The H key does the same." },
    CLOSE = { "Back", "Back to the game. Esc does the same." },
}
L.SCENES = { world = "The world", theme = "Studio: theme colors", night = "Studio: night blue", black = "Studio: black",
    white = "Studio: white", green = "Studio: green screen" }
L.CAMERA = { whole = "Whole body", upper = "Waist up", face = "Face", reset = "Start over" }
L.LIGHTS = { day = "Daylight", gold = "Sunset", moon = "Moonlight", fire = "Campfire", edge = "From behind" }
L.FILTERS = { none = "None", warm = "Warm", cold = "Cold", dusk = "Dusk", night = "Night", forest = "Forest", dark = "Dim" }
L.BORDERS = { none = "None", line = "Thin line", double = "Double line", corners = "Corners", white = "White card" }
L.POSES = { WAVE = "Wave", BOW = "Bow", CHEER = "Cheer", FLEX = "Flex", ROAR = "Roar", DANCE = "Dance", LAUGH = "Laugh", POINT = "Point",
    TALK = "Talk", KNEEL = "Kneel", SIT = "Sit", STAND = "Stand", READY = "Ready to fight", SWING = "Attack", SHOUT = "Battle cry",
    CAST = "Ready to cast", WALK = "Walk", RUN = "Run" }

-- Settings
L.FONT_GAME, L.FONT_SHARED = "The game's font", "From your other addons"
L.EXPRESSWAY_HELP = "Expressway joins the list when another addon you use has it. You can also put your own copy, named Expressway.ttf, in the Fonts folder inside _classic_era_ (make the folder if it isn't there) and restart the game."
L.SECTIONS = { looks = "Look", text = "Text", window = "Window", character = "Character", stats = "Stats", showcase = "Showcase", more = "More" }
L.HEADS = { theme = "Theme", colors = "Colors", behind = "Character background", fonts = "Fonts", size = "Size and place", name = "Under your name",
    slots = "Gear slots", below = "Below your character", stats = "Stats", buffs = "Buffs",
    showcase = "Showcase", guide = "Setup guide", reset = "Start over", commands = "Commands", about = "About" }
L.BEHIND_TEXT = "What you see behind your character on the left side of this window."
L.ACCENTS = { theme = "Theme", class = "Class", custom = "Your own" }
L.NAME_COLORS = { theme = "Theme color", class = "Class color" }
L.BACKDROPS = { glow = "Soft glow", class = "Glow in your class color", plain = "Plain" }
L.OWN_CLASS = "Your own class"
L.OPTIONS = {
    themeClass = { "Class", "Whose colors this theme uses. Your own class changes with the character you play. Only the colors change, not your stats." },
    accent = { "Highlight color", "The color of titles, lines and bars." },
    accentClass = { "Highlight class", "Whose class color titles, lines and bars have. Your own class changes with the character you play." },
    nameColor = { "Your name" },
    backdrop = { "Background", "What stands behind your character. Showcase has scenes of its own." },
    opacity = { "Background opacity", "At 100% the background is solid. Lower it and the game world shows through." },
    headingFont = { "Names and titles" }, textFont = { "Text" }, numberFont = { "Numbers" },
    textScale = { "Text size" },
    tipScale = { "Tooltip text size", "For Heroique's own tooltips, like this one." },
    textShadow = { "Shadow" }, textOutline = { "Outline" },
    scale = { "Window size", "Makes the whole window larger or smaller, text included." },
    stageWidth = { "Character side", "How wide the side with your character is." },
    locked = { "Lock the window", "Keeps the window from being moved or resized by accident." },
    animate = { "Smooth motion", "Fades and slides. Turn it off for instant changes." },
    ["header.guild"] = { "Guild", "Turn it off to keep your guild off the window." },
    ["header.guildRank"] = { "Guild rank" }, ["header.level"] = { "Level" }, ["header.race"] = { "Race" }, ["header.class"] = { "Class" },
    ["header.title"] = { "PvP title", "Puts your PvP rank in front of your name in this window and in Showcase. The name over your head in the world isn't changed.",
        idle = "PvP title (no rank yet)", idleTip = "You don't have a rank right now, so there's nothing to show. It appears here once you earn one." },
    ["header.realm"] = { "Realm" },
    headerOrder = { "Drag these to change their order" },
    itemLevels = { "Item levels" },
    qualityBorders = { "Quality colors", "Uncommon, rare, epic and legendary gear glows in its color around your character." },
    durability = { "Worn gear", "A line under an item shows when it's below half durability." },
    tools = { "Helm, cloak and sets", "The buttons at the bottom right, next to the resistances." },
    resistances = { "Resistances" },
    swap = { "Click a slot to swap", "Shows everything in your bags that fits. Dragging and right-clicking work as always." },
    buffChanges = { "What buffs add", "Shows a green or red number beside every stat your buffs and consumables change." },
    followGear = { "Follow shield and form", "Shows tank stats with a shield on or in bear form, and cat stats in cat form." },
    ["showcase.guild"] = { "Show your guild" },
    ["showcase.afk"] = { "Start when you're away", "Opens Showcase when the game marks you as away, and closes it when you're back. Never in combat or while you're trading, at the bank or at the auction house." },
    ["showcase.speed"] = { "Camera speed", "How fast the camera circles around you." },
}
L.SAMPLE_TEXT = "Critical strike 28.4%    Hit 9%    Agility 312"
L.SAMPLE_SMALL = "Level 60 Human Warrior"
L.SIZE_HINT = "Drag the window's bottom right corner to make it wider or taller, or double-click it to fit your stats. The small tab at its edge folds the stats away."
L.POSITION_RESET, L.POSITION_RESET_NOTE = "Reset position", "Moves every window back to the left side of the screen."
L.SIZE_RESET, L.SIZE_RESET_NOTE = "Reset size", "Gives every window its normal size again. They stay where they are."
L.ITEMRACK_ON = "ItemRack is running. Its menus open on these slots, and the sets button opens your ItemRack sets."
L.ITEMRACK_OFF = "If you use ItemRack, its menus take over here by themselves."
L.EDIT_NOTE = "Choose and sort your stats and the goals above them."
L.BUFFS_TEXT = "Heroique knows what most buffs give, and checks your stats when one starts or ends to get the exact number. If a number looks wrong, clear them and it learns again."
L.FORGET_BUFFS, L.FORGET_BUFFS_NOTE = "Clear learned buffs", "For this character only."
L.BUFFS_FORGOTTEN = "Learned buffs cleared. Heroique learns the exact numbers again as buffs start and run out."
L.SHOWCASE_TEXT = "Hides the interface and puts your character on stage, with poses, light, filters and frames for photos. The first sign of combat brings everything back."
L.SHOWCASE_OPEN = "Open Showcase"
L.SHOWCASE_REST = "Everything else is on the buttons inside Showcase, and stays the way you leave it."
L.SHOWCASE_KEY_HINT = "Pick a key for it in the game's Options, under Keybindings."
L.GUIDE_AGAIN, L.GUIDE_NOTE = "Open the guide", "The same few steps as the first time."
L.RESET_ALL, L.RESET_ALL_NOTE = "Reset settings", "Your stats, goals, gear sets and windows stay as they are."
L.RESET_ALL_ASK = "Put every setting back to how it was at the start? Your stat lists, goals, gear sets and honor goal stay. Windows and boxes stay where they are."
L.STANDARD_PANEL, L.STANDARD_PANEL_NOTE = "Turn Heroique off", "Goes back to the game's own panel."
L.TURN_OFF_ASK = "Turn Heroique off and reload? Type /heroique on to bring it back."
L.TURN_ON = "Turn Heroique on"
L.ABOUT = "Heroique %s by Bonkington-Firemaw. Free, under the GPL v2 license. Credits are in the CREDITS file in its folder."
L.GAME_OPTIONS = "Heroique's settings are in its own window. Press C and click the sliders at the top right, or use this button."
L.OPEN_SETTINGS = "Open settings"

-- The setup guide
L.GUIDE = {
    theme = { "Welcome to Heroique", "Pick a look. The panel changes as you click." },
    text = { "Text", "Choose fonts and a size you can read comfortably." },
    name = { "Your name", "Pick what stands under your name at the top." },
    size = { "Size", "Make the window fit your screen. You can also drag its bottom right corner." },
    gear = { "Gear and stats", "Click any gear slot to see what else fits from your bags. Dragging and right-clicking work as always." },
    itemrack = "ItemRack is running, so its menus open on these slots just as you're used to.",
    stats = "Green and red numbers beside your stats show what buffs and consumables change. Hover a stat to see each one.",
    showcase = "The camera button hides the interface and shows off your character.",
    done = { "You're set", "Everything here is also in Settings: click the sliders at the top right of the panel. The Honor tab plans your way to any rank." },
    doubles = "You also have %s running. Heroique does all of that too, so you can turn it off in your addon list.",
}
L.STEP_OF = "Step %d of %d"
L.NEXT, L.BACK, L.SKIP, L.GUIDE_FINISH = "Next", "Back", "Skip", "Finish"

