-- Battleground maps: inside Alterac Valley, Warsong Gulch or Arathi Basin the
-- map key opens the ground drawn from the client's own minimap tiles, in the
-- main map's window, with the same controls: wheel to zoom at the cursor, drag
-- to pan, Centre, the player's arrow, group members as class icons and your
-- corpse. Positions come from UnitPosition (world yards), the same way the
-- minimap does, so no map-art coordinates are needed.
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
}
Map.battlegrounds = grounds

local frame, tiles, dots, current = nil, {}, {}, nil
local marked
-- the view: centre in picture pixels of the 64 x 64 tile grid, and screen pixels per picture pixel
local view = {x = 0, y = 0, scale = 1, fit = 1, left = 0, right = 0, top = 0, bottom = 0}
local drag, animation, marker, turned
local center

-- UnitPosition has two shapes: SuperWoW gives north, west; ClassicAPI west, north.
local function World(unit)
    if type(UnitPosition) ~= "function" then return nil end
    local ok, a, b, _, shape = pcall(UnitPosition, unit)
    if not ok or type(a) ~= "number" or type(b) ~= "number" then return nil end
    if shape ~= nil then return b, a end -- north, west
    return a, b
end

-- Picture pixels on the whole grid for a world spot; row grows south, column east.
local function Absolute(north, west)
    return (32 - west / TILE) * PIXELS, (32 - north / TILE) * PIXELS
end

-- Window pixels for a world spot.
local function Spot(north, west)
    local x, y = Absolute(north, west)
    return (x - view.x) * view.scale + W / 2, (y - view.y) * view.scale + H / 2
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

-- The view stays inside the ground's bounds; fully zoomed out it is centred.
local function ClampView()
    local halfW, halfH = W / 2 / view.scale, H / 2 / view.scale
    local x0, x1 = view.left + halfW, view.right - halfW
    local y0, y1 = view.top + halfH, view.bottom - halfH
    if x0 > x1 then view.x = (view.left + view.right) / 2 else view.x = Clamp(view.x, x0, x1) end
    if y0 > y1 then view.y = (view.top + view.bottom) / 2 else view.y = Clamp(view.y, y0, y1) end
end

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = frame.window:GetEffectiveScale()
    return x / scale - frame.window:GetLeft(), frame.window:GetTop() - y / scale
end

-- Tiles are cut to the window by their texture coordinates, since a frame
-- does not clip what it holds.
local function Tiles()
    local g = current
    local size = PIXELS * view.scale
    for column = g[2], g[3] do
        for row = g[4], g[5] do
            local key = g[1] .. column .. "_" .. row
            local tile = tiles[key]
            if not tile then
                tile = frame.window:CreateTexture(nil, "ARTWORK")
                -- shipped with the addon (Terrain\BG), so no dependence on the client's md5 name table
                tile:SetTexture(Map.root .. "Terrain\\BG\\" .. g[1] .. "_" .. column .. "_" .. row)
                tiles[key] = tile
            end
            local x0 = (column * PIXELS - view.x) * view.scale + W / 2
            local y0 = (row * PIXELS - view.y) * view.scale + H / 2
            local left, top = math.max(x0, 0), math.max(y0, 0)
            local right, bottom = math.min(x0 + size, W), math.min(y0 + size, H)
            if right > left and bottom > top then
                tile:ClearAllPoints()
                tile:SetPoint("TOPLEFT", frame.window, "TOPLEFT", left, -top)
                tile:SetWidth(right - left)
                tile:SetHeight(bottom - top)
                tile:SetTexCoord((left - x0) / size, (right - x0) / size, (top - y0) / size, (bottom - y0) / size)
                tile:Show()
            else
                tile:Hide()
            end
        end
    end
    for key, tile in pairs(tiles) do
        if string.sub(key, 1, string.len(g[1])) ~= g[1] then tile:Hide() end
    end
end

local function Inside(x, y, margin)
    return x > margin and y > margin and x < W - margin and y < H - margin
