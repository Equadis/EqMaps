-- Cave maps: the pictures the client's own minimap draws for caves (dark
-- ground, orange floor), laid on the world at their true place. Like a dungeon,
-- each one shows from the same zoom, 150 px for a cave the size of the Writhing Deep and solid at 260.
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

-- Every cave appears at the same zoom, big or small. This is the zoom the user
-- chose (snapshot 2026-12-13, saved zoom 12.27 times the whole-world fit): caves
-- are solid from there and fade in over the 1.5 wheel notches before it.
local caveZoom = 12.27
local fitNow = 1

-- Dungeons.lua (switched off) used to define this; cities still need it.
if not Map.FadeFrom then
    function Map.FadeFrom(notches, scale)
        local from = Map.NotchesFromMax(notches)
        if scale <= from then return 0 end
        return Map.Clamp(math.log(scale / from) / (1.5 * math.log(Map.notch)), 0, 1)
    end
end

function Map.CaveAlpha(scale)
    local solid = caveZoom * fitNow
    local from = solid / Map.notch ^ 1.5
    if scale <= from then return 0 end
    return Map.Clamp(math.log(scale / from) / (1.5 * math.log(Map.notch)), 0, 1)
end

-- Ironforge and Undercity are under their mountains, so the minimap look
-- lays their own minimap pictures there, like caves.
local cities
local function Cities()
    if cities then return cities end
    cities = {}
    for _, row in ipairs(Map.miniCities or {}) do
        local world, base = Data.worlds[row[2]], native[row[2]]
        local x, y = Map.Project(world, (row[3] - base[1]) / base[3], (row[4] - base[2]) / base[4])
        insert(cities, {city = true, token = "Mini\\" .. row[1], early = row[1] == "CavernsOfTime",
                        rect = {x = x, y = y, w = row[5] * world.w / base[3], h = row[6] * world.h / base[4]}})
    end
    return cities
end
Map.CityRects = Cities

-- The underground cities fill the holes the game's tiles leave under their ruins,
-- so they show from a zone-sized view.
function Map.CityAlpha(scale)
    return Map.FadeFrom(24, scale)
end

function Map.Caves(view, level, show)
    fitNow = view.fit
    Map.caveShown = Map.CaveAlpha(view.scale) >= 0.5
    local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
    local function Draw(cave, level)
        local rect = cave.rect
        if rect.x < view.x + halfW and rect.x + rect.w > view.x - halfW
           and rect.y < view.y + halfH and rect.y + rect.h > view.y - halfH then
            -- the Caverns of Time lead to a raid: they show when dungeons do
            local alpha = 0
            if cave.early then
                if Map.DungeonAlpha then alpha = Map.DungeonAlpha(view.scale) end -- a raid door: off with dungeons
            else
                alpha = (cave.city and Map.CityAlpha or Map.CaveAlpha)(view.scale)
            end
            if alpha > 0 then
                if not cave.tiles then cave.tiles = Map.Page(rect, cave.token, level) end
                show(cave.tiles, alpha)
            end
        end
    end
    for _, cave in ipairs(Caves()) do
        if not (Map.UnderDungeon and Map.UnderDungeon(cave.rect)) then Draw(cave, level) end
    end
    -- Ironforge and Undercity are laid into the terrain tiles themselves (Terrain/Fix).
    if Map.Minimap and Map.Minimap() then
        for _, city in ipairs(Cities()) do
            if city.early then Draw(city, level - 1) end
        end
    end
end

-- Zone names give way to a cave map that is showing solid.
function Map.CaveCovers(x, y)
    if not Map.caveShown then return false end
    for _, cave in ipairs(Caves()) do
        local r = cave.rect
        if x > r.x and y > r.y and x < r.x + r.w and y < r.y + r.h then return true end
    end
    return false
end
