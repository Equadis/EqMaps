local Map = {}
OpenMapOcto = Map

local min, max = math.min, math.max
local insert = table.insert
Map.artWidth, Map.artHeight = 1002, 668

-- The folder can be named anything that matches its .toc (a downloaded zip
-- unpacks as OpenMap-Octo-main), so art paths are built from the real name.
Map.folder = "OpenMap-Octo"
if GetNumAddOns and GetAddOnInfo then
    for i = 1, GetNumAddOns() do
        local name = GetAddOnInfo(i)
        if name and string.find(name, "^OpenMap%-Octo") then Map.folder = name break end
    end
end
Map.root = "Interface\\AddOns\\" .. Map.folder .. "\\"

function Map.Clamp(value, low, high)
    return max(low, min(high, value))
end

function Map.Fit(world, width, height)
    return min(width / world.w, height / world.h)
end

function Map.ZoomAt(x, y, scale, nextScale, dx, dy)
    return x + dx * (1 / scale - 1 / nextScale),
           y + dy * (1 / scale - 1 / nextScale)
end

function Map.Project(area, u, v)
    return area.x + u * area.w, area.y + v * area.h
end

function Map.IsPosition(u, v)
    return type(u) == "number" and type(v) == "number"
       and u >= 0 and u <= 1 and v >= 0 and v <= 1
       and (u ~= 0 or v ~= 0)
end

-- Geometry is in world yards; the viewport uses UI units.
-- Adjust UVs together with the clipped rectangle on clients without clipping.
function Map.Clip(x, y, w, h, u, v, width, height)
    local left, top = max(0, x), max(0, y)
    local right, bottom = min(width, x + w), min(height, y + h)
    if right <= left or bottom <= top then return end
    return left, top, right - left, bottom - top,
           (left - x) * u / w, (right - x) * u / w,
           (top - y) * v / h, (bottom - y) * v / h
end

local function PowerOfTwo(size)
    local n = 16
    while n < size do n = n * 2 end
    return n
end

-- A fade is four page positions: clear, solid, solid, clear. Two equal
-- positions make a hard edge.
local function Ramp(fade, value)
    if value < fade[1] or value > fade[4] then return 0 end
    if value < fade[2] then return (value - fade[1]) / (fade[2] - fade[1]) end
    if value > fade[3] then return (fade[4] - value) / (fade[4] - fade[3]) end
    return 1
end

local function Cuts(low, high, fade)
    low, high = max(low, fade[1]), min(high, fade[4])
    if low >= high then return nil end
    local list = {low}
    if fade[2] > low and fade[2] < high then insert(list, fade[2]) end
    if fade[3] > list[table.getn(list)] and fade[3] < high then insert(list, fade[3]) end
    insert(list, high)
    return list
end

local function Frame(width, height, inset, feather)
    return {inset, inset + feather, width - inset - feather, width - inset},
           {inset, inset + feather, height - inset - feather, height - inset}
end

-- Slice one piece of art into textures. The client can only fade a texture in
-- one direction, so each slice is flat, a one-way gradient, or (at corners) a
-- short stack of gradients.
local function Slice(out, area, name, width, height, x, y, padded, missing, fx, fy)
    local index = 0
    local path = "Interface\\WorldMap\\" .. (area.token) .. "\\" .. name
    local sx, sy = area.w / Map.artWidth, area.h / Map.artHeight
    -- Base tiles with a sea name painted out come from the Sea folder.
    local repainted = name == area.token and Map.repainted and Map.repainted[name]
    for row = 0, height - 1, 256 do
        for col = 0, width - 1, 256 do
            index = index + 1
            local w, h = min(256, width - col), min(256, height - row)
            local sourceW, sourceH = 256, 256
            if padded then sourceW, sourceH = PowerOfTwo(w), PowerOfTwo(h) end
            local ox, oy = x + col, y + row
            local xs = Cuts(max(0, ox), min(Map.artWidth, ox + w), fx)
            local ys = Cuts(max(0, oy), min(Map.artHeight, oy + h), fy)
            local function Emit(l, r, t, b, a0, a1, grad)
                if a0 <= 0.001 and a1 <= 0.001 then return end
                insert(out, {
                    file = repainted and repainted[index] and Map.root .. "Sea\\" .. name .. index
                           or path .. index,
                    x = area.x + l * sx, y = area.y + t * sy,
                    w = (r - l) * sx, h = (b - t) * sy,
                    u0 = (l - ox) / sourceW, v0 = (t - oy) / sourceH,
                    u1 = (r - ox) / sourceW, v1 = (b - oy) / sourceH,
                    a0 = a0, a1 = a1, grad = grad,
                })
            end
            if xs and ys and not missing[index] then
                for j = 1, table.getn(ys) - 1 do
                    local t, b = ys[j], ys[j + 1]
                    local top, bottom = Ramp(fy, t), Ramp(fy, b)
                    for i = 1, table.getn(xs) - 1 do
                        local l, r = xs[i], xs[i + 1]
                        local left, right = Ramp(fx, l), Ramp(fx, r)
                        local flatX = math.abs(left - right) < 0.001
                        local flatY = math.abs(top - bottom) < 0.001
                        if flatX and flatY then
                            Emit(l, r, t, b, left * top, left * top)
                        elseif flatX then
                            Emit(l, r, t, b, left * top, left * bottom, "VERTICAL")
                        elseif flatY then
                            Emit(l, r, t, b, left * top, right * top, "HORIZONTAL")
                        else
                            for k = 0, 5 do
                                local t1, b1 = t + (b - t) * k / 6, t + (b - t) * (k + 1) / 6
                                local mid = Ramp(fy, (t1 + b1) / 2)
                                Emit(l, r, t1, b1, left * mid, right * mid, "HORIZONTAL")
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

