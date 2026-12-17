-- Keepnet: the Screen tab (1.2.42): what is on the screen while fishing. Hiding the game's
-- interface, the live panel and the mark over the bobber; the first two were on the Appearance
-- tab, the mark on the Settings tab.
local _, ns = ...
local W, UI, HideUI = ns.Widgets, ns.UI, ns.HideUI

local HIDE_MODES = {
    { value = "off", text = "Off" },
    { value = "all", text = "Everything except the live panel" },
    { value = "parts", text = "Only the parts I tick" },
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
    local settings = ns.settings
    local left, right = UI.LEFT, UI.LEFT + 390

    -- ------------------------------------------------- hiding the game's interface
    -- (On the Appearance tab until 1.2.42)
    local y = UI.TOP - 2
    Heading(frame, "Hide the game's interface while fishing", left, y)
    local hide = W.Dropdown(frame, 290, function() return HIDE_MODES end, function(value)
        settings.hideMode = value
        ns.Fire("SETTINGS")
        UI.Refresh()
    end)
    hide:SetPoint("TOPLEFT", left, y - 22)
    local auto = W.Check(frame, "Hide when I cast or use the gear key, back when I move", function(checked)
        settings.hideAuto = checked
        ns.Fire("SETTINGS")
    end)
    auto:SetPoint("TOPLEFT", left, y - 50)
    local hideNote = Note(frame, "", left, y - 72)

    -- One set of ticks with two meanings, said by the note above them: with "everything" they
    -- are what STAYS on screen (keepParts), with "only the parts I tick" what GOES (hideParts).
    -- The same for the picked frames (keepFrames, hideFrames).
    local function Keeping()
        return settings.hideMode == "all"
    end
    local partChecks = {}
    for i, part in ipairs(HideUI.PARTS) do
        local check = W.Check(frame, part.text, function(checked)
            settings[Keeping() and "keepParts" or "hideParts"][part.key] = checked
            ns.Fire("SETTINGS")
        end)
        check:SetPoint("TOPLEFT", left + ((i - 1) % 2) * 190, y - 118 - math.floor((i - 1) / 2) * 18)
        partChecks[part.key] = check
    end
    local picked = W.Text(frame, "GameFontDisableSmall")
    local pick = W.Button(frame, "Pick something to hide...", 170, 22, function()
        if settings.hideMode ~= "all" and settings.hideMode ~= "parts" then return end
        local which = Keeping() and "keepFrames" or "hideFrames"
        -- This window is in the way of what is to be picked
        UI.Toggle()
        HideUI.StartPicking(function() UI.Show("screen") end, which)
    end)
    pick.tooltip = "For anything the ticks don't cover, such as another addon's bars or windows: point at it and press Enter."
    pick:SetPoint("TOPLEFT", left, y - 196)
    local clear = W.Button(frame, "Forget the picked", 120, 22, function()
        HideUI.ClearPicked(Keeping() and "keepFrames" or "hideFrames")
        UI.Refresh()
    end)
    clear:SetPoint("LEFT", pick, "RIGHT", 6, 0)
    picked:SetPoint("TOPLEFT", left, y - 224)
    picked:SetWidth(360)
    picked:SetJustifyH("LEFT")


    -- ---------------------------------------------------------------------- live panel
    -- (On the Settings tab until 1.2.1, then on the Appearance tab until 1.2.42)
    local ry = UI.TOP - 2
    Heading(frame, "Live panel", right, ry)
    local lock = W.Check(frame, "Lock the live panel in place", function(checked)
        settings.panelLocked = checked
        ns.Fire("SETTINGS")
    end)
    lock:SetPoint("TOPLEFT", right, ry - 22)
    local catches = W.Check(frame, "List what was caught this session", function(checked)
        settings.panelCatches = checked
        ns.Fire("SETTINGS")
    end)
    catches:SetPoint("TOPLEFT", right, ry - 42)
    local kitCheck = W.Check(frame, "Show the lure, food and gear in use", function(checked)
        settings.panelKit = checked
        ns.Fire("SETTINGS")
    end)
    kitCheck:SetPoint("TOPLEFT", right, ry - 62)
    -- The strip under the panel: the line's time, and the last things the line brought up
    local STRIP_MODES = {
        { value = "hidden", text = "While the interface is hidden" },
        { value = "always", text = "Always" },
        { value = "off", text = "Never" },
    }
    local stripLabel = W.Text(frame, "GameFontHighlightSmall", "Line timer and catches")
    stripLabel:SetPoint("TOPLEFT", right, ry - 86)
    local strip = W.Dropdown(frame, 210, function() return STRIP_MODES end, function(value)
        settings.lineStrip = value
        ns.Fire("SETTINGS")
    end)
    strip:SetPoint("TOPLEFT", right + 150, ry - 82)
    strip.modes = STRIP_MODES
    -- How visible each of the last three catches is in that strip: the newest, the one
    -- before it, and the one before that. Nothing ("off") takes a place out of the list.
    local RECENT = {
        { key = "recent1", tip = "How visible the newest catch is in the list under the line timer. "
            .. "At 0% no catches are listed, only the timer." },
        { key = "recent2", tip = "How visible the catch before the newest is. At 0% only the newest is listed." },
        { key = "recent3", tip = "How visible the catch before that is. At 0% the list holds two." },
    }
    local recentLabel = W.Text(frame, "GameFontHighlightSmall", "Last 3 catches")
    recentLabel:SetPoint("TOPLEFT", right, ry - 108)
    local function RecentText(value)
        return value > 0 and ("%d%%"):format(value) or "off"
    end
    local recent = {}
    for index, entry in ipairs(RECENT) do
        local slider
        slider = W.Slider(frame, 50, 0, 100, 5, function(value)
            slider.value:SetText(RecentText(value))
            settings[entry.key] = value
            ns.Fire("SETTINGS")
        end)
        slider:SetPoint("TOPLEFT", right + 90 + (index - 1) * 92, ry - 108)
        slider:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(entry.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        slider:SetScript("OnLeave", function() GameTooltip:Hide() end)
        slider.key = entry.key
        recent[index] = slider
    end
    UI.recentSliders = recent
    local resetPanel = W.Button(frame, "Reset panel", 110, 22, function()
        ns.LivePanel.ResetPosition()
    end)
    resetPanel.tooltip = "Put the live panel back in the middle of the screen, at the size it started with."
    resetPanel:SetPoint("TOPLEFT", right + 250, ry - 24)


    -- ------------------------------------------------------------------ bobber mark
    -- (On the Settings tab until 1.2.42, where its height had to share the pulse's row)
    ry = ry - 134
    Heading(frame, "Bobber mark", right, ry)
    local Mark = ns.BobberMark
    local bobber = W.Check(frame, "A mark over my bobber while the line is out", function(checked)
        settings.bobberMark = checked
        Changed()
    end)
    bobber:SetPoint("TOPLEFT", right, ry - 22)

    local markLabel = W.Text(frame, "GameFontHighlightSmall", "Size")
    markLabel:SetPoint("TOPLEFT", right, ry - 50)
    local markSize
    markSize = W.Slider(frame, 110, 60, 200, 10, function(value)
        markSize.value:SetText(("%d%%"):format(value))
        settings.bobberMarkSize = value / 100
        Changed()
    end)
    markSize:SetPoint("TOPLEFT", right + 34, ry - 50)

    -- The circle's and the arrow's colours: a click picks one, a right click goes back to the
    -- default (which the colour blind choice decides)
    local function Swatch(label, x, key, what)
        local text = W.Text(frame, "GameFontHighlightSmall", label)
        text:SetPoint("TOPLEFT", right + x, ry - 50)
        local swatch = CreateFrame("Button", nil, frame, "BackdropTemplate")
        swatch:SetSize(18, 18)
        swatch:SetPoint("LEFT", text, "RIGHT", 6, 0)
        W.Skin(swatch, W.COLORS.button, nil, "slot")
        swatch.color = swatch:CreateTexture(nil, "ARTWORK")
        swatch.color:SetPoint("TOPLEFT", 2, -2)
        swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
        swatch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        swatch:SetScript("OnClick", function(_, button)
            if button == "RightButton" then
                settings[key] = nil
                Changed()
                UI.Refresh()
                return
            end
            local now = Mark.Colours()[what]
            -- (Cancel puts back what was there: no colour of its own, if it had none, 1.2.35)
            local before = settings[key]
            W.PickColor(now[1], now[2], now[3], function(r, g, b, cancelled)
                if cancelled then settings[key] = before else settings[key] = { r, g, b } end
                Changed()
                UI.Refresh()
            end)
        end)
        swatch:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(("Click to pick the %s's colour. Right click: back to the default."):format(what),
                1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        swatch:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return swatch
    end
    local ringSwatch = Swatch("Circle", 196, "bobberRingColor", "ring")
    local arrowSwatch = Swatch("Arrow", 272, "bobberArrowColor", "arrow")

    -- Colour blind colours for the circle, the arrow and the middle's three
    local paletteLabel = W.Text(frame, "GameFontHighlightSmall", "Colour blind")
    paletteLabel:SetPoint("TOPLEFT", right, ry - 80)
    local palette = W.Dropdown(frame, 190, Mark.PaletteChoices, function(value)
        settings.bobberPalette = value
        Changed()
        UI.Refresh()
    end)
    palette:SetPoint("TOPLEFT", right + 90, ry - 76)
    -- The middle's three colours with the choice: from the line going out to its end
    local stops = {}
    for i = 1, 3 do
        local square = frame:CreateTexture(nil, "ARTWORK")
        square:SetSize(14, 14)
        square:SetPoint("TOPLEFT", right + 290 + (i - 1) * 18, ry - 80)
        stops[i] = square
    end
    -- (The middle fades through those three as the line's time runs out; this adds a cue
    -- that isn't colour for the last part)
    local pulse = W.Check(frame, "Pulse as the line runs out (from 20 seconds)", function(checked)
        settings.bobberPulse = checked
        Changed()
    end)
    pulse:SetPoint("TOPLEFT", right, ry - 102)

    -- How high the mark hangs over the bobber (1.2.41). It hangs from the top of the bobber's
    -- nameplate, and that top moves with the game's nameplate size, so the same mark can sit
    -- far above the bobber on one setup and right on it on another. Below 0 lowers it.
    local riseLabel = W.Text(frame, "GameFontHighlightSmall", "Height")
    riseLabel:SetPoint("TOPLEFT", right, ry - 130)
    -- In heights of the mark itself (the owner: "the height numbers seem arbitrary"), so the
    -- words say how far it moves next to its own size
    -- (and a box to type it in, the owner: "make the height value manually entertable"; it says
    -- the number, so the slider's own words are hidden)
    local markRise, liftBox
    local function ShowLift(value)
        if liftBox and not (liftBox.HasFocus and liftBox:HasFocus()) then
            liftBox:SetText(Mark.HeightWords(value) == "0" and "0" or Mark.HeightWords(value):gsub(" up$", ""))
        end
    end
    markRise = W.Slider(frame, 130, 0, Mark.MOST_LIFT, 0.25, function(value)
        settings.bobberMarkLift = value
        ShowLift(value)
        Changed()
    end)
    markRise:SetPoint("TOPLEFT", right + 50, ry - 130)
    markRise.value:Hide()
    -- Any number from 0 to 2, not only quarters; a comma counts as the point ("1,5")
    local function TakeLift(text)
        local number = tonumber((tostring(text or ""):gsub(",", ".")))
        if number then
            number = math.max(0, math.min(Mark.MOST_LIFT, math.floor(number * 100 + 0.5) / 100))
            settings.bobberMarkLift = number
            markRise:Set(number)
            Changed()
        end
        if liftBox then liftBox:ClearFocus() end
        ShowLift(settings.bobberMarkLift or 0)
    end
    liftBox = W.EditBox(frame, 40, TakeLift)
    liftBox:SetPoint("LEFT", markRise, "RIGHT", 6, 0)
    liftBox:SetMaxLetters(4)
    liftBox:SetScript("OnEditFocusLost", function(self) ShowLift(settings.bobberMarkLift or 0) end)
    local liftUnit = W.Text(frame, "GameFontHighlightSmall", "marks up")
    liftUnit:SetPoint("LEFT", liftBox, "RIGHT", 6, 0)
    -- What the number means, where it can be read without pointing at anything (1.2.42: the
    -- owner, "the height numbers seem arbitrary. need explanation")
    local liftNote = W.Text(frame, "GameFontDisableSmall", "0 puts the mark right on the bobber; 1 lifts it by "
        .. "its own height. It hangs from the bobber's nameplate, so the game's nameplate size moves it too.")
    liftNote:SetPoint("TOPLEFT", right, ry - 152)
    liftNote:SetWidth(360)
    liftNote:SetJustifyH("LEFT")
    local function LiftTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("How high the mark hangs over the bobber", 1, 1, 1)
        GameTooltip:AddLine("0 puts it right on the bobber. Counted in marks: \"1 up\" lifts it by its own height, "
            .. "\"0.5 up\" by half, up to 2. It hangs from the bobber's nameplate, so the game's nameplate size "
            .. "can move it too. It moves as you drag, so cast and adjust. Or type a number in the box "
            .. "and press Enter.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end
    for _, control in ipairs({ markRise, liftBox }) do
        control:SetScript("OnEnter", LiftTip)
        control:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    ns.SettingsBobber = { check = bobber, size = markSize, rise = markRise, liftBox = liftBox, ring = ringSwatch, arrow = arrowSwatch,
        palette = palette, stops = stops, pulse = pulse } -- (for the tests)

    return function()
        for _, option in ipairs(HIDE_MODES) do
            if option.value == (settings.hideMode or "off") then hide:Set(option.value, option.text) end
        end
        auto:SetChecked(settings.hideAuto and true or false)
        local mode = settings.hideMode
        if mode == "all" then
            hideNote:SetText("Everything goes, and comes back by itself for combat, Escape and anything that "
                .. "needs an answer (/kn ui too). |cffffffffTick what should STAY on screen.|r With something "
                .. "kept, the rest is see-through and still takes the mouse.")
        elseif mode == "parts" then
            hideNote:SetText("|cffffffffTick what should GO.|r Those parts are made see-through (the game doesn't "
                .. "allow removing them in combat). The live panel gets a Hide UI button; /kn ui does the same.")
        else
            hideNote:SetText("Off: the interface stays as it is.")
        end
        -- The ticks and the picked show the list this way of hiding uses; with hiding off they
        -- do nothing, so they can't be clicked either
        local on = mode == "all" or mode == "parts"
        local ticks = mode == "all" and settings.keepParts or settings.hideParts
        local names = mode == "all" and settings.keepFrames or settings.hideFrames
        for _, part in ipairs(HideUI.PARTS) do
            local check = partChecks[part.key]
            check:SetChecked(ticks[part.key] and true or false)
            check:SetAlpha(on and 1 or 0.45)
            if check.SetEnabled then check:SetEnabled(on) end
        end
        if pick.label then pick.label:SetText(mode == "all" and "Pick something to keep..." or "Pick something to hide...") end
        pick:SetAlpha(on and 1 or 0.45)
        clear:SetAlpha((on and #names > 0) and 1 or 0.45)
        if on and #names > 0 then
            picked:SetText((mode == "all" and "Kept: " or "Picked: ") .. table.concat(names, ", "))
        else
            picked:SetText("")
        end
        lock:SetChecked(settings.panelLocked and true or false)
        catches:SetChecked(settings.panelCatches and true or false)
        kitCheck:SetChecked(settings.panelKit and true or false)
        for _, option in ipairs(strip.modes) do
            if option.value == (settings.lineStrip or "hidden") then strip:Set(option.value, option.text) end
        end
        for _, slider in ipairs(recent) do
            local percent = math.max(0, math.min(100, tonumber(settings[slider.key]) or 0))
            slider:Set(percent)
            slider.value:SetText(RecentText(percent))
        end
        bobber:SetChecked(settings.bobberMark ~= false)
        pulse:SetChecked(settings.bobberPulse ~= false)
        local markPercent = math.floor((settings.bobberMarkSize or 1) * 100 + 0.5)
        markSize:Set(markPercent)
        markSize.value:SetText(("%d%%"):format(markPercent))
        markRise:Set(settings.bobberMarkLift or 0)
        ShowLift(settings.bobberMarkLift or 0)
        local colours = Mark.Colours()
        ringSwatch.color:SetColorTexture(colours.ring[1], colours.ring[2], colours.ring[3], 1)
        arrowSwatch.color:SetColorTexture(colours.arrow[1], colours.arrow[2], colours.arrow[3], 1)
        for i, square in ipairs(stops) do
            local c = colours.stops[i]
            square:SetColorTexture(c[1], c[2], c[3], 1)
        end
        for _, choice in ipairs(Mark.PaletteChoices()) do
            if choice.value == (settings.bobberPalette or "normal") then palette:Set(choice.value, choice.text) end
        end
    end
end

UI.AddTab("screen", "Screen", Build)