end

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "OpenMapOctoBattleground", UIParent)
    frame:SetFrameStrata("DIALOG")
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetWidth(1024)
    frame:SetHeight(768)
    -- the same border art as the main map: three rows of four tiles around a
    -- 1002x668 window
    local corner = frame:CreateTexture(nil, "BACKGROUND")
    corner:SetTexture(0, 0, 0, 1)
    corner:SetPoint("TOPLEFT", frame, "TOPLEFT", 978, -2)
    corner:SetWidth(44)
    corner:SetHeight(21)
    for row, name in ipairs({"Top", "Middle", "Bottom"}) do
        for column = 1, 4 do
            local piece = frame:CreateTexture(nil, "BORDER")
            piece:SetTexture("Interface\\WorldMap\\UI-WorldMap-" .. name .. column)
            piece:SetWidth(256)
            piece:SetHeight(256)
            piece:SetPoint("TOPLEFT", frame, "TOPLEFT", (column - 1) * 256, -(row - 1) * 256)
        end
    end
    frame:EnableMouse(true)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOP", frame, "TOP", 0, -5)
    frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 17, 9)
    frame.status:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -17, 9)
    frame.status:SetJustifyH("LEFT")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 4)
    close:SetScript("OnClick", function() frame:Hide() end)
    center = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    center:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -110, -35)
    center:SetWidth(68)
    center:SetHeight(24)
    center:SetText("Centre")

    -- the window the ground is drawn in, as large as the main map's
    local window = CreateFrame("Frame", nil, frame)
    frame.window = window
    window:SetPoint("TOPLEFT", frame, "TOPLEFT", 11, -70)
    window:SetWidth(W)
    window:SetHeight(H)
    window:EnableMouse(true)
    window:EnableMouseWheel(true)
    window:RegisterForDrag("LeftButton")
    -- the sea the tiles lie on (their empty parts are see-through)
    local sea = window:CreateTexture(nil, "BACKGROUND")
    sea:SetAllPoints(window)
    local colour = Map.sea or {0, 0.11, 0.16}
    sea:SetTexture(colour[1], colour[2], colour[3], 1)

    local me = CreateFrame("Frame", nil, window)
    me:SetAllPoints(window)
    me:SetFrameLevel(window:GetFrameLevel() + 12)
    marker = me:CreateTexture(nil, "OVERLAY")
    marker:SetTexture("Interface\\Minimap\\MinimapArrow")
    marker:SetWidth(34)
    marker:SetHeight(34)
    marker:Hide()

    local function StartDrag()
        animation = nil
        local x, y = Cursor()
        drag = {x = x, y = y}
    end
    local function StopDrag() drag = nil end
    frame.StartDrag, frame.StopDrag = StartDrag, StopDrag
    window:SetScript("OnDragStart", StartDrag)
    window:SetScript("OnDragStop", StopDrag)
    window:SetScript("OnMouseWheel", function()
        local delta = arg1
        if not delta or delta == 0 then return end
        local target = animation and animation.target or view.scale
        local scale = Clamp(target * (1.28 ^ delta), view.fit, view.fit * 12)
        if scale == view.scale then animation = nil return end
        local x, y = Cursor()
        animation = {before = view.scale, target = scale, elapsed = 0, dx = x - W / 2, dy = y - H / 2}
    end)
    center:SetScript("OnClick", function()
        local north, west = World("player")
        if not north then return end
        local x, y = Absolute(north, west)
        animation = nil
        view.x, view.y = x, y
        view.scale = math.max(view.scale, view.fit * 2.5)
        ClampView()
    end)
    frame:Hide()
    table.insert(UISpecialFrames, "OpenMapOctoBattleground")
end

-- Anything laid on the window lets a drag through to pan the map.
local function Draggable(button)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function() frame.StartDrag() end)
    button:SetScript("OnDragStop", function() frame.StopDrag() end)
end

