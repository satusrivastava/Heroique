local _, ns = ...

-- Professions: every recipe in one list you can search and narrow down, with what it takes beside it. The game keeps two
-- kinds of recipe windows, one for Enchanting and Beast Training and one for everything else, each with its own functions.
-- A source hides that difference from the rest of the file.
local theme, ui, L, api, kit, panels, stats = ns.theme, ns.ui, ns.L, ns.api, ns.kit, ns.panels, ns.stats
local W = L.PANELS.PROFESSIONS

local KINDS = { -- how likely a recipe is to raise your skill, in the game's own colours
    optimal = { 1, 0.5, 0.25 }, medium = { 1, 1, 0 }, easy = { 0.25, 0.75, 0.25 }, trivial = { 0.6, 0.6, 0.6 },
    none = { 0.25, 0.75, 0.25 }, used = { 0.6, 0.6, 0.6 },
}
local GAINS = { optimal = true, medium = true, easy = true }

local panel = panels.New({
    id = "professions", icon = "IconProfessions", frames = { { "TradeSkillFrame", "TradeSkillFrameCloseButton" }, { "CraftFrame", "CraftFrameCloseButton" } },
    size = { 760, 560 }, least = { 610, 420 }, most = { 1100, 900 }, tabbed = true, secureTabs = true,
    folds = W.FOLDS, share = { 0.42, 270, 380, 340 },
})

-- Sources --------------------------------------------------------------------------------------------
local trade, craft = {}, {}

function trade.Line() return GetTradeSkillLine() end
function trade.Count() return GetNumTradeSkills() end
function trade.Info(index)
    local name, kind, available, expanded = GetTradeSkillInfo(index)
    return name, kind, available, expanded
end
-- Everything unfolded and unfiltered: the search and filters here do that job, and need the whole list.
function trade.Unfold()
    if SetTradeSkillSubClassFilter and GetTradeSkillSubClassFilter and not GetTradeSkillSubClassFilter(0) then SetTradeSkillSubClassFilter(0, 1, 1) end
    if SetTradeSkillInvSlotFilter and GetTradeSkillInvSlotFilter and not GetTradeSkillInvSlotFilter(0) then SetTradeSkillInvSlotFilter(0, 1, 1) end
    for index = GetNumTradeSkills(), 1, -1 do
        local _, kind, _, expanded = GetTradeSkillInfo(index)
        if kind == "header" and not expanded then return ExpandTradeSkillSubClass(0) end
    end
end
function trade.Icon(index) return GetTradeSkillIcon(index) end
function trade.Link(index) return GetTradeSkillItemLink(index) end
-- What goes in chat. On this client the game's link for a recipe is no more than its name, so this links what the recipe makes.
function trade.Chat(recipe) return GetTradeSkillItemLink(recipe.index) or recipe.name end
function trade.Recipe(index) return GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(index) or GetTradeSkillItemLink(index) end
function trade.Made(index) return GetTradeSkillNumMade(index) end
function trade.Cooldown(index) return GetTradeSkillCooldown(index) end
function trade.Tools(index) return BuildColoredListString and BuildColoredListString(GetTradeSkillTools(index)) or nil end
function trade.Words() end
function trade.Reagents(index)
    local list = {}
    for place = 1, GetTradeSkillNumReagents(index) do
        local name, icon, need, have = GetTradeSkillReagentInfo(index, place)
        list[place] = { name = name, icon = icon, need = need or 0, have = have or 0, link = GetTradeSkillReagentItemLink(index, place) }
    end
    return list
end
function trade.Tip(tooltip, index, place)
    if place then tooltip:SetTradeSkillItem(index, place) else tooltip:SetTradeSkillItem(index) end
end
function trade.Select(index) SelectTradeSkill(index) end
function trade.Selected() return GetTradeSkillSelectionIndex() end

function craft.Line()
    local name, rank, most = GetCraftDisplaySkillLine()
    return name or GetCraftName(), rank or 0, most or 0
end
function craft.Count() return GetNumCrafts() end
function craft.Info(index) return GetCraftInfo(index) end
function craft.Unfold()
    for index = GetNumCrafts(), 1, -1 do
        local _, _, kind, _, expanded = GetCraftInfo(index)
        if kind == "header" and not expanded then return ExpandCraftSkillLine(0) end
    end
