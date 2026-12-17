-- Keepnet: the Tackle tab ("Gear & food" until 1.2.42): everything the keys use. Fishing gear
-- worn while the pole is on and the fishing skill it makes, fishing food, the lure (which one,
-- and buying it from vendors: on two tabs until 1.2.42, now side by side), and other items the
-- fishing key uses when their buff is missing.
local _, ns = ...
local Util, Gear, Buffs, Skill, W, UI = ns.Util, ns.Gear, ns.Buffs, ns.Skill, ns.Widgets, ns.UI
local Vendor, Lures = ns.Vendor, ns.Lures

local LURE_MODES = {
    { value = "auto", text = "Auto: the best lure in my bags" },
    { value = "specific", text = "Specific: the lure I choose" },
    { value = "off", text = "Off: no lures" },
}

local MAX_LURE_BUTTONS = 8

local FOOD_MODES = {
    { value = "off", text = "Off: no food" },
    { value = "auto", text = "Auto: the best fishing food in my bags" },
    { value = "specific", text = "Specific: the food I choose" },
}

local ROW = 8 -- item buttons in a row

local function Changed()
    ns.Fire("SETTINGS")
end

local function Heading(frame, text, x, y)
    local heading = W.Text(frame, "GameFontNormal", text)
    heading:SetPoint("TOPLEFT", x, y)
    return heading
end

local function Note(frame, text, x, y, width)
    local note = W.Text(frame, "GameFontDisableSmall", text)
    note:SetPoint("TOPLEFT", x, y)
    note:SetWidth(width or 360)
    note:SetJustifyH("LEFT")
    return note
end

