-- Meeting stone markers for every dungeon and raid, and the inside maps the
-- client ships, laid on the world where the dungeon is. Raids are green.
local Map, Data = OpenMapOcto, OpenMapOctoData
local ICON = OpenMapOcto.root .. "Icons\\meetingstone"
local RAID = ICON .. "-raid"
local insert, len = table.insert, table.getn
local abs, floor, mod = math.abs, math.floor, math.mod

local function Pages(token, count, word)
    local list = {}
    for i = 1, count do
        local name = token
        if i > 1 then name = token .. i .. "f" end
        list[i] = {name, count == 1 and "Inside" or (word or "Floor") .. " " .. i}
    end
    return list
end

local function Join(groups)
    local list = {}
    for _, group in ipairs(groups) do
        for _, page in ipairs(group) do insert(list, page) end
    end
    return list
end

local function Named(token, label) return {{token, label}} end

local depths = {{"BlackrockDepths", "BRD 1"}, {"BlackrockDepths2f", "BRD 2"}}
local ahnqiraj = {{"AhnQiraj", "Temple 1"}, {"AhnQiraj2f", "Temple 2"}, {"RuinsofAhnQiraj", "Ruins"}}
local karazhan = {{"Karazhan", "Lower"}, {"UpperKarazhan", "Upper 1"}, {"UpperKarazhan2f", "Upper 2"}}

-- Positions are fractions of the named zone's map: the game's own entrance
-- trigger where it has one, otherwise as marked by Atlas-CFM.
-- {zone, u, v, name, levels, pages, first page shown}
local list = {
    {"Ashenvale", 0.1635, 0.1094, "Blackfathom Deeps", "24-32", Pages("BlackFathomDeeps", 1)},
    {"Tanaris", 0.646, 0.504, "The Black Morass", "58-60", Pages("BlackMorass", 2)},
    {"Ashenvale", 0.515, 0.776, "The Crescent Grove", "32-38", Pages("CrescentGrove", 1)},
    {"Feralas", 0.649, 0.294, "Dire Maul East", "55-58", Pages("DireMaulEast", 1)},
    {"Feralas", 0.629, 0.249, "Dire Maul North", "57-60", Pages("DireMaulNorth", 1)},
    {"Feralas", 0.604, 0.311, "Dire Maul West", "57-60", Pages("DireMaulWest", 1)},
    {"Desolace", 0.305, 0.5451, "Maraudon", "46-55", Pages("Maraudon", 1)},
    {"Desolace", 0.3593, 0.6458, "Maraudon (orange)", "46-55", Pages("Maraudon", 1)},
    {"Orgrimmar", 0.53, 0.486, "Ragefire Chasm", "13-18", Pages("Ragefire", 1)},
    {"The Barrens", 0.5092, 0.9294, "Razorfen Downs", "37-46", Pages("RazorfenDowns", 1)},
    {"The Barrens", 0.4223, 0.8983, "Razorfen Kraul", "29-38", Pages("RazorfenKraul", 1)},
    {"The Barrens", 0.4772, 0.3502, "Wailing Caverns", "17-24", Pages("WailingCaverns", 1)},
    {"Thousand Needles", 0.7048, 0.3923, "Windhorn Canyon", "26-30", Pages("WindhornCanyon", 1)},
    {"Tanaris", 0.389, 0.184, "Zul'Farrak", "44-54", Pages("ZulFarrak", 1)},
    {"Hyjal", 0.207, 0.592, "Emerald Sanctum", "60 raid", Pages("EmeraldSanctum", 1)},
    {"Dustwallow Marsh", 0.529, 0.7815, "Onyxia's Lair", "60 raid", Pages("OnyxiasLair", 1)},
    {"Silithus", 0.29, 0.95, "Ahn'Qiraj", "60 raid", ahnqiraj},
    {"Azshara", 0.3214, 0.1813, "Timbermaw Hold", "60 raid", Pages("Timbermaw", 1)},

    {"Burning Steppes", 0.30, 0.30, "Blackrock Mountain", "interior", Pages("BlackrockMountain", 1)},
    {"Burning Steppes", 0.229, 0.074, "Blackrock Depths", "52-60", depths},
    {"Burning Steppes", 0.332, 0.249, "Blackrock Spire", "55-60", Pages("BlackrockSpire", 7, "BRS")},
    {"Burning Steppes", 0.262, 0.246, "Molten Core", "60 raid", Named("MoltenCore", "Molten Core")},
    {"Burning Steppes", 0.325, 0.324, "Blackwing Lair", "60 raid", Pages("BlackwingLair", 4, "BWL")},
    {"Westfall", 0.3804, 0.7751, "The Deadmines", "17-24", Pages("TheDeadmines", 1)},
    {"Gilneas", 0.2777, 0.3021, "Gilneas City", "43-49", Pages("GilneasCity", 1)},
    {"Dun Morogh", 0.2136, 0.3715, "Gnomeregan", "29-38", Pages("Gnomeregan", 4)},
    {"Dun Morogh", 0.6602, 0.3482, "Frostmane Hollow", "13-20", Pages("FrostmaneHollow", 1)},
    {"Burning Steppes", 0.972, 0.585, "Hateforge Quarry", "52-60", Pages("HateforgeQuarry", 1)},
    {"Deadwind Pass", 0.3915, 0.721, "Karazhan Crypt", "58-60", Pages("KarazhanCrypt", 1)},
    {"Deadwind Pass", 0.46, 0.70, "Karazhan", "58-60 raid", karazhan},
    -- Four wings, four doors of their own (the client's AreaTrigger.dbc: 45, 610, 612, 614 around the gate
    -- courtyard, laid out as Atlas has them), so four dungeons. Levels are the game's.
    {"Tirisfal Glades", 0.848, 0.3031, "Scarlet Monastery: Graveyard", "26-36", Named("ScarletMonastery", "Inside")},
    {"Tirisfal Glades", 0.8529, 0.3028, "Scarlet Monastery: Cathedral", "35-45", Named("ScarletMonastery4f", "Inside")},
    {"Tirisfal Glades", 0.857, 0.3185, "Scarlet Monastery: Armory", "32-42", Named("ScarletMonastery3f", "Inside")},
    {"Tirisfal Glades", 0.8538, 0.3246, "Scarlet Monastery: Library", "29-39", Named("ScarletMonastery2f", "Inside")},
    {"Western Plaguelands", 0.69, 0.727, "Scholomance", "58-60", Pages("Scholomance", 4)},
    {"Silverpine Forest", 0.446, 0.677, "Shadowfang Keep", "22-30", Pages("ShadowfangKeep", 7)},
    {"Stormwind City", 0.51, 0.675, "The Stockade", "24-31", Pages("TheStockade", 1)},
    {"Stormwind City", 0.63, 0.58, "Stormwind Vault", "60", Pages("StormwindVault", 1)},
    {"Elwynn Forest", 0.29, 0.61, "Stormwind Vault (Horde)", "60", Pages("StormwindVault", 1)},
    {"Eastern Plaguelands", 0.313, 0.158, "Stratholme", "58-60", Pages("Stratholme", 1)},
    {"Eastern Plaguelands", 0.478, 0.2325, "Stratholme (back)", "58-60", Pages("Stratholme", 1)},
    {"Swamp of Sorrows", 0.7, 0.529, "The Sunken Temple", "50-60", Pages("TheTempleOfAtalHakkar", 3)},
    {"Badlands", 0.352, 0.099, "Uldaman", "41-51", Pages("Uldaman", 1)},
    {"Badlands", 0.657, 0.438, "Uldaman (back)", "41-51", Pages("Uldaman", 1)},
    {"Wetlands", 0.7183, 0.5617, "Dragonmaw Retreat", "27-33", Pages("DragonmawRetreat", 1)},
    {"Balor", 0.589, 0.603, "Stormwrought Ruins", "35-41", Pages("StormwroughtRuins", 1)},
    {"Balor", 0.559, 0.823, "Stormwrought Ruins (back)", "35-41", Pages("StormwroughtRuins", 1)},
    {"Stranglethorn Vale", 0.542, 0.176, "Zul'Gurub", "60 raid", Pages("ZulGurub", 1)},
    {"Eastern Plaguelands", 0.40, 0.28, "Naxxramas", "60 raid", Pages("Naxxramas", 2)},
}
Map.dungeonList = list

