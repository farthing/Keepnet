-- The splash volume (1.2.31): the sound effects volume while the pole is on (the splash is a
-- sound effect); the player's own comes back when the pole comes off. Silent mode (1.2.31 and
-- 1.2.32) was taken out in 1.2.33: a saved switch from then is forgotten and silences nothing.
local T = {}

local KEY = "F"
local EEL = 13422
local SNAPPER = 6292 -- a trophy fish: a listed rarity, so it has an alert sound

local function Is(name, value)
    return tonumber(Stub.cvars[name]) == tonumber(value)
end

function T.before()
    Stub.cvars.Sound_EnableAllSound = "1"
    Stub.cvars.Sound_SFXVolume = "0.7"
    Stub.cvars.Sound_EnableMusic = "1"
    Stub.cvars.Sound_MusicVolume = "0.4"
end

function T.run(ns)
    Stub.login()
    local settings = ns.settings
    eq(settings.splashVolume, 1, "the splash volume starts at full")
    eq(ns.Sound.ModeName(), "Splash only", "the sound button's word")

    -- A switch saved by 1.2.31/1.2.32 is forgotten at login
    settings.silent = true
    ns = Stub.reload()
    settings = ns.settings
    eq(settings.silent, nil, "a saved silent switch is forgotten")

    settings.splashVolume = 0.35
    Stub.equip(Stub.POLE)
    Stub.advance(0.1)
    check(Is("Sound_SFXVolume", 0.35), "pole on: sound effects at the splash volume")
    check(Is("Sound_EnableAllSound", 1), "and the sound is on")
    settings.splashVolume = 0.6
    ns.Fire("SETTINGS")
    Stub.advance(0.1)
    check(Is("Sound_SFXVolume", 0.6), "moving the slider while fishing changes it at once")

    -- A rare catch still plays its alert
    local soundsBefore = #Stub.sounds + #Stub.soundFiles
    eq(Stub.press(KEY), "cast", "the line goes out")
    Stub.advance(12)
    Stub.reel({ { id = SNAPPER, count = 1 } })
    check(#Stub.sounds + #Stub.soundFiles > soundsBefore, "a rare catch plays its sound")
    eq(rawget(_G, "KeepnetCatchBanner"), nil, "and nothing is written in the middle of the screen")

    Stub.equip(nil)
    Stub.advance(2)
    check(Is("Sound_SFXVolume", 0.7), "pole off: the player's own effects volume is back")
    check(Is("Sound_EnableMusic", 1) and Is("Sound_MusicVolume", 0.4), "and their music")

    -- The live panel's button: two states again
    settings.sound = true
    ns.Sound.NextMode()
    eq(ns.Sound.ModeName(), "Game audio", "Splash only -> Game audio")
    ns.Sound.NextMode()
    eq(ns.Sound.ModeName(), "Splash only", "and back")
end

return T
