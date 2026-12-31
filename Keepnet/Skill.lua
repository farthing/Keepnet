-- Keepnet: the character's Fishing skill, for the bar on the live panel, and the points it
-- gains, which are counted for the running session (session.skillUps).
local _, ns = ...
local Util = ns.Util

local Skill = {}
ns.Skill = Skill

local FISHING_SKILL_LINE = 356

local function Usable(value)
    return type(value) == "number" and not Util.Hidden(value)
end

local function Read()
    -- Fishing is the fourth profession slot (same lookup FishyWashy uses; see CREDITS.md)
    if GetProfessions and GetProfessionInfo then
        local _, _, _, fishing = GetProfessions()
        if fishing then
            local _, _, rank, max, _, _, _, modifier = GetProfessionInfo(fishing)
            if Usable(rank) and Usable(max) then
                return rank, max, Usable(modifier) and modifier or 0
            end
        end
    end
    local byLine = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    if byLine then
        local info = byLine(FISHING_SKILL_LINE)
        if info and Usable(info.skillLevel) and Usable(info.maxSkillLevel) and info.maxSkillLevel > 0 then
            return info.skillLevel, info.maxSkillLevel, Usable(info.skillModifier) and info.skillModifier or 0
        end
    end
    -- Classic Era, The Burning Crusade and Wrath have neither call: there Fishing is a line of
    -- the skills list (the character window's Skills tab), found by its name, which is the
    -- Fishing spell's. A line under a heading the player has folded shut isn't in the list,
    -- and then the skill can't be read until it is opened again.
    if GetNumSkillLines and GetSkillLineInfo then
        local name = ns.Fishing and ns.Fishing.Name and ns.Fishing.Name()
        for i = 1, name and GetNumSkillLines() or 0 do
            local line, heading, _, rank, _, modifier, max = GetSkillLineInfo(i)
            if not heading and line == name and Usable(rank) and Usable(max) and max > 0 then
                return rank, max, Usable(modifier) and modifier or 0
            end
        end
    end
end

-- What is added to the trained skill, piece by piece:
--   gear  every worn item's Fishing, the pole's included (Gear.WornBonus)
--   food  the buffs that raise Fishing (Buffs.Active)
--   lure  the lure on the pole
--   game  the one number the game reports for the profession
--   total gear + food + lure, and never less than the game's number
-- The game's number isn't used for the sum: on this client it leaves the pole out (seen by
-- the owner, 2026-12-01), and what else it holds isn't known. It is the floor, so nothing the
-- game counts and Keepnet can't read is lost, and it stands in for a lure whose line on the
-- pole can't be read.
local lastParts

function Skill.Parts(game)
    game = game or 0
    local parts = { gear = 0, food = 0, lure = 0, game = game }
    if ns.Gear and ns.Gear.WornBonus then
        local ok, gear, lure = pcall(ns.Gear.WornBonus)
        if ok then parts.gear, parts.lure = gear or 0, lure or 0 end
    end
    if ns.Buffs and ns.Buffs.Active then
        local ok, buffs = pcall(ns.Buffs.Active)
        for _, buff in ipairs(ok and buffs or {}) do
            parts.food = parts.food + (buff.bonus or 0)
        end
    end
    if parts.lure == 0 and game > 0 and ns.Lures and ns.Lures.TimeLeft and ns.Lures.TimeLeft() then
        parts.lure = game
    end
    parts.total = math.max(parts.gear + parts.food + parts.lure, game)
    local text = ("gear %d, food %d, lure %d, the game says %d"):format(parts.gear, parts.food, parts.lure, game)
    if text ~= lastParts and ns.Log then
        lastParts = text
        ns.Log("Fishing bonus: " .. text)
    end
    return parts
end

-- The trained skill, the most it can reach at the current rank, what is added to it (gear,
-- food, lure) and that sum's pieces; nil when the character hasn't learned Fishing
function Skill.Get()
    local ok, rank, max, game = pcall(Read)
    if ok and rank then
        local parts = Skill.Parts(game)
        return rank, max, parts.total, parts
    end
end

-- ---------------------------------------------------------------------------------------------
-- Skill gains
-- ---------------------------------------------------------------------------------------------
-- No event says in every language by how much Fishing went up, so the trained skill is
-- compared with what it was the last time it was read. The first reading after logging in
-- only sets the mark. Fishing skill only rises by fishing, so a rise found a little late (at
-- the next cast or tick) still belongs to the session.
local lastRank

-- ---------------------------------------------------------------------------------------------
-- The ledger (1.2.31): how many catches each point of skill took, per character, kept in
-- KeepnetDB.skillLedger[character] = {
--     rank     the skill the counting is at
--     catches  catches at that skill so far
--     whole    true when the counting began at the start of that skill (a point seen gained),
--              so the count is the whole of it; a count begun partway (a first login, an
--              older Keepnet, demo mode) isn't kept as a finished point
--     points   { [skill] = catches it took }, the whole ones only
--     lastCatch  time() of the last catch counted
--   }
-- The game tells of a point around the time the loot shows, sometimes before the catch is
-- counted: a point that comes with no catch counted in the seconds before it is owed the next
-- catch (if it comes within those seconds), which then goes to the point just finished.
-- At the cap (75 / 75 and the like) no point can come: catches there count for nothing, and
-- the next skill starts from 0 when the trainer raises the cap.
-- ---------------------------------------------------------------------------------------------
local OWED_SECONDS = 5

local function Ledger(character)
    if not ns.db or not character or (ns.Demo and ns.Demo.IsOn()) then return nil end
    ns.db.skillLedger = ns.db.skillLedger or {}
    local ledger = ns.db.skillLedger[character]
    if not ledger then
        ledger = { catches = 0, whole = false, points = {} }
        ns.db.skillLedger[character] = ledger
    end
    ledger.points = ledger.points or {}
    return ledger
end
Skill.Ledger = Ledger

-- The skill as read now, for the ledger: a ledger at another skill (trained elsewhere, or the
-- first time) starts counting again, not whole
local function Align(ledger, rank)
    if ledger.rank ~= rank then
        ledger.rank, ledger.catches, ledger.whole, ledger.owed, ledger.misses = rank, 0, false, nil, 0
    end
end

local function Gained(before, rank, now)
    local ledger = Ledger(ns.Core.Character())
    if not ledger then return end
    -- The point just finished: kept when it was counted whole and came alone
    local finished = ledger.rank == before and ledger.whole and rank - before == 1
    local recent = ledger.lastCatch and now - ledger.lastCatch <= OWED_SECONDS
    if finished and ledger.catches > 0 then
        ledger.points[before] = ledger.catches
        ledger.pointMisses = ledger.pointMisses or {}
        ledger.pointMisses[before] = ledger.misses or 0
    end
    ledger.misses = 0
    -- No catch just before it: the catch that brought it is still to come, and belongs to it
    -- (kept in its count when that count is whole, never counted for the next point)
    ledger.owed = (rank - before == 1 and not recent) and { rank = before, at = now, keep = finished } or nil
    ledger.rank, ledger.catches, ledger.whole = rank, 0, rank - before == 1
end

function Skill.CatchCounted(now)
    now = now or time()
    local rank, max = Skill.Get()
    local ledger = Ledger(ns.Core.Character())
    if not rank or not ledger then return end
    local owed = ledger.owed
    ledger.owed = nil
    if owed and ledger.rank == owed.rank + 1 and now - owed.at <= OWED_SECONDS then
        -- The catch that brought the point just gained
        if owed.keep then ledger.points[owed.rank] = (ledger.points[owed.rank] or 0) + 1 end
        ledger.lastCatch = now
        return
    end
    Align(ledger, rank)
    ledger.lastCatch = now
    if max and rank >= max then
        -- At the cap: nothing to count towards; the next skill starts whole from 0
        ledger.catches, ledger.whole = 0, true
        return
    end
    ledger.catches = ledger.catches + 1
end

-- Casts that came in empty since the last point (the fish got away, or nothing bit): kept
-- with each whole point in pointMisses, to find out whether they count on this client
function Skill.MissCounted()
    local rank = Skill.Get()
    local ledger = Ledger(ns.Core.Character())
    if not rank or not ledger then return end
    Align(ledger, rank)
    ledger.misses = (ledger.misses or 0) + 1
end

-- ---------------------------------------------------------------------------------------------
-- How many catches a point takes (1.2.31)
-- ---------------------------------------------------------------------------------------------
-- Blizzard never published it and the server decides, so nobody has it for certain. Two
-- families of numbers are in use; at high skill they are about 40 % apart:
--   steep    (skill - 50) / 25 catches, 1 under 75: the per-catch chance 2500 / (skill - 50) %
--            in vmangos (Player.cpp), close to the player-made tables of 2007 (Noressa,
--            Ardeaem) that Warcraft Tavern's Classic guide uses
--   gentle   El's Extreme Anglin' table (patch 2.4, measured by players): 1 to 75: 1,
--            75 to 145: 2, 145 to 190: 3, 190 to 225: 4, 225 to 265: 5, 265 to 300: 6;
--            Blizzard Watch's Classic guide and cmangos (floor(skill / 44)) are about the same
-- Only the trained skill counts: gear, lures and food don't change it (both server codes).
-- So the guess starts as the range between the two, until the ledger has whole counts of the
-- character's own: first the average of those within OWN_SPAN of the skill (at least
-- OWN_MIN_POINTS of them), then the curve below. Sources in CREDITS.md.
local OWN_MIN_POINTS, OWN_SPAN = 5, 10

