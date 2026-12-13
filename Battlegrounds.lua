-- Battleground maps: inside Alterac Valley, Warsong Gulch or Arathi Basin the
-- map key opens the ground drawn from the client's own minimap tiles, with you
-- and your group on it. Positions come from UnitPosition (world yards), the same
-- way the minimap does, so no map-art coordinates are needed.
local Map = OpenMapOcto
local TILE = 1600 / 3 -- yards along one terrain tile
local PIXELS = 256    -- one minimap tile picture

-- zone name -> {folder, first column, last column, first row, last row,
--               west edge, west far edge, north edge, north far edge}
-- (the tile grids the client holds; every cell of each is present; the last
-- four are the game's own map bounds, WorldMapArea.dbc, in yards, which put the
-- landmarks' map fractions on the ground)
local grounds = {
    ["Alterac Valley"] = {"PVPZone01", 30, 34, 29, 35, 1781.25, -2456.25, 1085.4167, -1739.5833},
    ["Warsong Gulch"] = {"PVPZone02", 29, 34, 29, 33, 2041.6667, 895.8333, 1627.0833, 862.5},
    ["Arathi Basin"] = {"PVPZone03", 27, 30, 27, 30, 1858.3333, 102.0833, 1508.3333, 337.5},
}
Map.battlegrounds = grounds

local frame, tiles, dots, current = nil, {}, {}, nil
local marked
local scale = 1

-- UnitPosition has two shapes: SuperWoW gives north, west; ClassicAPI west, north.
local function World(unit)
    if type(UnitPosition) ~= "function" then return nil end
    local ok, a, b, _, shape = pcall(UnitPosition, unit)
    if not ok or type(a) ~= "number" or type(b) ~= "number" then return nil end
    if shape ~= nil then return b, a end -- north, west
    return a, b
end

-- Pixels on the picture for a world spot; row grows south, column grows east.
local function Spot(north, west)
    local g = current
    local column, row = 32 - west / TILE, 32 - north / TILE
    return (column - g[2]) * PIXELS * scale, (row - g[4]) * PIXELS * scale
end

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "OpenMapOctoBattleground", UIParent)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                       edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                       tile = true, tileSize = 16, edgeSize = 16,
                       insets = {left = 4, right = 4, top = 4, bottom = 4}})
    frame:SetBackdropColor(0, 0.11, 0.16, 1)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() this:StartMoving() end)
    frame:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOP", frame, "TOP", 0, -10)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)
    frame.canvas = CreateFrame("Frame", nil, frame)
    frame.canvas:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -30)
    frame:Hide()
    tinsert(UISpecialFrames, "OpenMapOctoBattleground")
end

local function Dot(index)
    local dot = dots[index]
    if dot then return dot end
    dot = CreateFrame("Button", nil, frame.canvas)
    dot:SetFrameLevel(frame.canvas:GetFrameLevel() + 5)
    dot:SetWidth(14)
    dot:SetHeight(14)
    dot.icon = dot:CreateTexture(nil, "OVERLAY")
    dot.icon:SetAllPoints(dot)
    dot.icon:SetTexture("Interface\\Buttons\\WHITE8X8")
    dot:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(this.unitName or "?")
        GameTooltip:Show()
    end)
    dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dots[index] = dot
    return dot
end

