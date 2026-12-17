-- Keepnet: hides the game's interface while fishing.
--   "HIDEUI"  the interface was hidden or brought back (true/false)
--
-- Two ways, the player's choice:
--
--   "all"    Everything goes except the live panel. This uses the game's own switch for the
--            whole interface (SetUIVisibility, what its "toggle interface" key calls), so
--            nothing is left behind: no stray art, no shadows, whatever other addons are
--            installed. The live panel is moved under the world frame for that time, so it
--            stays.
--            With something ticked to KEEP (chat, open bags ...), the game's switch can't be
--            used: it takes everything. Then the interface's root is made see-through and
--            the kept frames are told to ignore that (SetIgnoreParentAlpha); so is the live
--            panel, which stays inside the interface in this case. Keeping chosen
--            frames while the rest fades is what DynamicCam offers its users (see CREDITS.md;
--            its code was not read for this). What is see-through still takes the mouse.
--            Two leaks are closed (1.2.41): the minimap draws its marks over its own alpha,
--            so it is hidden outright (MinimapOff); and another addon's frame that ignores
--            its parent's alpha is found and made see-through itself (Hush).
--   "parts"  Only the ticked parts go (action bars, unit frames, buffs, minimap, chat, quest
--            tracker), plus anything the player has picked with the mouse. The parts are made
--            see-through, not removed: the game forbids removing many of them in combat. A part
--            that another addon has replaced is not found by name: that is what the picker is
--            for.
--
-- With everything hidden the player can't see dialogs, so the interface comes straight back
-- when combat starts, on death, on moving, on Escape, when the pole comes off, and for
-- anything that needs an answer (an invite, a trade, a summon, a resurrection, a loot roll, a
-- ready check, a duel). Whispers and the game's red error lines ("Inventory is full") are shown
-- on the live panel. Catches are picked up by the addon, since the loot window can't be seen.
--
-- Hiding is not allowed once combat has locked the interface. Showing is reported to be
-- allowed even then; in case it isn't on this client, combat start (which still allows
-- everything for an instant) brings the interface back, and combat end tries once more.
--
-- Using the game's switch, keeping a frame under the world frame at the interface's scale and
-- watching for the player's own toggle key follow Luredon (MIT). Why hiding frame by frame
-- leaves things behind is documented in DynamicCam's source. See CREDITS.md.
local _, ns = ...
local Util = ns.Util

local HideUI = {}
ns.HideUI = HideUI

