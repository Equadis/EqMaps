local Map, Data = OpenMapOcto, OpenMapOctoData
if not (GetMapInfo and GetCurrentMapContinent and GetCurrentMapZone and SetMapToCurrentZone
        and SetMapZoom and GetPlayerMapPosition) then
    function Map.Toggle()
        DEFAULT_CHAT_FRAME:AddMessage("EqMaps requires the legacy OctoWoW client.")
    end
    SLASH_OPENMAPOCTO1, SLASH_OPENMAPOCTO2 = "/openmapocto", "/omo"
    SlashCmdList.OPENMAPOCTO = Map.Toggle
    return
end
local min, max, abs = math.min, math.max, math.abs
local len, insert, remove, sort = table.getn, table.insert, table.remove, table.sort

local view, animation, drag, player, playerStatus
local nextPoll = 0
Map.Layout(Data)
local zones, bounds = {}, {left = 1e9, top = 1e9, right = -1e9, bottom = -1e9}
local function Grow(area)
    bounds.left = min(bounds.left, area.x)
    bounds.top = min(bounds.top, area.y)
    bounds.right = max(bounds.right, area.x + area.w)
    bounds.bottom = max(bounds.bottom, area.y + area.h)
end
for _, world in pairs(Data.worlds) do Grow(world) end
for key, area in pairs(Data.zones) do
    insert(zones, area)
    -- GM Island sits far off the art and would shrink the overview.
    if key ~= "gmisland" then Grow(area) end
end
sort(zones, function(a, b)
    if a.w == b.w then return a.id < b.id end
    return a.w > b.w
end)
local whole = {x = bounds.left, y = bounds.top, w = bounds.right - bounds.left, h = bounds.bottom - bounds.top}
local maxScale = 40
-- One wheel notch is this much. Dungeons and caves fade in a set number of
-- notches below zoomTop, the zoom where a 500-yard area fills the map. Small
-- places (entrances) need the full 40 to show, so that stays the hard limit.
Map.maxScale, Map.notch, Map.zoomTop = maxScale, 1.28, maxScale
function Map.NotchesFromMax(n) return Map.zoomTop / Map.notch ^ n end

BINDING_HEADER_OPENMAPOCTO = "EqMaps"
BINDING_NAME_OPENMAPOCTO_TOGGLE = "Toggle continuous map"

local frame = CreateFrame("Frame", "OpenMapOctoFrame", UIParent)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
frame:SetWidth(1024)
frame:SetHeight(768)
frame:SetFrameStrata("DIALOG")
-- The default world map's own border art: three rows of four tiles, with the
-- map showing through its 1002x668 window.
local corner = frame:CreateTexture(nil, "BACKGROUND")
corner:SetTexture(0, 0, 0, 1)
corner:SetPoint("TOPLEFT", frame, "TOPLEFT", 978, -2)
corner:SetWidth(44)
corner:SetHeight(21)
for row, name in ipairs({"Top", "Middle", "Bottom"}) do
    for column = 1, 4 do
        local piece = frame:CreateTexture(nil, "BORDER")
        piece:SetTexture("Interface\\WorldMap\\UI-WorldMap-" .. name .. column)
        piece:SetWidth(256)
        piece:SetHeight(256)
        piece:SetPoint("TOPLEFT", frame, "TOPLEFT", (column - 1) * 256, -(row - 1) * 256)
    end
end
frame:EnableMouse(true)
frame:Hide()
insert(UISpecialFrames, "OpenMapOctoFrame")

local canvas = CreateFrame("Frame", nil, frame)
canvas:SetPoint("TOPLEFT", frame, "TOPLEFT", 11, -70)
canvas:SetWidth(1002)
canvas:SetHeight(668)
canvas:EnableMouse(true)
canvas:EnableMouseWheel(true)
canvas:RegisterForDrag("LeftButton")

local paper = canvas:CreateTexture(nil, "BACKGROUND")
paper:SetAllPoints(canvas)
paper:SetTexture(0.31, 0.24, 0.15, 1)

local base = CreateFrame("Frame", nil, canvas)
base:SetAllPoints(canvas)
base:SetFrameLevel(canvas:GetFrameLevel() + 1)
local top = CreateFrame("Frame", nil, canvas)
top:SetAllPoints(canvas)
top:SetFrameLevel(canvas:GetFrameLevel() + 3)

-- Every name on the map is drawn in this frame, above all the pins.
local words = CreateFrame("Frame", nil, canvas)
words:SetAllPoints(canvas)
Map.words = words

local me = CreateFrame("Frame", nil, canvas)
me:SetAllPoints(canvas)
local marker = me:CreateTexture(nil, "OVERLAY")
marker:SetTexture("Interface\\Minimap\\MinimapArrow")
marker:SetWidth(34)
marker:SetHeight(34)
marker:Hide()

-- 1.12 has no way to ask which way the player faces except the minimap's own
-- arrow model. It is found once and kept.
local arrowModel, turned
local function Facing()
    if GetPlayerFacing then return GetPlayerFacing() end
    if not arrowModel and Minimap and Minimap.GetChildren then
        local children = {Minimap:GetChildren()}
        for i = 1, table.getn(children) do
            local child = children[i]
            local file = child.GetModel and child.GetFacing and child:GetModel()
            if type(file) == "string" and string.find(string.lower(file), "minimaparrow", 1, true) then
                arrowModel = child
            end
        end
        if not arrowModel and children[9] and children[9].GetFacing then arrowModel = children[9] end
    end
    if arrowModel then return arrowModel:GetFacing() end
end
Map.Facing = Facing

-- Turns the arrow by rotating the part of the picture each corner shows.
-- Facing is in radians, zero for north and growing counter-clockwise.
local function Turn()
    local facing = Facing() or 0
    if facing == turned then return end
    turned = facing
    local c, s = math.cos(facing) / 2, math.sin(facing) / 2
    marker:SetTexCoord(0.5 - c + s, 0.5 - s - c, 0.5 - c - s, 0.5 - s + c,
                       0.5 + c + s, 0.5 + s - c, 0.5 + c - s, 0.5 + s + c)