-- The big names: their caves show from a farther-out zoom than ordinary caves
-- (Caves.lua), and their markers are placed first so a neighbour never hides them.
-- Every raid is major as well.
local majorNames = {
    ["Blackrock Mountain"] = true, ["Blackrock Depths"] = true, ["Blackrock Spire"] = true,
    ["Maraudon"] = true, ["Maraudon (orange)"] = true, ["Uldaman"] = true, ["Uldaman (back)"] = true,
    ["Gnomeregan"] = true, ["Stratholme"] = true, ["Stratholme (back)"] = true, ["Scholomance"] = true,
    ["The Sunken Temple"] = true, ["Dire Maul East"] = true, ["Dire Maul North"] = true,
    ["Dire Maul West"] = true, ["The Black Morass"] = true,
}

local function Wing(token, label) return {{token, label}} end
local maraudon, gnomeregan = Pages("Maraudon", 1), Pages("Gnomeregan", 4)
local spire = Pages("BlackrockSpire", 7)

-- Where each portal comes out, in pixels on the inside page. That point is laid
-- on the painted portal, so zooming in carries straight through.
local doors = {
    ["The Deadmines"] = {120, 82}, ["Wailing Caverns"] = {562, 325},
    ["Maraudon (purple)"] = {442, 90}, ["Maraudon (orange)"] = {510, 202},
    ["Gnomeregan"] = {782, 72}, ["Gnomeregan (back)"] = {788, 380},
    ["Blackrock Depths"] = {418, 556}, ["Molten Core"] = {300, 238}, ["Blackwing Lair"] = {600, 558},
    ["Upper Blackrock Spire"] = {614, 302}, ["Lower Blackrock Spire"] = {614, 302},
    ["Graveyard"] = {850, 552}, ["Library"] = {132, 164}, ["Armory"] = {610, 636}, ["Cathedral"] = {622, 614},
    ["Uldaman"] = {685, 484}, ["Temple of Ahn'Qiraj"] = {522, 187}, ["Ruins of Ahn'Qiraj"] = {610, 74},
    ["The Black Morass"] = {591, 610}, ["Dire Maul North"] = {530, 373}, ["Dire Maul West"] = {442, 540},
    ["Dire Maul East"] = {962, 508}, ["Timbermaw Hold"] = {30, 350}, ["Windhorn Canyon"] = {312, 634},
}
Map.doors = doors

-- Dungeons without an entrance map sit on the world like cities, at their true
-- size. These share the outdoor coordinates, so the client's own bounds place
-- them: {x, y, width, height} in Eastern Kingdoms yards.
local karazhanUpper, naxxramas = {1378, 10887, 823, 549}, {2375, -3657, 1992, 1318}
local shared = {
    BlackrockMountain = {830.9, 7028.6, 584, 774.5},
    ZulGurub = {612, 11225, 2121, 1415}, Stratholme = {2640, -4164, 1185, 790},
    Naxxramas = naxxramas, Naxxramas2f = naxxramas,
    Karazhan = {1546, 10789, 619, 410}, UpperKarazhan = karazhanUpper, UpperKarazhan2f = karazhanUpper,
    KarazhanCrypt = {1303, 10916, 547, 392},
}
-- The rest have coordinates of their own: {width, height, door u, door v}. The
-- door is the exit trigger inside, laid over the entrance outdoors.
local sizes = {
    Ragefire = {739, 493, 0.61, 0.08}, ZulFarrak = {1383, 923, 0.57, 0.93},
    TheTempleOfAtalHakkar = {695, 463, 0.49, 0.10}, BlackFathomDeeps = {1222, 806, 0.30, 0.05},
    TheStockade = {378, 252, 0.50, 0.72}, OnyxiasLair = {521, 348, 0.34, 0.16},
    RazorfenDowns = {881, 589, 0.17, 0.15}, RazorfenKraul = {736, 491, 0.71, 0.84},
    Scholomance = {320, 213, 0.49, 0.02}, ShadowfangKeep = {381, 254, 0.67, 0.89},
    GilneasCity = {1250, 837, 0.85, 0.39}, CrescentGrove = {2643, 1751, 0.42, 0.17},
    HateforgeQuarry = {752, 510, 0.12, 0.56}, StormwindVault = {354, 235, 0.80, 0.39},
    EmeraldSanctum = {1273, 854, 0.77, 0.88}, DragonmawRetreat = {1634, 1073, 0.12, 0.46},
    StormwroughtRuins = {1980, 1350, 0.52, 0.15}, FrostmaneHollow = {1011, 653, 0.43, 0.10},
}
-- Eastern Kingdoms bounds before Map.Layout moves that continent.
local eastern = {x = -16000, y = -7466.600098, w = 35199.90039, h = 23466.6001}

