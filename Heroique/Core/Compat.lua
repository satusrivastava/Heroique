local _, ns = ...

-- Every game function that could be missing or renamed goes through here, with a fallback, so a later Classic Era patch
-- costs one number on the panel rather than the whole window.
local C_Item, C_AddOns, C_SpellBook = C_Item or {}, C_AddOns or {}, C_SpellBook or {}
local C_UnitAuras, C_Container = C_UnitAuras or {}, C_Container or {}
local C_SpecializationInfo, C_PaperDollInfo = C_SpecializationInfo or {}, C_PaperDollInfo or {}
local C_DateAndTime, C_Seasons, C_ChatInfo = C_DateAndTime or {}, C_Seasons or {}, C_ChatInfo or {}
local C_Engraving, C_CVar, C_PartyInfo = C_Engraving or {}, C_CVar or {}, C_PartyInfo or {}

local api = {}
ns.api = api

-- The first result of a function as a number. Missing functions and empty answers count as 0: some of these return
-- nothing for a moment while you zone.
function api.Number(func, ...)
    if not func then return 0 end
    return tonumber((func(...))) or 0
end

api.GetItemInfo = C_Item.GetItemInfo or GetItemInfo
api.GetItemInfoInstant = C_Item.GetItemInfoInstant or GetItemInfoInstant
api.GetItemCount = C_Item.GetItemCount or GetItemCount
api.GetItemStats = C_Item.GetItemStats or GetItemStats
api.IsAddOnLoaded = C_AddOns.IsAddOnLoaded or IsAddOnLoaded or function() return false end
api.GetAddOnMetadata = C_AddOns.GetAddOnMetadata or GetAddOnMetadata or function() end

function api.GetItemLevel(link)
    local detailed = C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
    local level = detailed and detailed(link)
    if level then return level end
    return (select(4, api.GetItemInfo(link)))
end

function api.IsSpellKnown(spellID)
    if C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(spellID) and true or false end
    if IsPlayerSpell and IsPlayerSpell(spellID) then return true end
    return IsSpellKnown and IsSpellKnown(spellID) and true or false
end

-- Name and points spent for one talent tree.
function api.GetTalentTab(index)
    if C_SpecializationInfo.GetSpecializationInfo then
        local _, name, _, _, _, _, points = C_SpecializationInfo.GetSpecializationInfo(index)
        return name, tonumber(points) or 0
    end
    if GetTalentTabInfo then
        local _, name, _, _, points = GetTalentTabInfo(index)
        return name, tonumber(points) or 0
    end
    return nil, 0
end

-- Calls handler(aura, index) for each of your buffs ("HELPFUL") or debuffs ("HARMFUL").
function api.ForEachAura(filter, handler)
    if not C_UnitAuras.GetAuraDataByIndex then return end
    for index = 1, 64 do
        local aura = C_UnitAuras.GetAuraDataByIndex("player", index, filter)
        if not aura then return end
        handler(aura, index)
    end
end

-- Whether someone in your group has the buff with this name.
function api.HasBuff(unit, name)
    if C_UnitAuras.GetAuraDataBySpellName then return C_UnitAuras.GetAuraDataBySpellName(unit, name, "HELPFUL") ~= nil end
    if AuraUtil and AuraUtil.FindAuraByName then return AuraUtil.FindAuraByName(name, unit, "HELPFUL") ~= nil end
    return false
end

-- The group's loot: "free", "round", "master", "group" or "need", and with master loot the looter's number in the raid.
local LOOT = { free = { "Freeforall", "freeforall" }, round = { "Roundrobin", "roundrobin" }, master = { "Masterlooter", "master" },
    group = { "Group", "group" }, need = { "Needbeforegreed", "needbeforegreed" } }
local function LootNames() return C_PartyInfo.GetLootMethod and Enum and Enum.LootMethod end
function api.GetLoot()
    local names = LootNames()
    local get = names and C_PartyInfo.GetLootMethod or GetLootMethod
    if not get then return end
    local method, _, master = get()
    for id, words in pairs(LOOT) do if method == (names and names[words[1]] or not names and words[2]) then return id, master end end
end
-- master: the name of who hands it out, for master loot.
function api.SetLoot(id, master)
    local names = LootNames()
    if names and C_PartyInfo.SetLootMethod then
        C_PartyInfo.SetLootMethod(names[LOOT[id][1]], master)
    elseif SetLootMethod then
        SetLootMethod(LOOT[id][2], master)
    end
end

-- A spell's name in the player's language, or nil if the game doesn't have it.
function api.GetSpellName(spellID)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    return GetSpellInfo and (GetSpellInfo(spellID)) or nil
end