end

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", frame, "TOP", 0, -5)
title:SetText("EqMaps")

local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 17, 9)
status:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -17, 9)
status:SetJustifyH("LEFT")

local center
-- One frame and texture pool per stacking level.
local layers, built, detailLimit = {}, nil, 1600

local function Prepare()
    if built then return end
    Map.canvas, Map.top = canvas, top
    built = Map.Build(Data)
    for level = 1, built.highest do
        local layer = CreateFrame("Frame", nil, canvas)
        layer:SetAllPoints(canvas)
        layer:SetFrameLevel(base:GetFrameLevel() + level)
        layers[level] = { parent = layer, free = {}, total = 0 }
    end
    -- Labels, the player marker and floor buttons stay above every map layer.
    top:SetFrameLevel(base:GetFrameLevel() + built.highest + 1)
    me:SetFrameLevel(top:GetFrameLevel() + 11)
    words:SetFrameLevel(top:GetFrameLevel() + 60)
end
local labelPool, placed, placedCount = {}, {}, 0
local visible, visibleCount = {}, 0
local maxLabels = 48
local peakVisible, displayed, peakRenderTime, omitted = 0, 0, 0, 0
local Profile = debugprofilestop or function() return GetTime() * 1000 end

local function Button(label, width, offset, callback)
    local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -offset, -35)
    button:SetWidth(width)
    button:SetHeight(24)
    button:SetText(label)
    button:SetScript("OnClick", callback)
    return button
end

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = canvas:GetEffectiveScale()
    return x / scale - canvas:GetLeft(), canvas:GetTop() - y / scale
end

local function SetViewport()
    -- The border art cannot be resized by parts, so the whole window scales.
    frame:SetScale(min(1, UIParent:GetWidth() * 0.96 / 1024, UIParent:GetHeight() * 0.96 / 768))
end

local function WorldToScreen(x, y)
    return (x - view.x) * view.scale + view.w / 2,
           (y - view.y) * view.scale + view.h / 2
end

local function ClampView()
    view.x = Map.Clamp(view.x, bounds.left, bounds.right)
    view.y = Map.Clamp(view.y, bounds.top, bounds.bottom)
end

-- Zooming redraws every frame, so the painter keeps what it can. A tile that
-- leaves the screen keeps its texture, hidden and still loaded, and only what
-- changed is sent to the client.
local paint = {
    frame = 0, order = {}, count = 0,
    shown = {}, shownCount = 0, spare = {},
    idle = {}, first = 1, last = 0, waiting = 0,
    keep = 1200,     -- hidden textures left loaded
    budget = 24,    -- new textures loaded per frame while zooming or dragging
}

-- SetAlpha is avoided: it would flatten a gradient left on a pooled texture.
local function Shade(texture, draw)
    local first, second = draw.a0 * draw.alpha, draw.a1 * draw.alpha
    local light = draw.bright or 1
    if texture.c_first == first and texture.c_second == second and texture.c_grad == draw.grad
       and texture.c_light == light then return end
    texture.c_first, texture.c_second, texture.c_grad, texture.c_light = first, second, draw.grad, light
    if not draw.grad then
        texture:SetVertexColor(light, light, light, first)
    elseif not texture.SetGradientAlpha then
        texture:SetVertexColor(1, 1, 1, (first + second) / 2)
    elseif draw.grad == "VERTICAL" then
        -- The client takes the bottom colour first.
        texture:SetGradientAlpha("VERTICAL", 1, 1, 1, second, 1, 1, 1, first)
    else
        texture:SetGradientAlpha("HORIZONTAL", 1, 1, 1, first, 1, 1, 1, second)
    end
end

local function Park(tile)
    local texture = tile.texture
    texture:Hide()
    paint.last = paint.last + 1
    paint.idle[paint.last] = tile
    paint.waiting = paint.waiting + 1
    texture.slot = paint.last
end

-- Unloads the textures that have been off screen longest.
local function Trim()
    while paint.waiting > paint.keep do
        local tile = paint.idle[paint.first]
        paint.idle[paint.first] = nil
        paint.first = paint.first + 1
        if tile then
            local texture = tile.texture
            texture:SetTexture(nil)
            texture.slot, tile.texture = false, nil
            insert(layers[tile.level].free, texture)
            paint.waiting = paint.waiting - 1
        end
    end
end

local function Acquire(tile)
    local layer = layers[tile.level]
    local texture = remove(layer.free)
    if not texture then
        texture = layer.parent:CreateTexture(nil, "ARTWORK")
        layer.total = layer.total + 1
    end
    texture:SetTexture(tile.file)
    texture.c_x, texture.c_y, texture.c_w, texture.c_h, texture.c_u0, texture.c_u1, texture.c_v0, texture.c_v1 = nil
    texture.c_first, texture.c_second, texture.c_grad, texture.c_light = nil
    texture.c_live, texture.slot = false, false
    tile.texture = texture
    return texture
end

-- Returns true when some textures were left for a later frame.
local function Paint(budget)
    local shown, count, left = paint.spare, 0, false
    for i = 1, paint.count do
        local tile = paint.order[i]
        local draw, texture = tile.draw, tile.texture
        if texture then
            if texture.slot then
                paint.idle[texture.slot] = false
                texture.slot = false
                paint.waiting = paint.waiting - 1
            end
        elseif not budget or tile.always then
            texture = Acquire(tile)
        elseif budget > 0 then
            budget = budget - 1
            texture = Acquire(tile)
        else
            left = true
        end
        if texture then
            if texture.c_x ~= draw.x or texture.c_y ~= draw.y then
                texture.c_x, texture.c_y = draw.x, draw.y
                texture:SetPoint("TOPLEFT", canvas, "TOPLEFT", draw.x, -draw.y)
            end
            if texture.c_w ~= draw.w then texture.c_w = draw.w texture:SetWidth(draw.w) end
            if texture.c_h ~= draw.h then texture.c_h = draw.h texture:SetHeight(draw.h) end
            if texture.c_u0 ~= draw.u0 or texture.c_u1 ~= draw.u1 or texture.c_v0 ~= draw.v0 or texture.c_v1 ~= draw.v1 then
                texture.c_u0, texture.c_u1, texture.c_v0, texture.c_v1 = draw.u0, draw.u1, draw.v0, draw.v1
                texture:SetTexCoord(draw.u0, draw.u1, draw.v0, draw.v1)
            end
            Shade(texture, draw)
            if not texture.c_live then texture.c_live = true texture:Show() end
            count = count + 1
            shown[count] = tile
        end
    end
    for i = 1, paint.shownCount do
        local tile = paint.shown[i]
        if tile.stamp ~= paint.frame and tile.texture and tile.texture.c_live then
            tile.texture.c_live = false
            Park(tile)
        end
    end
    for i = count + 1, table.getn(shown) do shown[i] = nil end
    paint.spare, paint.shown, paint.shownCount = paint.shown, shown, count
    Trim()
    return left
