local Map = OpenMapOcto
local Data = OpenMapOctoData
local refreshZone = true
local playerKey, selectedContinent, selectedZone

local function CurrentToken()
    local token = GetMapInfo()
    return token and string.lower(token)
end

function Map.ResetPlayer()
    refreshZone = true
    playerKey = nil
end

local function SelectPlayerZone()
    SetMapToCurrentZone()
    selectedContinent, selectedZone = GetCurrentMapContinent(), GetCurrentMapZone()
    playerKey = CurrentToken()
    refreshZone = false
end

local function RestoreSelection(continent, zone)
    if continent == 0 or not zone or zone <= 0 then
        SetMapZoom(continent)
    else
        SetMapZoom(continent, zone)
    end
end

function Map.ReadPlayer()
    if IsInInstance then
        local inside = IsInInstance()
        if inside == true or inside == 1 then
            local spot = Map.InstancePlayer and Map.InstancePlayer()
            if spot then return spot end
            -- No position inside: the player is taken to be at the dungeon's door
            -- on the world, so the map opens there and Centre works.
            local place = Map.CurrentInstance and Map.CurrentInstance()
            if place and place.world then
                return {world = place.world, x = place.x, y = place.y, zone = place.name, instance = true}
            end
            return nil, "Instance position is unavailable"
        end
    end
    if WorldMapFrame and WorldMapFrame:IsShown() then return nil, "Default map is open" end
    local continent, zone = GetCurrentMapContinent(), GetCurrentMapZone()
    if not continent or continent < 0 then
        -- Underground the selection can be empty: the world position still places us.
        local cave = Map.CavePlayer and Map.CavePlayer()
        if cave then return cave end
        return nil, "Current map selection is unavailable"
    end

    -- Avoid changing the global selection when it already points at the player.
    local temporary = refreshZone or (playerKey and CurrentToken() ~= playerKey)
    if refreshZone then
        SelectPlayerZone()
    elseif temporary then
        RestoreSelection(selectedContinent, selectedZone)
    end

    local token = CurrentToken()
    local area = token == playerKey and token and Data.zones[token]
    local u, v = GetPlayerMapPosition("player")


    if temporary and (GetCurrentMapContinent() ~= continent or GetCurrentMapZone() ~= zone) then
        RestoreSelection(continent, zone)
    end
    if not area or not Map.IsPosition(u, v) then
        -- Caves answer the zone map with nothing or with the wrong zone: the
        -- world position, laid through the same transform as the cave pictures, does not.
        local cave = Map.CavePlayer and Map.CavePlayer(continent == 2 and 0 or (continent == 1 and 1 or nil))
        if cave then return cave end
        return nil, "Player position unavailable on this map"
    end
    local x, y = Map.Project(area, u, v)
    -- The map position is coarse; the world position is exact. Believe it while the two
    -- agree, and always on a cave picture, where the zone map can answer for elsewhere.
    if Map.WorldSpot then
        Map.LearnOrder(function(north, west)
            local wx, wy = Map.NativeSpot(area.world, -west, -north)
            if not wx then return nil end
            local perYard = area.world == 0 and Map.eastScale or 1
            return ((wx - x) / perYard) ^ 2 + ((wy - y) / perYard) ^ 2
        end)
        local wx, wy = Map.WorldSpot(area.world)
        if wx then
            local perYard = area.world == 0 and Map.eastScale or 1
            local dx, dy = (wx - x) / perYard, (wy - y) / perYard
            if dx * dx + dy * dy < 150 * 150 or (Map.InCave and Map.InCave(area.world, wx, wy)) then
                x, y = wx, wy
            end
        end
    end
    Map.lastWorld = area.world
    return { world = area.world, x = x, y = y, zone = area.name or area.token }
end

-- Yards east and north from the player to a party or raid member, from the same
-- map positions the world map uses. nil unless the player's own zone is the one
-- selected and both are on it. Never changes the selection.
function Map.UnitOffset(unit)
    if WorldMapFrame and WorldMapFrame:IsShown() then return nil end
    local token = CurrentToken()
    local area = token and token == playerKey and Data.zones[token]
    local inside = IsInInstance and IsInInstance()
    if inside == true or inside == 1 then
        -- The selected zone is the one outside; map positions here are the interior's.
        area = Map.InstanceArea and Map.InstanceArea()
    end
    if not area then return nil end
    local pu, pv = GetPlayerMapPosition("player")
    local u, v = GetPlayerMapPosition(unit)
    if not (Map.IsPosition(pu, pv) and Map.IsPosition(u, v)) then return nil end
    local px, py = Map.Project(area, pu, pv)
    local x, y = Map.Project(area, u, v)
    local perYard = area.world == 0 and Map.eastScale or 1
    return (x - px) / perYard, (py - y) / perYard
