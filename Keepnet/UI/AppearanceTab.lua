-- Keepnet: the Appearance tab ("Look" from 1.2.42 to 1.2.44): how Keepnet itself looks. The look, its
-- colours, the accent colour, how solid the backgrounds are, the sizes and the font, and the
-- minimap button (from the Settings tab). Hiding the game's interface and the live panel's
-- choices went to the Screen tab in 1.2.42. Everything changes as it is set; only a look that
-- is drawn another way needs the interface reloaded.
local _, ns = ...
local W, UI = ns.Widgets, ns.UI

local ACCENT_MODES = {
    { value = "theme", text = "The colours' own" },
    { value = "class", text = "My class colour" },
    { value = "custom", text = "My own colour" },
}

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

    -- A theme change repaints everything, which redraws this tab; the settings event then
    -- lets the live panel pick up its size
    local function Apply()
        W.ApplyTheme()
        ns.Fire("SETTINGS")
    end

    -- --------------------------------------------------------------- look and colours
    local y = UI.TOP - 2
    Heading(frame, "Look and colours", left, y)
    local themeLabel = W.Text(frame, "GameFontHighlightSmall", "Look")
    themeLabel:SetPoint("TOPLEFT", left, y - 26)
    local theme = W.Dropdown(frame, 200, function()
        local options = {}
        for _, entry in ipairs(W.THEMES) do
            local text = entry.name
            if entry.adopt and not ns.Adopt.Installed(entry.adopt) then
                text = text .. "  (not installed)"
            end
            options[#options + 1] = { value = entry.key, text = text }
        end
        return options
    end, function(value)
        settings.theme = value
        Apply()
    end)
    theme:SetPoint("TOPLEFT", left + 90, y - 22)

    -- The colours the chosen look comes in. A look with only its own has nothing to choose.
    local OWN = "The look's own"
    local schemeLabel = W.Text(frame, "GameFontHighlightSmall", "Colours")
    schemeLabel:SetPoint("TOPLEFT", left, y - 52)
    local scheme = W.Dropdown(frame, 200, function()
        local options = {}
        for _, entry in ipairs(W.Theme(settings.theme).schemes or {}) do
            options[#options + 1] = { value = entry.key, text = entry.name }
        end
        if #options == 0 then options[1] = { value = false, text = OWN } end
        return options
    end, function(value)
        if value then W.SetScheme(W.Theme(settings.theme), value) end
        Apply()
    end)
    scheme:SetPoint("TOPLEFT", left + 90, y - 48)

    local accentLabel = W.Text(frame, "GameFontHighlightSmall", "Accent colour")
    accentLabel:SetPoint("TOPLEFT", left, y - 78)
    local accent = W.Dropdown(frame, 200, function() return ACCENT_MODES end, function(value)
        settings.accentMode = value
        if value == "custom" and not settings.accentColor then
            settings.accentColor = { W.COLORS.accent[1], W.COLORS.accent[2], W.COLORS.accent[3] }
        end
        Apply()
    end)
    accent:SetPoint("TOPLEFT", left + 90, y - 74)

    -- The swatch shows the accent in use; clicking it opens the colour picker
    local swatch = CreateFrame("Button", nil, frame, "BackdropTemplate")
    swatch:SetSize(20, 20)
    swatch:SetPoint("LEFT", accent, "RIGHT", 8, 0)
    W.Skin(swatch, W.COLORS.button, nil, "slot")
    swatch.color = swatch:CreateTexture(nil, "ARTWORK")
    swatch.color:SetPoint("TOPLEFT", 2, -2)
    swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
    W.Accent(swatch.color)
    swatch:SetScript("OnClick", function()
        local now = W.COLORS.accent
        -- (Cancel puts back what was chosen before: until 1.2.35 it left the accent on "your
        -- own" with the look's or the class's colour as the one picked)
        local mode, color = settings.accentMode, settings.accentColor
        W.PickColor(now[1], now[2], now[3], function(r, g, b, cancelled)
            if cancelled then
                settings.accentMode, settings.accentColor = mode, color
            else
                settings.accentMode = "custom"
                settings.accentColor = { r, g, b }
            end
            Apply()
        end)
    end)
    swatch:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Pick your own accent colour", 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    swatch:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Note(frame, "Keepnet, Keepnet rounded, Glass and Windows 95 are drawn by Keepnet. Forever is the game's "
        .. "own windows; a look named after an interface suite lets that suite paint Keepnet. A "
        .. "look drawn another way reloads the interface.", left, y - 102)

    -- ------------------------------------------------------------------ minimap button
    -- (On the Settings tab until 1.2.42)
    Heading(frame, "Minimap button", left, y - 160)
    local minimapButton = W.Check(frame, "Show Keepnet's button on the minimap", function(checked)
        settings.minimapButton = checked
        ns.Fire("SETTINGS")
    end)
    minimapButton:SetPoint("TOPLEFT", left, y - 182)
    ns.SettingsChecks = { minimap = minimapButton } -- (for the tests)

    -- ------------------------------------------------------------------- backgrounds
    local ry = UI.TOP - 2
    Heading(frame, "Backgrounds", right, ry)
    local panelLabel = W.Text(frame, "GameFontHighlightSmall", "Live panel")
    panelLabel:SetPoint("TOPLEFT", right, ry - 26)
    local panelOpacity
    panelOpacity = W.Slider(frame, 170, 0, 100, 5, function(value)
        panelOpacity.value:SetText(("%d%%"):format(value))
        -- (the Glass look keeps its own two, so each look stays as it was set)
        settings[W.glass and "glassPanel" or "panelOpacity"] = value / 100
        Apply()
    end)
    panelOpacity:SetPoint("TOPLEFT", right + 90, ry - 26)
    local windowLabel = W.Text(frame, "GameFontHighlightSmall", "This window")
    windowLabel:SetPoint("TOPLEFT", right, ry - 52)
    local windowOpacity
    windowOpacity = W.Slider(frame, 170, 20, 100, 5, function(value)
        windowOpacity.value:SetText(("%d%%"):format(value))
        settings[W.glass and "glassWindow" or "windowOpacity"] = value / 100
        Apply()
    end)
    windowOpacity:SetPoint("TOPLEFT", right + 90, ry - 52)
    Note(frame, "How solid the background is. Text, bars and buttons stay fully visible; at 0% the "
        .. "live panel is just its text over the game.", right, ry - 76)

    -- --------------------------------------------------------------------------- size
    ry = ry - 110 -- (124 until 1.2.26: the Live panel block needed a row more)
    Heading(frame, "Size", right, ry)
    -- A size each for the window and the live panel. The panel follows its slider as it moves;
    -- the window only when the mouse lets go, or it would slide away under the pointer.
    local windowScaleLabel = W.Text(frame, "GameFontHighlightSmall", "Window")
    windowScaleLabel:SetPoint("TOPLEFT", right, ry - 26)
    local windowScale
    windowScale = W.Slider(frame, 170, 70, 150, 5, function(value)
        windowScale.value:SetText(("%d%%"):format(value))
        settings.windowScale = value / 100
    end)
    windowScale:SetPoint("TOPLEFT", right + 90, ry - 26)
    windowScale.tooltip = "The size of this window. It changes when you let go of the slider. Or hold the right mouse button on the window and drag."
    if windowScale.HookScript then
        windowScale:HookScript("OnMouseUp", function() UI.ApplyScale() end)
    end
    UI.scaleSlider = windowScale

    local scaleLabel = W.Text(frame, "GameFontHighlightSmall", "Live panel")
    scaleLabel:SetPoint("TOPLEFT", right, ry - 48)
    local scale
    scale = W.Slider(frame, 170, 70, 150, 5, function(value)
        scale.value:SetText(("%d%%"):format(value))
        settings.panelScale = value / 100
        ns.Fire("SETTINGS")
    end)
    scale:SetPoint("TOPLEFT", right + 90, ry - 48)
    UI.panelScaleSlider = scale

    local borders = W.Check(frame, "Thin borders round panels and buttons", function(checked)
        settings.borders = checked
        Apply()
    end)
    borders:SetPoint("TOPLEFT", right, ry - 72)

    -- The font of Keepnet's own looks
    local fontLabel = W.Text(frame, "GameFontHighlightSmall", "Font")
    fontLabel:SetPoint("TOPLEFT", right, ry - 100)
    -- (Keepnet's own, and every font another addon here shares)
    local font = W.Dropdown(frame, 170, function()
        local options = {}
        for _, entry in ipairs(W.FontChoices()) do
            options[#options + 1] = { value = entry.key, text = entry.name }
        end
        return options
    end, function(value)
        settings.font = value
        Apply()
    end)
    font:SetPoint("TOPLEFT", right + 90, ry - 96)

    local reset = W.Button(frame, "Look, colours, backgrounds and size back to the defaults", 320, 22, function()
        settings.theme, settings.accentMode, settings.accentColor = "keepnet", "theme", nil
        settings.schemes = nil
        settings.font = W.FONTS[1].key
        settings.windowOpacity, settings.panelOpacity, settings.panelScale, settings.windowScale = 0.94, 0.94, 1, 1
        settings.glassWindow, settings.glassPanel = W.GLASS_TINT, W.GLASS_TINT
        settings.borders = true
        Apply()
        UI.ApplyScale()
    end)
    reset:SetPoint("TOPLEFT", right, ry - 128)

    return function()
        minimapButton:SetChecked(settings.minimapButton and true or false)
        borders:SetChecked(settings.borders ~= false)
        local current = W.Theme(settings.theme)
        theme:Set(current.key, current.name)
        if current.schemes then
            local colours = W.Scheme(current)
            scheme:Set(colours.key, colours.name)
        else
            scheme:Set(false, OWN)
        end
        scheme:SetAlpha(current.schemes and 1 or 0.45)
        -- The font is a matter of Keepnet's own looks: the others bring theirs
        local chosenFont = W.FontChoice(settings.font)
        font:Set(chosenFont.key, chosenFont.name)
        font:SetAlpha((W.native or W.retro) and 0.45 or 1)
        for _, option in ipairs(ACCENT_MODES) do
            if option.value == (settings.accentMode or "theme") then accent:Set(option.value, option.text) end
        end
        local panelPercent = math.floor(W.opacity.panel * 100 + 0.5)
        panelOpacity:Set(panelPercent)
        panelOpacity.value:SetText(("%d%%"):format(panelPercent))
        local windowPercent = math.floor(W.opacity.window * 100 + 0.5)
        windowOpacity:Set(windowPercent)
        windowOpacity.value:SetText(("%d%%"):format(windowPercent))
        local windowScalePercent = math.floor((settings.windowScale or 1) * 100 + 0.5)
        windowScale:Set(windowScalePercent)
        windowScale.value:SetText(("%d%%"):format(windowScalePercent))
        local scalePercent = math.floor((settings.panelScale or 1) * 100 + 0.5)
        scale:Set(scalePercent)
        scale.value:SetText(("%d%%"):format(scalePercent))
    end
end

UI.AddTab("appearance", "Appearance", Build)
