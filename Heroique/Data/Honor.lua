local _, ns = ...

-- Your honor: what the game reports, plus two things it doesn't keep: how fast you've earned honor since you logged in,
-- and how many dishonorable kills this week has had so far. Both are counted here as they happen.
local api, ranks = ns.api, ns.ranks

local honor = {}
ns.honor = honor

local DAY, WEEK = 86400, 7 * 86400
local SETTLE = 10 -- seconds after logging in before the honor numbers can be trusted
local ready, loginTime = false, 0

local function Kills(func)
    local first, second, third, fourth = 0, 0, 0, 0
    if func then first, second, third, fourth = func() end
    return tonumber(first) or 0, tonumber(second) or 0, tonumber(third) or 0, tonumber(fourth) or 0
end

local function SecondsLeft(read, otherwise)
    local left = read()
    return left and left > 0 and left or otherwise
end

-- Dishonorable kills this week: every rise of today's number, starting over at the weekly reset. The very first time, only
-- today's and yesterday's are known, so the count also remembers when it began.
local function CountDishonorable(now)
    local _, today = Kills(GetPVPSessionStats)
    local weekLeft = SecondsLeft(api.GetSecondsUntilWeeklyReset)
    if not weekLeft then return end
    local week = ns.char.week
    if type(week) ~= "table" or type(week.ends) ~= "number" then
        local dayStart = now + SecondsLeft(api.GetSecondsUntilDailyReset, DAY) - DAY
        local weekStart = now + weekLeft - WEEK
        local _, yesterday = Kills(GetPVPYesterdayStats)
        local count, since = today, dayStart
        if dayStart - 60 > weekStart then count, since = today + yesterday, dayStart - DAY end
        week = { ends = now + weekLeft, count = count, today = today, dayEnds = dayStart + DAY }
        if since - 60 > weekStart then week.since = since end
        ns.char.week = week
        return
    end
    if now >= week.ends then
        week.ends, week.count, week.since, week.today, week.dayEnds = now + weekLeft, 0, nil, 0, 0
    end
    if now >= (week.dayEnds or 0) or today < (week.today or 0) then
        week.today, week.dayEnds = 0, now + SecondsLeft(api.GetSecondsUntilDailyReset, DAY)
    end
    week.count = week.count + math.max(0, today - week.today)
    week.today = today
end

-- Honor gained since you logged in. A /reload carries on with the same session.
local function CountSession(now)
    local _, earned = Kills(GetPVPThisWeekStats)
    local session = ns.char.session
    if type(session) ~= "table" or type(session.start) ~= "number" then
        session = { start = now, gained = 0 }
        ns.char.session = session
    end
    if session.last and earned > session.last then session.gained = session.gained + earned - session.last end
    session.last = earned
end

local function Update()
    if not ready or not ns.char then return end
    local now = GetServerTime()
    CountDishonorable(now)
    CountSession(now)
    ns.Fire("HonorChanged")
end

ns.On("PLAYER_ENTERING_WORLD", function(isLogin)
    if isLogin then ns.char.session = nil end
    if ready then return end
    loginTime = GetServerTime()
    C_Timer.After(isLogin and SETTLE or 1, function()
        ready = true
        if isLogin then ns.char.session = { start = loginTime, gained = 0 } end
        Update()
    end)
end)
for _, event in ipairs({ "PLAYER_PVP_KILLS_CHANGED", "PLAYER_PVP_RANK_CHANGED", "CHAT_MSG_COMBAT_HONOR_GAIN" }) do
    ns.On(event, function() ns.Soon("honor", 0.5, Update) end)
end

-- Everything the Honor page shows, in one table that's reused.
local now = {}
function honor.Read()
    local rankNumber = 0
    if UnitPVPRank and GetPVPRankInfo then rankNumber = select(2, GetPVPRankInfo(UnitPVPRank("player"))) or 0 end
    now.rank = rankNumber
    now.progress = rankNumber > 0 and api.Number(GetPVPRankProgress) or 0
    now.points = ranks.Points(rankNumber, now.progress)
    now.level = UnitLevel("player")
    now.todayHK, now.todayDK = Kills(GetPVPSessionStats)
    now.weekHK, now.weekHonor = Kills(GetPVPThisWeekStats)
    now.lastHK, now.lastDK, now.lastHonor = Kills(GetPVPLastWeekStats)
    now.lifeHK, now.lifeDK, now.highest = Kills(GetPVPLifetimeStats)
    now.highest = now.highest > 0 and select(2, GetPVPRankInfo(now.highest)) or 0
    local week = ns.char.week
    now.weekDK, now.weekSince = type(week) == "table" and week.count or nil, type(week) == "table" and week.since or nil
    local session = ns.char.session
    now.gained = type(session) == "table" and session.gained or 0
    now.played = type(session) == "table" and math.max(0, GetServerTime() - session.start) or 0
    -- Ten minutes is little enough to be useful and long enough not to be nonsense. The rate is rounded, so it doesn't
    -- flicker by a few honor every second and the page and its tooltip always agree.
    now.pace = nil
    if now.gained > 0 and now.played >= 600 then
        local rate = now.gained / now.played * 3600
        local step = rate >= 1000 and 100 or 10
        now.pace = math.max(step, math.floor(rate / step + 0.5) * step)
    end
    now.reset = SecondsLeft(api.GetSecondsUntilWeeklyReset)
    return now
end
