local _, ns = ...

-- Swapping gear: click a slot to see everything in your bags that fits it, and gear sets.
--
-- With ItemRack (or one of its variants) on, both step aside. Its menus hang on the game's slot buttons, which are the
-- ones in this window, so they open here just as they do on the standard panel.
local theme, ui, L, api = ns.theme, ns.ui, ns.L, ns.api

local swap = {}
ns.swap = swap

-- ItemRack ---------------------------------------------------------------------------------------
local function ItemRackOn() return type(ItemRack) == "table" and type(ItemRack.BuildMenu) == "function" end
swap.ItemRackOn = ItemRackOn

-- On the game's own panel ItemRack opens its menus down from the weapons and to the right of everything else. Here that would
-- lay them over your numbers, where the mouse then finds two things at once. So once ItemRack has placed a menu for one of
-- these slots, it's asked to place it again over your character: up from the weapons, and inward from both sides, where the
-- lower half of a column grows upward to stay clear of the weapons.
local sides, low, count = {}, {}, {}
for _, definition in ipairs(ns.data.SLOTS) do
    count[definition.side] = (count[definition.side] or 0) + 1
    sides[definition.frame] = definition.side
    -- For the weapons it's the right half: their menus grow to the left, clear of the column beside them.
    low[definition.frame] = count[definition.side] > (definition.side == "bottom" and 2 or 4)
end

-- As large as the gear slots, and nothing under it answers to the mouse. Both only here: ItemRack sets its own size and
-- behavior again each time it places a menu somewhere else.
local function FitItemRackMenu()
    local menu, button = ItemRackMenuFrame, ItemRackMenu1
    menu:SetScale(CharacterHeadSlot:GetWidth() / (button and button:GetWidth() > 0 and button:GetWidth() or 36))
    menu:EnableMouse(true)
end

local placing = false
local function PlaceItemRackMenu(_, slot, _, _, movable, target)
    if placing or movable or target or type(slot) ~= "table" or not slot.GetName then return end
    local name = slot:GetName() or ""
    local side = sides[name]
    if not side then return end
    placing = true
    -- Another addon's inside: if it has changed, its menu simply stays where it was.
    pcall(function()
        if side == "bottom" then
            if low[name] then
                ItemRack.DockWindows("BOTTOMRIGHT", slot, "TOPRIGHT", "VERTICAL")
            else
                ItemRack.DockWindows("BOTTOMLEFT", slot, "TOPLEFT", "VERTICAL")
            end
        elseif side == "right" then
            if low[name] then
                ItemRack.DockWindows("BOTTOMRIGHT", slot, "BOTTOMLEFT", "HORIZONTAL")
            else
                ItemRack.DockWindows("TOPRIGHT", slot, "TOPLEFT", "HORIZONTAL")
            end
        elseif low[name] then
            ItemRack.DockWindows("BOTTOMLEFT", slot, "BOTTOMRIGHT", "HORIZONTAL")
        end
        FitItemRackMenu()
    end)
    placing = false
end

local hooked = false
local function HookItemRack()
    if hooked or not ns.db.replace or not ItemRackOn() or type(ItemRack.DockWindows) ~= "function" then return end
    hooked = true
    hooksecurefunc(ItemRack, "DockWindows", PlaceItemRackMenu)
end

local function OpenItemRackSets(owner)
    -- Another addon's inside: if it has changed, say how to get there instead.
    local ok = pcall(function()
        if ItemRackMenuFrame:IsShown() then return ItemRackMenuFrame:Hide() end
        -- Along the bottom line to the right, so it's never over the button's own tooltip.
        ItemRack.DockWindows("BOTTOMLEFT", owner, "BOTTOMRIGHT", "HORIZONTAL")
        FitItemRackMenu()
        ui.HideTip()
        ItemRack.BuildMenu(20)
    end)
    if not ok then ns.Print(L.ITEMRACK_SETS) end
end

function swap.Active()
    return ns.db.swap and not ItemRackOn()
end

-- What fits where --------------------------------------------------------------------------------
local FITS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 }, INVTYPE_TABARD = { 19 }, INVTYPE_AMMO = { 0 },
}
local DUAL_WIELD = 674

local function Fits(location, slotID)
    for _, id in ipairs(FITS[location] or {}) do
        if id == slotID then return id ~= 17 or location ~= "INVTYPE_WEAPON" or api.IsSpellKnown(DUAL_WIELD) end
    end
    return false