function Skill.Steep(skill)
    if skill < 75 then return 1 end
    return math.max(1, (skill - 50) / 25)
end

function Skill.Gentle(skill)
    if skill < 75 then return 1 end
    if skill < 145 then return 2 end
    if skill < 190 then return 3 end
    if skill < 225 then return 4 end
    if skill < 265 then return 5 end
    return 6
end

-- Catches a point takes at this skill: low, high, and how it is known ("own" with the number
-- of points measured, or "tables")
function Skill.PerPoint(skill, character)
    local ledger = Ledger(character or ns.Core.Character())
    if ledger then
        local sum, count = 0, 0
        for at, catches in pairs(ledger.points) do
            if math.abs(at - skill) <= OWN_SPAN then
                sum, count = sum + catches, count + 1
            end
        end
        if count >= OWN_MIN_POINTS then
            local mean = sum / count
            return mean, mean, "own", count
        end
    end
    local a, b = Skill.Steep(skill), Skill.Gentle(skill)
    return math.min(a, b), math.max(a, b), "tables", 0
end

-- The curve (1.2.50). On Forever a point is not a roll of the dice: the owner's 93 points from
-- 57 to 149 took 2 1 2 1 2 1 around 85 and 2 3 2 3 2 3 around 120, as when each catch fills
-- part of a bar and what is left over goes to the next point. So: a smooth curve (a parabola,
-- by least squares) through the catches so far in all after each of the last CURVE_POINTS
-- points, and the next point takes what brings the count to the curve again. Guessing each
-- point from those before it only, it had 57 of the 70 from 80 up right, and was off by one
-- otherwise; the average over 25 skill it replaces had 40. It needs points counted without a
-- gap up to the skill now, at least CURVE_LEAST: a gap loses what was left over.
local CURVE_POINTS, CURVE_LEAST = 30, 12