local function Shared(token)
    local b = shared[token]
    if not b then return nil end
    local world = Data.worlds[0]
    local x, y = Map.Project(world, (b[1] - eastern.x) / eastern.w, (b[2] - eastern.y) / eastern.h)
    return {x = x, y = y, w = b[3] * world.w / eastern.w, h = b[4] * world.h / eastern.h}
end

local function CityRect(token, x, y, world)
    local rect = Shared(token)
    if rect then return rect end
    local b = sizes[token]
    if not b then return nil end
    local k = world == 0 and Data.worlds[0].w / eastern.w or 1
    return {x = x - b[3] * b[1] * k, y = y - b[4] * b[2] * k, w = b[1] * k, h = b[2] * k}
end

-- The minimap look has no entrance maps: every dungeon stands on the world at
-- its marker, showing its minimap picture. Floors that share one picture are
-- one page.
local entranceOf = {
    TheDeadmines = "The Deadmines", WailingCaverns = "Wailing Caverns", Maraudon = "Maraudon (purple)",
    Gnomeregan = "Gnomeregan", BlackrockDepths = "Blackrock Depths", MoltenCore = "Molten Core",
    BlackwingLair = "Blackwing Lair", BlackrockSpire = "Lower Blackrock Spire",
    ScarletMonastery = "Graveyard", ScarletMonastery2f = "Library", ScarletMonastery3f = "Armory",
    ScarletMonastery4f = "Cathedral", Uldaman = "Uldaman", AhnQiraj = "Temple of Ahn'Qiraj",
    RuinsofAhnQiraj = "Ruins of Ahn'Qiraj", Timbermaw = "Timbermaw Hold",
    WindhornCanyon = "Windhorn Canyon",
}

-- Maraudon's two ways in are known from the game's triggers: outside, the purple
-- one is at Desolace 30.5, 54.5 and the orange at 35.9, 64.6, 388 yards apart;
-- inside, their exits sit 303 yards apart. The picture is stretched to meet
-- both, with the middle of the two on the middle of the two.
local fits = {Maraudon = 1.28}
local midDoor = {Maraudon = {490, 151}}
local midAt = {Maraudon = {0.3322, 0.5954}}

-- The way into a picture, as pixels on its page.
local function Entrance(art, place)
    if art == "BlackMorass" then return Map.morassDoor end
    if place and doors[place.name] and string.find(art, "^DireMaul") then return doors[place.name] end
    if midDoor[art] then return midDoor[art] end
    return doors[entranceOf[art] or ""]
end

-- The way out on a dungeon's own page, in page pixels, for the dungeon window's portal.
-- Only the client's own triggers: a page with none gets no pin.
function Map.InstanceDoor(token, place)
    local exits = OpenMapOcto.dungeonExits
    if not exits then return nil end
    local door = place and exits[place.name]
    if door == nil then door = exits[token] end
    if door then return door[1], door[2] end
end

-- Every way out on a page: a dungeon entered from two sides shows both,
-- "Maraudon" and "Maraudon (orange)" alike.
function Map.InstanceDoors(token, place)
    local doors = {}
    local x, y = Map.InstanceDoor(token, place)
    if not x then return doors end
    table.insert(doors, {x, y})
    local stem = token .. "("
    for name, door in pairs(OpenMapOcto.dungeonExits) do
        local plain = string.gsub(name, " ", "")
        local same = name == token or string.sub(plain, 1, string.len(stem)) == stem
        if door and same and (door[1] ~= x or door[2] ~= y) then
            table.insert(doors, {door[1], door[2]})
        end
    end
    return doors
end

local function MiniPages(place, x, y, world)
    local pages, rects, seen, first = {}, {}, {}, 1
    for i, page in ipairs(place.pages) do
        local art = Map.MiniPage(page[1])
        if art then
            if not seen[art] then
                local box = Map.mini[art]
                local k = world == 0 and Data.worlds[0].w / eastern.w or 1
                local w, h = box[5] * k * (fits[art] or 1), box[6] * k * (fits[art] or 1)
                local rect = CityRect(art, x, y, world)
                local door = not rect and Entrance(art, place)
                if door then
                    -- The way in goes on the marker.
                    rect = {x = x - door[1] / Map.artWidth * w, y = y - door[2] / Map.artHeight * h, w = w, h = h}
                end
                if not rect then
                    -- The picture's middle goes on the marker.
                    rect = {x = x - (box[1] + box[3] / 2) / Map.artWidth * w,
                            y = y - (box[2] + box[4] / 2) / Map.artHeight * h, w = w, h = h}
                end
                insert(pages, {"Mini\\" .. art, page[2]})
                insert(rects, rect)
                seen[art] = len(pages)
            else
                local kept = pages[seen[art]]
                kept[2] = string.gsub(kept[2], " %d+$", "")
            end
            if i == place.first then first = seen[art] end
        end
    end
    if len(pages) == 0 then return false end
    -- A dungeon with floors gets all of them together, then one page each,
    -- lowest first.
    local all, areas, open = {}, {}, first
    local single = len(pages) == 1
    for i, page in ipairs(pages) do
        local name = string.sub(page[1], 6)
        local count = Map.miniFloors and Map.miniFloors[name] or 0
        local label = page[2]
        if count > 0 and single then label = "All" end
        insert(all, {page[1], label})
        insert(areas, rects[i])
        if i == first then open = len(all) end
        for floor = 1, count do
            local word = single and "Floor" or string.gsub(page[2], " %d+$", "")
            insert(all, {page[1] .. "_" .. floor, word .. " " .. floor})
            insert(areas, rects[i])
        end
    end
    -- Several separate pictures (wings, halls) also get an All page that lays
    -- them together; it is where the dungeon opens.
    if not single and len(pages) > 1 then
        local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
        for _, r in ipairs(areas) do
            x0, y0 = math.min(x0, r.x), math.min(y0, r.y)
            x1, y1 = math.max(x1, r.x + r.w), math.max(y1, r.y + r.h)
        end
        insert(all, 1, {"", "All", group = true})
        insert(areas, 1, {x = x0, y = y0, w = x1 - x0, h = y1 - y0})
        open = 1
    end
    place.pages, place.rects, place.first = all, areas, open
    place.rect, place.city = areas[open], true
    return true
