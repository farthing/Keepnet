-- The player's music and ambience must come back at their own volume after fishing.
-- 1.2.29 put the volumes back before the switches; flipping a switch restarts the game's sound
-- system and throws a volume set earlier in that frame away (the stand-in game does the same),
-- so a player's music and ambience came back switched on at volume 0, and the next time
-- fishing started that 0 was saved as theirs.
local T = {}

local function Is(name, value)
    return tonumber(Stub.cvars[name]) == tonumber(value)
end

local function Said(text)
    for _, line in ipairs(Stub.chat) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

local function Logged(text)
    local log = KeepnetDB.log or {}
    for _, line in ipairs(log) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

function T.before()
    -- A player who plays with music, ambience and dialog on
    Stub.cvars.Sound_EnableMusic = "1"
    Stub.cvars.Sound_MusicVolume = "0.4"
    Stub.cvars.Sound_EnableAmbience = "1"
    Stub.cvars.Sound_AmbienceVolume = "0.6"
    Stub.cvars.Sound_EnableDialog = "1"
    Stub.cvars.Sound_DialogVolume = "1"
end

function T.run(ns)
    Stub.login()
    eq(ns.fishing, false, "login without the pole")

    -- ------------------------------------------------------------ fishing and back, twice
    for round = 1, 2 do
        Stub.equip(Stub.POLE)
        check(Is("Sound_EnableMusic", 0) and Is("Sound_MusicVolume", 0), round .. ": pole on, music off")
        eq(ns.db.soundBackup.Sound_MusicVolume, "0.4", round .. ": the player's music volume is saved, not 0")
        eq(ns.db.soundBackup.Sound_AmbienceVolume, "0.6", round .. ": and the ambience volume")
        Stub.equip(nil)
        Stub.advance(2)
        check(Is("Sound_EnableMusic", 1) and Is("Sound_MusicVolume", 0.4), round .. ": pole off, music back at 0.4")
        check(Is("Sound_EnableAmbience", 1) and Is("Sound_AmbienceVolume", 0.6), round .. ": ambience back at 0.6")
        check(Is("Sound_EnableDialog", 1) and Is("Sound_DialogVolume", 1), round .. ": dialog back")
        eq(ns.db.soundBackup, nil, round .. ": nothing left to put back")
        eq(ns.db.soundCheck, nil, round .. ": nothing left to check")
    end
    check(Logged("Sound: fishing sound on"), "the log says when the fishing sound went on")
    check(Logged("Sound: the player's own put back"), "and when the player's own came back")

    -- ----------------------------------- the game drops a volume anyway: it is set again
    -- (a listener after Keepnet's own changes the value in the frame of the putting back)
    local afterPutBack
    ns.On("MODE", function(on)
        if not on and afterPutBack then afterPutBack() end
    end)
    afterPutBack = function() Stub.cvars.Sound_MusicVolume = "0" end -- thrown away by the game
    Stub.equip(Stub.POLE)
    Stub.equip(nil)
    Stub.advance(2)
    check(Is("Sound_MusicVolume", 0.4), "a dropped music volume is set again a frame later")
    check(Logged("did not stick"), "the log says it did not stick")

    -- ... but a value that is no longer the fishing one (the player's own change) is left alone
    afterPutBack = function() Stub.cvars.Sound_MusicVolume = "0.25" end
    Stub.equip(Stub.POLE)
    Stub.equip(nil)
    Stub.advance(2)
    check(Is("Sound_MusicVolume", 0.25), "the player's own change is left alone")
    afterPutBack = nil
    Stub.cvars.Sound_MusicVolume = "0.4"

    -- ---------------------------- "Game audio": fishing doesn't touch the sound at all
    ns.settings.sound = false
    local before = {}
    for name, value in pairs(Stub.cvars) do before[name] = value end
    Stub.equip(Stub.POLE)
    Stub.advance(1)
    for name, value in pairs(before) do
        if name:find("^Sound_") then eq(Stub.cvars[name], value, "game audio: " .. name .. " untouched") end
    end
    eq(ns.db.soundBackup, nil, "game audio: nothing saved")
    Stub.equip(nil)
    Stub.advance(2)
    ns.settings.sound = true

    -- ------------------ logging out while fishing, and the game drops a volume on the way
    Stub.equip(Stub.POLE)
    Stub.equip(nil) -- no pole at the next login
    Stub.equip(Stub.POLE)
    Stub.fire("PLAYER_LOGOUT")
    check(Is("Sound_MusicVolume", 0.4), "logout: music volume put back")
    Stub.cvars.Sound_AmbienceVolume = "0" -- dropped as the game closed
    check(ns.db.soundCheck ~= nil, "logout: the values put back wait for a check at the next login")
    Stub.mainHand = nil
    ns = Stub.reload()
    Stub.advance(2)
    check(Is("Sound_AmbienceVolume", 0.6), "next login: the dropped ambience volume is set again")
    eq(ns.db.soundCheck, nil, "next login: the check is done")

    -- ... and logging in with the pole still on keeps the player's own, not the 0
    Stub.equip(Stub.POLE)
    Stub.fire("PLAYER_LOGOUT")
    Stub.cvars.Sound_MusicVolume = "0"
    ns = Stub.reload()
    Stub.advance(2)
    eq(ns.fishing, true, "logged in with the pole on")
    eq(ns.db.soundBackup.Sound_MusicVolume, "0.4", "the saved music volume is the player's, not the dropped 0")
    Stub.equip(nil)
    Stub.advance(2)
    check(Is("Sound_MusicVolume", 0.4), "and it comes back when the pole goes")

    -- ----------------------- left behind by 1.2.29: music and ambience on at volume 0
    Stub.cvars.Sound_MusicVolume = "0"
    Stub.cvars.Sound_AmbienceVolume = "0"
    Stub.chat = {}
    ns = Stub.reload()
    Stub.advance(2)
    check(Said("Your music and ambience is switched on but its volume is at 0"), "said once at login")
    eq(Stub.cvars.Sound_MusicVolume, "0", "nothing changed without asking")
    SlashCmdList.KEEPNET("sound")
    check(Is("Sound_MusicVolume", 0.4) and Is("Sound_AmbienceVolume", 0.6), "/kn sound: the game's default volumes")
    check(Said("back at the game's default"), "/kn sound says what it did")
    Stub.cvars.Sound_MusicVolume = "0"
    Stub.chat = {}
    ns = Stub.reload()
    Stub.advance(2)
    check(not Said("volume is at 0"), "the note is said only once")
    Stub.cvars.Sound_MusicVolume = "0.4"

    for _, err in ipairs(Stub.errors) do
        check(false, "error caught: " .. err)
    end
end

return T
