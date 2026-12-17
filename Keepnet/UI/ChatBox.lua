-- Keepnet: where the lines of Chat.lua are seen while the game's chat is hidden (1.2.42), in
-- one of two places the player picks on the Chat tab (the owner: "above the live window
-- attached, or a seperate window that can be moved"):
--   "window"  a small window of its own, moved with the left button, sized with the right
--   "panel"   a strip fixed to the top of the live panel, as wide as it
-- Long lines wrap; nothing is cut off. With answering on, a click on a line opens a small box
-- under the lines: Enter sends, Escape closes. The Chat tab's placeholder switch shows the
-- place with three made-up lines.
--
-- The game's interface root may be hidden (its own switch), see-through, or there. The window
-- follows the live panel's way through that: under the world frame while the root is hidden,
-- in the root but ignoring its alpha while it is see-through. The strip is the panel's child
-- and simply goes where the panel goes.
local _, ns = ...
local Util, W, Chat = ns.Util, ns.Widgets, ns.Chat

local ChatBox = {}
ns.ChatBox = ChatBox

local WIDTH = 300            -- the window's width (the strip takes the panel's)
local PAD = 8
local GAP = 3                -- between lines
local TITLE = 22             -- the window's title row
local BOX = 22               -- the answer box
local ANSWER_TITLE = 14      -- the line above it

