-- Keepnet on Mists of Pandaria Classic: the tooltips are read the old way as on the other
-- Classic clients, the skill comes from GetProfessions, and the old world's data (zone skill
-- numbers, trainers and vendors) is NOT shown: the Cataclysm remade those zones and nothing in
-- Keepnet's tables was checked against that world.
local T = {}

function T.before()
    Stub.classic("mists")
end

function T.run(ns)
    local Util, Skill, Waters, Anglers = ns.Util, ns.Skill, ns.Waters, ns.Anglers

    eq(Util.Client(), "mists", "Keepnet knows it is on Mists of Pandaria Classic")
    eq(Util.OldWorld(), false, "whose world is not the old one")
    Stub.login()

    local rank, max = Skill.Get()
    eq(rank, 187, "the Fishing skill, from the professions")
    eq(max, 225, "its cap")

    eq((Waters.Skill("Westfall")), nil, "no zone skill number is given")
    eq(#Waters.List(), 0, "none is listed")
    eq(#Waters.Parts("Azshara"), 0, "nor a water inside a zone")
    eq(#Anglers.List(nil, nil, true), 0, "and no trainer or vendor is listed")

    eq(ns.Lures.Bonus(6529), 25, "a lure's Fishing is still read from its tooltip")

    -- The live panel and the Zones tab draw without a number
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    KeepnetPanel:GetScript("OnUpdate")(KeepnetPanel, 1.5)
    ns.UI.Show("zones")
    check(KeepnetWindow ~= nil, "the Zones tab opens with nothing to list")
end

return T
