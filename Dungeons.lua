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

local direMaul = {
    {"DireMaul", "Overview"}, {"DireMaul2f", "West 1"}, {"DireMaul3f", "West 2"},
    {"DireMaul4f", "West 3"}, {"DireMaul5f", "East 1"}, {"DireMaul6f", "East 2"},
}
local blackrock = Join({
    {{"BlackrockDepths", "BRD 1"}, {"BlackrockDepths2f", "BRD 2"}},
    Pages("BlackrockSpire", 7, "BRS"), Named("MoltenCore", "Molten Core"), Pages("BlackwingLair", 4, "BWL"),
})
local ahnqiraj = {{"AhnQiraj", "Temple 1"}, {"AhnQiraj2f", "Temple 2"}, {"RuinsofAhnQiraj", "Ruins"}}
local karazhan = {{"Karazhan", "Lower"}, {"UpperKarazhan", "Upper 1"}, {"UpperKarazhan2f", "Upper 2"}}

-- Positions are fractions of the named zone's map, as marked by Atlas-CFM.
-- {zone, u, v, name, levels, pages, first page shown}
local list = {
    {"Ashenvale", 0.123, 0.128, "Blackfathom Deeps", "24-32", Pages("BlackFathomDeeps", 1)},
    {"Tanaris", 0.66, 0.49, "The Black Morass", "58-60", Pages("BlackMorass", 2)},
    {"Ashenvale", 0.51, 0.78, "The Crescent Grove", "32-38", Pages("CrescentGrove", 1)},
    {"Feralas", 0.648, 0.303, "Dire Maul East", "55-58", direMaul, 5},
    {"Feralas", 0.624, 0.249, "Dire Maul North", "57-60", direMaul, 1},
    {"Feralas", 0.604, 0.311, "Dire Maul West", "57-60", direMaul, 2},
    {"Desolace", 0.29, 0.629, "Maraudon", "46-55", Pages("Maraudon", 1)},
    {"Orgrimmar", 0.53, 0.486, "Ragefire Chasm", "13-18", Pages("Ragefire", 1)},
    {"The Barrens", 0.488, 0.919, "Razorfen Downs", "37-46", Pages("RazorfenDowns", 1)},
    {"The Barrens", 0.407, 0.873, "Razorfen Kraul", "29-38", Pages("RazorfenKraul", 1)},
    {"The Barrens", 0.462, 0.357, "Wailing Caverns", "17-24", Pages("WailingCaverns", 1)},
    {"Thousand Needles", 0.65, 0.46, "Windhorn Canyon", "26-30", Pages("WindhornCanyon", 1)},
    {"Tanaris", 0.389, 0.184, "Zul'Farrak", "44-54", Pages("ZulFarrak", 1)},
    {"Hyjal", 0.207, 0.592, "Emerald Sanctum", "60 raid", Pages("EmeraldSanctum", 1)},
    {"Dustwallow Marsh", 0.53, 0.76, "Onyxia's Lair", "60 raid", Pages("OnyxiasLair", 1)},
    {"Silithus", 0.29, 0.95, "Ahn'Qiraj", "60 raid", ahnqiraj},
    {"Azshara", 0.38, 0.33, "Timbermaw Hold", "60 raid", Pages("Timbermaw", 1)},

    {"Burning Steppes", 0.31, 0.31, "Blackrock Mountain", "52-60 and raids", blackrock},
    {"Westfall", 0.423, 0.726, "The Deadmines", "17-24", Pages("TheDeadmines", 1)},
    {"Gilneas", 0.30, 0.27, "Gilneas City", "43-49", Pages("GilneasCity", 1)},
    {"Dun Morogh", 0.23, 0.38, "Gnomeregan", "29-38", Pages("Gnomeregan", 4)},
    {"Dun Morogh", 0.66, 0.40, "Frostmane Hollow", "13-20", Pages("FrostmaneHollow", 1)},
    {"Searing Gorge", 0.95, 0.53, "Hateforge Quarry", "52-60", Pages("HateforgeQuarry", 1)},
    {"Deadwind Pass", 0.3915, 0.721, "Karazhan Crypt", "58-60", Pages("KarazhanCrypt", 1)},
    {"Deadwind Pass", 0.46, 0.70, "Karazhan", "58-60 raid", karazhan},
    {"Tirisfal Glades", 0.86, 0.31, "Scarlet Monastery", "26-45", Pages("ScarletMonastery", 4, "Wing")},
    {"Western Plaguelands", 0.69, 0.74, "Scholomance", "58-60", Pages("Scholomance", 4)},
    {"Silverpine Forest", 0.44, 0.67, "Shadowfang Keep", "22-30", Pages("ShadowfangKeep", 7)},
    {"Stormwind City", 0.51, 0.675, "The Stockade", "24-31", Pages("TheStockade", 1)},
    {"Stormwind City", 0.63, 0.58, "Stormwind Vault", "60", Pages("StormwindVault", 1)},
    {"Elwynn Forest", 0.29, 0.61, "Stormwind Vault (Horde)", "60", Pages("StormwindVault", 1)},
    {"Eastern Plaguelands", 0.31, 0.14, "Stratholme", "58-60", Pages("Stratholme", 1)},
    {"Eastern Plaguelands", 0.47, 0.24, "Stratholme (back)", "58-60", Pages("Stratholme", 1)},
    {"Swamp of Sorrows", 0.701, 0.55, "The Sunken Temple", "50-60", Pages("TheTempleOfAtalHakkar", 3)},
    {"Badlands", 0.429, 0.13, "Uldaman", "41-51", Pages("Uldaman", 1)},
    {"Badlands", 0.657, 0.438, "Uldaman (back)", "41-51", Pages("Uldaman", 1)},
    {"Wetlands", 0.67, 0.634, "Dragonmaw Retreat", "27-33", Pages("DragonmawRetreat", 1)},
    {"Balor", 0.57, 0.598, "Stormwrought Ruins", "35-41", Pages("StormwroughtRuins", 1)},
    {"Balor", 0.561, 0.846, "Stormwrought Ruins (back)", "35-41", Pages("StormwroughtRuins", 1)},
    {"Stranglethorn Vale", 0.542, 0.176, "Zul'Gurub", "60 raid", Pages("ZulGurub", 1)},
    {"Eastern Plaguelands", 0.40, 0.28, "Naxxramas", "60 raid", Pages("Naxxramas", 2)},
}
Map.dungeonList = list

