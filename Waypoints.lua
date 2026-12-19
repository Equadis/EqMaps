-- Waypoints: /way, Ctrl-click on the map, an arrow that points the way with the
-- yards left, a mark on the minimap and one where you died.
--
-- A waypoint is a zone and a position on that zone's map, which is how people
-- write them. Everything measured from it is in world yards, from the zone's real
-- size in Data.lua, so a distance is right in a zone you have never walked and
-- works across zones. Saved account-wide in OpenMapOctoWaypoints.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, remove, len = table.insert, table.remove, table.getn
local floor, sqrt, atan2, mod, pi = math.floor, math.sqrt, math.atan2, math.mod, math.pi
local format, lower, find, gsub, sub = string.format, string.lower, string.find, string.gsub, string.sub

local ART = Map.root .. "Art\\Way\\"
local CORPSE = "Your corpse"
local defaults = {wayArrow = true, wayClear = true, wayCorpse = true, wayMinimap = true,
                  wayClick = true, wayYards = 10, waySize = 42, wayX = 0, wayY = 140}

local Way = {}
Map.Way = Way

local function Setting(key)
    local value
    if type(OpenMapOctoOptions) == "table" then value = OpenMapOctoOptions[key] end
    if value == nil then return defaults[key] end
    return value
end

local function Keep(key, value)
    if type(OpenMapOctoOptions) ~= "table" then OpenMapOctoOptions = {} end
    OpenMapOctoOptions[key] = value
end

