-- 1.2.35: faults of the looks found by a review (the same ones as in Keepbag, which shares
-- this code), and what an old version left in the saved file.
--   Cancel in the colour picker puts back the accent chosen before
--   "Later" on the reload question: asked once, and the look on screen goes on being painted
--   a drop-down's list closes with its drop-down
--   a faint line follows the colours chosen afterwards
--   what 1.2.32's probe saved is forgotten
local T = {}

function T.before()
    KeepnetDB = {
        settings = { theme = "keepnet", lureMode = "off", gear = false },
        biteProbe = { { at = 1, events = { "A", "B" } } },
    }
end

local function Close(a, b)
    return type(a) == "number" and math.abs(a - b) < 0.011
end

function T.run(ns)
    Stub.bags = {}
    Stub.login()
    Stub.equip(Stub.POLE) -- (the live panel shows)
    local W, settings = ns.Widgets, ns.settings
    eq(ns.db.biteProbe, nil, "what the old probe saved is forgotten at load")
    eq(KeepnetDB.biteProbe, nil, "in the saved file too")
    eq(W.look, "flat", "(Keepnet's own look)")

    -- ------------------------------------------------------------------ the colour picker
    local got
    W.PickColor(0.1, 0.2, 0.3, function(r, g, b, cancelled) got = { r, g, b, cancelled } end)
    ColorPickerFrame.picked = { 1, 0, 0 }
    ColorPickerFrame.info.swatchFunc()
    check(got[1] == 1 and got[4] == nil, "a colour picked is passed on as one picked")
    ColorPickerFrame.info.cancelFunc()
    check(Close(got[1], 0.1) and Close(got[3], 0.3) and got[4] == true, "Cancel gives the old colour and says it is a cancel")

    -- The Appearance tab's swatch
    ns.UI.Show("appearance")
    local swatch
    local snapshot = {}
    for i, frame in ipairs(Stub.frames) do snapshot[i] = frame end
    for _, frame in ipairs(snapshot) do
        local enter = frame.__scripts and frame.__scripts.OnEnter
        if not swatch and enter and frame.__scripts.OnClick and frame.color and Stub.visible(frame) then
            GameTooltip:SetText("")
            pcall(enter, frame)
            if GameTooltip:GetText() == "Pick your own accent colour" then swatch = frame end
        end
    end
    check(swatch ~= nil, "(the accent's swatch is on the Appearance tab)")
    if swatch then
        eq(settings.accentMode, "theme", "(the look's own accent)")
        local accent = { W.COLORS.accent[1], W.COLORS.accent[2], W.COLORS.accent[3] }
        swatch.__scripts.OnClick(swatch, "LeftButton")
        ColorPickerFrame.picked = { 1, 0, 0 }
        ColorPickerFrame.info.swatchFunc()
        eq(settings.accentMode, "custom", "(a colour dragged to is shown at once)")
        ColorPickerFrame.info.cancelFunc()
        eq(settings.accentMode, "theme", "Cancel puts back the look's own accent")
        eq(settings.accentColor, nil, "with no colour of my own left behind")
        check(Close(W.COLORS.accent[1], accent[1]) and Close(W.COLORS.accent[2], accent[2]), "and it is the one on screen")
    end

    -- ------------------------------------------------------------------ "Later" on the reload question
    Stub.popup, Stub.reloads = nil, 0
    settings.theme = "win95"
    W.ApplyTheme()
    eq(Stub.popup, "KEEPNET_RELOAD_FOR_THEME", "a look drawn another way asks to reload")
    eq(W.look, "flat", "(the look on screen stays until then)")
    Stub.popup = nil
    settings.panelOpacity = 0.5
    W.ApplyTheme()
    eq(Stub.popup, nil, "another change does not ask again")
    check(Close(W.opacity.panel, 0.5), "and is taken up by the look on screen")
    check(Close(KeepnetPanel.__backdrop[4], 0.5), "the live panel shows it")
    settings.borders = false
    W.ApplyTheme()
    eq(Stub.popup, nil, "nor the next one")
    eq(W.COLORS.border[4], 0, "which works too")
    settings.borders, settings.panelOpacity = true, 0.94
    settings.theme = "forever"
    W.ApplyTheme()
    eq(Stub.popup, "KEEPNET_RELOAD_FOR_THEME", "choosing yet another look asks again")
    Stub.popup = nil
    settings.theme = "keepnet"
    W.ApplyTheme()
    eq(Stub.popup, nil, "going back to the look on screen asks nothing")
    settings.theme = "win95"
    W.ApplyTheme()
    eq(Stub.popup, "KEEPNET_RELOAD_FOR_THEME", "and the other look, chosen again, asks again")
    settings.theme = "keepnet"
    W.ApplyTheme()
    eq(Stub.reloads, 3, "(three questions in all)")

    -- ------------------------------------------------------------------ a drop-down's list
    local function Options() return { { value = 1, text = "One" }, { value = 2, text = "Two" } } end
    local first = W.Dropdown(UIParent, 120, Options)
    local second = W.Dropdown(UIParent, 120, Options)
    first.__scripts.OnClick(first, "LeftButton")
    local list
    for _, frame in ipairs(Stub.frames) do
        if rawget(frame, "catcher") and rawget(frame, "rows") then list = frame end
    end
    check(list ~= nil and list.catcher:IsShown(), "(the list is open)")
    first:Hide() -- (as when its window closes)
    check(not list.catcher:IsShown(), "the list closes with its drop-down")
    first:Show()
    second.__scripts.OnClick(second, "LeftButton")
    first:Hide()
    check(list.catcher:IsShown(), "another drop-down's list is left alone")
    second.__scripts.OnClick(second, "LeftButton")
    check(not list.catcher:IsShown(), "(closed again)")

    -- ------------------------------------------------------------------ Windows 95: a faint line follows the colours
    KeepnetDB.settings.theme = "win95"
    ns = Stub.reload()
    W, settings = ns.Widgets, ns.settings
    eq(W.look, "retro", "(Windows 95)")
    Stub.equip(Stub.POLE)
    local rule = KeepnetPanel.titleRule
    check(rule ~= nil and rule.__color ~= nil, "(the line under the live panel's title)")
    local before = ns.Retro.Shade()
    eq(rule.__color[1], before, "(in the shade of the colours in use)")
    local other
    for _, scheme in ipairs(W.Theme("win95").schemes) do
        W.SetScheme(W.Theme("win95"), scheme.key)
        W.ApplyTheme()
        if ns.Retro.Shade() ~= before then other = scheme.key break end
    end
    if other then
        eq(rule.__color[1], ns.Retro.Shade(), "it takes the shade of the colours chosen now (" .. other .. ")")
    else
        check(true, "(every Windows 95 scheme has the same shade: nothing to follow)")
    end
    eq(#Stub.errors, 0, "no errors: " .. tostring(Stub.errors[1]))
end

return T
