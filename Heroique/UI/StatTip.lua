local _, ns = ...

-- The tooltip of a stat, wherever it's shown: what it is, where it comes from, what each buff adds, what your gear change did.
local L, ui, stats, api = ns.L, ns.ui, ns.stats, ns.api

local function Tone(better) return better and "panelGood" or "panelBad" end

-- "+50", coloured by whether that's good for you
local function Amount(stat, amount)
    return stats.Change(stat.kind, amount) or "0", Tone((amount > 0) ~= (stat.lower or false))
end

local function BuffRows(t, stat, key)
    local list = ns.buffs.Breakdown(key)
    for _, buff in ipairs(list) do
        local name = buff.name
        if buff.together then name = L.TOGETHER:format(name) end
        if buff.left then name = name .. "  |cff999999" .. stats.Time(buff.left) .. "|r" end
        local text, tone = Amount(stat, buff.amount)
        t:Row(name, text, "text", tone, buff.icon)
    end
    return #list
end

-- Where a stat comes from: talents, gear and each buff. Used by the goals too.
function ns.SourceRows(t, stat)
    local note = stat.from and stat.from(t, stat, ns.reading, ns.state)
    BuffRows(t, stat, stats.Key(stat))
    if note then t:Text(note, "muted") end
end

function ns.StatTip(t, stat)
    local r, s = ns.reading, ns.state
    t:Title(stats.Title(stat), stats.Value(stat))
    local words = stats.Explain(stat)
    if words then t:Text(stats.Fill(words)) end
    local note = stat.note and stat.note(s)
    if note then t:Text(note, "accent") end

    if stat.pair then
        -- Both, with the one the switch is on lit up.
        local boss = stats.Side() == "Boss"
        t:Rule()
        t:Row(L.VERSUS_LEVEL:format(s.level), stats.Value(stat, "Same"), not boss and "accent", not boss and "accent")
        t:Row(stats.Words("VERSUS_BOSS"):format(s.boss), stats.Value(stat, "Boss"), boss and "accent", boss and "accent")
    end
    if stat.extra then
        t:Rule()
        stat.extra(t, r, s)
    end
    if stat.gear then
        if stat.id == "durability" then ns.DurabilityRows(t) end
        return
    end

    local key = stats.Key(stat)
    if stat.from then
        t:Rule()
        ns.SourceRows(t, stat)
    elseif ns.db.buffChanges then
        local total = ns.buffs.total[key]
        -- While a buff hasn't been measured, "without buffs" and "no buffs" could be wrong, so neither is said.
        local sure = not ns.buffs.unsure
        if total or sure then t:Rule() end
        if total then
            if sure then
                t:Row(stat.pair and L.WITHOUT_BUFFS_AT:format(stats.Target()) or L.WITHOUT_BUFFS, stats.Format(stat.kind, (r[key] or 0) - total))
            end
            BuffRows(t, stat, key)
        elseif sure then
            t:Text(L.NO_BUFFS, "muted")
        end
    end

    local change, better, up = stats.GearChange(stat)
    if change then
        t:Rule()
        t:Row(L.GEAR_CHANGE, (up and "+" or "-") .. change, "text", Tone(better))
    end
end

-- Every piece of gear that has worn down, and what repairing costs, where the game says.
function ns.DurabilityRows(t)
    t:Rule()
    local cost, any = 0, false
    for _, definition in ipairs(ns.data.SLOTS) do
        local slot = ns.gear.slots[definition.id]
        if slot and slot.maximum and slot.current < slot.maximum then
            local part = slot.current / slot.maximum
            any = true
            t:Row(slot.name or L.SLOTS[definition.id], ("%d%%"):format(part * 100), "text",
                part <= 0.2 and "panelBad" or part < 0.5 and "accent" or "panelGood")
            cost = cost + api.GetRepairCost(definition.id)
        end
    end
    if not any then return t:Text(L.NOTHING_WORN, "muted") end
    -- At a merchant the game knows the exact price, with any reputation discount.
    if MerchantFrame and MerchantFrame:IsShown() and CanMerchantRepair and CanMerchantRepair() then
        cost = GetRepairAllCost() or cost
    end
    if cost > 0 then
        t:Rule()
        t:Row(L.REPAIR_COST, api.Money(cost), "text")
    end
end
