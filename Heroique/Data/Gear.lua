local _, ns = ...

-- Reads what you're wearing into ns.gear. It only runs again when your equipment changes, or when the game finishes
-- loading an item it hadn't seen yet.
local api, data = ns.api, ns.data

local gear = { slots = {}, itemLevel = 0, durability = 100, signature = "" }
ns.gear = gear

local function CountWorn(items)
    local worn, wanted = 0, {}
    for _, id in ipairs(items) do wanted[id] = true end
    for _, slot in pairs(gear.slots) do
        if slot.itemID and wanted[slot.itemID] then worn = worn + 1 end
    end
    return worn
end
gear.CountWorn = CountWorn

function gear.Read()
    local total, places, worn, full, pending = 0, 0, 0, 0, false
    local signature = {}
    gear.mp5, gear.twoHanded = 0, false

    for _, definition in ipairs(data.SLOTS) do
        local slot = gear.slots[definition.id] or {}
        gear.slots[definition.id] = slot
        local link = GetInventoryItemLink("player", definition.id)
        slot.link, slot.itemID, slot.level, slot.quality, slot.name = link, nil, nil, nil, nil
        slot.subType = nil
        slot.current, slot.maximum = nil, nil

        if link then
            local itemID, _, subType, location, _, classID, subclassID = api.GetItemInfoInstant(link)
            local name, _, quality = api.GetItemInfo(link)
            slot.itemID, slot.subType = itemID, subType
            slot.name, slot.quality = name, quality or GetInventoryItemQuality and GetInventoryItemQuality("player", definition.id)
            slot.classID, slot.subclassID = classID, subclassID
            if name then slot.level = api.GetItemLevel(link) else pending = true end

            local enchant = tonumber(link:match("item:%d+:(%d+)"))
            slot.enchant = enchant and enchant > 0 and enchant or nil

            if definition.id == 16 and location == "INVTYPE_2HWEAPON" then gear.twoHanded = true end
            local stats = api.GetItemStats(link)
            if stats and stats.ITEM_MOD_POWER_REGEN0_SHORT then
                -- The game reports one less than the item gives.
                gear.mp5 = gear.mp5 + stats.ITEM_MOD_POWER_REGEN0_SHORT + 1
            end
            gear.mp5 = gear.mp5 + (data.MP5_ENCHANTS[slot.enchant] or 0)

            local current, maximum = GetInventoryItemDurability(definition.id)
            if current and maximum and maximum > 0 then
                slot.current, slot.maximum = current, maximum
                worn, full = worn + current, full + maximum
            end
        end
        signature[#signature + 1] = link or "-"

        if not definition.cosmetic then
            places = places + 1
            total = total + (slot.level or 0)
        end
    end

    -- A two-handed weapon fills both hands.
    if gear.twoHanded then total = total + (gear.slots[16].level or 0) end
    gear.itemLevel = places > 0 and total / places or 0
    gear.durability = full > 0 and worn / full * 100 or 100
    gear.pending = pending

    local _, class = UnitClass("player")
    for _, set in ipairs(data.MP5_SETS) do
        if (not set.class or set.class == class) and CountWorn(set.items) >= set.need then gear.mp5 = gear.mp5 + set.mp5 end
    end
    gear.signature = table.concat(signature, "|")
end
