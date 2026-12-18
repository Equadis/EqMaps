-- Building interiors (InteriorData.lua, baked from the client's WMOs). Standing inside one,
-- the map shows that building's own plan: InteriorAt finds the room from your position and
-- height, and the dungeon window draws it north-up with you and your group on it.
local Map = OpenMapOcto
if not (Map and Map.interiorPlaces) then return end
local len, insert = table.getn, table.insert

local PER_YARD = 4 -- page units per yard in the window
local REACH = 400  -- no building's rooms are further than this from its origin

local function Turn(row)
    local a = math.rad(row[6])
    return math.cos(a), math.sin(a)
end

-- A world spot (X = -west, Y = -north) in the building's own picture yards.
local function Own(row, X, Y)
    local c, s = Turn(row)
    local dx, dy = X - row[3], Y - row[4]
    return c * dx - s * dy, s * dx + c * dy
end

local function Position(unit)
    local a, b, z = Map.NorthWest(unit)
    if not a or (a == 0 and b == 0) then return nil end
    return -b, -a, type(z) == "number" and z or nil
end

-- The room of a placement a point is in, and its floor. z may be nil.
local function Room(row, X, Y, z)
    if math.abs(X - row[3]) > REACH or math.abs(Y - row[4]) > REACH then return nil end
    local model = Map.interiorModels[row[2]]
    local px, py = Own(row, X, Y)
    local best
    for _, r in ipairs(model.rooms) do
        if px >= r[1] and px <= r[3] and py >= r[2] and py <= r[4] then
            local up = z and z - row[5]
            if not up or (up >= r[5] - 1.5 and up <= r[6] + 0.5) then
                -- the highest floor under your feet
                if not best or r[5] > best[5] then best = r end
            end
        end
    end
    return best
end

local function Hint()
    if Map.lastWorld then return Map.lastWorld end
    if GetCurrentMapContinent then
        local c = GetCurrentMapContinent()
        if c == 2 then return 0 elseif c == 1 then return 1 end
    end
    return nil
end

local places = {}
local function Place(n)
    local place = places[n]
    if place then return place end
    local row = Map.interiorPlaces[n]
    local model = Map.interiorModels[row[2]]
    local list = {{"Int\\" .. row[2], "All"}}
    if model.floors > 1 then
        for i = 1, model.floors do insert(list, {"Int\\" .. row[2] .. "_" .. i, "Floor " .. i}) end
    end
    place = {name = "Interior", building = row, model = model, viewPages = list, viewFirst = 1, pages = {}}
    places[n] = place
    return place
end

-- The building you stand inside and your floor there, or nil. Never in an instance:
-- its coordinates would fall on the continent's buildings.
function Map.InteriorAt()
    if IsInInstance then
        local inside = IsInInstance()
        if inside == true or inside == 1 then return nil end
    end
    local X, Y, z = Position("player")
    if not X then return nil end
    local hint = Hint()
    local found, floor, count = nil, nil, 0
    for n, row in ipairs(Map.interiorPlaces) do
        if hint == nil or row[1] == hint then
            local room = Room(row, X, Y, z)
            if room then found, floor, count = n, room[7], count + 1 break end
        end
    end
    if not found then return nil end
    return Place(found), floor
end

-- Page units, north up, centred on the building's origin.
function Map.InteriorPage(place, X, Y)
    local row = place.building
    return (X - row[3]) * PER_YARD, (Y - row[4]) * PER_YARD
end

-- Where on the picture (0..1) a page point falls.
function Map.InteriorUV(place, x, y)
    local row, b = place.building, place.model.box
    local px, py = Own(row, row[3] + x / PER_YARD, row[4] + y / PER_YARD)
    return (px - b[1]) / b[3], (py - b[2]) / b[4]
end

-- The turned picture's bounds in page units.
function Map.InteriorBox(place)
    local row, b = place.building, place.model.box
    local c, s = Turn(row)
    local left, top, right, bottom = 1e9, 1e9, -1e9, -1e9
    for i = 0, 1 do
        for j = 0, 1 do
            local px, py = b[1] + i * b[3], b[2] + j * b[4]
            local x, y = (c * px + s * py) * PER_YARD, (-s * px + c * py) * PER_YARD
            left, top = math.min(left, x), math.min(top, y)
            right, bottom = math.max(right, x), math.max(bottom, y)
        end
    end
    return {x = left, y = top, w = right - left, h = bottom - top}
end

-- Where a unit stands on this building's page, and its floor, or nil when not in it.
function Map.InteriorSpot(place, unit)
    local X, Y, z = Position(unit)
    if not X then return nil end
    local room = Room(place.building, X, Y, z)
    if not room then return nil end
    local x, y = Map.InteriorPage(place, X, Y)
    return x, y, room[7]
end

local function Open(place, floor)
    place.name = GetSubZoneText and GetSubZoneText() or ""
    if place.name == "" then place.name = GetRealZoneText and GetRealZoneText() or "Interior" end
    place.viewFirst = place.model.floors > 1 and floor and floor + 1 or 1
    place.lastFloor = floor
    return Map.OpenInstance(place)
end

local current, misses = nil, 0

-- The map was just opened: show the building you are in over it.
function Map.ShowInterior()
    local place, floor = Map.InteriorAt()
    current, misses = place, 0
    if place then Open(place, floor) end
    return place ~= nil
end

-- While the map is open: walking in shows the building, walking out puts the world back.
-- Closing the building yourself keeps it closed until you leave it.
function Map.WatchInterior()
    local place, floor = Map.InteriorAt()
    if place then
        misses = 0
        if place ~= current then
            current = place
            local shown = Map.InstanceShown and Map.InstanceShown()
            if not shown or shown.building then Open(place, floor) end
        end
    elseif current then
        misses = misses + 1
        if misses >= 2 then
            current = nil
            local shown = Map.InstanceShown and Map.InstanceShown()
            if shown and shown.building then Map.CloseInstance() end
        end
    end
end
