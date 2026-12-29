-- Keepnet under random use (tests\fuzz.py runs it, many times, each from a seed). A player who does anything,
-- in a game that answers late, oddly or not at all. After every step the rules at the foot are checked. A
-- broken rule is told once per run, with the step that broke it.
local F = {}

-- What the fuzzer adds to the stand-in game
F.globals = { "UnitGUID", "UnitLevel", "UnitIsDeadOrGhost", "UnitIsUnit", "C_NamePlate", "BuffFrame", "ObjectiveTrackerFrame",
    "FuzzTimer", "FuzzBar", "FuzzForbidden", "FuzzNested", "ContainerFrame1", "KeepnetSoundFiles", "UNKNOWNOBJECT", "GameTooltipTextLeft1", "GameTooltipTextLeft2" }
F.steps, F.done = 0, {}

-- A value the game keeps secret from addons: it can be handed on (and joined to a text), and nothing else
local secrets = setmetatable({}, { __mode = "k" })
local function Refuse() error("attempt to use a secret value", 2) end
local Secret
local secretMeta = { __index = Refuse, __newindex = Refuse, __len = Refuse, __eq = Refuse, __lt = Refuse, __le = Refuse, __add = Refuse,
    __sub = Refuse, __mul = Refuse, __div = Refuse, __unm = Refuse, __call = Refuse, __tostring = Refuse, __concat = function() return Secret("string") end }
function Secret(kind)
    local value = setmetatable({}, secretMeta)
    secrets[value] = kind or "string"
    return value
end

local function Copy(value)
    if type(value) ~= "table" or secrets[value] then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = Copy(inner) end
    return copy
end

local EEL, CLAM, TRUNK, CHEST = 13422, 5523, 21113, 6355
local HAT, BOOTS, FISHING_GLOVES, HELM, GLOVES, LURE_HAT = 19972, 19969, 15405, 10000, 10001, 259846
local POLE, STRONG_POLE, SWORD, SHIELD, DAGGER = 6256, 6365, 900010, 900011, 900012
local SLOT_OF = { INVTYPE_HEAD = 1, INVTYPE_HAND = 10, INVTYPE_FEET = 8 }