end

local function AddTiles(tiles, alpha, limit, bright)
    local previous = paint.count
    for _, tile in ipairs(tiles) do
        local x, y = WorldToScreen(tile.x, tile.y)
        local w, h = tile.w * view.scale, tile.h * view.scale
        local l, t, bw, bh, u0, u1, v0, v1 = Map.Clip(
            x, y, w, h, tile.u1 - tile.u0, tile.v1 - tile.v0, view.w, view.h)
        if l then
            if paint.count == limit then
                -- Keep the lower-resolution background for the whole zone if
                -- the budget cannot cover its visible detail in this frame.
                for i = paint.count, previous + 1, -1 do paint.order[i].stamp = nil end
                paint.count = previous
                return false
            end
            local a0, a1 = tile.a0, tile.a1
            if tile.grad then
                local from, to = (l - x) / w, (l + bw - x) / w
                if tile.grad == "VERTICAL" then from, to = (t - y) / h, (t + bh - y) / h end
                a0, a1 = tile.a0 + (tile.a1 - tile.a0) * from, tile.a0 + (tile.a1 - tile.a0) * to
            end
            local draw = tile.draw
            if not draw then draw = {} tile.draw = draw end
            draw.x, draw.y, draw.w, draw.h = l, t, bw, bh
            draw.alpha, draw.a0, draw.a1, draw.grad, draw.bright = alpha, a0, a1, tile.grad, bright
            draw.u0, draw.u1 = u0 + tile.u0, u1 + tile.u0
            draw.v0, draw.v1 = v0 + tile.v0, v1 + tile.v0
            -- An inside map's tiles can also come round as zone tiles.
            if tile.stamp ~= paint.frame then
                tile.stamp = paint.frame
                paint.count = paint.count + 1
                paint.order[paint.count] = tile
            end
        end
    end
    return true
end

-- Bigger places get bigger names.
local function Sized(label, size)
    if label.textSize == size then return end
    label.textSize, label.shownName, label.fullFor = size, nil, nil
    local face = label.GetFont and label:GetFont()
    label:SetFont(face or "Fonts\\FRIZQT__.TTF", size)
end

function Map.HideText(label)
    label:Hide()
    local back = rawget(label, "back") if back then back:Hide() end
end

-- Puts a name at x, y. A name running past the map's edge shows the part that
-- is still on the map, cut to the letters that fit. Returns false when none of
-- it is, and true as the second result when it was cut.
-- Names are cut at the map edge itself (a pixel of slack).
local edgeMargin = 1

function Map.PlaceText(label, name, x, y)
    if label.fullFor ~= name then
        label.fullFor = name
        label.cut = name
        label:SetText(name)
        -- SetFont then SetText of the same string may not re-measure, so the
        -- width is measured once per name and scaled by the letter height.
        if label.measuredName ~= name then
            label.measuredName, label.measuredSize = name, rawget(label, "textSize") or 12
            label.measured = label:GetStringWidth()
        end
    end
    local full = label.measured * (rawget(label, "textSize") or 12) / label.measuredSize
    label.full = full
    local n = string.len(name)
    local left = x - full / 2
    local from, to = 1, n
    if full > 0 and n > 0 then
        if left < edgeMargin then from = math.ceil((edgeMargin - left) / full * n) + 1 end
        local over = left + full - (view.w - edgeMargin)
        if over > 0 then to = n - math.ceil(over / full * n) end
    end
    if from > to or y < edgeMargin or y > view.h - edgeMargin then
        Map.HideText(label)
        return false, true
    end
    local text = string.sub(name, from, to)
    if label.cut ~= text then label.cut = text label:SetText(text) end
    label:ClearAllPoints()
    local middle, width = x, full
    if from == 1 and to == n then
        label:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
    else
        local start = left + (from - 1) / n * full
        width = (to - from + 1) / n * full
        middle = start + width / 2
        label:SetPoint("LEFT", canvas, "TOPLEFT", start, -y)
    end
    label:Show()
    -- A soft dark glow behind the name keeps it readable over any ground.
    local back = rawget(label, "back")
    if not back then
        back = words:CreateTexture(nil, "BACKGROUND")
        back:SetTexture("Interface\\AddOns\\EqMaps\\Art\\Glow")
        back:SetVertexColor(0, 0, 0, 0.8)
        label.back = back
    end
    local height = (rawget(label, "textSize") or 12) * 2.4
    local glow = width * 1.5 + 28
    local gl, gr = math.max(0, middle - glow / 2), math.min(view.w, middle + glow / 2)
    back:SetWidth(math.max(1, gr - gl))
    back:SetHeight(height)
    back:ClearAllPoints()
    back:SetPoint("CENTER", canvas, "TOPLEFT", (gl + gr) / 2, -y)
    back:Show()
    return true, from ~= 1 or to ~= n
end

-- Takes the room for a name, unless an earlier one is already there.
local function Claim(x, first, last, half, pad)
    if x < -half or x > view.w + half or first < 1 or last > view.h - 1 then return false end
    for i = 1, placedCount do
        local active = placed[i]
        if first - pad < active.last + active.pad and last + pad > active.first - active.pad
           and abs(x - active.x) < half + active.half then
            return false
        end
    end
    placedCount = placedCount + 1
    local spot = placed[placedCount]
    if not spot then spot = {} placed[placedCount] = spot end
    spot.x, spot.first, spot.last, spot.half, spot.pad = x, first, last, half, pad
    return true
