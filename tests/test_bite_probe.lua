-- The bite probe (/kn bite, 1.2.32): records each cast while it is on, the last 15 kept.
local T = {}

local KEY = "F"
local EEL = 13422

function T.run(ns)
    Stub.login()
    Stub.equip(Stub.POLE)
    SlashCmdList.KEEPNET("bite")
    eq(ns.db.biteProbe.casts and #ns.db.biteProbe.casts, 0, "on, nothing recorded yet")

    for i = 1, 3 do
        eq(Stub.press(KEY), "cast", "a cast " .. i)
        Stub.advance(6)
        Stub.reel({ { id = EEL, count = 1 } })
        Stub.advance(2)
    end
    local casts = ns.db.biteProbe.casts
    eq(#casts, 3, "three casts recorded")
    check(casts[1].stopped and casts[1].stopped >= 5.9, "when the line came in, from the cast")
    eq(casts[1].result, "catch", "and what it brought")
    check(casts[1].frames ~= nil and casts[1].plate ~= nil and casts[1].events ~= nil, "with the plate and events lists")

    -- Off: casts aren't recorded any more
    SlashCmdList.KEEPNET("bite")
    eq(Stub.press(KEY), "cast", "a cast with the probe off")
    Stub.advance(6)
    Stub.reel({ { id = EEL, count = 1 } })
    Stub.advance(2)
    eq(#ns.db.biteProbe.casts, 3, "off: no more casts recorded")
end

return T