end

local function Side(name)
    return string.find(name, "(back)", 1, true) or string.find(name, "(Horde)", 1, true)
        or string.find(name, "(orange)", 1, true)
end

-- Every dungeon and raid stands on the world at its marker; clicking the marker
-- opens its minimap picture there.
local built
local onGround = {ZulFarrak = true, ZulGurub = true, RuinsofAhnQiraj = true, GilneasCity = true}
local function Places()
    if built then return built end
    local places = {}
    built = places
    local zones = {}
    for _, area in pairs(Data.zones) do zones[area.name] = area end
    -- doors in caves stand on the game's own trigger
    local snapped, points = {}, {}
    for _, entry in ipairs(list) do
        local area = zones[entry[1]]
        if area then
            local x, y = Map.Project(area, entry[2], entry[3])
            snapped[entry] = {world = area.world, x = x, y = y}
            insert(points, snapped[entry])
        end
    end
    if Map.SnapPortals then Map.SnapPortals(points) end
    for _, entry in ipairs(list) do
        local area = zones[entry[1]]
        if area then
            local x, y = Map.Project(area, entry[2], entry[3])
            x, y = snapped[entry].x, snapped[entry].y
            local place = {x = x, y = y, world = area.world, name = entry[4], levels = entry[5], pages = entry[6], source = entry[6],
                           first = entry[7] or 1, raid = string.find(entry[5], "raid") ~= nil,
                           interior = entry[4] == "Blackrock Mountain",
                           major = majorNames[entry[4]] or string.find(entry[5], "raid") ~= nil,
                           rect = {x = x - 120, y = y - 80, w = 240, h = 160}, cache = {}}
            insert(places, place)
            -- A second door only marks the place.
            if not Side(entry[4]) then
                local ax, ay = x, y
                local at = midAt[place.pages[1][1]]
                if at then ax, ay = Map.Project(area, at[1], at[2]) end
                -- Zul'Farrak and Zul'Gurub are on the world's own minimap: their pictures are for the dungeon window only
                if onGround[place.pages[1][1]] or not MiniPages(place, ax, ay, area.world) then
                    -- The world's own minimap shows it: only note how far it reaches.
                    place.rect = CityRect(place.pages[1][1], x, y, area.world) or place.rect
                end
                if entry[4] == "Naxxramas" then place.late = 0.62 end
                if entry[4] == "Ragefire Chasm" then place.from = 800 end
            end
        end
    end
    return places
end
Map.DungeonPlaces = Places

-- Dungeon markers show at every zoom.
function Map.EntranceAlpha(scale)
    return Map.FadeFrom(20, scale)
end

local function Active() return true end

-- The dungeon whose picture is open: set by clicking its marker or portal, or
-- by being inside it.
local openPlace

local current, covered
local look = true -- only the minimap look exists
local chosen, buttons = {}, {}
-- Set while the pointer is on a floor button, or a floor is being stepped: the
-- open dungeon must not change just because the pointer is not over it.
local hovering, stepping

local function HideButtons(from)
    if from == 1 then hovering = nil end
    for i = from, len(buttons) do buttons[i]:Hide() end
end

function Map.ResetDungeon()
    current, covered, chosen, shownCount, openPlace = nil, nil, {}, 0, nil
    HideButtons(1)
end

local function Button(i, column, row, text, lit, click)
    local button = buttons[i]
    if not button then
        button = CreateFrame("Button", nil, Map.top, "UIPanelButtonTemplate")
        button:SetWidth(76)
        button:SetHeight(22)
        button:SetScript("OnEnter", function() hovering = true end)
        button:SetScript("OnLeave", function() hovering = nil end)
        buttons[i] = button
    end
    button:ClearAllPoints()
    button:SetPoint("BOTTOMLEFT", Map.canvas, "BOTTOMLEFT", 6 + column * 78, 6 + row * 24)
    button:SetFrameLevel(Map.top:GetFrameLevel() + 6)
    button:SetText(text)
    button:SetScript("OnClick", click)
    if lit then button:LockHighlight() else button:UnlockHighlight() end
    button:Show()
end

-- The row of dungeons sharing a spot, if any, and the floors above it.
local function ShowButtons(place, page, others, pick)
    local used, base = 0, 0
    for i, other in ipairs(others or {}) do
        used, base = used + 1, 1
        local index, unit = i, other.unit
        Button(used, i - 1, 0, other.name, unit == place, function() pick(index) end)
    end
    local count = len(place.pages)
    if count > 1 then
        for i = 1, count do
            used = used + 1
            local index = i
            Button(used, mod(i - 1, 8), base + floor((i - 1) / 8), place.pages[i][2], i == page, function()
                chosen[current] = index
                Map.Redraw()
            end)
        end
    end
    HideButtons(used + 1)
end

local function Within(rect, x, y)
    return x > rect.x and y > rect.y and x < rect.x + rect.w and y < rect.y + rect.h
end

-- Markers, labels and icons give way to a dungeon map that is showing.
local shownBoxes, shownCount = {}, 0
function Map.Covered(x, y)
    for i = 1, shownCount do
        if Within(shownBoxes[i], x, y) then return true end
    end
    return covered ~= nil and Within(covered, x, y)
end

-- A cave lying mostly under an open dungeon picture is left out, so the two
-- plans do not show through each other.
function Map.UnderDungeon(rect)
    for i = 1, shownCount do
        local box = shownBoxes[i]
        local w = math.min(rect.x + rect.w, box.x + box.w) - math.max(rect.x, box.x)
        local h = math.min(rect.y + rect.h, box.y + box.h) - math.max(rect.y, box.y)
        if w > 0 and h > 0 and w * h > 0.25 * rect.w * rect.h then return true end
    end
    return false
end

-- The minimap look shows every dungeon in view, ahead of the caves. A unit is
-- one dungeon on the world: its pages, the rectangle of each, and its box (the
-- part of the rectangle the picture fills).
-- Dungeon pictures start 20 wheel notches below the top zoom and are solid a
-- notch and a half later.
function Map.FadeFrom(notches, scale)
    local from = Map.NotchesFromMax(notches)
    if scale <= from then return 0 end
    return Map.Clamp(math.log(scale / from) / (1.5 * math.log(Map.notch)), 0, 1)
end

