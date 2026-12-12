local Map = {}
OpenMapOcto = Map

local min, max = math.min, math.max
local insert = table.insert
Map.artWidth, Map.artHeight = 1002, 668

-- The folder can be named anything that matches its .toc (a downloaded zip
-- unpacks as EqMaps-main), so art paths are built from the real name.
Map.folder = "EqMaps"
if GetNumAddOns and GetAddOnInfo then
    for i = 1, GetNumAddOns() do
        local name = GetAddOnInfo(i)
        if name and string.find(name, "^EqMaps") or string.find(name, "^OpenMap%-Octo") then Map.folder = name break end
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

-- Where the map's levels stand: the minimap tiles at the bottom, then city
-- pictures, caves, and the dungeon pictures on top.
function Map.Build(data)
    Map.Layout(data)
    if not data.built then data.built = {highest = 6} end
    return data.built
end

-- One picture placed on any rectangle, on the given level.
function Map.Page(rect, token, level)
    local tiles = Cut(rect, token) or {}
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
