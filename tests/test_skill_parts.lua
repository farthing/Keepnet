-- The skill bar's bonus: every worn item's Fishing (the pole's too) + food + lure, counted by
-- Keepnet, with the game's own number only as the floor.
local T = {}

local STRONG_POLE = 6365 -- "Equip: Increased Fishing +5."
local BIG_POLE, LURED_POLE, HAT, LURE_HAT = 990001, 990002, 990003, 990004

function T.run(ns)
    local Skill = ns.Skill
    Stub.items[BIG_POLE] = { "Big Iron Fishing Pole", 2, 100, 2, 20, 0, {
        { leftText = "Big Iron Fishing Pole" }, { leftText = "Equip: Increased Fishing +20." } } }
    Stub.items[LURED_POLE] = { "Big Iron Fishing Pole", 2, 100, 2, 20, 0, {
        { leftText = "Big Iron Fishing Pole" }, { leftText = "Fishing Lure (+75 Fishing Skill) (10 min)" },
        { leftText = "Equip: Increased Fishing +20." } } }
    Stub.items[HAT] = { "Lucky Fishing Hat", 2, 100, 4, 1, 0, {
        { leftText = "Lucky Fishing Hat" }, { leftText = "Equip: Increased Fishing +5." } } }
    Stub.items[LURE_HAT] = { "Lure Hat", 2, 100, 4, 1, 0, {
        { leftText = "Lure Hat" },
        { leftText = "Use: Attaches a lure to your equipped fishing pole, increasing Fishing by 75 for 10 min." } } }

    Stub.skill = { 187, 225, 0 }
    Stub.bags = {}
    Stub.login()
    local function Bar()
        KeepnetPanel:GetScript("OnUpdate")(KeepnetPanel, 1.5)
        return KeepnetPanel.skillText:GetText()
    end
    local function Parts()
        Stub.advance(1.1)
        local _, _, bonus, parts = Skill.Get()
        return bonus, parts
    end

    -- A plain pole and a game that reports nothing: no bonus
    Stub.equip(Stub.POLE)
    eq(Bar(), "Fishing 187 / 225", "a pole with no Fishing of its own: the skill alone")

    -- The owner's case: the game's number leaves the pole out
    Stub.equip(BIG_POLE)
    local bonus, parts = Parts()
    eq(bonus, 20, "the pole's Fishing is counted though the game reports none")
    eq(parts.gear, 20, "as gear")
    eq(Bar(), "Fishing 187 / 225  |cff40ff40+20 (207)|r", "and shows on the bar")

    -- Clothing adds to it
    Stub.equipped[1] = HAT
    Stub.fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
    bonus, parts = Parts()
    eq(parts.gear, 25, "pole and hat together")
    eq(bonus, 25, "is the bonus")

    -- An item worn for the lure it can put on gives no Fishing itself
    Stub.equipped[1] = LURE_HAT
    Stub.fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
    bonus, parts = Parts()
    eq(parts.gear, 20, "a lure hat counts for nothing while only worn")
    Stub.equipped[1] = HAT
    Stub.fire("PLAYER_EQUIPMENT_CHANGED", 1, true)

    -- Food
    Stub.addAura(900001, "Well Fed", 600, "Fishing skill increased by 10.")
    bonus, parts = Parts()
    eq(parts.food, 10, "the food's Fishing")
    eq(bonus, 35, "gear + food")

    -- A lure whose line on the pole can be read; the game reports the lure alone
    Stub.mainHand = LURED_POLE
    Stub.enchantUntil = Stub.now + 600
    Stub.skill[3] = 75
    Stub.fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    bonus, parts = Parts()
    eq(parts.lure, 75, "the lure, from its line on the pole")
    eq(parts.gear, 25, "which is not counted as the pole's own")
    eq(bonus, 110, "gear + food + lure, the lure counted once")
    eq(Bar(), "Fishing 187 / 225  |cff40ff40+110 (297)|r", "on the bar")

    -- A lure whose line can't be read: the game's number stands in for it
    Stub.mainHand = BIG_POLE
    Stub.fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    bonus, parts = Parts()
    eq(parts.lure, 75, "an unread lure takes the game's number")
    eq(bonus, 110, "and the sum is the same")

    -- No lure on: the game's number is not a lure
    Stub.enchantUntil = nil
    Stub.skill[3] = 0
    bonus, parts = Parts()
    eq(parts.lure, 0, "no lure on the pole: none counted")
    eq(bonus, 35, "gear + food again")

    -- A game that counts everything itself: never less than its number, never both
    Stub.skill[3] = 35
    bonus = Parts()
    eq(bonus, 35, "the game's number equal to the sum is not added to it")
    Stub.skill[3] = 60
    bonus = Parts()
    eq(bonus, 60, "the game's number is the floor when it is the larger")

    -- The pole comes off: the pole's Fishing goes with it
    Stub.skill[3] = 0
    Stub.removeAura(900001)
    Stub.equipped[1] = nil
    Stub.equip(STRONG_POLE)
    bonus, parts = Parts()
    eq(parts.gear, 5, "another pole: its own Fishing")
    eq(parts.food, 0, "the food has gone")
    eq(bonus, 5, "is all there is")
end

return T
