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

-- Plans on the world map. Every baked building shows its own plan, ground floor (or the floor
-- you stand on, inside it), over the terrain at its place once it is big enough on screen to
-- read. Only the buildings in view get a texture, from a small pool; the names stay above.
local FROM, FULL = 56, 96   -- long side in pixels: the plan begins to show, and is solid
local MIN_ZOOM = 0.4       -- map units to pixels: no plan shows below this
local MAX_PLANS = 40        -- never more than this many at once
local plansFrame, pool = nil, {}
local spots, maxLong
local candidates = {}
local inside = {row = nil, floor = 1, stamp = -10}
Map.planInside = inside

-- Each placement's picture as three joined-map points: its top-left corner and its two edges.
local function Spots()
    if spots then return spots end
    spots = {}
    maxLong = 0
    for n, row in ipairs(Map.interiorPlaces) do
        local model = Map.interiorModels[row[2]]
        local ox, oy = Map.NativeSpot(row[1], row[3], row[4])
        local ax, ay = Map.NativeSpot(row[1], row[3] + 1, row[4])
        local bx, by = Map.NativeSpot(row[1], row[3], row[4] + 1)
        if model and ox and ax and bx then
            local c, s = Turn(row)
            local b = model.box
            -- own frame to world yards (the inverse of Own), then to the joined map
            local function At(u, v)
                local px, py = b[1] + u * b[3], b[2] + v * b[4]
                local dx, dy = c * px + s * py, -s * px + c * py
                return ox + dx * (ax - ox) + dy * (bx - ox), oy + dx * (ay - oy) + dy * (by - oy)
            end
            local x0, y0 = At(0, 0)
            local x1, y1 = At(1, 0)
            local x2, y2 = At(0, 1)
            local spot = {
                n = n, row = row, model = model,
                x0 = x0, y0 = y0, ux = x1 - x0, uy = y1 - y0, vx = x2 - x0, vy = y2 - y0,
                left = math.min(x0, x1, x2, x1 + x2 - x0), right = math.max(x0, x1, x2, x1 + x2 - x0),
                top = math.min(y0, y1, y2, y1 + y2 - y0), bottom = math.max(y0, y1, y2, y1 + y2 - y0),
            }
            -- the longer picture side, in joined-map units
            spot.long = math.max(math.sqrt(spot.ux * spot.ux + spot.uy * spot.uy),
                                 math.sqrt(spot.vx * spot.vx + spot.vy * spot.vy))
            if spot.long > maxLong then maxLong = spot.long end
            insert(spots, spot)
        end
    end
    return spots
end
Map.InteriorSpots = Spots

-- How much of a plan shows at this zoom: none below FROM pixels, all of it from FULL.
function Map.PlanAlpha(long, scale)
    local px = long * scale
    -- and never at a zone-sized view, however big the building (the dungeon fronts run to 1,400 yards)
    return Map.Clamp((px - FROM) / (FULL - FROM), 0, 1) * Map.Clamp((scale - MIN_ZOOM) / 0.2, 0, 1)
        * (Map.TerrainAlpha and Map.TerrainAlpha(scale) or 1)
end

local function Plan(index)
    local tex = pool[index]
    if tex then return tex end
    if not plansFrame then
        plansFrame = CreateFrame("Frame", nil, Map.canvas)
        plansFrame:SetAllPoints(Map.canvas)
        -- below the pins and names, above every map layer
        plansFrame:SetFrameLevel(Map.top:GetFrameLevel() - 1)
    end
    tex = plansFrame:CreateTexture(nil, "ARTWORK")
    pool[index] = tex
    return tex
end

local function Hide(from)
    for i = from, len(pool) do pool[i]:Hide() end
end

