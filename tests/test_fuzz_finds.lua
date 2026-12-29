-- What the fuzzer found (fuzz.lua, fuzz.py): one check for every cause that was fixed.
local T = {}

local KEY = "F"
local HEAD, HANDS = 1, 10
local HELM, GLOVES, OTHER_GLOVES = 10000, 10001, 10003
local HAT, FISHING_GLOVES = 19972, 15405
local EEL, TRUNK, CLAM, CLOTH, BAR = 13422, 21113, 7973, 4338, 3860
local SWORD = 900010 -- the weapon in hand while not fishing

-- The character is dead; the game doesn't change clothing just now; it does, but a moment later
local dead, refused, late = false, false, false

function T.before()
    Stub.items[OTHER_GLOVES] = { "Other Gloves", 1, 1, 4, 1, 0, nil, { equipLoc = "INVTYPE_HAND" } }
    function UnitIsDeadOrGhost() return dead end
    -- The game refuses a change of clothing to a dead character
    local equip = C_Item.EquipItemByName
    function C_Item.EquipItemByName(item, slot)
        if dead or refused then return end
        if late then return C_Timer.After(0.8, function() equip(item, slot) end) end
        return equip(item, slot)
    end
    -- A question is not answered by itself: the test does that
    function StaticPopup_Show(which, _, _, data) Stub.popup, Stub.popupData = which, data end
    -- Nothing is the target to interact with
    function UnitGUID(unit) return unit == "player" and "Player-1-00000001" or nil end
end

