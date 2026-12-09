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
    {"Deadwind Pass", 0.45, 0.75, "Karazhan Crypt", "58-60", Pages("KarazhanCrypt", 1)},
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
    ["Uldaman"] = {290, 462}, ["Temple of Ahn'Qiraj"] = {522, 187}, ["Ruins of Ahn'Qiraj"] = {610, 74},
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

local places
local function Places()
    if places then return places end
    places = {}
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
    for _, entry in ipairs(portals) do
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
            -- A back door lying off the entrance map still opens on its own.
            if over and x > over.x and y > over.y and x < over.x + over.w and y < over.y + over.h then
                place.under = over
            elseif not (string.find(entry[4], "(back)", 1, true) or string.find(entry[4], "(Horde)", 1, true)) then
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

local current, covered
local chosen, buttons = {}, {}
-- Set while the pointer is on a floor button, or a floor is being stepped: the
-- open dungeon must not change just because the pointer is not over it.
local hovering, stepping

local function HideButtons(from)
    if from == 1 then hovering = nil end
    for i = from, len(buttons) do buttons[i]:Hide() end
end

function Map.ResetDungeon()
    current, covered, chosen = nil, nil, {}
    HideButtons(1)
end

local function ShowButtons(place, page)
    local count = len(place.pages)
    if count < 2 then HideButtons(1) return end
    for i = 1, count do
        local button = buttons[i]
        if not button then
            button = CreateFrame("Button", nil, Map.top, "UIPanelButtonTemplate")
            button:SetWidth(76)
            button:SetHeight(22)
            button:SetPoint("BOTTOMLEFT", Map.canvas, "BOTTOMLEFT",
                            6 + mod(i - 1, 8) * 78, 6 + floor((i - 1) / 8) * 24)
            button:SetScript("OnEnter", function() hovering = true end)
            button:SetScript("OnLeave", function() hovering = nil end)
            buttons[i] = button
        end
        local index = i
        button:SetFrameLevel(Map.top:GetFrameLevel() + 6)
        button:SetText(place.pages[i][2])
        button:SetScript("OnClick", function()
            chosen[current] = index
            Map.Redraw()
        end)
        if i == page then button:LockHighlight() else button:UnlockHighlight() end
        button:Show()
    end
    HideButtons(count + 1)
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
function Map.Covered(x, y)
    return covered ~= nil and Within(covered, x, y)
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

function Map.StepFloor(delta)
    if not (current and covered) then return false end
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
    local rect = current.city and Shared(token) or current.rect
    local tiles = current.cache[page]
    if not tiles then
        tiles = Map.Page(rect, token, level)
        current.cache[page] = tiles
    end
    -- Only the drawn plan hides what is under it, not the whole page.
    if alpha >= 0.5 then covered = table.getn(tiles) == 1 and tiles[1] or rect end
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

-- Markers closer together than their size would hide each other; zooming in
-- separates them.
function Map.DrawDungeons(toScreen, view)
    local used, spots = 0, {}
        for _, place in ipairs(Places()) do
            local x, y = toScreen(place.x, place.y)
            local wanted = not Map.Option or Map.Option(place.raid and "raids" or "dungeons")
            if wanted and Active(place, view.scale) and not Map.Covered(place.x, place.y) and x > 9 and x < view.w - 9 and y > 9 and y < view.h - 9 then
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
    if not found then return nil end
    local rect = found.rect
    return rect.x + rect.w / 2, rect.y + rect.h / 2, Map.Fit(rect, width, height)
end
