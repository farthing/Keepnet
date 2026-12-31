-- The guess of catches to the next point from the character's own points (1.2.50): a point is no
-- roll of the dice, each catch fills part of a bar and what is left over goes to the next.
local T = {}

-- Catches each point took, skill 57 to 149, as counted in the game
local REAL = "111111112111111121112112121212121212212221222222232222232232232323232332333233333343333343343"
local FIRST = 57

function T.run(ns)
    local Skill = ns.Skill
    local points = {}
    for index = 1, #REAL do points[FIRST + index - 1] = tonumber(REAL:sub(index, index)) end
    local last = FIRST + #REAL - 1

    -- Each point guessed from the ones before it only
    local right, asked, furthest = 0, 0, 0
    for skill = 80, last do
        local before = {}
        for at = FIRST, skill - 1 do before[at] = points[at] end
        local takes = Skill.Curve(before, skill)
        asked = asked + 1
        if takes == points[skill] then right = right + 1 end
        furthest = math.max(furthest, math.abs(takes - points[skill]))
    end
    eq(asked, 70, "seventy points from 80 up")
    eq(right, 57, "fifty-seven of them right")
    eq(furthest, 1, "and never more than one catch off")

    -- It needs points in a row up to the skill now
    eq(Skill.Curve({}, 100), nil, "no points: no curve")
    local few = {}
    for at = 89, 99 do few[at] = 2 end
    eq(Skill.Curve(few, 100), nil, "eleven in a row: not yet")
    few[88] = 2
    eq(Skill.Curve(few, 100), 2, "twelve, all of two catches: two")
    eq(select(2, Skill.Curve(few, 100)), 12, "and how many it went by")
    eq(select(2, Skill.Curve(points, last + 1)), 30, "thirty at most")
    few[95] = nil
    eq(Skill.Curve(few, 100), nil, "a gap: what was left over is lost, no curve")

    -- On the panel, through the ledger
    Stub.skill = { 118, 150, 0 }
    Stub.bags = {}
    Stub.login()
    Stub.equip(Stub.POLE)
    local ledger = Skill.Ledger(ns.Core.Character())
    ledger.rank, ledger.catches, ledger.whole = 118, 0, true
    for at = FIRST, 117 do ledger.points[at] = points[at] end
    local panel = KeepnetPanel
    local function Text()
        panel:GetScript("OnUpdate")(panel, 1.5)
        return panel.nextPoint.text:GetText()
    end
    local guess = Skill.NextPoint()
    eq(guess.how, "curve", "enough points in a row: the curve")
    eq(guess.low, 3, "118 took three")
    check(Text():find("Next: ~3|r", 1, true) ~= nil, "the panel says one number")
    check(panel.nextPoint.tooltip:find("should take 3, going by your last 30 points", 1, true) ~= nil, "and its tooltip why")
    ledger.catches = 1
    check(Text():find("Next: ~2|r", 1, true) ~= nil, "it counts down with the catches")
    ledger.catches = 5
    check(Text():find("Next: ~1|r", 1, true) ~= nil, "and stays at one when the point is late")
    ledger.points[110] = nil
    eq(Skill.NextPoint().how, "own", "a gap in the points: their average instead")
    Stub.skill[1] = 150
    Stub.fire("SKILL_LINES_CHANGED")
    eq(Text(), "", "at the cap: nothing")
end

return T
