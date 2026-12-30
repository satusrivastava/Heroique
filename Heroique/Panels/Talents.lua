local _, ns = ...

-- Talents: the three trees side by side. A click plans a point first, so a slip costs nothing; Learn then spends the planned
-- points one at a time, one for each click. The plan is forgotten when you log out.
local theme, ui, L, kit, panels = ns.theme, ns.ui, ns.L, ns.kit, ns.panels
local W = L.PANELS.TALENTS

local ROWS, COLUMNS, STEP = 7, 4, 5 -- a tree's rows and columns; points in a tree that open its next row
local GREEN, GOLD, GREY = { 0.25, 0.9, 0.3 }, { 1, 0.82, 0 }, { 0.45, 0.45, 0.45 }

local panel = panels.New({
    id = "talents", icon = "IconTalents", key = "TOGGLETALENTS", stays = true, beside = true, frames = { { "PlayerTalentFrame", "PlayerTalentFrameCloseButton" } },
    size = { 810, 620 }, least = { 600, 470 }, most = { 1150, 900 },
})

-- Reading ----------------------------------------------------------------------------------------------
local trees = {} -- per tree: its name, points, picture and talents
local plan = {} -- the points you mean to spend, in the order you clicked them
local group, active, unspent = 1, 1, 0 -- which talents you look at, which you use, and the points left
local pages, foot = {}, nil

local function Info(tab, index)
    if C_SpecializationInfo and C_SpecializationInfo.GetTalentInfo then
        local info = C_SpecializationInfo.GetTalentInfo({ specializationIndex = tab, talentIndex = index, isInspect = false, isPet = false, groupIndex = group })
        if info then return info.name, info.icon, info.tier, info.column, info.rank or 0, info.maxRank or 1, info.talentID end
    elseif GetTalentInfo then
        return GetTalentInfo(tab, index)
    end
end

-- The game has no talents for you before level 10.
function panel:Listed()
    if C_SpecializationInfo and C_SpecializationInfo.CanPlayerUseTalentUI then return C_SpecializationInfo.CanPlayerUseTalentUI() and true or false end
    return UnitLevel("player") >= 10
end

-- Its window only loads when it's first asked for.
function panel:Call()
    if not PlayerTalentFrame and PlayerTalentFrame_LoadUI then PlayerTalentFrame_LoadUI() end
    if PlayerTalentFrame and self.attached.PlayerTalentFrame then ShowUIPanel(PlayerTalentFrame) end
end

