-- Keepnet: the Chat tab (1.2.42). Where the chat Keepnet shows while the game's chat is hidden
-- goes, which channels it shows, answering from it, and a placeholder to place it by. The
-- owner asked for a tab of its own: "maybe make a whole new tab/scection for chat?"
local _, ns = ...
local W, UI, Chat = ns.Widgets, ns.UI, ns.Chat

local PLACES = {
    { value = "panel", text = "Above the live panel" },
    { value = "window", text = "In a window of its own" },
    { value = "off", text = "Off" },
}

local function Changed()
    ns.Fire("SETTINGS")
end

local function Heading(frame, text, x, y)
    local heading = W.Text(frame, "GameFontNormal", text)
    heading:SetPoint("TOPLEFT", x, y)
    return heading
end

local function Note(frame, text, x, y, width)
    local note = W.Text(frame, "GameFontDisableSmall", text)
    note:SetPoint("TOPLEFT", x, y)
    note:SetWidth(width or 360)
    note:SetJustifyH("LEFT")
    return note
end

local function Build(frame)
    local settings = setmetatable({}, { __index = function(_, key) return ns.settings[key] end,
        __newindex = function(_, key, value) ns.settings[key] = value end })
    local left, right = UI.LEFT, UI.LEFT + 390

    -- ------------------------------------------------------------------ where
    local y = UI.TOP - 2
    Heading(frame, "Chat while the game's chat is hidden", left, y)
    local place = W.Dropdown(frame, 290, function() return PLACES end, function(value)
        settings.chatPlace = value
        Changed()
        UI.Refresh()
    end)
    place:SetPoint("TOPLEFT", left, y - 22)
    Note(frame, "Shows the channels ticked on the right while Keepnet has the chat hidden (Appearance "
        .. "tab), and only then. It starts empty each time and clears when the chat comes back. Long "
        .. "messages wrap. In dungeons and boss fights the game hides the text from addons: such a "
        .. "message only says that it came.", left, y - 52)

    local reply = W.Check(frame, "Click a message, or use the reply key, to answer", function(checked)
        settings.chatReply = checked
        Changed()
    end)
    reply:SetPoint("TOPLEFT", left, y - 120)
    W.Tip(reply, "A click on a message opens a box under it to answer. The game's own Reply and Re-whisper "
        .. "keys (in its key bindings) open that box too while the chat is hidden, for the newest whisper.")
    Note(frame, "A small box opens under the messages: Enter sends, Escape closes.", left + 26, y - 142, 334)

    local countLabel = W.Text(frame, "GameFontHighlightSmall", "Messages shown")
    countLabel:SetPoint("TOPLEFT", left, y - 172)
    local count
    count = W.Slider(frame, 150, 1, 10, 1, function(value)
        count.value:SetText(tostring(value))
        settings.chatLines = value
        Changed()
    end)
    count:SetPoint("TOPLEFT", left + 110, y - 172)

    -- ------------------------------------------------------------------ placing it
    y = y - 210
    Heading(frame, "Placing it", left, y)
    local preview = W.Check(frame, "Show a placeholder to place it", function(checked)
        ns.ChatBox.SetPreview(checked)
    end)
    preview:SetPoint("TOPLEFT", left, y - 22)
    local previewNote = Note(frame, "", left + 26, y - 44, 334)
    local reset = W.Button(frame, "Put the window back", 150, 22, function()
        ns.ChatBox.ResetPosition()
    end)
    reset:SetPoint("TOPLEFT", left, y - 84)

    -- ------------------------------------------------------------------ channels
    local ry = UI.TOP - 2
    Heading(frame, "Channels", right, ry)
    local checks = {}
    for i, channel in ipairs(Chat.CHANNELS) do
        local check = W.Check(frame, channel.text, function(checked)
            settings.chatShow[channel.key] = checked
            Changed()
        end)
        check:SetPoint("TOPLEFT", right + ((i - 1) % 2) * 180, ry - 24 - math.floor((i - 1) / 2) * 24)
        checks[channel.key] = check
    end
    Note(frame, "Your own whispers back show too. Answering goes the way the message came: to the "
        .. "person, or into the guild, party or raid.", right, ry - 24 - math.ceil(#Chat.CHANNELS / 2) * 24 - 6)

    ns.ChatTab = { place = place, reply = reply, count = count, preview = preview, checks = checks } -- (for the tests)

    return function()
        for _, option in ipairs(PLACES) do
            if option.value == (settings.chatPlace or "off") then place:Set(option.value, option.text) end
        end
        reply:SetChecked(settings.chatReply ~= false)
        local lines = tonumber(settings.chatLines) or 4
        count:Set(lines)
        count.value:SetText(tostring(lines))
        preview:SetChecked(ns.ChatBox.Previewing())
        if settings.chatPlace == "panel" then
            previewNote:SetText("Three made-up messages show above the live panel (it shows while a pole is on). "
                .. "Move the panel to move them.")
        elseif settings.chatPlace == "window" then
            previewNote:SetText("Three made-up messages show in the window. Drag it with the left button, "
                .. "size it with the right. Its x or this tick takes it away.")
        else
            previewNote:SetText("Pick where it goes first.")
        end
        reset:SetShown(settings.chatPlace == "window")
        for _, channel in ipairs(Chat.CHANNELS) do
            checks[channel.key]:SetChecked(settings.chatShow and settings.chatShow[channel.key] and true or false)
        end
    end
end

UI.AddTab("chat", "Chat", Build)
