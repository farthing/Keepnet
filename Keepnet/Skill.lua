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
-- The ledger (1.2.31): how many catches each point of skill took, per character. Nothing shows
-- it since 1.2.47, which took the guess of catches to the next point off the live panel (the
-- owner's wish); the counting goes on. Kept in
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