function Map.DungeonAlpha(scale)
    -- standing inside a dungeon, its picture shows at any zoom
    if Map.insideDungeon then return 1 end
    return Map.FadeFrom(20, scale)
end

local function Box(token, rect)
    local cut = Map.cuts[token] or {0, 0, Map.artWidth, Map.artHeight}
    return {x = rect.x + cut[1] / Map.artWidth * rect.w, y = rect.y + cut[2] / Map.artHeight * rect.h,
            w = cut[3] / Map.artWidth * rect.w, h = cut[4] / Map.artHeight * rect.h}
end

local function Unit(place, pages, rects, first)
    local boxes = {}
    for i, page in ipairs(pages) do
        if page.group then
            -- the union of the others' pictures
            local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
            for j, other in ipairs(pages) do
                if not other.group then
                    local b = Box(other[1], rects[j])
                    x0, y0 = math.min(x0, b.x), math.min(y0, b.y)
                    x1, y1 = math.max(x1, b.x + b.w), math.max(y1, b.y + b.h)
                end
            end
            boxes[i] = {x = x0, y = y0, w = x1 - x0, h = y1 - y0}
        else
            boxes[i] = Box(page[1], rects[i])
        end
    end
    return {place = place, pages = pages, rects = rects, boxes = boxes, first = first, cache = {}}
end

local function Art(unit)
    for _, page in ipairs(unit.pages) do
        if not page.group then return (string.gsub(string.sub(page[1], 6), "_%d+$", "")) end
    end
    return ""

end

-- Moves a dungeon's picture by so many yards, every floor together.
local function Shift(unit, dx, dy)
    for i, rect in ipairs(unit.rects) do
        -- Floors may share one rect table, so each page gets its own.
        unit.rects[i] = {x = rect.x + dx, y = rect.y + dy, w = rect.w, h = rect.h}
    end
    for i, page in ipairs(unit.pages) do
        if page.group then
            local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
            for j, other in ipairs(unit.pages) do
                if not other.group then
                    local b = Box(other[1], unit.rects[j])
                    x0, y0 = math.min(x0, b.x), math.min(y0, b.y)
                    x1, y1 = math.max(x1, b.x + b.w), math.max(y1, b.y + b.h)
                end
            end
            unit.boxes[i] = {x = x0, y = y0, w = x1 - x0, h = y1 - y0}
        else
            unit.boxes[i] = Box(page[1], unit.rects[i])
        end
    end
    unit.cache = {}
end

-- Where the user has dragged pictures to, in yards from their usual place.
local function Nudges()
    OpenMapOctoOptions = OpenMapOctoOptions or {}
    OpenMapOctoOptions.nudge = OpenMapOctoOptions.nudge or {}
    return OpenMapOctoOptions.nudge
end

local units
local function Units()
    if units then return units end
    units = {}
    for _, place in ipairs(Places()) do
        if place.rects then
            local rects = {}
            for i, rect in ipairs(place.rects) do rects[i] = rect end
            place.units = {Unit(place, place.pages, rects, place.first)}
            for _, unit in ipairs(place.units) do
                -- Naxxramas floats just south of its marker, clear of Stratholme.
                if place.name == "Naxxramas" then
                    Shift(unit, 0, place.y + 60 - unit.boxes[unit.first].y)
                end
                local moved = Nudges()[Art(unit)]
                if moved then Shift(unit, moved.x, moved.y) end
                insert(units, unit)
            end
        end
    end
    return units
end
Map.DungeonUnits = Units

-- Dungeons inside a city wait until they are wide on screen, with the view on
-- them, so the city stays visible.
local inCity = {["The Stockade"] = 450, ["Stormwind Vault"] = 450, ["Ragefire Chasm"] = 800}

local function Shows(unit, view)
    if unit.place == openPlace or unit.place.interior then return true end
    local from = inCity[unit.place.name]
    if not from then return true end
    local box = unit.boxes[chosen[unit] or unit.first]
    return Within(box, view.x, view.y) and box.w * view.scale >= from * 0.6
end

local function Shared2(a, b)
    local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
    local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
    if w <= 0 or h <= 0 then return 0 end
    return w * h / math.min(a.w * a.h, b.w * b.h)
end

local found, taken, drawn = {}, {}, {}

-- The dungeon pages showing, for their boss skulls.
local opened = {}
local function Opened(token, rect)
    -- the Black Morass skulls fit its minimap picture, not the painted page
    if not token or token == "BlackMorass" then return end
    insert(opened, {art = string.gsub(string.gsub(token, "^Mini\\", ""), "_%d+$", ""), rect = rect})
end