-- Dungeons with an entrance map: outdoors the marker leads to that map, and the
-- markers on it sit on the painted portals.
local entrances = {
    ["The Deadmines"] = "deadminesentrance", ["Wailing Caverns"] = "wailingcavernsentrance",
    ["Maraudon"] = "maraudonentrance", ["Gnomeregan"] = "gnomereganentrance",
    ["Blackrock Mountain"] = "blackrockmountain", ["Scarlet Monastery"] = "scarletmonasteryentrance",
    ["Uldaman"] = "uldamanentrance", ["Uldaman (back)"] = "uldamanentrance",
    ["Ahn'Qiraj"] = "ahnqirajentrance", ["The Black Morass"] = "cavernsoftime",
    ["Dire Maul East"] = "diremaulentrance", ["Dire Maul North"] = "diremaulentrance",
    ["Dire Maul West"] = "diremaulentrance", ["Timbermaw Hold"] = "timbermawentrance",
    ["Windhorn Canyon"] = "windhorncanyonentrance",
}

local function Wing(token, label) return {{token, label}} end
local maraudon, gnomeregan = Pages("Maraudon", 1), Pages("Gnomeregan", 4)
local spire = Pages("BlackrockSpire", 7)

-- {entrance map, x, y on its 1002x668 page, name, levels, pages, first page}
local portals = {
    {"deadminesentrance", 250, 341, "The Deadmines", "17-24", Pages("TheDeadmines", 1)},
    {"wailingcavernsentrance", 549, 446, "Wailing Caverns", "17-24", Pages("WailingCaverns", 1)},
    {"maraudonentrance", 453, 138, "Maraudon (purple)", "46-55", maraudon},
    {"maraudonentrance", 721, 490, "Maraudon (orange)", "46-55", maraudon},
    {"gnomereganentrance", 426, 85, "Gnomeregan", "29-38", gnomeregan},
    {"gnomereganentrance", 295, 499, "Gnomeregan (back)", "29-38", gnomeregan},
    {"blackrockmountain", 280, 140, "Blackrock Depths", "52-60", Pages("BlackrockDepths", 2)},
    {"blackrockmountain", 383, 241, "Molten Core", "60 raid", Pages("MoltenCore", 1)},
    {"blackrockmountain", 641, 477, "Blackwing Lair", "60 raid", Pages("BlackwingLair", 4)},
    {"blackrockmountain", 791, 222, "Upper Blackrock Spire", "55-60 raid", spire},
    {"blackrockmountain", 818, 290, "Lower Blackrock Spire", "55-60", spire},
    {"scarletmonasteryentrance", 683, 141, "Graveyard", "26-36", Wing("ScarletMonastery", "Graveyard")},
    {"scarletmonasteryentrance", 791, 189, "Cathedral", "35-45", Wing("ScarletMonastery4f", "Cathedral")},
    {"scarletmonasteryentrance", 843, 295, "Armory", "32-42", Wing("ScarletMonastery3f", "Armory")},
    {"scarletmonasteryentrance", 794, 402, "Library", "29-39", Wing("ScarletMonastery2f", "Library")},
    {"uldamanentrance", 368, 188, "Uldaman", "41-51", Pages("Uldaman", 1)},
    {"ahnqirajentrance", 465, 50, "Temple of Ahn'Qiraj", "60 raid",
        {{"AhnQiraj", "Temple 1"}, {"AhnQiraj2f", "Temple 2"}}},
    {"ahnqirajentrance", 585, 93, "Ruins of Ahn'Qiraj", "60 raid", Pages("RuinsofAhnQiraj", 1)},
    {"cavernsoftime", 343, 569, "The Black Morass", "58-60", Pages("BlackMorass", 2)},
    {"diremaulentrance", 703, 91, "Dire Maul North", "57-60", direMaul, 1},
    {"diremaulentrance", 576, 298, "Dire Maul West", "57-60", direMaul, 2},
    {"diremaulentrance", 817, 271, "Dire Maul East", "55-58", direMaul, 5},
    {"timbermawentrance", 169, 290, "Timbermaw Hold", "60 raid", Pages("Timbermaw", 1)},
    {"windhorncanyonentrance", 687, 172, "Windhorn Canyon", "26-30", Pages("WindhornCanyon", 1)},
}
Map.portalList = portals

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
    ["The Black Morass"] = {591, 610}, ["Dire Maul North"] = {520, 374}, ["Dire Maul West"] = {936, 340},
    ["Dire Maul East"] = {68, 260}, ["Timbermaw Hold"] = {30, 350}, ["Windhorn Canyon"] = {312, 634},
}
Map.doors = doors