end
function craft.Icon(index) return GetCraftIcon(index) end
function craft.Link(index) return GetCraftItemLink(index) end
-- The items Enchanting makes, by the name of the recipe in your language. An enchant isn't an item, so for those it's the name.
local goods, asked = {}, nil
local function Goods(name)
    local now = GetTime() -- the same for a whole list, so a name the game doesn't have yet is asked for once each time
    if asked ~= now and (not asked or next(ns.ENCHANTED_GOODS)) then
        asked = now
        for spell, item in pairs(ns.ENCHANTED_GOODS) do
            local title = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell) or GetSpellInfo and (GetSpellInfo(spell))
            if title then goods[title], ns.ENCHANTED_GOODS[spell] = item, nil end
            api.GetItemInfo(item) -- asks for it now, so the link is ready by the time you click
        end
    end
    return goods[name]
end
function craft.Chat(recipe)
    local link = GetCraftItemLink(recipe.index)
    if link and link:find("|Hitem:", 1, true) then return link end
    local item = Goods(recipe.name)
    return item and select(2, api.GetItemInfo(item)) or link or recipe.name
end
function craft.Recipe(index) return GetCraftRecipeLink and GetCraftRecipeLink(index) or GetCraftItemLink(index) end
function craft.Made() return 1, 1 end
function craft.Cooldown() end
function craft.Tools(index) return BuildColoredListString and BuildColoredListString(GetCraftSpellFocus(index)) or nil end
function craft.Words(index) return GetCraftDescription(index) end
function craft.Reagents(index)
    local list = {}
    for place = 1, GetCraftNumReagents(index) do
        local name, icon, need, have = GetCraftReagentInfo(index, place)
        list[place] = { name = name, icon = icon, need = need or 0, have = have or 0, link = GetCraftReagentItemLink(index, place) }
    end
    return list
end
function craft.Tip(tooltip, index, place)
    if place then tooltip:SetCraftItem(index, place) else tooltip:SetCraftSpell(index) end
end
function craft.Select(index) SelectCraft(index) end
function craft.Selected() return GetCraftSelectionIndex() end

local source = trade

-- Reading --------------------------------------------------------------------------------------------
local recipes, chosen = {}, nil -- everything you know in the open profession; the recipe on the right
local rising = false -- whether your skill can still go up, which it can't at the most your rank allows
local only = { make = false, gain = false, star = false } -- the filters; they stay as you switch professions
local folded = {}
local slot -- show only what goes in this gear slot
local search, list, side, main, buttons, amount

local function Key(link, name)
    return link and (link:match("|H(enchant:%d+)") or link:match("|H(item:%d+)") or link:match("|H(spell:%d+)")) or name
end

