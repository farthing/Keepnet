-- Silent mode and the splash volume (1.2.31).
--   Splash volume: the sound effects volume while the pole is on (the splash is a sound effect).
--   Silent mode: the game's sound off altogether while the pole is on, none of Keepnet's alert
--   sounds, and each catch written in the middle of the screen. The player's own sound settings
--   come back when the pole comes off, as always.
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
    eq(settings.silent, false, "silent mode starts off")
    eq(ns.Sound.ModeName(), "Splash only", "the sound button's word")

    -- ------------------------------------------------------------ the splash volume
    settings.splashVolume = 0.35
    Stub.equip(Stub.POLE)
    Stub.advance(0.1)
    check(Is("Sound_SFXVolume", 0.35), "pole on: sound effects at the splash volume")
    check(Is("Sound_EnableAllSound", 1), "and the sound is on")
    settings.splashVolume = 0.6
    ns.Fire("SETTINGS")
    Stub.advance(0.1)
    check(Is("Sound_SFXVolume", 0.6), "moving the slider while fishing changes it at once")

    -- ------------------------------------------------------------ silent mode
    settings.silent = true
    ns.Fire("SETTINGS")
    Stub.advance(0.1)
    check(Is("Sound_EnableAllSound", 0), "silent: the game's sound is off")
    eq(ns.Sound.ModeName(), "Silent", "the sound button says so")

    -- A catch is written on screen, and a rare one plays no sound
    local soundsBefore = #Stub.sounds + #Stub.soundFiles
    eq(Stub.press(KEY), "cast", "the line goes out")
    Stub.advance(12)
    Stub.reel({ { id = EEL, count = 2 } })
    local banner = KeepnetCatchBanner
    check(banner and banner:IsShown(), "the catch is shown on screen")
    eq(banner.text:GetText(), "Caught: |cffffffffStonescale Eel|r x2", "with what came up")
    eq(banner:GetParent(), WorldFrame, "under the world frame, so a hidden interface doesn't hide it")
    Stub.advance(2)
    eq(Stub.press(KEY), "cast", "again")
    Stub.advance(12)
    Stub.reel({ { id = SNAPPER, count = 1 } })
    check(banner.text:GetText():find("10 Pound Mud Snapper", 1, true) ~= nil, "a rare catch is shown too")
    eq(#Stub.sounds + #Stub.soundFiles, soundsBefore, "and no alert sound plays")
    local said = false
    for _, line in ipairs(Stub.chat) do
        if line:find("Rare catch", 1, true) then said = true end
    end
    check(said, "the rare catch is still said in chat")
    -- It goes after a few seconds
    for _ = 1, 6 do
        Stub.advance(1)
        banner:GetScript("OnUpdate")(banner, 1)
    end
    check(not banner:IsShown(), "the line goes after a few seconds")

    -- ------------------------------------------------------------ the pole off: all back
    Stub.equip(nil)
    Stub.advance(2)
    check(Is("Sound_EnableAllSound", 1), "pole off: the sound is on again")
    check(Is("Sound_SFXVolume", 0.7), "the player's own effects volume is back")
    check(Is("Sound_EnableMusic", 1) and Is("Sound_MusicVolume", 0.4), "and their music")

    -- Silent mode alone, with the fishing sound switch off, still silences
    settings.sound = false
    Stub.equip(Stub.POLE)
    Stub.advance(0.1)
    check(Is("Sound_EnableAllSound", 0), "silent works without the fishing sound switch")
    Stub.equip(nil)
    Stub.advance(2)
    check(Is("Sound_EnableAllSound", 1), "and puts it back")

    -- ------------------------------------------------------------ the live panel's button
    settings.sound, settings.silent = true, false
    ns.Sound.NextMode()
    eq(ns.Sound.ModeName(), "Game audio", "Splash only -> Game audio, as before")
    check(not settings.sound and not settings.silent, "game audio: neither switch")
    ns.Sound.NextMode()
    eq(ns.Sound.ModeName(), "Silent", "Game audio -> Silent")
    ns.Sound.NextMode()
    eq(ns.Sound.ModeName(), "Splash only", "Silent -> Splash only")
    check(settings.sound and not settings.silent, "splash only: the fishing sound switch on")

    -- Not silent: a catch isn't announced
    banner:Hide()
    Stub.equip(Stub.POLE)
    Stub.advance(0.1)
    eq(Stub.press(KEY), "cast", "a cast with silent mode off")
    Stub.advance(12)
    Stub.reel({ { id = EEL, count = 1 } })
    check(not banner:IsShown(), "no on-screen line without silent mode")
end

return T