-- A hidden tooltip, for what the game only says in one.
local scan
local function Scanner()
    scan = scan or CreateFrame("GameTooltip", "HeroiqueScanTooltip", nil, "GameTooltipTemplate")
    scan:SetOwner(WorldFrame, "ANCHOR_NONE")
    return scan
end

-- The numbers in a buff's own tooltip, in the order they're written.
function api.AuraNumbers(index, filter)
    local scanner = Scanner()
    scanner:ClearLines()
    scanner:SetUnitAura("player", index, filter)
    local line = _G.HeroiqueScanTooltipTextLeft2
    local text = line and line:GetText() or ""
    scanner:Hide()
    local numbers = {}
    for digits in text:gmatch("%d[%d,.]*") do
        -- 1,200 and 1.200 are the same number; 2.5 and 2,5 are another one.
        digits = digits:gsub("[,.]$", ""):gsub("[,.](%d%d%d)", "%1"):gsub(",", ".")
        numbers[#numbers + 1] = tonumber(digits)
    end
    return numbers
end

-- The share of physical damage your armor takes off against an attacker of this level, from 0 to 1.
function api.GetArmorReduction(armor, attackerLevel)
    if C_PaperDollInfo.GetArmorEffectiveness then
        local share = C_PaperDollInfo.GetArmorEffectiveness(armor, attackerLevel)
        if share then return share end
    end
    return math.min(0.75, armor / (armor + 400 + 85 * attackerLevel))
end

function api.HasShield()
    if C_PaperDollInfo.OffhandHasShield then return C_PaperDollInfo.OffhandHasShield() and true or false end
    local link = GetInventoryItemLink("player", 17)
    return link ~= nil and select(4, api.GetItemInfoInstant(link)) == "INVTYPE_SHIELD"
end

function api.GetSecondsUntilWeeklyReset()
    return C_DateAndTime.GetSecondsUntilWeeklyReset and tonumber(C_DateAndTime.GetSecondsUntilWeeklyReset()) or nil
end

function api.GetSecondsUntilDailyReset()
    return C_DateAndTime.GetSecondsUntilDailyReset and tonumber(C_DateAndTime.GetSecondsUntilDailyReset()) or nil
end

function api.IsSeasonOfDiscovery()
    local season = C_Seasons.GetActiveSeason and C_Seasons.GetActiveSeason()
    local discovery = Enum and Enum.SeasonID and (Enum.SeasonID.SeasonOfDiscovery or Enum.SeasonID.Placeholder) or 2
    return season == discovery
end

-- The enchantment ID of the rune on a slot (Season of Discovery), or nil.
function api.GetRune(slot)
    if not (C_Engraving.IsEngravingEnabled and C_Engraving.IsEngravingEnabled()) then return nil end
    local rune = C_Engraving.GetRuneForEquipmentSlot and C_Engraving.GetRuneForEquipmentSlot(slot)
    return rune and rune.itemEnchantmentID or nil
end

function api.PerformEmote(token)
    if C_ChatInfo.PerformEmote then return C_ChatInfo.PerformEmote(token) end
    if DoEmote then return DoEmote(token) end
end

api.GetContainerNumSlots = C_Container.GetContainerNumSlots or GetContainerNumSlots or function() return 0 end
-- Whether any item goes in a bag, not just arrows, herbs or soul shards.
function api.TakesAll(bag)
    local free = C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
    local kind = free and select(2, free(bag))
    return not kind or kind == 0
end
-- The equipment slot a bag sits in, for dropping an item into it.
function api.BagSlot(bag)
    local find = C_Container.ContainerIDToInventoryID or ContainerIDToInventoryID
    return find and find(bag) or 19 + bag
end
api.PickupContainerItem = C_Container.PickupContainerItem or PickupContainerItem
api.GetContainerItemLink = C_Container.GetContainerItemLink or GetContainerItemLink or function() end

-- Whether you can wear or wield an item. Without a way to ask, every item counts: the game refuses the ones you can't use.
function api.CanUseItem(itemID)
    if C_PlayerInfo and C_PlayerInfo.CanUseItem then return C_PlayerInfo.CanUseItem(itemID) and true or false end
    return true
end

-- An amount of money with the game's own coins, for example "1 gold 20 silver".
function api.Money(copper)
    local func = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or GetCoinTextureString
    if func then return func(copper) end
    return ("%d.%02d.%02d"):format(copper / 10000, copper / 100 % 100, copper % 100)
end

-- What repairing one worn item costs. The game only says so through an item tooltip, so a hidden one asks.
function api.GetRepairCost(slotID)
    local scanner = Scanner()
    local hasItem, _, cost = scanner:SetInventoryItem("player", slotID)
    scanner:Hide()
    return hasItem and tonumber(cost) or 0
end
