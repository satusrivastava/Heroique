local _, ns = ...

-- The buffs a raid hands out, and who's without them. Each is known by one rank of its spell and one of the version for a
-- whole group; the names come from the game and are the same for every rank.
local api, data = ns.api, ns.data

-- class: who can give it. mana: only counts for classes with mana. seen: needs a talent or a certain fight, so it only shows
-- once someone has it. title: a name of our own, for a buff that comes in several kinds.
data.RAID_BUFFS = {
    { class = "PRIEST", 1243, 21562 }, -- Power Word: Fortitude, Prayer of Fortitude
    { class = "DRUID", 1126, 21849 }, -- Mark of the Wild, Gift of the Wild
    { class = "MAGE", mana = true, 1459, 23028 }, -- Arcane Intellect, Arcane Brilliance
    { class = "PRIEST", mana = true, seen = true, 14752, 27681 }, -- Divine Spirit, Prayer of Spirit
    { class = "PRIEST", seen = true, 976, 27683 }, -- Shadow Protection, Prayer of Shadow Protection
    -- Any one of them: Might, Wisdom, Kings, Salvation, Light, Sanctuary, and the greater ones
    { class = "PALADIN", title = "BLESSINGS", 19740, 19742, 20217, 1038, 19977, 20911, 25782, 25894, 25898, 25895, 25890, 25899 },
}
local NO_MANA = { WARRIOR = true, ROGUE = true }

local buffs = {}
ns.raidBuffs = buffs
local found = {} -- by name: found[name][n] is whether they have the n-th buff of the list, and .near whether you could see them
local stale = {} -- the names whose buffs changed since

local function Look(member)
    local has = found[member.full] or {}
    found[member.full], stale[member.full] = has, nil
    has.near = UnitIsVisible(member.unit) and true or false
    for index, buff in ipairs(data.RAID_BUFFS) do
        has[index] = false
        for _, spell in ipairs(buff) do
            local name = api.GetSpellName(spell)
            if name and api.HasBuff(member.unit, name) then
                has[index] = true
                break
            end
        end
    end
end

-- Someone's buffs changed, or everyone's when no name is given.
function buffs.Changed(full)
    if full then stale[full] = true else wipe(found) end
end

-- Whether someone came near or went too far away to see since they were last looked at.
function buffs.Moved(member)
    local has = found[member.full]
    return has ~= nil and has.near ~= (UnitIsVisible(member.unit) and true or false)
end

-- raid: the members. Returns { title, have, need, missing = { member, ... } } for each buff someone here can give, and how many
-- people are too far away to tell. Only those alive and online count.
function buffs.Read(raid)
    local givers, checked, far = {}, {}, 0
    for _, member in ipairs(raid) do
        if member.online then
            if member.file then givers[member.file] = true end
            if not member.dead then
                if not found[member.full] or stale[member.full] or buffs.Moved(member) then Look(member) end
                checked[#checked + 1] = member
                if not found[member.full].near then far = far + 1 end
            end
        end
    end
    local rows = {}
    for index, buff in ipairs(data.RAID_BUFFS) do
        local row = { have = 0, need = 0, missing = {} }
        for _, member in ipairs(checked) do
            local has = found[member.full]
            -- Someone far away who seems to have nothing may well have it.
            if (has[index] or has.near) and not (buff.mana and NO_MANA[member.file]) then
                row.need = row.need + 1
                if has[index] then row.have = row.have + 1 else row.missing[#row.missing + 1] = member end
            end
        end
        if givers[buff.class] and row.need > 0 and (row.have > 0 or not buff.seen) then
            row.title = buff.title and ns.L.PANELS.SOCIAL[buff.title] or api.GetSpellName(buff[1])
            if row.title then rows[#rows + 1] = row end
        end
    end
    return rows, far
end