local preview = false        -- the Chat tab's placeholder switch (not saved: off after a reload)
local home                   -- where the window hangs now: UIParent or WorldFrame
local window, strip
local UpdateReplyKeys      -- (below, with the game's reply keys)
local StartFading          -- (below, with the fading)

-- ---------------------------------------------------------------------------------------------
-- What is shown
-- ---------------------------------------------------------------------------------------------
local function Lines()
    if preview then return Chat.Sample() end
    return Chat.Shown(math.max(1, math.min(10, tonumber(ns.settings.chatLines) or 4)))
end

-- Shown while there is a line still showing (they fade 30 s after they came, and stay a few
-- seconds after the chat is back), or while an answer is being written
local function Wanted(place)
    if not ns.db or ns.settings.chatPlace ~= place then return false end
    if preview then return true end
    local holder = place == "window" and window or strip
    if holder and holder.answering then return true end
    return Chat.Showing() and #Chat.Shown(1) > 0
end

-- ---------------------------------------------------------------------------------------------
-- A place for lines: the window or the strip. Rows are buttons (a click answers); the answer
-- box sits under the last row.
-- ---------------------------------------------------------------------------------------------
local function Answer(holder, line)
    Chat.Revive(line)
    holder.answering = line
    holder.answerTitle:SetText(Chat.AnswerTitle(line))
    holder.box:SetText("")
    holder.box:Show()
    holder.answerTitle:Show()
    holder.box:SetFocus()
    ChatBox.Refresh()
end

local function StopAnswering(holder)
    holder.answering = nil
    holder.box:ClearFocus()
    holder.box:Hide()
    holder.answerTitle:Hide()
    ChatBox.Refresh()
end

-- A drag that starts anywhere on it moves what it belongs to: the window itself, or, for the
-- strip, the live panel it hangs from (as the panel's own rows do). The rows take the mouse for
-- their clicks, so without this only the window's title row could be dragged and the strip not
-- at all (the owner, 1.2.42: "when selecting show placeholder, i cannot drag that window
-- anywere").
local function Mover(holder)
    if holder == window then return window end
    return ns.LivePanel and ns.LivePanel.Frame()
end

local function PassDrag(frame, holder)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
        local target = Mover(holder)
        local start = target and target:GetScript("OnDragStart")
        if start then start(target) end
    end)
    frame:SetScript("OnDragStop", function()
        local target = Mover(holder)
        local stop = target and target:GetScript("OnDragStop")
        if stop then stop(target) end
    end)
end

local function Row(holder, index)
    local row = holder.rows[index]
    if row then return row end
    row = CreateFrame("Button", nil, holder)
    row:RegisterForClicks("LeftButtonUp")
    PassDrag(row, holder)
    row.label = W.Text(row, "GameFontHighlightSmall")
    row.label:SetPoint("TOPLEFT", 0, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(true)
    row:SetScript("OnClick", function(self)
        if self.line and ns.settings.chatReply and Chat.Answerable(self.line) and not self.line.sample then
            Answer(holder, self.line)
        end
    end)
    row:SetScript("OnEnter", function(self)
        if not (self.line and ns.settings.chatReply and Chat.Answerable(self.line)) or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Click to answer", 1, 1, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    holder.rows[index] = row
    return row
end

local function MakeHolder(frame)
    frame.rows = {}
    frame.answerTitle = W.Text(frame, "GameFontDisableSmall")
    frame.answerTitle:SetJustifyH("LEFT")
    frame.answerTitle:Hide()
    frame.box = W.EditBox(frame, 100, nil)
    frame.box:SetMaxLetters(255)
    frame.box:Hide()
    frame.box:SetScript("OnEnterPressed", function(self)
        local line = frame.answering
        if line then Chat.Send(line, self:GetText() or "") end
        StopAnswering(frame)
    end)
    frame.box:SetScript("OnEscapePressed", function() StopAnswering(frame) end)
end

-- Lays the lines out from `top` down at `width`; returns the height used under `top`
local function Fill(holder, top, width)
    local list = Lines()
    local y = top
    for i, line in ipairs(list) do
        local row = Row(holder, i)
        row.line = line
        row.label:SetWidth(width)
        row.label:SetText(Chat.Text(line))
        local height = math.max(10, math.ceil(row.label:GetStringHeight() or 12))
        row:SetSize(width, height)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD, -y)
        row:SetAlpha(Chat.Alpha(line))
        row:Show()
        y = y + height + GAP
    end
    for i = #list + 1, #holder.rows do holder.rows[i]:Hide() end
    if holder.answering then
        holder.answerTitle:ClearAllPoints()
        holder.answerTitle:SetPoint("TOPLEFT", PAD, -y - 2)
        holder.box:ClearAllPoints()
        holder.box:SetPoint("TOPLEFT", PAD, -y - 2 - ANSWER_TITLE)
        holder.box:SetWidth(width)
        y = y + 2 + ANSWER_TITLE + BOX + GAP
    end
    return y - top
end

-- ---------------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------------
local function Scale()
    return math.max(0.7, math.min(1.5, tonumber(ns.settings.chatScale) or 1))
end

-- Under the world frame it no longer takes the interface's own scale (as the live panel)
local function ApplyScale()
    local outer = 1
    if home == WorldFrame then
        local world = WorldFrame:GetEffectiveScale() or 1
        outer = (UIParent:GetEffectiveScale() or 1) / (world ~= 0 and world or 1)
    end
    window:SetScale(outer * Scale())
end

local function ApplyPosition()
    window:ClearAllPoints()
    local saved = ns.settings.chatPos
    if type(saved) == "table" and saved.x and saved.y then
        window:SetPoint("TOPLEFT", home, "BOTTOMLEFT", saved.x, saved.y)
    else
        window:SetPoint("LEFT", home, "LEFT", 40, 60)
    end
end

local function SavePosition()
    local left, top = window:GetLeft(), window:GetTop()
    if not left or not top then return end
    ns.settings.chatPos = { x = left, y = top }
    ApplyPosition()
end

-- Puts the window where it can be seen the way the interface is hidden now
local function Place()
    local root = ns.HideUI and ns.HideUI.Root()
    local want = root == "hidden" and WorldFrame or UIParent
    if want ~= home then
        home = want
        window:SetParent(home)
        window:SetFrameStrata(home == WorldFrame and "HIGH" or "MEDIUM")
        ApplyScale()
        ApplyPosition()
    end
    if window.SetIgnoreParentAlpha then window:SetIgnoreParentAlpha(root == "faded") end
end

local function CreateWindow()
    home = UIParent
    window = W.Panel("KeepnetChat", UIParent, WIDTH, 80, "panel")
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    -- Its size: the right button held and dragged (every Keepnet window does this)
    W.Scalable(window, {
        least = 0.7, most = 1.5,
        get = Scale,
        set = function(size, done)
            local old = window:GetScale() or 1
            local left, top = window:GetLeft(), window:GetTop()
            ns.settings.chatScale = size
            ApplyScale()
            local new = window:GetScale() or 1
            if left and top and new ~= old then
                window:ClearAllPoints()
                window:SetPoint("TOPLEFT", home, "BOTTOMLEFT", left * old / new, top * old / new)
            end
            if done then SavePosition() end
        end,
    })
    window.title = W.Text(window, "GameFontNormalSmall", "Messages")
    window.title:SetPoint("TOPLEFT", PAD, -6)
    -- The x clears the lines (and so closes the window until the next one)
    window.close = W.Button(window, "x", 18, 16, function()
        if preview then ChatBox.SetPreview(false) else Chat.Clear() end
    end)
    window.close:SetPoint("TOPRIGHT", -4, -4)
    window.close.tooltip = "Clear these messages"
    MakeHolder(window)
    ApplyScale()
    ApplyPosition()
    window:Hide()
end

-- ---------------------------------------------------------------------------------------------
-- The strip above the live panel
-- ---------------------------------------------------------------------------------------------
local function CreateStrip(panel)
    strip = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    W.Skin(strip, W.COLORS.background, "panel")
    strip:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 4)
    strip:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", 0, 4)
    strip:EnableMouse(true)
    PassDrag(strip, strip)
    strip.close = W.Button(strip, "x", 16, 14, function()
        if preview then ChatBox.SetPreview(false) else Chat.Clear() end
    end)
    strip.close:SetPoint("TOPRIGHT", -3, -3)
    strip.close.tooltip = "Clear these messages"
    MakeHolder(strip)
    strip:Hide()
end

-- ---------------------------------------------------------------------------------------------
-- Showing
-- ---------------------------------------------------------------------------------------------
function ChatBox.Refresh()
    if not ns.db then return end
    UpdateReplyKeys()
    -- The window
    if Wanted("window") then
        if not window then CreateWindow() end
        Place()
        local used = Fill(window, TITLE, WIDTH - 2 * PAD)
        window:SetHeight(TITLE + used + PAD - GAP)
        window:Show()
        StartFading()
    elseif window then
        if window.answering then StopAnswering(window) end
        window:Hide()
        Place() -- (back in the interface with it, so it is where it belongs next time)
    end
    -- The strip: only with the live panel there to hang from
    local panel = ns.LivePanel and ns.LivePanel.Frame()
    if Wanted("panel") and panel and panel:IsShown() then
        if not strip then CreateStrip(panel) end
        local width = (panel:GetWidth() or 260) - 2 * PAD - 18 -- (room for the x)
        local used = Fill(strip, PAD - 2, width)
        strip:SetHeight(PAD - 2 + used + PAD - GAP)
        strip:Show()
        StartFading()
    elseif strip then
        if strip.answering then StopAnswering(strip) end
        strip:Hide()
    end
end

-- ---------------------------------------------------------------------------------------------
-- The game's reply keys (the owner, 1.2.42: "can we incorporate the default game SHIFT + R
-- response to it?"). With the chat hidden, the game's reply would open its own box out of
-- sight, still taking every key typed. So while the lines are shown here, the keys bound to
-- the game's "Reply" and "Re-whisper" open the answer box here instead, for the newest whisper
-- to you or from you. Bindings can't change in combat, and combat brings the chat back, which
-- lets the keys go; if it comes too late for that, they go when combat ends.
-- ---------------------------------------------------------------------------------------------
local REPLY_COMMANDS = { "REPLY", "REPLY2" }
local replyOwner = CreateFrame("Frame")
local replyBound = false

-- (into the window or the strip, whichever is chosen: shown or not, as the whisper may have
-- faded already; answering it shows it again)
local function ReplyWith(command)
    local holder
    if ns.settings.chatPlace == "window" then
        if not window then CreateWindow() end
        holder = window
    elseif ns.settings.chatPlace == "panel" then
        local panel = ns.LivePanel and ns.LivePanel.Frame()
        if panel and panel:IsShown() then
            if not strip then CreateStrip(panel) end
            holder = strip
        end
    end
    local line = holder and Chat.ReplyLine(command)
    ns.Log(("Chat: the %s key pressed, %s"):format(command, line and "answering" or "no whisper to answer"))
    if line then
        Answer(holder, line)
    elseif ns.LivePanel and ns.LivePanel.Notice then
        ns.LivePanel.Notice("No whisper to answer", 3)
    end
end

-- Like the fishing key's button (OneKey.lua): no parent, so the key works while the interface
-- is hidden, and both key down and key up are taken, as the game sends one or the other by a
-- player setting; it acts once a press. (1.2.42: first made under the interface and taking
-- only the up, the key reached it and did nothing: the log showed the keys taken, no press.)
for _, command in ipairs(REPLY_COMMANDS) do
    local button = CreateFrame("Button", "KeepnetChat" .. command)
    button:RegisterForClicks("AnyUp", "AnyDown")
    local acted = false
    button:SetScript("OnClick", function(_, _, down)
        if down then
            acted = true
            ReplyWith(command)
        elseif acted then
            acted = false
        else
            ReplyWith(command)
        end
    end)
end

function UpdateReplyKeys()
    local want = ns.db and ns.settings.chatReply ~= false and Chat.Listening() and true or false
    if want == replyBound or InCombatLockdown() then return end
    ClearOverrideBindings(replyOwner)
    -- (the keys taken and let go go in the log: the owner's first presses of the key once still
    -- cast a spell, 1.2.42)
    local taken = {}
    if want and GetBindingKey then
        for _, command in ipairs(REPLY_COMMANDS) do
            for _, key in ipairs({ GetBindingKey(command) }) do
                if type(key) == "string" and key ~= "" then
                    SetOverrideBindingClick(replyOwner, false, key, "KeepnetChat" .. command)
                    -- (and what the game says the key runs now: another addon's binding with
                    -- priority would show here)
                    local now = GetBindingAction and select(2, pcall(GetBindingAction, key, true))
                    taken[#taken + 1] = ("%s %s (runs %s)"):format(command, key, tostring(now))
                end
            end
        end
    end
    if want then
        ns.Log("Chat: reply keys taken:", #taken > 0 and table.concat(taken, ", ") or "none bound in the game")
    else
        ns.Log("Chat: reply keys given back")
    end
    replyBound = want
end
replyOwner:RegisterEvent("PLAYER_REGEN_ENABLED")
replyOwner:SetScript("OnEvent", function() UpdateReplyKeys() end)

-- The fading: ten times a second while lines show, each row takes its line's alpha, and a line
-- that has faded out is taken off (the rest move up)
local fader
local function FadeStep()
    local any, gone = false, false
    for _, holder in ipairs({ window or false, strip or false }) do
        if holder and holder:IsShown() then
            any = true
            for _, row in ipairs(holder.rows) do
                if row:IsShown() and row.line then
                    local alpha = Chat.Alpha(row.line)
                    row:SetAlpha(alpha)
                    if alpha <= 0 then gone = true end
                end
            end
        end
    end
    if gone then ChatBox.Refresh() end
    if not any and fader then
        fader:Cancel()
        fader = nil
    end
end
function StartFading()
    if not fader and C_Timer and C_Timer.NewTicker then fader = C_Timer.NewTicker(0.1, FadeStep) end
end

-- The Chat tab's placeholder switch
function ChatBox.SetPreview(on)
    preview = on and true or false
    ChatBox.Refresh()
    ns.Fire("SETTINGS")
end

function ChatBox.Previewing()
    return preview
end

-- Back to its first place, at its first size
function ChatBox.ResetPosition()
    ns.settings.chatPos = nil
    ns.settings.chatScale = 1
    if window then
        ApplyScale()
        ApplyPosition()
    end
end

ChatBox.frames = function() return window, strip end -- (for the tests)

ns.On("CHAT", ChatBox.Refresh)
ns.On("HIDEUI", ChatBox.Refresh)
ns.On("MODE", ChatBox.Refresh)
ns.On("SETTINGS", ChatBox.Refresh)
ns.On("THEME", ChatBox.Refresh)
-- (once a second: the strip follows the live panel's width when its corner is dragged)
ns.On("TICK", function()
    if strip and strip:IsShown() then ChatBox.Refresh() end
end)
-- A new character's own place and size
ns.On("CHARACTER", function()
    if window then
        ApplyScale()
        ApplyPosition()
    end
    ChatBox.Refresh()
end)
