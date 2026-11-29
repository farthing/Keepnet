-- A chosen lure the character hasn't the fishing skill for: the key leaves it be and says so
-- once in chat, puts the best usable lure on instead when the player asked for that, and the
-- live panel says why. (Auto already skips such a lure: test_session.lua.)
local T = {}

local KEY = "F"
local BAUBLE, CRAWLERS, BRIGHT = 6529, 6530, 6532

local function Count(text)
    local n = 0
    for _, line in ipairs(Stub.chat) do
        if tostring(line):find(text, 1, true) then n = n + 1 end
    end
    return n
end

function T.run(ns)
    local Lures = ns.Lures
    local settings = ns.settings

    -- Fishing 10. Bright Baubles' tooltip says in red that it needs 100.
    Stub.skill = { 10, 75, 0 }
    Stub.bags = { [BAUBLE] = 3, [CRAWLERS] = 2, [BRIGHT] = 5 }
    Stub.login()
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    settings = ns.settings
    settings.gear, settings.foodMode = false, "off"

    eq(Lures.Needs(BRIGHT), 100, "the skill a lure needs, from its red tooltip line")
    eq(Lures.Needs(CRAWLERS), 50, "or, with no red line, from the numbers of the lures to buy")
    eq(Lures.Needs(12345), nil, "and for an item Keepnet knows nothing of, nothing")

    -- ------------------------------------------------------------- chosen, no fallback
    settings.lureMode = "specific"
    settings.lureFallback = false
    Lures.SetSpecific(BRIGHT)
    eq(Lures.ToApply(), nil, "the chosen lure needs more skill: nothing to put on")
    eq(Count("Bright Baubles needs Fishing 100 (you have 10). Casting without a lure."), 1,
        "chat says why, with both numbers")
    local used = #Stub.used
    eq(Stub.press(KEY), "cast", "the key casts without a lure")
    eq(#Stub.used, used, "and used nothing")
    Stub.reel(nil)
    Stub.advance(2)
    eq(Stub.press(KEY), "cast", "the next press casts too")
    Stub.reel(nil)
    Stub.advance(2)
    eq(Count("Bright Baubles needs Fishing 100"), 1, "said once, not at every press")

    ns.Fire("LURES")
    local text = KeepnetPanel.kit.lureText:GetText()
    check(text:find("Bright Baubles x5", 1, true), "the live panel shows the chosen lure")
    check(text:find("needs 100", 1, true), "and the skill it needs")
    check(not text:find("next press", 1, true), "and doesn't claim the next press puts it on")

    -- --------------------------------------------------------------- chosen, fallback on
    settings.lureFallback = true
    Lures.SetSpecific(BRIGHT) -- (choosing again says it again)
    eq(Stub.press(KEY), "lure", "with the fallback on, the key puts a lure on")
    eq(Stub.used[#Stub.used], CRAWLERS, "the best one the character can use")
    eq(Count("Bright Baubles needs Fishing 100 (you have 10). Using the best lure you can use instead."), 1,
        "and chat says so")
    eq(Stub.press(KEY), "cast", "then casts")
    Stub.reel(nil)
    Stub.enchantUntil = nil
    Stub.advance(2)

    -- ------------------------------------------------- a chosen lure that can be used
    Lures.SetSpecific(CRAWLERS)
    eq(Stub.press(KEY), "lure", "a lure the character can use goes on as before")
    eq(Stub.used[#Stub.used], CRAWLERS, "the chosen one")
    eq(Count("Nightcrawlers needs"), 0, "with nothing said")
    eq(Stub.press(KEY), "cast", "then casts")
    Stub.reel(nil)
    Stub.enchantUntil = nil
    Stub.advance(2)
    settings.lureMode = "off"
end

return T
