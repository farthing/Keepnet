-- The strip that hangs under the live panel while a line is out: a bar that runs down with
-- the seconds the line has left, and under it the last three things the line brought up,
-- the newest on top and the older ones fainter. By default only while Keepnet has the game's
-- interface hidden.
local T = {}

local KEY = "F"
local EEL, BASS, MACKEREL, TANGLE, CLAM = 13422, 13756, 6303, 4500, 7973

function T.run(ns)
    Stub.bags = {}
    Stub.login()
    local settings = ns.settings
    settings.lureMode, settings.gear = "off", false
    Stub.equip(Stub.POLE)
    local panel = KeepnetPanel
    local strip = panel.strip
    check(strip ~= nil, "the live panel has a strip under it")
    eq(settings.lineStrip, "hidden", "by default it is for when the interface is hidden")
    check(not strip:IsShown(), "nothing shows with no line out")
    eq(settings.recent1, 100, "the newest catch starts fully visible")
    eq(settings.recent2, 75, "the one before it at three quarters")
    eq(settings.recent3, 50, "and the one before that at half")

    local function Tick() strip:GetScript("OnUpdate")(strip, 0.1) end
    local function Line(index) return tostring(strip.rows[index].name:GetText()) end
    local function Says(index, words)
        return strip.rows[index].name:IsShown() and Line(index):find(words, 1, true) ~= nil
    end
    -- How visible a line is, in percent
    local function Visible(index)
        return math.floor(strip.rows[index].name:GetAlpha() * 100 + 0.5)
    end
    -- A cast and what it brings up (nil: an empty hook), then long enough for the fading
    local function Cast(loot)
        eq(Stub.press(KEY), "cast", "a cast")
        Stub.reel(loot)
        Stub.advance(1.1) -- the moment a late catch would have had
        Tick()
    end

    -- With the interface in sight the game's own cast bar and loot window do the job
    Stub.lineSeconds = 20
    eq(Stub.press(KEY), "cast", "the line goes out")
    check(not strip:IsShown(), "the interface is in sight: no strip")

    -- Asked for always: the line's time shows, and runs down
    settings.lineStrip = "always"
    ns.Fire("SETTINGS")
    panel:GetScript("OnUpdate")(panel, 1.5)
    check(strip:IsShown(), "asked for always: the strip shows while the line is out")
    eq(strip.text:GetText(), "Line out: 20 s", "it says how long the line has left")
    local full = strip.fill.__width
    check(strip.fill:IsShown() and full > 200, "with a full bar")
    Stub.advance(5)
    Tick()
    eq(strip.text:GetText(), "Line out: 15 s", "five seconds on: fifteen left")
    check(math.abs(strip.fill.__width - full * 0.75) < 1, "and three quarters of the bar")
    Stub.advance(4.5)
    Tick()
    eq(strip.text:GetText(), "Line out: 11 s", "the seconds are those still to come, rounded up")
    check(not strip.rows[1].name:IsShown(), "nothing has come up yet")
    eq(strip.__height, 27, "the strip is the bar alone")

    -- A catch: it is listed under the bar, and fades in
    Stub.reel({ { id = EEL, count = 2 } })
    check(strip:IsShown(), "the line is in: the strip stays for what came up")
    check(Says(1, "Stonescale Eel"), "which is listed by name")
    check(Says(1, "x2"), "and how many")
    check(not strip.rows[2].name:IsShown(), "one line for one kind of catch")
    eq(strip.text:GetText(), "|cff9d9d9dLine in|r", "the bar says the line is in")
    check(not strip.fill:IsShown(), "and is empty")
    eq(strip.__height, 27 + 15, "the strip is a line taller")
    eq(Visible(1), 0, "the new line starts out unseen")
    Stub.advance(0.2)
    Tick()
    eq(Visible(1), 50, "is half way in after half its fade")
    eq(strip.rows[1].icon:GetAlpha(), strip.rows[1].name:GetAlpha(), "its picture fades with it")
    Stub.advance(0.3)
    Tick()
    eq(Visible(1), 100, "and then fully visible")

    -- It stays: no clock takes it away
    Stub.advance(2)
    eq(Stub.press(KEY), "cast", "the next cast")
    Tick()
    eq(strip.text:GetText(), "Line out: 20 s", "the new line's time")
    check(Says(1, "Stonescale Eel"), "what the last cast brought up is still there")
    Stub.advance(15)
    Tick()
    check(Says(1, "Stonescale Eel"), "and still there a quarter of a minute on")

    -- An empty hook is a line of the list too: it goes on top, the catch steps down and fades
    Stub.reel(nil)
    Stub.advance(1.1)
    check(Says(1, "Nothing on the line"), "an empty hook says so, on top")
    check(Says(2, "Stonescale Eel"), "the catch before it is now second")
    eq(Visible(1), 0, "the new line fades in")
    eq(Visible(2), 100, "the older one starts from where it was")
    Stub.advance(0.1)
    Tick()
    check(Visible(2) < 100 and Visible(2) > 75, "and is on its way down")
    check(Visible(1) > 0 and Visible(1) < 100, "while the new one is on its way in")
    Stub.advance(0.4)
    Tick()
    eq(Visible(1), 100, "the newest: fully visible")
    eq(Visible(2), 75, "the one before it: three quarters")
    eq(strip.__height, 27 + 30, "two lines")
    check(strip:IsShown(), "the strip stays with the line in: there is something to list")

    -- A third: three lines, each fainter than the one above
    Cast({ { id = BASS, count = 1 } })
    check(Says(1, "Raw Summer Bass") and Says(2, "Nothing on the line") and Says(3, "Stonescale Eel"),
        "the newest on top, the oldest at the bottom")
    eq(Visible(1), 100, "100")
    eq(Visible(2), 75, "75")
    eq(Visible(3), 50, "50")
    eq(strip.__height, 27 + 45, "three lines")

    -- A fourth pushes the oldest off the end
    Cast({ { id = MACKEREL, count = 3 } })
    check(Says(1, "Raw Slitherskin Mackerel") and Says(2, "Raw Summer Bass") and Says(3, "Nothing on the line"),
        "the fourth is on top and the first is gone")
    eq(Visible(3), 50, "the last place is as faint as before")
    eq(strip.__height, 27 + 45, "still three lines")

    -- A cast that brings up two kinds has a line for each (until 1.2.35 they shared one line,
    -- and three kinds did not fit on it)
    Cast({ { id = CLAM, count = 1 }, { id = TANGLE, count = 2 } })
    check(Says(1, "Big-mouth Clam") and not Says(1, "Tangled Fishing Line"), "two kinds from one cast: the first on a line of its own")
    check(Says(2, "Tangled Fishing Line") and Says(2, "x2"), "the second on the next line, with how many")
    eq(Visible(1), 100, "the newest cast's first line is fully visible")
    eq(Visible(2), 100, "and so is its second: a place is a cast, not a line")
    check(Says(3, "Raw Slitherskin Mackerel") and Says(4, "Raw Summer Bass"),
        "the casts before it step down one place, under its lines")
    eq(Visible(3), 75, "the cast before it: three quarters")
    eq(Visible(4), 50, "the one before that: half")
    eq(strip.__height, 27 + 60, "four lines for three casts")

    -- Three kinds from one cast: three lines, none sharing
    Cast({ { id = EEL, count = 1 }, { id = BASS, count = 1 }, { id = MACKEREL, count = 3 } })
    check(Says(1, "Stonescale Eel") and not Says(1, "Raw Summer Bass"), "three kinds: the first alone on its line")
    check(Says(2, "Raw Summer Bass") and Says(3, "Raw Slitherskin Mackerel") and Says(3, "x3"), "the second and third on theirs")
    check(Says(4, "Big-mouth Clam") and Says(5, "Tangled Fishing Line") and Says(6, "Raw Slitherskin Mackerel"),
        "the two casts before it follow, each with its own lines")
    eq(Visible(3), 100, "all three lines of the newest cast are fully visible")
    eq(Visible(5), 75, "the second cast's lines at three quarters")
    eq(Visible(6), 50, "the third cast's at half")
    eq(strip.__height, 27 + 90, "six lines")
    check(not strip.rows[7].name:IsShown(), "and no more than that")
    check(ns.LogText():find("came up: 3 kinds: Stonescale Eel, Raw Summer Bass, Raw Slitherskin Mackerel x3", 1, true) ~= nil,
        "the log says in plain words what the cast brought up")

    -- Four kinds still get a line each
    Cast({ { id = EEL, count = 1 }, { id = BASS, count = 1 }, { id = MACKEREL, count = 3 }, { id = TANGLE, count = 1 } })
    check(Says(4, "Tangled Fishing Line") and not Says(4, "more"), "four kinds: the fourth has its line too")
    check(Says(5, "Stonescale Eel"), "the cast before it starts on the fifth line")

    -- More kinds than that: the first three, and a line saying how many it leaves out
    Cast({ { id = EEL, count = 1 }, { id = BASS, count = 1 }, { id = MACKEREL, count = 3 }, { id = TANGLE, count = 1 },
        { id = CLAM, count = 1 } })
    check(Says(1, "Stonescale Eel") and Says(2, "Raw Summer Bass") and Says(3, "Raw Slitherskin Mackerel"),
        "five kinds: the first three, a line each")
    check(Says(4, "+2 more") and not Says(4, "Big-mouth Clam"), "and a line saying how many it leaves out")
    eq(Visible(4), 100, "which is as visible as the rest of its cast")
    check(Says(5, "Stonescale Eel") and Says(8, "Tangled Fishing Line"), "the four-kind cast before it follows")
    eq(strip.__height, 27 + 11 * 15, "four lines, four lines and three: eleven")
    -- Every line of the list is kept to the strip's width, however many there are
    for index, row in ipairs(strip.rows) do
        eq(row.name.__width, strip.rows[1].name.__width, "line " .. index .. " is as wide as the first")
    end
    check(#strip.rows >= 12, "there are lines enough for three casts of four kinds")

    -- ---------------------------------------------------- skill gains (1.2.47)
    -- The game tells of the point before the loot shows: held, then listed under the catch
    Cast({ { id = EEL, count = 1 } })
    Cast({ { id = CLAM, count = 1 } })
    Cast({ { id = MACKEREL, count = 3 } })
    Stub.skill[1] = Stub.skill[1] + 1
    local rank = Stub.skill[1]
    ns.Skill.Check()
    check(Says(2, "+1 Fishing skill (" .. rank .. ")"), "a point told of after the loot: under the catch that brought it")
    check(Says(1, "Raw Slitherskin Mackerel") and Says(3, "Big-mouth Clam"), "between its cast's catch and the cast before")
    eq(Visible(2), 100, "as visible as its cast")
    check(strip.rows[2].icon:IsShown(), "with a picture")
    check(Says(2, "|cff5555ff+1"), "in the game's blue for skill gains")
    eq(strip.__height, 27 + 4 * 15, "a line more")
    eq(Stub.press(KEY), "cast", "a cast")
    Stub.advance(5)
    Stub.skill[1] = rank + 1
    Stub.fire("CHAT_MSG_SKILL", "Your skill in Fishing has increased.")
    check(Says(2, "+1 Fishing skill (" .. rank .. ")"), "told of before the loot: not put with the cast before")
    Stub.reel({ { id = EEL, count = 1 } })
    Stub.advance(1.1)
    Tick()
    check(Says(1, "Stonescale Eel") and Says(2, "+1 Fishing skill (" .. (rank + 1) .. ")"), "but with the catch it came with")
    check(Says(3, "Raw Slitherskin Mackerel") and Says(4, "+1 Fishing skill (" .. rank .. ")"), "the older gain stepped down with its cast")
    eq(Visible(4), 75, "and faded with it")
    -- The colour is the one the game's chat has for skill messages, also when the player changed it
    local chatTypes = ChatTypeInfo
    ChatTypeInfo = { SKILL = { r = 1, g = 0, b = 0.2 } }
    -- No event told of it: found as the next line goes out, it belongs to the cast before
    Stub.skill[1] = rank + 2
    eq(Stub.press(KEY), "cast", "the next cast finds a rise")
    check(Says(1, "Stonescale Eel") and Says(2, "+2 Fishing skill (" .. (rank + 2) .. ")"), "added to the gain of the cast before")
    check(Says(2, "|cffff0033+2"), "in the colour the chat has now")
    ChatTypeInfo = chatTypes
    Stub.reel(nil)
    Stub.advance(1.1)
    check(Says(1, "Nothing on the line") and not Says(2, "Fishing skill"), "the next cast has none of its own")
    -- Three casts of four kinds and a gain each: every line has room
    for _ = 1, 3 do
        Cast({ { id = EEL, count = 1 }, { id = BASS, count = 1 }, { id = MACKEREL, count = 3 }, { id = TANGLE, count = 1 } })
        Stub.skill[1] = Stub.skill[1] + 1
        ns.Skill.Check()
    end
    check(Says(5, "Fishing skill") and Says(10, "Fishing skill") and Says(15, "Fishing skill"), "the fullest list fits, gains and all")

    -- Back to a line a cast for what follows
    Cast({ { id = CLAM, count = 1 } })
    Cast({ { id = MACKEREL, count = 3 } })
    Cast({ { id = EEL, count = 1 } })
    check(Says(1, "Stonescale Eel") and Says(2, "Raw Slitherskin Mackerel") and Says(3, "Big-mouth Clam"),
        "three plain casts: three lines again")
    eq(strip.__height, 27 + 45, "and the strip is as tall as three")
    check(not strip.rows[4].name:IsShown(), "the lines the big casts used are put away")

    -- How visible each place is, is the player's to set, and shows at once
    settings.recent2, settings.recent3 = 40, 20
    ns.Fire("SETTINGS")
    eq(Visible(2), 40, "the second place as set")
    eq(Visible(3), 20, "the third place as set")
    -- Nothing takes a place out of the list
    settings.recent3 = 0
    ns.Fire("SETTINGS")
    check(strip.rows[2].name:IsShown() and not strip.rows[3].name:IsShown(), "the third place set to nothing: two lines")
    eq(strip.__height, 27 + 30, "and the strip is as tall as two")
    Cast({ { id = BASS, count = 1 } })
    check(Says(1, "Raw Summer Bass") and Says(2, "Stonescale Eel"), "the list goes on, two long")
    settings.recent2, settings.recent3 = 0, 50
    ns.Fire("SETTINGS")
    check(strip.rows[1].name:IsShown() and not strip.rows[2].name:IsShown() and not strip.rows[3].name:IsShown(),
        "the second place set to nothing: only the newest, whatever the third says")
    settings.recent1 = 0
    ns.Fire("SETTINGS")
    check(not strip:IsShown(), "all of it off and the line in: nothing to show")
    eq(Stub.press(KEY), "cast", "a cast")
    Tick()
    check(strip:IsShown() and not strip.rows[1].name:IsShown(), "the line's time still shows, without a list")
    eq(strip.__height, 27, "the bar alone")
    Stub.reel({ { id = EEL, count = 1 } })
    Stub.advance(1.1)
    settings.recent1, settings.recent2, settings.recent3 = 100, 75, 50
    ns.Fire("SETTINGS")
    check(Says(1, "Stonescale Eel") and strip.rows[3].name:IsShown(), "set back: the last three are there again")

    -- The pole put away: the list is done with
    Stub.equip(nil)
    Stub.equip(Stub.POLE)
    check(not strip:IsShown(), "the pole was put away: the list starts empty")

    -- The game keeps the line's times to itself: the strip counts up instead
    Stub.channelTimesHidden = true
    eq(Stub.press(KEY), "cast", "a cast whose times the game won't give")
    Stub.advance(6)
    Tick()
    eq(strip.text:GetText(), "Line out for 6 s", "it counts up instead")
    check(not strip.rows[1].name:IsShown(), "with nothing listed yet")
    Stub.channelTimesHidden = nil
    Stub.reel({ { id = EEL, count = 1 } })
    Stub.advance(1.1)

    -- The default: only while Keepnet has the interface hidden
    settings.lineStrip = "hidden"
    ns.Fire("SETTINGS")
    check(not strip:IsShown(), "back to the default with the interface in sight: no strip")
    settings.hideMode, settings.hideAuto = "all", true
    ns.Fire("SETTINGS")
    eq(Stub.press(KEY), "cast", "a cast that hides the interface")
    eq(ns.HideUI.IsActive(), true, "the interface is hidden")
    check(strip:IsShown(), "so the strip shows")
    eq(strip.text:GetText(), "Line out: 20 s", "with the line's time")
    Stub.reel({ { id = BASS, count = 1 } })
    check(Says(1, "Raw Summer Bass"), "and what came up")
    check(Says(2, "Stonescale Eel"), "over what came up before, while the strip was out of sight")
    ns.HideUI.Show()
    panel:GetScript("OnUpdate")(panel, 1.5)
    check(not strip:IsShown(), "the interface is back: the strip goes")

    -- Switched off
    settings.lineStrip = "off"
    settings.hideMode = "off"
    ns.Fire("SETTINGS")
    eq(Stub.press(KEY), "cast", "a cast with the strip switched off")
    panel:GetScript("OnUpdate")(panel, 1.5)
    check(not strip:IsShown(), "never shows")
    Stub.reel({ { id = EEL, count = 1 } })
    check(not strip:IsShown(), "not for a catch either")

    -- The Screen tab (Appearance until 1.2.42) has the three choices and a slider for each of the three places
    ns.UI.Show("screen")
    ns.UI.Refresh()
    local sliders = ns.UI.recentSliders
    check(sliders ~= nil and #sliders == 3, "three sliders, one for each place")
    eq(sliders[1]:GetValue(), 100, "showing what is set: the newest")
    eq(sliders[3]:GetValue(), 50, "and the oldest")
    eq(sliders[3].value:GetText(), "50%", "with its number beside it")
    sliders[2]:SetValue(60)
    eq(settings.recent2, 60, "moving one sets its place")
    sliders[3]:SetValue(0)
    eq(settings.recent3, 0, "all the way down is nothing")
    eq(sliders[3].value:GetText(), "off", "which reads as off")

    Stub.equip(nil)
    for _, err in ipairs(Stub.errors) do
        check(false, "error caught: " .. err)
    end
end

return T
