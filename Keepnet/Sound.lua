-- Keepnet: the fishing sound profile. While fishing mode is on, sound effects (the splash)
-- are at full volume and music, ambience and dialog are off, so the bite is easy to hear.
--
-- The player's own values are written to the saved data BEFORE anything is changed, and put
-- back when fishing mode ends, on logout, and at the next login if the game crashed in between.
--
-- Which settings to change follows Classic Fishing Companion and Fishing Buddy; saving the
-- originals first and applying twice follows Classic Fishing Companion's notes. See CREDITS.md.
--
-- Turning a sound switch on or off restarts the game's sound system, and a volume set just
-- before that in the same frame can be thrown away. Before 1.2.30 the volumes were put back
-- first and the switches after, so a player's music and ambience came back switched on at
-- volume 0, and the next time fishing started that 0 was saved as the player's own. So now:
-- switches first, volumes after, and a frame later every value is looked at again and set
-- once more if it is still on the fishing value. Every change goes in Keepnet's log.
--
-- Limit: the splash is an ordinary sound effect. Game settings can't separate it from spells,
-- creatures or other anglers' bobbers, and an addon can't set the volume of one game sound.
-- So the splash volume (1.2.31) is the sound effects volume while fishing: with music,
-- ambience and dialog off, that is mostly the splash. Keepnet's own alerts play on the master
-- channel, so they don't follow it.
--
-- Silent mode (1.2.31): the same, with the game's sound switched off altogether while the pole
-- is on (the player's own settings come back as always); Keepnet plays none of its alerts and
-- shows every catch on screen instead (Alerts.lua).
local _, ns = ...
local Util = ns.Util

local Sound = {}
ns.Sound = Sound

-- Whether the sound is Keepnet's while the pole is on: the fishing sound, or silent mode
function Sound.Wanted()
    return (ns.settings.sound or ns.settings.silent) and true or false
end

-- The live panel's sound button and the log's words for it
function Sound.ModeName(settings)
    settings = settings or ns.settings
    if settings.silent then return "Silent" end
    return settings.sound == false and "Game audio" or "Splash only"
end

-- The live panel's button goes round: Splash only, Game audio, Silent (one press from Splash
-- only is Game audio, as before silent mode came)
function Sound.NextMode()
    local settings = ns.settings
    if settings.silent then
        settings.silent, settings.sound = false, true
    elseif settings.sound then
        settings.sound = false
    else
        settings.silent = true
    end
end

-- In this order: turn sound on before setting volumes
local function Profile()
    return {
        { "Sound_EnableAllSound", ns.settings.silent and "0" or "1" },
        { "Sound_EnableSFX", "1" },
        { "Sound_MasterVolume", tostring(ns.settings.masterVolume or 1) },
        { "Sound_SFXVolume", tostring(ns.settings.splashVolume or 1) },
        { "Sound_EnableMusic", "0" },
        { "Sound_MusicVolume", "0" },
        { "Sound_EnableAmbience", "0" },
        { "Sound_AmbienceVolume", "0" },
        { "Sound_EnableDialog", "0" },
        { "Sound_DialogVolume", "0" },
        { "Sound_EnableErrorSpeech", "0" },
        { "Sound_EnableEmoteSounds", "0" },
        { "Sound_EnablePetSounds", "0" },
        -- The splash must be heard with another window in front
        { "Sound_EnableSoundWhenGameIsInBG", "1" },
    }
end

-- The fishing values by name
local function FishingValues()
    local values = {}
    for _, entry in ipairs(Profile()) do values[entry[1]] = entry[2] end
    return values
end

local function IsVolume(name)
    return name:find("Volume", 1, true) ~= nil
end

local function Same(a, b)
    if a == nil or b == nil then return a == b end
    a, b = tostring(a), tostring(b)
    if a == b then return true end
    local x, y = tonumber(a), tonumber(b)
    return x ~= nil and y ~= nil and math.abs(x - y) < 0.001
end

