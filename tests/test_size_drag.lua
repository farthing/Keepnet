-- Every window's size by the mouse (1.2.38): the right button held on the window's own
-- background and dragged. The main window and the live panel write the same setting as their
-- slider on the Appearance tab; the "Report a problem" window has a size of its own.
local T = {}

-- (the pointer's place is in screen dots; the travel given here is in the interface's measure)
local function RightDrag(frame, W, dx, dy)
    Stub.cursor = { 500, 500 }
    Stub.mouseDown = true
    frame:GetScript("OnMouseDown")(frame, "RightButton")
    Stub.cursor = { 500 + dx * Stub.uiScale, 500 + dy * Stub.uiScale }
    W.ScaleFollow()
    Stub.mouseDown = false
    frame:GetScript("OnMouseUp")(frame, "RightButton")
end

function T.run(ns)
    local W = ns.Widgets
    Stub.login()

    -- -------------------------------------------------------------------- the main window
    ns.UI.Show("session")
    local window = KeepnetWindow
    eq(window:GetScale(), 1, "the window opens at its own size")
    Stub.cursor = { 500, 500 }
    Stub.mouseDown = true
    window:GetScript("OnMouseDown")(window, "LeftButton")
    check(not W.Scaling(), "the left button does not size")
    Stub.mouseDown = false

    RightDrag(window, W, 60, -20)
    eq(ns.settings.windowScale, 1.2, "80 of travel adds 0.20 to the window's size setting")
    eq(window:GetScale(), 1.2, "and the window takes it")
    RightDrag(window, W, 5000, 0)
    eq(ns.settings.windowScale, 1.5, "never past the largest the slider allows")
    RightDrag(window, W, -5000, 0)
    eq(ns.settings.windowScale, 0.7, "nor under the smallest")

    -- The button let go somewhere the window never hears of: the next look at the pointer ends it
    Stub.cursor = { 500, 500 }
    Stub.mouseDown = true
    window:GetScript("OnMouseDown")(window, "RightButton")
    check(W.Scaling(), "sizing while the right button is held")
    Stub.cursor = { 500 + 40 * Stub.uiScale, 500 }
    W.ScaleFollow()
    eq(window:GetScale(), 0.8, "the window follows the pointer at once")
    Stub.mouseDown = false
    W.ScaleFollow()
    check(not W.Scaling(), "the button no longer down: the sizing is over")
    eq(ns.settings.windowScale, 0.8, "with the size it had")

    -- Not in combat
    Stub.lockdown = true
    Stub.mouseDown = true
    window:GetScript("OnMouseDown")(window, "RightButton")
    check(not W.Scaling(), "no sizing in combat")
    Stub.lockdown, Stub.mouseDown = false, false

    -- The Appearance tab's slider shows the size the mouse gave
    ns.UI.Show("appearance")
    RightDrag(window, W, 80, 0)
    eq(ns.settings.windowScale, 1, "back to 100% by the mouse")

    -- --------------------------------------------------------------------- the log window
    ns.LogWindow.Show()
    eq(KeepnetLogWindow:GetScale(), 1, "the log window opens at its own size")
    RightDrag(KeepnetLogWindow, W, 0, -80)
    eq(ns.settings.logScale, 1.2, "down: bigger, kept in a setting of its own")
    eq(KeepnetLogWindow:GetScale(), 1.2, "and the log window takes it")
    eq(window:GetScale(), 1, "the main window keeps its own")

    -- --------------------------------------------------------------------- the live panel
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    local panel = KeepnetPanel
    check(panel ~= nil and panel:IsShown(), "the live panel is out")
    eq(ns.settings.panelScale, 1, "the live panel at its own size")
    RightDrag(panel, W, 120, 0)
    eq(ns.settings.panelScale, 1.3, "the live panel writes the setting its slider has")
    eq(panel:GetScale(), 1.3, "and takes it")
    check(ns.db.panel and ns.db.panel.point == "TOPLEFT", "its place is saved with the new size")
    -- One of its rows is a place to hold it by as well
    local row = panel.kit.rows[1]
    RightDrag(row, W, -40, 0)
    eq(ns.settings.panelScale, 1.2, "a row of the panel sizes the panel")
    -- A locked panel stays as it is
    ns.settings.panelLocked = true
    RightDrag(panel, W, 120, 0)
    eq(ns.settings.panelScale, 1.2, "a locked panel is not sized")
    ns.settings.panelLocked = false
end

return T
