-- Keepnet: the Settings tab: how Keepnet works. The keys, gold prices, sessions and new
-- versions. (Until 1.2.42 it held the lures, the fishing sound, the minimap button and the bobber
-- mark too: they went to the Tackle, Sound, Look and Screen tabs.)
local _, ns = ...
local Util, Prices, W, UI = ns.Util, ns.Prices, ns.Widgets, ns.UI

-- The keys that are held with another key: which of the four a key is ("LCTRL" and "RCTRL"
-- are both CTRL), or nil for an ordinary key. The order is the one the game writes a
-- combination in: ALT-CTRL-SHIFT-META-key.
local MODIFIERS = { "ALT", "CTRL", "SHIFT", "META" }

local function ModifierOf(key)
    if type(key) ~= "string" then return nil end
    for _, name in ipairs(MODIFIERS) do
        if key == name or key == "L" .. name or key == "R" .. name then return name end
    end
end

-- What the game itself says is held, where it says (it may keep the answer to itself)
local HELD_NOW = { ALT = "IsAltKeyDown", CTRL = "IsControlKeyDown", SHIFT = "IsShiftKeyDown", META = "IsMetaKeyDown" }

local function GameSaysHeld(name)
    local ask = _G[HELD_NOW[name]]
    if type(ask) ~= "function" then return false end
    local ok, held = pcall(ask)
    return ok and not Util.Hidden(held) and held and true or false
end

local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function Changed()
    ns.Fire("SETTINGS")
end

local function Heading(frame, text, x, y)
    local heading = W.Text(frame, "GameFontNormal", text)
    heading:SetPoint("TOPLEFT", x, y)
    return heading
end