-- The parts that can be ticked. Frames are looked up by name; the names cover the game's own
-- interface on current and classic-era clients, and any that don't exist are skipped.
HideUI.PARTS = {
    {
        key = "actionbars", text = "Action bars, menu, bag buttons",
        frames = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
            "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar",
            "MainMenuBarVehicleLeaveButton", "MicroMenuContainer", "MicroMenu", "MicroButtonAndBagsBar", "BagsBar",
            "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager",
            "MainMenuBarArtFrame", "MainMenuExpBar", "ReputationWatchBar" },
    },
    {
        key = "unitframes", text = "Player, target and group frames",
        frames = { "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame", "CompactPartyFrame",
            "CompactRaidFrameContainer", "CompactRaidFrameManager", "PartyMemberFrame1", "PartyMemberFrame2",
            "PartyMemberFrame3", "PartyMemberFrame4" },
    },
    { key = "buffs", text = "Buffs and debuffs", frames = { "BuffFrame", "DebuffFrame", "TemporaryEnchantFrame" } },
    { key = "minimap", text = "Minimap", frames = { "MinimapCluster" } },
    {
        key = "chat", text = "Chat",
        frames = { "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton",
            "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton" },
    },
    { key = "tracker", text = "Quest tracker", frames = { "ObjectiveTrackerFrame", "WatchFrame", "QuestWatchFrame", "QuestTimerFrame" } },
    -- Open bag windows: Keepbag's, and the game's own
    { key = "bags", text = "Open bag windows", frames = { "KeepbagWindow", "KeepbagBankWindow", "ContainerFrameCombinedBags" } },
}
for i = 1, 13 do
    local bags = HideUI.PARTS[7].frames
    bags[#bags + 1] = "ContainerFrame" .. i
end
for i = 1, 12 do
    local chat = HideUI.PARTS[5].frames
    chat[#chat + 1] = "ChatFrame" .. i
    chat[#chat + 1] = "ChatFrame" .. i .. "Tab"
    chat[#chat + 1] = "ChatFrame" .. i .. "ButtonFrame"
    chat[#chat + 1] = "ChatFrame" .. i .. "EditBox"
end

-- Things that need the player to see a window or a dialog: the interface comes back for them
local DIALOG_EVENTS = {
    "PLAYER_DEAD", "PLAYER_CONTROL_LOST", "PARTY_INVITE_REQUEST", "TRADE_SHOW", "CONFIRM_SUMMON",
    "RESURRECT_REQUEST", "START_LOOT_ROLL", "READY_CHECK", "DUEL_REQUESTED", "LFG_PROPOSAL_SHOW",
    "GROUP_INVITE_CONFIRMATION", "GOSSIP_SHOW", "MERCHANT_SHOW", "MAIL_SHOW", "BANKFRAME_OPENED",
    "AUCTION_HOUSE_SHOW", "QUEST_DETAIL", "QUEST_GREETING", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
}

local REAPPLY_SECONDS = 0.5 -- the game fades some frames back in by itself (chat, on a new line)

local active = false
local hiddenAll = false   -- everything is hidden, one way or the other:
local rootHidden = false  --   by the game's switch
local rootFaded = false   --   the root made see-through, the kept frames excepted
local rootAlpha           -- the alpha the root had
local kept = {}           -- frame -> whether it ignored its parent's alpha before we asked
local faded = {}          -- frame -> the alpha it had, for "parts"
local minimapOff = {}     -- the minimap's frames hidden outright (see MinimapOff)
local hushed = {}         -- frame -> the alpha it had: other addons' frames that ignore the
                          -- see-through root (see Hush)
local ticks = 0           -- looks taken on the reapply ticker, for the slower search in Hush
local reapply
local ShowAgain

function HideUI.IsActive()
    return active
end

function HideUI.Enabled()
    return ns.settings.hideMode == "all" or ns.settings.hideMode == "parts"
end

-- ---------------------------------------------------------------------------------------------
-- "parts": frames made see-through
-- ---------------------------------------------------------------------------------------------
local function Resolve(name)
    local frame = type(name) == "string" and _G[name]
    if type(frame) == "table" and frame.SetAlpha and frame.GetAlpha then return frame end
end

-- The frames a table of ticks and a list of picked names stand for, that exist
local function Named(ticks, names)
    local list, seen = {}, {}
    local function Add(name)
        local frame = Resolve(name)
        if frame and not seen[frame] and frame ~= UIParent and frame ~= WorldFrame then
            seen[frame] = true
            list[#list + 1] = frame
        end
    end
    for _, part in ipairs(HideUI.PARTS) do
        if ticks[part.key] then
            for _, name in ipairs(part.frames) do Add(name) end
        end
    end
    for _, name in ipairs(names) do Add(name) end
    return list
end

-- "parts": what the player's ticks and picks hide
function HideUI.Targets()
    return Named(ns.settings.hideParts, ns.settings.hideFrames)
end

-- "all": what the player's ticks and picks keep on screen. Empty on a client whose frames
-- can't be told to ignore their parent's alpha: then everything goes, as before.
function HideUI.Kept()
    local list = {}
    for _, frame in ipairs(Named(ns.settings.keepParts, ns.settings.keepFrames)) do
        if frame.SetIgnoreParentAlpha then list[#list + 1] = frame end
    end
    return list
end

-- True while everything is hidden but the player's chat was kept
local function ChatKept()
    return rootFaded and ns.settings.keepParts.chat and true or false
end

-- Whether the game's chat can't be seen because of Keepnet (the chat window of Chat.lua shows
-- then, 1.2.42)
function HideUI.ChatHidden()
    if not active then return false end
    if hiddenAll then return not ChatKept() end
    return ns.settings.hideParts.chat and true or false
end

-- How the interface's root is gone: "hidden" (the game's switch: only what is under the world
-- frame shows), "faded" (see-through, kept frames ignore it) or nil (there, or only parts faded)
function HideUI.Root()
    if not active then return nil end
    if rootHidden then return "hidden" end
    if rootFaded then return "faded" end
    return nil
end

-- The minimap draws its marks (quest and gathering pins, other addons' icons on it) over its own
-- alpha: made see-through, the map goes and its marks stay on screen (the owner, 1.2.41: "i am
-- now noticing icons from the minimap being visible. without the map ... i don't want the map,
-- and i don't want the marks"). So when it is to go, it is hidden outright as well, which the
-- game allows out of combat; it comes back with the interface. Only what was showing is hidden,
-- so a minimap another addon or the player had hidden stays as it was.
local function MinimapOff()
    if InCombatLockdown() then return end
    for _, name in ipairs({ "MinimapCluster", "Minimap" }) do
        local frame = _G[name]
        if frame and frame.IsShown and frame:IsShown() and pcall(frame.Hide, frame) then
            minimapOff[frame] = true
        end
    end
end

local function MinimapOn()
    for frame in pairs(minimapOff) do
        if pcall(frame.Show, frame) then minimapOff[frame] = nil end
    end
end

-- Keepnet's own frames: named "Keepnet...", or marked (an unnamed one, such as the click catcher
-- of a list opened from the live panel)
local function Own(frame)
    if frame.keepnetOwn then return true end
    local name = frame.GetName and frame:GetName()
    return type(name) == "string" and name:find("^Keepnet") ~= nil
end

-- A frame another addon told to ignore its parent's alpha stays on screen over a see-through
-- parent: a bar, an icon, a timer left floating over the game, the very thing Keepnet was made
-- not to leave behind (the owner, 1.2.41: "every other addon has something that showed ... i
-- do NOT want to be that"). Such frames under what is to go are found and made see-through
-- themselves, and put back with the interface. What the player keeps, and Keepnet's own, are
-- left alone, with everything under them. The search runs at the hide and every few seconds
-- after (a window opened later); it goes a few levels deep, which is where addons put such
-- frames, and stops at a few thousand.
-- Every frame is handled on its own and guarded: the game keeps some frames to itself
-- ("forbidden": any question to one is an error), and an error here once left the interface
-- see-through with Keepnet not knowing it was hidden, so nothing brought it back (the owner,
-- 1.2.41: "switching to and from fishing and gear. does not hide or bring back the ui. it's
-- just gone").
local HUSH_DEPTH, HUSH_MOST, HUSH_EVERY = 8, 6000, 10

local function Usable(frame)
    if type(frame) ~= "table" then return false end
    if frame.IsForbidden then
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if not ok or forbidden then return false end
    end
    return true
end

local function HushOne(child)
    if hushed[child] == nil and child.IsIgnoringParentAlpha and child:IsIgnoringParentAlpha() then
        hushed[child] = child:GetAlpha() or 1
    end
    if hushed[child] ~= nil and child:GetAlpha() ~= 0 then child:SetAlpha(0) end
end

local function Hush(roots)
    local seen = 0
    local function Walk(frame, depth)
        if depth > HUSH_DEPTH or seen > HUSH_MOST or not frame.GetChildren then return end
        local ok, children = pcall(function() return { frame:GetChildren() } end)
        if not ok then return end
        for _, child in ipairs(children) do
            seen = seen + 1
            if Usable(child) and kept[child] == nil and not Own(child) then
                if pcall(HushOne, child) then Walk(child, depth + 1) end
            end
        end
    end
    for _, root in ipairs(roots) do
        if Usable(root) then
            pcall(HushOne, root)
            Walk(root, 1)
        end
    end
end

local function Unhush()
    for frame, alpha in pairs(hushed) do
        pcall(frame.SetAlpha, frame, alpha)
    end
    hushed = {}
    ticks = 0
end

-- Every look on the ticker puts back the hushed alpha; every HUSH_EVERY-th also searches again
local function HushNow(roots)
    ticks = ticks + 1
    if ticks == 1 or ticks % HUSH_EVERY == 0 then
        Hush(roots)
    else
        for frame in pairs(hushed) do
            pcall(HushOne, frame)
        end
    end
end

local function Fade()
    if ns.settings.hideParts.minimap then MinimapOff() end
    HushNow(HideUI.Targets())
    for _, frame in ipairs(HideUI.Targets()) do
        if faded[frame] == nil then
            faded[frame] = frame:GetAlpha() or 1
        end
        if frame:GetAlpha() ~= 0 then frame:SetAlpha(0) end
    end
end

local function Unfade()
    for frame, alpha in pairs(faded) do
        pcall(frame.SetAlpha, frame, alpha)
    end
    faded = {}
end

-- "all" with something kept: the kept frames stop following the root's alpha, and the root
-- is see-through. Run again on a ticker: a bag opened after the hide is kept too, and
-- anything that put the root's alpha back is undone.
local function Keep()
    for _, frame in ipairs(HideUI.Kept()) do
        if kept[frame] == nil then
            kept[frame] = (frame.IsIgnoringParentAlpha and frame:IsIgnoringParentAlpha()) and true or false
            if not kept[frame] then frame:SetIgnoreParentAlpha(true) end
        end
    end
    if UIParent:GetAlpha() ~= 0 then UIParent:SetAlpha(0) end
    if not ns.settings.keepParts.minimap then MinimapOff() end
    HushNow({ UIParent })
end

local function Unkeep()
    for frame, ignored in pairs(kept) do
        if not ignored then frame:SetIgnoreParentAlpha(false) end
    end
    kept = {}
end

-- Keep and Fade run guarded: an error in one (another addon's odd frame) must never leave the
-- interface half hidden with nothing to bring it back. The first error is logged.
local warned = false
local function Guarded(fn)
    return function()
        local ok, err = pcall(fn)
        if not ok and not warned then
            warned = true
            ns.Log("Hide UI: an error while hiding (the interface still comes back):", tostring(err))
        end
    end
end
local SafeKeep, SafeFade = Guarded(Keep), Guarded(Fade)

-- ---------------------------------------------------------------------------------------------
-- Hiding and bringing back
-- ---------------------------------------------------------------------------------------------
-- The game's own switch for the whole interface; hiding and showing its root is the fallback
-- for a client without it. Never throws: whether it worked is read from the root afterwards.
local function SetVisible(visible)
    if SetUIVisibility then
        pcall(SetUIVisibility, visible)
    elseif visible then
        pcall(UIParent.Show, UIParent)
    else
        pcall(UIParent.Hide, UIParent)
    end
end
-- Hides the interface in the way the settings say. Returns true when it is hidden.
function HideUI.Hide()
    if active then return true end
    if not ns.db or not HideUI.Enabled() then return false end
    if InCombatLockdown() or ns.inCombat then return false end
    if ns.settings.hideMode == "all" then
        if #HideUI.Kept() > 0 then
            -- Something is to stay: the root goes see-through and the kept frames ignore it.
            -- Nameplates are not part of the root, so the bobber mark needs nothing here.
            -- The live panel is kept the same way and stays in the interface: lifted out
            -- under the world frame, with the root still shown, it could not be dragged.
            if ns.LivePanel then ns.LivePanel.Stay(true) end
            rootAlpha = UIParent:GetAlpha() or 1
            -- (hidden as far as Show is concerned before anything is faded, so that it always
            -- brings everything back)
            rootFaded = true
            hiddenAll = true
            active = true
            SafeKeep()
            reapply = C_Timer.NewTicker(REAPPLY_SECONDS, SafeKeep)
            ns.Fire("HIDEUI", true)
            return true
        end
        -- The panel leaves the interface first, or it would vanish with it
        if ns.LivePanel then ns.LivePanel.Detach(true) end
        SetVisible(false)
        if UIParent:IsShown() then
            -- The game refused: leave everything as it was
            if ns.LivePanel then ns.LivePanel.Detach(false) end
            return false
        end
        hiddenAll = true
        rootHidden = true
        -- The game's switch takes the nameplates with the interface, and the bobber mark hangs
        -- from the bobber's nameplate. The in-world part (nameplates) comes back on its own
        -- with SetInWorldUIVisibility, as Blizzard's commentator mode does while the interface
        -- is hidden. (Only for the mark: it shows the player's other nameplates too.)
        if ns.settings.bobberMark and SetInWorldUIVisibility then
            pcall(SetInWorldUIVisibility, true)
        end
    else
        active = true
        SafeFade()
        reapply = C_Timer.NewTicker(REAPPLY_SECONDS, SafeFade)
    end
    active = true
    ns.Fire("HIDEUI", true)
    return true
end

-- Brings the interface back. Safe to call at any time.
function HideUI.Show()
    if not active then return end
    if reapply then
        reapply:Cancel()
        reapply = nil
    end
    Unfade()
    pcall(MinimapOn)
    pcall(Unhush)
    if rootFaded then
        UIParent:SetAlpha(rootAlpha or 1)
        Unkeep()
        rootFaded = false
        hiddenAll = false
        if ns.LivePanel then ns.LivePanel.Stay(false) end
    elseif hiddenAll then
        SetVisible(true)
        if not UIParent:IsShown() then
            -- The game refused (combat has locked the interface): combat end tries again, and
            -- the game's own "toggle interface" key still works in the meantime
            return
        end
        hiddenAll = false
        rootHidden = false
        if ns.LivePanel then ns.LivePanel.Detach(false) end
    end
    active = false
    ns.Fire("HIDEUI", false)
end
ShowAgain = HideUI.Show

function HideUI.Toggle()
    if active then
        HideUI.Show()
    elseif not HideUI.Enabled() then
        Util.Print("Choose what to hide first: /kn, Screen tab.")
    elseif not HideUI.Hide() then
        Util.Print("The interface can't be hidden in combat.")
    end
end

-- The player brought the interface back with the game's own key: tidy up after it. Called
-- when the interface root reports being shown, and once a second by the live panel in case it
-- doesn't report.
function HideUI.Check()
    if active and rootHidden and UIParent:IsShown() then
        hiddenAll = false
        rootHidden = false
        if ns.LivePanel then ns.LivePanel.Detach(false) end
        active = false
        ns.Fire("HIDEUI", false)
    end
end

if UIParent and UIParent.HookScript then
    UIParent:HookScript("OnShow", function()
        -- With the root only see-through it is shown all along; it reports being shown when
        -- the player has used the game's own key twice (off, on): that asks for it back.
        if active and rootFaded then
            ShowAgain()
        else
            HideUI.Check()
        end
    end)
end

-- ---------------------------------------------------------------------------------------------
-- When
-- ---------------------------------------------------------------------------------------------
ns.On("CAST_START", function()
    if ns.settings.hideAuto and HideUI.Enabled() then HideUI.Hide() end
end)
-- The gear key put the pole on: fishing starts here, before the first cast (the first press
-- of the fishing key may only put a lure on). A frame later, so that everything else the pole
-- going on sets off (the live panel coming up) is done first.
ns.On("POLE_KEY", function()
    if not (ns.settings.hideAuto and HideUI.Enabled()) then return end
    C_Timer.After(0, function()
        if ns.fishing and ns.settings.hideAuto and HideUI.Enabled() then HideUI.Hide() end
    end)
end)
ns.On("MODE", function(on)
    if not on then ShowAgain() end
end)
ns.On("COMBAT", function(inCombat)
    -- Combat start: still allowed for an instant. Combat end: in case that was missed.
    if inCombat or (active and hiddenAll) then ShowAgain() end
end)
ns.On("LOGOUT", ShowAgain)
ns.On("SETTINGS", function()
    if active and not HideUI.Enabled() then ShowAgain() end
end)

-- Catches are picked up for the player while nothing can be seen
local function TakeLoot()
    if not (active and hiddenAll and LootSlot and GetNumLootItems) then return end
    for slot = GetNumLootItems(), 1, -1 do
        pcall(LootSlot, slot)
    end
end

local function Notice(text, highlight)
    if ns.LivePanel then ns.LivePanel.Notice(text, 10, highlight) end
end

local events = CreateFrame("Frame")
local function Register(event)
    -- An event name this client doesn't know is an error; skip it
    pcall(events.RegisterEvent, events, event)
end
for _, event in ipairs(DIALOG_EVENTS) do Register(event) end
Register("PLAYER_STARTED_MOVING")
Register("LOOT_READY")
Register("LOOT_BIND_CONFIRM")
Register("CHAT_MSG_WHISPER")
Register("CHAT_MSG_BN_WHISPER")
Register("UI_ERROR_MESSAGE")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if not active then return end
    if event == "PLAYER_STARTED_MOVING" then
        if ns.settings.hideAuto then ShowAgain() end
    elseif event == "LOOT_READY" then
        -- A frame later, so the catch is read and counted first
        C_Timer.After(0, TakeLoot)
    elseif event == "LOOT_BIND_CONFIRM" then
        -- "This item will bind to you": the question can't be seen, and a catch is wanted
        if hiddenAll and ConfirmLootSlot then pcall(ConfirmLootSlot, arg1) end
    elseif event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_BN_WHISPER" then
        -- (not when the chat window shows whispers of that kind itself, 1.2.42)
        local own = ns.Chat and ns.Chat.Shows(event == "CHAT_MSG_WHISPER" and "whisper" or "bnet")
        if HideUI.ChatHidden() and not own then
            local from = (type(arg2) == "string" and not Util.Hidden(arg2)) and arg2:match("^([^-]+)") or "someone"
            Notice("Whisper from " .. from, true)
        end
    elseif event == "UI_ERROR_MESSAGE" then
        if hiddenAll and type(arg2) == "string" and not Util.Hidden(arg2) then
            Notice("|cff" .. ns.Tone("none") .. "" .. arg2 .. "|r")
        end
    else
        ShowAgain()
    end
end)

-- ---------------------------------------------------------------------------------------------
-- Picking a frame with the mouse, for interfaces the names above don't cover
-- ---------------------------------------------------------------------------------------------
local picker

local function UnderMouse()
    if GetMouseFoci then
        local foci = GetMouseFoci()
        return foci and foci[1]
    elseif GetMouseFocus then
        return GetMouseFocus()
    end
end

-- A frame that covers most of the screen is a container (interface suites put everything in
-- one), not the piece the player is pointing at
local function IsContainer(frame)
    local width, height = frame.GetWidth and frame:GetWidth(), frame.GetHeight and frame:GetHeight()
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if not (width and height and screenWidth and screenHeight) or screenWidth == 0 or screenHeight == 0 then
        return false
    end
    return (width * height) / (screenWidth * screenHeight) > 0.5
end

-- The named frames from the top of the interface down to the one under the mouse
local function Chain(frame)
    local chain = {}
    while type(frame) == "table" and frame.GetParent and frame ~= UIParent and frame ~= WorldFrame do
        local name = frame.GetName and frame:GetName()
        if name and _G[name] == frame then
            table.insert(chain, 1, frame)
        end
        frame = frame:GetParent()
    end
    return chain
end

local function Ours(frame)
    local name = frame and frame.GetName and frame:GetName()
    return type(name) == "string" and name:find("^Keepnet") ~= nil
end

-- The picked names are two lists: "hideFrames" (what "parts" hides, the default) and
-- "keepFrames" (what "all" keeps on screen).
local function List(which)
    return which == "keepFrames" and "keepFrames" or "hideFrames"
end

function HideUI.IsPicked(name, which)
    for _, picked in ipairs(ns.settings[List(which)]) do
        if picked == name then return true end
    end
    return false
end

function HideUI.AddPicked(name, which)
    if type(name) ~= "string" or name == "" or HideUI.IsPicked(name, which) then return false end
    table.insert(ns.settings[List(which)], name)
    ns.Fire("SETTINGS")
    return true
end

function HideUI.ClearPicked(which)
    if List(which) == "keepFrames" then
        ns.settings.keepFrames = {}
        ns.Fire("SETTINGS")
        return
    end
    if active then Unfade() end
    ns.settings.hideFrames = {}
    if active and not hiddenAll then Fade() end
    ns.Fire("SETTINGS")
end

local function StopPicking(name)
    picker:Hide()
    picker:EnableKeyboard(false)
    local done = picker.onDone
    picker.onDone = nil
    if name then HideUI.AddPicked(name, picker.list) end
    if done then done(name) end
end

-- Starts picking: point at something, Enter adds it, Up and Down widen or narrow the choice,
-- Escape cancels. onDone(name or nil) is called at the end. which: "keepFrames" to pick
-- something that stays on screen while everything else is hidden; otherwise something to hide.
function HideUI.StartPicking(onDone, which)
    if not picker then
        picker = CreateFrame("Frame", "KeepnetPicker", UIParent)
        picker:SetFrameStrata("TOOLTIP")
        picker.tint = picker:CreateTexture(nil, "OVERLAY")
        picker.tint:SetAllPoints()
        picker.tint:SetColorTexture(0.31, 0.76, 0.97, 0.35)
        picker.label = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        picker.label:SetPoint("TOP", UIParent, "TOP", 0, -120)
        picker.depth = 1
        picker:SetScript("OnUpdate", function(self)
            local chain = Chain(UnderMouse())
            if #chain == 0 or Ours(chain[1]) then
                self.target = nil
                self.tint:Hide()
                self.label:SetText(self.list == "keepFrames" and "Point at what should stay on screen. Escape cancels."
                    or "Point at what you want hidden. Escape cancels.")
                return
            end
            -- Start at the widest piece that isn't a whole-screen container
            local first = 1
            while first < #chain and IsContainer(chain[first]) do first = first + 1 end
            local depth = math.max(1, math.min(#chain, first + self.depth - 1))
            local frame = chain[depth]
            self.target = frame:GetName()
            self:ClearAllPoints()
            self:SetAllPoints(frame)
            self.tint:Show()
            self.label:SetText(("%s\nEnter %s this. Up / Down: a wider or narrower piece (%d of %d). Escape cancels.")
                :format(self.target, self.list == "keepFrames" and "keeps" or "hides", depth, #chain))
        end)
        picker:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                StopPicking(nil)
            elseif key == "ENTER" or key == "SPACE" then
                if self.target then StopPicking(self.target) end
            elseif key == "UP" then
                self.depth = math.max(1, self.depth - 1)
            elseif key == "DOWN" then
                self.depth = self.depth + 1
            end
        end)
    end
    picker.onDone = onDone
    picker.list = List(which)
    picker.depth = 1
    picker:EnableKeyboard(true)
    picker:Show()
end
