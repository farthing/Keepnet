-- The skill ledger (1.2.31): how many catches each point of Fishing took, per character, the
-- ground the "catches to the next point" guess stands on.
local T = {}

local KEY = "F"
local EEL = 13422

function T.run(ns)
    local Skill = ns.Skill
    Stub.skill = { 140, 225, 0 }
    Stub.bags = {}
    Stub.login()
    Stub.equip(Stub.POLE)
    local character = ns.Core.Character()

    local function Catch(pointBefore, pointAfter)
        eq(Stub.press(KEY), "cast", "a cast")
        Stub.advance(12)
        if pointBefore then
            Stub.skill[1] = Stub.skill[1] + 1
            Stub.fire("CHAT_MSG_SKILL", "Your skill in Fishing has increased.")
        end
        Stub.reel({ { id = EEL, count = 1 } })
        if pointAfter then
            Stub.skill[1] = Stub.skill[1] + 1
            Stub.fire("SKILL_LINES_CHANGED")
        end
        Stub.advance(3)
    end

    -- Counting starts partway into 140: not a whole count, so 140 isn't kept
    Catch()
    Catch()
    local ledger = ns.db.skillLedger[character]
    eq(ledger.rank, 140, "the ledger is at the skill read")
    eq(ledger.catches, 2, "two catches counted")
    eq(ledger.whole, false, "begun partway")
    Catch(true) -- 141, the game telling before the loot shows
    eq(ledger.points[140], nil, "a point counted from partway isn't kept")
    eq(ledger.rank, 141, "now at 141")
    eq(ledger.catches, 0, "the catch that brought the point isn't counted for the next one")
    eq(ledger.whole, true, "141 is counted from its start")

    -- 141 takes three catches; the point is told before the loot of the third
    Catch()
    Catch()
    Catch(true)
    eq(ledger.points[141], 3, "141 took three catches, the one that brought it included")
    eq(ledger.catches, 0, "142 starts at 0")

    -- 142 takes two; this time the game tells after the loot
    Catch()
    Catch(false, true)
    eq(ledger.points[142], 2, "told after the loot: still two")
    eq(ledger.rank, 143, "now at 143")
    eq(ledger.catches, 0, "and 143 starts at 0")

    -- A rise found late, at a cast, two points at once: neither is kept as whole
    Catch()
    Stub.skill[1] = Stub.skill[1] + 2
    Catch()
    eq(ledger.points[143], nil, "two points at once: no count kept")
    eq(ledger.rank, 145, "at 145")
    eq(ledger.whole, false, "and not counted from its start")

    -- At the cap, catches count for nothing; the next skill starts whole when the cap rises
    Stub.skill = { 225, 225, 0 }
    Stub.fire("SKILL_LINES_CHANGED")
    Catch()
    Catch()
    eq(ledger.rank, 225, "at the cap")
    eq(ledger.catches, 0, "catches at the cap count for nothing")
    Stub.skill[2] = 300
    Stub.fire("SKILL_LINES_CHANGED")
    Catch()
    Catch(true)
    eq(ledger.points[225], 2, "after training, 225 is counted whole")

    -- The ledger lives in the saved data: a reload carries on
    ns = Stub.reload()
    Stub.equip(Stub.POLE)
    local after = ns.db.skillLedger[character]
    eq(after.points[141], 3, "kept over a reload")
    eq(after.rank, 226, "and still at 226")
    Catch()
    eq(after.catches, 1, "counting goes on")
    eq(after.whole, true, "still whole")

    -- ------------------------------------------------------------ the guess
    local Steep, Gentle = Skill.Steep, Skill.Gentle
    eq(Steep(50), 1, "steep: 1 under 75")
    eq(Steep(150), 4, "steep: 4 at 150")
    eq(Steep(300), 10, "steep: 10 at 300")
    eq(Gentle(150), 3, "gentle: 3 at 150")
    eq(Gentle(299), 6, "gentle: 6 at 299")
    -- At 226 with one catch so far: the tables say 5 (gentle) to about 7 (steep) a point
    local guess = Skill.NextPoint()
    eq(guess.how, "tables", "no points of yours near 226: the tables")
    eq(guess.sofar, 1, "one catch at this skill")
    eq(guess.low, 4, "low end: the gentler table's 5, less the one caught")
    eq(guess.high, 6, "high end: the steeper table's 7.04, less the one caught")
    check(guess.low <= guess.high, "low to high")
    -- Five whole points of the character's own near 226, of 3 catches each: the own count wins
    for at = 220, 224 do after.points[at] = 3 end
    guess = Skill.NextPoint()
    eq(guess.how, "own", "five points of yours near this skill: your own count")
    eq(guess.measured, 6, "the five, and 225 measured earlier")
    eq(guess.low, guess.high, "one number")
    -- The live panel shows it on the gains line
    local panel = KeepnetPanel
    panel:GetScript("OnUpdate")(panel, 1.5)
    check(panel.nextPoint.text:GetText():find("Next: ~", 1, true) ~= nil, "the panel says how many to the next point")
    check(panel.nextPoint.tooltip:find("points measured", 1, true) ~= nil, "and the tooltip says it is your own count")
    -- At the cap there is no next point
    Stub.skill[2] = 226
    Stub.fire("SKILL_LINES_CHANGED")
    eq(Skill.NextPoint(), nil, "at the cap: no guess")
    panel:GetScript("OnUpdate")(panel, 1.5)
    eq(panel.nextPoint.text:GetText(), "", "and nothing on the panel")
    Stub.skill[2] = 300
    Stub.fire("SKILL_LINES_CHANGED")

    -- Empty casts are counted with each whole point, to learn whether they count
    eq(Stub.press(KEY), "cast", "a cast that comes in empty")
    Stub.advance(25)
    Stub.reel(nil)
    Stub.advance(3)
    eq(after.misses, 1, "an empty cast counted")
    Catch(true)
    eq(after.pointMisses[226], 1, "kept with the point")

    -- Demo mode writes nothing
    if ns.Demo and ns.Demo.Toggle then
        ns.Demo.Toggle()
        Catch()
        eq(ns.db.skillLedger[ns.Demo.CHARACTER], nil, "no ledger for the sample character")
        ns.Demo.Toggle()
    end
end

return T