local function ItemTooltip(owner, itemID, extra)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(itemID)
    else
        GameTooltip:SetHyperlink("item:" .. itemID)
    end
    if extra then GameTooltip:AddLine(extra, 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
end

-- Takes the item on the cursor, if there is one
local function CursorItem()
    local kind, itemID = GetCursorInfo()
    if kind == "item" and itemID then
        ClearCursor()
        return itemID
    end
end

local function ItemRow(frame, x, y, size, onClick, hint)
    local buttons = {}
    for i = 1, ROW do
        local button = W.ItemButton(frame, size, onClick)
        button:SetPoint("TOPLEFT", x + (i - 1) * (size + 4), y)
        button.hint = hint
        buttons[i] = button
    end
    return buttons
end

local function Build(frame)
    local settings = ns.settings
    local left, right = UI.LEFT, UI.LEFT + 390

    -- --------------------------------------------------------------------- fishing gear
    local y = UI.TOP - 2
    Heading(frame, "Fishing gear", left, y)
    local gear = W.Check(frame, "Wear fishing gear from my bags while the pole is equipped", function(checked)
        settings.gear = checked
        Changed()
    end)
    gear:SetPoint("TOPLEFT", left, y - 22)
    Note(frame, "Hats, boots, gloves with a fishing enchant: anything in your bags that raises Fishing "
        .. "more than what you're wearing. What it replaces is put back when the pole comes off. "
        .. "Clothing can't change in combat, so it waits for combat to end.", left, y - 44)
    local gearList = W.Text(frame, "GameFontHighlightSmall")
    gearList:SetPoint("TOPLEFT", left, y - 96)
    gearList:SetWidth(360)
    gearList:SetJustifyH("LEFT")

    -- The fishing skill now, and the buffs that raise it (its own block, "Fishing skill now",
    -- until 1.2.42: it is what the gear above and the food below add up to)
    local status = W.Text(frame, "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", left, y - 150)
    status:SetWidth(360)
    status:SetJustifyH("LEFT")

    -- ----------------------------------------------------------------------------- food
    -- (In the right column until 1.2.42, when the lures came here from the Settings tab)
    y = y - 196
    Heading(frame, "Fishing food", left, y)
    local mode = W.Dropdown(frame, 270, function() return FOOD_MODES end, function(value)
        settings.foodMode = value
        Changed()
        UI.Refresh()
    end)
    mode:SetPoint("TOPLEFT", left, y - 20)

    -- The chosen food: drop one on it, or click one of the foods found in the bags
    local function TakeFood()
        local itemID = CursorItem()
        if itemID then Buffs.SetFood(itemID) end
    end
    local foodSlot = W.ItemButton(frame, 36)
    foodSlot:SetPoint("TOPLEFT", left, y - 50)
    foodSlot.hint = "Drop another food here to change it."
    foodSlot:SetScript("OnClick", TakeFood) -- works on the empty slot too
    foodSlot:SetScript("OnReceiveDrag", TakeFood)
    local foodLabel = W.Text(frame, "GameFontHighlightSmall")
    foodLabel:SetPoint("TOPLEFT", foodSlot, "TOPRIGHT", 8, -2)
    local foodBagLabel = W.Text(frame, "GameFontDisableSmall")
    foodBagLabel:SetPoint("TOPLEFT", left, y - 98)
    local foodButtons = ItemRow(frame, left + 78, y - 92, 28, function(itemID)
        Buffs.SetFood(itemID)
    end, "Click to choose this food.")
    Note(frame, "Eaten through the fishing key when the food buff is missing. The key then waits "
        .. "11 seconds, as casting would interrupt the meal.", left, y - 128)
    -- (1.2.41: the next step needs another press, so the end of the wait is announced)
    local mealCue = W.Check(frame, "Sound and panel line when the wait is over", function(checked)
        settings.mealCue = checked
        Changed()
    end)
    mealCue:SetPoint("TOPLEFT", left, y - 160)
    frame.mealCue = mealCue

    -- ---------------------------------------------------------------------------- lures
    -- (On the Settings tab until 1.2.42)
    local ry = UI.TOP - 2
    Heading(frame, "Lures", right, ry)
    local lureMode = W.Dropdown(frame, 250, function() return LURE_MODES end, function(value)
        settings.lureMode = value
        Changed()
        UI.Refresh()
    end)
    lureMode:SetPoint("TOPLEFT", right, ry - 20)

    -- The chosen lure: drop an item on it, or click one of the lures found in the bags
    local lureSlot = CreateFrame("Button", nil, frame, "BackdropTemplate")
    lureSlot:SetSize(36, 36)
    lureSlot:SetPoint("TOPLEFT", right, ry - 50)
    W.Skin(lureSlot, W.COLORS.button, nil, "slot")
    lureSlot.icon = lureSlot:CreateTexture(nil, "ARTWORK")
    lureSlot.icon:SetPoint("TOPLEFT", 2, -2)
    lureSlot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    local function TakeCursorLure()
        local kind, itemID = GetCursorInfo()
        if kind == "item" and itemID then
            ClearCursor()
            Lures.SetSpecific(itemID)
        end
    end
    lureSlot:SetScript("OnReceiveDrag", TakeCursorLure)
    lureSlot:SetScript("OnClick", TakeCursorLure)
    lureSlot:SetScript("OnEnter", function(self)
        if settings.lureItem then
            ItemTooltip(self, settings.lureItem, "Drop another item here to change it.")
        else
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Drop a lure here, or click one from your bags below.", 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    lureSlot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local lureLabelText = W.Text(frame, "GameFontHighlightSmall")
    lureLabelText:SetPoint("TOPLEFT", lureSlot, "TOPRIGHT", 8, -2)
    local lureBagLabel = W.Text(frame, "GameFontDisableSmall", "In your bags:")
    lureBagLabel:SetPoint("TOPLEFT", lureSlot, "BOTTOMLEFT", 0, -8)

    local lureButtons = {}
    for i = 1, MAX_LURE_BUTTONS do
        local button = CreateFrame("Button", nil, frame, "BackdropTemplate")
        button:SetSize(28, 28)
        button:SetPoint("TOPLEFT", lureSlot, "BOTTOMLEFT", 74 + (i - 1) * 32, -2)
        W.Skin(button, W.COLORS.button, nil, "slot")
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetPoint("TOPLEFT", 2, -2)
        button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        button.count = W.Text(button, "NumberFontNormalSmall")
        button.count:SetPoint("BOTTOMRIGHT", -1, 1)
        button:SetScript("OnClick", function(self)
            if self.lure then Lures.SetSpecific(self.lure.id) end
        end)
        button:SetScript("OnEnter", function(self)
            if not self.lure then return end
            ItemTooltip(self, self.lure.id, self.lure.usable and ("Fishing +%d. Click to choose it."):format(self.lure.bonus)
                or (self.lure.worn and "Its cooldown is still running." or "Your fishing skill is too low for this lure."))
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        lureButtons[i] = button
    end

    local fallback = W.Check(frame, "If it runs out or needs more skill, use my best lure", function(checked)
        settings.lureFallback = checked
        Changed()
    end)
    fallback:SetPoint("TOPLEFT", lureSlot, "BOTTOMLEFT", 0, -36)

    -- --------------------------------------------------------------- lures from vendors
    -- Bought when a vendor's window opens (Vendor.lua): one of the five basic lures, chosen
    -- from a list, kept at a number in the bags; and, as a choice of its own, every
    -- Aquadynamic Fish Attractor the vendor has
    -- (In the left column until 1.2.42: now under the lure it buys)
    ry = ry - 146
    Heading(frame, "Lures from vendors", right, ry)
    local buy = W.Check(frame, "Buy a lure for me when a vendor sells it", function(checked)
        settings.buyLures = checked
        Changed()
        UI.Refresh()
    end)
    buy:SetPoint("TOPLEFT", right, ry - 22)
    -- Which lure: one of the five
    local NO_LURE = "Choose a lure"
    local lureLabel = W.Text(frame, "GameFontHighlightSmall", "Lure")
    lureLabel:SetPoint("TOPLEFT", right + 22, ry - 49)
    local lure = W.Dropdown(frame, 200, function()
        local options = {}
        for _, entry in ipairs(Vendor.LURES) do
            options[#options + 1] = { value = entry.id, text = Vendor.Label(entry) }
        end
        return options
    end, function(value)
        Vendor.Choose(value)
        Changed()
        UI.Refresh()
    end)
    lure:SetPoint("TOPLEFT", right + 60, ry - 45)
    -- How many: the bags are kept at this number
    local countBefore = W.Text(frame, "GameFontHighlightSmall", "Keep")
    countBefore:SetPoint("TOPLEFT", right + 22, ry - 71)
    local count = W.EditBox(frame, 44, nil, function(text)
        local number = tonumber(text)
        if number then
            settings.buyLureCount = math.max(1, math.min(Vendor.MOST, math.floor(number)))
        end
    end)
    count:SetPoint("LEFT", countBefore, "RIGHT", 6, 0)
    count:SetMaxLetters(3)
    local countLabel = W.Text(frame, "GameFontHighlightSmall", "in my bags at all times")
    countLabel:SetPoint("LEFT", count, "RIGHT", 8, 0)
    count.tooltipText = "With fewer than this in your bags, a vendor visit buys what is missing. With this many or more, nothing is bought."
    -- Gold that is never spent on lures: with this much or less nothing is bought, and with
    -- more, buying stops before the money would go under it
    local floorLabel = W.Text(frame, "GameFontHighlightSmall", "Never spend my last")
    floorLabel:SetPoint("TOPLEFT", right + 22, ry - 95)
    local floor = W.EditBox(frame, 56, nil, function(text)
        local number = tonumber(text)
        if number then
            settings.buyLureFloor = math.max(0, math.min(Vendor.MOST_GOLD, math.floor(number)))
        end
    end)
    floor:SetPoint("LEFT", floorLabel, "RIGHT", 6, 0)
    floor:SetMaxLetters(6)
    local floorAfter = W.Text(frame, "GameFontHighlightSmall", "gold")
    floorAfter:SetPoint("LEFT", floor, "RIGHT", 6, 0)
    -- and silver, for a character that counts in silver
    local silver = W.EditBox(frame, 36, nil, function(text)
        local number = tonumber(text)
        if number then
            settings.buyLureFloorSilver = math.max(0, math.min(99, math.floor(number)))
        end
    end)
    silver:SetPoint("LEFT", floorAfter, "RIGHT", 8, 0)
    silver:SetMaxLetters(2)
    local silverAfter = W.Text(frame, "GameFontHighlightSmall", "silver")
    silverAfter:SetPoint("LEFT", silver, "RIGHT", 6, 0)
    frame.buyLureFloorSilver = silver
    floor.tooltipText = "Buying lures never takes your money under this much gold and silver. With that much or less, nothing is bought."
    silver.tooltipText = floor.tooltipText
    for _, box in ipairs({ count, floor, silver }) do
        box:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltipText, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    frame.buyLureFloor = floor
    -- The Attractor's own switch, written in the accent colour so it isn't taken for part
    -- of the above
    local function AttractorText()
        return "Also buy every " .. Vendor.Label(Vendor.ATTRACTOR) .. " a vendor has"
    end
    local attractors = W.Check(frame, AttractorText(), function(checked)
        settings.buyAttractors = checked
        Changed()
    end)
    attractors:SetPoint("TOPLEFT", right, ry - 117)
    frame.buyLures, frame.buyLureCount, frame.buyLure, frame.buyAttractors = buy, count, lure, attractors

    -- ---------------------------------------------------------------------- other items
    -- (Its note sits on the heading's line since 1.2.42, to make room for the lures above)
    ry = ry - 142
    local otherHeading = Heading(frame, "Other items", right, ry)
    local otherNote = W.Text(frame, "GameFontDisableSmall", "coins, toys, trinkets the key uses")
    otherNote:SetPoint("LEFT", otherHeading, "RIGHT", 10, 0)
    local otherTip = "Anything else that raises Fishing for a while: a coin, a toy, a trinket. The fishing "
        .. "key uses each item on this list when its buff is missing."
    local chosenLabel = W.Text(frame, "GameFontDisableSmall", "On the list:")
    chosenLabel:SetPoint("TOPLEFT", right, ry - 28)
    local chosenButtons = ItemRow(frame, right + 78, ry - 22, 28, function(itemID)
        Buffs.RemoveExtra(itemID)
    end, "Click to take it off the list.")
    local add = W.Button(frame, "+", 28, 28, function()
        local itemID = CursorItem()
        if itemID then Buffs.AddExtra(itemID) end
    end)
    add.tooltip = "Drop any item here to put it on the list. " .. otherTip
    add:SetScript("OnReceiveDrag", function()
        local itemID = CursorItem()
        if itemID then Buffs.AddExtra(itemID) end
    end)
    local foundLabel = W.Text(frame, "GameFontDisableSmall")
    foundLabel:SetPoint("TOPLEFT", right, ry - 62)
    local foundButtons = ItemRow(frame, right + 78, ry - 56, 28, function(itemID)
        Buffs.AddExtra(itemID)
    end, "Click to put it on the list.")

    return function()
        -- Gear
        gear:SetChecked(settings.gear and true or false)
        local lines = {}
        for _, item in ipairs(Gear.Wearing()) do
            lines[#lines + 1] = ("|cff" .. ns.Tone("ok") .. "On|r  %s: %s  %s"):format(Gear.SLOT_NAMES[item.slot] or "?",
                Util.LinkName(item.link) or "?", Gear.BonusText(item.bonus))
        end
        for _, item in ipairs(Gear.Plan()) do
            lines[#lines + 1] = ("|cff" .. ns.Tone("some") .. "In bags|r  %s: %s  %s%s"):format(Gear.SLOT_NAMES[item.slot] or "?",
                Util.LinkName(item.link) or "?", Gear.BonusText(item.bonus),
                item.wornBonus > 0 and ("  (wearing %s)"):format(Gear.BonusText(item.wornBonus)) or "")
        end
        if #lines == 0 then
            lines[1] = "|cff9d9d9dNo fishing gear in your bags that beats what you're wearing.|r"
        end
        -- (four lines at most: the skill comes under them, 1.2.42)
        gearList:SetText(table.concat(lines, "\n", 1, math.min(#lines, 4)))

        -- Skill and buffs
        local parts = {}
        local rank, max, bonus, from = Skill.Get()
        if rank then
            parts[#parts + 1] = ("Fishing %d / %d%s"):format(rank, max,
                bonus > 0 and ("  |cff" .. ns.Tone("ok") .. "+%d|r  gear %d, food %d, lure %d"):format(
                    bonus, from.gear, from.food, from.lure) or "")
        else
            parts[#parts + 1] = "|cff9d9d9dFishing skill unknown.|r"
        end
local buffs = {}
        for _, buff in ipairs(Buffs.Active()) do
            buffs[#buffs + 1] = ("%s%s%s"):format(buff.name, buff.bonus and ("  +" .. buff.bonus) or "",
                buff.left and ("  |cff9d9d9d" .. Util.MinutesSeconds(buff.left) .. " left|r") or "")
        end
        -- (three lines at most, the food block comes under it: with more than two buffs they
        -- share the two lines, 1.2.42)
        if #buffs <= 2 then
            for _, text in ipairs(buffs) do parts[#parts + 1] = text end
        else
            local half = math.ceil(#buffs / 2)
            parts[#parts + 1] = table.concat(buffs, "    ", 1, half)
            parts[#parts + 1] = table.concat(buffs, "    ", half + 1, #buffs)
        end
        status:SetText(table.concat(parts, "\n"))

        -- Lures
        for _, option in ipairs(LURE_MODES) do
            if option.value == settings.lureMode then lureMode:Set(option.value, option.text) end
        end
        local specific = settings.lureMode == "specific"
        if settings.lureItem then
            lureSlot.icon:SetTexture(Util.ItemIcon(settings.lureItem))
            local name = Util.ItemInfo(settings.lureItem) or ("item " .. settings.lureItem)
            local have = Util.ItemCount(settings.lureItem)
            lureLabelText:SetText(("%s\n|cff%s%d in your bags|r"):format(name, have > 0 and "9d9d9d" or ns.Tone("none"), have))
        else
            lureSlot.icon:SetTexture(nil)
            lureLabelText:SetText("No lure chosen\n|cff9d9d9dDrop one here or click one below|r")
        end
        local alpha = specific and 1 or 0.45
        lureSlot:SetAlpha(alpha)
        lureLabelText:SetAlpha(alpha)
        fallback:SetAlpha(alpha)
        fallback:SetChecked(settings.lureFallback and true or false)

        local lures = Lures.InBags()
        for i, button in ipairs(lureButtons) do
            local lure = lures[i]
            button.lure = lure
            if lure then
                button.icon:SetTexture(Util.ItemIcon(lure.id))
                button.icon:SetDesaturated(not lure.usable)
                button.count:SetText(lure.count)
                if lure.id == settings.lureItem then
                    button:SetBackdropBorderColor(unpack(W.COLORS.accent))
                else
                    button:SetBackdropBorderColor(unpack(W.COLORS.border))
                end
                button:Show()
            else
                button:Hide()
            end
        end
        lureBagLabel:SetText(#lures > 0 and "You have:" or "No lures on you.")

        -- Lures from vendors
        local buying = settings.buyLures and true or false
        buy:SetChecked(buying)
        if not (count.HasFocus and count:HasFocus()) then
            count:SetText(tostring(Vendor.Count()))
        end
        count:SetAlpha(buying and 1 or 0.45)
        countLabel:SetAlpha(buying and 1 or 0.45)
        if not (floor.HasFocus and floor:HasFocus()) then
            floor:SetText(tostring(Vendor.Floor()))
        end
        if not (silver.HasFocus and silver:HasFocus()) then
            silver:SetText(tostring(Vendor.FloorSilver()))
        end
        silver:SetAlpha(buying and 1 or 0.45)
        silverAfter:SetAlpha(buying and 1 or 0.45)
        local chosen = Vendor.Chosen()
        -- (the item's name in the game's own language, once the game has told it, and the
        -- fishing skill it needs)
        lure:Set(chosen and chosen.id or false, chosen and Vendor.Label(chosen) or NO_LURE)
        for _, piece in ipairs({ lure, lureLabel, countBefore, floorLabel, floor, floorAfter }) do
            piece:SetAlpha(buying and 1 or 0.45)
        end
        attractors:SetChecked(settings.buyAttractors and true or false)
        -- (its name and skill in red while the character can't use it; the rest in the accent)
        attractors.label:SetText(AttractorText())
        attractors.label:SetTextColor(unpack(W.COLORS.accent))

        -- Food
        for _, option in ipairs(FOOD_MODES) do
            if option.value == settings.foodMode then mode:Set(option.value, option.text) end
        end
        local specific = settings.foodMode == "specific"
        mealCue:SetChecked(settings.mealCue ~= false)
        if settings.foodItem then
            local have = Util.ItemCount(settings.foodItem)
            foodSlot:SetItem(settings.foodItem, have, have == 0, true)
            foodLabel:SetText(("%s\n|cff%s%d in your bags|r"):format(Util.ItemInfo(settings.foodItem) or ("item " .. settings.foodItem),
                have > 0 and "9d9d9d" or ns.Tone("none"), have))
        else
            foodSlot:SetItem(nil)
            foodSlot:Show() -- stays as an empty slot to drop food on
            foodSlot.icon:SetTexture(nil)
            foodSlot.count:SetText("")
            foodLabel:SetText("No food chosen\n|cff9d9d9dDrop one here or click one below|r")
        end
        foodSlot:SetAlpha(specific and 1 or 0.45)
        foodLabel:SetAlpha(specific and 1 or 0.45)

        local foods, others = {}, {}
        for _, item in ipairs(Buffs.InBags()) do
            if item.food then
                foods[#foods + 1] = item
            elseif not Buffs.HasExtra(item.id) then
                others[#others + 1] = item
            end
        end
        for i, button in ipairs(foodButtons) do
            local item = foods[i]
            button:SetItem(item and item.id, item and item.count, item and not item.usable, item and item.id == settings.foodItem)
        end
        foodBagLabel:SetText(#foods > 0 and "In your bags:" or "No fishing food in your bags.")

        -- Other items
        local extras = settings.extraItems or {}
        for i, button in ipairs(chosenButtons) do
            local itemID = extras[i]
            button:SetItem(itemID, itemID and Util.ItemCount(itemID), itemID and not Util.Owns(itemID), false)
        end
        add:ClearAllPoints()
        add:SetPoint("TOPLEFT", chosenButtons[1], "TOPLEFT", math.min(#extras, ROW - 1) * 32, 0)
        add:SetShown(#extras < ROW)
        for i, button in ipairs(foundButtons) do
            local item = others[i]
            button:SetItem(item and item.id, item and item.count, item and not item.usable, false)
        end
        foundLabel:SetText(#others > 0 and "In your bags:" or "")
    end
end

UI.AddTab("gear", "Tackle", Build)
ns.On("GEAR", UI.Refresh)
ns.On("BUFFS", UI.Refresh)