end

local function PlaceLabel(index, area, x, y)
    local label = labelPool[index]
    if not label then
        label = words:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetShadowColor(0.12, 0.07, 0.03, 1)
        label:SetShadowOffset(1, -1)
        label.levels = words:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label.levels:SetShadowColor(0.12, 0.07, 0.03, 1)
        label.levels:SetShadowOffset(1, -1)
        labelPool[index] = label
    end
    -- The letter height follows the zone's width on screen: small when the
    -- whole world is in view, so every name fits, growing as you zoom in.
    local size = math.floor(Map.Clamp(6 + area.w * view.scale * 0.03, 8, 24) + 0.5)
    Sized(label, size)
    local r, g, b, levels, lr, lg, lb = 1, 1, 1
    if Map.LabelStyle then r, g, b, levels, lr, lg, lb = Map.LabelStyle(area) end
    if label.shownName ~= area.name then
        label.shownName = area.name
        label:SetText(area.name)
        label.half = label:GetStringWidth() / 2 + 4
    end
    if label.red ~= r or label.green ~= g or label.blue ~= b then
        label.red, label.green, label.blue = r, g, b
        label:SetTextColor(r, g, b)
    end
    -- A level line goes under the name.
    local first, last = y, y
    if levels then last = y + size / 2 + 6 end
    if not Claim(x, first, last, label.half, size / 2) then return false end
    local shown, cut = Map.PlaceText(label, area.name, x, y)
    if not shown then label.levels:Hide() return true end
    if levels and not cut then
        if label.shownLevels ~= levels then
            label.shownLevels = levels
            label.levels:SetText(levels)
        end
        if label.lred ~= lr or label.lgreen ~= lg or label.lblue ~= lb then
            label.lred, label.lgreen, label.lblue = lr, lg, lb
            label.levels:SetTextColor(lr, lg, lb)
        end
        label.levels:SetPoint("CENTER", canvas, "TOPLEFT", x, -last)
        label.levels:Show()
    else
        label.levels:Hide()
    end
    return true
end

-- Area names, smaller, kept clear of the zone names and each other. Sizes run
-- from 0 (a room) to 3 (a wide stretch of land).
Map.placeTint = {[0] = 0.66, [1] = 0.74, [2] = 0.85, [3] = 1}
local places = {}
-- A name grows and whitens as the map zooms in: it fades in small and dim where
-- its size first shows, and reaches full size and white about six times closer.
local growSpan = math.log(6)
local function PlaceName(index, name, x, y, rank)
    local label = places[index]
    if not label then
        label = words:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(1, -1)
        places[index] = label
    end
    local from = Map.placeFrom[rank] or 0.1
    local t = Map.Clamp(math.log(view.scale / from) / growSpan, 0, 1)
    local base = Map.placeSizes[rank]
    local size = math.floor(base * (0.7 + 0.5 * t) + 0.5)
    Sized(label, size)
    if label.shownName ~= name then
        label.shownName = name
        label:SetText(name)
        label.half = label:GetStringWidth() / 2 + 4
        label.water = (string.find(name, "Sea", 1, true) and name ~= "The Sea of Cinders"
                       or string.find(name, "Ocean", 1, true)) and true or false
    end
    -- Dull at first, white when close; water goes from dull blue to light blue.
    local tint = (Map.placeTint[rank] or 1) * 0.8
    local shade = tint + (1 - tint) * t
    if label.water then
        label:SetTextColor(0.5 + 0.12 * t, 0.66 + 0.14 * t, 0.8 + 0.16 * t)
    else
        label:SetTextColor(shade, shade, shade)
    end
    if not Claim(x, y, y, label.half, size / 2) then return false end
    Map.PlaceText(label, name, x, y)
    local alpha = Map.Clamp(t * 4, 0, 1) -- fully in by a quarter of the way
    label:SetAlpha(alpha)
    local back = rawget(label, "back")
    if back then back:SetAlpha(alpha) end
    return true
end

-- The seas, named where their names stand in the zones' own data: one label for
-- each sea, at the middle of those spots, shown on the far views where the zone
-- names do not carry them.
local seaPool, seaList = {}, nil
Map.seaMoves = {
    ["South Seas1"] = {-3600, 2200},     -- off Tel'Abim, to its west and south
    ["South Seas0"] = {3800, 1600},      -- off Gillijim's Isle, to its east and south
    ["The Veiled Sea1"] = {-4200, -1500}, -- out past Teldrassil's waters
    ["The Forbidding Sea0"] = {-900, 0}, -- off the eastern kingdoms' east coast
}
-- Which way is open water from each name's coast: {east, south}, pointing away from land.
Map.seaPush = {
    ["South Seas1"] = {-0.5, 1},
    ["South Seas0"] = {0.6, 1},
    ["The Veiled Sea1"] = {-1, -0.3},
    ["The Forbidding Sea0"] = {1, 0},
}

-- True when any terrain tile lies within `reach` tiles of the point: land, or its coast.
local function NearLand(world, x, y, reach)
    local tiles = Map.terrain and Map.terrain.tiles and Map.terrain.tiles[world]
    if not tiles then return false end
    local k, ox, oy = 1, 0, 0
    if world == 0 then k, ox, oy = Map.eastScale, Map.eastX, Map.eastLift end
    local size = 533.3333 * k
    local c = math.floor((x - ox) / size) + 32
    local r = math.floor((y - oy) / size) + 32
    for dc = -reach, reach do
        for dr = -reach, reach do
            if tiles[(c + dc) * 64 + (r + dr)] then return true end
        end
    end
    return false
end