-- A page whose floor plan has been cut from its parchment is one texture with
-- its own soft edge. Cuts.lua says where on the page it sits.
local function Cut(area, token)
    local box = Map.cuts and Map.cuts[token]
    if not box then return nil end
    local sx, sy = area.w / Map.artWidth, area.h / Map.artHeight
    return {{file = Map.root .. "Art\\" .. token,
             x = area.x + box[1] * sx, y = area.y + box[2] * sy, w = box[3] * sx, h = box[4] * sy,
             u0 = 0, v0 = 0, u1 = 1, v1 = 1, a0 = 1, a1 = 1}}
end

local function Page(area, token, inset, feather)
    local fx, fy = Frame(Map.artWidth, Map.artHeight, inset, feather)
    local source = {token = token, x = area.x, y = area.y, w = area.w, h = area.h}
    return Slice({}, source, token, Map.artWidth, Map.artHeight, 0, 0, false, area.missing or {}, fx, fy)
end

-- Kalimdor and the Eastern Kingdoms share one map: the east is moved beside the
-- west, and their sea art cross-fades along the join.
Map.eastX = 18000
Map.seamLeft, Map.seamRight = 9300, 10600

function Map.Layout(data)
    if data.joined then return end
    data.joined = true
    -- The east is enlarged a few percent so both continent sheets are the same
    -- height and their top and bottom edges meet.
    local west, east = data.worlds[1], data.worlds[0]
    local scale = west.h / east.h
    local lift = west.y - east.y * scale
    Map.eastScale, Map.eastLift = scale, lift
    local function Move(area)
        area.x, area.y = area.x * scale + Map.eastX, area.y * scale + lift
        area.w, area.h = area.w * scale, area.h * scale
    end
    Move(east)
    for _, area in pairs(data.zones) do
        if area.world == 0 then Move(area) end
    end
end

local function Continent(world, left, right)
    local sx = world.w / Map.artWidth
    local fx = {0, 0, Map.artWidth, Map.artWidth}
    local fy = {0, 0, Map.artHeight, Map.artHeight}
    if right then
        local edge = (right - world.x) / sx
        fx[3], fx[4] = edge, edge
    end
    if left then
        fx[1], fx[2] = (left[1] - world.x) / sx, (left[2] - world.x) / sx
    end
    return Slice({}, world, world.token, Map.artWidth, Map.artHeight, 0, 0, false, world.missing, fx, fy)
end

-- Adjacent slices share an edge; the slack keeps rounding from calling that overlap.
local function Overlaps(a, b)
    return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5
       and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end

local function Bounds(tiles)
    local l, t, r, b = 1e9, 1e9, -1e9, -1e9
    for _, tile in ipairs(tiles) do
        l, t = min(l, tile.x), min(t, tile.y)
        r, b = max(r, tile.x + tile.w), max(b, tile.y + tile.h)
    end
    return {x = l, y = t, w = r - l, h = b - t, tiles = tiles}
end

