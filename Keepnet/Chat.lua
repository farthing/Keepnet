-- Keepnet: the chat the player still wants to see while the game's chat is hidden (1.2.42).
-- The owner: "if someone hides all chat. but maybe wants whispers/blizzard whispers/guild chat
-- to pop up without having the full chat window open". This file hears the channels the
-- player ticked (Chat tab) and keeps their lines; UI\ChatBox.lua shows them, in a window of
-- their own or above the live panel, and can answer them.
--   "CHAT"   a line was added, or the lines were cleared
--
-- Only while Keepnet has the chat hidden (HideUI.ChatHidden) and the pole is on: the lines
-- start empty each time and are dropped when the chat comes back, where the game's own chat
-- has them all. Nothing of the text is written to Keepnet's log.
--
-- In dungeons and boss fights the game hides a message's text, sender and the rest from
-- addons ("secret" values, C_ChatInfo.InChatMessagingLockdown). Such a line says that a
-- message came and that the game hid it. Battle.net names are protected strings: shown as
-- they come, never read.
--
-- The event arguments, class colours by GUID, the reply calls and the secret checks were
-- read in Blizzard's own chat code for this client (wow-ui-source, "forever" branch) and in
-- WIM and Chattynator; written from scratch, see CREDITS.md.
local _, ns = ...
local Util = ns.Util

local Chat = {}
ns.Chat = Chat

local MOST = 50 -- lines kept
-- How long a line shows, and how long it stays once the game's chat is back (the owner, 1.2.42:
-- "each message fades 30s after arriving", "stay a few seconds after ui comes back, 5s"); the
-- last FADE_OUT seconds of either it fades away
local SHOW_SECONDS, STAY_SECONDS, FADE_OUT = 30, 5, 1.5
Chat.SHOW_SECONDS, Chat.STAY_SECONDS = SHOW_SECONDS, STAY_SECONDS
local stayUntil -- while the lines stay after the chat came back: until when

-- The channels on the Chat tab: each one's events, its short tag in a line and how an answer
-- is sent. "in" and "out" are a whisper to or from the player.
Chat.CHANNELS = {
    { key = "whisper", text = "Whispers", on = true,
      events = { CHAT_MSG_WHISPER = "in", CHAT_MSG_WHISPER_INFORM = "out" } },
    { key = "bnet", text = "Battle.net whispers", on = true,
      events = { CHAT_MSG_BN_WHISPER = "in", CHAT_MSG_BN_WHISPER_INFORM = "out" } },
    { key = "guild", text = "Guild", on = true, tag = "G", send = "GUILD",
      events = { CHAT_MSG_GUILD = "said" } },
    { key = "officer", text = "Officer", tag = "O", send = "OFFICER",
      events = { CHAT_MSG_OFFICER = "said" } },
    { key = "party", text = "Party", tag = "P", send = "PARTY",
      events = { CHAT_MSG_PARTY = "said", CHAT_MSG_PARTY_LEADER = "said" } },
    { key = "raid", text = "Raid", tag = "R", send = "RAID",
      events = { CHAT_MSG_RAID = "said", CHAT_MSG_RAID_LEADER = "said", CHAT_MSG_RAID_WARNING = "said" } },
    { key = "instance", text = "Instance group", tag = "I", send = "INSTANCE_CHAT",
      events = { CHAT_MSG_INSTANCE_CHAT = "said", CHAT_MSG_INSTANCE_CHAT_LEADER = "said" } },
    { key = "say", text = "Say and yell", send = "SAY",
      events = { CHAT_MSG_SAY = "said", CHAT_MSG_YELL = "said" } },
}

local byEvent = {}
for _, channel in ipairs(Chat.CHANNELS) do
    for event, way in pairs(channel.events) do
        byEvent[event] = { channel = channel, way = way }
    end
end

-- The defaults of the ticks (Core.lua fills them in)
function Chat.DefaultShow()
    local show = {}
    for _, channel in ipairs(Chat.CHANNELS) do show[channel.key] = channel.on or false end
    return show
end

local lines = {}

-- ---------------------------------------------------------------------------------------------
-- When it listens
-- ---------------------------------------------------------------------------------------------
function Chat.Enabled()
    local settings = ns.settings
    return settings and (settings.chatPlace == "window" or settings.chatPlace == "panel") or false
end

function Chat.Listening()
    return Chat.Enabled() and ns.fishing and ns.HideUI and ns.HideUI.ChatHidden() or false
end

-- The few seconds the lines stay after the game's chat came back
function Chat.Staying()
    return stayUntil ~= nil and GetTime() < stayUntil
end

-- Whether lines are shown at all now: while hidden, and for those few seconds after
function Chat.Showing()
    return Chat.Listening() or Chat.Staying()
end

-- Whether a channel's lines are shown now (HideUI asks, to leave out its own whisper notice)
function Chat.Shows(key)
    return Chat.Listening() and ns.settings.chatShow and ns.settings.chatShow[key] and true or false