end

-- Only weapons can be changed in a fight.
local function CanSwapNow(slotID)
    if not InCombatLockdown() or (slotID >= 16 and slotID <= 18) or slotID == 0 then return true end
    ns.Print(L.NO_SWAP_IN_COMBAT)
    return false
end

-- Calls handler(bag, place, link, location) for everything in your bags.
local function ForEachBagItem(handler)
    for bag = 0, 4 do
        for place = 1, api.GetContainerNumSlots(bag) or 0 do
            local link = api.GetContainerItemLink(bag, place)
            if link then
                local itemID, _, _, location, icon = api.GetItemInfoInstant(link)
                if itemID and handler(bag, place, link, location, icon, itemID) then return end
            end
        end
    end
end

-- The list ---------------------------------------------------------------------------------------
local list
-- The items are as large as the gear slots.
local SIZE, CELL = 37, 41

local function BuildList()
    list = CreateFrame("Frame", nil, ns.stage.frame)
    list:SetFrameStrata("DIALOG")
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    theme.Block(list, "window")
    theme.Border(list, "headerRule")
    list.title = theme.Label(list, "Small", "muted")
    list.title:SetPoint("TOPLEFT", 8, -7)
    list.buttons = {}
    list:Hide()
    list:SetScript("OnUpdate", function(self, elapsed)
        -- Closes a moment after the mouse has left both the slot and the list.
        local near = self:IsMouseOver(10, -10, -10, 10) or (self.owner and self.owner:IsMouseOver())
        self.away = near and 0 or (self.away or 0) + elapsed
        if self.away > 0.45 then swap.Close() end
    end)
end

function swap.Close()
    if not list or not list:IsShown() then return end
    GameTooltip:Hide()
    ui.Fade(list, false, 0.1)
end

local function TakeOff(slotID)
    if not CanSwapNow(slotID) then return end
    PickupInventoryItem(slotID)
    if not CursorHasItem() then return end
    for bag = 0, 4 do
        for place = 1, api.TakesAll(bag) and api.GetContainerNumSlots(bag) or 0 do
            if not api.GetContainerItemLink(bag, place) then
                if bag == 0 then PutItemInBackpack() else PutItemInBag(api.BagSlot(bag)) end
                return
            end
        end
    end
    ClearCursor()
    ns.Print(L.BAGS_FULL)
end

local function ListButton(index)
    local button = list.buttons[index]
    if button then return button end
    button = CreateFrame("Button", nil, list)
    button:SetSize(SIZE, SIZE)
    button.icon = theme.Texture(button, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button.edge = theme.Border(button, "border", 1, "OVERLAY")
    button.level = theme.Label(button, "Tiny", "text", "RIGHT")
    button.level:SetPoint("BOTTOMRIGHT", -2, 2)
    ui.Glow(button, "accent", 0.25)
    button:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.takeOff then
            GameTooltip:SetText(L.TAKE_OFF)
        else
            GameTooltip:SetBagItem(self.bag, self.place)
        end
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self)
        -- One click, one swap: the same pick up and drop you'd do by hand.
        if CursorHasItem() or not CanSwapNow(self.slotID) then return end
        if self.takeOff then
            TakeOff(self.slotID)
        else
            api.PickupContainerItem(self.bag, self.place)
            if CursorHasItem() then EquipCursorItem(self.slotID) end
        end
        swap.Close()
    end)
    list.buttons[index] = button
    return button
end