function Map.SeaLabels()
    if seaList then return seaList end
    local spots = {}
    for _, area in pairs(Data.zones) do
        for _, entry in ipairs(Map.Places and Map.Places(area) or {}) do
            local name = entry[1]
            if entry[4] == 3 and string.find(name, "Sea", 1, true) and name ~= "The Sea of Cinders" then
                local wx, wy = Map.Project(area, entry[2] / Map.artWidth, entry[3] / Map.artHeight)
                -- The Great Sea lies between the continents: one name for both coasts.
                local key = name == "The Great Sea" and name or name .. area.world
                spots[key] = spots[key] or {name = name}
                insert(spots[key], {x = wx, y = wy})
            end
        end
    end
    seaList = {}
    for key, list in pairs(spots) do
        local sx, sy = 0, 0
        for _, spot in ipairs(list) do sx, sy = sx + spot.x, sy + spot.y end
        local at
        if key == "The Great Sea" then
            at = {x = sx / len(list), y = sy / len(list)}
        else
            -- Spread along a coast, so the mean may be on land: take the spot nearest the middle.
            local ys = {}
            for i, spot in ipairs(list) do ys[i] = spot.y end
            sort(ys)
            local mid = ys[math.floor((len(ys) + 1) / 2)]
            for _, spot in ipairs(list) do
                if not at or abs(spot.y - mid) < abs(at.y - mid) then at = spot end
            end
        end
        -- The spots lie on the coast; each name is moved out over open water,
        -- clear of the islands: {east, south} in map units.
        local move = Map.seaMoves[key] or {0, 0}
        local sx2, sy2 = at.x + move[1], at.y + move[2]
        -- Then on out until no land is within five tiles, so no name touches an island.
        local push, world = Map.seaPush[key], tonumber(string.sub(key, -1))
        if push and world then
            local steps = 0
            while steps < 40 and NearLand(world, sx2, sy2, 5) do
                sx2, sy2 = sx2 + push[1] * 400, sy2 + push[2] * 400
                steps = steps + 1
            end
        end
        insert(seaList, {name = list.name, x = sx2, y = sy2})
    end
    sort(seaList, function(a, b) return a.name < b.name end)
    return seaList
end

local function SeaNames(minimap)
    local used = 0
    if minimap and view.scale < Map.placeFrom[3] then
        for _, sea in ipairs(Map.SeaLabels()) do
            local x, y = WorldToScreen(sea.x, sea.y)
            if x > -300 and y > 0 and x < view.w + 300 and y < view.h then
                local label = seaPool[used + 1]
                if not label then
                    label = words:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                    label:SetTextColor(0.62, 0.8, 0.96)
                    label:SetShadowColor(0, 0, 0, 1)
                    label:SetShadowOffset(1, -1)
                    seaPool[used + 1] = label
                end
                -- Grows with the zoom, and gives way to the zone names as they take over.
                local size = math.floor(Map.Clamp(11 + view.scale * 170, 12, 26) + 0.5)
                Sized(label, size)
                label:SetAlpha(Map.Clamp((Map.placeFrom[3] - view.scale) / (Map.placeFrom[3] * 0.35), 0, 1))
                if label.shownName ~= sea.name then
                    label.shownName = sea.name
                    label:SetText(sea.name)
                    label.half = label:GetStringWidth() / 2 + 4
                end
                if Claim(x, y, y, label.half, 10) then
                    Map.PlaceText(label, sea.name, x, y)
                    used = used + 1
                end
            end
        end
    end
    for i = used + 1, len(seaPool) do Map.HideText(seaPool[i]) end
end

local function PlaceNames(minimap)
    local used = 0
    -- The biggest are placed first, so they keep their room.
    for rank = 3, 0, -1 do
        if minimap and view.scale >= Map.placeFrom[rank] then
            for _, region in ipairs(visible) do
                local area = region.area
                for _, entry in ipairs(Map.Places(area) or {}) do
                    if entry[4] == rank and used < 150 then
                        local wx, wy = Map.Project(area, entry[2] / Map.artWidth, entry[3] / Map.artHeight)
                        local x, y = WorldToScreen(wx, wy)
                        -- A name from inside a building belongs on its cave or city picture.
                        if x > -200 and y > 0 and x < view.w + 200 and y < view.h
                           and not (Map.Covered and Map.Covered(wx, wy))
                           and (entry[5] or not (Map.CaveCovers and Map.CaveCovers(wx, wy)))
                           and PlaceName(used + 1, entry[1], x, y, rank) then
                            used = used + 1
                        end
                    end
                end
            end
        end
    end
    for i = used + 1, len(places) do Map.HideText(places[i]) end
end

-- Party and raid members. Names of everyone under the cursor share one tooltip.
local group, dots = {}, {}
-- ECO's class markers (Icons\Class\<CLASS>.tga); anyone else gets GREY.
local ClassFile = {DRUID = 1, HUNTER = 1, MAGE = 1, PALADIN = 1, PRIEST = 1,
    ROGUE = 1, SHAMAN = 1, WARLOCK = 1, WARRIOR = 1}

local function Dot(index)
    local dot = dots[index]
    if not dot then
        dot = CreateFrame("Button", nil, canvas)
        dot:SetWidth(16)
        dot:SetHeight(16)
        local icon = dot:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(dot)
        icon:SetTexture(Map.root .. "Icons\\Class\\GREY")
        icon:SetTexCoord(13 / 64, 47 / 64, 15 / 64, 49 / 64)
        dot.icon, dot.c_class = icon, "GREY"
        dot:SetScript("OnEnter", function()
            GameTooltip:SetOwner(dot, "ANCHOR_RIGHT")
            local first = true
            for _, other in ipairs(dots) do
                if other:IsShown() and abs(other.sx - dot.sx) < 8 and abs(other.sy - dot.sy) < 8 then
                    local colour = RAID_CLASS_COLORS and RAID_CLASS_COLORS[other.member.class]
                    local r, g, b = 1, 1, 1
                    if colour then r, g, b = colour.r, colour.g, colour.b end
                    if first then
                        GameTooltip:SetText(other.member.name, r, g, b)
                        first = false
                    else
                        GameTooltip:AddLine(other.member.name, r, g, b)
                    end
                end
            end
            GameTooltip:Show()
        end)
        dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        dot:RegisterForDrag("LeftButton")
        dot:SetScript("OnDragStart", function() Map.StartDrag() end)
        dot:SetScript("OnDragStop", function() Map.StopDrag() end)
        dots[index] = dot
    end
    return dot
end