end

-- ---------------------------------------------------------------------------------------------
-- A line
-- ---------------------------------------------------------------------------------------------
local function Plain(value)
    return type(value) == "string" and not Util.Hidden(value)
end

-- The game's colour for a kind of chat, as "rrggbb"
local FALLBACK = { WHISPER = "ff80ff", WHISPER_INFORM = "ff80ff", BN_WHISPER = "00faf6", BN_WHISPER_INFORM = "00faf6",
    GUILD = "40ff40", OFFICER = "40c040", PARTY = "aaaaff", PARTY_LEADER = "77c8ff", RAID = "ff7f00",
    RAID_LEADER = "ff4809", RAID_WARNING = "ff4800", INSTANCE_CHAT = "ff7f00", INSTANCE_CHAT_LEADER = "ff4809",
    SAY = "ffffff", YELL = "ff4040", SKILL = "5555ff" }
local function Hex(chatType)
    local info = ChatTypeInfo and ChatTypeInfo[chatType]
    if type(info) == "table" and type(info.r) == "number" then
        return ("%02x%02x%02x"):format(info.r * 255, info.g * 255, info.b * 255)
    end
    return FALLBACK[chatType] or "ffffff"
end
Chat.Hex = Hex -- (the live panel writes skill gains in the game's own colour for them)

-- The sender's name as the game's chat shows it: no realm when it's the player's own, in the
-- colour of the class when the game says it. nil when the game hides it.
local function NameOf(sender, guid)
    if not Plain(sender) then return nil end
    local short = sender
    if Ambiguate then
        local ok, value = pcall(Ambiguate, sender, "none")
        if ok and Plain(value) then short = value end
    else
        short = sender:match("^([^-]+)") or sender
    end
    if Plain(guid) and guid ~= "" and GetPlayerInfoByGUID then
        local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
        local color = ok and Plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if type(color) == "table" and type(color.r) == "number" then
            return ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, short)
        end
    end
    return short
end

-- The words of a line, in the channel's colour, the name in its class colour:
-- "[Name] whispers: ...", "To [Name]: ...", "[G] [Name]: ..."
local function Words(line)
    local c = "|cff" .. line.hex
    local who = line.who and (c .. "[|r" .. line.who .. c .. "]") or (c .. "someone")
    local text = line.text or "(text hidden by the game)"
    if line.way == "in" then
        return who .. c .. " whispers: " .. text .. "|r"
    elseif line.way == "out" then
        return c .. "To " .. who .. c .. ": " .. text .. "|r"
    elseif line.tag then
        return c .. "[" .. line.tag .. "] " .. who .. c .. ": " .. text .. "|r"
    end
    return who .. c .. ": " .. text .. "|r"
end

-- The text a line is shown with
function Chat.Text(line)
    if line.note then return "|cff9d9d9d" .. line.note .. "|r" end
    local ok, words = pcall(Words, line)
    return ok and words or "|cff9d9d9da message (hidden by the game)|r"
end

-- What answering a line sends to, or nil when it can't be answered (the game hid who it was)
function Chat.Answerable(line)
    if line.note then return false end
    if line.channel.key == "bnet" then return line.bnID ~= nil end
    if line.channel.key == "whisper" then return line.name ~= nil end
    return line.channel.send ~= nil
end

-- "Answer Torvak", "Answer in guild"
function Chat.AnswerTitle(line)
    local key = line.channel.key
    if key == "whisper" or key == "bnet" then
        return "To " .. (line.who and ("[" .. line.who .. "|r]") or "them") .. ":"
    end
    return line.channel.text .. ":"
end

