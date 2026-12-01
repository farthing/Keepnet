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

function Skill.Check()
    local rank = Skill.Get()
    if not rank then return end
    local before = lastRank
    lastRank = rank
    if not before or rank <= before or not ns.db then return end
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