-- The building you stand in and your floor there, looked up twice a second at most.
local function Inside()
    local now = GetTime and GetTime() or 0
    if now - inside.stamp > 0.5 or now < inside.stamp then
        inside.stamp = now
        local place, floor = Map.InteriorAt()
        inside.row, inside.floor = place and place.building or nil, floor or 1
    end
    return inside.row, inside.floor
end

local function Nearer(a, b) return a.distance < b.distance end

-- toScreen: joined-map point to canvas pixels. Called each time the map is drawn.
function Map.DrawInteriors(toScreen, view)
    if not Map.Option("interiors") or not Map.top or not Map.canvas
       or (Map.InstanceShown and Map.InstanceShown()) then
        Hide(1)
        return 0
    end
    local list = Spots()
    if view.scale < MIN_ZOOM or view.scale * maxLong < FROM then
        Hide(1)
        return 0
    end
    local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
    local count = 0
    for _, spot in ipairs(list) do
        if spot.right > view.x - halfW and spot.left < view.x + halfW
           and spot.bottom > view.y - halfH and spot.top < view.y + halfH then
            local alpha = Map.PlanAlpha(spot.long, view.scale)
            if alpha > 0.02 then
                count = count + 1
                local c = candidates[count]
                if not c then c = {} candidates[count] = c end
                local dx, dy = (spot.left + spot.right) / 2 - view.x, (spot.top + spot.bottom) / 2 - view.y
                c.spot, c.alpha, c.distance = spot, alpha, dx * dx + dy * dy
            end
        end
    end
    for i = count + 1, len(candidates) do candidates[i] = nil end
    if count > MAX_PLANS then
        table.sort(candidates, Nearer)
        count = MAX_PLANS
    end
    local used = 0
    local here, floor = Inside()
    for i = 1, count do
        local c = candidates[i]
        local spot = c.spot
        local sx0, sy0 = toScreen(spot.x0, spot.y0)
        local sx1, sy1 = toScreen(spot.x0 + spot.ux, spot.y0 + spot.uy)
        local sx2, sy2 = toScreen(spot.x0 + spot.vx, spot.y0 + spot.vy)
        local e1x, e1y, e2x, e2y = sx1 - sx0, sy1 - sy0, sx2 - sx0, sy2 - sy0
        local det = e1x * e2y - e1y * e2x
        local sx3, sy3 = sx1 + sx2 - sx0, sy1 + sy2 - sy0
        local left, right = math.max(0, math.min(sx0, sx1, sx2, sx3)), math.min(view.w, math.max(sx0, sx1, sx2, sx3))
        local top, bottom = math.max(0, math.min(sy0, sy1, sy2, sy3)), math.min(view.h, math.max(sy0, sy1, sy2, sy3))
        if det ~= 0 and right > left and bottom > top then
            used = used + 1
            local tex = Plan(used)
            local file = "Art\\Int\\" .. spot.row[2]
            if spot.model.floors > 1 then file = file .. "_" .. (here == spot.row and floor or 1) end
            if tex.plan ~= file then
                tex.plan = file
                tex:SetTexture(Map.root .. file)
            end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", Map.canvas, "TOPLEFT", left, -top)
            tex:SetWidth(right - left)
            tex:SetHeight(bottom - top)
            -- where on the picture each corner of the clipped rectangle falls
            local function UV(x, y)
                local px, py = x - sx0, y - sy0
                return (px * e2y - py * e2x) / det, (e1x * py - e1y * px) / det
            end
            local a, b = UV(left, top)
            local cc, d = UV(left, bottom)
            local e, f = UV(right, top)
            local g, h = UV(right, bottom)
            tex:SetTexCoord(a, b, cc, d, e, f, g, h)
            tex:SetVertexColor(1, 1, 1, c.alpha)
            tex.spot = spot
            tex:Show()
        end
    end
    Hide(used + 1)
    Map.planCount = used
    return used
end