local function Say(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Waypoint:|r " .. message) end
end

---------------------------------------------------------------------------
-- zones and positions
---------------------------------------------------------------------------

-- The zone tables move when the two continents are joined, so join them before
-- measuring anything. Doing it twice is harmless.
local function Zones()
    Map.Layout(Data)
    return Data.zones
end

local function Plain(name) return (gsub(lower(name), "[^%a%d]", "")) end

-- The zone key for a name as typed: the whole name, or the only one it starts.
function Way.Zone(name)
    local wanted = Plain(name or "")
    if wanted == "" then return nil end
    local partial, count = nil, 0
    for key, area in pairs(Zones()) do
        local full = Plain(area.name)
        if full == wanted or Plain(key) == wanted then return key end
        if find(full, wanted, 1, true) == 1 or find(full, "the" .. wanted, 1, true) == 1 then
            partial, count = key, count + 1
        end
    end
    if count == 1 then return partial end
    return nil
end

local function World(point)
    local area = Zones()[point.zone]
    if not area then return nil end
    return area.x + point.u * area.w, area.y + point.v * area.h, area.world
end

-- The last place the player was read. Nil indoors in a dungeon, where the
-- client gives no position; kept while the default map is open, which also
-- gives none.
local last
local function Player()
    Zones()
    local at = Map.ReadPlayer()
    -- (the dungeon door the map falls back on is not where you are)
    if at and not at.instance then
        last = at
        return at
    end
    if WorldMapFrame and WorldMapFrame:IsShown() then return last end
    return nil
end

-- Yards to a point, and how far east and south of the player it is. Nil on the
-- other continent. The eastern map is drawn slightly enlarged; undo that.
function Way.Offset(point, at)
    local x, y, world = World(point)
    if not (x and at) or world ~= at.world then return nil end
    local k = world == 0 and Map.eastScale or 1
    local east, south = (x - at.x) / k, (y - at.y) / k
    return sqrt(east * east + south * south), east, south
end

-- How far the arrow turns from straight ahead, in radians growing to the left,
-- as the client's own facing does.
function Way.Turn(east, south, facing)
    local turn = -atan2(east, -south) - (facing or 0)
    while turn < 0 do turn = turn + 2 * pi end
    while turn >= 2 * pi do turn = turn - 2 * pi end
    return turn
end

-- The arrow sheet is 9 by 12 cells of 56 by 42 pixels on a 512 square, the
-- first pointing up and the rest turning left.
function Way.Cell(turn)
    local cell = mod(floor(turn / (2 * pi) * 108 + 0.5), 108)
    local column, row = mod(cell, 9), floor(cell / 9)
    return column * 56 / 512, (column + 1) * 56 / 512, row * 42 / 512, (row + 1) * 42 / 512
end

local function Yards(distance)
    if distance < 10 then return format("%.1f yd", distance) end
    return format("%d yd", floor(distance + 0.5))
end

---------------------------------------------------------------------------
-- the list
---------------------------------------------------------------------------

local function Store()
    if type(OpenMapOctoWaypoints) ~= "table" then OpenMapOctoWaypoints = {} end
    if type(OpenMapOctoWaypoints.points) ~= "table" then OpenMapOctoWaypoints.points = {} end
    return OpenMapOctoWaypoints
end
Way.Store = Store

function Way.Active()
    for _, point in ipairs(Store().points) do
        if point.active then return point end
    end
    return nil
end

local arrow, dirty
local Apply

function Way.Select(chosen)
    for _, point in ipairs(Store().points) do
        point.active = point == chosen or nil
    end
    Apply()
end

-- u and v run 0 to 1 across the zone's map. Setting one points the arrow at it.
function Way.Add(zone, u, v, name)
    if not (Zones()[zone] and u and v) or u < 0 or u > 1 or v < 0 or v > 1 then return nil end
    local points = Store().points
    local point = {zone = zone, u = u, v = v, name = name ~= "" and name or nil}
    insert(points, point)
    Way.Select(point)
    return point
end

function Way.Clear()
    Store().points = {}
    Apply()
end

-- After one is reached or removed, the nearest left on this continent.
local function Nearest(at)
    local best, near
    for _, point in ipairs(Store().points) do
        local distance = Way.Offset(point, at)
        if distance and (not near or distance < near) then best, near = point, distance end
    end
    return best
end

-- Removing the one being followed moves the arrow to the next.
function Way.Remove(chosen)
    local points = Store().points
    for i = len(points), 1, -1 do
        if points[i] == chosen then remove(points, i) end
    end
    if chosen.active then Way.Select(Nearest(last)) else Apply() end
end

local function Describe(point)
    local area = Zones()[point.zone]
    return format("%s %.1f, %.1f%s", area and area.name or point.zone, point.u * 100, point.v * 100,
                  point.name and "  " .. point.name or "")
end

---------------------------------------------------------------------------
-- the minimap mark
---------------------------------------------------------------------------

-- Yards across the minimap at each zoom.
local outdoor = {[0] = 466.67, 400, 333.33, 266.67, 200, 133.33}
local indoor = {[0] = 300, 240, 180, 120, 80, 50}
local dot

local function MiniDot(east, south)
    if not (Minimap and Minimap.GetZoom and Setting("wayMinimap") and east) then
        if dot then dot:Hide() end
        return
    end
    if not dot then
        dot = CreateFrame("Frame", nil, Minimap)
        dot:SetWidth(16)
        dot:SetHeight(16)
        dot:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        local icon = dot:CreateTexture(nil, "OVERLAY")
        icon:SetAllPoints(dot)
        icon:SetTexture("Interface\\WorldMap\\WorldMapPartyIcon")
        icon:SetVertexColor(1, .82, 0)
    end
    local across = (Map.Mini and Map.Mini.module:MinimapIndoors() and indoor or outdoor)[Minimap:GetZoom() or 0]
    local width = Minimap:GetWidth()
    if not across or not width or width <= 0 then dot:Hide() return end
    local x, y = east * width / across, -south * width / across
    local k = Minimap.GetScale and Minimap:GetScale() or 1
    dot:SetWidth(16 / k)
    dot:SetHeight(16 / k)
    local rim, away = width / 2 - 8 / k, sqrt(x * x + y * y)
    if away > rim then x, y = x * rim / away, y * rim / away end
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", Minimap, "CENTER", x, y)
    dot:Show()
end

---------------------------------------------------------------------------
-- the arrow
---------------------------------------------------------------------------

local function Arrow()
    if arrow then return arrow end
    arrow = CreateFrame("Button", "OpenMapOctoArrow", UIParent)
    arrow:SetFrameStrata("HIGH")
    arrow:SetMovable(true)
    arrow:EnableMouse(true)
    if arrow.SetClampedToScreen then arrow:SetClampedToScreen(true) end
    arrow:RegisterForDrag("LeftButton")
    arrow:RegisterForClicks("RightButtonUp")
    arrow:SetScript("OnDragStart", function() arrow:StartMoving() end)
    arrow:SetScript("OnDragStop", function()
        arrow:StopMovingOrSizing()
        local x, y = arrow:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and cx then
            Keep("wayX", x - cx)
            Keep("wayY", y - cy)
        end
    end)
    arrow:SetScript("OnClick", function()
        local point = Way.Active()
        if point then Way.Remove(point) end
    end)
    arrow:SetScript("OnEnter", function()
        GameTooltip:SetOwner(arrow, "ANCHOR_RIGHT")
        local point = Way.Active()
        GameTooltip:SetText(point and point.name or "Waypoint", 1, .82, 0)
        if point then GameTooltip:AddLine(Describe(point), .8, .8, .8) end
        GameTooltip:AddLine("Drag to move. Right-click to remove.", .6, .6, .6)
        GameTooltip:Show()
    end)
    arrow:SetScript("OnLeave", function() GameTooltip:Hide() end)
    arrow.art = arrow:CreateTexture(nil, "ARTWORK")
    arrow.art:SetAllPoints(arrow)
    arrow.name = arrow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow.name:SetPoint("TOP", arrow, "BOTTOM", 0, -2)
    arrow.distance = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow.distance:SetPoint("TOP", arrow.name, "BOTTOM", 0, -1)
    arrow:Hide()
    return arrow
end

local function Sheet(file)
    if arrow.sheet ~= file then
        arrow.sheet = file
        arrow.art:SetTexture(ART .. file)
    end
end

-- Everything on screen, ten times a second while a waypoint is active.
function Way.Update(now)
    local point = Way.Active()
    local at = point and Player()
    local distance, east, south
    if at then distance, east, south = Way.Offset(point, at) end
    MiniDot(east, south)

    if not point or not at or not Setting("wayArrow") then
        if arrow then arrow:Hide() end
        if not (point and distance) then return end
    end

    local near = Setting("wayYards")
    local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
    -- Only a walk there counts: one set where you stand is kept until you leave
    -- and come back.
    if distance and distance > near then point.walk = true end
    if distance and distance <= near and point.walk and not dead and not point.corpse and Setting("wayClear") then
        Say("arrived at " .. (point.name or "your waypoint") .. ".")
        Way.Remove(point)
        return
    end
    if not Setting("wayArrow") then return end

    local frame = Arrow()
    frame.name:SetText(point.name or (Zones()[point.zone] or point).name or "Waypoint")
    if not distance then
        -- the other continent: no direction to give
        frame.art:Hide()
        frame.distance:SetText("on the other continent")
    elseif distance <= near + 5 then
        -- here: the second sheet's arrow bounces over the spot
        Sheet("arrow-up")
        local cell = mod(floor(now * 30), 55)
        local column, row = mod(cell, 9), floor(cell / 9)
        frame.art:SetTexCoord(column * 53 / 512, (column + 1) * 53 / 512, row * 70 / 512, (row + 1) * 70 / 512)
        frame.art:SetVertexColor(.2, 1, .2)
        frame.art:Show()
        frame.distance:SetText(Yards(distance))
    else
        local turn = Way.Turn(east, south, Map.Facing())
        Sheet("arrow")
        frame.art:SetTexCoord(Way.Cell(turn))
        -- green when ahead, through yellow, to red when behind
        local behind = (turn > pi and 2 * pi - turn or turn) / pi
        frame.art:SetVertexColor(math.min(1, behind * 2), math.min(1, 2 - behind * 2), .15)
        frame.art:Show()
        frame.distance:SetText(Yards(distance))
    end
    frame:Show()
end

Apply = function()
    dirty = true
    local point = Way.Active()
    if point and Setting("wayArrow") then
        local frame = Arrow()
        local size = Setting("waySize")
        frame:SetWidth(size)
        frame:SetHeight(size)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", Setting("wayX"), Setting("wayY"))
    end
    Way.Update(GetTime())
end
Way.Apply = Apply

---------------------------------------------------------------------------
-- the world map
---------------------------------------------------------------------------

local pins = {}
Map.wpPins = pins

local function Pin(index, pool, parent, tip)
    pool = pool or pins
    local pin = pool[index]
    if pin then return pin end
    pin = CreateFrame("Button", nil, parent or Map.top)
    pin:SetWidth(18)
    pin:SetHeight(18)
    pin.on = false
    pin.icon = pin:CreateTexture(nil, "OVERLAY")
    pin.icon:SetAllPoints(pin)
    pin.icon:SetTexture("Interface\\WorldMap\\WorldMapPartyIcon")
    pin:EnableMouse(true)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if not parent then
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
    end
    pin:SetScript("OnClick", function()
        if arg1 == "RightButton" then Way.Remove(pin.point) else Way.Select(pin.point) end
    end)
    pin:SetScript("OnEnter", function()
        local shown = tip and getglobal(tip) or GameTooltip
        shown:SetOwner(pin, "ANCHOR_RIGHT")
        shown:SetText(pin.point.name or "Waypoint", 1, .82, 0)
        shown:AddLine(Describe(pin.point), .8, .8, .8)
        local distance = Way.Offset(pin.point, last)
        if distance then shown:AddLine(Yards(distance), 1, 1, 1) end
        shown:AddLine("Click to follow, right-click to remove", .6, .6, .6)
        shown:Show()
    end)
    pin:SetScript("OnLeave", function() (tip and getglobal(tip) or GameTooltip):Hide() end)
    pool[index] = pin
    return pin
end

function Map.DrawWaypoints(toScreen, view)
    local used = 0
    for _, point in ipairs(Store().points) do
        local wx, wy = World(point)
        if wx and used < 64 then
            local x, y = toScreen(wx, wy)
            if x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8 then
                used = used + 1
                local pin = Pin(used)
                pin.point = point
                pin:SetFrameLevel(Map.top:GetFrameLevel() + 9)
                if point.active then pin.icon:SetVertexColor(1, .82, 0) else pin.icon:SetVertexColor(.6, .6, .6) end
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                if not pin.on then pin.on = true pin:Show() end
            end
        end
    end
    for i = used + 1, len(pins) do
        if pins[i].on then pins[i].on = false pins[i]:Hide() end
    end
end

-- Ctrl-click sets a waypoint under the cursor, in the smallest zone holding it.
function Map.CanvasClick()
    if not (Setting("wayClick") and IsControlKeyDown and IsControlKeyDown()) then return end
    local x, y = Map.CursorWorld()
    local best, key
    for token, area in pairs(Zones()) do
        if x >= area.x and x <= area.x + area.w and y >= area.y and y <= area.y + area.h
           and (not best or area.w < best.w) then
            best, key = area, token
        end
    end
    if best then Way.Add(key, (x - best.x) / best.w, (y - best.y) / best.h) end
end

---------------------------------------------------------------------------
-- the game's own world map
---------------------------------------------------------------------------

-- The same waypoints, on whichever zone map the game is showing. Continents and
-- the world view are not zones and get none.
local defaultPins = {}
Map.wpDefaultPins = defaultPins

local function ShownZone()
    local art = GetMapInfo and GetMapInfo()
    local key = art and lower(art)
    if key and Zones()[key] then return key end
    return nil
end

function Way.DrawDefault()
    local used = 0
    local key = ShownZone()
    if key then
        local w, h = WorldMapButton:GetWidth(), WorldMapButton:GetHeight()
        for _, point in ipairs(Store().points) do
            if point.zone == key and used < 64 then
                used = used + 1
                local pin = Pin(used, defaultPins, WorldMapButton, "WorldMapTooltip")
                pin.point = point
                pin:SetFrameLevel(WorldMapButton:GetFrameLevel() + 10)
                if point.active then pin.icon:SetVertexColor(1, .82, 0) else pin.icon:SetVertexColor(.6, .6, .6) end
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", WorldMapButton, "TOPLEFT", point.u * w, -point.v * h)
                pin:Show()
            end
        end
    end
    for i = used + 1, len(defaultPins) do defaultPins[i]:Hide() end
end

-- Ctrl-click there sets one, as on this addon's map. True when it did.
function Way.DefaultClick(mouseButton)
    if mouseButton == "RightButton" then return false end
    if not (Setting("wayClick") and IsControlKeyDown and IsControlKeyDown()) then return false end
    local key = ShownZone()
    if not key then return false end
    local x, y = GetCursorPosition()
    local scale = WorldMapButton:GetEffectiveScale()
    local u = (x / scale - WorldMapButton:GetLeft()) / WorldMapButton:GetWidth()
    local v = (WorldMapButton:GetTop() - y / scale) / WorldMapButton:GetHeight()
    if not Way.Add(key, u, v) then return false end
    Way.DrawDefault()
    return true
end

local hooked
function Way.HookDefault()
    if hooked or not (WorldMapButton and WorldMapButton_OnClick) then return end
    hooked = true
    local original = WorldMapButton_OnClick
    WorldMapButton_OnClick = function(mouseButton, button)
        if Way.DefaultClick(mouseButton or arg1) then return end
        return original(mouseButton, button)
    end
    -- the page can change under the pins at any time, and this only runs while it is open
    local follower, wait = CreateFrame("Frame", nil, WorldMapButton), 0
    follower:SetScript("OnUpdate", function()
        wait = wait - (arg1 or 0)
        if wait > 0 then return end
        wait = 0.1
        Way.DrawDefault()
    end)
end
Way.HookDefault()

---------------------------------------------------------------------------
-- /way
---------------------------------------------------------------------------

local help = {
    "/way 45 60 [name]  - in this zone",
    "/way Duskwood 45 60 [name]  - in any zone",
    "/way here [name]  - where you stand",
    "/way list, /way 2 (follow number 2), /way remove 2, /way clear",
    "/way arrow, /way size 60, /way yards 15 (arrival), /way reset (arrow position)",
}

local function List()
    local points = Store().points
    if len(points) == 0 then Say("none set. /way help") return end
    for i, point in ipairs(points) do
        local distance = Way.Offset(point, last)
        Say(i .. ". " .. Describe(point) .. (distance and "  (" .. Yards(distance) .. ")" or "")
            .. (point.active and "  <" or ""))
    end
end

function Way.Command(message)
    message = gsub(gsub(message or "", "^%s+", ""), "%s+$", "")
    local _, _, word, rest = find(message, "^(%S*)%s*(.*)$")
    word = lower(word or "")
    local at = Player()

    if word == "" or word == "list" then return List() end
    if word == "help" then
        for _, line in ipairs(help) do Say(line) end
        return
    end
    if word == "clear" then
        Way.Clear()
        return Say("all cleared.")
    end
    if word == "remove" then
        local point = Store().points[tonumber(rest) or 0] or rest == "" and Way.Active()
        if not point then return Say("no such waypoint. /way list shows the numbers.") end
        Way.Remove(point)
        return Say("removed " .. Describe(point))
    end
    if word == "arrow" then
        Keep("wayArrow", not Setting("wayArrow"))
        Apply()
        return Say("arrow " .. (Setting("wayArrow") and "on." or "off."))
    end
    if word == "size" or word == "yards" then
        local value, low = tonumber(rest), word == "size" and 20 or 3
        if not value or value < low or value > 128 then return Say("give a number from " .. low .. " to 128.") end
        Keep(word == "size" and "waySize" or "wayYards", value)
        Apply()
        return Say(word .. " set to " .. value .. ".")
    end
    if word == "reset" then
        Keep("wayX", nil)
        Keep("wayY", nil)
        Apply()
        return Say("arrow moved back.")
    end
    if word == "here" then
        local key = at and Way.Zone(at.zone)
        if not key then return Say("your position is not available here.") end
        local area = Zones()[key]
        local point = Way.Add(key, (at.x - area.x) / area.w, (at.y - area.y) / area.h, rest)
        return Say("set " .. (point and Describe(point) or "nothing"))
    end
    if rest == "" and tonumber(word) then
        local point = Store().points[tonumber(word)]
        if not point then return Say("no such waypoint. /way list shows the numbers.") end
        Way.Select(point)
        return Say("following " .. Describe(point))
    end

    -- Anything before the two numbers is a zone, anything after is a name.
    local _, _, zone, x, y, name = find(message, "^(.-)%s*(%d+%.?%d*)[%s,]+(%d+%.?%d*)%s*(.*)$")
    if not x then return Say("not a coordinate. /way help") end
    x, y = tonumber(x), tonumber(y)
    local key
    if zone ~= "" then
        key = Way.Zone(zone)
        if not key then return Say("no zone called '" .. zone .. "'.") end
    else
        key = at and Way.Zone(at.zone)
        if not key then return Say("your zone is unknown here. Name it: /way Duskwood 45 60") end
    end
    local point = Way.Add(key, x / 100, y / 100, name)
    if not point then return Say("coordinates run from 0 to 100.") end
    Say("set " .. Describe(point))
end

SLASH_OPENMAPOCTOWAY1, SLASH_OPENMAPOCTOWAY2, SLASH_OPENMAPOCTOWAY3 = "/way", "/waypoint", "/eqway"
SlashCmdList = SlashCmdList or {}
SlashCmdList.OPENMAPOCTOWAY = Way.Command

---------------------------------------------------------------------------
-- events
---------------------------------------------------------------------------

-- Waypoints set with Equadis' Classic Overhaul come across once.
function Way.Import()
    local store = Store()
    local legacy = (type(EqUIDB) == "table" and EqUIDB) or (type(EquadisClassicOverhaulDB) == "table" and EquadisClassicOverhaulDB) or nil
    local old = legacy and legacy.waypoints
    if store.imported or type(old) ~= "table" then return 0 end
    store.imported = true
    local count = 0
    for name, list in pairs(old) do
        local key = Way.Zone(name)
        for _, point in ipairs(key and list or {}) do
            if point.x and point.y and not point.corpse then
                insert(store.points, {zone = key, u = point.x, v = point.y, name = point.name})
                count = count + 1
            end
        end
    end
    if count > 0 then Say("brought across " .. count .. " from Classic Overhaul. /way list") end
    return count
end

local wantCorpse, deadline = false, 0

local function Corpses()
    local found = {}
    for _, point in ipairs(Store().points) do
        if point.corpse then insert(found, point) end
    end
    return found
end

local function MarkCorpse()
    local at = Player()
    local key = at and Way.Zone(at.zone)
    if not key then return false end
    for _, point in ipairs(Corpses()) do Way.Remove(point) end
    local area = Zones()[key]
    local point = Way.Add(key, (at.x - area.x) / area.w, (at.y - area.y) / area.h, CORPSE)
    if point then point.corpse = true end
    return point ~= nil
end

local function Revived()
    wantCorpse = false
    local found = Corpses()
    if len(found) == 0 then return end
    for _, point in ipairs(found) do Way.Remove(point) end
end

local watcher = CreateFrame("Frame")
for _, name in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do
    watcher:RegisterEvent(name)
end
watcher:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" then
        Way.HookDefault()
        Way.Import()
        Apply()
    elseif event == "PLAYER_DEAD" then
        if Setting("wayCorpse") and not MarkCorpse() then wantCorpse, deadline = true, GetTime() + 5 end
    elseif event == "PLAYER_UNGHOST" or not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then
        Revived()
    end
end)

local nextUpdate = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function()
    local now = GetTime()
    if wantCorpse and (MarkCorpse() or now > deadline) then wantCorpse = false end
    if now >= nextUpdate then
        nextUpdate = now + 0.05    -- smooth enough for the arrow to turn
        if Way.Active() or (arrow and arrow:IsShown()) or (dot and dot:IsShown()) then Way.Update(now) end
    end
    if dirty and OpenMapOctoFrame and OpenMapOctoFrame:IsShown() then
        dirty = false
        if Map.Redraw then Map.Redraw() end
    end
end)