-- Returns the tiles of every dungeon picture showing, and their strength.
local function MiniInside(view, x, y, level)
    -- a dungeon shows whole once it is opened, at any zoom
    -- (the mountain's own plan, which has no marker, fades in with the zoom)
    local alpha = openPlace and 1 or Map.EntranceAlpha(view.scale)
    shownCount, covered = 0, nil
    Map.dimmed, Map.dim = nil, 1
    local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
    local count = 0
    if alpha > 0 then
        for _, unit in ipairs(Units()) do
            local box = unit.boxes[chosen[unit] or unit.first]
            if (unit.place == openPlace or unit.place.interior) and box.x < view.x + halfW and box.x + box.w > view.x - halfW
               and box.y < view.y + halfH and box.y + box.h > view.y - halfH and Shows(unit, view) then
                local dx, dy = view.x - box.x - box.w / 2, view.y - box.y - box.h / 2
                -- the mountain's own plan gives way to a dungeon opened over it
                unit.distance, unit.box = dx * dx + dy * dy + (unit.place.interior and 1e12 or 0), box
                count = count + 1
                found[count] = unit
            end
        end
    end
    for i = table.getn(found), count + 1, -1 do table.remove(found, i) end
    table.sort(found, function(a, b) return a.distance < b.distance end)
    -- Where two would lie on each other, the one nearer the middle shows.
    for i = table.getn(taken), 1, -1 do table.remove(taken, i) end
    for i = table.getn(drawn), 1, -1 do table.remove(drawn, i) end
    local under, still
    for _, unit in ipairs(found) do
        local free = true
        for _, other in ipairs(taken) do
            if Shared2(unit.box, other.box) > 0.1 then free = false break end
        end
        if free then
            insert(taken, unit)
            local page = chosen[unit] or unit.first
            local tiles = unit.cache[page]
            local group = unit.pages[page].group
            if not tiles then
                if group then
                    tiles = {}
                    for j, other in ipairs(unit.pages) do
                        if not other.group then
                            for _, tile in ipairs(Map.Page(unit.rects[j], other[1], level)) do insert(tiles, tile) end
                        end
                    end
                else
                    tiles = Map.Page(unit.rects[page], unit.pages[page][1], level)
                end
                unit.cache[page] = tiles
            end
            for _, tile in ipairs(tiles) do insert(drawn, tile) end
            if alpha >= 0.5 then
                if group then
                    for j, other in ipairs(unit.pages) do
                        if not other.group then Opened(other[1], unit.rects[j]) end
                    end
                else
                    Opened(unit.pages[page][1], unit.rects[page])
                end
                shownCount = shownCount + 1
                shownBoxes[shownCount] = unit.box
            end
            if not under and Within(unit.box, x, y) then under = unit end
            if unit == current then still = unit end
        end
    end
    -- The floor buttons stay with the last dungeon pointed at, so the pointer
    -- can travel to them.
    if not ((hovering or stepping) and still) then current = under or still end
    if current and shownCount > 0 then
        ShowButtons(current, chosen[current] or current.first)
    else
        HideButtons(1)
    end
    if table.getn(drawn) == 0 then return nil end
    return drawn, alpha
end

-- Alt-drag moves the picture under the pointer; Alt-right-click puts it back.
local function Pointed()
    if not look or shownCount == 0 then return nil end
    local x, y = Map.CursorWorld()
    for _, unit in ipairs(taken) do
        if Within(unit.box, x, y) then return unit end
    end
end

local held
function Map.GrabPicture()
    held = Pointed()
    return held ~= nil
end

function Map.MovePicture(dx, dy)
    if not held then return end
    Shift(held, dx, dy)
    local nudges, art = Nudges(), Art(held)
    local moved = nudges[art] or {x = 0, y = 0}
    nudges[art] = {x = moved.x + dx, y = moved.y + dy}
end

function Map.ResetPicture()
    local unit = Pointed()
    if not unit then return false end
    local nudges, art = Nudges(), Art(unit)
    if nudges[art] then
        Shift(unit, -nudges[art].x, -nudges[art].y)
        nudges[art] = nil
        Map.Redraw()
    end
    return true
end

function Map.StepFloor(delta)
    -- a leveled cave on the world map steps its own levels
    if Map.StepCaveLevel and Map.StepCaveLevel(delta) then return true end
    if look then
        if shownCount == 0 then return false end
        local x, y = Map.CursorWorld()
        for _, unit in ipairs(taken) do
            if Within(unit.box, x, y) then current = unit end
        end
        if not current then return false end
    elseif not (current and covered) then
        return false
    end
    local count = len(current.pages)
    if count < 2 then return false end
    local page = (chosen[current] or current.first) + (delta > 0 and 1 or -1)
    chosen[current] = Map.Clamp(page, 1, count)
    stepping = true
    Map.Redraw()
    stepping = nil
    return true
end

function Map.Inside(view, x, y, level)
    -- with the dungeon viewer (Instances.lua) nothing opens on the world
    if Map.dungeonViewer then return nil end
    for i = table.getn(opened), 1, -1 do table.remove(opened, i) end
    return MiniInside(view, x, y, level)
end

local pins = {}

-- Clicking a marker. On the minimap look a dungeon opens from its marker or
-- portal and closes the same way; a marker that only stands before an entrance
-- map takes the view to that map, where the portals are.
function Map.ClickPlace(place)
    if not place then return end
    if Map.dungeonViewer and Map.ClickInstance then
        -- Gilneas has no picture: the world map is its map.
        if Map.HasInstanceMap and not Map.HasInstanceMap(place) then
            if Map.GoTo and place.x then Map.GoTo(place.x, place.y, {w = 1500, h = 1000}) end
            return
        end
        Map.ClickInstance(place)
        return
    end
    if place.rects and place.units == nil then Units() end
    local unit = place.units and place.units[1]
    if unit then
        if openPlace == place then
            openPlace = nil
            Map.Redraw()
        else
            openPlace = place
            chosen[unit] = nil
            -- the camera stays where it is; the picture appears in place
            Map.Redraw()
        end
    elseif place.rect then
        if openPlace == place then
            openPlace = nil
            Map.Redraw()
        else
            openPlace = place
            Map.Redraw()
        end
    end
end

local function Pin(index)
    local pin = pins[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(18)
        pin:SetHeight(18)
        pin:EnableMouse(true)
        pin.on = false
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints(pin)
        pin:SetScript("OnEnter", function()
            local place = pin.place
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            GameTooltip:SetText(place.name)
            if place.raid then
                GameTooltip:AddLine("Raid", 1, 0.5, 0.25)
                GameTooltip:AddLine(string.gsub(place.levels, " ?raid", ""), 1, 1, 1)
            else
                GameTooltip:AddLine("Dungeon", 0.6, 0.8, 1)
                GameTooltip:AddLine("Level " .. place.levels, 1, 1, 1)
            end
            local bare = Map.dungeonViewer and Map.HasInstanceMap and not Map.HasInstanceMap(place)
            GameTooltip:AddLine(bare and "Click to zoom in" or (Map.dungeonViewer and "Click to open the dungeon map" or "Click to open or close"), 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pin:RegisterForClicks("LeftButtonUp")
        pin:SetScript("OnClick", function() Map.ClickPlace(pin.place) end)
        -- Dragging that starts on a marker still pans the map.
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pins[index] = pin
    end
    return pin
end

-- Red portals: where the battlegrounds are entered. Fractions of the zone's map
-- as Atlas-CFM marks them. {zone, u, v, name, levels, faction}
local PVP = OpenMapOcto.root .. "Icons\\pvp-portal"
local pvpList = {
    {"Ashenvale", 0.61, 0.83, "Warsong Gulch", "1-60", "Alliance"},
    {"The Barrens", 0.47, 0.08, "Warsong Gulch", "1-60", "Horde"},
    {"Arathi Highlands", 0.45, 0.46, "Arathi Basin", "20-60", "Alliance"},
    {"Arathi Highlands", 0.73, 0.29, "Arathi Basin", "20-60", "Horde"},
    {"Alterac Mountains", 0.39, 0.81, "Alterac Valley", "51-60", "Alliance"},
    {"Alterac Mountains", 0.638, 0.59, "Alterac Valley", "51-60", "Horde"},
}
local pvpPlaces, pvpPins = nil, {}

function Map.PvpPlaces()
    if pvpPlaces then return pvpPlaces end
    pvpPlaces = {}
    local zones = {}
    for _, area in pairs(Data.zones) do zones[area.name] = area end
    for _, entry in ipairs(pvpList) do
        local area = zones[entry[1]]
        if area then
            local x, y = Map.Project(area, entry[2], entry[3])
            insert(pvpPlaces, {x = x, y = y, world = area.world, name = entry[4],
                               levels = entry[5], faction = entry[6]})
        end
    end
    return pvpPlaces
end

local function PvpPin(index)
    local pin = pvpPins[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(18)
        pin:SetHeight(18)
        pin:EnableMouse(true)
        pin.on = false
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints(pin)
        pin.icon:SetTexture(PVP)
        pin:SetScript("OnEnter", function()
            local place = pin.place
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            GameTooltip:SetText(place.name, 1, 0.3, 0.25)
            GameTooltip:AddLine("Battleground entrance - " .. place.faction, 1, 1, 1)
            GameTooltip:AddLine("Level " .. place.levels, 1, 1, 1)
            GameTooltip:AddLine("Click to open the battleground map", 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pin:RegisterForClicks("LeftButtonUp")
        pin:SetScript("OnClick", function()
            if Map.OpenBattlegroundMap then Map.OpenBattlegroundMap(pin.place.name) end
        end)
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pvpPins[index] = pin
    end
    return pin
end

function Map.DrawPvpPortals(toScreen, view)
    local used = 0
    if not Map.Option or Map.Option("pvp") then
        for _, place in ipairs(Map.PvpPlaces()) do
            local x, y = toScreen(place.x, place.y)
            if x > 9 and x < view.w - 9 and y > 9 and y < view.h - 9 then
                used = used + 1
                local pin = PvpPin(used)
                pin.place = place
                pin:SetFrameLevel(Map.top:GetFrameLevel() + 6)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                if not pin.on then pin.on = true pin:Show() end
            end
        end
    end
    for i = used + 1, len(pvpPins) do
        if pvpPins[i].on then pvpPins[i].on = false pvpPins[i]:Hide() end
    end
end

-- Boss skulls. Zul'Gurub, Zul'Farrak and the Ruins of Ahn'Qiraj have no
-- picture: their bosses go straight on the world. (Gilneas City has none
-- either, and its inside does not match the outdoor city, so no skulls.)
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local skulls = {}

-- {x, y, width, height} in world yards. The Ruins use the client's own bounds;
-- Zul'Farrak was found by matching the instance's terrain against Tanaris.
local bare
local function Bare()
    if bare then return bare end
    bare = {{art = "ZulGurub", rect = Shared("ZulGurub")},
            {art = "RuinsofAhnQiraj", rect = {x = -3035, y = 8233, w = 2512, h = 1675}},
            {art = "ZulFarrak", rect = {x = 2108, y = 5948, w = 1383, h = 923}}}
    return bare
end

-- A dungeon with no picture of its own shows its bosses once it is opened.
local function BareOpen(page)
    local first = openPlace and openPlace.pages and openPlace.pages[1]
    return first ~= nil and first[1] == page.art
end

local function Skull(index)
    local pin = skulls[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(16)
        pin:SetHeight(16)
        pin.on = false
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints(pin)
        pin.icon:SetTexture(SKULL)
        pin:SetScript("OnEnter", function()
            Map.BossTooltip(pin, pin.bosses)
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        skulls[index] = pin
    end
    return pin
end

-- Bosses standing within a skull of each other share one.
local function DrawBosses(toScreen, view)
    local used, spots = 0, {}
    local function Page(art, rect)
        for _, boss in ipairs(Map.bosses and Map.bosses[art] or {}) do
            local x, y = toScreen(rect.x + boss[2] / Map.artWidth * rect.w,
                                  rect.y + boss[3] / Map.artHeight * rect.h)
            if x > 8 and x < view.w - 8 and y > 8 and y < view.h - 8 then
                local near
                for _, other in ipairs(spots) do
                    if abs(x - other.x) < 10 and abs(y - other.y) < 10 then near = other break end
                end
                if near then
                    insert(near.pin.bosses, boss)
                else
                    used = used + 1
                    local pin = Skull(used)
                    pin.bosses = {boss}
                    insert(spots, {x = x, y = y, pin = pin})
                    pin:SetFrameLevel(Map.top:GetFrameLevel() + 4)
                    pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                    if not pin.on then pin.on = true pin:Show() end
                end
            end
        end
    end
    if not Map.Option or Map.Option("bosses") then
        for _, page in ipairs(opened) do Page(page.art, page.rect) end
        if Map.Minimap and Map.Minimap() then
            for _, page in ipairs(Bare()) do
                if BareOpen(page) then Page(page.art, page.rect) end
            end
        end
    end
    for i = used + 1, len(skulls) do
        if skulls[i].on then skulls[i].on = false skulls[i]:Hide() end
    end
    if Map.PaintBossPin then
        for i = 1, used do Map.PaintBossPin(skulls[i]) end
    end
end
Map.skulls = skulls

-- The area names inside a dungeon, at the places Blizzard painted them.
local areaNames = {}
local function DrawAreas(toScreen, view)
    local used = 0
    local function Page(art, rect)
        for _, area in ipairs(Map.areas and Map.areas[art] or {}) do
            local x, y = toScreen(rect.x + area[2] / Map.artWidth * rect.w,
                                  rect.y + area[3] / Map.artHeight * rect.h)
            if x > -200 and x < view.w + 200 and y > 8 and y < view.h - 8 then
                used = used + 1
                local text = areaNames[used]
                if not text then
                    text = Map.words:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    text:SetTextColor(1, 0.93, 0.62)
                    text:SetShadowColor(0, 0, 0, 1)
                    text:SetShadowOffset(1, -1)
                    areaNames[used] = text
                end
                Map.PlaceText(text, area[1], x, y)
            end
        end
    end
    for _, page in ipairs(opened) do
        if page.rect.w * view.scale >= 450 then Page(page.art, page.rect) end
    end
    if Map.Minimap and Map.Minimap() then
        for _, page in ipairs(Bare()) do
            if BareOpen(page) then Page(page.art, page.rect) end
        end
    end
    for i = used + 1, len(areaNames) do Map.HideText(areaNames[i]) end
end
Map.areaNames = areaNames

-- Markers closer together than their size would hide each other; zooming in
-- separates them.
function Map.DrawDungeons(toScreen, view)
    DrawBosses(toScreen, view)
    DrawAreas(toScreen, view)
    Map.DrawPvpPortals(toScreen, view)
    local used, spots = 0, {}
    local mini = Map.Minimap and Map.Minimap()
    if mini then Map.DungeonUnits() end
        -- the major places claim their spots first
        local order = {}
        for _, place in ipairs(Places()) do if place.major then insert(order, place) end end
        for _, place in ipairs(Places()) do if not place.major then insert(order, place) end end
        for _, place in ipairs(order) do
            local x, y = toScreen(place.x, place.y)
            local wanted = not place.interior and (not Map.Option or Map.Option(place.raid and "raids" or "dungeons"))
            -- Markers stay over an open map; those on Blackrock's pictures
            -- only come with the pictures.
            if wanted and Active(place, view.scale) and x > 9 and x < view.w - 9 and y > 9 and y < view.h - 9 then
                local free = true
                for _, other in ipairs(spots) do
                    if abs(x - other.x) < 11 and abs(y - other.y) < 11 then free = false break end
                end
                if free then
                    insert(spots, {x = x, y = y})
                    used = used + 1
                    local pin = Pin(used)
                    pin.place = place
                    pin:SetFrameLevel(Map.top:GetFrameLevel() + 5)
                    local file = place.raid and RAID or ICON
                    if pin.file ~= file then pin.file = file pin.icon:SetTexture(file) end
                    pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                    if not pin.on then pin.on = true pin:Show() end
                end
            end
        end
    for i = used + 1, len(pins) do
        if pins[i].on then pins[i].on = false pins[i]:Hide() end
    end
    if Map.DrawCaveIcons then Map.DrawCaveIcons(toScreen, view, spots) end
end

-- Zul'Farrak's instance is the same ground as the outdoor ruins, and its map
-- covers the page drawn over them (see Bare), so the client's own map position
-- inside it lands on the world.
-- The page that a map position inside the instance is a fraction of, or nil.
function Map.InstanceArea()
    if not (GetRealZoneText and IsInInstance) then return nil end
    local inside = IsInInstance()
    if not (inside == true or inside == 1) then return nil end
    if string.lower(GetRealZoneText() or "") ~= "zul'farrak" then return nil end
    for _, page in ipairs(Bare()) do
        if page.art == "ZulFarrak" then return page.rect end
    end
end

function Map.InstancePlayer()
    if not (Map.InstanceArea() and GetPlayerMapPosition) then return nil end
    local u, v = GetPlayerMapPosition("player")
    if not (u and v and (u ~= 0 or v ~= 0)) and SetMapToCurrentZone then
        SetMapToCurrentZone()
        u, v = GetPlayerMapPosition("player")
    end
    if not (u and v and (u ~= 0 or v ~= 0)) then return nil end
    local rect = Map.InstanceArea()
    return {world = 1, x = rect.x + u * rect.w, y = rect.y + v * rect.h, zone = "Zul'Farrak"}
end

-- Inside a dungeon or raid the client gives no position, so the map opens on
-- that dungeon, filling the view. Returns x, y and the scale, or nil.
function Map.InstanceView(width, height)
    if Map.dungeonViewer then return nil end
    if not (IsInInstance and GetRealZoneText) then return nil end
    local inside, kind = IsInInstance()
    if not (inside == true or inside == 1) or kind == "pvp" or kind == "arena" then
        Map.insideDungeon = nil
        return nil
    end
    local zone = string.lower(GetRealZoneText() or "")
    if zone == "" then return nil end
    -- Scarlet Monastery's wings are four dungeons: the one you stand in
    if zone == "scarlet monastery" and Map.MonasteryWing then zone = Map.MonasteryWing() or zone end
    local found
    for _, place in ipairs(Places()) do
        local name = string.lower(place.name)
        if name == zone then found = place break end
        if not found and string.find(name, zone, 1, true) == 1 and not string.find(name, "(", 1, true) then
            found = place
        end
    end
    if Map.Minimap and Map.Minimap() then
        -- The Ruins are on the world's own minimap, by the Temple's marker.
        if zone == "ruins of ahn'qiraj" then
            for _, place in ipairs(Places()) do
                if place.name == "Ahn'Qiraj" then
                    local rect = {x = place.x - 700, y = place.y - 470, w = 1400, h = 940}
                    Map.insideDungeon = true
                    return place.x, place.y, Map.Fit(rect, width, height)
                end
            end
        end
        Units()
        local art, first
        if not found then
            -- The dungeons inside Blackrock Mountain are not on the list by name.
            local key = ({["blackrock depths"] = "BlackrockDepths", ["lower blackrock spire"] = "BlackrockSpire",
                          ["upper blackrock spire"] = "BlackrockSpire", ["molten core"] = "MoltenCore",
                          ["blackwing lair"] = "BlackwingLair"})[zone]
            if key then art = "Mini\\" .. key end
        end
        for _, unit in ipairs(Units()) do
            local name = string.lower(unit.place.name)
            if found and (name == string.lower(found.name) or string.find(name, string.lower(found.name), 1, true) == 1)
               and not string.find(found.name, "(", 1, true) then
                first = first or {unit, chosen[unit] or unit.first}
            end
            for i, page in ipairs(unit.pages) do
                if art and page[1] == art then first = first or {unit, i} end
            end
        end
        if not first and found then
            -- A dungeon whose portals carry the wings' names: the picture is the same.
            local art = found.pages and found.pages[found.first] and Map.MiniPage(found.pages[found.first][1])
            for _, unit in ipairs(Units()) do
                if art and not first and unit.pages[1][1] == "Mini\\" .. art then first = {unit, chosen[unit] or unit.first} end
            end
        end
        if first then
            local unit, page = first[1], first[2]
            chosen[unit], current, look = page, unit, true
            local box = unit.boxes[page]
            Map.insideDungeon = true
            openPlace = unit.place
            return box.x + box.w / 2, box.y + box.h / 2, Map.Fit(box, width, height)
        end
    end
    if not found then return nil end
    local rect = found.rect
    Map.insideDungeon = true
    openPlace = found
    return rect.x + rect.w / 2, rect.y + rect.h / 2, Map.Fit(rect, width, height)
end
