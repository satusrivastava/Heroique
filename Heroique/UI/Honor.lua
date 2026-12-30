local _, ns = ...

-- The Honor page: where you stand on the left, and beside it the planner: where this week's honor takes you and the quickest
-- way to the rank you want. The planner folds away like the stats do, and Simple view leaves it out.
local theme, ui, L, stats, ranks, honor = ns.theme, ns.ui, ns.L, ns.stats, ns.ranks, ns.honor

local PAD, GAP, SIDE = 14, 10, 236
local page = { id = "honor", blizzard = "HonorFrame", label = L.TAB_HONOR, wide = true, folds = true }
local side, main, now, group
local CARDS = { "result", "path" }
local sideWidth = SIDE
local what -- { rank, percent, honor } while trying out "what if"

function page.Available() return not HonorSystemEnabled or HonorSystemEnabled() and true or false end

-- Words ------------------------------------------------------------------------------------------
local function At(points)
    local rank, part = ranks.FromPoints(points)
    return L.RANK_AT:format(rank, math.floor(part * 100 + 0.01))
end

-- "2 days 3 hours", "1 hour 55 minutes"
local function Words(seconds)
    local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
    local days, hours = math.floor(minutes / 1440), math.floor(minutes % 1440 / 60)
    minutes = minutes % 60
    local function One(key, count) return count > 0 and (count == 1 and L.TIME_ONE[key] or L.TIME_MANY[key]:format(count)) or nil end
    local first, second
    if days > 0 then
        first, second = One("day", days), One("hour", hours)
    elseif hours > 0 then
        first, second = One("hour", hours), One("minute", minutes)
    else
        first = One("minute", minutes)
    end
    return second and first .. " " .. second or first
end
honor.Words = Words

-- What the page works with: your own numbers, or the ones you're trying out.
local function Standing()
    if what then return ranks.Points(what.rank, what.percent / 100), what.honor, now.level end
    return now.points, now.weekHonor, now.level
end

-- The left side ----------------------------------------------------------------------------------
local ROWS = {
    { "week", {
        { "HK", function() return stats.Comma(now.weekHK) end, function(t) t:Text(L.HONOR_TIPS.HK:format(ranks.KILLS_NEEDED)) end },
        { "DK", function() return now.weekDK and stats.Comma(now.weekDK) or L.NOT_YET end, function(t)
            t:Text(L.HONOR_TIPS.DK)
            t:Text(L.HONOR_TIPS.DK_WEEK, "muted")
            if now.weekSince then t:Text(L.HONOR_TIPS.DK_SINCE:format(date(L.DATE, now.weekSince)), "muted") end
        end, function() return (now.weekDK or 0) > 0 and "panelBad" end,
        function() return now.weekSince and L.SINCE:format(date(L.DATE, now.weekSince)) end },
        { "HONOR", function() return stats.Comma(now.weekHonor) end, function(t) t:Text(L.HONOR_TIPS.HONOR) end },
        { "SESSION", function() return stats.Comma(now.gained) end, function(t) page.PaceRows(t) end, nil,
            function() return now.pace and L.AN_HOUR:format(stats.Comma(now.pace)) end },
        -- The planner says this at its top; without it, it's here.
        { "AFTER", function() return At(ranks.After(now.points, now.weekHonor, now.level)) end,
            function(t) t:Text(L.HONOR_TIPS.AFTER) end, when = function() return ns.window:IsFolded() end },
    } },
    { "today", {
        { "HK", function() return stats.Comma(now.todayHK) end },
        { "DK", function() return stats.Comma(now.todayDK) end, function(t) t:Text(L.HONOR_TIPS.DK) end,
            function() return now.todayDK > 0 and "panelBad" end },
    } },
    { "last", {
        { "HK", function() return stats.Comma(now.lastHK) end },
        { "DK", function() return stats.Comma(now.lastDK) end, function(t) t:Text(L.HONOR_TIPS.DK) end,
            function() return now.lastDK > 0 and "panelBad" end },
        { "HONOR", function() return stats.Comma(now.lastHonor) end },
    } },
    { "life", {
        { "HK", function() return stats.Comma(now.lifeHK) end },
        { "DK", function() return stats.Comma(now.lifeDK) end, function(t) t:Text(L.HONOR_TIPS.DK) end,
            function() return now.lifeDK > 0 and "panelBad" end },
        { "HIGHEST", function() return ranks.Name(now.highest) end },
    } },
}