-- A map fraction (the game's landmark and flag positions) to pixels here.
local function FromFraction(u, v)
    local g = current
    return Spot(g[8] - v * (g[8] - g[9]), g[6] - u * (g[6] - g[7]))
end

local marks, flags = {}, {}

local function Pin(list, index, size)
    local pin = list[index]
    if pin then return pin end
    pin = CreateFrame("Button", nil, frame.canvas)
    pin:SetFrameLevel(frame.canvas:GetFrameLevel() + 3)
    pin.texture = pin:CreateTexture(nil, "OVERLAY")
    pin.texture:SetAllPoints(pin)
    pin:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(this.title or "")
        if this.sub and this.sub ~= "" then GameTooltip:AddLine(this.sub, 1, 1, 1, 1) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    list[index] = pin
    return pin
end

local function POICoords(icon)
    if WorldMap_GetPOITextureCoords then return WorldMap_GetPOITextureCoords(icon) end
    local i = icon - 1
    local c, r = i - math.floor(i / 8) * 8, math.floor(i / 8)
    return c * 0.125, (c + 1) * 0.125, r * 0.125, (r + 1) * 0.125
end

-- Bases, towers, graveyards and mines, then the flags and their carriers.
local function Landmarks()
    local used = 0
    if GetNumMapLandmarks and GetMapLandmarkInfo then
        if SetMapToCurrentZone then pcall(SetMapToCurrentZone) end
        for i = 1, GetNumMapLandmarks() do
            local name, description, icon, u, v = GetMapLandmarkInfo(i)
            if name and icon and type(u) == "number" and type(v) == "number" and (u ~= 0 or v ~= 0) then
                local x, y = FromFraction(u, v)
                used = used + 1
                local pin = Pin(marks, used, 24)
                pin:SetWidth(24) pin:SetHeight(24)
                pin.texture:SetTexture("Interface\\Minimap\\POIIcons")
                pin.texture:SetTexCoord(POICoords(icon))
                pin.title, pin.sub = name, description
                pin:SetFrameLevel(frame.canvas:GetFrameLevel() + 3)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", frame.canvas, "TOPLEFT", x, -y)
                pin:Show()
            end
        end
    end
    for i = used + 1, table.getn(marks) do marks[i]:Hide() end
    local shown = 0
    if GetNumBattlefieldFlagPositions and GetBattlefieldFlagPosition then
        for i = 1, GetNumBattlefieldFlagPositions() do
            local u, v, token = GetBattlefieldFlagPosition(i)
            if type(u) == "number" and type(v) == "number" and token and (u ~= 0 or v ~= 0) then
                local x, y = FromFraction(u, v)
                shown = shown + 1
                local pin = Pin(flags, shown, 22)
                pin:SetWidth(24) pin:SetHeight(24)
                pin.texture:SetTexture("Interface\\WorldStateFrame\\" .. token)
                pin.texture:SetTexCoord(0, 1, 0, 1)
                pin.title = (string.find(token, "Alliance", 1, true) and "Alliance" or "Horde") .. " flag"
                pin.sub = nil
                pin:SetFrameLevel(frame.canvas:GetFrameLevel() + 6)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", frame.canvas, "TOPLEFT", x, -y)
                pin:Show()
            end
        end
    end
    for i = shown + 1, table.getn(flags) do flags[i]:Hide() end
end

local function Units()
    local list = {"player"}
    if GetNumRaidMembers and GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do table.insert(list, "raid" .. i) end
    else
        for i = 1, 4 do table.insert(list, "party" .. i) end
    end
    return list
end

local function Update()
    if not current then return end
    -- states change slowly: the landmarks are read once a second
    local now = GetTime and GetTime() or 0
    if not marked or now - marked >= 1 then
        marked = now
        pcall(Landmarks)
    end
    local used = 0
    for _, unit in ipairs(Units()) do
        if UnitExists(unit) and (unit == "player" or not UnitIsUnit(unit, "player")) then
            local north, west = World(unit)
            if north then
                local x, y = Spot(north, west)
                local grid = (current[3] - current[2] + 1) * PIXELS * scale
                local tall = (current[5] - current[4] + 1) * PIXELS * scale
                if x >= 0 and y >= 0 and x <= grid and y <= tall then
                    used = used + 1
                    local dot = Dot(used)
                    dot.unitName = UnitName(unit)
                    local _, class = UnitClass(unit)
                    local colour = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
                    if unit == "player" then
                        dot.icon:SetVertexColor(1, 1, 1)
                        dot:SetWidth(18) dot:SetHeight(18)
                    else
                        if colour then dot.icon:SetVertexColor(colour.r, colour.g, colour.b)
                        else dot.icon:SetVertexColor(0.6, 0.8, 1) end
                        dot:SetWidth(12) dot:SetHeight(12)
                    end
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER", frame.canvas, "TOPLEFT", x, -y)
                    dot:Show()
                end
            end
        end
    end
    for i = used + 1, table.getn(dots) do dots[i]:Hide() end
end

local function Open(zone)
    local g = grounds[zone]
    if not g then return false end
    Build()
    current = g
    local cols, rows = g[3] - g[2] + 1, g[5] - g[4] + 1
    scale = math.min(1002 / (cols * PIXELS), 668 / (rows * PIXELS))
    local w, h = cols * PIXELS * scale, rows * PIXELS * scale
    frame.canvas:SetWidth(w)
    frame.canvas:SetHeight(h)
    frame:SetWidth(w + 20)
    frame:SetHeight(h + 40)
    frame.title:SetText(zone)
    for column = g[2], g[3] do
        for row = g[4], g[5] do
            local key = g[1] .. column .. "_" .. row
            local tile = tiles[key]
            if not tile then
                tile = frame.canvas:CreateTexture(nil, "ARTWORK")
                tile:SetTexture("Textures\\Minimap\\" .. g[1] .. "\\map" .. column .. "_" .. row)
                tiles[key] = tile
            end
            tile:SetWidth(PIXELS * scale)
            tile:SetHeight(PIXELS * scale)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", frame.canvas, "TOPLEFT",
                          (column - g[2]) * PIXELS * scale, -(row - g[4]) * PIXELS * scale)
            tile:Show()
        end
    end
    for key, tile in pairs(tiles) do
        if string.sub(key, 1, string.len(g[1])) ~= g[1] then tile:Hide() end
    end
    frame.since = 0
    frame:SetScript("OnUpdate", function()
        frame.since = frame.since + arg1
        if frame.since > 0.1 then frame.since = 0 Update() end
    end)
    frame:Show()
    Update()
    return true
end

-- Toggles the battleground map. False when this ground is not one of the three
-- (the caller then opens the game's own map).
function Map.ToggleBattleground()
    if frame and frame:IsShown() then frame:Hide() return true end
    local zone = GetRealZoneText and GetRealZoneText() or ""
    if type(UnitPosition) ~= "function" then return false end
    return Open(zone)
end