local function Read()
    active = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup(false, false) or 1
    unspent = GetUnspentTalentPoints and GetUnspentTalentPoints(false, false, group) or UnitCharacterPoints and (UnitCharacterPoints("player")) or 0
    for tab = 1, GetNumTalentTabs and GetNumTalentTabs(false, false) or 3 do
        local tree = trees[tab] or { talents = {}, at = {} }
        trees[tab] = tree
        local _, name, _, icon, _, _, points, picture = C_SpecializationInfo.GetSpecializationInfo(tab, false, false, nil, nil, group)
        tree.name, tree.icon, tree.points, tree.picture = name or "", icon, points or 0, picture
        wipe(tree.at)
        for index = 1, GetNumTalents(tab, false, false) do
            local title, art, row, column, rank, most, id = Info(tab, index)
            if title then
                local talent = tree.talents[index] or { tab = tab, index = index, needs = {} }
                tree.talents[index] = talent
                -- Learned since the last look, so it's off the plan.
                for _ = 1, talent.group == group and rank - (talent.rank or rank) or 0 do
                    for place, planned in ipairs(plan) do
                        if planned == talent then
                            table.remove(plan, place)
                            break
                        end
                    end
                end
                talent.group, talent.name, talent.icon, talent.row, talent.column, talent.rank, talent.most, talent.id = group, title, art, row, column, rank, most, id
                tree.at[row * 10 + column] = talent
            end
        end
        for index = GetNumTalents(tab, false, false) + 1, #tree.talents do tree.talents[index] = nil end
        for _, talent in ipairs(tree.talents) do
            wipe(talent.needs)
            local needs = { GetTalentPrereqs(tab, talent.index, false, false, group) }
            -- Four answers for each: row, column, and two about whether it's met.
            for place = 1, #needs, 4 do
                local other = tree.at[needs[place] * 10 + (needs[place + 1] or 0)]
                if other then talent.needs[#talent.needs + 1] = other end
            end
        end
    end
end

-- The plan ------------------------------------------------------------------------------------------------
local function Planned(talent)
    local count = 0
    for _, planned in ipairs(plan) do if planned == talent then count = count + 1 end end
    return count
end

-- Points in a tree, with the planned ones.
local function Points(tab)
    local points = trees[tab].points
    for _, planned in ipairs(plan) do if planned.tab == tab then points = points + 1 end end
    return points
end

-- Whether one more point could go in, by the game's own rules.
local function Open(talent)
    if (talent.row - 1) * STEP > Points(talent.tab) then return false end
    for _, other in ipairs(talent.needs) do if other.rank + Planned(other) < other.most then return false end end
    return true
end
local function CanAdd(talent)
    return group == active and #plan < unspent and talent.rank + Planned(talent) < talent.most and Open(talent)
end

-- Plays the plan again from the start and leaves out whatever no longer fits.
local function Check()
    local before = plan
    plan = {}
    for _, talent in ipairs(before) do if CanAdd(talent) then plan[#plan + 1] = talent end end
end

local function Add(talent)
    if not CanAdd(talent) then return end
    plan[#plan + 1] = talent
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    panel:Update()
end

local function Take(talent)
    for place = #plan, 1, -1 do
        if plan[place] == talent then
            table.remove(plan, place)
            Check()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
            return panel:Update()
        end
    end
end

-- One click, one point. The next click counts once the game has answered.
local waiting
local function Learn()
    local talent = plan[1]
    if not talent or group ~= active or waiting and GetTime() - waiting < 1.5 then return end
    waiting = GetTime()
    LearnTalent(talent.tab, talent.index, false, group)
end

-- One talent -----------------------------------------------------------------------------------------------
local function MakeTalent(page)
    local button = CreateFrame("Button", nil, page.field)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetFrameLevel(page.field:GetFrameLevel() + 3)
    local back = theme.Texture(button, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.8)
    button.icon = theme.Texture(button, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.edge = theme.Border(button, "border", 2, "OVERLAY")
    button.chip = CreateFrame("Frame", nil, button)
    button.chip:SetPoint("BOTTOMRIGHT", 5, -5)
    button.chip:SetFrameLevel(button:GetFrameLevel() + 2)
    local dark = theme.Texture(button.chip, "BACKGROUND")
    dark:SetAllPoints()
    dark:SetColorTexture(0, 0, 0, 0.88)
    button.chip.edge = theme.Border(button.chip, "border", 1, "OVERLAY")
    button.rank = theme.Label(button.chip, "NumberSmall", "white", "CENTER")
    button.rank:SetPoint("CENTER")
    ui.Glow(button, "white", 0.16)
    button:HookScript("OnEnter", function(self)
        kit.ItemTip(self, function(tooltip)
            local talent = self.talent
            if GameTooltip.SetTalent and talent.id then tooltip:SetTalent(talent.id, false, false, group) else tooltip:SetText(talent.name) end
            local mine = Planned(talent)
            if mine > 0 then tooltip:AddLine(W.PLANNED:format(mine), 0.4, 0.8, 1) end
            if CanAdd(talent) then tooltip:AddLine(W.ADD_TIP, 0.7, 0.7, 0.7, true) end
            if mine > 0 then tooltip:AddLine(W.TAKE_TIP, 0.7, 0.7, 0.7, true) end
        end)
    end)
    button:HookScript("OnLeave", function(self) kit.HideItemTip(self) end)
    button:HookScript("OnHide", function(self) kit.HideItemTip(self) end)
    button:SetScript("OnClick", function(self, mouse)
        if IsModifiedClick("CHATLINK") and GetTalentLink then
            local link = GetTalentLink(self.talent.tab, self.talent.index, false, false, group)
            if link and HandleModifiedItemClick and HandleModifiedItemClick(link) then return end
        end
        if mouse == "RightButton" then Take(self.talent) else Add(self.talent) end
        if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
    end)
    return button
end

local function FillTalent(button, talent)
    button.talent = talent
    button.icon:SetTexture(talent.icon)
    local mine = Planned(talent)
    local rank, room = talent.rank + mine, CanAdd(talent)
    local color = rank >= talent.most and GOLD or (room or rank > 0) and GREEN or GREY
    local lit = rank > 0 or room
    button.icon:SetDesaturated(not lit or group ~= active and rank == 0)
    button.icon:SetAlpha(lit and 1 or 0.55)
    if mine > 0 then
        button.edge:Paint("accent")
    else
        button.edge:SetColor(color[1], color[2], color[3])
    end
    button.chip:SetShown(lit)
    button.rank:SetText(L.OF:format(rank, talent.most))
    if mine > 0 then theme.InkColor(button.rank, 0.4, 0.8, 1) else theme.InkColor(button.rank, color[1], color[2], color[3]) end
    button.chip:SetSize(math.ceil(theme.TextWidth(button.rank)) + 8, math.floor(14 * theme.TextScale()) + 2)
end

-- One tree ---------------------------------------------------------------------------------------------------
local ART = { -- the four pieces of the game's own picture behind a tree: name, left, top, width and height of 320 by 384
    { "TopLeft", 0, 0, 256, 256 }, { "TopRight", 256, 0, 64, 256 }, { "BottomLeft", 0, 256, 256, 128 }, { "BottomRight", 256, 256, 64, 128 } }

local function MakePage(body, tab)
    local page = CreateFrame("Frame", nil, body)
    page.tab = tab
    page.head = CreateFrame("Frame", nil, page)
    page.head:SetPoint("TOPLEFT")
    page.head:SetPoint("TOPRIGHT")
    theme.Block(page.head, "cardField")
    page.icon = theme.Texture(page.head, "ARTWORK")
    page.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    page.icon:SetPoint("LEFT", 6, 0)
    page.name = theme.Label(page.head, "Title", "cardText")
    page.points = theme.Label(page.head, "Value", "ink", "RIGHT")
    page.points:SetPoint("RIGHT", -10, 0)
    page.name:SetPoint("LEFT", page.icon, "RIGHT", 8, 0)
    page.name:SetPoint("RIGHT", page.points, "LEFT", -6, 0)
    -- The picture is dark in every theme, so the talents on it look the same in all of them.
    page.field = CreateFrame("Frame", nil, page)
    page.field:SetPoint("TOPLEFT", page.head, "BOTTOMLEFT")
    page.field:SetPoint("BOTTOMRIGHT")
    page.field:SetClipsChildren(true)
    local ground = theme.Texture(page.field, "BACKGROUND", -8)
    ground:SetAllPoints()
    ground:SetColorTexture(0.05, 0.05, 0.06, 1)
    page.art = {}
    for index = 1, #ART do page.art[index] = theme.Texture(page.field, "BACKGROUND", -6) end
    local shade = theme.Texture(page.field, "BACKGROUND", -4)
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.42)
    local frame = CreateFrame("Frame", nil, page)
    frame:SetAllPoints()
    frame:SetFrameLevel(page:GetFrameLevel() + 8)
    theme.Border(frame, "cardLine", 1, "OVERLAY")
    page.buttons, page.lines = {}, {}
    pages[tab] = page
    return page
end

-- The lines from a talent to the one it opens: straight down, straight across, or around a corner, whichever way is free.
local function Line(page, met)
    page.used = page.used + 1
    local line = page.lines[page.used]
    if not line then
        line = theme.Texture(page.field, "BORDER")
        page.lines[page.used] = line
    end
    local color = met and GOLD or GREY
    line:SetColorTexture(color[1], color[2], color[3], met and 0.95 or 0.7)
    line:ClearAllPoints()
    line:Show()
    return line
end

local THICK = 3
local function DrawLinks(page, tree)
    local cell, half = page.cell, page.size / 2
    local function X(column) return page.left + (column - 0.5) * cell end
    local function Y(row) return page.top + (row - 0.5) * page.tall end
    local function Down(column, from, to, met) -- from and to are distances from the top
        Line(page, met):SetPoint("TOPLEFT", X(column) - THICK / 2, -from)
        page.lines[page.used]:SetSize(THICK, math.max(1, to - from))
    end
    local function Across(row, from, to, met)
        if from > to then from, to = to, from end
        Line(page, met):SetPoint("TOPLEFT", from, -Y(row) + THICK / 2)
        page.lines[page.used]:SetSize(math.max(1, to - from), THICK)
    end
    page.used = 0
    for _, talent in ipairs(tree.talents) do
        for _, need in ipairs(talent.needs) do
            local met = need.rank + Planned(need) >= need.most and talent.rank + Planned(talent) > 0 or need.rank + Planned(need) >= need.most and Open(talent)
            local side = talent.column > need.column and 1 or -1
            if need.column == talent.column then
                Down(need.column, Y(need.row) + half, Y(talent.row) - half, met)
            elseif need.row == talent.row then
                Across(need.row, X(need.column) + side * half, X(talent.column) - side * half, met)
            else
                local blocked = false
                for column = need.column + side, talent.column, side do blocked = blocked or tree.at[need.row * 10 + column] ~= nil end
                if not blocked then
                    Across(need.row, X(need.column) + side * half, X(talent.column) + side * THICK / 2, met)
                    Down(talent.column, Y(need.row), Y(talent.row) - half, met)
                else
                    Down(need.column, Y(need.row) + half, Y(talent.row) + THICK / 2, met)
                    Across(talent.row, X(need.column), X(talent.column) - side * half, met)
                end
            end
        end
    end
    for index = page.used + 1, #page.lines do page.lines[index]:Hide() end
end

-- Puts the talents and their lines where they go at this size.
local function PlaceTree(page, tree)
    for index, talent in ipairs(tree.talents) do
        local button = page.buttons[index]
        if not button then return end -- not drawn yet
        button:SetSize(page.size, page.size)
        button:SetPoint("TOPLEFT", page.left + (talent.column - 0.5) * page.cell - page.size / 2, -(page.top + (talent.row - 0.5) * page.tall - page.size / 2))
    end
    DrawLinks(page, tree)
end

local function DrawTree(page, tree)
    page.icon:SetTexture(tree.icon)
    page.name:SetText(tree.name)
    local points = Points(page.tab)
    page.points:SetText(points)
    if points > tree.points then theme.InkColor(page.points, 0.4, 0.8, 1) else theme.Ink(page.points, "ink") end
    theme.Shrink(page.name, page:GetWidth() - 60 - theme.TextWidth(page.points))
    for index, piece in ipairs(ART) do
        page.art[index]:SetTexture("Interface\\TalentFrame\\" .. (tree.picture or "MageFire") .. "-" .. piece[1])
        page.art[index]:SetDesaturated(group ~= active)
    end
    for index, talent in ipairs(tree.talents) do
        local button = page.buttons[index]
        if not button then
            button = MakeTalent(page)
            page.buttons[index] = button
        end
        FillTalent(button, talent)
        button:Show()
    end
    for index = #tree.talents + 1, #page.buttons do page.buttons[index]:Hide() end
    PlaceTree(page, tree)
end

-- Makes a set of talents the one you use.
local function Use(which)
    local set = C_SpecializationInfo and C_SpecializationInfo.SetActiveSpecGroup or SetActiveTalentGroup
    if set and which ~= active then set(which) end
end

-- The window ---------------------------------------------------------------------------------------------------
function panel:Build(body)
    for tab = 1, 3 do MakePage(body, tab) end
    -- What you can do sits in the header, so the trees never have to make room for it.
    foot = CreateFrame("Frame", nil, self.window.header)
    foot:SetPoint("RIGHT", self.window.tools, "LEFT", -8, 0)
    foot:SetSize(10, 28)
    foot.learn = ui.Button(foot, W.LEARN, 120, Learn)
    foot.learn:SetPoint("RIGHT")
    ui.Explain(foot.learn, W.LEARN, function() return plan[1] and W.LEARN_TIP:format(plan[1].name) or W.LEARN_NONE end, "above")
    foot.clear = ui.Button(foot, W.CLEAR, 100, function()
        wipe(plan)
        self:Update()
    end, true)
    foot.clear:SetPoint("RIGHT", foot.learn, "LEFT", -8, 0)
    -- For a character with two sets of talents.
    foot.use = ui.Button(foot, W.USE, 150, function() Use(group) end)
    foot.use:SetPoint("RIGHT")
end

function panel:Resize(width, height)
    local wide = math.floor((width - 32 - 20) / 3)
    local tall = height - 14 - 16
    local head = math.floor(30 * theme.TextScale())
    for _, button in ipairs({ foot.learn, foot.clear, foot.use }) do button:SetHeight(28) end
    foot.clear:FitText(80)
    foot.use:FitText(80)
    for tab, page in ipairs(pages) do
        page:SetPoint("TOPLEFT", 16 + (tab - 1) * (wide + 10), -14)
        page:SetSize(wide, tall)
        page.head:SetHeight(head)
        page.icon:SetSize(head - 10, head - 10)
        local room = tall - head
        page.cell = math.min(wide / COLUMNS, 78)
        page.tall = math.min(room / ROWS, 84)
        page.size = math.floor(math.min(46, page.cell - 14, page.tall - 14))
        page.left = (wide - page.cell * COLUMNS) / 2
        page.top = (room - page.tall * ROWS) / 2
        -- The picture covers the tree at its own shape; what sticks out is cut off.
        local scale = math.max(wide / 300, room / 331)
        for index, piece in ipairs(ART) do
            local art = page.art[index]
            art:SetPoint("TOPLEFT", piece[2] * scale, -piece[3] * scale)
            art:SetSize(piece[4] * scale, piece[5] * scale)
        end
        if trees[tab] then PlaceTree(page, trees[tab]) end
    end
end

local function DrawFoot()
    local using = group == active
    -- As wide as its longest words, so nothing moves while you plan.
    foot.learn:SetText(W.LEARN_COUNT:format(10))
    foot.learn:FitText(100)
    foot.learn:SetText(#plan > 1 and W.LEARN_COUNT:format(#plan) or W.LEARN)
    foot.learn:SetAlpha(#plan > 0 and 1 or 0.45)
    foot.learn:SetShown(using and unspent > 0)
    foot.clear:SetShown(using and unspent > 0 and #plan > 0)
    foot.use:SetShown(not using)
    panel.kept = 0
    for _, button in ipairs({ foot.learn, foot.clear, foot.use }) do if button:IsShown() then panel.kept = panel.kept + button:GetWidth() + 8 end end
end

function panel:Update()
    Read()
    Check()
    waiting = nil
    local spent = {}
    for tab, tree in ipairs(trees) do spent[tab] = Points(tab) end
    DrawFoot()
    local left = group ~= active and "" or #plan > 0 and W.LEFT_PLANNED:format(unspent - #plan, #plan) or unspent == 1 and W.LEFT_ONE or unspent > 0 and W.LEFT:format(unspent) or ""
    self:Title(W.TITLE, table.concat(spent, " / ") .. (left ~= "" and "  ·  " .. left or ""))
    for tab, page in ipairs(pages) do
        page:SetShown(trees[tab] ~= nil)
        if trees[tab] then DrawTree(page, trees[tab]) end
    end
end

local function Look(which)
    if which == group then return end
    group = which
    wipe(plan)
    for _, tree in pairs(trees) do for _, talent in ipairs(tree.talents) do talent.group = nil end end
    panel.tab = which
    panel:LightTab()
    panel:Update()
    for _, page in ipairs(pages) do
        page:SetAlpha(0)
        ui.Fade(page, true, 0.18)
    end
end

-- A tab for each set, named by its points in the three trees: green for the one you use, red for the other. The tooltip names the
-- tree with the most points.
local function SetTabs(count)
    local names, tabs = {}, {}
    for index = 1, count do
        local spent, most, tree = {}, 0, nil
        for tab = 1, GetNumTalentTabs and GetNumTalentTabs(false, false) or 3 do
            local _, name, _, _, _, _, points = C_SpecializationInfo.GetSpecializationInfo(tab, false, false, nil, nil, index)
            spent[tab] = points or 0
            if spent[tab] > most then most, tree = spent[tab], name end
        end
        local using = index == active
        names[index] = table.concat(spent, "/")
        tabs[index] = { id = index, label = names[index], dot = using and "panelGood" or "panelBad", title = tree or W.NO_POINTS, tip = using and W.IN_USE or W.NOT_IN_USE,
            run = function() Look(index) end, right = not using and function()
                Look(index)
                Use(index)
            end or nil }
    end
    -- Two sets with the same points get a number, so you can still tell them apart.
    if names[1] == names[2] then for index, tab in ipairs(tabs) do tab.label = index .. ":  " .. tab.label end end
    panel:SetTabs(tabs, group)
end

function panel:Opened(_, fresh)
    Read()
    if fresh then group = active end
    local count = GetNumTalentGroups and GetNumTalentGroups(false, false) or 1
    self:SetTabbed(count > 1)
    if count > 1 then SetTabs(count) end
end

panel:Follow({ "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP", "SPELLS_CHANGED" }, 0.05)
ns.On("ACTIVE_TALENT_GROUP_CHANGED", function()
    if not panel:IsOpen() then return end
    wipe(plan)
    panel:Opened(panel.frame, false)
    panel:Refresh()
end)