function page.PaceRows(t)
    t:Row(L.PACE_EARNED, stats.Comma(now.gained))
    t:Row(L.PACE_PLAYED, now.played >= 60 and Words(now.played) or L.LESS_THAN_A_MINUTE)
    if now.pace then
        t:Row(L.PACE_RATE, L.AN_HOUR:format(stats.Comma(now.pace)), "accent", "accent")
    else
        t:Text(L.PACE_WAIT, "muted")
    end
end

local function BuildSide(parent)
    side = CreateFrame("Frame", nil, parent)
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT")
    side:SetWidth(SIDE)
    theme.Fade(theme.Block(side, "panelTop"), "panelTop", "panelBottom")
    local line = theme.Line(side, "divider", false)
    line:SetPoint("TOPRIGHT")
    line:SetPoint("BOTTOMRIGHT")
    local glow = theme.Texture(side, "BORDER")
    glow:SetTexture(theme.MEDIA .. "Glow")
    glow:SetSize(200, 200)
    glow:SetPoint("CENTER", side, "TOP", 0, -48)
    theme.Tint(glow, "accent", 0.22)
    side.badge = theme.Texture(side, "ARTWORK")
    side.badge:SetSize(52, 52)
    side.badge:SetPoint("TOP", 0, -14)
    side.rank = theme.Label(side, "Name", "accent", "CENTER")
    side.rank:SetPoint("TOPLEFT", 8, -70)
    side.rank:SetPoint("TOPRIGHT", -8, -70)
    side.about = theme.Label(side, "Small", "muted", "CENTER")
    side.about:SetPoint("TOPLEFT", 6, -94)
    side.about:SetPoint("TOPRIGHT", -6, -94)
    side.bar = ui.Bar(side, 8)
    side.bar:SetPoint("TOPLEFT", 26, -113)
    side.bar:SetPoint("TOPRIGHT", -26, -113)
    side.hit = CreateFrame("Frame", nil, side)
    side.hit:SetPoint("TOPLEFT", 10, -10)
    side.hit:SetPoint("BOTTOMRIGHT", side, "TOPRIGHT", -10, -124)
    ui.Hover(side.hit, function(t)
        t:Title(ranks.Name(now.rank), now.rank > 0 and L.RANK:format(now.rank) or nil)
        t:Text(L.RANK_TIP)
    end)
    side.scroll = ui.Scroll(side)
    side.scroll:SetPoint("TOPLEFT", PAD, -128)
    side.scroll:SetPoint("BOTTOMRIGHT", -4, 8)
    side.sections = {}
    for index, section in ipairs(ROWS) do
        local block = { title = theme.Label(side.scroll.content, "Title", "accent"),
            rule = theme.Line(side.scroll.content, "panelRule", true), rows = {} }
        block.title:SetText(L.HONOR_SECTIONS[section[1]])
        for place, data in ipairs(section[2]) do
            local row = CreateFrame("Frame", nil, side.scroll.content)
            row.label = theme.Label(row, "Body", "muted")
            row.label:SetPoint("LEFT")
            row.value = theme.Label(row, "Number", "text", "RIGHT")
            row.value:SetPoint("RIGHT")
            row.note = theme.Label(row, "Small", "muted")
            row.note:SetPoint("LEFT", row.label, "RIGHT", 5, 0)
            row.label:SetText(L.HONOR_ROWS[data[1]])
            row.data = data
            ui.Hover(row, function(t)
                t:Title(L.HONOR_ROWS[data[1]], data[2]())
                if data[3] then data[3](t) end
            end)
            block.rows[place] = row
        end
        side.sections[index] = block
    end