function swap.Open(definition, owner)
    if not list then BuildList() end
    if list:IsShown() and list.owner == owner then return swap.Close() end
    local count = 0
    -- As many across as fit between the two columns of slots.
    local columns = math.max(4, math.min(6, math.floor((ns.stage.frame:GetWidth() - 124) / CELL)))
    local function Add()
        count = count + 1
        local button = ListButton(count)
        button.slotID, button.takeOff = definition.id, false
        button:SetPoint("TOPLEFT", 7 + ((count - 1) % columns) * CELL, -24 - math.floor((count - 1) / columns) * CELL)
        button:Show()
        return button
    end
    ForEachBagItem(function(bag, place, link, location, icon, itemID)
        if not Fits(location, definition.id) or not api.CanUseItem(itemID) or count >= 35 then return end
        local button = Add()
        button.bag, button.place = bag, place
        button.icon:SetTexture(icon)
        local _, _, quality = api.GetItemInfo(link)
        button.edge:Paint(theme.colors["q" .. (quality or 1)] and "q" .. (quality or 1) or "border")
        button.level:SetText(not definition.cosmetic and api.GetItemLevel(link) or "")
    end)
    local found = count
    if ns.gear.slots[definition.id] and ns.gear.slots[definition.id].link and definition.id ~= 0 then
        local button = Add()
        button.takeOff = true
        button.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        button.edge:Paint("border")
        button.level:SetText("")
    end
    for index = count + 1, #list.buttons do list.buttons[index]:Hide() end
    list.title:SetText(found > 0 and L.SLOTS[definition.id] or L.NOTHING_FITS:format(L.SLOTS[definition.id]))
    list:SetSize(math.max(math.min(count, columns) * CELL + 10, list.title:GetStringWidth() + 16),
        24 + math.max(0, math.ceil(count / columns)) * CELL + 3)
    list:ClearAllPoints()
    if definition.side == "bottom" then
        list:SetPoint("BOTTOM", owner, "TOP", 0, 8)
    else
        -- One row of the list is level with the slot: the first, or the last one low in a column.
        local under, right = low[definition.frame], definition.side == "right"
        local edge = under and "BOTTOM" or "TOP"
        list:SetPoint(edge .. (right and "RIGHT" or "LEFT"), owner, edge .. (right and "LEFT" or "RIGHT"), right and -8 or 8,
            under and -7 or 24)
    end
    list.owner, list.away = owner, 0
    GameTooltip:Hide()
    ui.Fade(list, true, 0.12)
end

-- A plain left click picks the item up, as always in the game. If your hand was empty before, it goes straight back and the
-- list opens. Dragging, linking, repairing, enchanting and dropping an item on a slot are left alone, and so is
-- right-clicking.
function swap.Attach(definition, button)
    button:HookScript("PreClick", function(_, mouse)
        swap.clean = mouse == "LeftButton" and not CursorHasItem() and not GetCursorInfo() and not SpellIsTargeting()
            and not InRepairMode() and not IsModifiedClick() and not IsAltKeyDown() and swap.Active()
    end)
    button:HookScript("OnClick", function(self)
        if not swap.clean then return end
        swap.clean = false
        if CursorHasItem() then ClearCursor() end
        swap.Open(definition, self)
    end)
    button:HookScript("OnDragStart", function() swap.Close() end)
end