function F.run(load, seed, steps)
    math.randomseed(seed)
    for _ = 1, 5 do math.random() end
    local R = math.random
    local function Any(list) return list[R(#list)] end
    local function Chance(n) return R(n) == 1 end
    local broken, found, step, trail = {}, {}, "loading", {}
    local ns -- the addon as it is loaded now
    local spoilt = false -- the saved data was damaged on purpose: what comes of that is told apart
    local function Rule(ok, name, more)
        if ok then return ok end
        if spoilt then name = "spoilt data: " .. name end
        if broken[name] then return false end
        broken[name] = true
        local last = {}
        for i = math.max(1, #trail - 5), #trail do last[#last + 1] = trail[i] end
        found[#found + 1] = name .. "  [" .. table.concat(last, ", ") .. "] " .. tostring(more or "")
    end

    -- ------------------------------------------------------------------ the stand-in, made stricter
    local plainType, plainText, plainCall = type, tostring, pcall
    function issecretvalue(value) return value ~= nil and secrets[value] ~= nil end
    function type(value)
        if value == nil then return "nil" end
        return secrets[value] or plainType(value)
    end
    function tostring(value) if value ~= nil and secrets[value] then return value end return plainText(value) end
    Stub.SECRET = Secret("string")

    local function Trace(why)
        if why ~= nil and secrets[why] then why = "a secret" end
        return plainText(why) .. "  " .. debug.traceback("", 2):gsub("%s*\n%s*", " < "):sub(1, 700)
    end
    -- Runs what the game would run: what it throws reaches the player as an error
    local function Run(what, fn, ...)
        local arguments, count = { ... }, select("#", ...)
        local ok, why = xpcall(function() return fn(unpack(arguments, 1, count)) end, Trace)
        if not ok then
            why = plainText(why)
            Rule(false, "an error in the game: " .. why:match("^(.-)  "):sub(1, 140), what .. " " .. why)
        end
        return ok
    end
    -- What fails inside Keepnet's own pcalls would never be seen: it is a finding too
    function pcall(fn, ...)
        local results = { plainCall(fn, ...) }
        if not results[1] then
            local why = plainText(results[2])
            if why:find("^[%w]+%.lua:%d") and not why:find("^wowstub") and not why:find("^fuzz") then
                Rule(false, "fails unseen: " .. why:sub(1, 140), debug.traceback("", 2):gsub("%s*\n%s*", " < "):sub(1, 500))
            end
        end
        return unpack(results, 1, table.maxn(results))
    end

    local After, NewTicker, NewTimer = C_Timer.After, C_Timer.NewTicker, C_Timer.NewTimer
    local function Guard(fn) return function(...) Run("a timer", fn, ...) end end
    function C_Timer.After(delay, fn)
        Rule(plainType(delay) == "number" and delay == delay and delay >= 0 and delay < 1e6, "an odd wait asked of a timer", plainText(delay))
        After(math.max(delay, 0.01), Guard(fn)) -- (the next frame at the soonest)
    end
    function C_Timer.NewTicker(delay, fn) return NewTicker(delay, Guard(fn)) end
    function C_Timer.NewTimer(delay, fn) return NewTimer(delay, Guard(fn)) end

    -- How much work an event makes: counted in thousands of Lua instructions
    local work = 0
    local limit = 1e6
    debug.sethook(function()
        work = work + 1
        if work > limit then limit = 1e12; error("this run never ends: " .. debug.traceback("", 2):gsub("%s*\n%s*", " < "):sub(1, 900), 0) end
    end, "", 1000)
    local heaviest = 0
    local function Event(event, ...)
        if Stub.newFrame then Stub.newFrame() end
        local began = work
        for _, frame in ipairs({ unpack(Stub.frames) }) do
            if frame.__events[event] and frame.__scripts.OnEvent then
                Run(event, frame.__scripts.OnEvent, frame, event, ...)
            end
        end
        local cost = work - began
        heaviest = math.max(heaviest, cost)
        -- (a history of a thousand sessions costs more to list)
        local saved = plainType(KeepnetDB) == "table" and plainType(KeepnetDB.sessions) == "table" and #KeepnetDB.sessions or 0
        Rule(cost < 6000 + 8 * saved, "too much work for one event: " .. event, cost .. " thousand instructions")
    end
    Stub.fire = Event

    local Methods
    for i = 1, 5 do
        local name, value = debug.getupvalue(getmetatable(UIParent).__index, i)
        if name == "Methods" then Methods = value end
    end
    local function Number(what, value, low)
        if value ~= nil and secrets[value] or spoilt then return end
        Rule(plainType(value) == "number" and value == value and math.abs(value) < 1e9 and (not low or value > low), "an odd number for " .. what,
            plainText(value) .. " " .. debug.traceback("", 3):gsub("%s*\n%s*", " < "):sub(1, 300))
    end
    for _, name in ipairs({ "SetWidth", "SetHeight", "SetAlpha" }) do
        local old = Methods[name]
        Methods[name] = function(self, value) Number(name, value); return old(self, value) end
    end
    local oldScale, oldSize = Methods.SetScale, Methods.SetSize
    function Methods:SetScale(value) Number("SetScale", value, 0); return oldScale(self, value) end
    function Methods:SetSize(width, height) Number("SetSize", width); Number("SetSize", height); return oldSize(self, width, height) end
    local ODD_TEXT = { "%f[%w]nan%f[%W]", "%f[%w]inf%f[%W]", "%f[%w]nil%f[%W]", "%-1%.#", "function: ", "%f[%w]ind%)" }
    local function Words(what, text)
        if text == nil or secrets[text] then return end
        local kind = plainType(text)
        if not Rule(kind == "string" or kind == "number", what .. " that is no text", kind) then return end
        if plainText(text):find("\n.*\n.*\n") then return end -- (the log says "x -> nil" of a setting taken away)
        for _, odd in ipairs(ODD_TEXT) do
            Rule(not plainText(text):find(odd), what .. " with " .. odd, plainText(text):sub(1, 200))
        end
    end
    function Methods:SetText(text)
        Words("a text", text)
        if self.__kind == "EditBox" then
            Rule(text ~= nil, "a text box given nothing", debug.traceback("", 2):sub(1, 300))
            if self.__text == text then return end
            self.__text = text
            if self.__scripts.OnTextChanged then self.__scripts.OnTextChanged(self, false) end
        else
            self.__text = text
        end
    end
    function Methods:AddMessage(text) Words("a chat line", text); Stub.chat[#Stub.chat + 1] = text end
    function Methods:SetMinMaxValues(low, high) Number("SetMinMaxValues", low); Number("SetMinMaxValues", high); self.__low, self.__high = low, high end
    function Methods:GetMinMaxValues() return self.__low or 0, self.__high or 1 end
    function Methods:SetValue(value)
        Number("SetValue", value)
        if self.__low then value = math.max(self.__low, math.min(self.__high, value)) end
        if self.__value == value then return end -- the game says nothing when the value stays the same
        self.__value = value
        if self.__scripts.OnValueChanged then self.__scripts.OnValueChanged(self, value, false) end
    end
    -- Whose keys go on to the game can't be changed in combat (HasRestrictions in the game's API list)
    function Methods:SetPropagateKeyboardInput()
        if Stub.lockdown then Stub.errors[#Stub.errors + 1] = "protected call in combat: SetPropagateKeyboardInput" end
    end
    -- The same answer as the stand-in's, found without a walk through every frame each time
    local children, counted, moves = {}, 0, 0
    function Methods:SetParent(parent) self.__parent = parent; moves = moves + 1; counted = 0 end
    function Methods:GetChildren()
        if #Stub.frames < counted then counted = 0 end
        if counted == 0 then children = {} end
        for i = counted + 1, #Stub.frames do
            local frame = Stub.frames[i]
            if frame.__parent and frame.__kind ~= "FontString" and frame.__kind ~= "Texture" then
                local list = children[frame.__parent]
                if not list then list = {}; children[frame.__parent] = list end
                list[#list + 1] = frame
            end
        end
        counted = #Stub.frames
        return unpack(children[self] or {})
    end

    -- ------------------------------------------------------------------ the game's own frames, and other addons'
    for _, name in ipairs({ "BuffFrame", "ObjectiveTrackerFrame", "ContainerFrame1", "FuzzBar" }) do CreateFrame("Frame", name, UIParent) end
    CreateFrame("Frame", "FuzzTimer", UIParent):SetIgnoreParentAlpha(true)
    FuzzTimer:SetAlpha(0.5)
    CreateFrame("Frame", "FuzzNested", MainMenuBar):SetIgnoreParentAlpha(true)
    CreateFrame("Frame", "FuzzForbidden", UIParent)
    for _, method in ipairs({ "GetAlpha", "SetAlpha", "GetName", "GetChildren", "IsShown", "IsIgnoringParentAlpha" }) do
        FuzzForbidden[method] = function() error("attempt to access a forbidden object") end
    end
    FuzzForbidden.IsForbidden = function() return true end
    local base, looks = { unpack(Stub.frames) }, {}
    local isBase = {}
    for _, frame in ipairs(base) do
        isBase[frame] = true
        if frame ~= GameTooltip then looks[frame] = { alpha = rawget(frame, "__alpha") or 1, ignore = rawget(frame, "__ignoreAlpha") or false, shown = frame.__shown } end
    end
    local FADED = { MainMenuBar, PlayerFrame, ChatFrame1, BuffFrame, ObjectiveTrackerFrame, MinimapCluster, Minimap, OtherAddonBar, SuiteBar, FuzzTimer, FuzzNested, FuzzBar, UIParent }

    -- ------------------------------------------------------------------ items
    local I = Stub.items
    I[900001] = { "100% Eel %s %d", 1, 7, 7, 8, 0 }
    I[900002] = { "Fisch [\195\188ber] (x)", 2, 3, 7, 8, 0 }
    I[900003] = { "%", 0, 1, 15, 0, 0 }
    I[900004] = { "A Fish Whose Name Goes On And On And On Until Nobody Can Read It Any More, Truly", 3, 2 ^ 31, 7, 8, 0 }
    I[SWORD] = { "Plain Sword", 1, 10, 2, 7, 0, { { leftText = "Plain Sword" } }, { equipLoc = "INVTYPE_WEAPON" } }
    I[DAGGER] = { "Plain Dagger", 1, 10, 2, 15, 0, { { leftText = "Plain Dagger" } }, { equipLoc = "INVTYPE_WEAPON" } }
    I[SHIELD] = { "Plain Shield", 1, 10, 4, 6, 0, { { leftText = "Plain Shield" } }, { equipLoc = "INVTYPE_SHIELD" } }
    local FISH = { EEL, EEL, 13756, 6303, 4500, 19807, 7973, CLAM, CLAM, TRUNK, TRUNK, CHEST, 6292, 2000, 8350, 6307, 286266, HAT, 900001, 900002, 900003, 900004 }
    local late = {} -- items the game hasn't told about yet
    local ItemInfo = C_Item.GetItemInfo
    function C_Item.GetItemInfo(item)
        local id = tonumber(plainText(item):match("item:(%d+)") or item)
        if late[id] then return nil end
        return ItemInfo(item)
    end
    local LootInfo, LootLink = GetLootSlotInfo, GetLootSlotLink
    function GetLootSlotLink(slot)
        local drop = Stub.loot and Stub.loot[slot]
        if not drop then return nil end
        return LootLink(slot)
    end
    function GetLootSlotInfo(slot)
        local icon, name, count, currency, quality = LootInfo(slot)
        local drop = Stub.loot[slot]
        if drop.shy then name, icon, quality = Secret("string"), Secret("number"), Secret("number") end
        if drop.noName then name, quality = nil, nil end
        return icon, name, count, currency, quality
    end
    function GetInventoryItemLink(unit, slot)
        local id = GetInventoryItemID(unit, slot)
        return id and Stub.link(id) or nil
    end
    local held -- what is on the mouse pointer
    function GetCursorInfo() if held then return "item", held, Stub.link(held) end end
    function ClearCursor() held = nil end

    -- ------------------------------------------------------------------ characters
    local PEOPLE = {
        { name = "Tester", surname = "Brook", guid = "Player-1-00000001", level = 60 },
        { name = "Tester", surname = "Reed", guid = "Player-1-00000002", level = 12 },
        { name = "Al", guid = "Player-1-00000003", level = 1 },
    }
    for _, person in ipairs(PEOPLE) do
        person.bags = { [POLE] = 1, [STRONG_POLE] = Chance(2) and 1 or 0, [HAT] = 1, [FISHING_GLOVES] = 1, [BOOTS] = Chance(2) and 1 or 0,
            [LURE_HAT] = Chance(4) and 1 or 0, [6529] = R(0, 5), [6530] = R(0, 5), [4594] = R(0, 3), [5476] = R(0, 3), [286732] = R(0, 2), [DAGGER] = 1 }
        person.equipped = { [1] = HELM, [10] = GLOVES, [17] = Chance(2) and SHIELD or nil }
        if Chance(4) then person.equipped[1] = nil end
        person.mainHand, person.money, person.skill, person.auras = SWORD, 50000, { R(1, 300), 300, 0 }, {}
        -- What the player has chosen to wear, whatever Keepnet puts on for the fishing
        person.own = { [1] = person.equipped[1] or false, [8] = false, [10] = GLOVES }
    end
    local me, knownGUID, knownName = PEOPLE[1], true, true
    function UnitName()
        if not knownName then return "Unknown" end
        return me.name, me.surname
    end
    UNKNOWNOBJECT = "Unknown"
    function UnitGUID(unit)
        if unit == "softinteract" then return Stub.soft end
        if unit == "player" and knownGUID then return me.guid end
    end
    function UnitLevel() return me.level end
    function UnitIsDeadOrGhost() return Stub.dead or false end
    function UnitIsUnit(a, b)
        if Chance(20) then return Secret("boolean") end
        return b == "softinteract" and Stub.soft ~= nil and a == "nameplate3" or a == b
    end
    local plate
    C_NamePlate = {
        GetNamePlateForUnit = function(unit) return unit == "softinteract" and Stub.soft and plate or nil end,
        GetNamePlates = function() return { plate } end,
    }
    local BENCH = { "bags", "equipped", "mainHand", "money", "skill", "auras" }
    local function Leave() for _, key in ipairs(BENCH) do me[key] = Stub[key] end end
    local function Arrive(person) me = person; for _, key in ipairs(BENCH) do Stub[key] = me[key] end end
    Arrive(me)
    Stub.realm = Any({ "", "Realm", "Two Words" })

    -- Changing clothes: refused to the dead, and a moment late on some servers
    local Equip = C_Item.EquipItemByName
    local slow = Chance(3)
    function C_Item.EquipItemByName(item, slot)
        local macro = Stub.fromMacro
        if Stub.dead then return end
        if Stub.lockdown and not macro then return Equip(item, slot) end
        if not slow then return Equip(item, slot) end
        After(0.15, function()
            if Stub.dead or (Stub.lockdown and not macro) then return end
            Stub.fromMacro = macro
            Equip(item, slot)
            Stub.fromMacro = nil
        end)
    end
    local function Wear(slot, id) -- the player's own hand
        if Stub.dead then return end
        if slot == 16 or slot == 17 then
            local list = Stub.bags
            if (list[id] or 0) <= 0 then return end
            Stub.fromMacro = true
            Equip("item:" .. id, slot)
            Stub.fromMacro = nil
        elseif not Stub.lockdown then
            if id then
                if (Stub.bags[id] or 0) <= 0 then return end
                local swap = ns.char and ns.char.gearSwap and ns.char.gearSwap[slot]
                -- (what Keepnet had put there already: whose it is now, nobody can say)
                me.own[slot] = not (swap and swap.put:find("item:" .. id .. ":", 1, true)) and id
                Equip("item:" .. id, slot)
            elseif Stub.equipped[slot] then
                local was = Stub.equipped[slot]
                Stub.equipped[slot], me.own[slot] = nil, false
                Stub.bags[was] = (Stub.bags[was] or 0) + 1
                Event("PLAYER_EQUIPMENT_CHANGED", slot, true)
                Event("BAG_UPDATE_DELAYED")
            end
        end
    end

    -- ------------------------------------------------------------------ the player's own game settings
    local own = Copy(Stub.cvars)
    local muddled = {} -- changed by the player while Keepnet had them: either value will do

    -- ------------------------------------------------------------------ prices, sounds, looks of other addons
    local PRICES = { 0, 1, 12, 250, 99999, 1e7, 2 ^ 31, 1e15, 0.5, 1234.56, -5 }
    for _, id in ipairs(FISH) do if Chance(2) then Stub.auction[id] = Any(PRICES) end end
    local function Moody(prices) -- another addon's price call: a price, nothing, something odd or an error
        return function()
            local pick = R(12)
            if pick == 1 then return nil elseif pick == 2 then return "12g" elseif pick == 3 then error("their bug") end
            return Any(prices)
        end
    end
    if Chance(4) then TSM_API = { GetCustomPriceValue = Moody({ 40, 0, 1e6 }), ToItemString = function(link) return "i:" .. link:match("item:(%d+)") end } end
    if Chance(6) then RECrystallize_PriceCheck = Moody({ 55 }) end
    if Chance(6) then OEMarketInfo = function(_, info) info.market = Any({ 5, "x", 0 }) end end
    local steadyPrices = not (TSM_API or RECrystallize_PriceCheck or OEMarketInfo)
    if Chance(5) then Auctionator = nil end
    if Chance(3) then Stub.sharedMedia = { ["A Bell"] = "Interface\\bell.ogg", [""] = "x" } end
    if Chance(3) then Stub.sharedFonts = { ["Some Font"] = "Interface\\f.ttf" } end
    Stub.useKeyDown = not Chance(4)

    local errorsSeen = 0
    -- What the saved sessions must say, by session number: what this fuzzer saw caught
    local truth = {}
    local thrown, empties, lost = 0, 0, 0
    local popups = {}
    function StaticPopup_Show(which, a, b, data)
        Rule(StaticPopupDialogs[which] ~= nil, "a question that doesn't exist: " .. plainText(which))
        popups[which] = { data = data, text = a, demo = ns.Demo.IsOn() }
        return CreateFrame("Frame")
    end

    local function Sessions()
        local list = KeepnetDB and KeepnetDB.sessions
        return plainType(list) == "table" and list or {}
    end
    local function Entry(session)
        local entry = truth[session.id]
        if not entry then
            entry = { items = {}, unknown = 0, catches = 0, char = session.char }
            truth[session.id] = entry
        end
        return entry
    end
    -- Starts the count afresh from what is there (after the saved data was spoilt)
    local function Resync()
        truth = {}
        for _, session in ipairs(Sessions()) do
            if plainType(session) == "table" and session.id then
                local entry = Entry(session)
                entry.catches, entry.unknown = session.catches, session.unknown
                for id, item in pairs(session.items or {}) do entry.items[id] = item.count end
            end
        end
    end

    -- ------------------------------------------------------------------ doing things
    local function Visible(frame) return Stub.visible(frame) end
    local function Advance(seconds)
        while seconds > 0 do
            local part = math.min(seconds, Any({ 0.05, 0.3, 1, 5, 30 }))
            Stub.advance(part)
            seconds = seconds - part
            for _, frame in ipairs({ unpack(Stub.frames) }) do
                local update = frame.__scripts.OnUpdate
                if update and Visible(frame) then Run("OnUpdate", update, frame, part) end
            end
            -- (a stopped timer stays in the stand-in's list for ever: not so in the game)
            for i = #Stub.timers, 1, -1 do if Stub.timers[i].cancelled then table.remove(Stub.timers, i) end end
        end
    end

    -- What really came out of the catches opened, and when the last one was; sure: Keepnet had every chance to see it all
    local opened = { sure = true, at = -100, out = {}, money = 0, gone = {} }
    local window  -- the fishing loot on screen: { drops, taken, id (its session) }
    local function CloseLoot()
        if not window then return end
        local this = window
        window = nil
        Stub.loot, Stub.fishingLoot = nil, false
        local entry = this.id and truth[this.id]
        if entry then
            for slot, drop in ipairs(this.drops) do
                if drop.id and not drop.secret and not this.taken[slot] then
                    entry.items[drop.id] = entry.items[drop.id] - (drop.count or 1)
                end
            end
        end
        Event("LOOT_CLOSED")
    end
    local function Take(slot)
        if window.taken[slot] or not window.drops[slot] then return end
        -- (nobody reels in a fish within half a second of opening a catch: its coins are still being told apart)
        if window.drops[slot].money and Stub.now - opened.at < 0.6 then Advance(0.6) end
        if not window then return end
        window.taken[slot] = true
        local drop = window.drops[slot]
        drop.taken = true
        if drop.money then Stub.money = Stub.money + drop.money elseif drop.id then Stub.bags[drop.id] = (Stub.bags[drop.id] or 0) + (drop.count or 1) end
        Event("LOOT_SLOT_CLEARED", slot)
    end
    local function Drops()
        local drops = {}
        for slot = 1, Any({ 0, 1, 1, 1, 1, 2, 2, 3, 5 }) do
            local pick = R(20)
            if pick == 1 then drops[slot] = { secret = true }
            elseif pick == 2 then drops[slot] = { money = R(1, 500) }
            else drops[slot] = { id = Any(FISH), count = Any({ nil, 1, 1, 1, 2, 5, 20 }), shy = pick == 3, noName = pick == 4 } end
        end
        if #drops > 1 and Chance(4) then drops[2] = { id = drops[1].id, count = 1, secret = drops[1].secret, money = drops[1].money } end
        return drops
    end
    local function OpenLoot(drops)
        window = { drops = drops, taken = {} }
        Stub.loot, Stub.fishingLoot, Stub.lootSource = drops, true, "GameObject-0-1-1-1-35591-0000"
        local before = {}
        for _, session in ipairs(Sessions()) do before[session.id] = session.catches end
        Event("LOOT_READY", true)
        local grew
        for _, session in ipairs(Sessions()) do
            if session.catches ~= (before[session.id] or 0) then
                Rule(spoilt or not grew and session.catches == (before[session.id] or 0) + 1, "one catch counted more than once")
                grew = session
            end
        end
        if spoilt then return end
        if ns.Demo.IsOn() then
            Rule(not grew, "a catch in the sample sessions goes to the player's own")
        elseif Rule(grew, "a catch isn't counted") then
            local entry = Entry(grew)
            window.id = grew.id
            entry.catches = entry.catches + 1
            Rule(grew.char == ns.Core.Character(), "a catch goes to another character", plainText(grew.char))
            for _, drop in ipairs(drops) do
                if drop.secret then entry.unknown = entry.unknown + 1
                elseif drop.id then entry.items[drop.id] = (entry.items[drop.id] or 0) + (drop.count or 1) end
            end
        end
        if Chance(3) then Event("LOOT_READY", true) end
        if not Chance(8) then Event("LOOT_OPENED", true) end
        if Chance(4) then Event("LOOT_READY", true) end
    end
    local function LineIn(caught)
        if not Stub.channel then return end
        Stub.channel = nil
        if not caught then empties = empties + 1 end
        Event("UNIT_SPELLCAST_CHANNEL_STOP", "player", "guid", 7620)
        Stub.soft = nil
        Event("PLAYER_SOFT_INTERACT_CHANGED", "x", nil)
    end
    function Stub.reel()
        local empty = Chance(6)
        LineIn(not empty)
        if empty then return end
        Advance(Any({ 0, 0.05, 0.2, 0.7 }))
        if window then CloseLoot() end
        OpenLoot(Drops())
        if Chance(4) then return end -- the window stays up for now
        local all = not Chance(5)
        for slot = 1, #window.drops do if all or Chance(2) then Take(slot) end end
        CloseLoot()
    end
    local CastFishing = Stub.castFishing
    local function Bobber()
        if not Stub.channel or Chance(3) then return end
        plate = CreateFrame("Frame", nil, WorldFrame)
        isBase[plate] = true
        plate.namePlateUnitToken = "nameplate3"
        plate.UnitFrame = CreateFrame("Frame", nil, plate)
        plate.UnitFrame.SoftTargetFrame = CreateFrame("Frame", nil, plate.UnitFrame)
        isBase[plate.UnitFrame], isBase[plate.UnitFrame.SoftTargetFrame] = true, true
        plate.UnitFrame.SoftTargetFrame:SetAlpha(0.8)
        Stub.soft = Any({ "GameObject-0-4170-0-12-35591-0000AA0B2C", "GameObject-0-4170-0-12-35591-0000AA0B2C", "Creature-0-4170-0-12-1933-0", Secret("string") })
        Event("NAME_PLATE_UNIT_ADDED", "nameplate3")
        Event("PLAYER_SOFT_INTERACT_CHANGED", nil, Stub.soft)
    end
    local function Cast()
        if not ns.fishing and not Stub.mainHand then return end
        if window then CloseLoot() end
        if Stub.dead then return end
        local key = ns.settings.key
        local bound = plainType(key) == "string" and Stub.binding(key)
        local out = Stub.channel
        if bound and not Chance(5) then
            local did = Stub.press(key)
            if did == "cast" then thrown = thrown + 1 end
        elseif ns.Core.HasPole() then
            CastFishing()
            thrown = thrown + 1
        end
        if not out and Stub.channel then Bobber() end
    end

    -- ------------------------------------------------------------------ the saved data
    local function Unsaveable(value, path, seen)
        local kind = plainType(value)
        if value ~= nil and secrets[value] then return path .. " is secret" end
        if kind == "number" then return (value ~= value or value == math.huge or value == -math.huge) and path .. " = " .. plainText(value) or nil end
        if kind == "string" or kind == "boolean" then return end
        if kind ~= "table" then return path .. " is a " .. kind end
        if seen[value] then return path .. " holds itself" end
        seen[value] = true
        for key, inner in pairs(value) do
            if plainType(key) ~= "string" and plainType(key) ~= "number" then return path .. " has a " .. plainType(key) .. " for a key" end
            local bad = Unsaveable(inner, path .. "." .. plainText(key), seen)
            if bad then return bad end
        end
        seen[value] = nil
    end
    local settingsOf, settingsHeld, lastPlayed = {}, nil, nil
    local function Same(a, b)
        if plainType(a) ~= "table" or plainType(b) ~= "table" then return a == b end
        for key, value in pairs(a) do if not Same(value, b[key]) then return false, key end end
        for key in pairs(b) do if a[key] == nil then return false, key end end
        return true
    end

    local GARBAGE = { false, true, 0, -1, 1e300, "", "x", "|", {}, { 1, 2 }, { a = {} } }
    local function Spoil()
        local node, path = KeepnetDB, {}
        for _ = 1, R(1, 5) do
            local keys = {}
            for key in pairs(node) do keys[#keys + 1] = key end
            if #keys == 0 then break end
            table.sort(keys, function(a, b) return plainText(a) < plainText(b) end)
            local key = Any(keys)
            path[#path + 1] = plainText(key)
            if plainType(node[key]) == "table" and not Chance(3) then
                node = node[key]
            else
                node[key] = Chance(4) and nil or Copy(Any(GARBAGE))
                break
            end
        end
        return table.concat(path, ".")
    end

    local function Settled() end -- (below)
    local function Login(fighting)
        knownGUID, knownName = not Chance(5), not Chance(8)
        local hand = Stub.mainHand
        local blink = hand and Chance(5)
        Event("ADDON_LOADED", "SomethingElse")
        Event("ADDON_LOADED", "Keepnet")
        Event("PLAYER_LOGIN")
        Stub.lockdown = fighting or false
        if blink then Stub.mainHand = nil end -- the hand looks empty for a moment
        if Chance(2) then knownGUID, knownName = true, true end
        Event("PLAYER_ENTERING_WORLD", true, false)
        Advance(0.5)
        if blink then Stub.mainHand = hand end
        if not (knownGUID and knownName) then
            knownGUID, knownName = true, true
            Event("PLAYER_ENTERING_WORLD", false, false)
        end
        if blink then Event("UNIT_INVENTORY_CHANGED", "player") end
        Advance(1.5)
        if hand and ns.Core.HasPole() then ns.Core.UpdateMode() end
    end
    local askedFor, wasHidden = false, false
    local modeOffAt, lineInAt, calmAt, gearAt = 0, 0, 0, 0

    local function Reload(how, who)
        if ns then
            local demo = ns.Demo.IsOn()
            if slow then Advance(0.2) end -- (clothes asked for a moment ago: the server does it, logout or not)
            if how ~= "crash" then Event("PLAYER_LOGOUT") end
            local bad = Unsaveable(KeepnetDB, "KeepnetDB", {})
            Rule(not bad, "saved data the game can't keep", bad)
            settingsOf[me.guid] = Copy(KeepnetDB.settings)
            lastPlayed = me.guid
            if how ~= "crash" and not Stub.lockdown and not spoilt then
                for name, value in pairs(own) do
                    if name:find("SoftTarget") and not muddled[name] then
                        Rule(Stub.cvars[name] == value, "a target setting not put back at logout: " .. name, plainText(Stub.cvars[name]) .. " for " .. value)
                    elseif not muddled[name] and not name:find("Volume") then
                        Rule(Stub.cvars[name] == value, "a sound switch not put back at logout: " .. name, plainText(Stub.cvars[name]) .. " for " .. value)
                    end
                end
            end
            if window then
                window = nil
                Stub.loot, Stub.fishingLoot = nil, false
            end
            if demo then popups = {} end
        end
        opened.sure, opened.at = opened.sure and Stub.now - opened.at > 17, Stub.now
        if KeepnetDB then KeepnetDB = Copy(KeepnetDB) end
        for name in pairs(_G) do
            if plainType(name) == "string" and name:find("^Keepnet") and name ~= "KeepnetDB" and name ~= "KeepnetSoundFiles" then _G[name] = nil end
        end
        Stub.frames, Stub.timers, Stub.bindings, popups = { unpack(base) }, {}, {}, {}
        counted, held, Stub.mouseDown = 0, nil, false
        StaticPopupDialogs, SlashCmdList, UISpecialFrames, ColorPickerFrame.info = {}, {}, {}, nil
        for _, frame in ipairs(base) do
            frame.__scripts, frame.__events = {}, {}
            local look = looks[frame]
            if look then frame.__alpha, frame.__ignoreAlpha, frame.__shown = look.alpha, look.ignore, look.shown end
        end
        if who and who ~= me then
            Stub.lockdown, Stub.dead, Stub.channel, Stub.soft = false, false, nil, nil
            Leave()
            Arrive(who)
        elseif Chance(2) then
            Stub.channel = nil
        end
        if Stub.channel == nil then Stub.soft = nil end
        -- (after a /reload in combat the lock is off while the addons load, or no action bar addon could work)
        local fighting = Stub.lockdown
        Stub.lockdown = false
        local ok = Run("loading", function() ns = Stub.loadAddon() end)
        if not ok then return end
        Login(fighting)
        if spoilt or not lastPlayed or not ns.db then return end
        -- Everybody's settings are their own; a character never seen starts with those played last
        local mine = settingsOf[me.guid] or settingsOf[lastPlayed]
        for key, value in pairs(mine) do
            local same, where = Same(value, ns.settings[key])
            Rule(same, "a character's setting changed over a login: " .. plainText(key), plainText(where) .. " " .. plainText(value) .. " -> " .. plainText(ns.settings[key]))
        end
        settingsOf[me.guid] = nil
    end

    -- ------------------------------------------------------------------ the screens
    local SKIP = { KeepnetCastButton = true, KeepnetGearButton = true }
    local WORDS = { "eel", "%", "[", "(", ".", "%d+", "^a", "\195\188", "", " ", "|", "x]", "Tan", "100%", ("long "):rep(20), "%bxy", "0", "-5", "1e9", "12.7", "abc" }
    local ACTIONS = { "OnClick", "OnClick", "OnClick", "OnEnter", "OnLeave", "OnMouseWheel", "OnDoubleClick", "OnDragStart", "OnDragStop", "OnMouseDown",
        "OnMouseUp", "OnValueChanged", "OnReceiveDrag", "OnTextChanged", "OnEnterPressed", "OnEscapePressed", "OnKeyDown", "PreClick" }
    local KEYS = { "F", "G", "ESCAPE", "ENTER", "SPACE", "LSHIFT", "CTRL-F", "BUTTON4", "UP", "DOWN", "DELETE", "BACKSPACE", "\195\156", "R", "A", "1" }
    local function Poke()
        local action = Any(ACTIONS)
        local list = {}
        for _, frame in ipairs(Stub.frames) do
            if not isBase[frame] and frame.__scripts[action] and not SKIP[frame.__name or ""] and Visible(frame) and frame.__enabled ~= false
                and (action ~= "OnKeyDown" or frame.__keyboard) then
                list[#list + 1] = frame
            end
        end
        if #list == 0 then return end
        local frame = Any(list)
        local script = frame.__scripts[action]
        step = action .. " " .. plainText(frame.__name or frame.__text or "")
        if action == "OnClick" then
            if Chance(6) then held = Any({ EEL, 6529, 4594, HAT }) end
            if frame.__kind == "CheckButton" then frame.__checked = not frame.__checked end
            Run("a click", script, frame, Any({ "LeftButton", "LeftButton", "LeftButton", "RightButton" }), false)
        elseif action == "OnMouseWheel" then
            for _ = 1, R(5) do Run(action, script, frame, Any({ 1, -1 })) end
        elseif action == "OnMouseDown" or action == "OnMouseUp" then
            Stub.mouseDown = action == "OnMouseDown"
            Stub.cursor = { R(0, 1600), R(0, 900) }
            Run(action, script, frame, Any({ "LeftButton", "RightButton" }))
        elseif action == "OnValueChanged" then
            local low, high = frame:GetMinMaxValues()
            frame.__value = low + (high - low) * Any({ 0, 1, 0.5, R() })
            Run(action, script, frame, frame.__value, true)
        elseif action == "OnTextChanged" then
            frame.__text = Any(WORDS)
            Run(action, script, frame, true)
        elseif action == "OnEnterPressed" and Chance(2) then
            frame.__text = Any(WORDS)
            Run(action, script, frame)
        elseif action == "OnKeyDown" then
            Run(action, script, frame, Any(KEYS))
        elseif action == "OnReceiveDrag" then
            held = Any({ EEL, 6529, 4594, HAT, 286732 })
            Run(action, script, frame)
        else
            Run(action, script, frame, "LeftButton", false)
        end
    end

    -- Settings as the screens would leave them
    local VALUES = {
        key = { "F", "G", "CTRL-F", "BUTTON4", "SHIFT-1" }, gearKey = { "G", "F", "CTRL-G", "ALT-1" }, lureMode = { "off", "auto", "specific" },
        lureItem = { 6529, 6530, 6532, LURE_HAT }, lureFallback = { true, false }, sound = { true, true, false }, masterVolume = { 0.1, 0.5, 1 },
        splashVolume = { 0.05, 0.3, 1 }, sessionGap = { 1, 5, 30, 120 }, zoneSplit = { true, false }, auctionCut = { true, false },
        priceSource = { "auto", "vendor", "auctionator", "tsm-market", "oribos", "gone" }, panelCatches = { true, false }, panelKit = { true, false },
        panelLocked = { true, false }, lineStrip = { "hidden", "always", "off" }, recent1 = { 0, 100 }, recent2 = { 0, 75 }, recent3 = { 0, 50 }, todayPrices = { true, false },
        gear = { true, true, false }, foodMode = { "off", "auto", "specific" }, foodItem = { 4594, 5476 }, rareQuality = { 0, 2, 3, 4 }, rareGold = { 0, 1, 1000 },
        rareSound = { true, false }, buyLures = { true, false }, buyLureCount = { 1, 20, 200 }, buyLureFloor = { 0, 4, 999999 }, buyLureFloorSilver = { 0, 50, 99 },
        buyAttractors = { true, false }, hideMode = { "off", "all", "all", "parts", "parts" }, hideAuto = { true, true, false }, minimapButton = { true, false },
        minimapAngle = { 0, 359, 180 }, bobberMark = { true, true, false }, bobberMarkSize = { 0.6, 2 }, bobberMarkUp = { 0, 2 }, bobberPulse = { true, false },
        mealCue = { true, false }, chatPlace = { "panel", "window", "off" }, chatReply = { true, false }, chatLines = { 1, 4, 10 }, chatScale = { 0.7, 1.5 },
        updates = { true, false }, accentMode = { "theme", "class", "custom" }, panelScale = { 0.7, 1.5 }, windowScale = { 0.7, 1.5 }, logScale = { 0.7, 1.5 },
        font = { "overpass", "game", "shared:Some Font", "shared:gone" }, theme = { "keepnet", "rounded", "glass", "win95", "forever", "ellesmereui" },
        windowOpacity = { 0.2, 1 }, panelOpacity = { 0.2, 1 }, glassWindow = { 0.2, 1 }, borders = { true, false }, anglersGeneral = { true, false },
    }
    local NAMES = {}
    for name in pairs(VALUES) do NAMES[#NAMES + 1] = name end
    table.sort(NAMES)

    local CHAT_KINDS = { "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_GUILD", "CHAT_MSG_PARTY", "CHAT_MSG_SAY", "CHAT_MSG_RAID_WARNING" }
    local ZONES = { "Tanaris", "Tanaris", "Stranglethorn Vale", "The Barrens", "Zone %s [x]", "" }
    local EVENTS = { "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "LOOT_SLOT_CLEARED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "BAG_UPDATE_DELAYED",
        "PLAYER_EQUIPMENT_CHANGED", "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP", "MERCHANT_SHOW", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE",
        "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_SKILL", "SKILL_LINES_CHANGED", "UI_ERROR_MESSAGE", "LOOT_BIND_CONFIRM", "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED",
        "NAME_PLATE_UNIT_REMOVED", "UNIT_INVENTORY_CHANGED", "PLAYER_STARTED_MOVING", "PLAYER_DEAD", "TRADE_SHOW", "PLAYER_ENTERING_WORLD", "ADDON_LOADED" }

    local STEPS = {
        { 14, "cast", Cast },
        { 14, "the line in", function()
            if not Stub.channel then return end
            local key = ns.settings.key
            if plainType(key) == "string" and Stub.binding(key) and not Chance(3) then Cast() else Stub.reel() end
        end },
        { 8, "a while of fishing", function()
            if Stub.dead then return end
            if Stub.lockdown then Stub.lockdown = false; Event("PLAYER_REGEN_ENABLED") end
            CloseLoot()
            LineIn()
            if not ns.Core.HasPole() then Wear(16, POLE); Advance(0.5) end
            for _ = 1, R(1, 6) do
                local tries = 0
                while not Stub.channel and tries < 15 do Cast(); Advance(Any({ 1, 3, 12 })); tries = tries + 1 end
                Rule(Stub.channel or spoilt, "the fishing key never casts", plainText(ns.settings.key))
                if not Stub.channel then return end
                Advance(R(1, 12))
                Stub.reel()
                if window then Advance(0.3); for slot = 1, #window.drops do Take(slot) end; CloseLoot() end
                Advance(Any({ 0.1, 1.5, 4 }))
            end
        end },
        { 3, "a session to delete", function()
            Run(step, ns.UI.Show, "history")
            local rows = {}
            for _, frame in ipairs(Stub.frames) do
                if not isBase[frame] and frame.__scripts.OnDoubleClick and frame.__scripts.OnClick and Visible(frame) then rows[#rows + 1] = frame end
            end
            if #rows == 0 then return end
            local row = Any(rows)
            Run(step, row.__scripts.OnClick, row, "LeftButton", false)
            for _, frame in ipairs({ unpack(Stub.frames) }) do
                if not isBase[frame] and Visible(frame) and frame.__scripts.OnClick and (frame.__text == "Delete" or frame.label and frame.label.__text == "Delete") then
                    Run(step, frame.__scripts.OnClick, frame, "LeftButton", false)
                end
            end
        end },
        { 3, "the line in, empty", function() if Stub.channel then LineIn(); Advance(Any({ 0, 0.2, 1.2 })) end end },
        { 5, "loot taken", function() if window and #window.drops > 0 then Take(R(#window.drops)) end end },
        { 5, "loot closed", CloseLoot },
        { 10, "time", function() Advance(Any({ 0.1, 0.4, 1.1, 3, 20, 130 })) end },
        { 1, "a long break", function() Advance(Any({ 700, 2000, 8000 })) end },
        { 1, "the clock moved", function() Stub.epoch = Stub.epoch + Any({ -7200, -3600, 3600, 86400, 30 * 86400, -40 }) end },
        { 3, "another zone", function()
            Stub.zone, Stub.subzone = Any(ZONES), Any({ "", "A Pond" })
            if Chance(15) then Stub.zone = Secret("string") end
            if Chance(15) then Stub.zone = nil end
            if Chance(3) then Event("PLAYER_ENTERING_WORLD", false, false) end
        end },
        { 6, "pole on", function() Wear(16, Chance(4) and STRONG_POLE or POLE); Advance(0.5) end },
        { 3, "pole off", function() Wear(16, Any({ SWORD, DAGGER })); Advance(Any({ 0, 0.5, 2 })) end },
        { 5, "gear key", function()
            local key = ns.settings.gearKey
            if plainType(key) ~= "string" or not Stub.binding(key) or Stub.dead then return end
            local on = ns.Core.HasPole()
            local main, off = Stub.mainHand, Stub.equipped[17]
            Advance(0.6)
            local did = Stub.press(key)
            Advance(Any({ 0.5, 2 }))
            if did ~= "equip" or key == ns.settings.key then return end
            if not on and ns.Core.HasPole() then
                me.hands = { main = main, off = off }
            elseif on and me.hands and not ns.Core.HasPole() then
                Rule(Stub.mainHand == me.hands.main, "the gear key gives back another weapon", plainText(Stub.mainHand) .. " for " .. plainText(me.hands.main))
                if me.hands.off and (Stub.bags[me.hands.off] or 0) > 0 then
                    Rule(Stub.equipped[17] == me.hands.off, "the gear key leaves the other hand empty")
                end
                me.hands = nil
            end
        end },
        { 4, "clothes changed by hand", function()
            local id = Any({ HAT, HELM, GLOVES, FISHING_GLOVES, BOOTS, LURE_HAT })
            local slot = SLOT_OF[I[id][8].equipLoc]
            Wear(slot, (not Chance(6)) and id or nil)
            Advance(Any({ 0, 0.5 }))
        end },
        { 5, "combat", function()
            if Stub.lockdown then
                Stub.lockdown = false
                Event("PLAYER_REGEN_ENABLED")
            else
                Event("PLAYER_REGEN_DISABLED")
                Stub.lockdown = true
            end
        end },
        { 2, "dead or alive", function()
            Stub.dead = not Stub.dead
            if Stub.dead then
                LineIn()
                Event("PLAYER_DEAD")
                if Stub.lockdown then Stub.lockdown = false; Event("PLAYER_REGEN_ENABLED") end
            else
                Event("PLAYER_ALIVE")
                Event("PLAYER_UNGHOST")
            end
        end },
        { 5, "a setting", function()
            local name = Any(NAMES)
            local value = Any(VALUES[name])
            step = "setting " .. name .. " " .. plainText(value)
            if name == "lureMode" then Run(step, ns.Lures.SetMode, value) return end
            ns.settings[name] = value
            if name == "theme" or name == "font" then Run(step, ns.Widgets.ApplyTheme) end
            ns.Fire("SETTINGS")
        end },
        { 2, "gear chosen", function()
            Advance(0.2) -- (nobody clicks as fast as the server answers)
            Run(step, ns.Gear.Choose, Any({ 1, 8, 10 }), Any({ HAT, BOOTS, FISHING_GLOVES, HELM, false, false }) or nil)
        end },
        { 2, "gear left alone", function() Advance(0.2); Run(step, ns.Gear.Choose, Any({ 1, 8, 10 }), Chance(2) and nil or false) end },
        { 6, "slash", function()
            local word = Any({ "", "", "new", "new", "panel", "ui", "ui", "demo", "reset", "sound", "minimap", "bobber", "help", "NEW", " ui x", "%s", "x|", ("a"):rep(300) })
            step = "/kn " .. word:sub(1, 10)
            local volumes = {}
            for name in pairs(own) do volumes[name] = Stub.cvars[name] end
            Run(step, SlashCmdList.KEEPNET, word)
            -- ("/kn sound" sets a silenced volume to the game's default because the player asks for it)
            if word == "sound" and not KeepnetDB.soundBackup then
                for name in pairs(own) do if Stub.cvars[name] ~= volumes[name] then own[name] = Stub.cvars[name] end end
            end
        end },
        { 1, "slash with nothing", function() Run(step, SlashCmdList.KEEPNET, nil) end },
        { 7, "a tab", function() Run(step, ns.UI.Show, Any(ns.UI.TabKeys())) end },
        { 40, "poke", Poke },
        { 4, "a question answered", function()
            local which = next(popups)
            if not which then return end
            local popup, dialog = popups[which], StaticPopupDialogs[which]
            popups[which] = nil
            if Chance(3) then
                if dialog.OnCancel then Run(step, dialog.OnCancel, nil, popup.data) end
                return
            end
            if which == "KEEPNET_DELETE_SESSION" and not popup.demo then
                local id = plainType(popup.data) == "table" and popup.data.id or popup.data
                if not ns.Demo.IsOn() then
                    truth[id] = nil
                    if window and window.id == id then window.id = nil end
                    opened.sure = false
                end
            end
            Run(step, dialog.OnAccept, nil, popup.data)
        end },
        { 2, "a colour", function()
            local info = ColorPickerFrame.info
            if not info then return end
            ColorPickerFrame.picked = { R(), R(), R() }
            local fn = Any({ "swatchFunc", "cancelFunc", "opacityFunc" })
            if info[fn] then Run(step, info[fn], info.previousValues or { r = 1, g = 1, b = 1 }) end
        end },
        { 3, "game options", function()
            local name = Any({ "Sound_MusicVolume", "Sound_EnableMusic", "Sound_MasterVolume", "Sound_SFXVolume", "Sound_EnableAmbience", "SoftTargetInteract", "SoftTargetIconGameObject" })
            local value = name:find("Volume") and Any({ "0", "0.35", "1", "0.40000000596046" }) or Any({ "0", "1" })
            Stub.newFrame()
            if KeepnetDB.soundBackup or KeepnetDB.soundCheck or KeepnetDB.interactBackup then muddled[name] = true end
            Stub.cvars[name], own[name] = value, value
        end },
        { 4, "chat", function()
            local kind = Any(CHAT_KINDS)
            local text = Any({ "hello", "|cffff0000red|r", "%s %d", "", Secret("string") })
            local who = Any({ "Torvak-Realm", "Al", "", Secret("string"), "x%-y" })
            Event(kind, text, who, "", "", "", "", 0, 0, "", 0, 5, Any({ "Player-1-0001", "", Secret("string") }), Any({ 7, 0, Secret("number") }))
        end },
        { 2, "version news", function()
            local version = Any({ "1.2.46", "1.3.0", "2.0.0", "9.9.9", "1.0.0", "x", "1.2.3.4", "99.99.99", ns.VERSION })
            Event("CHAT_MSG_ADDON", Any({ "Keepnet", "Keepnet", "Other", Secret("string") }), "V1 " .. version .. " " .. Any({ "ab12", "zz" }), Any({ "CHANNEL", "GUILD", "PARTY", "SAY" }),
                Any({ "A-R", "B-R", "C-R", "D" .. R(500), "" }))
        end },
        { 2, "group and guild", function()
            Stub.group, Stub.guild, Stub.raid, Stub.chatLocked = Chance(2), Chance(2), Chance(3), Chance(4)
            Event("GROUP_ROSTER_UPDATE")
        end },
        { 3, "a skill point", function()
            Stub.skill = { Stub.skill[1] + Any({ 0, 1, 1, 5 }), 300, Any({ 0, 5, 105 }) }
            Event("CHAT_MSG_SKILL", Any({ "Your skill in Fishing has increased to " .. Stub.skill[1] .. ".", "x", Secret("string") }))
            Event("SKILL_LINES_CHANGED")
        end },
        { 2, "the lure ran out", function() Stub.enchantUntil = nil end },
        { 1, "the lure won't go on", function() Stub.lureFails = not Stub.lureFails; Stub.useFails = Chance(3) end },
        { 3, "a dialog or an error", function()
            Event(Any({ "PLAYER_STARTED_MOVING", "PLAYER_STARTED_MOVING", "PARTY_INVITE_REQUEST", "TRADE_SHOW", "READY_CHECK" }))
            Event("UI_ERROR_MESSAGE", 1, Any({ "Inventory is full.", Secret("string"), 5 }))
        end },
        { 2, "the player's own hide key", function()
            if Stub.lockdown then return end
            if UIParent.__shown then
                SetUIVisibility(false)
                Advance(0.1)
                SetUIVisibility(true)
            else
                SetUIVisibility(true)
            end
        end },
        { 2, "another addon's frame", function()
            if ns.HideUI.IsActive() then
                -- A frame made while everything is hidden
                local frame = CreateFrame("Frame", nil, UIParent)
                isBase[frame] = true
                return
            end
            local frame = Any(FADED)
            if frame == UIParent then return end
            local look = looks[frame]
            look.alpha, look.ignore = Any({ 1, 1, 0.6, 0 }), Chance(4)
            frame.__alpha, frame.__ignoreAlpha = look.alpha, look.ignore
            if Chance(3) and frame ~= FuzzTimer then look.shown = not look.shown; frame.__shown = look.shown end
        end },
        { 2, "a frame picked", function()
            local which = Any({ "hideFrames", "keepFrames" })
            if Chance(4) then Run(step, ns.HideUI.ClearPicked, which) return end
            Run(step, ns.HideUI.AddPicked, Any({ "FuzzBar", "FuzzTimer", "OtherAddonBar", "SuiteBar", "PlayerFrame", "NoSuchFrame", "UIParent", "Minimap", "FuzzNested" }), which)
        end },
        { 1, "picking with the mouse", function()
            Stub.mouseFocus = Any({ OtherAddonBarButton1, SuiteBarButton3, UIParent, WorldFrame, FuzzTimer })
            Run(step, ns.HideUI.StartPicking, nil, Any({ "hideFrames", "keepFrames" }))
        end },
        { 2, "items told late", function()
            local id = Any(FISH)
            if late[id] then late[id] = nil; Event("GET_ITEM_INFO_RECEIVED", id, true) else late[id] = true end
        end },
        { 2, "prices", function() Stub.auction[Any(FISH)] = Any(PRICES); Stub.auctionAge[Any(FISH)] = Any({ 0, 3, 21 }) end },
        { 3, "a vendor", function()
            local list = {}
            for i = 1, R(0, 5) do
                list[i] = { id = Any({ 6529, 6530, 6532, 6533, 6811, 7307, EEL }), price = Any({ 1, 100, 2500, 0 }), available = Any({ nil, 3, 1 }), batch = Any({ nil, 1, 5 }),
                    maxStack = Any({ nil, 1, 20 }), extended = Chance(8) }
                if list[i].available then list[i].available = list[i].available * (list[i].batch or 1) end
            end
            for _, id in ipairs({ 6533, 6811, 7307 }) do I[id] = I[id] or { "Lure " .. id, 1, 5, 0, 8, 0 } end
            local money, settings, had = Stub.money, ns.settings, Copy(Stub.bags)
            local floor = (settings.buyLureFloor or 0) * 10000 + (settings.buyLureFloorSilver or 0) * 100
            local buying = settings.buyLures or settings.buyAttractors
            Stub.slowDelivery = Chance(3)
            Stub.openMerchant(list)
            if Stub.slowDelivery then
                if Chance(2) then Event("MERCHANT_SHOW") end
                Stub.deliver()
            end
            if spoilt then return end
            Rule(buying or Stub.money == money, "money spent with buying off")
            Rule(Stub.money == money or Stub.money >= floor, "money spent below what is kept", Stub.money .. " " .. floor)
            for _, entry in ipairs(list) do
                if entry.id ~= 6533 and (Stub.bags[entry.id] or 0) > (had[entry.id] or 0) then
                    Rule(Stub.bags[entry.id] < math.max(1, settings.buyLureCount or 20) + 5, "more lures bought than wanted", Stub.bags[entry.id])
                end
            end
        end },
        { 5, "a catch opened", function()
            if window or Stub.loot then return end
            local list = {}
            for _, id in ipairs({ CLAM, TRUNK, CHEST, 7973 }) do if (Stub.bags[id] or 0) > 0 then list[#list + 1] = id end end
            if #list == 0 then return end
            local id = Any(list)
            local contents = {}
            for slot = 1, R(1, 4) do contents[slot] = Chance(4) and { money = R(1, 9999) } or { id = Any({ 5503, 5498, 3860, 4338, 8350 }), count = Any({ nil, 1, 3 }) } end
            Stub.lateSource, Stub.noLootSource, Stub.guidSilent, Stub.repeatLoot, Stub.staleBags = Chance(5), Chance(12), Chance(12), Chance(3), Chance(6)
            -- (when the game doesn't say which catch a window is from, or the bags change late, Keepnet can miss some)
            if Stub.noLootSource or Stub.guidSilent or Stub.staleBags then opened.sure = false end
            -- (neither which item this is, nor that it is one that opens, or it stays in the bags for seconds: nobody can tell it from the catch before it)
            if (Stub.noLootSource or Stub.guidSilent or not C_Item.GetItemLinkByGUID) and (late[id] or id == 7973 or Stub.staleBags) then opened.blind = true end -- (7973 has no "right click to open" here)
            local caught, counting = 0, not ns.Demo.IsOn()
            for _, session in ipairs(Sessions()) do
                if session.char == ns.Core.Character() and session.items[id] then caught = caught + session.items[id].count - (session.items[id].opened or 0) end
            end
            -- (sample sessions turned on just after a catch was closed half full: opening the rest isn't watched)
            if not counting and Stub.now - opened.at < 17 then opened.blind = true end
            opened.at = Stub.now
            local loot = Stub.open(id, contents)
            local all = not Chance(4)
            for slot, drop in ipairs(contents) do
                if all or Chance(2) then
                    loot.take(slot)
                    if counting and caught > 0 then
                        if drop.money then opened.money = opened.money + drop.money else opened.out[drop.id] = (opened.out[drop.id] or 0) + (drop.count or 1) end
                    end
                end
                if Chance(5) then Advance(0.3) end
            end
            if loot.closed then opened.gone[id] = (opened.gone[id] or 0) + 1 end
            loot.close()
            if Chance(2) then Advance(Any({ 0.2, 0.6 })) end
            if Stub.staleBags then Advance(Any({ 0.1, 1, 3 })); Stub.flushBags(); Stub.staleBags = false end
        end },
        { 2, "a corpse looted", function()
            if window or Stub.loot then return end
            Advance(0.6) -- (coins of a catch opened a moment ago are still being told from others)
            Stub.loot, Stub.fishingLoot, Stub.lootSource = { { id = EEL, count = 3 }, { money = 50 } }, false, "Creature-0-1-1-1-99-0"
            Event("LOOT_READY", true); Event("LOOT_OPENED", true)
            Event("LOOT_SLOT_CLEARED", 1); Stub.money = Stub.money + 50
            Stub.loot = nil
            Event("LOOT_CLOSED")
        end },
        { 2, "buffs come and go", function()
            if Chance(2) then Stub.addAura(Any({ 5004, 77, 1321323 }), Any({ "Well Fed", "Odd %s", "" }), Any({ 1, 60, 900 }), Any({ "Fishing skill increased by 12.", "x", "" }))
            else Stub.removeAura(Any({ 5004, 77 })) end
        end },
        { 1, "buffs kept secret", function()
            Stub.auras[#Stub.auras + 1] = { spellId = Secret("number"), name = Secret("string"), expirationTime = Stub.now + 60, auraInstanceID = 9000 + R(99), text = Secret("string") }
            Event("UNIT_AURA", "player", Secret("table"))
        end },
        { 3, "an event out of the blue", function()
            local event = Any(EVENTS)
            step = "event " .. event
            local function Odd() return Any({ 0, -1, 99, "", "x", false, true, 1e10, Secret("string"), Secret("number"), {} }) end
            if event:find("CHANNEL_ST") then -- somebody's other spell
                Event(event, "player", "guid", Any({ 5, Secret("number") }))
            elseif event == "LOOT_CLOSED" then
                CloseLoot()
                Event(event)
            elseif event:find("^LOOT") and window then
                Event(event, Any({ 99, -1, "x", Secret("number") }))
            elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_DEAD" or event == "MERCHANT_SHOW" then
                Event(event)
            else
                Event(event, Any({ Odd(), Odd(), nil }), Odd(), Odd(), Odd(), Odd())
            end
        end },
        { 3, "/reload", function() Reload("reload") end },
        { 1, "a crash", function() Reload("crash") end },
        { 2, "another character", function() Reload("logout", Any(PEOPLE)) end },
    }
    local total = 0
    for _, entry in ipairs(STEPS) do total = total + entry[1] end

    -- ------------------------------------------------------------------ the rules
    local function Counts(last)
        if spoilt or window or not (last or #Sessions() < 200 or Chance(20)) then return end
        local seen, casts, misses = {}, 0, 0
        for _, session in ipairs(Sessions()) do
            Rule(not seen[session.id], "two sessions with one number", session.id)
            seen[session.id] = true
            local entry = Entry(session)
            Rule(session.catches == entry.catches, "a session's catches are wrong", session.catches .. " for " .. entry.catches)
            Rule(session.unknown == entry.unknown, "a session's hidden catches are wrong", session.unknown .. " for " .. entry.unknown)
            Rule(session.casts >= session.catches + session.misses, "fewer casts than catches and misses")
            Rule(session.casts > 0, "an empty session is kept")
            Rule(session.active >= 0, "a session's time is wrong", session.active)
            misses = misses + session.misses
            for id, count in pairs(entry.items) do
                local item = session.items[id]
                Rule((item and item.count or 0) == count, "a session's items are wrong", id .. ": " .. plainText(item and item.count) .. " for " .. count)
            end
            for id, item in pairs(session.items) do
                Rule(entry.items[id] ~= nil, "an item in a session that wasn't caught there", id)
                Rule(item.count > 0 and (item.opened or 0) <= item.count, "more of a catch opened than caught", id)
            end
            local rows, value, unpriced = ns.Core.Rows(session)
            local sum = 0
            for _, row in ipairs(rows) do sum = sum + (row.total or 0) end
            Rule(math.abs(sum - value) <= math.abs(value) * 1e-9, "a session's gold isn't the sum of its rows", sum .. " for " .. value)
            local stored = ns.Core.Value(session)
            Rule(plainType(stored) == "number" and stored == stored and stored >= 0, "a session's gold is odd", stored)
        end
        for id, entry in pairs(truth) do
            -- (a session whose only cast was thrown again elsewhere is not kept)
            if not seen[id] and entry.catches == 0 then truth[id] = nil else Rule(seen[id], "a session is gone from the saved data", id) end
        end
        Rule(misses <= empties, "a catch counted as a miss too", misses .. " misses, " .. empties .. " empty lines")
        -- What came out of opened catches
        local out, money, gone = {}, 0, {}
        for _, session in ipairs(Sessions()) do
            for id, item in pairs(session.opened or {}) do out[id] = (out[id] or 0) + item.count end
            for id, item in pairs(session.items) do gone[id] = (gone[id] or 0) + (item.opened or 0) end
            money = money + (session.money or 0)
        end
        for id, count in pairs(out) do Rule(opened.blind or count <= (opened.out[id] or 0), "more counted than came out of a catch", id .. ": " .. count .. " for " .. plainText(opened.out[id])) end
        for id, count in pairs(gone) do Rule(opened.blind or count <= (opened.gone[id] or 0), "a catch counted as opened that wasn't", id .. ": " .. count) end
        Rule(opened.blind or money <= opened.money, "more coins counted than came out", money .. " for " .. opened.money)
        if opened.sure and Stub.now - opened.at > 17 then
            for id, count in pairs(opened.out) do Rule(out[id] == count, "what came out of a catch isn't counted", id .. ": " .. plainText(out[id]) .. " for " .. count) end
            Rule(money == opened.money, "coins out of a catch aren't counted", money .. " for " .. opened.money)
        end
        -- The lists on the screens add up to the sessions
        if not ns.Demo.IsOn() then
            local gold, all = 0, 0
            for _, session in ipairs(Sessions()) do all = all + ns.Core.Value(session) end
            for _, row in ipairs(ns.Sessions.Zones(ns.Core.Value)) do gold = gold + row.value end
            if steadyPrices then Rule(math.abs(gold - all) <= all * 1e-9, "the zones' gold isn't the sessions' gold", gold .. " for " .. all) end
            local eels, caught = 0, 0
            for _, row in ipairs(ns.Sessions.FindCatches("stonescale")) do eels = eels + row.count end
            for _, session in ipairs(Sessions()) do caught = caught + (session.items[EEL] and session.items[EEL].count or 0) end
            Rule(eels == caught, "the search finds another number than was caught", eels .. " for " .. caught)
        end
    end

    -- Everything Keepnet borrowed is the player's again once it has no use for it
    local function GivenBack()
        local calm = not Stub.lockdown and not ns.inCombat
        if ns.fishing then modeOffAt = Stub.now end
        if Stub.channel or ns.Fishing.LineOut() then lineInAt = Stub.now end
        if not calm then calmAt = Stub.now end
        if ns.fishing and ns.settings.gear or Stub.dead then gearAt = Stub.now end
        -- (hidden by the player's own button or command with no pole on)
        if not ns.HideUI.IsActive() then askedFor = false elseif not wasHidden and not ns.fishing then askedFor = true end
        wasHidden = ns.HideUI.IsActive()
        if spoilt then return end
        local quiet = Stub.now - calmAt > 1.6
        if quiet and Stub.now - lineInAt > 0.1 then
            for name, value in pairs(own) do
                if name:find("SoftTarget") then
                    Rule(Stub.cvars[name] == value or muddled[name], "a target setting is not put back: " .. name, plainText(Stub.cvars[name]) .. " for " .. value)
                end
            end
            Rule(muddled.SoftTargetInteract or muddled.SoftTargetIconGameObject or not KeepnetDB.interactBackup, "a copy of the target settings is left behind")
        end
        if quiet and Stub.now - modeOffAt > 1.6 then
            for name, value in pairs(own) do
                if name:find("^Sound_") then
                    Rule(Stub.cvars[name] == value or muddled[name], "a sound setting is not put back: " .. name, plainText(Stub.cvars[name]) .. " for " .. value)
                end
            end
            Rule(not KeepnetDB.soundBackup, "a copy of the sound settings is left behind")
            Rule(not ns.HideUI.IsActive() or askedFor, "the interface is still hidden with the pole off")
            for owner, keys in pairs(Stub.bindings) do
                for key, bound in pairs(keys) do
                    Rule(bound.button == "KeepnetGearButton", "a key is still taken with the pole off: " .. plainText(bound.button or bound.command), key)
                end
            end
            for name in pairs(muddled) do
                if not (KeepnetDB.soundBackup or KeepnetDB.soundCheck or KeepnetDB.interactBackup) then own[name], muddled[name] = Stub.cvars[name], nil end
            end
        end
        if quiet and not Stub.dead and Stub.now - gearAt > 1.6 and ns.fishing ~= nil then
            for slot, id in pairs(me.own) do
                if id and Stub.equipped[slot] ~= id and (Stub.bags[id] or 0) > 0 then
                    Rule(false, "the player's own clothes don't come back" .. (ns.fishing and " with fishing gear turned off" or ""), "slot " .. slot .. ": " .. plainText(Stub.equipped[slot]) .. " for " .. id)
                    me.own[slot] = Stub.equipped[slot] or false
                elseif not id then
                    me.own[slot] = Stub.equipped[slot] or false
                end
            end
        end
        if not ns.HideUI.IsActive() then
            for _, frame in ipairs(base) do
                if frame ~= FuzzForbidden and looks[frame] then
                    local look, name = looks[frame], plainText(frame.__name)
                    Rule((frame.__alpha or 1) == look.alpha, "a frame is not given its opacity back: " .. name, plainText(frame.__alpha) .. " for " .. look.alpha)
                    Rule((frame.__ignoreAlpha or false) == look.ignore, "a frame still ignores the interface's opacity: " .. name)
                    Rule(frame.__shown == look.shown, "a frame is not shown again: " .. name, plainText(frame.__shown))
                end
            end
        end
    end

    local function Bounds()
        if plainType(KeepnetDB.log) == "table" then
            Rule(#KeepnetDB.log <= 3000, "the log grows without end", #KeepnetDB.log)
            for i = #KeepnetDB.log, math.max(1, #KeepnetDB.log - 20), -1 do
                Rule(plainType(KeepnetDB.log[i]) == "string" and #KeepnetDB.log[i] < 4000 or spoilt, "a log line that is no line", plainType(KeepnetDB.log[i]) .. " " .. #plainText(KeepnetDB.log[i]))
            end
        end
        local timers = 0
        for _, timer in ipairs(Stub.timers) do if not timer.cancelled then timers = timers + 1 end end
        Rule(timers < 150, "timers pile up", timers)
        Rule(#Stub.frames < 9000, "frames pile up", #Stub.frames)
        for i = errorsSeen + 1, #Stub.errors do
            Rule(false, "told to the error handler: " .. plainText(Stub.errors[i]):sub(1, 140))
        end
        errorsSeen = #Stub.errors
    end

    -- ------------------------------------------------------------------ the run
    if Chance(5) then Stub.classic(Any({ "era", "tbc", "wrath", "mists" })) end
    if not C_Item.GetItemLinkByGUID then opened.sure = false end
    if Chance(12) then -- saved by a version from before 1.0.0
        KeepnetDB = { settings = { key = "F", gearChoice = { [1] = HAT } }, nextId = 3, currentId = 2, panel = { point = "CENTER", x = 1, y = 2 }, sessions = {
            { id = 1, char = me.name .. (Stub.realm ~= "" and "-" .. Stub.realm or ""), zone = "Tanaris", started = 1794000000, ended = 1794000900, last = 1794000900, active = 900,
                casts = 10, catches = 6, misses = 4, unknown = 0, items = { [EEL] = { id = EEL, count = 6, link = Stub.link(EEL) } }, value = 240 },
            { id = 2, char = "Somebody", zone = "Tanaris", started = 1794990000, ended = 1794999000, last = 1794999000, active = 900, casts = 1, catches = 0, misses = 1, unknown = 0, items = {} },
        } }
        empties = 5
        Resync()
    elseif Chance(15) then -- years of fishing
        KeepnetDB = { sessions = {}, nextId = 1501 }
        for id = 1, 1500 do
            local items = {}
            for _ = 1, 12 do local fish = Any(FISH); items[fish] = { id = fish, count = R(40), name = I[fish][1] } end
            KeepnetDB.sessions[id] = { id = id, char = Any(PEOPLE).guid, zone = Any({ "Tanaris", "Azshara", "Ashenvale" }), started = 1790000000 + id * 3000, ended = 1790002000 + id * 3000,
                last = 1790002000 + id * 3000, active = 1500, casts = 100, catches = 80, misses = 20, unknown = 0, items = items, value = R(90000), unpriced = 0 }
        end
        empties = 1500 * 20
        Resync()
    end
    trail[1] = "loading"
    Reload("first")
    for i = 1, steps do
        local pick = R(total)
        local entry
        for _, candidate in ipairs(STEPS) do
            pick = pick - candidate[1]
            if pick <= 0 then entry = candidate break end
        end
        step = entry[2]
        trail[#trail + 1] = step
        F.steps, F.done[entry[2]] = F.steps + 1, (F.done[entry[2]] or 0) + 1
        Run(step, entry[3])
        trail[#trail] = step
        if Stub.reloads > 0 then Stub.reloads = 0; trail[#trail + 1] = "/reload"; Reload("reload") end
        if seed % 4 == 0 and Chance(25) and KeepnetDB then
            spoilt = true
            Reload("crash")
            trail[#trail + 1] = "spoilt " .. Spoil()
            Reload("crash")
        end
        if F.watch then F.watch(i, step, ns, found) end
        if not ns.db then break end
        Run("the counts", Counts)
        Run("given back", GivenBack)
        Run("bounds", Bounds)
    end

    -- At the end: everything put away, and going round the screens again and again makes nothing new
    trail[#trail + 1] = "the end"
    if ns.db then
        CloseLoot()
        LineIn()
        if Stub.lockdown then Stub.lockdown = false; Event("PLAYER_REGEN_ENABLED") end
        if Stub.dead then Stub.dead = false; Event("PLAYER_UNGHOST") end
        Wear(16, SWORD)
        Advance(20)
        Run("the counts", Counts, true)
        Run("given back", GivenBack)
        local function Round()
            for _, key in ipairs(ns.UI.TabKeys()) do Run("a tab", ns.UI.Show, key); Run("again", ns.UI.Refresh) end
            Advance(1)
            return #Stub.frames
        end
        Round()
        local before = Round()
        for _ = 1, 3 do Round() end
        Rule(#Stub.frames == before, "the screens make new frames each time", before .. " -> " .. #Stub.frames)
        Run("bounds", Bounds)
        Reload("reload")
        Run("the counts", Counts)
    end
    debug.sethook()
    F.heaviest = heaviest
    return table.concat(found, "\1")
end

return F