end

local function UpdateSide()
    local badge = ranks.Badge(now.rank)
    side.badge:SetShown(badge ~= nil)
    if badge then side.badge:SetTexture(badge) end
    side.rank:SetText(ranks.Name(now.rank))
    side.about:SetText(now.rank < 1 and L.NO_RANK_YET or now.rank >= ranks.MAX_RANK and L.TOP_RANK
        or L.RANK_PROGRESS:format(now.rank, math.floor(now.progress * 100), ranks.Name(now.rank + 1)))
    side.bar:SetPart(now.rank >= ranks.MAX_RANK and 1 or now.progress, "accent")
    side:SetWidth(sideWidth)
    theme.Shrink(side.rank, sideWidth - 16)
    theme.Shrink(side.about, sideWidth - 16)
    -- Each line starts where the one above ends, whatever the text size.
    local down = 70 + math.ceil(side.rank:GetStringHeight()) + 5
    side.about:SetPoint("TOPLEFT", 6, -down)
    side.about:SetPoint("TOPRIGHT", -6, -down)
    down = down + math.ceil(side.about:GetStringHeight()) + 7
    side.bar:SetPoint("TOPLEFT", 26, -down)
    side.bar:SetPoint("TOPRIGHT", -26, -down)
    side.hit:SetPoint("BOTTOMRIGHT", side, "TOPRIGHT", -10, -down - 11)
    side.scroll:SetPoint("TOPLEFT", PAD, -down - 18)
    local y, height, width = 0, math.floor(18 * theme.TextScale()), sideWidth - PAD * 2
    for _, block in ipairs(side.sections) do
        block.title:SetPoint("TOPLEFT", 0, -y)
        block.rule:SetPoint("TOPLEFT", 0, -y - math.floor(18 * theme.TextScale()))
        block.rule:SetWidth(width)
        y = y + math.floor(18 * theme.TextScale()) + 4
        for _, row in ipairs(block.rows) do
            local data = row.data
            local shown = not data.when or data.when()
            row:SetShown(shown)
            if shown then
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetSize(width, height)
                row.value:SetText(data[2]())
                theme.Ink(row.value, data[4] and data[4]() or "text")
                row.note:SetText(data[5] and data[5]() or "")
                -- The note goes when there's no room for it. The tooltip says the same.
                local room = width - row.label:GetUnboundedStringWidth() - row.value:GetUnboundedStringWidth() - 13
                row.note:SetShown(theme.TextWidth(row.note) * 0.7 <= room)
                theme.Shrink(row.note, room)
                y = y + height
            end
        end
        y = y + 9
    end
    side.scroll.content:SetWidth(width)
    side.scroll:SetContentHeight(y - 9)
end

-- The tools at the top ---------------------------------------------------------------------------
local function GoalItems()
    local items = {}
    for rank = ranks.MAX_RANK, 2, -1 do
        items[#items + 1] = { text = L.RANK_NAMED:format(rank, ranks.Name(rank)), selected = ns.char.honor.goal == rank,
            run = function() ns.char.honor.goal = rank page.Update() end }
    end
    return items
end

local function LimitItems()
    local items = {}
    for rank = #ranks.HONOR, 2, -1 do
        local amount = ranks.HONOR[rank]
        items[#items + 1] = { text = L.LIMIT_ITEM:format(stats.Comma(amount)), selected = ns.char.honor.limit == amount,
            note = rank == #ranks.HONOR and L.LIMIT_MOST or nil,
            run = function() ns.char.honor.limit = amount page.Update() end }
    end
    return items
end

local function SetWhatIf(on)
    if on then
        what = { rank = math.max(1, now.rank), percent = math.floor(now.progress * 100), honor = math.floor(now.weekHonor) }
    else
        what = nil
    end
    page.Update()