-- The "Party and raid members" switch under Types; every map's markers obey it.
function Map.GroupShown()
    return not (type(OpenMapOctoOptions) == "table" and OpenMapOctoOptions.icon_group == false)
end

local function UpdateGroup()
    local used = 0
        for _, member in ipairs(Map.GroupShown() and group or {}) do
            local x, y = WorldToScreen(member.x, member.y)
            if x > 8 and x < view.w - 8 and y > 8 and y < view.h - 8 then
                used = used + 1
                local dot = Dot(used)
                dot.member, dot.sx, dot.sy = member, x, y
                local class = ClassFile[member.class or ""] and member.class or "GREY"
                if dot.c_class ~= class then
                    dot.c_class = class
                    dot.icon:SetTexture(Map.root .. "Icons\\Class\\" .. class)
                end
                dot:SetFrameLevel(top:GetFrameLevel() + 10)
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
                dot:Show()
            end
        end
    for i = used + 1, len(dots) do dots[i]:Hide() end
end

local function UpdatePlayer()
    -- a building's window has your arrow and group; the world map's would float over it
    local indoors = Map.InstanceShown and Map.InstanceShown()
    if indoors and indoors.building then
        marker:Hide()
        for i = 1, len(dots) do dots[i]:Hide() end
        return
    end
    UpdateGroup()
    marker:Hide()
    if player then
        local x, y = WorldToScreen(player.x, player.y)
        if x > 12 and x < view.w - 12 and y > 12 and y < view.h - 12 then
            marker:ClearAllPoints()
            marker:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
            me:SetFrameLevel(top:GetFrameLevel() + 11)
            Turn()
            marker:Show()
        end
    end
    if player then
        local label = player.zone
        status:SetText(label .. "    ·    Scroll to zoom · Drag to pan")
    else
        status:SetText((playerStatus or "Finding player position") .. "    ·    Scroll to zoom · Drag to pan")
    end
end

-- Dungeon inside maps, drawn over the world.
local function Interior()
    -- Map.Inside lives in Dungeons.lua, which is switched off: caves must not wait for it.
    if Map.Inside then
        local x, y = Cursor()
        if not (x > 0 and y > 0 and x < view.w and y < view.h) then x, y = view.w / 2, view.h / 2 end
        local tiles, alpha = Map.Inside(view, view.x + (x - view.w / 2) / view.scale,
                                        view.y + (y - view.h / 2) / view.scale, built.highest)
        if tiles then AddTiles(tiles, alpha, detailLimit + 100) end
    end
    if Map.Caves then
        Map.Caves(view, built.highest - 1, function(list, shade, bright) AddTiles(list, shade, detailLimit + 100, bright) end)
    end
end

local function Nearest(a, b)
    if a.distance == b.distance then return a.area.id < b.area.id end
    return a.distance < b.distance
end

local function ShowTerrain(list, alpha) AddTiles(list, alpha, detailLimit) end

local function Gather()
    local minimap = true
    if not paper.minimap then
        paper.minimap = true
        paper:SetTexture(Map.sea[1], Map.sea[2], Map.sea[3], 1)
    end
    Map.Terrain(view, ShowTerrain)
    Interior()

    placedCount, visibleCount = 0, 0
    local nextLabel = 1
    for _, area in ipairs(zones) do
        local x, y = WorldToScreen(area.x, area.y)
        local w, h = area.w * view.scale, area.h * view.scale
        if x + w > 0 and y + h > 0 and x < view.w and y < view.h then
            local alpha = Map.ZoneAlpha(view.scale)
            -- A city's art waits until it is wide enough to read.
            if area.city then alpha = min(alpha, Map.DetailAlpha(w, false)) end
            if alpha > 0.02 then
                local dx, dy = x + w / 2 - view.w / 2, y + h / 2 - view.h / 2
                visibleCount = visibleCount + 1
                local entry = visible[visibleCount]
                if not entry then entry = {} visible[visibleCount] = entry end
                entry.area, entry.alpha, entry.distance = area, alpha, dx * dx + dy * dy
            end
            if not (Map.Covered and Map.Covered(area.x + area.w / 2, area.y + area.h / 2))
               and not (Map.CaveCovers and Map.CaveCovers(area.x + area.w / 2, area.y + area.h / 2))
               and not (minimap and area.painted)
               and w > 58 and nextLabel <= maxLabels
               and PlaceLabel(nextLabel, area, x + w / 2, y + h / 2) then
                nextLabel = nextLabel + 1
            end
        end
    end
    for i = nextLabel, len(labelPool) do
        Map.HideText(labelPool[i])
        labelPool[i].levels:Hide()
    end
    for i = visibleCount + 1, len(visible) do visible[i] = nil end
    sort(visible, Nearest)
    omitted = 0
    for _, region in ipairs(visible) do
    end
    PlaceNames(minimap)
    SeaNames(minimap)
end

local function Draw(budget)
    -- nothing to draw before the first view is set (the map has not been opened)
    if not view then return end
    local started = Profile()
    paint.frame, paint.count = paint.frame + 1, 0
    Gather()
    -- a building's own window carries the pins while it is open (Interiors.lua)
    local indoors = Map.InstanceShown and Map.InstanceShown()
    if indoors and indoors.building then
        paint.left = Paint(type(budget) == "number" and budget or nil)
        displayed = paint.shownCount
        -- the building's window has your arrow and group: none of the world map's own
        marker:Hide()
        for i = 1, len(dots) do dots[i]:Hide() end
        return
    end
    if Map.InteriorPinsEnd and Map.InteriorPinsLifted and Map.InteriorPinsLifted() then
        Map.InteriorPinsEnd()
        return
    end
    if Map.DrawQuestie then Map.DrawQuestie(WorldToScreen, view) end
    if Map.DrawIcons then Map.DrawIcons(WorldToScreen, view) end
    if Map.DrawPfQuest then Map.DrawPfQuest(WorldToScreen, view) end
    if Map.DrawWaypoints then Map.DrawWaypoints(WorldToScreen, view) end
    if Map.DrawDungeons then Map.DrawDungeons(WorldToScreen, view) end
    if Map.DrawInteriors then Map.DrawInteriors(WorldToScreen, view) end
    if Map.DrawTransports then Map.DrawTransports(WorldToScreen, view) end
    paint.left = Paint(type(budget) == "number" and budget or nil)
    displayed = paint.shownCount
    peakVisible = max(peakVisible, displayed)
    peakRenderTime = max(peakRenderTime, Profile() - started)
    UpdatePlayer()
