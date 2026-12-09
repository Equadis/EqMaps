-- Cave maps: the pictures the client's own minimap draws for caves (dark
-- ground, orange floor), laid on the world at their true place. Like a dungeon,
-- each one shows from the same zoom, 150 px for a cave the size of the Writhing Deep and solid at 260.
-- Place names painted on the zone art under a cave are drawn again above it.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, len = table.insert, table.getn

-- Where each continent's bounds stood before Map.Layout moved the east.
local native = {
    [0] = {-16000, -7466.600098, 35199.90039, 23466.6001},
    [1] = {-17066.59961, -12799.90039, 36799.81055, 24533.2002},
}

local caves
local function Caves()
    if caves then return caves end
    caves = {}
    for _, row in ipairs(OpenMapOctoCaves or {}) do
        local world, base = Data.worlds[row[2]], native[row[2]]
        if world and base then
            local x, y = Map.Project(world, (row[3] - base[1]) / base[3], (row[4] - base[2]) / base[4])
            local w, h = row[5] * world.w / base[3], row[6] * world.h / base[4]
            -- The art fills its whole rectangle, so one box covers the page.
            if Map.cuts then Map.cuts[row[1]] = {0, 0, Map.artWidth, Map.artHeight} end
            insert(caves, {token = row[1], rect = {x = x, y = y, w = w, h = h}})
        end
    end
    return caves
end

Map.CaveRects = Caves

-- The painted names that fall under a cave, as lists of tiles on the level above it.
local function Names(cave, level)
    local found, rect = {}, cave.rect
    local texts = OpenMapOctoTexts or {}
    for _, area in pairs(Data.zones) do
        local boxes = texts[area.token]
        if boxes and area.x < rect.x + rect.w and area.x + area.w > rect.x
           and area.y < rect.y + rect.h and area.y + area.h > rect.y then
            for _, overlay in ipairs(area.overlays) do
                local box = boxes[overlay[1]]
                if box then
                    local tiles, at = Map.TextTiles(area, overlay, box, level)
                    local sx, sy = area.w / Map.artWidth, area.h / Map.artHeight
                    if table.getn(tiles) > 0
                       and area.x + at.l * sx < rect.x + rect.w and area.x + at.r * sx > rect.x
                       and area.y + at.t * sy < rect.y + rect.h and area.y + at.b * sy > rect.y then
                        insert(found, tiles)
                    end
                end
            end
        end
    end
    return found
end

-- Calls show(tiles, alpha) for every cave that is on screen and wide enough.
-- Every cave appears at the same zoom, big or small: the width the Writhing
-- Deep (580 yards) would have sets it, 150 px to start and solid at 260.
function Map.CaveAlpha(scale)
    return Map.Clamp((580 * scale - 150) / 110, 0, 1)
end

function Map.Caves(view, level, show)
    local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
    for _, cave in ipairs(Caves()) do
        local rect = cave.rect
        if rect.x < view.x + halfW and rect.x + rect.w > view.x - halfW
           and rect.y < view.y + halfH and rect.y + rect.h > view.y - halfH then
            local alpha = Map.CaveAlpha(view.scale)
            if alpha > 0 then
                if not cave.tiles then cave.tiles = Map.Page(rect, cave.token, level) end
                show(cave.tiles, alpha)
                if not cave.text then cave.text = Names(cave, level + 1) end
                local zone = Map.ZoneAlpha(view.scale)
                if zone > 0 then
                    for _, list in ipairs(cave.text) do show(list, zone) end
                end
            end
        end
    end
end
