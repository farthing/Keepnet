-- Everything on every tab fits inside the window: nothing hangs past its bottom or its right
-- edge. (The 1.2.42 reordering of the tabs moved whole blocks; a block put a row too low
-- would show past the window in the game, with nothing here to say so.)
-- Where a thing is comes from the places it was put (SetPoint), followed back to the tab; a
-- text is as high as its lines (12 each), a frame as its size.
local T = {}

function T.before()
    KeepnetDB = { settings = { lureMode = "specific", gear = true, hideMode = "parts", foodMode = "specific" } }
end

local MARGIN = 4

local POINTS = {
    TOPLEFT = { 0, 0 }, TOP = { 0.5, 0 }, TOPRIGHT = { 1, 0 },
    LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
    BOTTOMLEFT = { 0, 1 }, BOTTOM = { 0.5, 1 }, BOTTOMRIGHT = { 1, 1 },
}

function T.run(ns)
    Stub.login()
    local UI = ns.UI
    local function Size(region)
        if region.__kind == "FontString" then
            local text = tostring(region.__text or "")
            if text == "" then return 0, 0 end
            if region.__width then return region.__width, region:GetStringHeight() end
            -- (no width of its own: as wide as its longest line, colour codes not counted)
            local widest, lines = 0, 0
            for line in (text .. "\n"):gmatch("(.-)\n") do
                local plain = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                widest, lines = math.max(widest, #plain * 6), lines + 1
            end
            return widest, 12 * lines
        end
        return region.__width or 20, region.__height or 20
    end
    -- The box of a region in the window's measure: left, top (down is below 0), width, height
    local function Box(region, tab, depth)
        if region == tab or region == nil then return 0, 0, UI.WIDTH, UI.HEIGHT end
        if depth > 20 then return nil end
        local width, height = Size(region)
        local placed = region.__placed and region.__placed[#region.__placed]
        if not placed then return nil end
        local point, relative, relativePoint, x, y = placed[1], placed[2], placed[3], placed[4], placed[5]
        if type(relative) == "number" or relative == nil then
            relative, relativePoint, x, y = tab, point, placed[2], placed[3]
        end
        local rl, rt, rw, rh = Box(relative, tab, depth + 1)
        if not rl then return nil end
        local at = POINTS[relativePoint or point] or POINTS.TOPLEFT
        local ax, ay = rl + at[1] * rw + (x or 0), rt - at[2] * rh + (y or 0)
        local own = POINTS[point] or POINTS.TOPLEFT
        return ax - own[1] * width, ay + own[2] * height, width, height
    end
    local function Name(region)
        local text = region.__text ~= "" and region.__text or (region.label and region.label.__text) or region.__kind
        return tostring(text):sub(1, 50)
    end
    for _, key in ipairs(UI.TabKeys()) do
        UI.Show(key)
        UI.Refresh()
        local tab = UI.TabFrame(key)
        check(tab ~= nil, key .. ": the tab is built")
        local outside = {}
        for _, region in ipairs(Stub.frames) do
            if region.__parent == tab and region.__shown then
                local left, top, width, height = Box(region, tab, 0)
                if left and (top - height < -(UI.HEIGHT - MARGIN) or left + width > UI.WIDTH - MARGIN) then
                    outside[#outside + 1] = ("%s (bottom %d, right %d)"):format(Name(region), top - height, left + width)
                end
            end
        end
        eq(table.concat(outside, "; "), "", key .. ": everything fits inside the window")
    end
end

return T