end
Map.Redraw = Draw

local function Save()
    if not view then return end
    OpenMapOctoDB = { layout = 2, x = view.x, y = view.y, zoom = view.scale / view.fit }
end

local function Numeric(value, fallback)
    if type(value) == "number" and abs(value) < 1e12 then return value end
    return fallback
end

local function SetView(x, y, scale)
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local fit = Map.Fit(whole, w, h)
    Prepare()
    view = {w = w, h = h, fit = fit, scale = Map.Clamp(scale or fit, fit, maxScale), x = x, y = y}
    drag, animation = nil, nil
    ClampView()
end

local function ShowContinent(id)
    local world = Data.worlds[id]
    SetView(world.x + world.w / 2, world.y + world.h / 2,
            Map.Fit(world, canvas:GetWidth(), canvas:GetHeight()))
end

local function Restore(saved, id)
    if saved and saved.layout == 2 then
        local fit = Map.Fit(whole, canvas:GetWidth(), canvas:GetHeight())
        SetView(Numeric(saved.x, whole.x + whole.w / 2), Numeric(saved.y, whole.y + whole.h / 2),
                Numeric(saved.zoom, 1) * fit)
    elseif id then
        ShowContinent(id)
    else
        SetView(whole.x + whole.w / 2, whole.y + whole.h / 2)
    end
end

-- Moves the map so the zone fills the view, centred on the point.
-- Moves the view without changing the zoom.
function Map.PanTo(x, y)
    SetView(x, y, view.scale)
    Draw()
    Save()
end

function Map.GoTo(x, y, area)
    SetView(x, y, Map.Fit(area, view.w, view.h))
    Draw()
    Save()
end

local function Poll()
    player, playerStatus = Map.ReadPlayer()
    group = Map.ReadGroup()
    if player then center:Enable() else center:Disable() end
    UpdatePlayer()
end

local function CentreOnPlayer()
    Poll()
    if not player then return end
    local near = Map.Fit(Data.worlds[player.world], view.w, view.h) * 5
    SetView(player.x, player.y, max(view.scale, near))
    Draw()
    Save()
end
Map.CentreOnPlayer = CentreOnPlayer
center = Button("Centre", 68, 110, CentreOnPlayer)

-- The M key and the minimap button both call ToggleWorldMap, which this addon
-- takes over. The function it replaces is kept for the default map.
local stockToggle, replacedToggle, passing = ToggleWorldMap, ToggleWorldMap, false

local function ToggleDefault()
    if replacedToggle then
        passing = true
        local ok, message = pcall(replacedToggle)
        passing = false
        if not ok then DEFAULT_CHAT_FRAME:AddMessage("EqMaps: " .. tostring(message)) end
    elseif WorldMapFrame:IsShown() then
        HideUIPanel(WorldMapFrame)
    else
        ShowUIPanel(WorldMapFrame)
    end
end

-- "Always use the game's map": the map key opens the painted default map.
function Map.UseDefault()
    return type(OpenMapOctoOptions) == "table" and OpenMapOctoOptions.defaultMap == true
end

-- The way back, on the game's map itself.
local back
function Map.SyncDefaultButton()
    if not (WorldMapFrame and WorldMapButton) then return end
    if not back then
        if not Map.UseDefault() then return end
        back = CreateFrame("Button", "EqMapsBackButton", WorldMapFrame, "UIPanelButtonTemplate")
        back:SetPoint("TOPRIGHT", WorldMapButton, "TOPRIGHT", -4, -4)
        back:SetWidth(80)
        back:SetHeight(24)
        back:SetFrameLevel(WorldMapButton:GetFrameLevel() + 10)
        back:SetText("EqMaps")
        back:SetScript("OnClick", function()
            OpenMapOctoOptions.defaultMap = false
            back:Hide()
            HideUIPanel(WorldMapFrame)
            if not frame:IsShown() then Map.Toggle() end
        end)
    end
    if Map.UseDefault() then back:Show() else back:Hide() end
end

-- Leaving a dungeon's map lands on the world map, whichever one is in use.
function Map.ShowWorld()
    if Map.UseDefault() then
        frame:Hide()
        if WorldMapFrame and not WorldMapFrame:IsShown() then ToggleDefault() end
        Map.SyncDefaultButton()
    elseif not frame:IsShown() then
        Map.Toggle()
    end
end

local function DefaultMap()
    frame:Hide()
    if WorldMapFrame and not WorldMapFrame:IsShown() then ToggleDefault() end
end
Button("Default map", 94, 12, DefaultMap)
local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 4)
close:SetScript("OnClick", function() frame:Hide() end)

canvas:SetScript("OnMouseWheel", function(_, amount)
    local delta = amount or arg1
    if not delta or delta == 0 then return end
    -- Shift and the wheel change floors while a dungeon with floors is open.
    if IsShiftKeyDown and IsShiftKeyDown() and Map.StepFloor and Map.StepFloor(delta) then return end
    local target = animation and animation.target or view.scale
    local scale = Map.Clamp(target * (1.28 ^ delta), view.fit, maxScale)
    if scale == view.scale then animation = nil return end
    local x, y = Cursor()
    animation = {
        before = view.scale, target = scale, elapsed = 0,
        dx = x - view.w / 2, dy = y - view.h / 2,
    }
end)

function Map.StartDrag()
    animation = nil
    local x, y = Cursor()
    local picture = IsAltKeyDown and IsAltKeyDown() and Map.GrabPicture and Map.GrabPicture()
    drag = {x = x, y = y, picture = picture}
end

function Map.StopDrag()
    drag = nil
    Save()
end

-- Where the cursor is in world yards.
function Map.CursorWorld()
    local x, y = Cursor()
    return view.x + (x - view.w / 2) / view.scale, view.y + (y - view.h / 2) / view.scale
