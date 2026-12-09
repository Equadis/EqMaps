-- Boats, zeppelins and the tram. Clicking one moves the map to where it lands.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, len = table.insert, table.getn
local abs, mod = math.abs, math.mod

local ICONS = "Interface\\AddOns\\OpenMap-Octo\\Icons\\"
local words = {boat = "Boat", zepp = "Zeppelin", tram = "Tram"}

-- Positions and routes are Atlas-CFM's for this server.
-- {zone, u, v, kind, destination shown, destination zone}
local list = {
    {"Durotar", 0.51, 0.145, "zepp", "Undercity", "Tirisfal Glades"},
    {"Durotar", 0.51, 0.115, "zepp", "Grom'Gol", "Stranglethorn Vale"},
    {"Durotar", 0.41, 0.195, "zepp", "Thunder Bluff", "Thunder Bluff"},
    {"Durotar", 0.41, 0.165, "zepp", "Kargath", "Badlands"},
    {"Thunder Bluff", 0.165, 0.23, "zepp", "Orgrimmar", "Durotar"},
    {"Durotar", 0.598, 0.236, "boat", "Revantusk Village", "The Hinterlands"},
    {"The Barrens", 0.636, 0.389, "boat", "Booty Bay", "Stranglethorn Vale"},
    {"Darkshore", 0.324, 0.44, "boat", "Stormwind", "Stormwind City"},
    {"Darkshore", 0.304, 0.41, "boat", "Alah'Thalas", "Alah'Thalas"},
    {"Darkshore", 0.333, 0.399, "boat", "Rut'Theran Village", "Teldrassil"},
    {"Dustwallow Marsh", 0.718, 0.566, "boat", "Menethil Harbor", "Wetlands"},
    {"Teldrassil", 0.552, 0.949, "boat", "Auberdine", "Darkshore"},
    {"Desolace", 0.22, 0.74, "boat", "Moonhoof Village", "Moonwhisper Coast"},
    {"Moonwhisper Coast", 0.69, 0.39, "boat", "Shadowprey Village", "Desolace"},
    {"Stormwind City", 0.694, 0.294, "tram", "Ironforge", "Ironforge"},
    {"Ironforge", 0.762, 0.511, "tram", "Stormwind", "Stormwind City"},
    {"The Hinterlands", 0.812, 0.794, "boat", "Sparkwater Port", "Durotar"},
    {"Wetlands", 0.068, 0.613, "boat", "Theramore Isle", "Dustwallow Marsh"},
    {"Stormwind City", 0.218, 0.563, "boat", "Auberdine", "Darkshore"},
    {"Stormwind City", 0.22, 0.413, "boat", "Balor", "Balor"},
    {"Stranglethorn Vale", 0.257, 0.73, "boat", "Ratchet", "The Barrens"},
    {"Tirisfal Glades", 0.61, 0.58, "zepp", "Orgrimmar", "Durotar"},
    {"Tirisfal Glades", 0.63, 0.58, "zepp", "Grom'Gol", "Stranglethorn Vale"},
    {"Stranglethorn Vale", 0.31, 0.265, "zepp", "Undercity", "Tirisfal Glades"},
    {"Stranglethorn Vale", 0.31, 0.29, "zepp", "Orgrimmar", "Durotar"},
    {"Badlands", 0.05, 0.47, "zepp", "Orgrimmar", "Durotar"},
    {"Alah'Thalas", 0.531, 0.047, "boat", "Auberdine", "Darkshore"},
}
Map.transportList = list

local zones, places
local function Places()
    if places then return places end
    places, zones = {}, {}
    for _, area in pairs(Data.zones) do zones[area.name] = area end
    for _, entry in ipairs(list) do
        local area = zones[entry[1]]
        if area then
            local x, y = Map.Project(area, entry[2], entry[3])
            insert(places, {x = x, y = y, zone = entry[1], kind = entry[4], to = entry[5], dest = entry[6]})
        end
    end
    return places
end

-- The far end of a route: the matching stop that leads back, else the zone.
local function Landing(route)
    local area = zones[route.dest]
    if not area then return nil end
    for _, other in ipairs(places) do
        if other.zone == route.dest and other.dest == route.zone and other.kind == route.kind then
            return other.x, other.y, area
        end
    end
    return area.x + area.w / 2, area.y + area.h / 2, area
end

local pins = {}

local function Pin(index)
    local pin = pins[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(26)
        pin:SetHeight(26)
        pin.on = false
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints(pin)
        pin:RegisterForClicks("LeftButtonUp")
        pin:SetScript("OnEnter", function()
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            for i, route in ipairs(pin.routes) do
                local text = words[route.kind] .. " to " .. route.to
                if i == 1 then GameTooltip:SetText(text) else GameTooltip:AddLine(text, 1, 1, 1) end
            end
            GameTooltip:AddLine("Click to go there", 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- Where several routes share a marker, each click takes the next one.
        pin:SetScript("OnClick", function()
            local first = pin.routes[1]
            local step = first.step or 1
            local x, y, area = Landing(pin.routes[step] or first)
            first.step = mod(step, len(pin.routes)) + 1
            GameTooltip:Hide()
            if x then Map.GoTo(x, y, area) end
        end)
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pins[index] = pin
    end
    return pin
end

function Map.DrawTransports(toScreen, view)
    local spots = {}
    local wanted = not Map.Option or Map.Option("transports")
    for _, place in ipairs(Places()) do
        local x, y = toScreen(place.x, place.y)
        if wanted and x > 10 and y > 10 and x < view.w - 10 and y < view.h - 10
           and not (Map.Covered and Map.Covered(place.x, place.y)) then
            local spot
            for _, other in ipairs(spots) do
                if abs(x - other.x) < 14 and abs(y - other.y) < 14 then spot = other break end
            end
            if spot then
                insert(spot.routes, place)
            else
                insert(spots, {x = x, y = y, routes = {place}})
            end
        end
    end
    for i, spot in ipairs(spots) do
        local pin = Pin(i)
        pin.routes = spot.routes
        local kind = spot.routes[1].kind
        if pin.kind ~= kind then pin.kind = kind pin.icon:SetTexture(ICONS .. kind) end
        pin:SetFrameLevel(Map.top:GetFrameLevel() + 4)
        pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", spot.x, -spot.y)
        if not pin.on then pin.on = true pin:Show() end
    end
    for i = len(spots) + 1, len(pins) do
        if pins[i].on then pins[i].on = false pins[i]:Hide() end
    end
end
