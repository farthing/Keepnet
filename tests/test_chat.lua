-- The chat Keepnet shows while the game's chat is hidden (Chat.lua, UI\ChatBox.lua, UI\ChatTab.lua):
-- the channels ticked, above the live panel or in a window of its own, long lines wrapped,
-- answering from it, the game's hidden text in dungeons, and the placeholder to place it by.
local T = {}

local KEY = "F"

-- The arguments of a chat event: text, sender, then nine the chat window doesn't read, the
-- GUID and the Battle.net account
local function Say(event, text, sender, guid, bnID)
    Stub.fire(event, text, sender, "", "", "", "", 0, 0, "", 0, 1, guid, bnID)
end

function T.run(ns)
    local Chat, ChatBox, HideUI = ns.Chat, ns.ChatBox, ns.HideUI
    Stub.login()
    local settings = ns.settings
    -- The player's keys for the game's Reply and Re-whisper
    Stub.gameBindings = { REPLY = { "R" }, REPLY2 = { "SHIFT-R" } }
    settings.lureMode = "off"
    settings.gear = false
    Stub.equip(Stub.POLE)

    local function Strip()
        local _, strip = ChatBox.frames()
        return strip
    end
    local function Window()
        return (ChatBox.frames())
    end
    local function Shown(holder)
        local list = {}
        for _, row in ipairs(holder and holder.rows or {}) do
            if row:IsShown() then list[#list + 1] = row end
        end
        return list
    end
    local function Says(holder, text)
        for _, row in ipairs(Shown(holder)) do
            if tostring(row.label:GetText()):find(text, 1, true) then return row end
        end
    end
    local function PanelSays(text)
        KeepnetPanel:GetScript("OnUpdate")(KeepnetPanel, 1.5)
        for _, frame in ipairs(Stub.frames) do
            if frame.__parent == KeepnetPanel and tostring(frame.__text):find(text, 1, true) then return true end
        end
        return false
    end

    -- ------------------------------------------------------------------- defaults
    eq(settings.chatPlace, "panel", "above the live panel by default")
    eq(settings.chatShow.whisper, true, "whispers ticked")
    eq(settings.chatShow.bnet, true, "Battle.net whispers ticked")
    eq(settings.chatShow.guild, true, "guild ticked")
    eq(settings.chatShow.officer, false, "officer not")
    eq(settings.chatReply, true, "answering on")

    -- With the chat on screen nothing is kept: the game's chat has it
    Say("CHAT_MSG_WHISPER", "hello", "Bob-Realm", "Player-1-0001")
    eq(Chat.Count(), 0, "chat on screen: nothing kept")
    check(not (Strip() and Strip():IsShown()), "and nothing shown")

    -- ----------------------------------------------- hidden: above the live panel
    settings.hideMode = "all"
    ns.Fire("SETTINGS")
    eq(Stub.press(KEY), "cast", "a cast")
    eq(HideUI.ChatHidden(), true, "the interface is hidden, the chat with it")
    Say("CHAT_MSG_WHISPER", "hello", "Bob-Realm", "Player-1-0001")
    eq(Chat.Count(), 1, "a whisper is kept")
    local strip = Strip()
    check(strip and strip:IsShown(), "the strip shows")
    eq(strip:GetParent(), KeepnetPanel, "hanging from the live panel")
    local row = Says(strip, "whispers: hello")
    check(row ~= nil, "with the whisper")
    check(row and row.label:GetText():find("Bob", 1, true) and not row.label:GetText():find("Realm", 1, true),
        "the name without the realm")
    check(row and row.label:GetText():find("|cff3fc6ea", 1, true), "in the class's colour (a mage)")
    check(not PanelSays("Whisper from Bob"), "the panel's own whisper line is left out: the strip has it")

    Say("CHAT_MSG_OFFICER", "secret plans", "Ann-Realm")
    eq(Chat.Count(), 1, "officer isn't ticked: not shown")
    Say("CHAT_MSG_GUILD", "anyone up for a run?", "Ann-Realm")
    check(Says(strip, "[G] ") and Says(strip, "anyone up for a run?"), "guild, tagged")

    -- Long lines wrap
    local long = ("a very long message that goes on "):rep(6)
    Say("CHAT_MSG_GUILD", long, "Ann-Realm")
    local longRow = Says(strip, "goes on a very long")
    check(longRow and longRow:GetHeight() > 24, "a long message wraps over lines, nothing cut off")
    check(longRow and longRow.label:GetText():find(long, 1, true), "every word of it")

    -- At most chatLines
    for i = 1, 5 do Say("CHAT_MSG_GUILD", "line " .. i, "Ann-Realm") end
    eq(#Shown(strip), 4, "four messages at most by default")
    settings.chatLines = 2
    ns.Fire("SETTINGS")
    eq(#Shown(strip), 2, "two when set to two")
    check(Says(strip, "line 5") and Says(strip, "line 4"), "the newest")
    settings.chatLines = 4
    ns.Fire("SETTINGS")

    -- The game hides the text in dungeons and boss fights
    Say("CHAT_MSG_WHISPER", Stub.SECRET, Stub.SECRET, Stub.SECRET)
    local hiddenRow = Says(strip, "(text hidden by the game)")
    check(hiddenRow and hiddenRow.label:GetText():find("someone", 1, true), "a hidden whisper says only that it came")
    eq(Chat.Answerable(hiddenRow.line), false, "and can't be answered")

    -- ------------------------------------------------------------------ answering
    Chat.Clear()
    Say("CHAT_MSG_WHISPER", "you selling eels?", "Bob-Realm", "Player-1-0001")
    row = Says(strip, "you selling eels?")
    row:GetScript("OnClick")(row)
    check(strip.box:IsShown(), "a click opens the answer box")
    check(strip.answerTitle:GetText():find("Bob", 1, true), "saying who it goes to")
    strip.box:SetText("yes, 40c each")
    strip.box:GetScript("OnEnterPressed")(strip.box)
    local sent = Stub.said[#Stub.said]
    eq(sent and sent.kind, "WHISPER", "Enter whispers back")
    eq(sent and sent.target, "Bob-Realm", "to the one who whispered, realm and all")
    eq(sent and sent.text, "yes, 40c each", "what was typed")
    check(not strip.box:IsShown(), "and the box closes")
    Say("CHAT_MSG_WHISPER_INFORM", "yes, 40c each", "Bob-Realm", "Player-1-0001")
    local answer = Says(strip, ": yes, 40c each")
    check(answer and answer.label:GetText():find("To ", 1, true), "the answer shows as the game's chat would")

    -- Escape closes without sending
    local before = #Stub.said
    row:GetScript("OnClick")(row)
    strip.box:SetText("never mind")
    strip.box:GetScript("OnEscapePressed")(strip.box)
    eq(#Stub.said, before, "Escape sends nothing")
    check(not strip.box:IsShown(), "and closes the box")

    -- Battle.net: the protected name is shown as it is, the answer goes to the account
    Say("CHAT_MSG_BN_WHISPER", "dinner in 10", "|Kq7|k", nil, 7)
    row = Says(strip, "dinner in 10")
    check(row and row.label:GetText():find("|Kq7|k", 1, true), "the Battle.net name as the game gives it")
    row:GetScript("OnClick")(row)
    strip.box:SetText("ok")
    strip.box:GetScript("OnEnterPressed")(strip.box)
    sent = Stub.said[#Stub.said]
    eq(sent.kind, "BN_WHISPER", "a Battle.net whisper back")
    eq(sent.target, 7, "to that account")

    -- Guild: into the guild
    row = Says(strip, "line 5") or Says(strip, "[G] ")
    Say("CHAT_MSG_GUILD", "need one more", "Ann-Realm")
    row = Says(strip, "need one more")
    row:GetScript("OnClick")(row)
    strip.box:SetText("me")
    strip.box:GetScript("OnEnterPressed")(strip.box)
    eq(Stub.said[#Stub.said].kind, "GUILD", "a guild line is answered in the guild")

    -- A refused send says so
    Stub.sayFails = true
    row:GetScript("OnClick")(row)
    strip.box:SetText("again")
    strip.box:GetScript("OnEnterPressed")(strip.box)
    check(Says(strip, "couldn't be sent"), "a refused answer says so")
    Stub.sayFails = false

    -- Answering off: a click does nothing
    settings.chatReply = false
    row = Says(strip, "need one more")
    row:GetScript("OnClick")(row)
    check(not strip.box:IsShown(), "answering off: no box")
    settings.chatReply = true

    -- Each line fades 30 s after it came (1.2.42): the older ones go first
    Stub.advance(20)
    Say("CHAT_MSG_GUILD", "still here?", "Ann-Realm")
    local before = #Shown(strip)
    Stub.advance(10.5)
    check(Says(strip, "still here?"), "a line 10 s old still shows")
    check(not Says(strip, "need one more"), "one over 30 s old has faded away")
    check(#Shown(strip) < before, "and the others move up")
    local young = Says(strip, "still here?")
    Stub.advance(19)
    check(young:GetAlpha() < 1 and young:GetAlpha() > 0, "near its 30 s a line fades out")
    Stub.advance(1)
    check(not strip:IsShown(), "every line faded: the strip goes")
    check(Chat.Count() > 0, "the lines are still kept (for the reply keys)")
    -- The reply key answers a whisper that has faded, and shows it again
    Stub.gameBindings = { REPLY = { "R" }, REPLY2 = { "SHIFT-R" } }
    Say("CHAT_MSG_WHISPER", "old news", "Dee-Realm")
    Stub.advance(31)
    check(not strip:IsShown(), "the whisper has faded")
    Stub.press("R")
    check(strip:IsShown(), "the Reply key brings the strip back")
    eq(strip.answering and strip.answering.name, "Dee-Realm", "answering the faded whisper")
    check(Says(strip, "old news"), "which shows again")
    strip.box:GetScript("OnEscapePressed")(strip.box)
    Say("CHAT_MSG_GUILD", "back again", "Ann-Realm")

    -- Chat back: the lines stay 5 s more (1.2.42), fading at the end, then go
    HideUI.Show()
    check(strip:IsShown(), "the chat is back: the lines stay a few seconds")
    check(Says(strip, "back again"), "the newest with them")
    Stub.advance(4)
    check(Says(strip, "back again"):GetAlpha() < 1, "fading towards the end")
    Stub.advance(1.1)
    eq(Chat.Count(), 0, "after 5 s the lines are dropped")
    check(not strip:IsShown(), "and the strip is gone")

    -- --------------------------------------------------------- a window of its own
    settings.chatPlace = "window"
    ns.Fire("SETTINGS")
    Stub.reel(nil)
    Stub.advance(2)
    eq(Stub.press(KEY), "cast", "a cast hides the interface again")
    Say("CHAT_MSG_GUILD", "hi all", "Ann-Realm")
    local window = Window()
    check(window and window:IsShown(), "the window shows")
    eq(window:GetParent(), WorldFrame, "under the world frame while the game's switch hides the interface")
    check(Says(window, "hi all"), "with the line")
    check(not (Strip() and Strip():IsShown()), "and not the strip")
    -- The game's reply keys answer here while the chat is hidden (1.2.42)
    Stub.press("R")
    check(not window.box:IsShown(), "no whisper yet: the reply key opens nothing")
    Say("CHAT_MSG_WHISPER", "got any eels?", "Bea-Realm")
    Stub.press("R")
    check(window.box:IsShown(), "the game's Reply key opens the answer box here")
    eq(window.answering and window.answering.name, "Bea-Realm", "for the newest whisper")
    window.box:GetScript("OnEscapePressed")(window.box)
    Stub.press("SHIFT-R")
    eq(window.answering and window.answering.name, "Bea-Realm", "Re-whisper: nobody whispered yet, so the newest whisper")
    window.box:SetText("yes")
    window.box:GetScript("OnEnterPressed")(window.box)
    Say("CHAT_MSG_WHISPER_INFORM", "yes", "Bea-Realm")
    Say("CHAT_MSG_WHISPER", "hello", "Cal-Realm")
    Stub.press("SHIFT-R")
    eq(window.answering and window.answering.name, "Bea-Realm", "Re-whisper: the one last whispered")
    window.box:GetScript("OnEscapePressed")(window.box)
    Stub.press("R")
    eq(window.answering and window.answering.name, "Cal-Realm", "Reply: the newest whisper to you")
    window.box:GetScript("OnEscapePressed")(window.box)
    window.close:GetScript("OnClick")(window.close)
    eq(Chat.Count(), 0, "its x clears the lines")
    check(not window:IsShown(), "and so closes it until the next")
    HideUI.Show()
    eq(window:GetParent(), UIParent, "back in the interface when that comes back")
    eq(Stub.press("R"), "unbound", "the reply keys are the game's own again")

    -- Everything hidden but something kept: the window stays in the see-through root
    settings.keepParts = { minimap = true }
    Stub.reel(nil)
    Stub.advance(2)
    Stub.press(KEY)
    eq(HideUI.Root(), "faded", "the root is see-through")
    Say("CHAT_MSG_GUILD", "hi again", "Ann-Realm")
    eq(window:GetParent(), UIParent, "the window stays in the interface")
    eq(window:IsIgnoringParentAlpha(), true, "and ignores its alpha, so it can be seen")
    HideUI.Show()

    -- The chat itself kept on screen: nothing to show
    settings.keepParts = { chat = true }
    Stub.reel(nil)
    Stub.advance(2)
    Stub.press(KEY)
    eq(HideUI.ChatHidden(), false, "the chat is kept: not hidden")
    Say("CHAT_MSG_GUILD", "can you see this", "Ann-Realm")
    eq(Chat.Count(), 0, "so nothing is kept twice")
    HideUI.Show()
    settings.keepParts = {}

    -- ------------------------------------------------------------- the placeholder
    ChatBox.SetPreview(true)
    check(window:IsShown(), "the placeholder shows the window with the chat on screen")
    eq(#Shown(window), 3, "three made-up lines")
    row = Shown(window)[1]
    row:GetScript("OnClick")(row)
    check(not window.box:IsShown(), "a made-up line can't be answered")
    -- A drag that starts on a line moves the window (1.2.42: the lines took the mouse)
    local moved, dropped
    local start, stop = window:GetScript("OnDragStart"), window:GetScript("OnDragStop")
    window:SetScript("OnDragStart", function(self) moved = self; start(self) end)
    window:SetScript("OnDragStop", function(self) dropped = self; stop(self) end)
    row:GetScript("OnDragStart")(row)
    row:GetScript("OnDragStop")(row)
    eq(moved, window, "dragging a line moves the window")
    eq(dropped, window, "and lets it go")
    window:SetScript("OnDragStart", start)
    window:SetScript("OnDragStop", stop)
    -- On the strip, a drag moves the live panel it hangs from
    settings.chatPlace = "panel"
    ChatBox.Refresh()
    local _, strip = ChatBox.frames()
    check(strip and strip:IsShown(), "the placeholder on the strip")
    local panel = KeepnetPanel
    local panelStart = panel:GetScript("OnDragStart")
    local panelMoved
    panel:SetScript("OnDragStart", function(self) panelMoved = self; panelStart(self) end)
    strip:GetScript("OnDragStart")(strip)
    eq(panelMoved, panel, "dragging the strip moves the live panel")
    panelMoved = nil
    local stripRow = Shown(strip)[1]
    stripRow:GetScript("OnDragStart")(stripRow)
    eq(panelMoved, panel, "and so does dragging a line on it")
    panel:SetScript("OnDragStart", panelStart)
    panel:GetScript("OnDragStop")(panel)
    settings.chatPlace = "window"
    ChatBox.Refresh()
    -- Size and place are the character's own
    window:GetScript("OnDragStop")(window)
    check(settings.chatPos ~= nil, "a drag keeps its place")
    ChatBox.SetPreview(false)
    check(not window:IsShown(), "placeholder off: gone")
    ChatBox.ResetPosition()
    eq(settings.chatPos, nil, "\"Put the window back\" forgets the place")

    -- ---------------------------------------------------------------------- the tab
    ns.UI.Show("chat")
    ns.UI.Refresh()
    local tab = ns.ChatTab
    check(tab ~= nil, "the Chat tab")
    eq(tab.place.value, "window", "shows where it goes")
    eq(tab.checks.guild:GetChecked(), true, "guild ticked")
    eq(tab.checks.officer:GetChecked(), false, "officer not")
    tab.checks.officer:SetChecked(true)
    tab.checks.officer:GetScript("OnClick")(tab.checks.officer)
    eq(settings.chatShow.officer, true, "a tick turns a channel on")
    tab.preview:SetChecked(true)
    tab.preview:GetScript("OnClick")(tab.preview)
    eq(ChatBox.Previewing(), true, "the placeholder tick shows it")
    tab.preview:SetChecked(false)
    tab.preview:GetScript("OnClick")(tab.preview)
    eq(ChatBox.Previewing(), false, "and takes it away")
    ns.UI.Show("appearance")

    -- Off: nothing, and the old whisper line on the panel is back
    settings.chatPlace = "off"
    ns.Fire("SETTINGS")
    Stub.reel(nil)
    Stub.advance(2)
    Stub.press(KEY)
    Say("CHAT_MSG_WHISPER", "hey", "Bob-Realm")
    eq(Chat.Count(), 0, "off: nothing kept")
    check(PanelSays("Whisper from Bob"), "and the panel says who whispered, as before")
    HideUI.Show()

    for _, err in ipairs(Stub.errors) do
        check(false, "error caught: " .. err)
    end
end

return T