end
canvas:SetScript("OnMouseUp", function()
    if arg1 == "RightButton" and IsAltKeyDown and IsAltKeyDown() and Map.ResetPicture and Map.ResetPicture() then return end
    if Map.CanvasClick then Map.CanvasClick(arg1) end
end)
canvas:SetScript("OnDragStart", Map.StartDrag)
canvas:SetScript("OnDragStop", Map.StopDrag)

frame:SetScript("OnUpdate", function(_, elapsed)
    elapsed = elapsed or arg1 or 0
    local now = GetTime()
    if now >= nextPoll then
        Poll()
        if Map.WatchInterior then Map.WatchInterior() end
        nextPoll = now + 0.25
    end
    if player then Turn() end
    local drawn
    if drag then
        local x, y = Cursor()
        if x ~= drag.x or y ~= drag.y then
            if drag.picture then
                Map.MovePicture((x - drag.x) / view.scale, (y - drag.y) / view.scale)
            else
                view.x = view.x + (drag.x - x) / view.scale
                view.y = view.y + (drag.y - y) / view.scale
            end
            drag.x, drag.y = x, y
            ClampView()
            Draw(paint.budget)
            drawn = true
        end
    end
    if animation then
        animation.elapsed = animation.elapsed + elapsed
        local blend = min(animation.elapsed / 0.13, 1)
        local scale = animation.target
        if blend < 1 then
            scale = animation.before * (animation.target / animation.before) ^ (1 - (1 - blend) ^ 2)
        end
        view.x, view.y = Map.ZoomAt(view.x, view.y, view.scale, scale, animation.dx, animation.dy)
        view.scale = scale
        ClampView()
        Draw(paint.budget)
        drawn = true
        if blend >= 1 then animation = nil Save() end
    end
    if paint.left and not drawn then Draw(paint.budget) end
end)

frame:SetScript("OnHide", function()
    Save()
    drag, animation = nil, nil
    if Map.ResetDungeon then Map.ResetDungeon() end
    if Map.ResetIcons then Map.ResetIcons() end
    paint.frame, paint.count = paint.frame + 1, 0
    paint.left = Paint()
    displayed, omitted = 0, 0
end)

local events = CreateFrame("Frame")
for _, name in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "UI_SCALE_CHANGED"}) do
    events:RegisterEvent(name)
end
events:SetScript("OnEvent", function(_, name)
    local change = name or event
    if change == "UI_SCALE_CHANGED" then
        if frame:IsShown() then
            Save()
            SetViewport()
            Restore(OpenMapOctoDB)
            Draw()
        end
    else
        Map.ResetPlayer()
        nextPoll = 0
    end
end)

function Map.Toggle()
    if frame:IsShown() then frame:Hide() return end
    if WorldMapFrame and WorldMapFrame:IsShown() then ToggleDefault() end
    local saved = OpenMapOctoDB
    if type(saved) ~= "table" then saved = nil end
    player, playerStatus = Map.ReadPlayer()
    group = Map.ReadGroup()
    SetViewport()
    Restore(saved, player and player.world)
    -- Every opening centres on the player, as the Centre button does.
    if player then
        local near = Map.Fit(Data.worlds[player.world], view.w, view.h) * 5
        SetView(player.x, player.y, max(view.scale, near))
        -- A dungeon with a known position still opens fitted to the dungeon.
        local _, _, fit = Map.InstanceView and Map.InstanceView(view.w, view.h)
        if fit then SetView(player.x, player.y, fit) end
    elseif Map.InstanceView then
        -- In a dungeon or raid there is no position: open on the dungeon.
        local x, y, scale = Map.InstanceView(view.w, view.h)
        if x then SetView(x, y, scale) end
    end
    frame:Show()
    if player then center:Enable() else center:Disable() end
    nextPoll = GetTime() + 0.25
    Draw()
    -- standing in a building, its own plan opens over the world
    if Map.ShowInterior then Map.ShowInterior() end
end

local function InBattleground()
    -- Winter Veil Vale is a world of its own that the continent map cannot show.
    if Map.battlegrounds and GetRealZoneText and Map.battlegrounds[GetRealZoneText() or ""] then return true end
    if not IsInInstance then return false end
    local _, kind = IsInInstance()
    return kind == "pvp"
end

local function OnMapKey()
    -- A replaced function may call back into this one.
    if passing then
        if stockToggle then stockToggle() end
    elseif Map.ToggleInstance and Map.ToggleInstance() then
        return
    elseif Map.ToggleBattleground and InBattleground() and Map.ToggleBattleground() then
        return
    elseif not frame:IsShown() and (Map.UseDefault() or InBattleground() or (WorldMapFrame and WorldMapFrame:IsShown())) then
        ToggleDefault()
        Map.SyncDefaultButton()
    else
        Map.Toggle()
    end
end

-- Other addons replace ToggleWorldMap too, at login or when their settings
-- change, so it is checked every frame and taken back.
local keeper, entered = CreateFrame("Frame"), false
keeper:RegisterEvent("PLAYER_ENTERING_WORLD")
keeper:SetScript("OnEvent", function()
    entered = true
    Map.SyncDefaultButton()
end)
keeper:SetScript("OnUpdate", function()
    if entered and ToggleWorldMap ~= OnMapKey then
        replacedToggle = ToggleWorldMap
        ToggleWorldMap = OnMapKey
    end
end)

SLASH_OPENMAPOCTO1, SLASH_OPENMAPOCTO2 = "/openmapocto", "/omo"
SlashCmdList.OPENMAPOCTO = function(message)
    if string.lower(message or "") == "stats" then
        local pooled = 0
        for _, pool in pairs(layers) do pooled = pooled + pool.total end
        DEFAULT_CHAT_FRAME:AddMessage(string.format(
            "EqMaps: %d visible tiles (%d peak), %d pooled texture objects, %d labels, %d regions using background only, %.1f ms max Lua draw",
            displayed, peakVisible, pooled, len(labelPool), omitted, peakRenderTime))
    else
        Map.Toggle()
    end
end
