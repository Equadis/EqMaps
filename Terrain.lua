-- The minimap look: the world drawn from the client's own minimap tiles. Far
-- out a few small pictures of them stand in; closer in the tiles themselves are
-- loaded, only those on screen.
local Map = OpenMapOcto
local insert, floor = table.insert, math.floor

local TILE = 1600 / 3 -- yards along one terrain tile
Map.sea = {0, 29 / 255, 40 / 255}

function Map.Minimap()
    -- Only the minimap look exists now: the painted maps are no longer used.
    return Map.terrain ~= nil
end

-- Minimap pictures stand in for the painted dungeon maps (Art\Mini).
for name, box in pairs(Map.mini or {}) do
    local cut = {box[1], box[2], box[3], box[4]}
    Map.cuts["Mini\\" .. name] = cut
    for floor = 1, Map.miniFloors and Map.miniFloors[name] or 0 do
        Map.cuts["Mini\\" .. name .. "_" .. floor] = cut
    end
end
for _, city in ipairs(Map.miniCities or {}) do
    Map.cuts["Mini\\" .. city[1]] = {0, 0, Map.artWidth, Map.artHeight}
end

-- The picture for a painted page; a floor without its own uses the first's.
function Map.MiniPage(token)
    if Map.mini[token] then return token end
    local base = string.gsub(token, "%d+f$", "")
    if Map.mini[base] then return base end
end

-- Where a world's grid stands on the joined map: scale and offset.
local function Placement(world)
    if world == 0 then return Map.eastScale, Map.eastX, Map.eastLift end
    return 1, 0, 0
end

local function Tile(world, column, row, span, file, level)
    local scale, x, y = Placement(world)
    local size = span * TILE * scale
    return {file = file, level = level,
            x = (column - 32) * TILE * scale + x, y = (row - 32) * TILE * scale + y,
            w = size, h = size, u0 = 0, v0 = 0, u1 = 1, v1 = 1, a0 = 1, a1 = 1}
end

local overview
local function Overview()
    if overview then return overview end
    overview = {}
    for _, piece in ipairs(Map.terrain.pieces) do
        local tile = Tile(piece[1], piece[2], piece[3], Map.terrain.block,
                          Map.root .. "Terrain\\" .. piece[4], 1)
        tile.always = true
        insert(overview, tile)
    end
    return overview
end

-- The game's tiles take over once one is this wide on screen.
function Map.TerrainAlpha(scale)
    return Map.Clamp((TILE * scale - 44) / 16, 0, 1)
end

Map.hiFrom = 300
local made, near = {[0] = {}, [1] = {}}, {}

function Map.Terrain(view, show)
    show(Overview(), 1)
    local alpha = Map.TerrainAlpha(view.scale)
    local count = 0
    local relieved = Map.Option and Map.Option("relief")
    -- A tile wider than this on screen is sharper from its 1024px picture.
    local sharp = TILE * view.scale >= Map.hiFrom
    if alpha > 0 then
        local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
        for world = 0, 1 do
            local scale, x, y = Placement(world)
            local size = TILE * scale
            local tiles, cache = Map.terrain.tiles[world], made[world]
            local first = floor((view.x - halfW - x) / size) + 32
            local last = floor((view.x + halfW - x) / size) + 32
            local north = floor((view.y - halfH - y) / size) + 32
            local south = floor((view.y + halfH - y) / size) + 32
            for column = math.max(0, first), math.min(63, last) do
                for row = math.max(0, north), math.min(63, south) do
                    local key = column * 64 + row
                    local file = tiles[key]
                    if file then
                        -- Generated relief (Terrain/Relief) stands in for flat areas; the option turns it off.
                        local relief = relieved and Map.relief and Map.relief[world][key]
                        -- Close in, a generated 1024px picture (Terrain/Hi) replaces the 256px tile.
                        -- With relief unticked, a relief tile keeps the client's picture close in too.
                        local hi = sharp and (relieved or not (Map.relief and Map.relief[world][key]))
                            and Map.hires and Map.hires[world][key]
                        local slot = hi and key + 200000 or (relief and key + 100000 or key)
                        local tile = cache[slot]
                        if not tile then
                            -- A star marks a tile shipped here, its biome edges blended.
                            local path = "Textures\\Minimap\\" .. file
                            if string.sub(file, 1, 1) == "*" then
                                path = Map.root .. "Terrain\\Fix\\" .. string.sub(file, 2)
                            end
                            if relief then
                                path = Map.root .. "Terrain\\Relief\\" .. world .. "_" .. column .. "_" .. row
                            end
                            if hi then
                                path = Map.root .. "Terrain\\Hi\\" .. world .. "_" .. column .. "_" .. row
                            end
                            tile = Tile(world, column, row, 1, path, 2)
                            cache[slot] = tile
                        end
                        count = count + 1
                        near[count] = tile
                    end
                end
            end
        end
    end
    for i = table.getn(near), count + 1, -1 do near[i] = nil end
    if table.setn then table.setn(near, count) end
    if count > 0 then show(near, alpha) end
end

-- Area names (PlaceData.lua). By size, 0 to 3: the letter height, and the zoom
-- each first shows at.
Map.placeSizes = {[0] = 10, [1] = 11, [2] = 13, [3] = 15}
Map.placeFrom = {[0] = 0.7, [1] = 0.28, [2] = 0.16, [3] = 0.1}

function Map.Places(area)
    return Map.terrain.places[area.token]
end