function Skill.Curve(points, skill)
    local first = skill
    while skill - first < CURVE_POINTS and points[first - 1] do first = first - 1 end
    local count = skill - first
    if count < CURVE_LEAST then return nil end
    -- The sums of the least squares: y = a + b x + c x^2, x counted back from the last point
    local x0, x1, x2, x3, x4, y0, y1, y2 = 0, 0, 0, 0, 0, 0, 0, 0
    local total = 0
    for at = first - 1, skill - 1 do
        if at >= first then total = total + points[at] end
        local x = (at - skill + 1) / CURVE_POINTS
        local xx = x * x
        x0, x1, x2, x3, x4 = x0 + 1, x1 + x, x2 + xx, x3 + xx * x, x4 + xx * xx
        y0, y1, y2 = y0 + total, y1 + total * x, y2 + total * xx
    end
    -- Cramer's rule for the three
    local function Det(a, b, c, d, e, f, g, h, i)
        return a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
    end
    local whole = Det(x0, x1, x2, x1, x2, x3, x2, x3, x4)
    if whole == 0 then return nil end
    local a = Det(y0, x1, x2, y1, x2, x3, y2, x3, x4) / whole
    local b = Det(x0, y0, x2, x1, y1, x3, x2, y2, x4) / whole
    local c = Det(x0, x1, y0, x1, x2, y1, x2, x3, y2) / whole
    local x = 1 / CURVE_POINTS
    return math.max(1, math.floor(a + b * x + c * x * x - total + 0.5)), count
end

-- The guess for the next point: { low, high, so far, per point low/high, how known ("curve",
-- "own" or "tables"), points measured }, or nil when no point can come (Fishing not learned,
-- or at the cap)
function Skill.NextPoint()
    local rank, max = Skill.Get()
    if not rank or not max or rank >= max then return nil end
    local ledger = Ledger(ns.Core.Character())
    local low, high, how, measured = Skill.PerPoint(rank)
    local takes, count
    if ledger then takes, count = Skill.Curve(ledger.points, rank) end
    if takes then low, high, how, measured = takes, takes, "curve", count end
    local sofar = (ledger and ledger.rank == rank) and ledger.catches or 0
    local function Left(value) return math.max(1, math.floor(value - sofar + 0.5)) end
    return {
        low = Left(low), high = Left(high), sofar = sofar,
        perLow = low, perHigh = high, how = how, measured = measured,
    }
end

function Skill.Check()
    local rank = Skill.Get()
    if not rank then return end
    local before = lastRank
    lastRank = rank
    if not before or rank <= before or not ns.db then return end
    Gained(before, rank, time())
    ns.Fire("SKILL_UP", rank - before, rank) -- (the live panel's loot list shows it)
    if ns.Sessions.SkillGained(rank - before, ns.Core.Character()) then
        ns.Fire("SESSION")
    end
end

local events = CreateFrame("Frame")
-- The two events other addons on this client read the skill on (Mastercraft does on both).
-- An event name the client doesn't know is an error; skip it.
pcall(events.RegisterEvent, events, "CHAT_MSG_SKILL")
pcall(events.RegisterEvent, events, "SKILL_LINES_CHANGED")
events:SetScript("OnEvent", function() Skill.Check() end)
ns.On("WORLD", function() Skill.Check() end)
ns.On("CAST_START", function() Skill.Check() end)
ns.On("TICK", function() Skill.Check() end)
-- After Core has counted it in the session (Core's own CAST_END listener comes first)
ns.On("CATCH", function()
    Skill.Check()
    Skill.CatchCounted(time())
end)
ns.On("CAST_END", function(result)
    if result == "miss" then Skill.MissCounted() end
end)
