-- Keepnet: fishing gear. While the pole is equipped, clothing in the bags that raises Fishing
-- (a fishing hat, boots, gloves with a fishing enchant ...) is put on, and what it replaced is
-- put back when the pole comes off.
--   "GEAR"  the plan or what is worn changed
--
-- An item's bonus is read from its own tooltip ("Equip: Increased Fishing +5.", "Fishing +2"),
-- so enchants count and items new to this client are found without a list. The pole itself is
-- never swapped by that: equipping it is what turns fishing mode on.
--
-- The gear key (second half of the file) is a key of its own, apart from the fishing key: one
-- press puts the fishing pole on, which brings the clothing with it, and the next press puts
-- back what the character held, which takes the clothing off again.
--
-- What was replaced is written to the saved data before anything is equipped, so it can still
-- be put back after a /reload, a logout or a crash. Clothing can't be changed in combat; both
-- directions wait for combat to end.
--
-- Reading the bonus from tooltip lines follows FishyWashy by veiset; scoring every item and
-- restoring the previous ones is what Fishing Buddy's outfit and Forever Fishing's Gear button
-- do. Written from scratch; see CREDITS.md.
local _, ns = ...
local Util = ns.Util

local Gear = {}
ns.Gear = Gear

-- Where each kind of item goes. Weapons are left out on purpose.
local SLOTS_FOR = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
}

Gear.SLOT_NAMES = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist",
    [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring",
    [13] = "Trinket", [14] = "Trinket", [15] = "Back",
}

local function IsRed(color)
    return color and color.r and color.r > 0.99 and color.g < 0.2 and color.b < 0.2
end

-- Clothing whose use puts a lure on the pole (a lure hat) only works while worn. It ranks
-- below any standing bonus, so it is worn only where no fishing item wants the slot.
local LURE_ITEM_SCORE = 0.5

-- The Fishing an item gives while worn, whether the character can wear it (no red line), and
-- the Fishing of a lure that is on it (the pole's own line for it, "Fishing Lure (+75 Fishing
-- Skill)"), which is not the item's
local function ReadLines(lines)
    local bonus, usable, lureItem, lure = 0, true, false, 0
    for _, line in ipairs(lines or {}) do
        local text = line.leftText
        if type(text) == "string" and not Util.Hidden(text) then
            if IsRed(line.leftColor) then usable = false end
            local lower = text:lower()
            if lower:match("^use:") and lower:find("fishing pole", 1, true) then lureItem = true end
            -- Not "Use:" effects (those are lures and buffs) and not "Requires Fishing (100)"
            if lower:find("fishing", 1, true) and not lower:match("^use:") and not lower:find("requires", 1, true) then
                local n = lower:match("fishing %+(%d+)") or lower:match("%+(%d+) fishing")
                    or lower:match("fishing skill by (%d+)") or lower:match("fishing by (%d+)")
                if lower:find("lure", 1, true) then
                    lure = lure + (tonumber(n or lower:match("%+(%d+)")) or 0)
                else
                    bonus = bonus + (tonumber(n) or 0)
                end
            end
        end
    end
    if bonus == 0 and lureItem then bonus = LURE_ITEM_SCORE end
    return bonus, usable, lure
end

-- "+5", or "lure" for an item worn for the lure it can put on the pole
function Gear.BonusText(bonus)
    if bonus == LURE_ITEM_SCORE then return "lure" end
    return ("+%d"):format(bonus)
end

local function Tooltip(getter, ...)
    return Util.TooltipLines(getter, ...)
end

