local _, ns = ...

-- Honor ranks: what this week's honor will do at the reset, and the quickest way to a rank.
--
-- The rules were worked out by the community and are ported from ClassicEraHonorCalculator by soFFe (MIT License, see
-- CREDITS.md). A rank is a number of rank points: rank 14 starts at 60,000. Each honor amount below is a step, and at most
-- four steps past your rank count in one week.
local ranks = {}
ns.ranks = ranks

local MAX_RANK, MAX_POINTS, STEPS_A_WEEK = 14, 65000, 4
local POINTS = { 0, 2000, 5000, 10000, 15000, 20000, 25000, 30000, 35000, 40000, 45000, 50000, 55000, 60000 }
local HONOR = { 0, 4500, 11250, 22500, 33750, 45000, 77500, 110000, 142500, 175000, 256250, 337500, 418750, 500000 }
local SHARE = { 1, 1, 1, 0.8, 0.8, 0.8, 0.7, 0.7, 0.6, 0.5, 0.5, 0.4, 0.4, 0.34 }
-- The first step of a week can't give more than this from rank 9 or 11.
local FIRST_STEP_CAP = { [9] = 3000, [11] = 2500 }
-- Extra points for reaching one, two, three or four steps.
local BONUS = { [6] = { 0, 0, 0, 500 }, [7] = { 0, 0, 500, 500 }, [8] = { 0, 500, 500, 1000 }, [9] = { 0, 0, 500, 500 },
    [10] = { 0, 500, 500, 500 } }
-- Below level 60 your rank can't go past a limit. The numbers are player estimates.
local LEVEL_CAP = { [30] = 6600, [31] = 7500, [32] = 8400, [33] = 9300, [34] = 10200, [35] = 11100, [36] = 12300,
    [37] = 13500, [38] = 14700, [39] = 15900, [40] = 17400, [41] = 18900, [42] = 20400, [43] = 21900, [44] = 24000,
    [45] = 26100, [46] = 28200, [47] = 30300, [48] = 32400, [49] = 34500, [50] = 36600, [51] = 38700, [52] = 40800,
    [53] = 43200, [54] = 45600, [55] = 48000, [56] = 50400, [57] = 52800, [58] = 55200, [59] = 60000 }

ranks.MAX_RANK, ranks.KILLS_NEEDED = MAX_RANK, 15
ranks.HONOR, ranks.POINTS = HONOR, POINTS

function ranks.LevelCap(level)
    if level >= 60 then return MAX_POINTS end
    return LEVEL_CAP[level] or 6000
end

-- Rank points from what the game shows: a rank and how far along it you are, from 0 to 1. No rank yet counts as rank 1's start.
function ranks.Points(rank, progress)
    rank = math.max(1, math.min(MAX_RANK, rank))
    return POINTS[rank] + ((POINTS[rank + 1] or MAX_POINTS) - POINTS[rank]) * math.max(0, math.min(1, progress or 0))
end

function ranks.FromPoints(points)
    local rank = 1
    for index = 2, MAX_RANK do if points >= POINTS[index] then rank = index end end
    return rank, (points - POINTS[rank]) / ((POINTS[rank + 1] or MAX_POINTS) - POINTS[rank])
end

local function Step(from, rank, progress)
    local size = POINTS[from + 1] - POINTS[from]
    local gain = size * SHARE[from + 1]
    if from ~= rank then return gain end
    return math.min(FIRST_STEP_CAP[rank] or gain, size * (1 - progress))
end

-- Rank points gained for a week's honor.
function ranks.Gain(points, honor)
    local rank, progress = ranks.FromPoints(points)
    local reached = 0
    for index = rank, math.min(rank + STEPS_A_WEEK, MAX_RANK) do
        if honor >= HONOR[index] then reached = index end
    end
    if reached == 0 then return 0 end
    -- Honor for just your own rank already pays out the first step towards the next.
    local last, gain = math.min(math.max(reached, rank + 1), MAX_RANK), 0
    if rank == MAX_RANK then return 0 end
    for index = rank, last - 1 do gain = gain + Step(index, rank, progress) end
    local bonus = BONUS[rank]
    return gain + (bonus and bonus[math.max(1, reached - rank)] or 0)
end

function ranks.After(points, honor, level)
    return math.max(points, math.min(points + ranks.Gain(points, honor), ranks.LevelCap(level)))
end

-- The honor amounts worth aiming for this week and where each one takes you: { honor, points }, smallest first.
function ranks.Steps(points, level)
    local rank = ranks.FromPoints(points)
    local list, last = {}, points
    for index = rank, math.min(rank + STEPS_A_WEEK, MAX_RANK) do
        local after = ranks.After(points, HONOR[index], level)
        if after > last + 0.5 then
            list[#list + 1] = { honor = HONOR[index], points = after }
            last = after
        end
    end
    return list
end

-- The fewest weeks to a rank, and among those the least honor. soFar: honor already earned this week. limit: the most you
-- want to earn in a week. Returns a list of weeks { honor, points }, or nil if the limit or your level keeps it out of reach.
local MAX_WEEKS = 40
function ranks.Plan(points, soFar, goal, limit, level)
    local target = POINTS[goal]
    if points >= target then return {} end
    if ranks.LevelCap(level) < target then return nil, "level" end
    -- Goes week by week through every place you could stand, keeping the cheapest way to each.
    local places = { { points = points, honor = 0 } }
    for week = 1, MAX_WEEKS do
        local nextPlaces, best = {}, nil
        for _, place in ipairs(places) do
            local options = ranks.Steps(place.points, level)
            if week == 1 then
                -- Honor you already have is spent; it also counts as a choice of its own.
                local open = { { honor = soFar, points = ranks.After(place.points, soFar, level) } }
                for _, option in ipairs(options) do if option.honor > soFar then open[#open + 1] = option end end
                options = open
            end
            for _, option in ipairs(options) do
                if option.honor <= math.max(limit, week == 1 and soFar or 0) then
                    local key, total = math.floor(option.points + 0.5), place.honor + option.honor
                    local known = nextPlaces[key]
                    if not known or total < known.honor then
                        known = { points = option.points, honor = total, week = option.honor, from = place }
                        nextPlaces[key] = known
                    end
                    if option.points >= target and (not best or total < best.honor) then best = known end
                end
            end
        end
        if best then
            local path = {}
            while best.from do
                table.insert(path, 1, { honor = best.week, points = best.points, before = best.from.points })
                best = best.from
            end
            return path
        end
        places = {}
        local further = false
        for _, place in pairs(nextPlaces) do
            places[#places + 1] = place
            if place.points > points + 0.5 then further = true end
        end
        if not further and week > 1 or #places == 0 then return nil, "limit" end
    end
    return nil, "limit"
end

-- "Knight-Lieutenant": the game's own name for a rank, for your faction. Rank 1 is number 5 to the game.
function ranks.Name(rank)
    if rank < 1 then return ns.L.NO_RANK end
    return (GetPVPRankInfo(rank + 4, "player")) or ns.L.RANK:format(rank)
end

function ranks.Badge(rank)
    return rank >= 1 and ("Interface\\PvPRankBadges\\PvPRank%02d"):format(rank) or nil
end