end

local function BuildTools()
    main.goal = ui.Dropdown(main, 200, function()
        return L.GOAL_RANK:format(ns.char.honor.goal, ranks.Name(ns.char.honor.goal))
    end, GoalItems)
    main.limit = ui.Dropdown(main, 200, function() return L.LIMIT:format(stats.Comma(ns.char.honor.limit)) end, LimitItems)
    ui.Explain(main.limit, L.LIMIT_TITLE, L.LIMIT_TIP, "above")
    main.what = ui.Button(main, L.WHAT_IF, 80, function() SetWhatIf(not what) end)
    ui.Explain(main.what, L.WHAT_IF_TITLE, L.WHAT_IF_TIP, "above")

    -- "What if": your rank, how far along it, and this week's honor, all yours to change.
    local strip = CreateFrame("Frame", nil, main)
    main.strip = strip
    strip:SetHeight(56)
    theme.Block(strip, "active", "BACKGROUND", 0, 0.55)
    theme.Border(strip, "accent", 1, "BORDER", 0.6)
    strip.fields = {}
    for index, data in ipairs({ { "rank", L.WHAT_RANK, { low = 1, high = 14, width = 40 } },
        { "percent", L.WHAT_PERCENT, { low = 0, high = 99, step = 5, suffix = "%", width = 48 } },
        { "honor", L.WHAT_HONOR, { low = 0, high = 999999, step = 5000, width = 74 } } }) do
        local field = ui.Number(strip, function() return what and what[data[1]] or 0 end, function(value)
            if what then
                what[data[1]] = value
                page.Update()
            end
        end, data[3])
        field.caption = theme.Label(strip, "Small", "text")
        field.caption:SetText(data[2])
        field.caption:SetPoint("BOTTOMLEFT", field, "TOPLEFT", 1, 3)
        field:SetPoint("BOTTOMLEFT", 10 + ({ 0, 106, 220 })[index], 7)
        strip.fields[index] = field
    end
end

-- After the reset --------------------------------------------------------------------------------
local function BuildResult()
    local card = ui.Card(main)
    main.result = card
    group:Dress(card, "result", { title = L.RESULT_BOX, tip = L.RESULT_TIP })
    card.title:SetPoint("RIGHT", card.note, "LEFT", -8, 0)
    card.line = theme.Label(card, "Body", "cardMuted")
    card.line:SetPoint("TOPLEFT", 11, -37)
    card.line:SetWordWrap(true)
    card.lineHit = CreateFrame("Frame", nil, card)
    card.lineHit:SetAllPoints(card.line)
    ui.Hover(card.lineHit, function(t)
        if what then return end
        t:Title(L.PACE_TITLE)
        page.PaceRows(t)
        if now.pace and card.missing then
            t:Rule()
            t:Row(L.PACE_MISSING, stats.Comma(card.missing))
            t:Row(L.PACE_TIME, Words(card.missing / now.pace * 3600), "accent", "accent")
        end
    end, "above")
    card.track = ui.Bar(card, 9)
    card.steps = {}
    for index = 1, 5 do
        local step = CreateFrame("Frame", nil, card)
        step:SetSize(17, 17)
        step:SetFrameLevel(card.track:GetFrameLevel() + 3)
        step.back = theme.Block(step, "cardField")
        step.edge = theme.Border(step, "chip", 1, "OVERLAY")
        step.tick = theme.Icon(step, "IconCheck", 12, "cardField", "OVERLAY")
        step.tick:SetPoint("CENTER")
        step.amount = theme.Label(step, "Number", "cardText", "CENTER")
        step.amount:SetPoint("BOTTOM", step, "TOP", 0, 4)
        step.rank = theme.Label(step, "Small", "cardMuted", "CENTER")
        step.rank:SetPoint("TOP", step, "BOTTOM", 0, -4)
        ui.Hover(step, function(t)
            local data = step.data
            t:Title(L.STEP_TITLE:format(stats.Comma(data.honor)))
            t:Text(L.STEP_TIP:format(At(data.points), ranks.Name((ranks.FromPoints(data.points)))))
            local _, earned = Standing()
            if data.honor > earned then
                t:Rule()
                t:Row(L.PACE_MISSING, stats.Comma(data.honor - earned))
                if now.pace and not what then t:Row(L.PACE_TIME, Words((data.honor - earned) / now.pace * 3600)) end
            end
        end, "above")
        card.steps[index] = step
    end