function T.run(ns)
    local function Said(text)
        for _, line in ipairs(Stub.chat) do
            if tostring(line):find(text, 1, true) then return true end
        end
        return false
    end
    local function Fresh()
        ns = Stub.reload()
        ns.settings.lureMode = "off"
    end
    Stub.auction = { [EEL] = 41800, [BAR] = 30000 }
    Stub.equipped = { [HEAD] = HELM, [HANDS] = GLOVES }
    Stub.bags = { [HAT] = 1, [FISHING_GLOVES] = 1, [OTHER_GLOVES] = 1 }
    Stub.login()
    ns.settings.lureMode = "off"

    -- ------------------------------------------------- /kn bobber with nothing targeted
    ns.BobberMark.Report()
    check(Said("soft interact target: ") and not Said("error: nil"), "no target is not called an error")

    -- --------------------------------------------- dead when the player's own gear is due
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    eq(Stub.equipped[HEAD], HAT, "the fishing hat is on")
    Stub.enterCombat()
    Stub.equip(SWORD) -- the weapon back in hand, in the fight
    dead = true
    Stub.leaveCombat()
    Stub.advance(8)
    eq(Stub.equipped[HEAD], HAT, "dead: nothing can be changed")
    check(ns.char.gearSwap and ns.char.gearSwap[HEAD], "dead: what the hat replaced is still known")
    Fresh() -- (and by a reload before the release)
    dead = false
    Stub.fire("PLAYER_UNGHOST")
    Stub.advance(1.5)
    eq(Stub.equipped[HEAD], HELM, "alive again: the player's own helm is back on")
    eq(Stub.equipped[HANDS], GLOVES, "and the gloves")
    eq(ns.char.gearSwap, nil, "and nothing is left to put back")

    -- ------------------------------------------------- the game not doing it at once
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    refused = true
    Stub.equip(SWORD)
    Stub.advance(1.5)
    refused = false
    Stub.advance(2)
    eq(Stub.equipped[HEAD], HELM, "refused once: asked for again")
    eq(ns.char.gearSwap, nil, "until it is done")

    -- -------------------------------------------------- a slot left alone, refused as well
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    refused = true
    ns.Gear.Choose(HEAD, false)
    refused = false
    Stub.equip(SWORD)
    Stub.advance(2)
    eq(Stub.equipped[HEAD], HELM, "left alone while the game refused: the helm is back with the pole off")
    ns.Gear.Choose(HEAD, nil)

    -- ---------------------------- the pole off before the fishing gear asked for is on
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    ns.Gear.Choose(HANDS, false)
    eq(Stub.equipped[HANDS], GLOVES, "a slot left alone has the player's own on")
    late = true
    ns.Gear.Choose(HANDS, nil)
    Stub.mainHand = SWORD
    ns.Core.UpdateMode()
    Stub.advance(0.5)
    eq(ns.fishing, false, "the pole is off")
    eq(Stub.equipped[HANDS], GLOVES, "the pole is off and the fishing gloves are still on their way")
    late = false
    Stub.advance(6)
    eq(Stub.equipped[HANDS], GLOVES, "they came, and the player's own went back on over them")
    eq(ns.char.gearSwap, nil, "with nothing left to put back")

    -- ------------------------------------------- fishing gear turned off during a fight
    Stub.equip(Stub.POLE)
    Stub.advance(1.5)
    Stub.enterCombat()
    ns.settings.gear = false
    ns.Fire("SETTINGS")
    eq(Stub.equipped[HEAD], HAT, "in combat nothing changes")
    Stub.leaveCombat()
    Stub.advance(1.5)
    eq(Stub.equipped[HEAD], HELM, "after it the player's own helm is back, the pole still on")
    ns.settings.gear = true
    ns.Fire("SETTINGS")
    Stub.advance(1.5)
    eq(Stub.equipped[HANDS], FISHING_GLOVES, "turned on again: the fishing gloves are back on")
    refused = true
    ns.settings.gear = false
    ns.Fire("SETTINGS")
    ns.settings.gear = true
    ns.Fire("SETTINGS")
    refused = false
    Stub.advance(6)
    eq(Stub.equipped[HANDS], FISHING_GLOVES, "off and on again before the game had done it: they stay on")

    -- -------------------------------------------- the player changes a slot by hand
    C_Item.EquipItemByName(OTHER_GLOVES, HANDS)
    Stub.fire("PLAYER_EQUIPMENT_CHANGED", HANDS, true)
    ns.Gear.Equip()
    Stub.advance(1.5)
    eq(Stub.equipped[HANDS], FISHING_GLOVES, "the fishing gloves go over the new ones")
    Stub.equip(SWORD)
    Stub.advance(1.5)
    eq(Stub.equipped[HANDS], OTHER_GLOVES, "and the new ones come back, not the ones before them")
    ns.settings.gear = false
    Stub.equip(Stub.POLE)

    -- ------------------------------------- a trunk closed half full and opened again
    local function Catch(id, count)
        Stub.advance(2)
        Stub.press(KEY)
        Stub.nextLoot = { { id = id, count = count or 1 } }
        Stub.press(KEY)
        Stub.nextLoot = nil
        Stub.bags[id] = (Stub.bags[id] or 0) + (count or 1)
        Stub.fire("BAG_UPDATE_DELAYED")
    end
    Catch(TRUNK, 2)
    local session = ns.Sessions.Current()
    local window = Stub.open(TRUNK, { { id = CLOTH, count = 3 }, { id = BAR, count = 1 } })
    window.take(1) -- the bags are full
    window.close()
    Stub.advance(1)
    window = Stub.open(TRUNK, { { id = BAR, count = 1 } })
    window.take()
    Stub.advance(20)
    eq(session.opened[CLOTH].count, 3, "what was taken the first time is counted once")
    eq(session.opened[BAR].count, 1, "what was taken the second time is counted once")
    eq(session.items[TRUNK].opened, 1, "and one trunk was opened, not two")

    -- --------------------------------- the game naming the catch only on its second event
    -- (a clam whose tooltip doesn't say it opens, and nothing else in the bags that does)
    Stub.bags[TRUNK] = 0
    Catch(CLAM)
    session = ns.Sessions.Current()
    Stub.lateSource = true
    window = Stub.open(CLAM, { { id = CLOTH, count = 2 } })
    Stub.lateSource = false
    window.take()
    Stub.advance(20)
    eq(session.items[CLAM].opened, 1, "named late: the clam still counts as opened")
    eq(session.opened[CLOTH].count, 5, "and what came out of it is counted")

    -- ----------------------------- a catch left in the window over the New session button
    Fresh()
    Stub.advance(2)
    Stub.press(KEY)
    Stub.keepLootOpen, Stub.nextLoot = true, { { id = EEL, count = 2 } }
    Stub.press(KEY)
    Stub.keepLootOpen, Stub.nextLoot = false, nil
    session = ns.Sessions.Current()
    eq(session.items[EEL].count, 2, "two eels came up")
    ns.Sessions.StartNew()
    Stub.closeLoot()
    eq(session.items[EEL], nil, "and never reached the bags: taken off the session that had them")
    eq(session.left and session.left[EEL], 2, "which says so")

    -- ----------------------------- a sample session's delete question answered after them
    local function Click(test)
        for _, frame in ipairs(Stub.frames) do
            if frame.__scripts.OnClick and Stub.visible(frame) and test(frame) then
                frame.__scripts.OnClick(frame, "LeftButton")
                return true
            end
        end
    end
    -- Picks the first session of the History tab and clicks Delete
    local function AskToDelete()
        ns.UI.Show("history")
        Stub.popupData = nil
        check(Click(function(frame) return frame.__scripts.OnDoubleClick end), "a session is picked")
        check(Click(function(frame) return frame.label and frame.label.__text == "Delete" end), "and Delete clicked")
        eq(Stub.popup, "KEEPNET_DELETE_SESSION", "which asks first")
        return Stub.popupData
    end
    Fresh()
    Catch(EEL)
    local own = {}
    for _, kept in ipairs(KeepnetDB.sessions) do own[#own + 1] = kept end
    ns.Demo.Toggle()
    local asked = AskToDelete()
    -- (the samples are numbered from 1, as the player's own are)
    local current = ns.Sessions.Get(ns.Sessions.List()[1].id)
    ns.Demo.Toggle()
    for i, kept in ipairs(own) do kept.id = i end
    KeepnetDB.sessions[1].id = current.id
    KeepnetDB.current[ns.Core.Character()] = current.id
    StaticPopupDialogs.KEEPNET_DELETE_SESSION.OnAccept(nil, asked)
    eq(#KeepnetDB.sessions, #own, "the player's own session of that number is not the one deleted")
    eq(ns.Sessions.IsCurrent(current), false, "nor is the sample the session being fished")
    check(ns.Sessions.IsCurrent(KeepnetDB.sessions[1]), "that is the player's own")
    StaticPopupDialogs.KEEPNET_DELETE_SESSION.OnAccept(nil, AskToDelete())
    eq(#KeepnetDB.sessions, #own - 1, "a session of the player's own that was asked about is deleted")

    -- ------------------------------------------------------- saved data of the wrong shape
    local good = { id = 7, char = ns.Core.Character(), zone = "Azshara", started = 1000, ended = 1600, last = 1600,
        active = 600, casts = 9, catches = 2, misses = 1, unknown = 0, items = { [EEL] = { id = EEL, count = 2 } } }
    local function Spoilt(change)
        KeepnetDB = { version = 1, sessions = { good }, nextId = 8, current = {}, settings = {}, chars = {} }
        change(KeepnetDB)
        local errors = #Stub.errors
        local ok, err = pcall(Fresh)
        check(ok, "spoilt data doesn't stop Keepnet: " .. tostring(err))
        if not ok then return end
        eq(#Stub.errors, errors, "nor makes errors: " .. tostring(Stub.errors[#Stub.errors]))
        for _, key in ipairs(ns.UI.TabKeys()) do ns.UI.Show(key) end
        check(ns.Sessions.Get(7) and ns.Sessions.Get(7).items[EEL].count == 2, "and the good session is still there")
    end
    Spoilt(function(db) db.sessions = { "x", [3] = { id = 9, started = 1e300 }, [5] = good } end)
    eq(ns.Sessions.Get(9).zone, "Unknown", "a session with parts missing is kept")
    Spoilt(function(db) db.nextId = nil end)
    check(KeepnetDB.nextId > 7, "a lost count of sessions never gives out a number twice")
    Spoilt(function(db) db.settings, db.current, db.chars, db.log, db.skillLedger, db.updates = 1, "x", true, 5, 5, "x" end)
    Spoilt(function(db) db.settings = { key = 5, panelScale = "x", rareList = 1, lureItem = "x" }; db.panel, db.panelSize = 1, 2 end)
    eq(ns.settings.key, "F", "a setting of the wrong kind gets its default")
    Spoilt(function(db) db.soundBackup = { [5] = true, Sound_MusicVolume = {} }; db.interactBackup = "x" end)
    Spoilt(function(db)
        db.chars[ns.Core.Character()] = { name = 5, gearSwap = { [HEAD] = 1 }, usedAt = { [EEL] = "x" }, kit = 1 }
        db.skillLedger = { [ns.Core.Character()] = { catches = "x", points = { [1] = "x" } } }
        db.updates = { heard = { ["Somebody"] = { version = "9.9.9", at = "x" } } }
    end)
    KeepnetDB = "x"
    check(pcall(Fresh), "saved data that isn't a table at all: a fresh start")
    eq(#ns.Sessions.List(), 0, "with no sessions")
end

return T