-- An entrance map counts as showing once it is half faded in.
local shownAt = 590

-- Dungeons without an entrance map sit on the world like cities, at their true
-- size. These share the outdoor coordinates, so the client's own bounds place
-- them: {x, y, width, height} in Eastern Kingdoms yards.
local karazhanUpper, naxxramas = {1378, 10887, 823, 549}, {2375, -3657, 1992, 1318}
local shared = {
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
    RuinsofAhnQiraj = "Ruins of Ahn'Qiraj", DireMaul = "Dire Maul North", Timbermaw = "Timbermaw Hold",
    WindhornCanyon = "Windhorn Canyon",
}

-- The way into a picture, as pixels on its page.
local function Entrance(art)
    if art == "BlackMorass" then return Map.morassDoor end
    return doors[entranceOf[art] or ""]
end

local function MiniPages(place, x, y, world)
    local pages, rects, seen, first = {}, {}, {}, 1
    for i, page in ipairs(place.pages) do
        local art = Map.MiniPage(page[1])
        if art then
            if not seen[art] then
                local box = Map.mini[art]
                local k = world == 0 and Data.worlds[0].w / eastern.w or 1
                local w, h = box[5] * k, box[6] * k
                local rect = CityRect(art, x, y, world)
                local door = not rect and Entrance(art)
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
    place.pages, place.rects, place.first = all, areas, open
    place.rect, place.city = areas[open], true
    return true
end

local function Side(name)
    return string.find(name, "(back)", 1, true) or string.find(name, "(Horde)", 1, true)
end