-- Quest and NPC pins inside a building. The world map's own pin layers (Questie, services,
-- pfQuest, waypoints) are drawn onto the building's window instead: the same pins, found by the
-- same world position, here through the building's own picture. Every building gets them, as
-- the transform needs nothing but its placement.
local raised   -- the world map's pin frame level before it was lifted over the window
local PIN_DRAWS = {"DrawQuestie", "DrawIcons", "DrawPfQuest", "DrawWaypoints"}

-- toScreen for a building: a joined-map point to pixels on its window. spot(px, py) is the
-- window's page-to-pixels function. Returns it with the joined-map units' pixel size.
function Map.InteriorScreen(place, spot)
    local row = place.building
    local ox, oy = Map.NativeSpot(row[1], 0, 0)
    local ax = Map.NativeSpot(row[1], 1, 0)
    local _, by = Map.NativeSpot(row[1], 0, 1)
    local ex, ey = ax - ox, by - oy
    if not ox or ex == 0 or ey == 0 then return nil end
    local function toScreen(x, y)
        local px, py = Map.InteriorPage(place, (x - ox) / ex, (y - oy) / ey)
        return spot(px, py)
    end
    local x0, y0 = toScreen(ox, oy)
    local x1 = toScreen(ox + 1, oy)
    return toScreen, math.abs(x1 - x0)
end

-- The corners of every area the pin layers test against the screen: they keep their true place.
local corners
local function Corners()
    if corners then return corners end
    corners = {}
    local function Add(area)
        if type(area) == "table" and area.x and area.y then
            corners[area.x] = corners[area.x] or {}
            corners[area.x][area.y] = true
        end
    end
    for _, area in pairs(OpenMapOctoData and OpenMapOctoData.zones or {}) do Add(area) end
    for _, area in pairs(OpenMapOctoData and OpenMapOctoData.worlds or {}) do Add(area) end
    for _, area in ipairs(Map.instanceAreas or {}) do Add(area) end
    return corners
end

local PAD = 6 -- yards around a room that still count as the building

-- Is this world spot (yards) on the building's floor plan? A pin out in the black beside it
-- would float on nothing.
function Map.InteriorHolds(place, X, Y)
    local px, py = Own(place.building, X, Y)
    for _, r in ipairs(place.model.rooms) do
        if px >= r[1] - PAD and px <= r[3] + PAD and py >= r[2] - PAD and py <= r[4] + PAD then return true end
    end
    return false
end

function Map.DrawInteriorPins(place, window, spot, W, H)
    if not (place and place.building and Map.top and window) then return end
    local real, scale = Map.InteriorScreen(place, spot)
    if not real or scale <= 0 then return end
    local row = place.building
    local ox, oy = Map.NativeSpot(row[1], 0, 0)
    local ax = Map.NativeSpot(row[1], 1, 0)
    local _, by = Map.NativeSpot(row[1], 0, 1)
    local ex, ey = ax - ox, by - oy
    local known = Corners()
    -- an area's corner is where it is; anything else is a pin, kept only where the building is
    local function toScreen(x, y)
        if not (known[x] and known[x][y]) and not Map.InteriorHolds(place, (x - ox) / ex, (y - oy) / ey) then
            return -9999, -9999
        end
        return real(x, y)
    end
    local view = {w = W, h = H, scale = scale, fit = scale}
    local canvas = Map.canvas
    if not raised then raised = Map.top:GetFrameLevel() end
    -- over the window, under its own names and buttons
    Map.top:SetFrameLevel(window:GetFrameLevel() + 2)
    Map.canvas = window
    for _, name in ipairs(PIN_DRAWS) do
        if Map[name] then Map[name](toScreen, view) end
    end
    Map.canvas = canvas
end

-- Back to the world map: the pins return to its own frame level and positions.
function Map.InteriorPinsEnd()
    if not raised then return end
    Map.top:SetFrameLevel(raised)
    raised = nil
    if Map.Redraw then Map.Redraw() end
end

function Map.InteriorPinsLifted() return raised ~= nil end