-- Gear sets --------------------------------------------------------------------------------------
-- ns.char.sets: a list of { name, items = { [slot] = item link } }.
local WEARABLE = {}
for _, definition in ipairs(ns.data.SLOTS) do if definition.id ~= 0 then WEARABLE[#WEARABLE + 1] = definition.id end end

-- The part of a link that tells two copies of an item apart: the item, its enchant and its random bonus.
local function Identity(link)
    if type(link) ~= "string" then return nil end
    local fields = { strsplit(":", link:match("item:([%-%d:]+)") or "") }
    return (fields[1] or "") .. ":" .. (fields[2] or "") .. ":" .. (fields[7] or "")
end

local function Worn(slotID) return Identity(GetInventoryItemLink("player", slotID)) end

function swap.Wearing(set)
    for slotID, link in pairs(set.items) do if Worn(slotID) ~= Identity(link) then return false end end
    return next(set.items) ~= nil
end

-- One round of swaps. Returns how many slots still need something, and the names of items that are nowhere to be found.
local function WearRound(set)
    local waiting, missing, used = 0, {}, {}
    for _, slotID in ipairs(WEARABLE) do
        local wanted = Identity(set.items[slotID])
        if wanted and Worn(slotID) ~= wanted then
            local done = false
            ForEachBagItem(function(bag, place, link)
                local spot = bag .. ":" .. place
                if used[spot] or Identity(link) ~= wanted then return end
                used[spot], done = true, true
                api.PickupContainerItem(bag, place)
                if CursorHasItem() then EquipCursorItem(slotID) end
                return true
            end)
            if not done then
                -- Rings, trinkets and weapons can be in the other slot.
                for _, other in ipairs({ 11, 12, 13, 14, 16, 17 }) do
                    if not done and other ~= slotID and Worn(other) == wanted
                        and Identity(set.items[other]) ~= wanted then
                        done = true
                        PickupInventoryItem(other)
                        if CursorHasItem() then EquipCursorItem(slotID) end
                    end
                end
            end
            waiting = waiting + 1
            if not done then missing[#missing + 1] = (api.GetItemInfo(set.items[slotID])) or L.SLOTS[slotID] end
            if CursorHasItem() then ClearCursor() end
        end
    end
    return waiting, missing
end

function swap.Wear(set, round)
    round = round or 1
    if InCombatLockdown() then return ns.Print(L.NO_SETS_IN_COMBAT) end
    if CursorHasItem() then ClearCursor() end
    local waiting, missing = WearRound(set)
    if waiting == 0 then return end
    -- Some swaps have to wait for another, such as two rings changing places.
    if waiting > #missing and round < 4 then
        C_Timer.After(0.5, function() swap.Wear(set, round + 1) end)
    elseif #missing > 0 then
        ns.Print(L.SET_MISSING:format(set.name, table.concat(missing, ", ")))
    end
end

local function Snapshot()
    local items = {}
    for _, slotID in ipairs(WEARABLE) do items[slotID] = GetInventoryItemLink("player", slotID) end
    return items
end

local function CleanName(text)
    text = strtrim((text or ""):gsub("[|\n\r]", ""))
    return text ~= "" and text:sub(1, 40) or nil
end

local function SaveSet(name, set)
    name = CleanName(name)
    if not name then return end
    if set then
        set.name = name
    else
        for _, other in ipairs(ns.char.sets) do if other.name == name then set = other end end
        if not set then
            set = { name = name }
            table.insert(ns.char.sets, set)
        end
        set.items = Snapshot()
        ns.Print(L.SET_SAVED:format(name))
    end
end

StaticPopupDialogs.HEROIQUE_SET_NAME = {
    text = L.SET_NAME, button1 = SAVE, button2 = CANCEL, hasEditBox = true, maxLetters = 40, timeout = 0, whileDead = true,
    hideOnEscape = true, preferredIndex = 3,
    OnShow = function(self, set)
        local box = self.editBox or self.EditBox
        box:SetText(set and set.name or "")
        box:SetFocus()
    end,
    OnAccept = function(self, set) SaveSet((self.editBox or self.EditBox):GetText(), set) end,
    EditBoxOnEnterPressed = function(self, set)
        SaveSet(self:GetText(), set)
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}
StaticPopupDialogs.HEROIQUE_SET_DELETE = {
    text = L.SET_DELETE_ASK, button1 = DELETE, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3,
    OnAccept = function(_, set)
        for index, other in ipairs(ns.char.sets) do if other == set then return table.remove(ns.char.sets, index) end end
    end,
}

local function ChooseSet(owner, title, run)
    local items = { { text = title, header = true } }
    for _, set in ipairs(ns.char.sets) do items[#items + 1] = { text = set.name, run = function() run(set) end } end
    -- The first menu has to finish closing.
    C_Timer.After(0, function() ui.OpenMenu(owner, items, 190) end)
end

function swap.SetsTip()
    return ItemRackOn() and L.SETS_TIP_ITEMRACK or L.SETS_TIP
end

function swap.OpenSets(owner)
    if ItemRackOn() then return OpenItemRackSets(owner) end
    local items = {}
    for _, set in ipairs(ns.char.sets) do
        local wearing = swap.Wearing(set)
        items[#items + 1] = { text = set.name, note = wearing and L.WEARING or nil, selected = wearing,
            run = function() swap.Wear(set) end }
    end
    if #items == 0 then items[1] = { text = L.NO_SETS, header = true } end
    items[#items + 1] = { text = L.SET_NEW, color = "accent", run = function() StaticPopup_Show("HEROIQUE_SET_NAME") end }
    if #ns.char.sets > 0 then
        items[#items + 1] = { text = L.SET_UPDATE, color = "muted", run = function()
            ChooseSet(owner, L.SET_UPDATE, function(set) SaveSet(set.name) end)
        end }
        items[#items + 1] = { text = L.SET_RENAME, color = "muted", run = function()
            ChooseSet(owner, L.SET_RENAME, function(set) StaticPopup_Show("HEROIQUE_SET_NAME", nil, nil, set) end)
        end }
        items[#items + 1] = { text = L.SET_DELETE, color = "muted", run = function()
            ChooseSet(owner, L.SET_DELETE, function(set) StaticPopup_Show("HEROIQUE_SET_DELETE", set.name, nil, set) end)
        end }
    end
    ui.OpenMenu(owner, items, 200)
end

ns.On("Login", HookItemRack)
ns.On("WindowOpened", HookItemRack)