local built = {}
local function Places(painted)
    local mini = not painted and Map.Minimap and Map.Minimap() and true or false
    if built[mini] then return built[mini] end
    local places = {}
    built[mini] = places
    local zones = {}
    for _, area in pairs(Data.zones) do zones[area.name] = area end
    local function Add(x, y, size, entry)
        local place = {x = x, y = y, name = entry[4], levels = entry[5], pages = entry[6],
                       first = entry[7] or 1, raid = string.find(entry[5], "raid") ~= nil,
                       rect = {x = x - size / 2, y = y - size / 3, w = size, h = size * 2 / 3},
                       cache = {}}
        insert(places, place)
        return place
    end
    for _, entry in ipairs(mini and {} or portals) do
        local area = Data.zones[entry[1]]
        if area then
            local x, y = Map.Project(area, entry[2] / Map.artWidth, entry[3] / Map.artHeight)
            local size, door = area.w * 0.3, doors[entry[4]]
            local place = Add(x, y, size, entry)
            place.on = area
            if door then
                place.rect.x = x - door[1] / Map.artWidth * size
                place.rect.y = y - door[2] / Map.artHeight * size * 2 / 3
            end
        end
    end
    for _, entry in ipairs(list) do
        local area = zones[entry[1]]
        if area then
            local x, y = Map.Project(area, entry[2], entry[3])
            local place = Add(x, y, 240, entry)
            local over = Data.zones[entrances[entry[4]] or ""]
            if mini then
                -- A second door only marks the place.
                if not Side(entry[4]) and entry[4] ~= "Dire Maul East" and entry[4] ~= "Dire Maul West" then
                    if not MiniPages(place, x, y, area.world) then
                        -- The world's own minimap shows it: only note how far it reaches.
                        place.rect = CityRect(place.pages[1][1], x, y, area.world) or place.rect
                    end
                    if entry[4] == "Naxxramas" then place.late = 0.62 end
                    if entry[4] == "Ragefire Chasm" then place.from = 800 end
                end
            -- A back door lying off the entrance map still opens on its own.
            elseif over and x > over.x and y > over.y and x < over.x + over.w and y < over.y + over.h then
                place.under = over
            elseif not Side(entry[4]) then
                local rect = CityRect(place.pages[1][1], x, y, area.world)
                if rect then place.rect, place.city = rect, true end
                if entry[4] == "Naxxramas" then place.late = 0.62 end
                if entry[4] == "Ragefire Chasm" then place.from = 800 end
            end
        end
    end
    return places
end

local function Active(place, scale)
    if place.on then return place.on.w * scale >= shownAt end
    return not (place.under and place.under.w * scale >= shownAt)
end

local current, covered, look
local chosen, buttons = {}, {}
-- Set while the pointer is on a floor button, or a floor is being stepped: the
-- open dungeon must not change just because the pointer is not over it.
local hovering, stepping

local function HideButtons(from)
    if from == 1 then hovering = nil end
    for i = from, len(buttons) do buttons[i]:Hide() end
end

function Map.ResetDungeon()
    current, covered, chosen, shownCount = nil, nil, {}, 0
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

-- Every inside map starts to show when its page is 450 pixels wide and is
-- solid at 730, as Zul'Farrak's is, whatever the size of the entrance map.
local function Fade(place, view)
    return Map.Clamp((place.rect.w * view.scale - 450) / 280, 0, 1)
end

-- How large a dungeon on the world counts as, for when it appears.
local function Span(place, view)
    local pixels = place.rect.w * view.scale
    -- One inside a city waits for its own width, then fades in quickly.
    if place.from then return 450 + (pixels - place.from) * 280 / 150 end
    return pixels * (place.late or 1)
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

-- A dungeon reached through an entrance map: the one under the focus point
-- stays open while the focus is on its page; a new one opens near its portal.
local portal
local function Portal(view, x, y)
    if portal and not (Active(portal, view.scale) and Within(portal.rect, x, y)
                       and Fade(portal, view) > 0) then
        portal = nil
    end
    local best, nearest
    for _, place in ipairs(Places()) do
        if place.on then
            local dx, dy = x - place.x, y - place.y
            local distance = dx * dx + dy * dy
            local reach = place.rect.w * 0.35
            if distance < reach * reach and (not nearest or distance < nearest)
               and Active(place, view.scale) and Fade(place, view) > 0 then
                best, nearest = place, distance
            end
        end
    end
    -- While the page is still small a closer marker may take over.
    if best and (not portal or Fade(portal, view) < 1) then portal = best end
    return portal
end

-- A dungeon standing on the world appears like a city: by its size on screen.
-- Where several overlap, the one nearest the middle of the view shows.
local function City(view)
    local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
    local best, nearest
    for _, place in ipairs(Places()) do
        local rect = place.rect
        if place.city and (not place.from or Within(rect, view.x, view.y)) and rect.x < view.x + halfW and rect.x + rect.w > view.x - halfW
           and rect.y < view.y + halfH and rect.y + rect.h > view.y - halfH
           and Map.DetailAlpha(Span(place, view), false) > 0 then
            local dx, dy = view.x - rect.x - rect.w / 2, view.y - rect.y - rect.h / 2
            local distance = dx * dx + dy * dy
            if not nearest or distance < nearest then best, nearest = place, distance end
        end
    end
    return best
end