-- "Music 1, MusicVolume 0.4, ...": for the log, in a steady order
local function Describe(values)
    local names = {}
    for name in pairs(values) do names[#names + 1] = name end
    table.sort(names)
    local parts = {}
    for _, name in ipairs(names) do
        parts[#parts + 1] = name:gsub("^Sound_", ""):gsub("^Enable", "") .. " " .. tostring(values[name])
    end
    return table.concat(parts, ", ")
end

-- The sound settings Keepnet touches, as they are now (for the log and the report's header)
function Sound.Describe()
    local now = {}
    for _, entry in ipairs(Profile()) do
        local value = Util.GetCVar(entry[1])
        if value ~= nil then now[entry[1]] = value end
    end
    return Describe(now)
end

function Sound.IsApplied()
    return ns.db.soundBackup ~= nil
end

-- Switches first, volumes after, so no switch flips after a volume is set (see the top)
local function Set(profile)
    for _, entry in ipairs(profile) do
        if not IsVolume(entry[1]) then Util.SetCVar(entry[1], entry[2]) end
    end
    for _, entry in ipairs(profile) do
        if IsVolume(entry[1]) then Util.SetCVar(entry[1], entry[2]) end
    end
end

-- Puts saved values back: switches first, then volumes (see the top of the file)
local function PutBack(values)
    for name, value in pairs(values) do
        if not IsVolume(name) then Util.SetCVar(name, value) end
    end
    for name, value in pairs(values) do
        if IsVolume(name) then Util.SetCVar(name, value) end
    end
end

-- The values just put back are kept in KeepnetDB.soundCheck until they are seen to have
-- stuck. Anything still on its fishing value is set again; something the player has changed
-- since is left alone. At logout there is no next frame, so the check waits for the next
-- login. Returns the names that were set again.
function Sound.Check(final)
    local check = ns.db and ns.db.soundCheck
    if not check then return {} end
    if Sound.IsApplied() then
        -- Fishing again already: the saved copy is the one in soundBackup now
        ns.db.soundCheck = nil
        return {}
    end
    local fishing = FishingValues()
    local again = {}
    for name, value in pairs(check) do
        local now = Util.GetCVar(name)
        if now ~= nil and not Same(now, value) and Same(now, fishing[name]) then
            again[name] = value
        end
    end
    if next(again) then
        PutBack(again)
        ns.Log("Sound: did not stick, set again:", Describe(again))
    end
    if final or not next(again) then
        ns.db.soundCheck = nil
        if final and next(again) then
            local still = {}
            for name, value in pairs(again) do
                if not Same(Util.GetCVar(name), value) then still[name] = value end
            end
            if next(still) then ns.Log("Sound: still not back:", Describe(still)) end
        end
    end
    return again
end

function Sound.Restore()
    local backup = ns.db.soundBackup
    if not backup then return end
    PutBack(backup)
    ns.Log("Sound: the player's own put back:", Describe(backup))
    ns.db.soundBackup = nil
    ns.db.soundCheck = backup
    -- Look again on the next frame, and once more a moment later
    C_Timer.After(0, function()
        local again = Sound.Check(false)
        if next(again) then
            C_Timer.After(0.5, function() Sound.Check(true) end)
        end
    end)
end

function Sound.Apply()
    if not Sound.Wanted() then
        Sound.Restore()
        return
    end
    local profile = Profile()
    local fishing = FishingValues()
    local backup = ns.db.soundBackup or {}
    -- Values put back a moment ago (or at the last logout) and not yet seen to stick: where
    -- the game still shows the fishing value, the player's own is the one that was put back
    local check = not ns.db.soundBackup and ns.db.soundCheck or nil
    ns.db.soundCheck = nil
    local saved = false
    for _, entry in ipairs(profile) do
        local name = entry[1]
        if backup[name] == nil then
            local current = Util.GetCVar(name)
            if current ~= nil then
                if check and check[name] ~= nil and Same(current, fishing[name]) then
                    current = check[name]
                end
                backup[name] = current
                saved = true
            end
        end
    end
    -- Saved before the first change: a crash from here on can still be undone at next login
    ns.db.soundBackup = backup
    if saved then ns.Log("Sound: fishing sound on, the player's own saved:", Describe(backup)) end
    Set(profile)
    -- Turning sound on restarts the sound system, which can drop a value set in the same
    -- frame, so set them once more on the next frame
    C_Timer.After(0, function()
        if ns.fishing and Sound.Wanted() and ns.db.soundBackup then
            Set(Profile())
        end
    end)
end

-- Music or ambience switched on at volume 0 is what Keepnet before 1.2.30 could leave behind.
-- Said once per account, with the way back; nothing is changed without the player asking.
local DEFAULT_VOLUME = { Sound_MusicVolume = "0.4", Sound_AmbienceVolume = "0.6", Sound_DialogVolume = "1" }
local SILENT = {
    { "Sound_EnableMusic", "Sound_MusicVolume", "music" },
    { "Sound_EnableAmbience", "Sound_AmbienceVolume", "ambience" },
    { "Sound_EnableDialog", "Sound_DialogVolume", "dialog" },
}

local function Silenced()
    local found = {}
    for _, entry in ipairs(SILENT) do
        if Same(Util.GetCVar(entry[1]), "1") and Same(Util.GetCVar(entry[2]), "0") then
            found[#found + 1] = entry
        end
    end
    return found
end

function Sound.Unsilence()
    local found = Silenced()
    if #found == 0 then
        Util.Print("Music, ambience and dialog are not stuck at 0: nothing to do.")
        return
    end
    local names = {}
    for _, entry in ipairs(found) do
        Util.SetCVar(entry[2], DEFAULT_VOLUME[entry[2]])
        names[#names + 1] = entry[3]
    end
    ns.Log("Sound: /kn sound set back to the game's default volume:", table.concat(names, ", "))
    Util.Print(("The %s volume is back at the game's default. Fine-tune it in Options > Sound.")
        :format(table.concat(names, " and ")))
end

local function SayIfSilenced()
    if ns.db.soundNoteShown or Sound.IsApplied() or ns.fishing then return end
    local found = Silenced()
    if #found == 0 then return end
    local names = {}
    for _, entry in ipairs(found) do names[#names + 1] = entry[3] end
    ns.db.soundNoteShown = true
    ns.Log("Sound: switched on at volume 0:", table.concat(names, ", "))
    Util.Print(("Your %s is switched on but its volume is at 0. Keepnet before 1.2.30 could leave "
        .. "it like that after fishing. Type /kn sound to set it back to the game's default, or "
        .. "move the slider in Options > Sound."):format(table.concat(names, " and ")))
end

-- Where the sound stands when the game starts, before Keepnet has changed anything
ns.On("INIT", function()
    ns.Log("Sound at login:", Sound.Describe(),
        ns.db.soundBackup and "(a fishing sound backup is waiting)" or "")
end)

ns.On("MODE", function(on)
    if on then
        Sound.Apply()
    elseif Sound.IsApplied() then
        Sound.Restore()
    else
        -- At login: a check left from the last logout, with no fishing since
        Sound.Check(true)
    end
    if not on then
        -- After the checks above have had their frames
        C_Timer.After(1, SayIfSilenced)
    end
end)

ns.On("SETTINGS", function()
    if ns.fishing then Sound.Apply() end
end)

-- The game writes its settings file on logout: make sure it writes the player's own values
ns.On("LOGOUT", Sound.Restore)
