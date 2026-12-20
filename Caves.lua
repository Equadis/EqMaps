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
            insert(caves, {token = row[1], world = row[2], rect = {x = x, y = y, w = w, h = h}})
        end
    end
    return caves
end

Map.CaveRects = Caves

-- One transform for everything underground. The cave pictures stand where
-- Map.Project puts a world yard; the player and the dungeon doors go through the
-- same two lines, so they cannot drift off the geometry at any zoom.
-- Yards are the game's: x grows east (minus west), y grows south (minus north).
function Map.NativeSpot(world, x, y)
    local area, base = Data.worlds[world], native[world]
    if not (area and base) then return nil end
    return Map.Project(area, (x - base[1]) / base[3], (y - base[2]) / base[4])
end

-- Is this spot of the joined map on a cave picture?
function Map.InCave(world, x, y)
    for _, cave in ipairs(Caves()) do
        local r = cave.rect
        if cave.world == world and x >= r.x and y >= r.y and x <= r.x + r.w and y <= r.y + r.h then return true end
    end
    return false
end

-- UnitPosition answers north then west on some clients and the other way round on
-- others, and how many values come back does not say which. So the order is checked
-- against the game's own map position (Map.LearnOrder) and remembered.
-- Returns north, west, height.
function Map.NorthWest(unit)
    if type(UnitPosition) ~= "function" then return nil end
    local ok, a, b, z = pcall(UnitPosition, unit)
    if not ok or type(a) ~= "number" or type(b) ~= "number" then return nil end
    if OpenMapOctoOptions and OpenMapOctoOptions.westFirst then return b, a, z end
    return a, b, z
end

-- `off(north, west)` is how far, in yards squared, that spot is from where the map
-- puts you, or nil. Only a clear answer changes anything.
function Map.LearnOrder(off)
    if type(UnitPosition) ~= "function" or not OpenMapOctoOptions then return end
    local ok, a, b = pcall(UnitPosition, "player")
    if not ok or type(a) ~= "number" or type(b) ~= "number" or (a == 0 and b == 0) then return end
    local first, second = off(a, b), off(b, a)
    if not (first and second) then return end
    if first < 150 * 150 and second > 300 * 300 then
        OpenMapOctoOptions.westFirst = false
    elseif second < 150 * 150 and first > 300 * 300 then
        OpenMapOctoOptions.westFirst = true
    end
end

function Map.WorldNorthWest()
    local north, west = Map.NorthWest("player")
    return north, west
end

-- Where the player stands on the joined map by world position, for a world.
function Map.WorldSpot(world)
    local north, west = Map.WorldNorthWest()
    if not north then return nil end
    return Map.NativeSpot(world, -west, -north)
end

-- The player when the zone map has nothing to say (caves): found by the world
-- position alone, and only believed where it lands on a cave picture. Both
-- continents share the same yard range, so the world is the hint's (the
-- selected continent, or the last one the zone map gave); with no hint, a spot
-- that two continents' caves both claim is no answer.
function Map.CavePlayer(hint)
    hint = hint or Map.lastWorld
    local found
    for world = 1, 0, -1 do
        if hint == nil or hint == world then
            local x, y = Map.WorldSpot(world)
            if x and Map.InCave(world, x, y) then
                if found then return nil end
                found = {world = world, x = x, y = y, underground = true,
                         zone = GetRealZoneText and GetRealZoneText() or nil}
            end
        end
    end
    return found
end

-- Dungeon doors that stand in a cave go on the game's own trigger for them:
-- the nearest trigger within 160 yards, and only when the door is the nearest
-- one to it, so two doors never share a trigger. points: {world, x, y} in the
-- joined map, moved in place.
local portals
function Map.SnapPortals(points)
    if not portals then
        portals = {}
        for _, row in ipairs(OpenMapOctoPortals or {}) do
            local px, py = Map.NativeSpot(row[1], row[3], row[4])
            if px then insert(portals, {world = row[1], x = px, y = py}) end
        end
    end
    local function Dist(a, b) return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 end
    for _, p in ipairs(portals) do
        local k = p.world == 0 and Map.eastScale or 1
        local best, own, bestD = nil, nil, (160 * k) ^ 2
        for _, pt in ipairs(points) do
            if pt.world == p.world and Map.InCave(pt.world, pt.x, pt.y) then
                local d = Dist(pt, p)
                if d < bestD then best, bestD = pt, d end
            end
        end
        if best and (not best.at or Dist(best, p) < Dist(best, best.at)) then best.at = p end
    end
    for _, pt in ipairs(points) do
        if pt.at then pt.x, pt.y, pt.snapped = pt.at.x, pt.at.y, true end
    end
