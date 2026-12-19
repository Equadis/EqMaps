-- Battleground maps. A ground is a "place" for the dungeon map window
-- (Instances.lua): that window draws its minimap tiles, zooms, pans, shows your
-- arrow and closes, exactly as for a raid. This file only describes the grounds
-- and lays the extras on that window: landmarks, flags, group members as class
-- icons and your corpse. Nothing here is drawn on the world map.
-- Positions come from UnitPosition (world yards), the same way the minimap does.
local Map = OpenMapOcto
local TILE = 1600 / 3 -- yards along one terrain tile
local PIXELS = 256    -- one minimap tile picture
local W, H = 1002, 668 -- the window, as the main map's

-- zone name -> {folder, first column, last column, first row, last row,
--               west edge, west far edge, north edge, north far edge}
-- (folders per Map.dbc: 30 PVPZone01, 489 PVPZone03, 529 PVPZone04; the tile
-- grids the client holds, every cell present; the last four are the game's own
-- map bounds, WorldMapArea.dbc, in yards, which put the landmarks' map
-- fractions on the ground and are what the window shows when fully zoomed out)
local grounds = {
    ["Alterac Valley"] = {"PVPZone01", 30, 34, 29, 35, 1781.25, -2456.25, 1085.4167, -1739.5833},
    ["Arathi Basin"] = {"PVPZone04", 28, 31, 28, 31, 1858.3333, 102.0833, 1508.3333, 337.5},
    ["Warsong Gulch"] = {"PVPZone03", 27, 30, 27, 30, 2041.6667, 895.8333, 1627.0833, 862.5},
    -- Winter Veil Vale is not a battleground but is drawn the same way: a world of
    -- its own, 4 x 4 minimap tiles (grid edges stand in for the map bounds).
    -- (the four after them are its WorldMapArea.dbc bounds, west, east, north,
    -- south, and area: map fractions and Questie's coordinates are read off those)
    ["Winter Veil Vale"] = {"Winterveil", 28, 31, 35, 38, 2133.3333, 0, -1600, -3733.3333,
                            map = {1916, 484, -2332, -3309}, area = 5130},
}
grounds["Winterveil Vale"] = grounds["Winter Veil Vale"]
Map.battlegrounds = grounds

local dots, marks, flags, places = {}, {}, {}, {}
local marked, host

local function World(unit)
    local north, west = Map.NorthWest(unit)
    return north, west
end

-- A map fraction (the game's landmark and flag positions) to world yards.
local function FromFraction(g, u, v)
    local m = g.map
    if m then return m[3] - v * (m[3] - m[4]), m[1] - u * (m[1] - m[2]) end
    return g[8] - v * (g[8] - g[9]), g[6] - u * (g[6] - g[7])
end

-- A client can go on moving a member it no longer hears from, so their position
-- runs on without end. One it really sees is never this far from you.
local SIGHT = 250 -- yards
function Map.Drifted(unit)
    local pn, pw = World("player")
    local north, west = World(unit)
    if not (pn and north) then return false end
    return (north - pn) ^ 2 + (west - pw) ^ 2 > SIGHT * SIGHT
end

-- Picture pixels on the whole grid for a world spot; row grows south, column east.
local function Absolute(north, west)
    return (32 - west / TILE) * PIXELS, (32 - north / TILE) * PIXELS
end

-- The ground as a dungeon-window place: one page whose picture is the tile grid.
function Map.GroundPlace(zone)
    local g = grounds[zone or ""]
    if not g then return nil end
    local place = places[g]
    if not place then
        local left, top = Absolute(g[8], g[6])
        local right, bottom = Absolute(g[9], g[7])
        place = {name = zone, ground = g, viewFirst = 1, viewPages = {{"Ground\\" .. g[1], zone}},
                 box = {x = left, y = top, w = right - left, h = bottom - top}}
        places[g] = place
    end
    return place
end

-- Where you stand on the page, in page pixels, when you are in this very ground.
function Map.GroundStanding(place)
    if not (place and place.ground) then return nil end
    local here = GetRealZoneText and grounds[GetRealZoneText() or ""]
    if here ~= place.ground then return nil end
    if GetPlayerMapPosition then
        local u, v = GetPlayerMapPosition("player")
        if u and v and (u ~= 0 or v ~= 0) then
            local mapNorth, mapWest = FromFraction(here, u, v)
            Map.LearnOrder(function(north, west) return (north - mapNorth) ^ 2 + (west - mapWest) ^ 2 end)
        end
    end
    local north, west = World("player")
    if not north then return nil end
    local x, y = Absolute(north, west)
    local b = place.box
    if x < b.x or y < b.y or x > b.x + b.w or y > b.y + b.h then return nil end
    return x, y
end

local function Inside(x, y, margin, w, h)
    return x > margin and y > margin and x < w - margin and y < h - margin
end

-- Anything laid on the window lets a drag through to pan the map, and a right
-- click closes it, as on the dungeon map.
local function Draggable(frame, button)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function() frame.StartDrag() end)
    button:SetScript("OnDragStop", function() frame.StopDrag() end)
    button:SetScript("OnMouseUp", function() if arg1 == "RightButton" then frame:Hide() end end)
end

-- Names of everyone under the cursor share one tooltip, each in class colour.
local function Names(dot)
    GameTooltip:SetOwner(dot, "ANCHOR_RIGHT")
    local first = true
    for _, other in ipairs(dots) do
        if other:IsShown() and math.abs(other.sx - dot.sx) < 8 and math.abs(other.sy - dot.sy) < 8 then
            local colour = RAID_CLASS_COLORS and RAID_CLASS_COLORS[other.classToken or ""]
            local r, g, b = 1, 1, 1
            if colour then r, g, b = colour.r, colour.g, colour.b end
            if first then
                GameTooltip:SetText(other.unitName or "?", r, g, b)
                first = false
            else
                GameTooltip:AddLine(other.unitName or "?", r, g, b)
            end
        end
    end
    GameTooltip:Show()
end

local function Dot(frame, window, index)
    local dot = dots[index]
    if dot then return dot end
    dot = CreateFrame("Button", nil, window)
    -- over the skulls, doors and names; under your own arrow and the floor buttons
    dot:SetFrameLevel(window:GetFrameLevel() + 9)
    dot:SetWidth(24)
    dot:SetHeight(24)
    dot.icon = dot:CreateTexture(nil, "ARTWORK")
    dot.icon:SetAllPoints(dot)
    dot.icon:SetTexture(Map.root .. "Icons\\Class\\GREY")
    dot.icon:SetTexCoord(13 / 64, 47 / 64, 15 / 64, 49 / 64)
    dot.class = "GREY"
    dot:SetScript("OnEnter", function() dot.hover = true Names(dot) end)
    dot:SetScript("OnLeave", function() dot.hover = nil GameTooltip:Hide() end)
    Draggable(frame, dot)
    dots[index] = dot
    return dot
end

local ClassFile = {DRUID = 1, HUNTER = 1, MAGE = 1, PALADIN = 1, PRIEST = 1,
    ROGUE = 1, SHAMAN = 1, WARLOCK = 1, WARRIOR = 1}

-- unit ids are made once: the list is walked every frame
local partyIds, raidIds = {}, {}
for i = 1, 4 do partyIds[i] = "party" .. i end
for i = 1, 40 do raidIds[i] = "raid" .. i end

-- Calls draw(unit) for every connected group member but you.
function Map.EachMember(draw)
    if not (UnitExists and UnitIsUnit) then return end
    local raid = GetNumRaidMembers and GetNumRaidMembers() or 0
    local ids, count = partyIds, 4
    if raid > 0 then ids, count = raidIds, raid end
    for i = 1, count do
        local unit = ids[i]
        if UnitExists(unit) and not UnitIsUnit(unit, "player")
           and (not UnitIsConnected or UnitIsConnected(unit)) then
            draw(unit)
        end
    end
end

-- Markers on the dungeon window: Begin, one Add per member placed this frame,
-- End. Whatever was not added again is gone, so nothing outlives its member.
local used = 0
function Map.BeginMarkers() used = 0 end

function Map.AddMarker(frame, window, unit, x, y, strength)
    used = used + 1
    local dot = Dot(frame, window, used)
    local _, class = UnitClass(unit)
    local name = UnitName(unit)
    local changed = dot.unitName ~= name
    dot.unitName, dot.classToken, dot.sx, dot.sy = name, class, x, y
    local file = ClassFile[class or ""] and class or "GREY"
    if dot.class ~= file then
        dot.class = file
        dot.icon:SetTexture(Map.root .. "Icons\\Class\\" .. file)
    end
    if dot.strength ~= strength then
        dot.strength = strength
        dot.icon:SetVertexColor(1, 1, 1, strength)
    end
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", window, "TOPLEFT", x, -y)
    dot:Show()
    if changed and dot.hover then Names(dot) end
end

function Map.EndMarkers()
    for i = used + 1, table.getn(dots) do
        local dot = dots[i]
        if dot.hover then dot.hover = nil GameTooltip:Hide() end
        dot:Hide()
    end
end

local function Pin(list, index)
    local pin = list[index]
    if pin then return pin end
    pin = CreateFrame("Button", nil, host.window)
    pin.texture = pin:CreateTexture(nil, "OVERLAY")
    pin.texture:SetAllPoints(pin)
    pin:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(this.title or "")
        if this.sub and this.sub ~= "" then GameTooltip:AddLine(this.sub, 1, 1, 1, 1) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Draggable(host.frame, pin)
    list[index] = pin
    return pin
end

local function POICoords(icon)
    if WorldMap_GetPOITextureCoords then return WorldMap_GetPOITextureCoords(icon) end
    local i = icon - 1
    local c, r = i - math.floor(i / 8) * 8, math.floor(i / 8)
    return c * 0.125, (c + 1) * 0.125, r * 0.125, (r + 1) * 0.125
end

local function Place(pin, north, west, level, size)
    local x, y = host.spot(Absolute(north, west))
    if not Inside(x, y, 8, host.w, host.h) then pin:Hide() return false end
    pin:SetWidth(size) pin:SetHeight(size)
    pin:SetFrameLevel(host.window:GetFrameLevel() + level)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", host.window, "TOPLEFT", x, -y)
    pin:Show()
    return true
end

-- Landmarks and flags are read once a second; every frame only moves them.
local data = {marks = {}, flags = {}, corpse = nil}

local function Read(g)
    data.marks, data.flags, data.corpse = {}, {}, nil
    if SetMapToCurrentZone then pcall(SetMapToCurrentZone) end
    if GetNumMapLandmarks and GetMapLandmarkInfo then
        for i = 1, GetNumMapLandmarks() do
            local name, description, icon, u, v = GetMapLandmarkInfo(i)
            if name and icon and type(u) == "number" and type(v) == "number" and (u ~= 0 or v ~= 0) then
                local north, west = FromFraction(g, u, v)
                table.insert(data.marks, {name = name, sub = description, icon = icon, north = north, west = west})
            end
        end
    end
    if GetNumBattlefieldFlagPositions and GetBattlefieldFlagPosition then
        for i = 1, GetNumBattlefieldFlagPositions() do
            local u, v, token = GetBattlefieldFlagPosition(i)
            if type(u) == "number" and type(v) == "number" and token and (u ~= 0 or v ~= 0) then
                local north, west = FromFraction(g, u, v)
                table.insert(data.flags, {token = token, north = north, west = west})
            end
        end
    end
    if GetCorpseMapPosition and UnitIsGhost and UnitIsGhost("player") then
        local u, v = GetCorpseMapPosition()
        if type(u) == "number" and type(v) == "number" and (u ~= 0 or v ~= 0) then
            local north, west = FromFraction(g, u, v)
            data.corpse = {north = north, west = west}
        end
    end
end

local function Landmarks()
    local used = 0
    for _, mark in ipairs(data.marks) do
        local pin = Pin(marks, used + 1)
        pin.texture:SetTexture(Map.root .. "Art\\Minimap\\poi")
        pin.texture:SetTexCoord(POICoords(mark.icon))
        pin.title, pin.sub = mark.name, mark.sub
        if Place(pin, mark.north, mark.west, 3, 24) then used = used + 1 end
    end
    if data.corpse then
        local pin = Pin(marks, used + 1)
        -- the client's own corpse marker: the last icon of POIIcons' first row
        pin.texture:SetTexture(Map.root .. "Art\\Minimap\\poi")
        pin.texture:SetTexCoord(0.875, 1, 0, 0.125)
        pin.title, pin.sub = "Your corpse", ""
        if Place(pin, data.corpse.north, data.corpse.west, 9, 22) then used = used + 1 end
    end
    for i = used + 1, table.getn(marks) do marks[i]:Hide() end
    local shown = 0
    for _, flag in ipairs(data.flags) do
        local pin = Pin(flags, shown + 1)
        pin.texture:SetTexture("Interface\\WorldStateFrame\\" .. flag.token)
        pin.texture:SetTexCoord(0, 1, 0, 1)
        pin.title = (string.find(flag.token, "Alliance", 1, true) and "Alliance" or "Horde") .. " flag"
        pin.sub = nil
        if Place(pin, flag.north, flag.west, 6, 24) then shown = shown + 1 end
    end
    for i = shown + 1, table.getn(flags) do flags[i]:Hide() end
end

-- A teammate's own map position: nonzero for you only while the selected map is
-- this ground's, which is what makes theirs a fraction of it.
local function MapSpot(g, unit)
    if not GetPlayerMapPosition then return nil end
    local pu, pv = GetPlayerMapPosition("player")
    local u, v = GetPlayerMapPosition(unit)
    if not (pu and pv and u and v) or (pu == 0 and pv == 0) or (u == 0 and v == 0) then return nil end
    return FromFraction(g, u, v)
end

local function Group(g)
    Map.BeginMarkers()
    if Map.GroupShown() then
        Map.EachMember(function(unit)
            local north, west
            -- a world position is only live for a unit the client can see
            if (not UnitIsVisible or UnitIsVisible(unit)) and not Map.Drifted(unit) then north, west = World(unit) end
            if north == 0 and west == 0 then north = nil end
            -- the server's map position is coarse but cannot run away: it wins a quarrel
            local mapNorth, mapWest = MapSpot(g, unit)
            if mapNorth and (not north or (north - mapNorth) ^ 2 + (west - mapWest) ^ 2 > 40 * 40) then
                north, west = mapNorth, mapWest
            end
            if north then
                local x, y = host.spot(Absolute(north, west))
                if Inside(x, y, 8, host.w, host.h) then Map.AddMarker(host.frame, host.window, unit, x, y, 1) end
            end
        end)
    end
    Map.EndMarkers()
end

-- Questie's icons on a ground that is a zone of its own (Winter Veil Vale).
local function Quests(g)
    if not Map.DrawQuestieGround then return end
    Map.DrawQuestieGround(g and g.area, host and host.window, function(px, py)
        local north, west = FromFraction(g, px / 100, py / 100)
        local x, y = host.spot(Absolute(north, west))
        if Inside(x, y, 8, host.w, host.h) then return x, y end
    end)
end

local function HideAll()
    Quests(nil)
    for _, list in ipairs({marks, flags}) do
        for _, pin in ipairs(list) do pin:Hide() end
    end
end

-- Called by the dungeon window every frame: with the open ground's place and
-- a way to turn page pixels into window pixels, or with nothing when what is
-- open is not a ground. Extras show only while you are standing in that ground.
function Map.GroundOverlay(frame, window, spot, place, w, h)
    if not (place and place.ground) then
        if host then HideAll() end
        return
    end
    host = {frame = frame, window = window, spot = spot, w = w, h = h}
    if not Map.GroundStanding(place) then
        HideAll() Map.BeginMarkers() Map.EndMarkers()
        Quests(place.ground)
        return
    end
    Quests(place.ground)
    local now = GetTime and GetTime() or 0
    if not marked or now - marked >= 1 then
        marked = now
        pcall(Read, place.ground)
    end
    Landmarks()
    Group(place.ground)
end

-- The map key inside a ground: opens its map in the dungeon window, or closes it.
function Map.ToggleBattleground()
    local place = Map.GroundPlace(GetRealZoneText and GetRealZoneText() or "")
    if not place or type(UnitPosition) ~= "function" or not Map.OpenInstance then return false end
    if Map.InstanceShown and Map.InstanceShown() == place then Map.CloseInstance() return true end
    marked = nil
    return Map.OpenInstance(place)
end

-- A ground opened from its portal on the world map: the same window.
function Map.OpenBattlegroundMap(zone)
    local place = Map.GroundPlace(zone)
    if not place or not Map.ClickInstance then return false end
    marked = nil
    Map.ClickInstance(place)
    return true
end