-- A sheet is one piece of art. The client does not honour the order textures
-- are shown in within one frame, so each sheet gets a level one above all the
-- sheets it covers. From the bottom: continents, zone backgrounds, explored
-- zone art, complete maps (cities and entrances), dungeon inside maps.
function Map.Build(data)
    Map.Layout(data)
    if data.built then return data.built end
    local done, highest = {}, 0
    local function Level(sheet)
        local level = 1
        for _, other in ipairs(done) do
            if other.level >= level and Overlaps(sheet, other) then level = other.level + 1 end
        end
        sheet.level = level
        for _, tile in ipairs(sheet.tiles) do tile.level = level end
        if level > highest then highest = level end
        return sheet
    end
    local function Add(sheet)
        insert(done, Level(sheet))
        return sheet
    end

    local continents = {
        Add(Bounds(Continent(data.worlds[1], nil, Map.seamRight))),
        Add(Bounds(Continent(data.worlds[0], {Map.seamLeft, Map.seamRight}))),
    }
    local order = {}
    for _, area in pairs(data.zones) do insert(order, area) end
    -- Extra art over the gap by Orgrimmar, above the continents and under the
    -- zones. It fades in with the zones around it.
    local named, patches = {}, {}
    for _, area in ipairs(order) do named[area.name] = area end
    local city, around = named["Orgrimmar"], named["Azshara"]
    if city and around then
        for _, entry in ipairs(Map.patches or {}) do
            local x, y = Map.Project(city, entry[2], entry[3])
            local r, b = Map.Project(city, entry[4], entry[5])
            local sheet = Add(Bounds({{file = Map.root .. "Sea\\" .. entry[1],
                                       x = x, y = y, w = r - x, h = b - y,
                                       u0 = 0, v0 = 0, u1 = 1, v1 = 1, a0 = 1, a1 = 1}}))
            sheet.reference = around
            insert(patches, sheet)
        end
    end
    table.sort(order, function(a, b)
        if a.w ~= b.w then return a.w > b.w end
        return a.id < b.id
    end)

    for _, area in ipairs(order) do
        area.sheets = {}
        if table.getn(area.overlays) > 0 then
            insert(area.sheets, Add(Bounds(Page(area, area.token, 24, 130))))
        end
    end
    local hard = data.hardEdges or {}
    for _, area in ipairs(order) do
        local edges = hard[string.lower(area.token)] or {}
        for _, overlay in ipairs(area.overlays) do
            local name, width, height, x, y = overlay[1], overlay[2], overlay[3], overlay[4], overlay[5]
            local sides = edges[name] or ""
            local fx = {0, 0, Map.artWidth, Map.artWidth}
            local fy = {0, 0, Map.artHeight, Map.artHeight}
            if string.find(sides, "l") then fx[1], fx[2] = x, x + 36 end
            if string.find(sides, "r") then fx[3], fx[4] = x + width - 36, x + width end
            if string.find(sides, "t") then fy[1], fy[2] = y, y + 28 end
            if string.find(sides, "b") then fy[3], fy[4] = y + height - 28, y + height end
            local tiles = Slice({}, area, name, width, height, x, y, true, {}, fx, fy)
            if table.getn(tiles) > 0 then insert(area.sheets, Add(Bounds(tiles))) end
        end
    end
    for _, area in ipairs(order) do
        if table.getn(area.overlays) == 0 then
            insert(area.sheets, Add(Bounds(Cut(area, area.token) or Page(area, area.token, 6, 56))))
        end
    end
    -- Painted place names go on one level above everything, cave maps on the
    -- next so they cover the names, and dungeon inside maps above those, so a dungeon covers a cave under it. Only one
    -- dungeon is ever shown.
    data.built = {continents = continents, patches = patches, highest = highest + 3}
    return data.built
end

-- The painted place name of one overlay, cut out on its own so it can be drawn
-- again above something that would hide it. box is in the overlay's pixels.
function Map.TextTiles(area, overlay, box, level)
    local name, width, height, x, y = overlay[1], overlay[2], overlay[3], overlay[4], overlay[5]
    local l, r = x + max(0, box[1]), x + min(width, box[3])
    local t, b = y + max(0, box[2]), y + min(height, box[4])
    local fx = {l, l + 3, r - 3, r}
    local fy = {t, t + 3, b - 3, b}
    local tiles = Slice({}, area, name, width, height, x, y, true, {}, fx, fy)
    for _, tile in ipairs(tiles) do tile.level = level end
    return tiles, {l = l, t = t, r = r, b = b}
end

-- Every painted place name in a zone, as lists of tiles on the given level.
function Map.AreaTexts(area, level)
    if area.c_texts == nil or area.c_textLevel ~= level then
        area.c_textLevel, area.c_texts = level, false
        local boxes = OpenMapOctoTexts and OpenMapOctoTexts[area.token]
        if boxes then
            local found = {}
            for _, overlay in ipairs(area.overlays) do
                local box = boxes[overlay[1]]
                if box then
                    local tiles = Map.TextTiles(area, overlay, box, level)
                    if table.getn(tiles) > 0 then insert(found, tiles) end
                end
            end
            area.c_texts = found
        end
    end
    return area.c_texts
end

-- One page placed on any rectangle: its cut-out, or the whole page faded at
-- the edges.
function Map.Page(rect, token, level)
    local tiles = Cut(rect, token) or Page(rect, token, 6, 56)
    for _, tile in ipairs(tiles) do tile.level = level end
    return tiles
end

-- Every zone's own art fades in at the same zoom, whatever its size: the width
-- a typical zone (about 4,500 yards) would have on screen sets the fade.
Map.referenceWidth = 4500

function Map.ZoneAlpha(scale)
    return Map.Clamp((Map.referenceWidth * scale - 170) / 220, 0, 1)
end

function Map.DetailAlpha(pixelWidth, hasOverlays)
    if hasOverlays then
        return Map.Clamp((pixelWidth - 170) / 220, 0, 1)
    end
    return Map.Clamp((pixelWidth - 450) / 280, 0, 1)
end