end

-- Landmarks on the player's zone map, which is where the flag from a guard's
-- directions appears.
function Map.ReadLandmarks()
    local found = {}
    if not (GetNumMapLandmarks and GetMapLandmarkInfo) or WorldMapFrame and WorldMapFrame:IsShown() then
        return found
    end
    Map.ReadPlayer()
    local token = CurrentToken()
    local area = token and token == playerKey and Data.zones[token]
    if not area then return found end
    for i = 1, GetNumMapLandmarks() do
        local name, description, icon, u, v = GetMapLandmarkInfo(i)
        if name and icon and Map.IsPosition(u, v) then
            local x, y = Map.Project(area, u, v)
            table.insert(found, {x = x, y = y, name = name, description = description, icon = icon})
        end
    end
    return found
end

-- Where the player's body lies, on the zone they are in. Only while a ghost.
function Map.ReadCorpse()
    if not (GetCorpseMapPosition and UnitIsGhost and UnitIsGhost("player")) then return nil end
    if WorldMapFrame and WorldMapFrame:IsShown() then return nil end
    Map.ReadPlayer()
    local token = CurrentToken()
    local area = token and token == playerKey and Data.zones[token]
    if not area then return nil end
    local u, v = GetCorpseMapPosition()
    if not Map.IsPosition(u, v) then return nil end
    local x, y = Map.Project(area, u, v)
    return {x = x, y = y, name = "Your corpse", description = ""}
end

-- Party and raid positions are given as fractions of whichever map is selected.
local nextWide, far = 0, {}

local function Units()
    local units = {}
    local raid = GetNumRaidMembers and GetNumRaidMembers() or 0
    if raid > 0 then
        for i = 1, raid do
            local unit = "raid" .. i
            if not UnitIsUnit(unit, "player") then table.insert(units, unit) end
        end
    else
        for i = 1, (GetNumPartyMembers and GetNumPartyMembers() or 0) do
            table.insert(units, "party" .. i)
        end
    end
    return units
end

local function SelectedArea()
    local inside = IsInInstance and IsInInstance()
    if inside == true or inside == 1 then return Map.InstanceArea and Map.InstanceArea() end
    local continent, zone = GetCurrentMapContinent(), GetCurrentMapZone()
    if zone and zone > 0 then
        local token = CurrentToken()
        return token and Data.zones[token]
    elseif continent == 1 then
        return Data.worlds[1]
    elseif continent == 2 then
        return Data.worlds[0]
    end
end

local function Place(area, unit)
    local u, v = GetPlayerMapPosition(unit)
    if area and Map.IsPosition(u, v) then
        local x, y = Map.Project(area, u, v)
        return {x = x, y = y}
    end
end

-- Members off the selected map are looked up on the two continent maps, at most
-- once a second, because changing the selection tells every other addon.
local function Search(missing)
    local continent, zone, token = GetCurrentMapContinent(), GetCurrentMapZone(), CurrentToken()
    if not continent or continent < 0 then return end
    far = {}
    for client, world in ipairs({1, 0}) do
        SetMapZoom(client)
        for _, member in ipairs(missing) do
            far[member.name] = far[member.name] or Place(Data.worlds[world], member.unit)
        end
    end
    if token and token == playerKey then
        SetMapToCurrentZone()
    else
        RestoreSelection(continent, zone)
    end
end

function Map.ReadGroup()
    local found = {}
    if WorldMapFrame and WorldMapFrame:IsShown() then return found end
    local units = Units()
    if table.getn(units) == 0 then
        far = {}
        return found
    end
    local area, missing = SelectedArea(), {}
    for _, unit in ipairs(units) do
        local name = UnitName(unit)
        if name and (not UnitIsConnected or UnitIsConnected(unit)) then
            local _, class = UnitClass(unit)
            local member = {unit = unit, name = name, class = class}
            local at = Place(area, unit)
            if at then
                member.x, member.y = at.x, at.y
                far[name] = nil
                table.insert(found, member)
            else
                table.insert(missing, member)
            end
        end
    end
    if table.getn(missing) > 0 and not (Map.InstanceArea and Map.InstanceArea()) then
        if GetTime() >= nextWide then
            nextWide = GetTime() + 1
            Search(missing)
        end
        for _, member in ipairs(missing) do
            local at = far[member.name]
            if at then
                member.x, member.y = at.x, at.y
                table.insert(found, member)
            end
        end
    end
    return found
end