end

local function UpdateResult(width)
    local card = main.result
    local points, earned, level = Standing()
    local after = ranks.After(points, earned, level)
    local steps = ranks.Steps(points, level)
    local rank = ranks.FromPoints(after)
    card.title:SetText((what and L.WHAT_AFTER or L.AFTER_RESET):format(rank, ranks.Name(rank),
        math.floor(select(2, ranks.FromPoints(after)) * 100 + 0.01)))
    card.note:SetText(not what and now.reset and L.RESETS_IN:format(Words(now.reset)) or "")

    local following
    for _, step in ipairs(steps) do if step.honor > earned then following = step break end end
    local words
    card.missing = nil
    if not what and now.weekHK < ranks.KILLS_NEEDED and earned > 0 then
        words = L.NEED_KILLS:format(ranks.KILLS_NEEDED, now.weekHK)
    elseif following then
        card.missing = following.honor - earned
        words = L.MORE_HONOR:format(stats.Comma(card.missing), At(following.points))
        if now.pace and not what then
            words = words .. " " .. L.AT_PACE:format(Words(card.missing / now.pace * 3600), stats.Comma(now.pace))
        end
    elseif #steps == 0 then
        words = level < 60 and L.LEVEL_LIMIT or L.NOTHING_LEFT
    else
        words = L.WEEK_DONE
    end
    theme.Shrink(card.title, width - 37 - 8 - card.note:GetUnboundedStringWidth())
    card:SetWidth(width)
    -- Its own width, before measuring: the first time, the card has no place yet and the words would wrap to nothing.
    card.line:SetWidth(width - 22)
    card.line:SetText(words)

    -- The steps are spread evenly, so their labels never run into each other.
    local y = 37 + math.ceil(card.line:GetStringHeight()) + math.floor(26 * theme.TextScale())
    local inner = width - 22
    card.track:SetShown(#steps > 0)
    if #steps > 0 then
        local gap = (inner - 34) / #steps
        card.track:SetPoint("TOPLEFT", 11, -y - 4)
        card.track:SetWidth(gap * #steps)
        local part, before = 1, 0
        for index, step in ipairs(steps) do
            if earned < step.honor then
                part = (index - 1 + (earned - before) / (step.honor - before)) / #steps
                break
            end
            before = step.honor
        end
        card.track:SetPart(part, "ink")
        for index, mark in ipairs(card.steps) do
            local step = steps[index]
            mark:SetShown(step ~= nil)
            if step then
                local done = earned >= step.honor
                mark.data = step
                mark:SetPoint("CENTER", card.track, "LEFT", gap * index, 0)
                theme.Paint(mark.back, done and "good" or "cardField")
                mark.edge:Paint(done and "good" or "chip")
                mark.tick:SetShown(done)
                mark.amount:SetText(stats.Comma(step.honor))
                mark.rank:SetText(At(step.points))
            end
        end
        y = y + 26 + math.floor(18 * theme.TextScale())
    else
        for _, mark in ipairs(card.steps) do mark:Hide() end
        y = y - math.floor(14 * theme.TextScale())
    end
    return y
end

-- The path to your goal --------------------------------------------------------------------------
local function BuildPath()
    local card = ui.Card(main)
    main.path = card
    group:Dress(card, "path", { title = L.PATH_BOX, tip = L.PATH_TIP })
    card.title:SetPoint("RIGHT", card.note, "LEFT", -8, 0)
    card.scroll = ui.Scroll(card)
    card.scroll:SetPoint("TOPLEFT", 11, -35)
    card.scroll:SetPoint("BOTTOMRIGHT", -2, 8)
    card.words = theme.Label(card, "Body", "cardMuted")
    card.words:SetPoint("TOPLEFT", 11, -38)
    card.words:SetPoint("RIGHT", -11, 0)
    card.words:SetWordWrap(true)
    card.weeks = {}
end

local function Week(index)
    local card = main.path
    local row = card.weeks[index]
    if row then return row end
    row = CreateFrame("Frame", nil, card.scroll.content)
    row.label = theme.Label(row, "Body", "cardMuted")
    row.label:SetPoint("LEFT")
    row.track = CreateFrame("Frame", nil, row)
    row.track:SetHeight(8)
    theme.Block(row.track, "cardField")
    row.fill = theme.Texture(row.track, "ARTWORK")
    row.fill:SetHeight(8)
    theme.Paint(row.fill, "ink")
    row.done = theme.Texture(row.track, "BORDER")
    row.done:SetHeight(8)
    row.done:SetPoint("LEFT")
    theme.Paint(row.done, "ink", 0.3)
    theme.Gloss(row.fill)
    theme.Border(row.track, "black", 1, "OVERLAY", 0.7)
    row.honor = theme.Label(row, "Number", "cardText", "RIGHT")
    row.rank = theme.Label(row, "Small", "cardMuted")
    ui.Hover(row, function(t)
        local week = row.week
        t:Title(row.label:GetText())
        t:Row(L.WEEK_HONOR, stats.Comma(week.honor))
        t:Row(L.WEEK_FROM, At(week.before))
        t:Row(L.WEEK_TO, At(week.points), "accent", "accent")
        t:Text(ranks.Name((ranks.FromPoints(week.points))), "muted")
    end, "above")
    card.weeks[index] = row
    return row
end

local function UpdatePath(width)
    local card = main.path
    card:SetWidth(width)
    local points, earned, level = Standing()
    local goal, limit = ns.char.honor.goal, ns.char.honor.limit
    local key = ("%d:%d:%d:%d:%d"):format(points, earned, level, goal, limit)
    if card.key ~= key then card.key, card.plan, card.why = key, ranks.Plan(points, earned, goal, limit, level) end
    local plan = card.plan
    card.title:SetText(L.PATH_TITLE:format(goal, ranks.Name(goal)))
    card.note:SetText(plan and #plan > 0 and (#plan == 1 and L.PATH_ONE_WEEK or L.PATH_WEEKS:format(#plan)) or "")
    theme.Shrink(card.title, width - 37 - 8 - card.note:GetUnboundedStringWidth())
    local words = not plan and (card.why == "level" and L.PATH_LEVEL or L.PATH_LIMIT):format(goal) or #plan == 0 and L.PATH_THERE
    card.words:SetText(words or "")
    card.scroll:SetShown(not words)
    if words then return end
    local rowHeight, inner = math.floor(21 * theme.TextScale()), width - 22 - 9
    local size = theme.TextScale()
    local labelWidth, honorWidth, rankWidth = 78 * size, 66 * size, 96 * size
    local trackWidth = inner - labelWidth - honorWidth - rankWidth - 20
    for index, week in ipairs(plan) do
        local row = Week(index)
        row.week = week
        row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
        row:SetSize(inner, rowHeight)
        row.label:SetText(index == 1 and L.THIS_WEEK or L.WEEK:format(index))
        row.track:SetPoint("LEFT", labelWidth, 0)
        row.track:SetWidth(trackWidth)
        local from, to = week.before / 65000, week.points / 65000
        row.done:SetWidth(math.max(0.5, trackWidth * from))
        row.fill:SetPoint("LEFT", trackWidth * from, 0)
        row.fill:SetWidth(math.max(1, trackWidth * (to - from)))
        row.honor:SetPoint("RIGHT", row, "LEFT", labelWidth + trackWidth + 10 + honorWidth, 0)
        row.honor:SetText(stats.Comma(week.honor))
        row.rank:SetPoint("LEFT", labelWidth + trackWidth + honorWidth + 20, 0)
        row.rank:SetText(At(week.points))
        row:Show()
    end
    for index = #plan + 1, #card.weeks do card.weeks[index]:Hide() end
    card.scroll.content:SetWidth(inner)
    card.scroll:SetContentHeight(#plan * rowHeight)
end

-- The page ---------------------------------------------------------------------------------------
function page.Build(parent)
    BuildSide(parent)
    main = CreateFrame("Frame", nil, parent)
    main:SetPoint("TOPLEFT", side, "TOPRIGHT")
    main:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT")
    group = ui.BoxGroup("honor", { content = main, LayOut = function(glide) page.Update(glide) end })
    BuildTools()
    BuildResult()
    BuildPath()
end

function page.Resize(width, height)
    page.width, page.height = width, height
    if not page.folding then page.from, sideWidth = sideWidth, ns.window:IsFolded() and width or SIDE end
    if page.frame and page.frame:IsVisible() then page.Update() end
end

function page.Update(glide)
    if not main or not page.width then return end
    now = honor.Read()
    UpdateSide()
    main:SetShown(page.folding or not ns.window:IsFolded())
    if ns.window:IsFolded() then return end
    main:SetAlpha(1)
    main:SetWidth(page.width - SIDE)
    local width = page.width - SIDE - PAD * 2
    main.what:SetText(what and L.WHAT_BACK or L.WHAT_IF)
    main.what:SetActive(what ~= nil)
    main.what:FitText(80)
    main.what:SetPoint("TOPRIGHT", -PAD, -PAD)
    local half = (width - main.what:GetWidth() - 16) / 2
    main.goal:SetPoint("TOPLEFT", PAD, -PAD)
    main.goal:SetWidth(half)
    main.limit:SetPoint("TOPLEFT", PAD + half + 8, -PAD)
    main.limit:SetWidth(half)
    main.goal:Refresh()
    main.limit:Refresh()
    local y = PAD + 26 + GAP
    main.strip:SetShown(what ~= nil)
    if what then
        main.strip:SetPoint("TOPLEFT", PAD, -y)
        main.strip:SetWidth(width)
        for _, field in ipairs(main.strip.fields) do field:Refresh() end
        y = y + 56 + GAP
    end
    -- The path takes the height that's left, wherever it stands.
    local tall = { result = UpdateResult(width) }
    UpdatePath(width)
    if group:Mark(main.result) then tall.result = ui.BOX_FOLDED end
    tall.path = group:Mark(main.path) and ui.BOX_FOLDED or math.max(90, page.height - y - tall.result - GAP - PAD)
    for _, id in ipairs(group:Order(CARDS)) do
        group:Place(main[id], PAD, y, width, tall[id], glide)
        y = y + tall[id] + GAP
    end
end

-- Simple shows only where you stand, over the whole width; Detailed brings the planner back beside it.
function page.Fold(folded)
    -- Halfway through another fold it carries on from where that one is.
    local from, to = page.folding and sideWidth or page.from, folded and page.width or SIDE
    page.folding = true
    ui.HideTip()
    page.Update()
    ui.Animate("honorFold", 0.28, function(part)
        sideWidth = from + (to - from) * part
        main:SetAlpha(folded and 1 - part or part)
        UpdateSide()
    end, function()
        page.folding = false
        page.Update()
    end)
end

ns.AddPage(page)
ns.On("HonorChanged", function() if page.frame and page.frame:IsVisible() then page.Update() end end)

function ns.commands.honor() ns.deck.Toggle("character", "honor") end