local function ItemID(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- The exact item (with its enchant), in the form the game's equip call takes
local function ItemString(link)
    return type(link) == "string" and (link:match("|H(item:[^|]+)|h") or link) or link
end

local function LinkName(link)
    return Util.LinkName(link) or "item"
end

local function Worn(slot)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if not link or Util.Hidden(link) then return nil, 0 end
    local bonus = ReadLines(Tooltip("GetInventoryItem", "player", slot))
    return link, bonus
end

local plan -- cached until the bags or the equipment change

-- Everything worn, the pole included, for the skill bar (Skill.lua): the Fishing the worn
-- items give together, and the Fishing of the lure on the pole (0 when its line can't be
-- read). Read again after a second, and at once when the equipment changes: a lure's line
-- comes and goes with no event of its own.
local WORN_SLOTS = 19
local WORN_SECONDS = 1
local worn = { at = -WORN_SECONDS, gear = 0, lure = 0 }

function Gear.WornBonus()
    local now = GetTime()
    if now - worn.at >= WORN_SECONDS then
        local gear, lure = 0, 0
        for slot = 1, WORN_SLOTS do
            local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
            if link and not Util.Hidden(link) then
                local bonus, _, onIt = ReadLines(Tooltip("GetInventoryItem", "player", slot))
                -- (an item worn only for the lure it can put on gives no Fishing itself)
                if bonus ~= LURE_ITEM_SCORE then gear = gear + bonus end
                lure = lure + onIt
            end
        end
        worn.at, worn.gear, worn.lure = now, gear, lure
    end
    return worn.gear, worn.lure
end

-- The fishing clothing in the bags that the character can wear:
-- { { id, link, bonus, slots (where it can go) } }
local function Candidates()
    local list = {}
    Util.EachBagSlot(function(bag, slot, itemID)
        local _, _, _, equipLoc = Util.ItemInfoInstant(itemID)
        local slots = equipLoc and SLOTS_FOR[equipLoc]
        if not slots then return end
        local link = C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bag, slot)
        if not link or Util.Hidden(link) then return end
        local bonus, usable = ReadLines(Tooltip("GetBagItem", bag, slot))
        if bonus <= 0 or not usable then return end
        list[#list + 1] = { id = itemID, link = link, bonus = bonus, slots = slots }
    end)
    return list
end

local function Fits(item, invSlot)
    for _, slot in ipairs(item.slots) do
        if slot == invSlot then return true end
    end
    return false
end

-- What would be put on now: { { slot, link, bonus, worn (link or nil), wornBonus } }
--
-- A slot normally gets the item in the bags that raises Fishing most, when that beats what is
-- worn. The player can choose otherwise for a slot (Gear.Choose): a named item goes on
-- whatever its bonus, and a slot to be left alone gets nothing. A named item that is neither
-- worn nor in the bags any more is ignored, and the slot gets the best again.
function Gear.Plan()
    if plan then return plan end
    local choice = (ns.char and ns.char.gearChoice) or {}
    local best, wornCache = {}, {}
    local function WornBonus(slot)
        if not wornCache[slot] then
            local link, bonus = Worn(slot)
            wornCache[slot] = { link = link, bonus = bonus }
        end
        return wornCache[slot]
    end
    local candidates = Candidates()
    -- The player's own choices first. "held" slots are closed to the automatic pass below.
    local held, used = {}, {}
    for slot, wanted in pairs(choice) do
        if wanted == false then
            held[slot] = true
        elseif ItemID(WornBonus(slot).link) == wanted then
            held[slot] = true
        else
            local pick
            for index, item in ipairs(candidates) do
                if item.id == wanted and not used[index] and Fits(item, slot)
                    and (not pick or item.bonus > candidates[pick].bonus) then
                    pick = index
                end
            end
            if pick then
                used[pick], held[slot] = true, true
                best[slot] = { slot = slot, link = candidates[pick].link, bonus = candidates[pick].bonus }
            end
        end
    end
    for index, item in ipairs(candidates) do
        if not used[index] then
            -- For rings and trinkets: the slot that gains the most
            local target, toBeat
            for _, invSlot in ipairs(item.slots) do
                if not held[invSlot] then
                    local standing = best[invSlot] and best[invSlot].bonus or WornBonus(invSlot).bonus
                    if not toBeat or standing < toBeat then
                        target, toBeat = invSlot, standing
                    end
                end
            end
            if target and item.bonus > toBeat then
                best[target] = { slot = target, link = item.link, bonus = item.bonus }
            end
        end
    end
    plan = {}
    for slot, candidate in pairs(best) do
        candidate.worn = WornBonus(slot).link
        candidate.wornBonus = WornBonus(slot).bonus
        plan[#plan + 1] = candidate
    end
    table.sort(plan, function(a, b) return a.slot < b.slot end)
    return plan
end

-- The fishing gear Keepnet has put on: { { slot, link, bonus, was (link or false) } }
function Gear.Wearing()
    local list = {}
    for slot, swap in pairs(ns.char.gearSwap or {}) do
        local link, bonus = Worn(slot)
        if link and ItemID(link) == ItemID(swap.put) then
            list[#list + 1] = { slot = slot, link = link, bonus = bonus, was = swap.was }
        end
    end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

local function EquipCall(link, slot)
    local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
    if not equip then return false end
    return (pcall(equip, ItemString(link), slot))
end

-- For the live panel's list: each slot there is fishing gear for, and what could go in it.
-- { { slot, choice (nil: the best, false: left alone, or the item ID chosen),
--     items = { { id, link, bonus, worn (true when it is on now) } } } }
-- Only slots where there is something to decide: fishing gear in the bags, a piece that
-- Keepnet has put on, or a choice made earlier that can be taken back.
function Gear.Options()
    local choice = (ns.char and ns.char.gearChoice) or {}
    local swaps = (ns.char and ns.char.gearSwap) or {}
    local bySlot = {}
    local function Add(slot, item, decides)
        local group = bySlot[slot]
        if not group then
            group = { slot = slot, choice = choice[slot], items = {} }
            bySlot[slot] = group
        end
        group.decides = group.decides or decides
        for _, have in ipairs(group.items) do
            if have.id == item.id then
                have.worn = have.worn or item.worn
                if item.bonus > have.bonus then have.bonus, have.link = item.bonus, item.link end
                return
            end
        end
        group.items[#group.items + 1] = item
    end
    for slot in pairs(Gear.SLOT_NAMES) do
        local link, bonus = Worn(slot)
        if link and bonus > 0 then
            Add(slot, { id = ItemID(link), link = link, bonus = bonus, worn = true },
                swaps[slot] ~= nil or choice[slot] ~= nil)
        end
    end
    for _, item in ipairs(Candidates()) do
        for _, slot in ipairs(item.slots) do
            Add(slot, { id = item.id, link = item.link, bonus = item.bonus }, true)
        end
    end
    local list = {}
    for _, group in pairs(bySlot) do
        if group.decides then
            table.sort(group.items, function(a, b)
                if a.bonus ~= b.bonus then return a.bonus > b.bonus end
                return a.id < b.id
            end)
            list[#list + 1] = group
        end
    end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

local passes = 0
local restoring = false -- the player's own gear is on its way back on (Restore), not seen on yet
local askedAt = -100 -- when fishing gear was last asked for: the server takes a moment to put it on
local LANDING_SECONDS = 1.5

-- Clothing can't be changed in combat, nor while dead: the game refuses it. What wants to
-- change it is called again when either is over.
local function MustWait()
    return InCombatLockdown() or ns.inCombat or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) or false
end

-- A slot the player wants left as it is: what Keepnet put there goes back to the bags.
-- Returns whether any slot was let go.
local function Release()
    local swaps = ns.char.gearSwap
    if not swaps then return false end
    local choice = ns.char.gearChoice or {}
    local names, released = {}, false
    for slot, swap in pairs(swaps) do
        if choice[slot] == false then
            if swap.was and GetInventoryItemID("player", slot) == ItemID(swap.put)
                and Util.ItemCount(ItemID(swap.was)) > 0 then
                EquipCall(swap.was, slot)
                names[#names + 1] = LinkName(swap.was)
            end
            -- (still on: the game is at it, or refused; the note stays, for the pole coming off)
            if not swap.was or GetInventoryItemID("player", slot) ~= ItemID(swap.put) or Util.ItemCount(ItemID(swap.was)) == 0 then
                swaps[slot] = nil
            end
            released = true
        end
    end
    if next(swaps) == nil then ns.char.gearSwap = nil end
    if #names > 0 then
        Util.Print("Your own gear is back on: " .. table.concat(names, ", "))
    end
    return released
end

-- What was swapped is kept per character (ns.char.gearSwap). Before 1.0.0 it was kept once
-- for the whole account: a note left over from then goes to the character that is wearing
-- what it says was put on, and waits for that character otherwise.
local function Inherit()
    local old = ns.db.gearSwap
    if not old or ns.char.gearSwap then return end
    for slot, swap in pairs(old) do
        if type(swap) == "table" and GetInventoryItemID("player", slot) == ItemID(swap.put) then
            ns.char.gearSwap = old
            ns.db.gearSwap = nil
            return
        end
    end
end

-- Puts on what the plan says. Safe to call again: it only acts where the bags hold something
-- better than what is worn, or something the player chose.
function Gear.Equip()
    if not ns.db or not ns.settings.gear or not ns.fishing then return end
    if MustWait() then return end -- the end of combat, or coming back to life, calls this again
    restoring = false
    Inherit()
    plan = nil
    local released = Release()
    local todo = Gear.Plan()
    if #todo == 0 then
        if released then
            plan = nil
            ns.Fire("GEAR")
        end
        return
    end
    local swaps = ns.char.gearSwap or {}
    local names = {}
    for _, item in ipairs(todo) do
        local swap = swaps[item.slot]
        if swap and (not item.worn or ItemID(item.worn) == ItemID(swap.put) or ItemID(item.worn) == ItemID(swap.was)) then
            -- Already swapped once (a better item turned up): keep the original to put back
            swap.put = item.link
        else
            -- (also when the player put something else on there since: that is theirs now)
            swaps[item.slot] = { was = item.worn or false, put = item.link }
        end
        -- Saved before the swap, so it can be undone whatever happens next
        ns.char.gearSwap = swaps
        EquipCall(item.link, item.slot)
        askedAt = GetTime()
        names[#names + 1] = ("%s (%s)"):format(LinkName(item.link), Gear.BonusText(item.bonus))
    end
    plan = nil
    Util.Print("Fishing gear on: " .. table.concat(names, ", "))
    ns.Fire("GEAR")
    -- The game can refuse a swap while another is in flight; look once more
    passes = passes + 1
    if passes < 2 then
        C_Timer.After(1, Gear.Equip)
    end
end

-- The player's own choice for a slot, made on the live panel: nil for the best there is, an
-- item ID to wear that item whatever its bonus, false to leave the slot as it is. It is
-- saved, and acted on at once; in combat it waits for combat to end, like every change of
-- clothing.
function Gear.Choose(slot, choice)
    -- Kept per character: the choice names an item of this character's
    ns.char.gearChoice = ns.char.gearChoice or {}
    ns.char.gearChoice[slot] = choice
    plan = nil
    passes = 0
    Gear.Equip()
    ns.Fire("GEAR")
end

local RESTORE_TRIES = 5 -- a second apart; after that the next occasion tries again (see below)

-- Puts back what was replaced. A slot the player has since changed by hand is left alone.
-- What was swapped is only forgotten once the player's own piece is seen to be on again: the
-- game can refuse a change of clothing (the character died in the fight that ended the
-- fishing), and then the note is all there is to put it back by.
function Gear.Restore(try)
    if not ns.db then return end
    if MustWait() then return end -- the end of combat, or coming back to life, calls this again
    Inherit()
    local swaps = ns.char.gearSwap
    if not swaps then return end
    restoring = true
    local names = {}
    local function Forget(slot, swap)
        if swap.was and GetInventoryItemID("player", slot) == ItemID(swap.was) then
            names[#names + 1] = LinkName(swap.was)
        end
        swaps[slot] = nil
    end
    for slot, swap in pairs(swaps) do
        -- (asked for a moment ago and not on yet: it may still come, so it is looked at again)
        local landing = swap.was and GetTime() - askedAt < LANDING_SECONDS
            and GetInventoryItemID("player", slot) == ItemID(swap.was)
        if swap.was and GetInventoryItemID("player", slot) == ItemID(swap.put) and Util.ItemCount(ItemID(swap.was)) > 0 then
            EquipCall(swap.was, slot)
        end
        -- (two of the same item, one with a fishing enchant, can't be told apart here: asked for once)
        if not landing and (not swap.was or GetInventoryItemID("player", slot) ~= ItemID(swap.put)
            or ItemID(swap.was) == ItemID(swap.put) or Util.ItemCount(ItemID(swap.was)) == 0) then
            Forget(slot, swap)
        end
    end
    plan = nil
    if next(swaps) == nil then
        ns.char.gearSwap = nil
        restoring = false
    elseif (try or 1) < RESTORE_TRIES then
        C_Timer.After(1, function()
            if restoring then Gear.Restore((try or 1) + 1) end
        end)
    end
    if #names > 0 then
        Util.Print("Your own gear is back on: " .. table.concat(names, ", "))
    end
    ns.Fire("GEAR")
end

ns.On("MODE", function(on)
    passes = 0
    if on then
        -- The pole fished with last is the one the gear key reaches for
        local pole = GetInventoryItemID and GetInventoryItemID("player", 16)
        if pole and not Util.Hidden(pole) and ns.char then ns.char.pole = pole end
        Gear.Equip()
        -- Right after login the game may not know the bag items yet; look again shortly.
        -- Equip only ever acts where the bags hold something better, so this is harmless.
        C_Timer.After(3, Gear.Equip)
    else
        Gear.Restore()
    end
end)

-- What had to wait can be done now
local function CatchUp()
    -- (fishing gear turned off during the fight goes back with the pole still on)
    if ns.fishing and ns.settings.gear then
        Gear.Equip()
    else
        Gear.Restore()
    end
end

ns.On("COMBAT", function(inCombat)
    if not inCombat then CatchUp() end
end)

ns.On("SETTINGS", function()
    if ns.settings.gear then
        if ns.fishing and (restoring or not ns.char.gearSwap) then
            passes = 0
            Gear.Equip()
        end
    else
        Gear.Restore()
    end
end)

-- The choices and the swaps are this character's: look again once it is known who that is
ns.On("CHARACTER", function() plan = nil end)

-- ---------------------------------------------------------------------------------------------
-- The gear key: a key of the player's choosing (ns.settings.gearKey), apart from the fishing
-- key, that changes into fishing gear and back.
--   No pole on:  the fishing pole in the bags goes into the main hand (the one last fished
--                with, or else the one that raises Fishing most). What was in the two hands
--                is written down first (ns.char.hands), like the clothing, so it can be put
--                back after a /reload, a logout or a crash. The pole going on is what turns
--                fishing mode on, and that puts the fishing clothing on (above).
--   Pole on:     what was in the main hand goes back, then what was in the off hand. The
--                pole coming off turns fishing mode off, which puts the clothing back.
-- The key is bound for as long as it is set, pole or no pole; while it is, the game's own
-- use of that key is out of reach. It works in combat too, for the hands: the game lets a
-- weapon be changed there, by a protected button's macro. The clothing waits for combat to
-- end.
--
-- A pole the player put on by hand has nothing written down to go back to. Keepnet says so
-- instead of guessing.
-- ---------------------------------------------------------------------------------------------
local MAIN_HAND, OFF_HAND = 16, 17
local WEAPON_CLASS, POLE_SUBCLASS = 2, 20
local KEY_BUTTON = "KeepnetGearButton"
-- A press arrives as key down and as key up: the second of the two is not a second press
local PRESS_GAP = 0.5

local function IsPole(itemID)
    local _, _, _, _, _, classID, subclassID = Util.ItemInfoInstant(itemID)
    return classID == WEAPON_CLASS and subclassID == POLE_SUBCLASS
end

-- The pole in the bags to put on: { id, link, bonus }, or nil
local function PoleInBags()
    local best
    local last = ns.char and ns.char.pole
    Util.EachBagSlot(function(bag, slot, itemID)
        if not IsPole(itemID) then return end
        local link = C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bag, slot)
        if not link or Util.Hidden(link) then return end
        local bonus, usable = ReadLines(Tooltip("GetBagItem", bag, slot))
        if not usable then return end
        local isLast = itemID == last
        if not best or (isLast and not best.last) or (isLast == best.last and bonus > best.bonus) then
            best = { id = itemID, link = link, bonus = bonus, last = isLast }
        end
    end)
    return best
end

local function HeldIn(slot)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if not link or Util.Hidden(link) then return false end
    return link
end

-- The key clicks a button of the game's protected kind, which changes what is held by a
-- macro ("/equipslot 16 item:..."). That is the only way the game lets a weapon be changed
-- in combat: an addon's own equip call is refused there (it was tried, in 1.1.3). The macro
-- can only be written out of combat, so it is written ahead, every time what it should do
-- changes (Prepare): the pole to put on while no pole is on, the weapons to put back while
-- one is. The press itself (PreClick) only writes down what the hands hold and talks to the
-- player; what happened is seen afterwards, when the pole has gone on or come off.
--
-- No parent: the key must keep working while the game's interface is hidden (HideUI.lua)
local keyButton = CreateFrame("Button", KEY_BUTTON, nil, "SecureActionButtonTemplate")
-- The game acts on key down or key up depending on a player setting; take both
keyButton:RegisterForClicks("AnyUp", "AnyDown")
keyButton:SetAttribute("type", "macro")

local planned -- what the macro will do: "on" (a pole), "off" (the weapons back) or nil (nothing)

local function InBags(link)
    local id = ItemID(link)
    return id ~= nil and Util.ItemCount(id) > 0
end

-- Writes the macro for the next press. In combat it stays as it was written before.
local function Prepare()
    if not ns.db or not ns.char or InCombatLockdown() then return end
    local text, plan = "", nil
    if ns.fishing then
        local hands = ns.char.hands
        if hands and hands.main and InBags(hands.main) then
            text, plan = "/equipslot " .. MAIN_HAND .. " item:" .. ItemID(hands.main), "off"
            -- A pole takes both hands: what the other hand held goes back after the main hand
            if hands.off and InBags(hands.off) then
                text = text .. "\n/equipslot " .. OFF_HAND .. " item:" .. ItemID(hands.off)
            end
        end
    else
        local pole = PoleInBags()
        if pole then
            text, plan = "/equipslot " .. MAIN_HAND .. " item:" .. pole.id, "on"
        end
    end
    keyButton:SetAttribute("macrotext", text)
    planned = plan
end
Gear.PrepareKey = Prepare

local lastPress = -PRESS_GAP
local pressedAt -- when the key last asked for a change, to tell its doing from the player's own

-- The press: nothing here changes what is held (the macro does), so it is safe in combat
keyButton:SetScript("PreClick", function()
    if not ns.db or not ns.char then return end
    local now = GetTime()
    if now - lastPress < PRESS_GAP then return end -- the same press, let go
    lastPress = now
    if ns.fishing then
        local hands = ns.char.hands
        if not hands then
            Util.Print("Keepnet didn't put this pole on, so it doesn't know what you held before it: "
                .. "equip your own weapon to stop fishing.")
        elseif not hands.main then
            Util.Print("You held nothing before the pole: take it off yourself to stop fishing.")
        elseif planned ~= "off" then
            Util.Print(LinkName(hands.main) .. " isn't in your bags any more: equip a weapon yourself to stop fishing.")
        else
            pressedAt = now
        end
        return
    end
    if planned ~= "on" then
        Util.Print("There is no fishing pole in your bags to put on.")
        return
    end
    -- Written down before the swap, so it can be undone whatever happens next
    ns.char.hands = { main = HeldIn(MAIN_HAND), off = HeldIn(OFF_HAND) }
    pressedAt = now
    -- A press the game didn't act on (the pole is gone, the bags are locked) leaves a note
    -- that isn't true: it is dropped unless the pole is on a moment later
    C_Timer.After(3, function()
        if not ns.fishing and ns.char and pressedAt == now then
            ns.char.hands = nil
            Prepare()
        end
    end)
end)

-- Kept for the tests and for anything else that wants to press the key: what a press does
function Gear.Toggle()
    keyButton:GetScript("PreClick")(keyButton, "LeftButton", true)
end

local keyOwner = CreateFrame("Frame") -- owns the override binding
local keyBound

-- Binds the key that is set, or lets the last one go. Bindings are protected: in combat this
-- waits for combat to end.
function Gear.UpdateKey()
    if not ns.db or InCombatLockdown() then return end
    local key = ns.settings.gearKey
    -- (the fishing key is the fishing key: the two can't be one)
    if key == "" or key == ns.settings.key then key = nil end
    if key == keyBound then return end
    ClearOverrideBindings(keyOwner)
    -- (with the same standing as the fishing key's binding, so that "CTRL-F" is this key
    -- and not the fishing key "F" with Ctrl held)
    if key then SetOverrideBindingClick(keyOwner, true, key, KEY_BUTTON) end
    keyBound = key
end

-- The key the gear key is bound to now, or nil
function Gear.Key()
    return keyBound
end

local function Refresh()
    Gear.UpdateKey()
    Prepare()
end

ns.On("WORLD", Refresh)
ns.On("SETTINGS", Refresh)
ns.On("CHARACTER", Refresh)
ns.On("GEAR", Prepare) -- the bags or what is worn changed
ns.On("COMBAT", function(inCombat)
    if not inCombat then Refresh() end
end)
ns.On("MODE", function(on)
    local hands = ns.char and ns.char.hands
    local byKey = pressedAt and GetTime() - pressedAt < 5
    pressedAt = nil
    if on then
        if hands and byKey then
            Util.Print("Fishing pole on: " .. LinkName(HeldIn(MAIN_HAND) or "your pole"))
            -- (the interface hides on this when it hides by itself: HideUI.lua)
            ns.Fire("POLE_KEY")
        end
    elseif hands then
        -- The pole is off: what was written down for the hands has been used, or the player
        -- changed weapons by hand and it no longer holds
        if byKey and hands.main then
            local names = { LinkName(hands.main) }
            if hands.off then names[#names + 1] = LinkName(hands.off) end
            Util.Print("Back in your hands: " .. table.concat(names, ", "))
        end
        ns.char.hands = nil
    end
    if byKey and (InCombatLockdown() or ns.inCombat) then
        Util.Print("Your clothing changes when combat ends.")
    end
    Refresh()
end)
ns.On("LOGOUT", function()
    if InCombatLockdown() then return end
    ClearOverrideBindings(keyOwner)
    keyBound = nil
end)

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("PLAYER_ALIVE")
events:RegisterEvent("PLAYER_UNGHOST")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        if ns.db then CatchUp() end
        return
    end
    plan = nil
    worn.at = -WORN_SECONDS
    if ns.db then ns.Fire("GEAR") end
end)