-- The minimap look shows every dungeon in view, ahead of the caves. A unit is
-- one dungeon on the world: its pages, the rectangle of each, and its box (the
-- part of the rectangle the picture fills).
function Map.DungeonAlpha(scale)
    return Map.Clamp((scale - 0.16) / 0.08, 0, 1)
end

local function Box(token, rect)
    local cut = Map.cuts[token]
    return {x = rect.x + cut[1] / Map.artWidth * rect.w, y = rect.y + cut[2] / Map.artHeight * rect.h,
            w = cut[3] / Map.artWidth * rect.w, h = cut[4] / Map.artHeight * rect.h}
end

local function Unit(place, pages, rects, first)
    local boxes = {}
    for i, page in ipairs(pages) do boxes[i] = Box(page[1], rects[i]) end
    return {place = place, pages = pages, rects = rects, boxes = boxes, first = first, cache = {}}
end

-- Blackrock Mountain holds four dungeons on one spot, so one shows at a time.
local mountainNames = {BlackrockDepths = "Depths", BlackrockSpire = "Spire", MoltenCore = "Molten Core",
                       BlackwingLair = "Blackwing"}
local mountain, picked = {}, 1

local function Art(unit)
    return (string.gsub(string.sub(unit.pages[1][1], 6), "_%d+$", ""))
end

local function Split(place)
    local order, split = {}, {}
    for i, page in ipairs(place.pages) do
        local art = string.gsub(string.sub(page[1], 6), "_%d+$", "")
        if not split[art] then
            split[art] = {pages = {}, rects = {}}
            insert(order, split[art])
        end
        local rect = place.rects[i]
        insert(split[art].pages, page)
        insert(split[art].rects, {x = rect.x, y = rect.y, w = rect.w, h = rect.h})
    end
    local units = {}
    for _, part in ipairs(order) do
        local unit = Unit(place, part.pages, part.rects, 1)
        insert(units, unit)
        insert(mountain, unit)
        unit.mountain = len(mountain)
    end
    return units
end

-- Moves a dungeon's picture by so many yards, every floor together.
local function Shift(unit, dx, dy)
    for i, rect in ipairs(unit.rects) do
        -- Floors may share one rect table, so each page gets its own.
        unit.rects[i] = {x = rect.x + dx, y = rect.y + dy, w = rect.w, h = rect.h}
        unit.boxes[i] = Box(unit.pages[i][1], unit.rects[i])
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
            if place.name == "Blackrock Mountain" then
                place.units = Split(place)
            else
                local rects = {}
                for i, rect in ipairs(place.rects) do rects[i] = rect end
                place.units = {Unit(place, place.pages, rects, place.first)}
            end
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
    if unit.mountain and unit.mountain ~= picked then return false end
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
    local alpha = Map.DungeonAlpha(view.scale)
    shownCount, covered = 0, nil
    Map.dimmed, Map.dim = nil, 1
    local halfW, halfH = view.w / 2 / view.scale, view.h / 2 / view.scale
    local count = 0
    if alpha > 0 then
        for _, unit in ipairs(Units()) do
            local box = unit.boxes[chosen[unit] or unit.first]
            if box.x < view.x + halfW and box.x + box.w > view.x - halfW
               and box.y < view.y + halfH and box.y + box.h > view.y - halfH and Shows(unit, view) then
                local dx, dy = view.x - box.x - box.w / 2, view.y - box.y - box.h / 2
                unit.distance, unit.box = dx * dx + dy * dy, box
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
            if not tiles then
                tiles = Map.Page(unit.rects[page], unit.pages[page][1], level)
                unit.cache[page] = tiles
            end
            for _, tile in ipairs(tiles) do insert(drawn, tile) end
            if alpha >= 0.5 then
                Opened(unit.pages[page][1], unit.rects[page])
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
    if not current then
        for _, unit in ipairs(taken) do
            if unit.mountain then current = unit end
        end
    end
    if current and shownCount > 0 then
        local others
        if current.mountain then
            others = {}
            for i, unit in ipairs(mountain) do others[i] = {unit = unit, name = mountainNames[Art(unit)] or Art(unit)} end
        end
        ShowButtons(current, chosen[current] or current.first, others, function(i)
            picked, current = i, mountain[i]
            local keep = hovering
            hovering, stepping = true, true
            Map.Redraw()
            hovering, stepping = keep, nil
        end)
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
    local alpha
    for i = table.getn(opened), 1, -1 do table.remove(opened, i) end
    local mini = Map.Minimap and Map.Minimap() and true or false
    if look ~= mini then look, current, portal, chosen, shownCount = mini, nil, nil, {}, 0 end
    if mini then return MiniInside(view, x, y, level) end
    if not ((hovering or stepping) and current) then
        current = Portal(view, x, y) or City(view)
    end
    if current then
        if current.on then
            alpha = Fade(current, view)
        else
            alpha = Map.DetailAlpha(Span(current, view), false)
        end
    end
    covered = nil
    -- The entrance map fades back as the inside map comes up over it.
    Map.dimmed, Map.dim = current and current.on, current and 1 - 0.7 * alpha
    if not current then
        HideButtons(1)
        return nil
    end
    local page = chosen[current] or current.first
    local token = current.pages[page][1]
    local rect = current.rects and current.rects[page] or current.city and Shared(token) or current.rect
    local tiles = current.cache[page]
    if not tiles then
        tiles = Map.Page(rect, token, level)
        current.cache[page] = tiles
    end
    -- Only the drawn plan hides what is under it, not the whole page.
    if alpha >= 0.5 then
        covered = table.getn(tiles) == 1 and tiles[1] or rect
        Opened(token, rect)
    end
    if covered and (not current.city or Within(rect, view.x, view.y)) then
        ShowButtons(current, page)
    else
        HideButtons(1)
    end
    return tiles, alpha
