local _, ns = ...

-- Your pet: how it looks, how it feels and what it can take. Hunters get happiness, loyalty and training points too.
local theme, ui, L, stats, api = ns.theme, ns.ui, ns.L, ns.stats, ns.api

local PAD, GAP = 16, 10
local page = { id = "pet", blizzard = "PetPaperDollFrame", label = L.TAB_PET, folds = true }
local stage, model, scroll
local cards = {}
local CARDS = { "care", "stats", "fight" }
local group

function page.Available() return HasPetUI ~= nil and HasPetUI() and true or false end

local function BuildModel(parent)
    stage = CreateFrame("Frame", nil, parent)
    stage:SetClipsChildren(true)
    theme.Fade(theme.Block(stage, "panelTop"), "panelTop", "panelBottom")
    local glow = theme.Texture(stage, "BORDER")
    glow:SetTexture(theme.MEDIA .. "Glow")
    glow:SetPoint("CENTER")
    theme.Tint(glow, "accent", 0.18)
    stage.glow = glow
    stage.light = ns.stage.Light(stage)
    model = ui.Model(stage, function(self) self:SetUnit("pet", false) end, 0.6)
    model:SetPoint("TOPLEFT", 6, -6)
    model:SetPoint("BOTTOMRIGHT", -6, 66)
    stage.name = theme.Label(stage, "Name", "accent", "CENTER")
    stage.name:SetPoint("BOTTOMLEFT", 8, 38)
    stage.name:SetPoint("BOTTOMRIGHT", -8, 38)
    stage.about = theme.Label(stage, "Small", "muted", "CENTER")
    stage.about:SetPoint("BOTTOMLEFT", 8, 22)
    stage.about:SetPoint("BOTTOMRIGHT", -8, 22)
    stage.xp = ui.Bar(stage, 7)
    stage.xp:SetPoint("BOTTOMLEFT", 24, 9)
    stage.xp:SetPoint("BOTTOMRIGHT", -24, 9)
    ui.Hover(stage.xp, function(t)
        local current, needed = GetPetExperience()
        t:Title(L.PET_XP, L.OF:format(stats.Comma(current), stats.Comma(needed)))
        t:Text(L.PET_XP_TIP)
    end, "above")
end

-- One card with rows of { label, value, tip, color }.
local function FillCard(id, rows, width)
    local card = cards[id]
    if not card then
        card = ui.Card(scroll.content, L.PET_CARDS[id])
        card.rows = {}
        group:Dress(card, id)
        cards[id] = card
    end
    local height = math.floor(20 * theme.TextScale())
    for index, data in ipairs(rows) do
        local row = card.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, card)
            row.label = theme.Label(row, "Body", "cardMuted")
            row.label:SetPoint("LEFT")
            row.value = theme.Label(row, "Number", "cardText", "RIGHT")
            row.value:SetPoint("RIGHT")
            row.label:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
            ui.Hover(row, function(t)
                t:Title(row.data[1], row.data[2])
                if row.data[3] then t:Text(row.data[3]) end
            end)
            card.rows[index] = row
        end
        row.data = data
        row.label:SetText(data[1])
        row.value:SetText(data[2])
        theme.Ink(row.value, data[4] or "cardText")
        row:SetPoint("TOPLEFT", 11, -(35 + (index - 1) * height))
        row:SetSize(width - 22, height)
        row:Show()
    end
    for index = #rows + 1, #card.rows do card.rows[index]:Hide() end
    if #rows == 0 then card:Hide() end
    return card, #rows > 0 and 35 + #rows * height + 8 or 0
end