local function Read()
    source.Unfold()
    wipe(recipes)
    local _, rank, most = source.Line()
    rising = (most or 0) > 0 and rank < most
    local group = ""
    for index = 1, source.Count() do
        local name, second, third, fourth, _, cost, level = source.Info(index)
        local kind, available, rank = second, third, nil
        if source == craft then rank, kind, available = second, third, fourth end
        if kind == "header" then
            group = name or ""
        elseif name then
            local link = source.Link(index)
            local recipe = { index = index, name = name, rank = rank ~= "" and rank or nil, kind = kind, available = available or 0,
                group = group, icon = source.Icon(index), link = link, key = Key(source.Recipe(index), name), cost = cost, level = level }
            local itemID = link and tonumber(link:match("|Hitem:(%d+)"))
            if not itemID and source == craft then
                -- The game only shows the spell here, so an oil or a rod gets its own picture and tooltip.
                itemID = Goods(name)
                recipe.goods = itemID
                recipe.icon = itemID and select(5, api.GetItemInfoInstant(itemID)) or recipe.icon
            end
            if itemID then
                recipe.makes = itemID
                recipe.slot = select(4, api.GetItemInfoInstant(itemID))
                recipe.quality = select(3, api.GetItemInfo(itemID))
                if not recipe.quality then recipe.late = true end
            end
            if recipe.slot == "" or recipe.slot == "INVTYPE_NON_EQUIP" or recipe.slot == "INVTYPE_NON_EQUIP_IGNORE" then recipe.slot = nil end
            recipes[#recipes + 1] = recipe
        end
    end
end

-- What a recipe can be found by: its own name, and the reagents it takes. Asked for once, when a search first needs it.
local function Words(recipe)
    if not recipe.words then
        local words = { recipe.name, recipe.group }
        for _, reagent in ipairs(source.Reagents(recipe.index)) do
            if not reagent.name then return table.concat(words, " ") end -- not known yet, so ask again next time
            words[#words + 1] = reagent.name
        end
        recipe.words = table.concat(words, " ")
    end
    return recipe.words
end

local function Raises(recipe) return rising and GAINS[recipe.kind] or false end

local function Wanted(recipe, words)
    if only.make and recipe.available < 1 then return false end
    if only.gain and rising and not Raises(recipe) then return false end
    if only.star and not ns.char.favorites[recipe.key] then return false end
    if slot and recipe.slot ~= slot then return false end
    return words == "" or kit.Matches(Words(recipe), words)
end

local function Rows()
    local words, items, head = search.words, {}, nil
    local narrowed = words ~= "" or only.make or only.gain and rising or only.star or slot ~= nil
    for _, recipe in ipairs(recipes) do
        if Wanted(recipe, words) then
            if recipe.group ~= "" and (not head or head.title ~= recipe.group) then
                head = { title = recipe.group, count = 0 }
                items[#items + 1] = head
            end
            if head then head.count = head.count + 1 end
            -- A search opens every group it finds something in.
            if narrowed or not head or not folded[head.title] then items[#items + 1] = recipe end
        end
    end
    return items, narrowed
end

-- The list -------------------------------------------------------------------------------------------
-- Everything the page beside the list would tell you, in short.
local function RecipeTip(t, recipe)
    if chosen and chosen.key == recipe.key and not panel:IsFolded() then return end
    t:Title(recipe.name, recipe.rank)
    if Raises(recipe) then t:Text(W.GAIN[recipe.kind]) end
    local needs = source.Reagents(recipe.index)
    for _, reagent in ipairs(needs) do
        t:Row(reagent.name or L.PANELS.LOADING, L.OF:format(stats.Comma(reagent.have), stats.Comma(reagent.need)), "text", reagent.have >= reagent.need and "panelGood" or "panelBad")
    end
    if #needs == 0 then
        local words = source.Words(recipe.index)
        if words and words ~= "" then t:Text(words) end
    end
    if recipe.cost and recipe.cost > 0 then t:Row(W.COSTS, W.TRAINING:format(recipe.cost)) end
    if recipe.available > 0 then t:Text(W.CREATE_ALL_TIP:format(recipe.available), "panelGood") end
    t:Text(W.ROW_TIP, "muted")
end

local function MakeRow(parent)
    local row = kit.Row(parent)
    kit.AddHead(row)
    row.icon = theme.Texture(row, "ARTWORK")
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon:SetPoint("LEFT", 10, 0)
    row.star = theme.Icon(row, "IconStar", 11, "accent")
    row.star:SetPoint("RIGHT", -9, 0)
    row.ready = theme.Label(row, "Number", "panelGood", "RIGHT")
    row.name = theme.Label(row, "Body", "text")
    row.name:SetMaxLines(1)
    ui.Hover(row, function(t) if row.item and not row.item.title then RecipeTip(t, row.item) end end)
    return row
end

local function FillRow(row, item)
    local head = item.title ~= nil
    row:SetPicked(not head and chosen ~= nil and chosen.key == item.key)
    for _, part in ipairs({ "icon", "star", "ready", "name" }) do row[part]:SetShown(not head) end
    if head then return kit.FillHead(row, item.title, item.count, folded[item.title] and search.words == "") end
    kit.HideHead(row)
    local size = row:GetHeight() - 6
    row.icon:SetSize(size, size)
    row.icon:SetTexture(item.icon)
    local star = ns.char.favorites[item.key]
    row.star:SetShown(star and true or false)
    row.ready:SetText(item.available > 0 and item.available or "")
    row.ready:ClearAllPoints()
    row.ready:SetPoint("RIGHT", star and -26 or -10, 0)
    row.name:SetText(item.rank and item.name .. " " .. theme.ColorCode("muted") .. "(" .. item.rank .. ")|r" or item.name)
    row.name:SetPoint("LEFT", 16 + size, 0)
    row.name:SetPoint("RIGHT", row.ready, "LEFT", -6, 0)
    local color = KINDS[item.kind] or KINDS.trivial
    theme.InkColor(row.name, color[1], color[2], color[3])
    if chosen and chosen.key == item.key then kit.Lift(row.name) end
end

-- Where a reagent comes from ------------------------------------------------------------------------------
-- What a crafted reagent is made from, one step back: { { itemID, how many } } and how many one craft makes. Nothing for one
-- you gather, loot or buy, or that isn't known. The open profession's own recipes come first, as the game is always right.
local function Parts(itemID)
    if not itemID or ns.GATHERED[itemID] then return end
    for _, recipe in ipairs(recipes) do
        if recipe.makes == itemID then
            local parts = {}
            for _, reagent in ipairs(source.Reagents(recipe.index)) do
                local id = reagent.link and tonumber(reagent.link:match("|Hitem:(%d+)"))
                if id then parts[#parts + 1] = { id, reagent.need } end
            end
            if #parts > 0 then return parts, math.max(1, (source.Made(recipe.index)) or 1) end
        end
    end
    local known = ns.MATERIALS[itemID]
    if not known then return end
    local parts = {}
    for place = 2, #known, 2 do parts[#parts + 1] = { known[place], known[place + 1] } end
    return parts, known[1]
end

-- The game's tooltip for a reagent, with that below it: enough for the ones you're still short of, and what you have of it.
local late -- the reagent whose tooltip waits for a name the game doesn't know yet
local function ReagentTip(tooltip, item, reagent, place)
    source.Tip(tooltip, chosen.index, place)
    late = nil
    local parts, makes = Parts(reagent.link and tonumber(reagent.link:match("|Hitem:(%d+)")))
    if not parts then return end
    local crafts = math.max(1, math.ceil((reagent.need - reagent.have) / makes))
    tooltip:AddLine(" ")
    tooltip:AddLine(crafts * makes > 1 and W.MADE_FROM_FOR:format(crafts * makes) or W.MADE_FROM)
    for _, part in ipairs(parts) do
        local name = api.GetItemInfo(part[1])
        if not name then late = item end
        local need, have = part[2] * crafts, api.GetItemCount(part[1]) or 0
        local icon = select(5, api.GetItemInfoInstant(part[1]))
        local enough = have >= need
        tooltip:AddDoubleLine((icon and "|T" .. icon .. ":14:14:0:0:64:64:5:59:5:59|t " or "") .. (name or L.PANELS.LOADING),
            L.OF:format(stats.Comma(have), stats.Comma(need)), 1, 1, 1, enough and 0.35 or 1, enough and 0.9 or 0.35, enough and 0.35 or 0.3)
    end
end

-- The page on the right --------------------------------------------------------------------------------
local top, about, reagents, stack, empty

local function TimeLeft(seconds)
    if not seconds or seconds <= 0 then return nil end
    return SecondsToTime and strtrim(SecondsToTime(seconds)) or L.MINUTES:format(seconds / 60)
end

local function MostToMake()
    return chosen and chosen.available or 0
end

local function CanMake()
    if not chosen then return false end
    if source == craft then
        if chosen.kind == "used" then return false end
        if chosen.level and chosen.level > 0 and UnitLevel("pet") > 0 and chosen.level > UnitLevel("pet") and chosen.cost and chosen.cost > 0 then return false end
        if chosen.cost and chosen.cost > 0 then
            local total, spent = GetPetTrainingPoints()
            return total - spent >= chosen.cost
        end
        for _, reagent in ipairs(chosen.reagents or {}) do if reagent.have < reagent.need then return false end end
        return true
    end
    return chosen.available > 0
end

-- For Enchanting and Beast Training the game's own button lies on ours, as only that one may start those. Not while ours is out
-- of sight.
local function CoverCreate()
    if not CraftCreateButton then return end
    if source == craft and chosen and not panel:IsFolded() then panels.Cover(buttons.create, CraftCreateButton) else panels.Uncover(CraftCreateButton) end
end
function panel:Folded() CoverCreate() end

local function DrawButtons()
    local craftable = CanMake()
    local many = source == trade
    amount:SetShown(many)
    buttons.all:SetShown(many)
    buttons.create:SetText(source == craft and GetCraftButtonToken and _G[GetCraftButtonToken()] or W.CREATE)
    buttons.create.off, buttons.all.off = not craftable, not craftable
    buttons.create:SetAlpha(craftable and 1 or 0.45)
    buttons.all:SetAlpha(craftable and 1 or 0.45)
    buttons.create:SetShown(chosen ~= nil)
    if not chosen then
        amount:Hide()
        buttons.all:Hide()
    end
    if panel.amount > math.max(1, MostToMake()) then panel.amount = math.max(1, MostToMake()) end
    amount:Refresh()
    CoverCreate()
end

local function Draw()
    empty:SetShown(chosen == nil)
    empty:SetText(#recipes == 0 and W.NONE or #list.items == 0 and L.NOTHING_FOUND or W.PICK)
    stack:SetShown(chosen ~= nil)
    if chosen then
        local index = chosen.index
        chosen.reagents = source.Reagents(index)
        top.item:Fill(chosen.icon, chosen.name, nil, chosen.quality)
        local least, most = source.Made(index)
        local small = {}
        if chosen.rank then small[#small + 1] = chosen.rank end
        if most and most > 1 then small[#small + 1] = W.MAKES:format(least ~= most and L.RANGE:format(least, most) or most) end
        if chosen.slot and _G[chosen.slot] then small[#small + 1] = _G[chosen.slot] end
        if chosen.cost and chosen.cost > 0 then small[#small + 1] = W.TRAINING:format(chosen.cost) end
        if chosen.level and chosen.level > 0 and source == craft then small[#small + 1] = L.LEVEL:format(chosen.level) end
        if Raises(chosen) then small[#small + 1] = W.GAIN[chosen.kind] end
        top.small:SetText(table.concat(small, "  ·  "))
        top.star:SetActive(ns.char.favorites[chosen.key] and true or false)
        top.star.icon:SetTexture(theme.MEDIA .. (ns.char.favorites[chosen.key] and "IconStar" or "IconStarEmpty"))
        about:Say(source.Words(index))
        local rows = {}
        local tools, cooldown = source.Tools(index), TimeLeft(source.Cooldown(index))
        if tools and tools ~= "" then rows[#rows + 1] = { W.NEEDS, tools } end
        if cooldown then rows[#rows + 1] = { W.COOLDOWN, cooldown, "bad" } end
        reagents.rows, reagents.needs = rows, chosen.reagents
        reagents.shown = #rows > 0 or #chosen.reagents > 0
        reagents.title:SetText(#chosen.reagents > 0 and W.REAGENTS or W.REQUIREMENTS)
        stack:LayOut()
    end
    DrawButtons()
end

local function Choose(recipe, now)
    local before = chosen and chosen.key
    chosen = recipe
    if recipe then source.Select(recipe.index) end
    if recipe and before ~= recipe.key then
        panel.amount = 1
        if now then stack:ScrollTo(0, true) else stack:Turn() end
    end
    list:Redraw()
    Draw()
end

local function Fill(keep)
    local items, narrowed = Rows()
    list:SetItems(items, keep)
    side.none:SetShown(#items == 0)
    side.none:SetText(#recipes == 0 and W.NONE or narrowed and L.NOTHING_FOUND or "")
    -- The one on the right stays where it is even when a search leaves it out, unless there's nothing there yet.
    if not chosen then
        for _, item in ipairs(items) do if item.key then return Choose(item, true) end end
    end
    Draw()
end

-- Your professions along the bottom ----------------------------------------------------------------------
-- By the spell that opens each: Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Smelting, Tailoring, Cooking,
-- First Aid, Poisons and Beast Training.
local OPENERS = { 2259, 2018, 7411, 4036, 2108, 2656, 3908, 2550, 3273, 2842, 5149 }

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end
-- Asked by name, the game only answers for spells you know.
local function Knows(name)
    if C_Spell and C_Spell.GetSpellInfo then return C_Spell.GetSpellInfo(name) ~= nil end
    return GetSpellInfo and GetSpellInfo(name) ~= nil
end
local function SpellIcon(id)
    local func = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    return func and (func(id)) or nil
end

local function Tabs()
    local open, tabs = source.Line(), {}
    local found = false
    for _, id in ipairs(OPENERS) do
        local name = SpellName(id)
        if name and Knows(name) then
            -- The window for Smelting calls itself Mining.
            local here = name == open or id == 2656 and trade.IsMining and trade.IsMining(open)
            found = found or here
            if here then ns.char.profession = id end
            tabs[#tabs + 1] = { id = here and "open" or id, label = name, icon = SpellIcon(id),
                action = function() return "spell", name end }
        end
    end
    -- Someone else's recipes, from a link in chat, or one that isn't in the list above.
    if not found and open and open ~= "" then table.insert(tabs, 1, { id = "open", label = open, action = function() end }) end
    panel:SetTabs(tabs, "open")
    panel:LightTab(true)
end

-- For the bar: the profession you had open last, or else the first you know. Its spell opens it, so one of the game's own buttons
-- has to take the click.
local function Usual()
    local first
    for _, id in ipairs(OPENERS) do
        local name = SpellName(id)
        if name and Knows(name) then
            if id == ns.char.profession then return name end
            first = first or name
        end
    end
    return first
end
function panel:Listed() return Usual() ~= nil end

local function StillUp()
    for _, frame in pairs(panel:Theirs()) do if frame:IsShown() then return true end end
    return false
end

function panel:Secure(button)
    button.Action = function()
        local name = not self.open and not StillUp() and Usual()
        if name then return "spell", name end
    end
    button.Right = function() button:GetScript("OnClick")(button, "RightButton") end
    panels.Secure(button)
end
-- Whether a click of our own is enough.
function panel:Reach()
    if self.open or StillUp() then return true end
    if InCombatLockdown() then panels.Say(L.PANELS.FIGHT) end
    return false
end
-- Leaving for another panel doesn't end what you're making.
function panel:Busy()
    return GetTradeskillRepeatCount ~= nil and GetTradeskillRepeatCount() > 1 or UnitCastingInfo ~= nil and select(7, UnitCastingInfo("player")) ~= nil and TradeSkillFrame ~= nil and TradeSkillFrame:IsShown()
end

function trade.IsMining(name)
    -- 2575 is the Mining skill itself.
    return name == SpellName(2575)
end

-- What you can do ---------------------------------------------------------------------------------------------
local function Make(count)
    if not chosen or not CanMake() then return end
    if PartialPlayTime and PartialPlayTime() then return panels.Say(W.TIRED) end
    if NoPlayTime and NoPlayTime() then return panels.Say(W.TIRED) end
    DoTradeSkill(chosen.index, count)
end

local function Star(recipe)
    ns.char.favorites[recipe.key] = not ns.char.favorites[recipe.key] or nil
    Fill(true)
end

local function Menu(recipe)
    local items = { { text = recipe.name, header = true } }
    if panel:IsFolded() then
        items[2] = { text = W.SEE, run = function()
            Choose(recipe, true)
            panel:Fold(false)
        end }
    end
    items[#items + 1] = { text = ns.char.favorites[recipe.key] and W.STAR_OFF or W.STAR_ON, run = function() Star(recipe) end }
    -- Enchanting and Beast Training only start from the game's own button.
    if source == trade then
        local can = recipe.available > 0
        local function Create(count) return can and function()
            Choose(recipe, true)
            Make(count)
        end or nil end
        items[#items + 1] = { text = W.CREATE, color = not can and "muted" or nil, run = Create(1) }
        items[#items + 1] = { text = W.CREATE_ALL, note = can and tostring(recipe.available) or nil, color = not can and "muted" or nil, run = Create(recipe.available) }
    end
    local link = source.Chat(recipe)
    local chat = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if link and chat then items[#items + 1] = { text = W.LINK, run = function() chat(link) end } end
    return items
end

-- Building it ----------------------------------------------------------------------------------------------
local function FilterButton(id)
    local button = ui.Button(side, W.FILTERS[id][1], 60, function(self)
        if self.off then return end
        only[id] = not only[id]
        self:SetActive(only[id])
        Fill()
    end, true)
    button:FitText(40)
    button:SetHeight(24)
    button.id = id
    ui.Hover(button, function(t)
        local words = button.off and W.NO_GAIN or W.FILTERS[id][2]
        if words then t:Text(words) end
    end, "above")
    return button
end

function panel:Build(body)
    self.amount = 1
    side = kit.Side(body)
    search = kit.Search(side, W.SEARCH, function() Fill() end)
    search:SetPoint("TOPLEFT", 10, -10)
    search:SetPoint("TOPRIGHT", -11, -10)
    side.filters = {}
    for index, id in ipairs({ "make", "gain", "star" }) do side.filters[index] = FilterButton(id) end
    side.slot = ui.Dropdown(side, 100, function() return slot and _G[slot] or W.ALL_SLOTS end, function()
        local seen, items = {}, { { text = W.ALL_SLOTS, selected = slot == nil, run = function()
            slot = nil
            side.slot:Refresh()
            Fill()
        end } }
        for _, recipe in ipairs(recipes) do
            local id = recipe.slot
            if id and _G[id] and not seen[id] then
                seen[id] = true
                items[#items + 1] = { text = _G[id], selected = slot == id, run = function()
                    slot = id
                    side.slot:Refresh()
                    Fill()
                end }
            end
        end
        return items
    end)
    side.slot:SetPoint("BOTTOMLEFT", 10, 10)
    side.slot:SetPoint("BOTTOMRIGHT", -11, 10)
    list = kit.List(side, MakeRow, FillRow, function(item, button, row)
        if item.title then
            folded[item.title] = not folded[item.title] or nil
            return Fill(true)
        end
        if kit.LinkClick(source.Chat(item)) then return end
        if button == "RightButton" then return ui.OpenMenu(row, Menu(item), 190) end
        Choose(item)
        panel:Fold(false) -- to see what it takes
    end)
    side.none = theme.Label(side, "Body", "muted", "CENTER")
    side.none:SetWordWrap(true)
    side.none:SetPoint("TOPLEFT", list, "TOPLEFT", 14, -30)
    side.none:SetPoint("TOPRIGHT", list, "TOPRIGHT", -20, -30)

    main = CreateFrame("Frame", nil, body)
    main:SetPoint("TOPLEFT", side, "TOPRIGHT")
    main:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT")
    empty = theme.Label(main, "Body", "muted", "CENTER")
    empty:SetPoint("CENTER")

    -- Your skill, across the top of the page.
    local skill = CreateFrame("Frame", nil, main)
    main.skill = skill
    skill:SetPoint("TOPLEFT", 16, -14)
    skill:SetPoint("TOPRIGHT", -16, -14)
    skill:SetHeight(24)
    skill.label = theme.Label(skill, "Body", "muted")
    skill.label:SetPoint("TOPLEFT")
    skill.label:SetText(W.SKILL)
    skill.value = theme.Label(skill, "Number", "text", "RIGHT")
    skill.value:SetPoint("TOPRIGHT")
    skill.bar = ui.Bar(skill, 6)
    skill.bar:SetPoint("BOTTOMLEFT")
    skill.bar:SetPoint("BOTTOMRIGHT")

    -- The recipe's name, with the star that keeps it at hand.
    top = CreateFrame("Frame", nil, main)
    top:SetPoint("TOPLEFT", skill, "BOTTOMLEFT", 0, -12)
    top:SetPoint("TOPRIGHT", skill, "BOTTOMRIGHT", 0, -12)
    top:SetHeight(46)
    top.item = kit.Item(top, 42)
    top.item:SetPoint("TOPLEFT")
    top.item:SetPoint("TOPRIGHT", -36, 0)
    theme.SetFont(top.item.name, "Title")
    theme.Ink(top.item.name, "accent")
    top.item.name:ClearAllPoints()
    top.item.name:SetPoint("TOPLEFT", top.item.box, "TOPRIGHT", 10, -5)
    top.item.name:SetPoint("RIGHT")
    top.item.tip = function(tooltip)
        if chosen and chosen.goods then tooltip:SetHyperlink("item:" .. chosen.goods) elseif chosen then source.Tip(tooltip, chosen.index) end
    end
    top.item:SetScript("OnClick", function() if chosen then kit.LinkClick(source.Chat(chosen)) end end)
    top.small = theme.Label(top.item, "Small", "muted")
    top.small:SetPoint("BOTTOMLEFT", top.item.box, "BOTTOMRIGHT", 10, 5)
    top.small:SetPoint("RIGHT")
    top.star = ui.IconButton(top, "IconStarEmpty", 28, function()
        if chosen then Star(chosen) end
    end)
    top.star:SetPoint("TOPRIGHT", 0, -8)
    ui.Explain(top.star, function() return chosen and ns.char.favorites[chosen.key] and W.STAR_OFF or W.STAR_ON end, nil, "above")

    stack = kit.Stack(main, "professions")
    stack:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -12)
    ui.PlaceScroll(stack, 54)
    about = stack:Add(kit.TextCard("about", W.ABOUT))
    reagents = stack:Add(kit.Card("reagents", W.REAGENTS))
    reagents.items = {}
    reagents.rows, reagents.needs, reagents.shown = {}, {}, false -- until a recipe is picked
    function reagents:Measure(width)
        local y = kit.Pairs(self, self.rows, width, self.top - 3)
        if #self.rows > 0 and #self.needs > 0 then y = y + 6 end
        for index, reagent in ipairs(self.needs) do
            local item = self.items[index]
            if not item then
                item = kit.Item(self.inside, 28)
                item.tip = function(tooltip) ReagentTip(tooltip, item, chosen.reagents[index], index) end
                self.items[index] = item
            end
            item.link = reagent.link
            item:Fill(reagent.icon, reagent.name)
            item.note:SetText(L.OF:format(stats.Comma(reagent.have), stats.Comma(reagent.need)))
            theme.Ink(item.note, reagent.have >= reagent.need and "good" or "bad")
            item.icon:SetDesaturated(reagent.have < reagent.need)
            item:SetPoint("TOPLEFT", 12, -y)
            item:SetWidth(width - 24)
            item:Show()
            y = y + 34
        end
        for index = #self.needs + 1, #self.items do self.items[index]:Hide() end
        return y + 8
    end

    -- The buttons at the bottom.
    buttons = CreateFrame("Frame", nil, main)
    buttons:SetPoint("BOTTOMLEFT", 16, 14)
    buttons:SetPoint("BOTTOMRIGHT", -16, 14)
    buttons:SetHeight(28)
    buttons.create = ui.Button(buttons, W.CREATE, 110, function()
        if source == trade then Make(panel.amount) end
    end)
    buttons.create:SetPoint("RIGHT")
    buttons.all = ui.Button(buttons, W.CREATE_ALL, 100, function() Make(MostToMake()) end, true)
    buttons.all:SetPoint("RIGHT", buttons.create, "LEFT", -8, 0)
    ui.Explain(buttons.all, W.CREATE_ALL, function() return W.CREATE_ALL_TIP:format(MostToMake()) end, "above")
    amount = ui.Number(buttons, function() return panel.amount end, function(value) panel.amount = value end, { low = 1, high = 999, width = 44 })
    amount:SetPoint("LEFT")
end

function panel:Resize()
    self:Halves(side, main)
    local wide = self.side
    -- The filter buttons share the line; words that don't fit are drawn smaller.
    local y, x = -44, 10
    local share = 0
    for _, button in ipairs(side.filters) do
        button.natural = button:FitText(40)
        share = share + button.natural
    end
    share = (wide - 21 - 12) / share
    for index, button in ipairs(side.filters) do
        -- The last one takes what rounding left over, so the row ends right under the search box.
        local size = index < #side.filters and math.floor(button.natural * share) or wide - 11 - x
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", x, y)
        button:SetWidth(size)
        x = x + size + 6
    end
    local slots = false
    for _, recipe in ipairs(recipes) do slots = slots or recipe.slot ~= nil end
    if not slots then slot = nil end
    side.slot:SetShown(slots)
    side.slot:Refresh()
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", 0, -76)
    list:SetPoint("BOTTOMRIGHT", -1, slots and 44 or 6)
    main.skill:SetHeight(math.floor(18 * theme.TextScale()) + 6)
    stack:LayOut()
end

function panel:Update()
    Read()
    local name, rank, most = source.Line()
    self:Title(name or "", #recipes == 1 and W.COUNT_ONE or W.COUNT:format(#recipes))
    -- Your skill or, for Beast Training, what your pet can still learn.
    local skilled, points, spent = (most or 0) > 0, 0, 0
    if not skilled and source == craft and GetPetTrainingPoints then points, spent = GetPetTrainingPoints() end
    local lined = skilled or (points or 0) > 0
    main.skill:SetShown(lined)
    main.skill.bar:SetShown(skilled)
    main.skill.label:SetText(skilled and W.SKILL or W.POINTS)
    top:SetPoint("TOPLEFT", main.skill, lined and "BOTTOMLEFT" or "TOPLEFT", 0, lined and -12 or 0)
    top:SetPoint("TOPRIGHT", main.skill, lined and "BOTTOMRIGHT" or "TOPRIGHT", 0, lined and -12 or 0)
    if skilled then
        main.skill.value:SetText(L.OF:format(rank, most))
        main.skill.bar:SetPart(rank / most, rank >= most and "good" or "ink")
    elseif lined then
        main.skill.value:SetText(points - (spent or 0))
    end
    for _, button in ipairs(side.filters) do
        if button.id == "gain" then
            button.off = not rising
            button:SetAlpha(rising and 1 or 0.45)
            button:SetActive(only.gain and rising)
        end
    end
    -- The same recipe as before, wherever it is in the list now.
    local key = chosen and chosen.key
    chosen = nil
    for _, recipe in ipairs(recipes) do if recipe.key == key then chosen = recipe end end
    Fill(true)
    Tabs()
end

-- One window for both: opening Enchanting while Tailoring is open puts Tailoring away.
function panel:Opened(frame)
    local now = frame == CraftFrame and craft or trade
    if now ~= source then chosen, slot = nil, nil end
    source = now
    for name, other in pairs(self.attached) do
        if other ~= frame and other:IsShown() and not InCombatLockdown() then HideUIPanel(other) end
    end
    local name = source.Line()
    if panel.line ~= name then
        panel.line, chosen, slot, panel.amount = name, nil, nil, 1
        search:SetText("")
        search.words = ""
    end
    -- What the trainer or another addon picked in the game's window.
    Read()
    local picked = source.Selected()
    if not chosen then for _, recipe in ipairs(recipes) do if recipe.index == picked then chosen = recipe end end end
    CoverCreate()
end

function panel:Closed()
    search:ClearFocus()
    if CraftCreateButton then panels.Uncover(CraftCreateButton) end
end

panel:Follow({ "TRADE_SKILL_UPDATE", "CRAFT_UPDATE", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "UNIT_PET_TRAINING_POINTS" }, 0.1)
ns.On("UPDATE_TRADESKILL_RECAST", function()
    -- The game counts down the ones still to make.
    if panel:IsOpen() and source == trade and GetTradeskillRepeatCount then
        panel.amount = math.max(1, GetTradeskillRepeatCount())
        amount:Refresh()
    end
end)
ns.On("GET_ITEM_INFO_RECEIVED", function()
    if not panel:IsOpen() then return end
    if late and GameTooltip:IsOwned(late) then ns.Soon("reagentTip", 0.05, function() if late and GameTooltip:IsOwned(late) then kit.ItemTip(late, late.tip) end end) end
    for _, recipe in ipairs(recipes) do if recipe.late then return panel:Refresh(0.3) end end
end)
-- Another profession opened while this window was up: the game doesn't hide and show its own for that.
ns.On("TRADE_SKILL_SHOW", function()
    if panel:IsOpen() and TradeSkillFrame and TradeSkillFrame:IsShown() and panel.line ~= trade.Line() then panel:Open(TradeSkillFrame) end
end)
ns.On("CRAFT_SHOW", function()
    if panel:IsOpen() and CraftFrame and CraftFrame:IsShown() and panel.line ~= craft.Line() then panel:Open(CraftFrame) end
end)
