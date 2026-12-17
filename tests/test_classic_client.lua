-- Keepnet on a Classic client (Classic Era here; The Burning Crusade and Wrath are the same in
-- what matters): no C_TooltipInfo, no GetProfessions, no C_MerchantFrame.GetItemInfo, no toys.
-- The gear, the lures, the food and the skill are read the old way: a scanning tooltip and the
-- skills list. The same facts test_gear_food.lua checks on Forever, through the other road.
local T = {}

local KEY = "F"
local HEAD, FEET, HANDS = 1, 8, 10
local BAUBLE, BRIGHT = 6529, 6532 -- Shiny Bauble (+25), Bright Baubles (+75, needs Fishing 100)
local COD = 4594                  -- Rockscale Cod: well fed, +12 Fishing

function T.before()
    Stub.classic("era")
end

function T.run(ns)
    local Util, Gear, Buffs, Lures, Skill = ns.Util, ns.Gear, ns.Buffs, ns.Lures, ns.Skill

    eq(C_TooltipInfo, nil, "the client has no C_TooltipInfo")
    eq(GetProfessions, nil, "and no GetProfessions")
    eq(Util.Client(), "era", "Keepnet knows it is on Classic Era")
    eq(Util.OldWorld(), true, "whose world is the old one")

    Stub.equipped = { [HEAD] = 10000, [HANDS] = 10001 }
    Stub.bags = { [19972] = 1, [19969] = 1, [15405] = 1, [99001] = 1 }
    Stub.login()
    ns.settings.lureMode = "off"

    -- ---------------------------------------------------------------------- the skill
    local rank, max, bonus = Skill.Get()
    eq(rank, 187, "the Fishing skill, from the skills list")
    eq(max, 225, "its cap")
    eq(bonus, 105, "and what the game adds to it")
    Stub.skillsFolded = true
    eq((Skill.Get()), nil, "its heading folded shut: the skill can't be read, and nothing breaks")
    Stub.skillsFolded = false
    eq((Skill.Get()), 187, "opened again: read again")

    -- ------------------------------------------------------------------------ the gear
    local scansBefore = Stub.scans
    eq(#Gear.Plan(), 3, "three items in the bags beat what is worn")
    check(Stub.scans > scansBefore, "read through the scanning tooltip")
    check(KeepnetScanTooltip ~= nil, "which is Keepnet's own")
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    eq(Stub.equipped[HEAD], 19972, "the fishing hat is on (not the one whose red line says it needs more skill)")
    eq(Stub.equipped[FEET], 19969, "the fishing boots are on")
    eq(Stub.equipped[HANDS], 15405, "the gloves with the fishing enchant are on")
    eq(#Gear.Wearing(), 3, "three pieces of fishing gear worn")
    local gearLine = KeepnetPanel.kit.gearText:GetText()
    check(gearLine:find("+12", 1, true), "the live panel shows their bonus together")

    -- ----------------------------------------------------------------------- the lures
    eq(Lures.Bonus(BAUBLE), 25, "a lure's Fishing, from its tooltip")
    eq(Lures.CanUse(BAUBLE), true, "which the character can use")
    eq(Lures.CanUse(BRIGHT), false, "a lure with a red line can't be used yet")
    eq(Lures.Needs(BRIGHT), 100, "and the red line says what it needs")
    eq(Lures.Bonus(13422), nil, "a fish is no lure")

    -- ------------------------------------------------------------------------ the food
    Stub.bags[COD] = 2
    Stub.fire("BAG_UPDATE_DELAYED")
    ns.settings.foodMode = "auto"
    eq(Buffs.BestFood(), COD, "the fishing food is found by its tooltip")
    eq(Stub.press(KEY), "use:" .. COD, "the key eats it")
    Stub.advance(5)
    Stub.advance(6.1) -- (the key waits 11 s from the start of the meal since 1.2.41)
    eq(Buffs.Waiting(), false, "fed")
    eq(#Buffs.Active(), 1, "one fishing buff showing, read from the buff's tooltip by its place")
    eq(Buffs.Active()[1].bonus, 12, "with its bonus")
    eq(Stub.press(KEY), "cast", "the next press casts")
    Stub.reel(nil)

    -- -------------------------------------------------------------- the old world's data
    eq((ns.Waters.Skill("Westfall")), 75, "the zone skill numbers are this world's")
    check(#ns.Anglers.List(nil, nil, true) > 0, "and so are the trainers and vendors")

    -- ----------------------------------------------------------------- a vendor's wares
    Stub.openMerchant({ { id = BAUBLE, price = 50, batch = 1 } })
    check(true, "a vendor's list is read through GetMerchantItemInfo without an error")

    -- ------------------------------------------------------------------- the windows
    ns.UI.Show("zones")
    ns.UI.Show("settings")
    check(KeepnetWindow ~= nil, "the window opens on its tabs")
end

return T