local function CareRows()
    local rows = {}
    local happiness, damage, loyaltyRate = nil, nil, nil
    if GetPetHappiness then happiness, damage, loyaltyRate = GetPetHappiness() end
    if happiness then
        rows[1] = { L.PET_HAPPINESS, L.PET_MOODS[happiness] or "", L.PET_HAPPINESS_TIP:format(damage or 100),
            ({ "bad", "cardText", "good" })[happiness] }
    end
    local loyalty = GetPetLoyalty and GetPetLoyalty()
    if loyalty and loyalty ~= "" then
        local rate = loyaltyRate or 0
        rows[#rows + 1] = { L.PET_LOYALTY, loyalty, rate > 0 and L.PET_LOYALTY_UP or rate < 0 and L.PET_LOYALTY_DOWN or L.PET_LOYALTY_TIP }
    end
    if GetPetTrainingPoints then
        local total, spent = GetPetTrainingPoints()
        if total then rows[#rows + 1] = { L.PET_TRAINING, stats.Comma(total - (spent or 0)), L.PET_TRAINING_TIP } end
    end
    local foods = GetPetFoodTypes and { GetPetFoodTypes() } or {}
    if #foods > 0 then rows[#rows + 1] = { L.PET_EATS, table.concat(foods, ", "), L.PET_EATS_TIP } end
    return rows
end

local function StatRows()
    local rows = {}
    for index, key in ipairs({ "str", "agi", "sta", "int", "spi" }) do
        local _, value = UnitStat("pet", index)
        rows[index] = { L.STATS[key][1], stats.Comma(value or 0) }
    end
    rows[1][3], rows[2][3], rows[3][3] = L.PET_STR_TIP, L.PET_AGI_TIP, L.PET_STA_TIP
    rows[#rows + 1] = { L.STATS.health[1], stats.Comma(UnitHealthMax("pet") or 0) }
    if (UnitPowerMax("pet", 0) or 0) > 0 then rows[#rows + 1] = { L.STATS.mana[1], stats.Comma(UnitPowerMax("pet", 0)) } end
    return rows
end

local function FightRows()
    local base, up, down = UnitAttackPower("pet")
    local low, high = UnitDamage("pet")
    local speed = UnitAttackSpeed("pet")
    local _, armor = UnitArmor("pet")
    low, high, speed, armor = low or 0, high or 0, speed or 0, armor or 0
    local rows = {
        { L.STATS.ap[1], stats.Comma((base or 0) + (up or 0) + (down or 0)), L.PET_AP_TIP },
        { L.PET_DAMAGE, L.RANGE:format(stats.Comma(math.floor(low)), stats.Comma(math.ceil(high))),
            speed > 0 and L.PET_DAMAGE_TIP:format(stats.Format("decimal", (low + high) / 2 / speed)) or nil },
        { L.PET_SPEED, stats.Format("speed", speed), L.PET_SPEED_TIP },
        { L.STATS.armor[1], stats.Comma(armor), L.PET_ARMOR_TIP:format(api.GetArmorReduction(armor, UnitLevel("pet")) * 100, UnitLevel("pet")) },
    }
    for index, school in ipairs({ "fire", "nature", "frost", "shadow", "arcane" }) do
        local _, total = UnitResistance("pet", index + 1)
        rows[#rows + 1] = { L.STATS[school][3] or L.STATS[school][1], stats.Comma(total or 0) }
    end
    return rows
end

function page.Build(parent)
    BuildModel(parent)
    scroll = ui.Scroll(parent)
    group = ui.BoxGroup("pet", { scroll = scroll, LayOut = function(glide) page.Update(glide) end })
    page.empty = theme.Label(parent, "Body", "muted", "CENTER")
    page.empty:SetPoint("CENTER")
    page.empty:SetText(L.NO_PET)
end

function page.Resize(width, height)
    if not stage then return end
    local side = width >= 600
    stage:ClearAllPoints()
    scroll:ClearAllPoints()
    stage:SetPoint("TOPLEFT")
    if side then
        stage:SetSize(math.floor(width * 0.42), height)
        scroll:SetPoint("TOPLEFT", stage, "TOPRIGHT", PAD, -PAD)
    else
        stage:SetSize(width, math.floor(height * 0.42))
        scroll:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", PAD, -PAD)
    end
    ui.PlaceScroll(scroll, PAD)
    local size = math.max(stage:GetWidth(), stage:GetHeight()) * 0.95
    stage.glow:SetSize(size, size)
    stage.light:Place(math.min(stage:GetWidth(), 380), stage:GetHeight() - 76)
    if page.frame and page.frame:IsVisible() then page.Update() end
end

function page.Update(glide)
    if not stage then return end
    local here = UnitExists("pet") and page.Available()
    stage:SetShown(here)
    scroll:SetShown(here)
    page.empty:SetShown(not here)
    if not here then return end
    if page.pet ~= UnitGUID("pet") then
        page.pet = UnitGUID("pet")
        model:Reload()
    end
    stage.name:SetText(UnitName("pet") or "")
    stage.about:SetText(strtrim(L.LEVEL:format(UnitLevel("pet")) .. " " .. (UnitCreatureFamily("pet") or "")))
    local current, needed = 0, 0
    if GetPetExperience then current, needed = GetPetExperience() end
    stage.xp:SetShown((needed or 0) > 0)
    if (needed or 0) > 0 then stage.xp:SetPart(current / needed, "chip") end

    local width = math.floor(scroll:GetWidth() - ui.BarRoom(PAD))
    if width < 50 then return end
    local _, isHunter = HasPetUI()
    -- Its stats and how it fights stand side by side where there's room and nothing is between them.
    local beside = width >= 400 * theme.TextScale()
    local half = math.floor((width - GAP) / 2)
    local rows = { care = isHunter and CareRows() or {}, stats = StatRows(), fight = FightRows() }
    local order = group:Order(CARDS)
    if #rows.care == 0 then FillCard("care", rows.care, width) end
    local y, index = 0, 1
    while order[index] do
        local id, following = order[index], order[index + 1]
        index = index + 1
        if #rows[id] > 0 then
            local pair = beside and id ~= "care" and following and following ~= "care"
            local card, height = FillCard(id, rows[id], pair and half or width)
            local folded = group:Mark(card)
            if folded then height = ui.BOX_FOLDED end
            if pair then
                index = index + 1
                local other, otherHeight = FillCard(following, rows[following], half)
                local otherFolded = group:Mark(other)
                if otherFolded then otherHeight = ui.BOX_FOLDED end
                local tall = math.max(height, otherHeight)
                group:Place(card, 0, y, half, folded and height or tall, glide)
                group:Place(other, width - half, y, half, otherFolded and otherHeight or tall, glide)
                height = tall
            else
                group:Place(card, 0, y, width, height, glide)
            end
            y = y + height + GAP
        end
    end
    scroll.content:SetWidth(width)
    scroll:SetContentHeight(y - GAP + 2)
end

ns.AddPage(page)

-- These come for you as well, many times in a fight, and then say nothing about your pet.
local ITS_OWN = { UNIT_STATS = true, UNIT_RESISTANCES = true, UNIT_DAMAGE = true, UNIT_ATTACK_POWER = true, UNIT_ATTACK_SPEED = true, UNIT_AURA = true,
    UNIT_MODEL_CHANGED = true }
for _, event in ipairs({ "UNIT_PET", "PET_UI_UPDATE", "PET_UI_CLOSE", "UNIT_PET_EXPERIENCE", "UNIT_PET_TRAINING_POINTS", "UNIT_HAPPINESS",
    "UNIT_STATS", "UNIT_RESISTANCES", "UNIT_DAMAGE", "UNIT_ATTACK_POWER", "UNIT_ATTACK_SPEED", "UNIT_AURA", "UNIT_MODEL_CHANGED" }) do
    ns.On(event, function(unit)
        if unit and unit ~= "pet" and (unit ~= "player" or ITS_OWN[event]) then return end
        ns.Soon("pet", 0.15, function()
            if not ns.window:IsShown() or not ns.window.header then return end
            ns.window:UpdateChrome(true) -- the Pet tab comes and goes with the pet
            if page.frame and page.frame:IsVisible() then page.Update() end
        end)
    end)
end