local function Build(frame)
    local settings = ns.settings
    local left, right = UI.LEFT, UI.LEFT + 390
    local y = UI.TOP - 2

    -- ------------------------------------------------------------------ the keys
    -- A button that takes a key or a combination of keys: click it, hold any of Alt, Ctrl,
    -- Shift (and the Windows key) and press a key, or a side button of the mouse. The
    -- combination shows on the button as it is held ("CTRL-SHIFT-..."), and is taken when the
    -- last key, the one that isn't one of those four, goes down: "CTRL-F", "ALT-CTRL-SHIFT-F".
    -- Which of the four are held is followed here, key by key, and the game is asked as
    -- well: either saying so is enough.
    -- get() is the key now; set(key) takes the new one, or refuses it; a right click on a
    -- button that can be cleared sets no key. button:Sync() shows the key again.
    local keysTop = y
    local function KeyButton(x, get, set, clearable)
        local capturing = false
        local held = {}
        local button = W.Button(frame, "", 150, 22)
        button:SetPoint("TOPLEFT", x, keysTop - 20)
        local function Prefix()
            local prefix = ""
            for _, name in ipairs(MODIFIERS) do
                if held[name] or GameSaysHeld(name) then prefix = prefix .. name .. "-" end
            end
            return prefix
        end
        local function Prompt()
            local prefix = Prefix()
            button.label:SetText(prefix ~= "" and (prefix .. "...") or "Press the key or keys (Esc cancels)")
        end
        local function Stop()
            capturing = false
            held = {}
            button:EnableKeyboard(false)
            -- Back among the window's own frames
            button:SetFrameStrata(frame:GetFrameStrata() or "HIGH")
            button.label:SetText(get() or "none")
        end
        local function Take(key)
            set(key)
            Stop()
            Changed()
        end
        button:RegisterForClicks("AnyUp")
        button:SetScript("OnClick", function(_, mouseButton)
            if capturing and MOUSE_KEYS[mouseButton] then
                Take(Prefix() .. MOUSE_KEYS[mouseButton])
            elseif capturing then
                Stop()
            elseif InCombatLockdown() then
                Util.Print("The key can't be changed in combat.")
            elseif mouseButton == "RightButton" and clearable then
                Take(nil)
            elseif mouseButton == "LeftButton" then
                capturing = true
                held = {}
                button:EnableKeyboard(true)
                -- In front of everything while it listens, so that no other addon's frame
                -- takes the keys first
                button:SetFrameStrata("TOOLTIP")
                Prompt()
            end
        end)
        button:SetScript("OnKeyDown", function(_, key)
            if not capturing or Util.Hidden(key) or key == "UNKNOWN" then return end
            local modifier = ModifierOf(key)
            if modifier then
                held[modifier] = true
                Prompt()
                return
            end
            local prefix = Prefix()
            if key == "ESCAPE" and prefix == "" then
                Stop()
                return
            end
            Take(prefix .. key)
        end)
        button:SetScript("OnKeyUp", function(_, key)
            if not capturing then return end
            local modifier = ModifierOf(key)
            if modifier then
                held[modifier] = nil
                Prompt()
            end
        end)
        button:SetScript("OnHide", Stop)
        function button:Sync()
            if not capturing then self.label:SetText(get() or "none") end
        end
        return button
    end

    Heading(frame, "Fishing key", left, y)
    local keyButton = KeyButton(left, function() return settings.key end, function(key)
        if key == settings.gearKey then
            Util.Print("That is the gear key: the fishing key needs one of its own.")
            return false
        end
        settings.key = key
    end)
    -- The gear key: fishing pole and gear on, and off again
    Heading(frame, "Gear key", left + 190, y)
    local gearKeyButton = KeyButton(left + 190, function() return settings.gearKey end, function(key)
        if key and key == settings.key then
            Util.Print("That is the fishing key: the gear key needs one of its own.")
            return false
        end
        settings.gearKey = key
    end, true)
    gearKeyButton.tooltip = "Click, then press the key, with Alt, Ctrl or Shift held if you like. Right click: no key."
    keyButton.tooltip = "Click, then press the key, with Alt, Ctrl or Shift held if you like."
    -- (for the tests, and for anything else that wants to press them)
    frame.keyButton, frame.gearKeyButton = keyButton, gearKeyButton
    ns.SettingsKeys = { fishing = keyButton, gear = gearKeyButton }
    local keyNote = W.Text(frame, "GameFontDisableSmall",
        "Fishing key: casts, and reels in while the line is out; only with a pole equipped. "
        .. "Gear key: puts your fishing pole and gear on, and your own back on the next press.")
    keyNote:SetPoint("TOPLEFT", left, y - 46)
    keyNote:SetWidth(350)
    keyNote:SetJustifyH("LEFT")

    -- ------------------------------------------------------------------ sessions
    local ry = UI.TOP - 2
    Heading(frame, "Sessions", right, ry)
    local gapLabel = W.Text(frame, "GameFontHighlightSmall", "New session after a break of")
    gapLabel:SetPoint("TOPLEFT", right, ry - 24)
    local gap
    gap = W.Slider(frame, 130, 5, 120, 5, function(value)
        gap.value:SetText(("%d min"):format(value))
        settings.sessionGap = value
        Changed()
    end)
    gap:SetPoint("LEFT", gapLabel, "RIGHT", 10, 0)
    local zoneSplit = W.Check(frame, "A different zone starts a new session", function(checked)
        settings.zoneSplit = checked
        Changed()
    end)
    zoneSplit:SetPoint("TOPLEFT", right, ry - 46)

    -- ------------------------------------------------------------------ gold
    -- In the left column, under the keys (under the lures until 1.2.42)
    y = y - 84
    Heading(frame, "Gold", left, y)
    local sourceLabel = W.Text(frame, "GameFontHighlightSmall", "Prices from")
    sourceLabel:SetPoint("TOPLEFT", left, y - 26)
    local source = W.Dropdown(frame, 280, Prices.Choices, function(value)
        settings.priceSource = value
        ns.Core.Reprice()
        Changed()
        ns.Fire("SESSION")
        UI.Refresh()
    end)
    source:SetPoint("TOPLEFT", left + 76, y - 22)
    local cut = W.Check(frame, "Take the auction house's 5% cut off auction prices", function(checked)
        settings.auctionCut = checked
        ns.Core.Reprice()
        Changed()
        ns.Fire("SESSION")
    end)
    cut:SetPoint("TOPLEFT", left, y - 50)
    local goldNote = W.Text(frame, "GameFontDisableSmall")
    goldNote:SetPoint("TOPLEFT", left, y - 72)
    goldNote:SetWidth(360)
    goldNote:SetJustifyH("LEFT")

    -- ------------------------------------------------------------------ new versions
    ry = ry - 84 -- (under the bobber mark until 1.2.42)
    Heading(frame, "New versions", right, ry)
    local updates = W.Check(frame, "Tell me when a newer Keepnet is out", function(checked)
        settings.updates = checked
        Changed()
        UI.Refresh()
    end)
    updates:SetPoint("TOPLEFT", right, ry - 22)
    local updatesNote = W.Text(frame, "GameFontDisableSmall")
    updatesNote:SetPoint("TOPLEFT", right, ry - 44)
    updatesNote:SetWidth(360)
    updatesNote:SetJustifyH("LEFT")

    -- -------------------------------------------------------------------------- the log
    local collect = W.Button(frame, "Report a problem", 130, 22, function() ns.LogWindow.Show() end)
    -- On the heading's own line, at the right: the note under the tick box runs to the bottom
    collect:SetPoint("TOPRIGHT", frame, "TOPLEFT", right + 360, ry + 4)
    collect.tooltip = "Something not working? This shows what Keepnet has done lately, as text to copy and send to its author."
    ns.LogWindow.button = collect

    return function()
        updates:SetChecked(settings.updates and true or false)
        updatesNote:SetText(ns.Updates and ns.Updates.Describe() or "")
        keyButton:Sync()
        gearKeyButton:Sync()

        gap:Set(settings.sessionGap or 30)
        gap.value:SetText(("%d min"):format(settings.sessionGap or 30))
        zoneSplit:SetChecked(settings.zoneSplit and true or false)
        cut:SetChecked(settings.auctionCut and true or false)
        for _, choice in ipairs(Prices.Choices()) do
            if choice.value == (settings.priceSource or "auto") then source:Set(choice.value, choice.text) end
        end
        local description, fine = Prices.Describe(settings)
        if fine then
            goldNote:SetText("Prices are as fresh as that addon's own data, so scan the auction house now and "
                .. "then. Grey items, items that bind when picked up and items it has no price for count at "
                .. "the vendor price.")
        else
            goldNote:SetText("|cff" .. ns.Tone("none") .. "" .. description .. ".|r")
        end
    end
end

UI.AddTab("settings", "Settings", Build)