local function Add(line)
    line.at = GetTime()
    lines[#lines + 1] = line
    while #lines > MOST do table.remove(lines, 1) end
    ns.Fire("CHAT")
end

-- How visible a line is now, 1 to 0: it fades in its last FADE_OUT seconds, and with all the
-- others at the end of the stay after the chat came back
function Chat.Alpha(line, now)
    if line.sample then return 1 end
    now = now or GetTime()
    local alpha = math.min(1, math.max(0, (SHOW_SECONDS - (now - (line.at or now))) / FADE_OUT))
    if stayUntil then alpha = math.min(alpha, math.max(0, (stayUntil - now) / FADE_OUT)) end
    return alpha
end

-- The newest lines that still show, oldest first; at most `count`
function Chat.Shown(count)
    local now, list = GetTime(), {}
    for i = #lines, 1, -1 do
        if #list >= (count or MOST) then break end
        if Chat.Alpha(lines[i], now) > 0 then table.insert(list, 1, lines[i]) end
    end
    return list
end

-- A line answered after it faded shows again, for as long as a new one
function Chat.Revive(line)
    if not line.sample then line.at = GetTime() end
end

-- The newest lines, oldest first; at most `count`
function Chat.Recent(count)
    local list = {}
    for i = math.max(1, #lines - (count or MOST) + 1), #lines do list[#list + 1] = lines[i] end
    return list
end

-- The line the game's reply keys answer: "REPLY" the newest whisper to you, "REPLY2" (re-whisper)
-- the newest one you sent, or else the newest whisper either way. nil when there is none.
function Chat.ReplyLine(command)
    local function Newest(way)
        for i = #lines, 1, -1 do
            local line = lines[i]
            local key = line.channel and line.channel.key
            if (key == "whisper" or key == "bnet") and (not way or line.way == way) and Chat.Answerable(line) then
                return line
            end
        end
    end
    if command == "REPLY2" then return Newest("out") or Newest() end
    return Newest("in") or Newest()
end

function Chat.Count()
    return #lines
end

function Chat.Clear()
    if #lines == 0 then return end
    lines = {}
    ns.Fire("CHAT")
end

-- Lines to place the window by, when nothing has been said yet (the Chat tab's switch)
local SAMPLE = {
    { key = "whisper", way = "in", who = "Torvak", text = "you still selling those eels?" },
    { key = "whisper", way = "out", who = "Torvak", text = "yes, 40c each" },
    { key = "guild", way = "said", who = "Lorien", text = "anyone up for a run? need one more, bring food" },
}
function Chat.Sample()
    local list = {}
    for _, sample in ipairs(SAMPLE) do
        local channel
        for _, c in ipairs(Chat.CHANNELS) do if c.key == sample.key then channel = c end end
        local chatType = sample.key == "guild" and "GUILD" or (sample.way == "out" and "WHISPER_INFORM" or "WHISPER")
        list[#list + 1] = { channel = channel, way = sample.way, tag = channel.tag, hex = Hex(chatType),
            who = sample.who, text = sample.text, sample = true }
    end
    return list
end

-- ---------------------------------------------------------------------------------------------
-- Answering
-- ---------------------------------------------------------------------------------------------
-- Sends `text` the way the line came. Returns true when the game took it.
function Chat.Send(line, text)
    if type(text) ~= "string" or text:match("^%s*$") or not Chat.Answerable(line) or line.sample then
        return false
    end
    local ok, err
    local key = line.channel.key
    if key == "bnet" then
        local send = (C_BattleNet and C_BattleNet.SendWhisper) or BNSendWhisper
        if send then ok, err = pcall(send, line.bnID, text) end
    else
        local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
        if send then
            if key == "whisper" then
                ok, err = pcall(send, text, "WHISPER", nil, line.name)
            else
                ok, err = pcall(send, text, line.channel.send)
            end
        end
    end
    if not ok then
        ns.Log("Chat: an answer couldn't be sent:", tostring(err))
        Add({ note = "That couldn't be sent (the game refused it)." })
        return false
    end
    -- The game's own reply key answers the same person afterwards
    if key == "whisper" or key == "bnet" then
        local set = (ChatFrameUtil and ChatFrameUtil.SetLastTellTarget) or ChatEdit_SetLastTellTarget
        if set then pcall(set, key == "bnet" and line.sender or line.name, key == "bnet" and "BN_WHISPER" or "WHISPER") end
    end
    return true
end

-- ---------------------------------------------------------------------------------------------
-- Hearing
-- ---------------------------------------------------------------------------------------------
local events = CreateFrame("Frame")
for event in pairs(byEvent) do
    -- (an event name this client doesn't know is an error: skip it)
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, text, sender, ...)
    if not ns.db or not Chat.Listening() then return end
    local found = byEvent[event]
    if not found then return end
    local channel = found.channel
    if not (ns.settings.chatShow and ns.settings.chatShow[channel.key]) then return end
    local guid, bnID = select(10, ...)
    local chatType = event:sub(10)
    local line = { channel = channel, way = found.way, tag = channel.tag, hex = Hex(chatType) }
    line.text = Plain(text) and text or nil
    if channel.key == "bnet" then
        -- A protected name: shown as it is, never looked into
        line.who = Plain(sender) and sender or nil
        line.sender = line.who
        line.bnID = (type(bnID) == "number" and not Util.Hidden(bnID)) and bnID or nil
    else
        line.who = NameOf(sender, guid)
        line.name = Plain(sender) and sender or nil
    end
    Add(line)
end)

-- When the chat comes back the lines stay STAY_SECONDS more, then go (the game's own chat has
-- them); a new hide starts empty; the pole coming off takes them at once
local function EndStay()
    stayUntil = nil
    Chat.Clear()
end
ns.On("HIDEUI", function(hidden)
    if hidden then
        EndStay()
    elseif #lines > 0 and Chat.Enabled() then
        local until_ = GetTime() + STAY_SECONDS
        stayUntil = until_
        C_Timer.After(STAY_SECONDS, function()
            if stayUntil == until_ then EndStay() end
        end)
        ns.Fire("CHAT")
    else
        EndStay()
    end
end)
ns.On("MODE", function(on)
    if not on then EndStay() end
end)
ns.On("SETTINGS", function()
    if not Chat.Showing() then EndStay() end
end)
