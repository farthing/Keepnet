-- Keepnet: the log, shown as text to copy (the "Collect logs" button on the Settings tab).
-- An addon can't write a file of its own, so the lines are put in a box, selected, and the
-- player copies them with Ctrl+C.
local _, ns = ...
local W = ns.Widgets

local LogWindow = {}
ns.LogWindow = LogWindow

local WIDTH, HEIGHT = 620, 452
local window, box, count

local function Fill()
    local text, lines = ns.LogReport()
    count:SetText(("%d line%s"):format(lines, lines == 1 and "" or "s"))
    box:SetText(text)
    box:SetCursorPosition(0)
    box:HighlightText()
    box:SetFocus()
end

local function Create()
    window = W.Panel("KeepnetLogWindow", UIParent, WIDTH, HEIGHT, "window")
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    -- Its size (1.2.38): the right button held on the window and dragged; kept in logScale
    W.Scalable(window, {
        least = 0.7, most = 1.5,
        get = function() return tonumber(ns.settings and ns.settings.logScale) or 1 end,
        set = function(size)
            if ns.settings then ns.settings.logScale = size end
            W.ScaleInPlace(window, size)
        end,
    })
    window:SetScale(math.max(0.7, math.min(1.5, tonumber(ns.settings and ns.settings.logScale) or 1)))
    if UISpecialFrames then table.insert(UISpecialFrames, "KeepnetLogWindow") end

    local title = W.Text(window, "GameFontNormal", "Report a problem")
    title:SetPoint("TOPLEFT", 14, -32)
    count = W.Text(window, "GameFontDisableSmall")
    count:SetPoint("LEFT", title, "RIGHT", 10, 0)

    local scroll = CreateFrame("ScrollFrame", nil, window)
    -- How to send it, step by step: an addon can't copy or send anything itself
    local how = W.Text(window, "GameFontHighlightSmall",
        "To send this log to Keepnet's author:\n"
        .. "1. Click \"Select all\" below. (Everything is also selected when this window opens.)\n"
        .. "2. Press Ctrl+C to copy it. The game doesn't let an addon copy for you.\n"
        .. "3. Open " .. ns.ISSUES .. " in your browser, start a new issue and paste with Ctrl+V.\n"
        .. "    (A GitHub account is free and is needed to post there.)\n"
        .. "Your character names have been taken out of the text.")
    how:SetPoint("TOPLEFT", 14, -52)
    how:SetWidth(WIDTH - 28)
    how:SetJustifyH("LEFT")
    LogWindow.how = how
    scroll:SetPoint("TOPLEFT", 14, -136)
    scroll:SetPoint("BOTTOMRIGHT", -14, 44)
    scroll:EnableMouseWheel(true)
    local at = 0
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, (box:GetHeight() or 0) - (self:GetHeight() or 0))
        at = math.max(0, math.min(most, at - delta * 60))
        self:SetVerticalScroll(at)
    end)

    box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetWidth(WIDTH - 28)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    -- The game lets no addon put text on the clipboard (the call is refused), so the copy is
    -- the player's own Ctrl+C; this only says that it was seen
    box:SetScript("OnKeyDown", function(_, key)
        if key == "C" and IsControlKeyDown and IsControlKeyDown() then
            count:SetText("|cff" .. ns.Tone("ok") .. "Copied.|r Now paste it where step 3 says.")
        end
    end)
    scroll:SetScrollChild(box)

    local close = W.Button(window, "Close", 80, 22, function() window:Hide() end)
    close:SetPoint("BOTTOMRIGHT", -14, 12)
    local again = W.Button(window, "Refresh", 80, 22, Fill)
    again:SetPoint("RIGHT", close, "LEFT", -8, 0)
    -- Selects everything and puts the cursor in the box, so that Ctrl+C is all that is left
    local all = W.Button(window, "Select all", 90, 22, function()
        box:SetFocus()
        box:HighlightText()
        count:SetText("All selected: press Ctrl+C to copy.")
    end)
    all:SetPoint("BOTTOMLEFT", 14, 12)
    LogWindow.all = all
    local clear = W.Button(window, "Clear", 80, 22, function()
        ns.LogClear()
        Fill()
    end)
    clear:SetPoint("RIGHT", again, "LEFT", -8, 0)
    LogWindow.box, LogWindow.count = box, count
end

function LogWindow.Show()
    if not window then Create() end
    window:Show()
    Fill()
end