local function Dot(index)
    local dot = dots[index]
    if dot then return dot end
    dot = CreateFrame("Button", nil, frame.window)
    dot:SetFrameLevel(frame.window:GetFrameLevel() + 7)
    dot:SetWidth(16)
    dot:SetHeight(16)
    dot.icon = dot:CreateTexture(nil, "ARTWORK")
    dot.icon:SetAllPoints(dot)
    dot.icon:SetTexture(Map.root .. "Icons\\Class\\GREY")
    dot.icon:SetTexCoord(13 / 64, 47 / 64, 15 / 64, 49 / 64)
    dot.class = "GREY"
    dot:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        local first = true
        for _, other in ipairs(dots) do
            if other:IsShown() and math.abs(other.sx - this.sx) < 8 and math.abs(other.sy - this.sy) < 8 then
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
    end)
    dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Draggable(dot)
    dots[index] = dot
    return dot
end

-- A map fraction (the game's landmark and flag positions) to world yards.
local function FromFraction(u, v)
    local g = current
    return g[8] - v * (g[8] - g[9]), g[6] - u * (g[6] - g[7])
end

local marks, flags = {}, {}

local function Pin(list, index)
    local pin = list[index]
    if pin then return pin end
    pin = CreateFrame("Button", nil, frame.window)
    pin.texture = pin:CreateTexture(nil, "OVERLAY")
    pin.texture:SetAllPoints(pin)
    pin:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(this.title or "")
        if this.sub and this.sub ~= "" then GameTooltip:AddLine(this.sub, 1, 1, 1, 1) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Draggable(pin)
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
    local x, y = Spot(north, west)
    if not Inside(x, y, 8) then pin:Hide() return false end
    pin:SetWidth(size) pin:SetHeight(size)
    pin:SetFrameLevel(frame.window:GetFrameLevel() + level)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
    pin:Show()
    return true
end

-- Landmarks and flags are read once a second; every frame only moves them.
local data = {marks = {}, flags = {}, corpse = nil}

local function Read()
    data.marks, data.flags, data.corpse = {}, {}, nil
    if SetMapToCurrentZone then pcall(SetMapToCurrentZone) end
    if GetNumMapLandmarks and GetMapLandmarkInfo then
        for i = 1, GetNumMapLandmarks() do
            local name, description, icon, u, v = GetMapLandmarkInfo(i)
            if name and icon and type(u) == "number" and type(v) == "number" and (u ~= 0 or v ~= 0) then
                local north, west = FromFraction(u, v)
                table.insert(data.marks, {name = name, sub = description, icon = icon, north = north, west = west})
            end
        end
    end
    if GetNumBattlefieldFlagPositions and GetBattlefieldFlagPosition then
        for i = 1, GetNumBattlefieldFlagPositions() do
            local u, v, token = GetBattlefieldFlagPosition(i)
            if type(u) == "number" and type(v) == "number" and token and (u ~= 0 or v ~= 0) then
                local north, west = FromFraction(u, v)
                table.insert(data.flags, {token = token, north = north, west = west})
            end
        end
    end
    if GetCorpseMapPosition and UnitIsGhost and UnitIsGhost("player") then
        local u, v = GetCorpseMapPosition()
        if type(u) == "number" and type(v) == "number" and (u ~= 0 or v ~= 0) then
            local north, west = FromFraction(u, v)
            data.corpse = {north = north, west = west}
        end
    end
end

local function Landmarks()
    local used = 0
    for _, mark in ipairs(data.marks) do
        local pin = Pin(marks, used + 1)
        pin.texture:SetTexture("Interface\\Minimap\\POIIcons")
        pin.texture:SetTexCoord(POICoords(mark.icon))
        pin.title, pin.sub = mark.name, mark.sub
        if Place(pin, mark.north, mark.west, 3, 24) then used = used + 1 end
    end
    if data.corpse then
        local pin = Pin(marks, used + 1)
        -- the client's own corpse marker: the last icon of POIIcons' first row
        pin.texture:SetTexture("Interface\\Minimap\\POIIcons")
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

local function Units()
    local list = {}
    if GetNumRaidMembers and GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do table.insert(list, "raid" .. i) end
    else
        for i = 1, 4 do table.insert(list, "party" .. i) end
    end
    return list
end

local ClassFile = {DRUID = 1, HUNTER = 1, MAGE = 1, PALADIN = 1, PRIEST = 1,
    ROGUE = 1, SHAMAN = 1, WARLOCK = 1, WARRIOR = 1}

local function Turn()
    local facing = Map.Facing and Map.Facing() or 0
    if facing == turned then return end
    turned = facing
    local c, s = math.cos(facing) / 2, math.sin(facing) / 2
    marker:SetTexCoord(0.5 - c + s, 0.5 - s - c, 0.5 - c - s, 0.5 - s + c,
                       0.5 + c + s, 0.5 + s - c, 0.5 + c - s, 0.5 + s + c)
end

local function Group()
    local used = 0
    for _, unit in ipairs(Units()) do
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local north, west = World(unit)
            if north then
                local x, y = Spot(north, west)
                if Inside(x, y, 8) then
                    used = used + 1
                    local dot = Dot(used)
                    local _, class = UnitClass(unit)
                    dot.unitName, dot.classToken, dot.sx, dot.sy = UnitName(unit), class, x, y
                    local file = ClassFile[class or ""] and class or "GREY"
                    if dot.class ~= file then
                        dot.class = file
                        dot.icon:SetTexture(Map.root .. "Icons\\Class\\" .. file)
                    end
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
                    dot:Show()
                end
            end
        end
    end
    for i = used + 1, table.getn(dots) do dots[i]:Hide() end
end

local function Player()
    marker:Hide()
    local north, west = World("player")
    if not north then return end
    local x, y = Spot(north, west)
    if Inside(x, y, 12) then
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
        Turn()
        marker:Show()
    end
end

-- Moves everything laid on the window to the view.
local drawnX, drawnY, drawnScale
local function Draw()
    if view.x ~= drawnX or view.y ~= drawnY or view.scale ~= drawnScale then
        drawnX, drawnY, drawnScale = view.x, view.y, view.scale
        Tiles()
    end
    Landmarks()
    Group()
    Player()
end

local function Open(zone)
    local g = grounds[zone]
    if not g then return false end
    Build()
    current = g
    view.left, view.top = Absolute(g[8], g[6])
    view.right, view.bottom = Absolute(g[9], g[7])
    view.fit = math.min(W / (view.right - view.left), H / (view.bottom - view.top))
    view.scale = view.fit
    view.x, view.y = (view.left + view.right) / 2, (view.top + view.bottom) / 2
    -- every opening centres on you, as the main map does
    local north, west = World("player")
    if north then
        local x, y = Absolute(north, west)
        if x > view.left and x < view.right and y > view.top and y < view.bottom then
            view.x, view.y, view.scale = x, y, view.fit * 2.5
        end
    end
    ClampView()
    frame.title:SetText(zone)
    frame.status:SetText(zone .. "    ·    Scroll to zoom · Drag to pan")
    -- the border art cannot be resized by parts, so the whole window scales
    frame:SetScale(math.min(1, UIParent:GetWidth() * 0.96 / 1024, UIParent:GetHeight() * 0.96 / 768))
    drag, animation, turned, drawnX = nil, nil, nil, nil
    frame:SetScript("OnUpdate", function()
        local elapsed = arg1 or 0
        if drag then
            local x, y = Cursor()
            if x ~= drag.x or y ~= drag.y then
                view.x = view.x + (drag.x - x) / view.scale
                view.y = view.y + (drag.y - y) / view.scale
                drag.x, drag.y = x, y
                ClampView()
            end
        end
        if animation then
            animation.elapsed = animation.elapsed + elapsed
            local blend = math.min(animation.elapsed / 0.13, 1)
            local scale = animation.target
            if blend < 1 then
                scale = animation.before * (animation.target / animation.before) ^ (1 - (1 - blend) ^ 2)
            end
            local gain = 1 / view.scale - 1 / scale
            view.x = view.x + animation.dx * gain
            view.y = view.y + animation.dy * gain
            view.scale = scale
            ClampView()
            if blend >= 1 then animation = nil end
        end
        -- positions are cheap; the game's own landmark list is read once a second
        local now = GetTime and GetTime() or 0
        if not marked or now - marked >= 1 then
            marked = now
            pcall(Read)
        end
        Draw()
    end)
    frame:Show()
    pcall(Read)
    marked = GetTime and GetTime() or 0
    Draw()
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