end

local pins = {}

local function Pin(index)
    local pin = pins[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(18)
        pin:SetHeight(18)
        pin.on = false
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints(pin)
        pin:SetScript("OnEnter", function()
            local place = pin.place
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            GameTooltip:SetText(place.name)
            GameTooltip:AddLine("Level " .. place.levels, 1, 1, 1)
            GameTooltip:AddLine("Scroll in to see inside", 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- Dragging that starts on a marker still pans the map.
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pins[index] = pin
    end
    return pin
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
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            for i, boss in ipairs(pin.bosses) do
                if i == 1 then GameTooltip:SetText(boss[1]) else GameTooltip:AddLine(boss[1], 1, 0.82, 0) end
                local level = boss[4] == "63" and "??" or boss[4]
                GameTooltip:AddLine("Level " .. level, 1, 1, 1)
            end
            GameTooltip:Show()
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
                if page.rect.w * view.scale >= 450 then Page(page.art, page.rect) end
            end
        end
    end
    for i = used + 1, len(skulls) do
        if skulls[i].on then skulls[i].on = false skulls[i]:Hide() end
    end
end
Map.skulls = skulls

-- Markers closer together than their size would hide each other; zooming in
-- separates them.
function Map.DrawDungeons(toScreen, view)
    DrawBosses(toScreen, view)
    local used, spots = 0, {}
    local mini = Map.Minimap and Map.Minimap()
    if mini then Map.DungeonUnits() end
        for _, place in ipairs(Places()) do
            local x, y = toScreen(place.x, place.y)
            local wanted = not Map.Option or Map.Option(place.raid and "raids" or "dungeons")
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
end

-- Inside a dungeon or raid the client gives no position, so the map opens on
-- that dungeon, filling the view. Returns x, y and the scale, or nil.
function Map.InstanceView(width, height)
    if not (IsInInstance and GetRealZoneText) then return nil end
    local inside, kind = IsInInstance()
    if not (inside == true or inside == 1) or kind == "pvp" or kind == "arena" then return nil end
    local zone = string.lower(GetRealZoneText() or "")
    if zone == "" then return nil end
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
                    return place.x, place.y, Map.Fit(rect, width, height)
                end
            end
        end
        Units()
        local art, first
        if not found then
            -- A raid inside a mountain is not on the list by name.
            for _, other in ipairs(Places(true)) do
                if string.lower(other.name) == zone then
                    art = "Mini\\" .. (Map.MiniPage(other.pages[other.first][1]) or "")
                end
            end
        end
        for _, unit in ipairs(Units()) do
            if unit.place == found then first = first or {unit, chosen[unit] or unit.first} end
            for i, page in ipairs(unit.pages) do
                if art and page[1] == art then first = first or {unit, i} end
            end
        end
        if first then
            local unit, page = first[1], first[2]
            chosen[unit], current, look = page, unit, true
            if unit.mountain then picked = unit.mountain end
            local box = unit.boxes[page]
            return box.x + box.w / 2, box.y + box.h / 2, Map.Fit(box, width, height)
        end
    end
    if not found then return nil end
    local rect = found.rect
    return rect.x + rect.w / 2, rect.y + rect.h / 2, Map.Fit(rect, width, height)
end