end

-- Every cave appears at the same zoom, big or small. The zoom the user chose
-- (snapshot 2026-12-13) was 12.27 times the whole-world fit; on 2026-12-15 caves
-- were asked to need more, so it is two wheel notches further in. Caves are solid
-- from there and fade in over the 1.5 notches before it.
local caveZoom = 12.27 * Map.notch ^ 8 -- 6 notches further in than before (was ^ 2), 2026-12-15
local fitNow = 1

-- Dungeons.lua (switched off) used to define this; cities still need it.
if not Map.FadeFrom then
    function Map.FadeFrom(notches, scale)
        local from = Map.NotchesFromMax(notches)
        if scale <= from then return 0 end
        return Map.Clamp(math.log(scale / from) / (1.5 * math.log(Map.notch)), 0, 1)
    end
end

-- The caves of the big dungeons and raids show from where they used to, before
-- ordinary caves were asked to wait: two notches in from the old zoom.
local majorZoom = 12.27 * Map.notch ^ 2

function Map.CaveAlpha(scale, major)
    local solid = (major and majorZoom or caveZoom) * fitNow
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
        insert(cities, {city = true, token = "Mini\\" .. row[1], early = row[1] == "CavernsOfTime", over = row.over,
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

-- Caves with levels. The composite picture is the first page, "All"; each level
-- is a minimap picture of its own on the same rectangle (the floors of the
-- dungeon it belongs to). Shift and the wheel step them, and a button row picks
-- one, while the cave is on screen. cave.level is the page shown.
local levelArt = {Cave249 = "BlackrockMountain"}

local function LevelPages(cave)
    if cave.pages == nil then
        cave.pages = false
        local art = levelArt[cave.token]
        local count = art and Map.miniFloors and Map.miniFloors[art] or 0
        if count > 0 then
            cave.pages = {{cave.token, "All"}}
            for floor = 1, count do insert(cave.pages, {"Mini\\" .. art .. "_" .. floor, "Floor " .. floor}) end
        end
    end
    return cave.pages or nil
end
Map.CaveLevelPages = LevelPages

local levelButtons = {}
local levelCave
-- The level selector, for the leveled cave in the middle of the view; none else.
local function ShowLevels(cave)
    levelCave = cave
    local pages = cave and LevelPages(cave)
    for i = 1, math.max(len(levelButtons), pages and len(pages) or 0) do
        local button = levelButtons[i]
        if not button and pages and pages[i] and Map.top then
            button = CreateFrame("Button", nil, Map.top, "UIPanelButtonTemplate")
            button:SetWidth(76)
            button:SetHeight(22)
            button:SetFrameLevel(Map.top:GetFrameLevel() + 8)
            local number = i
            button:SetScript("OnClick", function()
                if levelCave then levelCave.level = number Map.Redraw() end
            end)
            levelButtons[i] = button
        end
        if button then
            if pages and pages[i] then
                button:SetText(pages[i][2])
                button:ClearAllPoints()
                button:SetPoint("BOTTOMLEFT", Map.canvas, "BOTTOMLEFT", 6 + (i - 1) * 78, 34)
                if i == (cave.level or 1) then button:LockHighlight() else button:UnlockHighlight() end
                button:Show()
            else
                button:Hide()
            end
        end
    end
end

-- Shift and the wheel: the next or previous level of the leveled cave under the pointer.
function Map.StepCaveLevel(delta)
    local x, y = Map.CursorWorld()
    for _, cave in ipairs(Caves()) do
        local r, pages = cave.rect, LevelPages(cave)
        if pages and cave.shownNow and x >= r.x and y >= r.y and x <= r.x + r.w and y <= r.y + r.h then
            local to = Map.Clamp((cave.level or 1) + (delta > 0 and 1 or -1), 1, len(pages))
            if to ~= (cave.level or 1) then
                cave.level = to
                Map.Redraw()
            end
            return true
        end
    end
    return false
end

-- A cave is major when a major dungeon or raid door stands on it.
function Map.CaveIsMajor(cave)
    if cave.major == nil then
        cave.major = false
        local r = cave.rect
        for _, place in ipairs(Map.DungeonPlaces and Map.DungeonPlaces() or {}) do
            if place.major and place.world == cave.world
               and place.x >= r.x and place.y >= r.y and place.x <= r.x + r.w and place.y <= r.y + r.h then
                cave.major = true
            end
        end
    end
    return cave.major
end

function Map.Caves(view, level, show)
    fitNow = view.fit
    Map.lastScale = view.scale
    Map.caveShown = Map.CaveAlpha(view.scale, true) >= 0.5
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
                alpha = cave.city and Map.CityAlpha(view.scale) or Map.CaveAlpha(view.scale, Map.CaveIsMajor(cave))
            end
            cave.shownNow = alpha >= 0.5
            if alpha > 0 then
                local pages = LevelPages(cave)
                local token = pages and pages[cave.level or 1][1] or cave.token
                -- with one floor picked, the others stay under it at a fifth of their light
                if token ~= cave.token then
                    cave.dimmed = cave.dimmed or {}
                    for i = 2, len(pages) do
                        local other = pages[i][1]
                        if other ~= token then
                            if not cave.dimmed[other] then cave.dimmed[other] = Map.Page(rect, other, level - 1) end
                            show(cave.dimmed[other], alpha, 0.2)
                        end
                    end
                end
                if token == cave.token then
                    if not cave.tiles then cave.tiles = Map.Page(rect, cave.token, level) end
                    show(cave.tiles, alpha)
                else
                    cave.picked = cave.picked or {}
                    if not cave.picked[token] then cave.picked[token] = Map.Page(rect, token, level) end
                    show(cave.picked[token], alpha)
                end
            end
        else
            cave.shownNow = false
        end
    end
    local middle
    for _, cave in ipairs(Caves()) do
        if not (Map.UnderDungeon and Map.UnderDungeon(cave.rect)) then Draw(cave, level) else cave.shownNow = false end
        local r = cave.rect
        if cave.shownNow and LevelPages(cave) and view.x >= r.x and view.y >= r.y
           and view.x <= r.x + r.w and view.y <= r.y + r.h then
            middle = cave
        end
    end
    ShowLevels(middle)
    -- Ironforge and Undercity are laid into the terrain tiles themselves (Terrain/Fix).
    if Map.Minimap and Map.Minimap() then
        for _, city in ipairs(Cities()) do
            if city.early or city.over then Draw(city, level - 1) end
        end
    end
end

-- Zone names give way to a cave map that is showing solid.
function Map.CaveCovers(x, y)
    if not Map.caveShown then return false end
    for _, cave in ipairs(Caves()) do
        local r = cave.rect
        if x > r.x and y > r.y and x < r.x + r.w and y < r.y + r.h
           and Map.CaveAlpha(Map.lastScale or 0, Map.CaveIsMajor(cave)) >= 0.5 then return true end
    end
    return false
end

-- Small cave icons on the world map: one at each way into a cave picture (the
-- game's own area triggers), or at the middle of a picture with none. Caves that hold
-- a dungeon or raid door are left to that marker. They show from a little before the
-- dungeon pictures and give way to the cave picture itself.
local ICON = Map.root .. "Icons\\cave"
local SIZE = 20 -- the ore-nugget icon fills about half of its square
local entrances, caveIcons = nil, {}

local function CaveEntrances()
    if entrances then return entrances end
    entrances = {}
    local ports = {}
    for _, row in ipairs(OpenMapOctoPortals or {}) do
        local px, py = Map.NativeSpot(row[1], row[3], row[4])
        if px then insert(ports, {world = row[1], x = px, y = py}) end
    end
    local places = Map.DungeonPlaces and Map.DungeonPlaces() or {}
    local doors = {}
    for _, row in ipairs(OpenMapOctoCaveEntrances or {}) do doors[row[1]] = row end
    for _, cave in ipairs(Caves()) do
        local r = cave.rect
        local span = math.max(r.w, r.h)
        local pad, taken = span * 0.1, false
        for _, place in ipairs(places) do
            if place.world == cave.world and place.x > r.x - pad and place.x < r.x + r.w + pad
               and place.y > r.y - pad and place.y < r.y + r.h + pad then
                taken = true
                break
            end
        end
        if not taken and not cave.city then
            local here = {}
            for _, p in ipairs(ports) do
                if p.world == cave.world and p.x >= r.x and p.y >= r.y and p.x <= r.x + r.w and p.y <= r.y + r.h then
                    local near = false
                    for _, other in ipairs(here) do
                        if (other.x - p.x) ^ 2 + (other.y - p.y) ^ 2 < (span * 0.15) ^ 2 then near = true break end
                    end
                    if not near and len(here) < 3 then insert(here, {x = p.x, y = p.y}) end
                end
            end
            -- no game trigger: the doorway of the cave's own building, else the middle
            local door = doors[cave.token]
            if len(here) == 0 and door then
                local dx, dy = Map.NativeSpot(cave.world, door[2], door[3])
                if dx and dx >= r.x and dy >= r.y and dx <= r.x + r.w and dy <= r.y + r.h then here[1] = {x = dx, y = dy} end
            end
            if len(here) == 0 then here[1] = {x = r.x + r.w / 2, y = r.y + r.h / 2} end
            for _, spot in ipairs(here) do
                insert(entrances, {world = cave.world, x = spot.x, y = spot.y, rect = r})
            end
        end
    end
    return entrances
end
Map.CaveEntrances = CaveEntrances

local function CaveIcon(index)
    local pin = caveIcons[index]
    if pin then return pin end
    pin = CreateFrame("Button", nil, Map.top)
    pin:SetWidth(SIZE)
    pin:SetHeight(SIZE)
    pin:EnableMouse(true)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints(pin)
    pin.icon:SetTexture(ICON)
    pin:SetScript("OnEnter", function()
        GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
        GameTooltip:SetText("Cave")
        GameTooltip:AddLine("Click to zoom in", 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:RegisterForClicks("LeftButtonUp")
    pin:SetScript("OnClick", function()
        local r = pin.rect
        if r and Map.GoTo then Map.GoTo(r.x + r.w / 2, r.y + r.h / 2, {w = math.max(r.w, 40) * 2, h = math.max(r.h, 27) * 2}) end
    end)
    pin:RegisterForDrag("LeftButton")
    pin:SetScript("OnDragStart", function() Map.StartDrag() end)
    pin:SetScript("OnDragStop", function() Map.StopDrag() end)
    caveIcons[index] = pin
    return pin
end

-- toScreen: joined-map point to canvas pixels; spots: pixels already taken by markers.
function Map.DrawCaveIcons(toScreen, view, spots)
    local used = 0
    local wanted = not Map.Option or Map.Option("dungeons")
    local alpha = 0
    if wanted and Map.FadeFrom then
        alpha = Map.FadeFrom(22, view.scale)  -- stays on the solid picture: it marks the way in
    end
    if alpha > 0.05 then
        local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
        for _, e in ipairs(CaveEntrances()) do
            if e.x > view.x - halfW and e.x < view.x + halfW and e.y > view.y - halfH and e.y < view.y + halfH then
                local x, y = toScreen(e.x, e.y)
                local free = true
                for _, other in ipairs(spots) do
                    if math.abs(x - other.x) < SIZE and math.abs(y - other.y) < SIZE then free = false break end
                end
                if free then
                    insert(spots, {x = x, y = y})
                    used = used + 1
                    local pin = CaveIcon(used)
                    pin.rect = e.rect
                    pin:SetFrameLevel(Map.top:GetFrameLevel() + 4)
                    pin:SetAlpha(alpha)
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                    pin:Show()
                end
            end
        end
    end
    for i = used + 1, len(caveIcons) do caveIcons[i]:Hide() end
end
