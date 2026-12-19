-- The minimap, copied from Equadis' Classic Overhaul: square map, zone and
-- clock bar, coordinates, moving and resizing, wheel zoom, the addon button
-- drawer, class icons for the group and thinning of stacked quest pins.
local Map = OpenMapOcto
local format = string.format

local M = {}
local OB = {modules = {map = M}, profile = {locked = true}}

local function Say(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100EqMaps:|r " .. msg) end
end

local defaults = {
    squareMinimap = true, squareBorder = 3, minimapBoxSize = 140, minimapWheel = true,
    minimapCollect = false, thinPins = true, pinSpacing = 12, replacePlayerIcons = true,
    playerIconSize = 13, minimapZoomButtons = true, minimapMail = true, minimapDayNight = true,
    minimapZoneBar = true, locationTimeArt = true, showLocation = true, showTime = true,
    minimapCoordinates = true, clockServer = true, clock24 = true,
}

function M:Config()
    if type(OpenMapOctoMinimap) ~= "table" then OpenMapOctoMinimap = {} end
    for key, value in pairs(defaults) do
        if OpenMapOctoMinimap[key] == nil then OpenMapOctoMinimap[key] = value end
    end
    return OpenMapOctoMinimap
end

local function Owns()
    return Minimap ~= nil and not (type(OpenMapOctoOptions) == "table" and OpenMapOctoOptions.minimap == false)
end

OB.borderEdges = {
    [2] = {edgeFile = Map.root .. "Art\\Minimap\\border", edgeSize = 8, outset = 1,
           insets = {left = 2, right = 2, top = 2, bottom = 2}},
    [3] = {edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, outset = 5},
    [4] = {edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 32, outset = 14,
           insets = {left = 11, right = 12, top = 12, bottom = 11}},
}

function OB.BorderEdge(index, width, height)
    local edge = OB.borderEdges[index]
    if not edge then return nil end
    local size, shortest = edge.edgeSize or 8, nil
    if type(width) == "number" and width > 0 then shortest = width end
    if type(height) == "number" and height > 0 and (not shortest or height < shortest) then shortest = height end
    if not shortest then return edge end
    local fits = math.max(1, math.floor(shortest / 2))
    if fits >= size then return edge end
    local out = {edgeFile = edge.edgeFile, edgeSize = fits}
    if edge.outset then out.outset = edge.outset * fits / size end
    return out
end

function OB.CVar(name)
    if type(GetCVar) ~= "function" or not name then return nil end
    local ok, value = pcall(GetCVar, name)
    if ok then return value end
end

function OB.Round(num)
    if num >= 0 then return math.floor(num + 0.5) end
    return -math.floor(-num + 0.5)
end

function OB.NewText(parent, layer, template)
    return parent:CreateFontString(nil, layer or "OVERLAY", template or "GameFontNormal")
end

function OB.ApplyFont(text, size, _, outline)
    if text and size and size > 0 then
        text:SetFont(STANDARD_TEXT_FONT, size, outline and "OUTLINE" or nil)
    end
end

function OB.OwnTooltip(owner, anchor, x, y)
    if not GameTooltip then return false end
    GameTooltip:SetOwner(owner, anchor, x, y)
    return true
end

function OB.PlayerMapIcon(class)
    if not class or class == "" then class = "GREY" end
    return Map.root .. "Icons\\Class\\" .. class
end

function OB.SetPlayerIconCoords(icon, ours)
    if not icon or not icon.SetTexCoord then return false end
    if ours then
        icon:SetTexCoord(13 / 64, 47 / 64, 15 / 64, 49 / 64)
    else
        icon:SetTexCoord(0, 1, 0, 1)
    end
    return true
end

function OB.UnitClassToken(unit)
    if not unit or not UnitClass then return nil end
    local _, token = UnitClass(unit)
    return token
end

function OB.RefreshPanel() end
function OB.RequireReload(reason) Say("type /reload to finish: " .. (reason or "")) end

local function RememberPoints(frame)
    local out = {}
    if not frame or not frame.GetPoint then return out end

    local count = 1
    if frame.GetNumPoints then count = frame:GetNumPoints() or 0 end

    for i = 1, count do
        local point, rel, relPoint, x, y = frame:GetPoint(i)
        if point then table.insert(out, { point, rel, relPoint, x, y }) end
    end

    return out
end
local function RestorePoints(frame, points)
    if not frame or not frame.SetPoint then return end
    frame:ClearAllPoints()

    for i = 1, table.getn(points or {}) do
        local p = points[i]
        frame:SetPoint(p[1], p[2], p[3], p[4] or 0, p[5] or 0)
    end
end
function M:SyncMapFurniture()
    local synced = 0

    local function reanchor(frame)
        if not frame or not frame.ecoAnchor then return end
        RestorePoints(frame, frame.ecoAnchor)
        synced = synced + 1
    end

    reanchor(self.mapResizeGrip)

    local handles = self.mapDragHandles
    if handles then
        for i = 1, table.getn(handles) do reanchor(handles[i]) end
    end

    return synced > 0
end
function M:SetMinimapMovable(on)
    local cluster = getglobal("MinimapCluster")
    if not cluster or not cluster.SetMovable then return false end

    if not on then
        cluster:SetScript("OnDragStart", nil)
        cluster:SetScript("OnDragStop", nil)

        cluster:SetMovable(true)
        self:StyleMinimapGrips(false)
        return true
    end

    cluster:SetMovable(true)
    cluster:EnableMouse(true)
    cluster:RegisterForDrag("LeftButton")

    cluster:SetScript("OnDragStart", function() this:StartMoving() end)

    cluster:SetScript("OnDragStop", function()
        this:StopMovingOrSizing()
        OB.modules.map:StoreMinimapPosition()
    end)

    if OB.MarkMovable then OB.MarkMovable(cluster, "Minimap") end

    self:StyleMinimapGrips(true)

    return true
end
function M:StoreMinimapPosition()
    local cluster = getglobal("MinimapCluster")
    if not cluster or not cluster.GetLeft or not cluster:GetLeft() then
        return false
    end

    local cfg = self:Config()
    local scale = cluster:GetScale() or 1
    if scale <= 0 then scale = 1 end

    cfg.minimapPosition = {
        x = OB.Round((cluster:GetLeft() + (cluster:GetWidth() / 2))
                - ((GetScreenWidth() / 2) / scale)),
        y = OB.Round((cluster:GetBottom() + (cluster:GetHeight() / 2))
                - ((GetScreenHeight() / 2) / scale)),
    }

    return true
end
function M:PlaceMinimap()
    local cfg = self:Config()
    local saved = cfg.minimapPosition

    if not saved then return false end

    local cluster = getglobal("MinimapCluster")
    if not cluster or not cluster.SetPoint then return false end

    cluster:ClearAllPoints()
    cluster:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)

    return true
end
function M:ResetMinimapPosition()
    self:Config().minimapPosition = nil

    self:Config().headerPosition = nil
    self:ApplyMinimapHeader()

    self:Config().coordPosition = nil
    self:RefreshMinimapCoords()

    if type(OB.RequireReload) == "function" then
        OB.RequireReload("the minimap position was reset")
    else
        Say("minimap position forgotten. Reload to put it back.")
    end

    return true
end
function M:ApplyHeaderMouse(unlocked)
    local locked

    if unlocked ~= nil then
        locked = not unlocked
    else
        locked = not (OB.profile and OB.profile.locked == false)
    end

    local holder = self.minimapHeader

    if holder then
        if holder.EnableMouse then holder:EnableMouse(not locked) end

        if holder.clock and holder.clock.EnableMouse then
            holder.clock:EnableMouse(not locked)
        end
    end

    local coords = self.minimapCoordFrame

    if coords and coords.EnableMouse then coords:EnableMouse(not locked) end

    return true
end
function M:ClockText()
    local cfg = self:Config()

    local hour, minute

    if cfg.clockServer and type(GetGameTime) == "function" then
        hour, minute = GetGameTime()
    end

    if not hour then
        local now = date("*t")
        if not now then return "" end
        hour, minute = now.hour, now.min
    end

    hour = tonumber(hour) or 0
    minute = tonumber(minute) or 0

    if cfg.clock24 then return format("%d:%02d", hour, minute) end

    local suffix = hour >= 12 and "pm" or "am"
    local shown = hour
    if shown == 0 then shown = 12 elseif shown > 12 then shown = shown - 12 end

    return format("%d:%02d%s", shown, minute, suffix)
end
local GROUPLESS_BLIP = Map.root .. "Art\\Minimap\\blip-nogroup"
local CLIENT_BLIP = "Interface\\Minimap\\ObjectIcons"
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"
local SQUARE_POINT = { "CENTER", "MinimapCluster", "TOP", 9, -98 }
function M:RememberMinimap()
    if self.minimapOriginal then return self.minimapOriginal end

    local map = getglobal("Minimap")
    if not map then return nil end

    local snap = {}

    local ring = getglobal("MinimapBorder")
    if ring and ring.GetTexture then snap.ring = ring:GetTexture() end

    if map.GetPoint then
        local point, relative, relativePoint, x, y = map:GetPoint()

        if point then
            snap.point = { point,
                    (relative and relative.GetName and relative:GetName())
                            or "MinimapCluster",
                    relativePoint, x, y }
        end
    end

    self.minimapOriginal = snap
    return snap
end
function M:MinimapBorderFrame()
    if self.minimapBorder then return self.minimapBorder end

    local map = getglobal("Minimap")
    if not map or not CreateFrame then return nil end

    local frame = CreateFrame("Frame", "EqMapsMinimapBorder", map)

    if frame.SetFrameStrata then frame:SetFrameStrata("BACKGROUND") end
    if frame.SetFrameLevel then frame:SetFrameLevel(1) end

    frame:SetPoint("TOPLEFT", map, "TOPLEFT", -3, 3)
    frame:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 3, -3)

    self.minimapBorder = frame
    return frame
end
-- The shape other addons ask for before they place a button round the minimap.
local foreignShape = GetMinimapShape
function GetMinimapShape()
    if M.minimapSquare then return "SQUARE" end
    return foreignShape and foreignShape() or "ROUND"
end

-- Questie-Octo places its button when it loads, before the shape is known.
local function ShapeChanged(square)
    M.minimapSquare = square
    local button = QuestieOcto and QuestieOcto.MinimapButton
    if button and button.button then
        button:UpdatePosition(QuestieOctoGlobalDB and QuestieOctoGlobalDB.minimapButton
                and QuestieOctoGlobalDB.minimapButton.position)
    end
end

-- The shape other addons ask for before they place a button round the minimap.
local foreignShape = GetMinimapShape
function GetMinimapShape()
    if M.minimapSquare then return "SQUARE" end
    return foreignShape and foreignShape() or "ROUND"
end

-- Questie-Octo places its button when it loads, before the shape is known.
local function ShapeChanged(square)
    M.minimapSquare = square
    local button = QuestieOcto and QuestieOcto.MinimapButton
    if button and button.button then
        button:UpdatePosition(QuestieOctoGlobalDB and QuestieOctoGlobalDB.minimapButton
                and QuestieOctoGlobalDB.minimapButton.position)
    end
end

function M:StyleMinimapShape()
    local map = getglobal("Minimap")
    if not map then return false end

    local cfg = self:Config()
    local square = Owns() and cfg.squareMinimap and true or false

    self:RememberMinimap()
    ShapeChanged(square)

    local ring = getglobal("MinimapBorder")
    local border = self:MinimapBorderFrame()

    if not square then
        if map.SetMaskTexture then map:SetMaskTexture(ROUND_MASK) end

        local snap = self.minimapOriginal or {}

        if ring then
            if snap.ring and ring.SetTexture then ring:SetTexture(snap.ring) end
            if ring.Show then ring:Show() end
        end

        if snap.point and map.SetPoint then
            local k = self:MinimapZoomFactor()
            map:ClearAllPoints()
            map:SetPoint(snap.point[1], getglobal(snap.point[2]) or UIParent,
                    snap.point[3], (snap.point[4] or 0) / k,
                    (snap.point[5] or 0) / k)
        end

        if border then border:Hide() end
        return false
    end

    if map.SetMaskTexture then map:SetMaskTexture(SQUARE_MASK) end

    if ring then
        if ring.SetTexture then ring:SetTexture(nil) end
        if ring.Hide then ring:Hide() end
    end

    local snap = self.minimapOriginal or {}

    if map.SetPoint and snap.point then
        map:ClearAllPoints()
        local k = self:MinimapZoomFactor()
        map:SetPoint(SQUARE_POINT[1], getglobal(SQUARE_POINT[2]) or UIParent,
                SQUARE_POINT[3], SQUARE_POINT[4] / k, SQUARE_POINT[5] / k)
    end

    if border then

        local edge = OB.BorderEdge(tonumber(cfg.squareBorder) or 3,
                border.GetWidth and border:GetWidth() or nil,
                border.GetHeight and border:GetHeight() or nil)

        border:SetBackdrop(edge)

        if edge then
            border:SetBackdropBorderColor(0.9, 0.8, 0.5, 1)
            border:Show()
        else
            border:Hide()
        end
    end

    return true
end
local CLIENT_MINIMAP = {
    ["MinimapZoomIn"] = true, ["MinimapZoomOut"] = true,
    ["MiniMapMailFrame"] = true, ["GameTimeFrame"] = true,
    ["MiniMapTracking"] = true, ["MiniMapTrackingFrame"] = true,
    ["MiniMapTrackingButton"] = true, ["MinimapBackdrop"] = true,
    ["MinimapZoneTextButton"] = true, ["MinimapToggleButton"] = true,
    ["MiniMapWorldMapButton"] = true, ["Minimap"] = true,
    ["MiniMapBattlefieldFrame"] = true, ["MiniMapMeetingStoneFrame"] = true,
    ["MiniMapLFGFrame"] = true, ["MinimapPing"] = true,
    ["MinimapNorthTag"] = true, ["MiniMapVoiceChatFrame"] = true,
    ["MiniMapInstanceDifficulty"] = true, ["MinimapCluster"] = true,
    ["MinimapBackdrop"] = true,

}
function M:RememberMinimapFurniture()
    if self.minimapFurnitureOriginal then return end

    self.minimapFurnitureOriginal = {}
    local names = { "GameTimeFrame", "MinimapToggleButton", "MinimapZoomIn",
                    "MinimapZoomOut", "MiniMapTracking", "MiniMapTrackingFrame",
                    "MiniMapMailFrame", "MiniMapBattlefieldFrame", "MiniMapLFGFrame" }

    for i = 1, table.getn(names) do
        local frame = getglobal(names[i])
        if frame and frame.GetPoint then
            self.minimapFurnitureOriginal[names[i]] = RememberPoints(frame)

            if frame.GetScale then
                self.minimapFurnitureScale = self.minimapFurnitureScale or {}
                self.minimapFurnitureScale[names[i]] = frame:GetScale() or 1
            end
        end
    end
end
function M:RestoreMinimapFurniture()
    if not self.minimapFurnitureOriginal then return false end

    for name, points in pairs(self.minimapFurnitureOriginal) do
        local frame = getglobal(name)

        if frame then
            RestorePoints(frame, points)

            local scale = self.minimapFurnitureScale
                    and self.minimapFurnitureScale[name]
            if scale and frame.SetScale then frame:SetScale(scale) end
        end
    end

    return true
end
function M:StyleMinimapFurniturePositions()
    local map = getglobal("Minimap")
    if not map then return false end

    self:RememberMinimapFurniture()

    local cfg = self:Config()
    local size = tonumber(cfg.minimapBoxSize) or 140
    local furnitureNeedsRail = cfg.squareMinimap or math.abs(size - 140) > 0.1

    if not Owns() or not furnitureNeedsRail then
        self:RestoreMinimapFurniture()
        return false
    end

    local onRight = self:MinimapOnRight()

    local sidePoint = onRight and "TOPRIGHT" or "TOPLEFT"
    local mapPoint = onRight and "TOPLEFT" or "TOPRIGHT"
    local x = onRight and -4 or 4

    local day = getglobal("GameTimeFrame")
    if day and day.SetPoint then
        day:ClearAllPoints()
        day:SetPoint(sidePoint, map, mapPoint, x, 0)
    end

    local collapse = not self:MinimapHeaderShown()
            and getglobal("MinimapToggleButton")

    self.collapseOnMap = collapse and true or false

    if collapse and collapse.SetPoint then
        collapse:ClearAllPoints()
        collapse:SetPoint("CENTER", map, "TOPRIGHT", -6, -6)
        if collapse.SetScale then collapse:SetScale(0.6) end
    end

    local zoomIn = getglobal("MinimapZoomIn")
    if zoomIn and zoomIn.SetPoint then
        zoomIn:ClearAllPoints()
        zoomIn:SetPoint(sidePoint, map, mapPoint, x, -86)
    end

    local zoomOut = getglobal("MinimapZoomOut")
    if zoomOut and zoomOut.SetPoint then
        zoomOut:ClearAllPoints()
        zoomOut:SetPoint(sidePoint, map, mapPoint, x, -120)
    end

    local rail = {
        { name = "MiniMapTracking", y = -30 },
        { name = "MiniMapMailFrame", y = -152 },
        { name = "MiniMapBattlefieldFrame", y = -184 },
        { name = "MiniMapLFGFrame", y = -214 },
    }

    for i = 1, table.getn(rail) do
        local frame = getglobal(rail[i].name)

        if frame and frame.SetPoint then
            frame:ClearAllPoints()
            frame:SetPoint(sidePoint, map, mapPoint, x, rail[i].y)
        end
    end

    return true
end
local MINIMAP_MIN, MINIMAP_MAX = 80, 260
function M:MinimapSize()
    local size = tonumber(self:Config().minimapBoxSize) or 140

    if size < MINIMAP_MIN then size = MINIMAP_MIN end
    if size > MINIMAP_MAX then size = MINIMAP_MAX end

    return size
end
function M:ResizeMinimap(delta, anchor)
    local cfg = self:Config()
    local was = self:MinimapSize()
    local want = was + (delta or 0)

    if want < MINIMAP_MIN then want = MINIMAP_MIN end
    if want > MINIMAP_MAX then want = MINIMAP_MAX end
    if want == was then return false end

    cfg.minimapBoxSize = want

    local grew = want - was

    if anchor and anchor ~= "CENTER" then
        if not self:Config().minimapPosition then self:StoreMinimapPosition() end

        local dx, dy = 0, 0

        if string.find(anchor, "LEFT") then dx = grew / 2 end
        if string.find(anchor, "RIGHT") then dx = -grew / 2 end
        if string.find(anchor, "TOP") then dy = -grew / 2 end
        if string.find(anchor, "BOTTOM") then dy = grew / 2 end

        if cfg.minimapPosition then
            cfg.minimapPosition.x = (cfg.minimapPosition.x or 0) + dx
            cfg.minimapPosition.y = (cfg.minimapPosition.y or 0) + dy
        end
    end

    self:StyleMinimapBox()
    self:PlaceMinimap()
    self:StyleMinimapShape()
    self:StyleMinimapFurniturePositions()
    OB.RefreshPanel()

    return true
end
local MINIMAP_CORNERS = {
    { point = "TOPLEFT",     fixed = "BOTTOMRIGHT", x = -4, y = 4 },
    { point = "TOPRIGHT",    fixed = "BOTTOMLEFT",  x = 4,  y = 4 },
    { point = "BOTTOMLEFT",  fixed = "TOPRIGHT",    x = -4, y = -4 },
    { point = "BOTTOMRIGHT", fixed = "TOPLEFT",     x = 4,  y = -4 },
}
function M:MinimapGrips()
    if self.minimapGrips then return self.minimapGrips end

    local map = getglobal("Minimap")
    if not map or not CreateFrame then return nil end

    self.minimapGrips = {}

    for i = 1, table.getn(MINIMAP_CORNERS) do
        local corner = MINIMAP_CORNERS[i]

        local grip = CreateFrame("Button",
                "EqMapsMinimapGrip" .. i, UIParent)

        grip:SetWidth(16)
        grip:SetHeight(16)
        grip:SetPoint("CENTER", map, corner.point, corner.x, corner.y)
        grip:EnableMouse(true)
        if grip.SetFrameStrata then grip:SetFrameStrata("TOOLTIP") end

        grip.corner = corner.fixed

        local art = grip:CreateTexture(nil, "OVERLAY")
        art:SetAllPoints(grip)
        art:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip.art = art

        grip:SetScript("OnMouseDown", function()
            this.sizing = true
            this.fromX, this.fromY = GetCursorPosition()
        end)

        grip:SetScript("OnMouseUp", function()
            this.sizing = nil
            OB.modules.map:StoreMinimapPosition()
        end)

        grip:SetScript("OnUpdate", function()
            if not this.sizing then return end

            local x, y = GetCursorPosition()
            if not x or not this.fromX then return end

            local dx = x - this.fromX
            local dy = y - this.fromY

            if string.find(this.corner, "RIGHT") then dx = -dx end
            if string.find(this.corner, "TOP") then dy = -dy end

            local delta = dx
            if math.abs(dy) > math.abs(dx) then delta = dy end

            if math.abs(delta) < 2 then return end

            this.fromX, this.fromY = x, y
            OB.modules.map:ResizeMinimap(delta, this.corner)
        end)

        grip:Hide()
        self.minimapGrips[i] = grip
    end

    return self.minimapGrips
end
function M:StyleMinimapGrips(on)
    local grips = self:MinimapGrips()
    if not grips then return false end

    for i = 1, table.getn(grips) do
        if on then grips[i]:Show() else grips[i]:Hide() end
    end

    return true
end
local RING_RATIO = 156 / 140

-- The client draws its own dots for a 140 wide minimap. SetWidth enlarges the
-- terrain and not the dots, which then slide as you move, so the widget stays
-- 140 and is enlarged by scale.
function M:MinimapZoomFactor()
    if not Owns() then return 1 end
    return self:MinimapSize() / 140
end

local CHROME = { "MinimapBackdrop", "GameTimeFrame", "MinimapToggleButton",
        "MinimapZoomIn", "MinimapZoomOut", "MiniMapTracking", "MiniMapTrackingFrame",
        "MiniMapMailFrame", "MiniMapBattlefieldFrame", "MiniMapLFGFrame",
        "MiniMapMeetingStoneFrame", "EqMapsMinimapToggle",
        "EqMapsMinimapBorder" }

-- The client draws its edge arrows inside the scaled widget, so they are given
-- a model shrunk by the same amount. One is baked for every 10 of minimap size.
local CLIENT_ARROW = "Interface\\Minimap\\Rotating-MinimapArrow.mdx"
function M:StyleMinimapArrows(size)
    local map = getglobal("Minimap")
    if not map or not map.SetArrowModel then return false end

    local step = math.floor(size / 10 + 0.5) * 10
    if step > 260 then step = 260 end

    local model = CLIENT_ARROW
    if step >= 150 then
        model = Map.root .. "Art\\Minimap\\arrow-" .. step .. ".mdx"
    end

    if model == (self.arrowModel or CLIENT_ARROW) then return true end

    -- A file added since the client started does not load until a restart.
    if not pcall(map.SetArrowModel, map, model) then return false end

    self.arrowModel = model
    return true
end

-- Other addons' icons (quest and tracking pins) keep their size too. They are
-- resized, not scaled: a scale would also scale their offsets and move them.
function M:KeepMinimapPins()
    local map = Minimap
    if not map or not map.GetChildren then return 0 end

    local k = self:MinimapZoomFactor()
    self.pinSizes = self.pinSizes or {}

    -- Off by default (1): it shrinks every icon another addon hangs on the minimap,
    -- stars and quest markers included. /script OpenMapOctoOptions.minimapPinScale = 0.5
    local own = OpenMapOctoOptions and tonumber(OpenMapOctoOptions.minimapPinScale) or 1
    if own < 0.2 then own = 0.2 end
    if own > 2 then own = 2 end

    local children = { map:GetChildren() }
    local kept = 0

    for i = 1, table.getn(children) do
        local pin = children[i]

        if pin ~= self.minimapToggle and pin.GetObjectType
                and pin:GetObjectType() == "Button"
                and pin.GetName and not pin:GetName() then
            local width, height = pin:GetWidth(), pin:GetHeight()
            local held = self.pinSizes[pin]

            -- A size we did not set is the owner's own: take it as the new base.
            if not held or math.abs(width - held.set) > 0.01 then
                held = { w = width, h = height, set = width }
                self.pinSizes[pin] = held
            end

            local want = held.w / k * own

            if math.abs(width - want) > 0.01 then
                pin:SetWidth(want)
                pin:SetHeight(held.h / k * own)
                held.set = want
            end

            kept = kept + 1
        end
    end

    return kept
end

-- The player arrow is a model frame among the minimap's children, drawn under
-- whatever sits at the same level -- pins, group dots, markers. Raised above all
-- of them, in strata and in level, so it is never hidden behind an icon.
local STRATA_ORDER = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4,
                       DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function M:RaisePlayerArrow()
    local map = Minimap
    if not map or not map.GetChildren then return false end

    local children = { map:GetChildren() }
    local arrow
    local topStrata, topLevel = map:GetFrameStrata(), 0

    for i = 1, table.getn(children) do
        local child = children[i]
        local file = child.GetModel and child.GetFacing and child:GetModel()

        if type(file) == "string" and string.find(string.lower(file), "arrow", 1, true) then
            arrow = child
        elseif child.GetFrameLevel and child:IsVisible() then
            local strata = child:GetFrameStrata()
            local level = child:GetFrameLevel() or 0

            if (STRATA_ORDER[strata] or 0) > (STRATA_ORDER[topStrata] or 0) then
                topStrata, topLevel = strata, level
            elseif strata == topStrata and level > topLevel then
                topLevel = level
            end
        end
    end

    if not arrow or not arrow.SetFrameLevel then return false end

    if (STRATA_ORDER[arrow:GetFrameStrata()] or 0) < (STRATA_ORDER[topStrata] or 0) then
        arrow:SetFrameStrata(topStrata)
    end
    if arrow:GetFrameStrata() == topStrata and (arrow:GetFrameLevel() or 0) <= topLevel then
        arrow:SetFrameLevel(topLevel + 1)
    end

    return true
end

-- Questie's own button hangs off the minimap like the pins, so the enlarged widget
-- would blow it up and seat it inside the map. It is scaled back, and its ring
-- radius (which Questie works out in the widget's units) is multiplied up.
function M:KeepQuestieButton()
    local mb = QuestieOcto and QuestieOcto.MinimapButton
    local button = mb and mb.button
    if not (button and button.SetScale and Minimap) then return end

    local k = self:MinimapZoomFactor()
    local module = self

    --[[ **Installed whether or not the button is still on the minimap.** Once the
         icon tray has taken it, Questie's own positioning (which anchors to the
         minimap's ring) would drag it back inside the map -- the stray "!" on the
         map. A button in the tray stays where the tray put it. ]]--
    if not mb.eqMapsWrapped and mb.UpdatePosition then
        local original = mb.UpdatePosition
        mb.eqMapsWrapped = true
        mb.UpdatePosition = function(owner, position)
            local held = owner.button
            local tray = module.minimapTray
            if held and held.GetParent and tray and held:GetParent() == tray then return end

            original(owner, position)
            local b = owner.button
            if b and b.GetPoint and b.GetParent and b:GetParent() == Minimap then
                local kk = module:MinimapZoomFactor()
                local point, relative, relativePoint, x, y = b:GetPoint()
                if point and kk ~= 1 then
                    b:SetPoint(point, relative, relativePoint, (x or 0) * kk, (y or 0) * kk)
                end
            end
        end
    end

    local tray = self.minimapTray
    if tray and button.GetParent and button:GetParent() == tray then
        -- in the tray: back into its slot if Questie moved it out
        local _, relative = button:GetPoint(1)
        if relative ~= tray then self:CollectMinimapButtons() end
        return
    end

    if button.GetParent and button:GetParent() ~= Minimap then return end

    if math.abs((button:GetScale() or 1) - 1 / k) > 0.001 then
        button:SetScale(1 / k)
        local db = QuestieOctoGlobalDB and QuestieOctoGlobalDB.minimapButton
        mb:UpdatePosition(db and db.position)
    end

    -- Questie's own button has no name, so the tray cannot take it: it would sit on the map as a stray "!".
    -- Its settings open from /questie, so it is kept off the map.
    if button.Hide then button:Hide() end
    if button.SetScript and button.GetScript and not button:GetScript("OnShow") then
        button:SetScript("OnShow", function() this:Hide() end)
    end
end

-- Buttons and edges hanging off the minimap keep their own size.
function M:KeepMinimapChrome()
    local map = getglobal("Minimap")
    if not map then return false end

    self:RememberMinimapFurniture()

    local k = self:MinimapZoomFactor()

    for i = 1, table.getn(CHROME) do
        local name = CHROME[i]
        local frame = getglobal(name)

        if name == "EqMapsMinimapToggle" then frame = self.minimapToggle end
        if name == "EqMapsMinimapBorder" then frame = self.minimapBorder end

        if frame and frame.SetScale and frame.GetParent
                and frame:GetParent() == map then
            local base = self.minimapFurnitureScale
                    and self.minimapFurnitureScale[name] or 1

            if name == "MinimapToggleButton" and self.collapseOnMap then
                base = 0.6
            end

            if not frame.GetScale
                    or math.abs((frame:GetScale() or 1) - base / k) > 0.001 then
                frame:SetScale(base / k)

                --[[ A child of the minimap itself (the tracking button): its
                     offsets are in its own units, so shrinking it would also pull
                     it toward the minimap's middle. Multiplied back up. ]]--
                local original = name == "MiniMapTrackingFrame"
                        and self.minimapFurnitureOriginal
                        and self.minimapFurnitureOriginal[name]
                if original and table.getn(original) > 0 and frame.SetPoint then
                    frame:ClearAllPoints()
                    for n = 1, table.getn(original) do
                        local p = original[n]
                        frame:SetPoint(p[1], p[2], p[3], (p[4] or 0) * k, (p[5] or 0) * k)
                    end
                end
            end
        end
    end

    return true
end
function M:StyleMinimapBox()
    local map = getglobal("Minimap")
    if not map or not map.SetWidth then return false end

    local size = Owns() and self:MinimapSize() or 140

    map:SetWidth(140)
    map:SetHeight(140)
    if map.SetScale then map:SetScale(size / 140) end
    self:StyleMinimapArrows(size)
    self:StyleMinimapBlips(self.blipsHidden)

    local backdrop = getglobal("MinimapBackdrop")

    if backdrop and backdrop.SetWidth then
        backdrop:SetWidth(size + 40)
        backdrop:SetHeight(size + 40)
    end

    local ring = getglobal("MinimapBorder")

    if ring and ring.SetWidth then
        ring:SetWidth(size * RING_RATIO)
        ring:SetHeight(size * RING_RATIO)

        if ring.ClearAllPoints and ring.SetPoint then
            ring:ClearAllPoints()
            ring:SetPoint("CENTER", map, "CENTER", 0, 0)
        end
    end

    self:KeepMinimapChrome()
    self:ApplyMinimapHeader()

    return true
end
function M:StyleMinimapWheel()
    local map = getglobal("Minimap")
    if not map or not map.EnableMouseWheel then return false end

    local cfg = self:Config()

    if not cfg.minimapWheel or not Owns() then
        map:EnableMouseWheel(false)
        map:SetScript("OnMouseWheel", nil)
        return false
    end

    map:EnableMouseWheel(true)

    map:SetScript("OnMouseWheel", function()
        OB.modules.map:ZoomMinimap(arg1)
    end)

    return true
end
function M:ZoomMinimap(direction)
    local map = getglobal("Minimap")
    if not map or not map.SetZoom or not map.GetZoom then return false end

    local levels = 5
    if map.GetZoomLevels then levels = (map:GetZoomLevels() or 6) - 1 end

    local now = map:GetZoom() or 0
    local want = now + ((direction or 0) > 0 and 1 or -1)

    if want < 0 then want = 0 end
    if want > levels then want = levels end

    if want ~= now then map:SetZoom(want) end

    local zin, zout = getglobal("MinimapZoomIn"), getglobal("MinimapZoomOut")

    if zin and zin.Enable then
        if want >= levels then zin:Disable() else zin:Enable() end
    end

    if zout and zout.Enable then
        if want <= 0 then zout:Disable() else zout:Enable() end
    end

    return want ~= now
end
function M:StyleMinimapParts()
    local cfg = self:Config()
    local on = Owns()

    local header = self:MinimapHeaderShown()

    local parts = {
        { name = "MinimapZoomIn", show = cfg.minimapZoomButtons },
        { name = "MinimapZoomOut", show = cfg.minimapZoomButtons },
        { name = "MiniMapMailFrame", show = cfg.minimapMail },
        { name = "GameTimeFrame", show = not header and cfg.minimapDayNight },
        { name = "MinimapBorderTop", show = not header and cfg.minimapZoneBar },
        { name = "MinimapZoneTextButton", show = not header and cfg.minimapZoneBar },
    }

    for i = 1, table.getn(parts) do
        local frame = getglobal(parts[i].name)

        if frame and frame.Show then

            if not on or parts[i].show then frame:Show() else frame:Hide() end
        end
    end

    return true
end
function M:MinimapOnRight()
    local map = getglobal("Minimap")
    local centre = map and map.GetCenter and map:GetCenter()

    if not centre or type(GetScreenWidth) ~= "function" then return true end

    return centre * self:MinimapZoomFactor() >= (GetScreenWidth() / 2)
end
local TRAY_GAP = 6
function M:PlaceMinimapTray()
    local tray = self.minimapTray
    local map = getglobal("Minimap")
    if not tray or not map or not tray.SetPoint then return nil end

    tray:ClearAllPoints()

    if self:MinimapOnRight() then
        tray:SetPoint("TOPRIGHT", map, "TOPLEFT", -TRAY_GAP, 0)
        return "left"
    end

    tray:SetPoint("TOPLEFT", map, "TOPRIGHT", TRAY_GAP, 0)
    return "right"
end
function M:MinimapTray()
    if self.minimapTray then return self.minimapTray end
    if not CreateFrame then return nil end

    local map = getglobal("Minimap")
    if not map then return nil end

    local tray = CreateFrame("Frame", "EqMapsMinimapTray", UIParent)
    tray:SetWidth(10)
    tray:SetHeight(10)
    tray:SetPoint("TOPRIGHT", map, "BOTTOMRIGHT", 0, -6)
    if tray.SetFrameStrata then tray:SetFrameStrata("DIALOG") end
    if tray.SetClampedToScreen then tray:SetClampedToScreen(true) end
    tray:Hide()

    local toggle = CreateFrame("Button", "EqMapsMinimapToggle", map)
    toggle:SetWidth(16)
    toggle:SetHeight(16)
    toggle:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 2, -2)
    if toggle.SetFrameLevel and map.GetFrameLevel then
        toggle:SetFrameLevel((map:GetFrameLevel() or 0) + 20)
    end

    toggle:SetNormalTexture("Interface\\Buttons\\UI-PlusButton-Up")
    toggle.icon = toggle:GetNormalTexture()

    if toggle.icon and toggle.icon.SetAllPoints then
        toggle.icon:SetAllPoints(toggle)
    end

    toggle:SetScript("OnClick", function()
        OB.modules.map:ToggleMinimapTray()
    end)

    toggle:SetScript("OnEnter", function()
        if not GameTooltip then return end

        OB.OwnTooltip(this, "ANCHOR_LEFT")
        GameTooltip:SetText("Addon Buttons")
        GameTooltip:AddLine("Show or hide the minimap buttons gathered from "
                .. "your other addons.", 1, 1, 1)
        GameTooltip:Show()
    end)

    toggle:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    self.minimapTray = tray
    self.minimapToggle = toggle

    return tray
end
function M:IsMinimapLauncher(child)
    if not child or not child.GetName then return false end

    local name = child:GetName()
    if not name or CLIENT_MINIMAP[name]
            or string.find(name, "EqMapsMinimap", 1, true) or string.find(name, "EqUI", 1, true) then
        return false
    end

    local kind = child.GetObjectType and child:GetObjectType()
    if kind ~= "Button" and kind ~= "CheckButton" then return false end

    local lower = string.lower(name)

    if lower == "pfquesticon"
            or string.find(lower, "minimapbutton", 1, true)
            or string.find(lower, "minimapicon", 1, true)
            or string.find(lower, "libdbicon", 1, true) then
        return true
    end

    if string.find(lower, "^questieframe%d*")
            or string.find(lower, "^questiepin")
            or string.find(lower, "^pfmap")
            or string.find(lower, "mapnode", 1, true)
            or string.find(lower, "minimapnode", 1, true)
            or string.find(lower, "questpin", 1, true)
            or string.find(lower, "questmarker", 1, true)
            or string.find(lower, "questobjective", 1, true)
            or string.find(lower, "poi", 1, true)
            or string.find(lower, "marker", 1, true)
            or string.find(lower, "node", 1, true)
            or string.find(lower, "pin", 1, true) then
        return false
    end

    if not string.find(lower, "button", 1, true)
            and not string.find(lower, "icon", 1, true)
            and not string.find(lower, "launcher", 1, true)
            and not string.find(lower, "minimap", 1, true) then
        return false
    end

    local width = child.GetWidth and child:GetWidth() or 0
    local height = child.GetHeight and child:GetHeight() or 0
    if width < 18 or height < 18 or width > 70 or height > 70 then return false end

    local clickable = child.GetScript
            and (child:GetScript("OnClick") or child:GetScript("OnMouseUp"))
    return clickable and true or false
end
function M:IsAnchoredToMinimap(child)
    if not child then return false end

    local map = getglobal("Minimap")
    local cluster = getglobal("MinimapCluster")
    local parent = child.GetParent and child:GetParent()

    if parent == map or parent == cluster then return true end
    if not child.GetPoint then return false end

    local count = 1
    if child.GetNumPoints then count = child:GetNumPoints() or 0 end

    for i = 1, count do
        local _, relative = child:GetPoint(i)
        if relative == map or relative == cluster
                or relative == "Minimap" or relative == "MinimapCluster" then
            return true
        end
    end

    return false
end
local function HoldsLauncher(frame)
    if not frame or not frame.GetObjectType then return false end
    if frame:GetObjectType() ~= "Frame" then return false end

    local width = frame.GetWidth and frame:GetWidth() or 0
    return width >= 18 and width <= 70
end
local function AppendMinimapLauncherChildren(module, source, out, seen, requireAnchor)
    if not source or not source.GetChildren then return end

    local children = { source:GetChildren() }
    for i = 1, table.getn(children) do
        local child = children[i]

        if child and not seen[child]
                and (not requireAnchor or module:IsAnchoredToMinimap(child)) then
            if module:IsMinimapLauncher(child) then
                seen[child] = true
                table.insert(out, child)

            elseif HoldsLauncher(child) then
                local inner = { child:GetChildren() }

                for j = 1, table.getn(inner) do
                    local grand = inner[j]

                    if grand and not seen[grand]
                            and module:IsMinimapLauncher(grand) then
                        seen[grand] = true
                        table.insert(out, grand)
                    end
                end
            end
        end
    end
end
function M:MinimapAddonButtons()
    local map = getglobal("Minimap")
    if not map then return {} end

    local out, seen = {}, {}
    AppendMinimapLauncherChildren(self, map, out, seen, false)
    AppendMinimapLauncherChildren(self, getglobal("MinimapCluster"), out, seen, false)

    AppendMinimapLauncherChildren(self, UIParent, out, seen, true)

    return out
end
local function LauncherVisualSize(button)
    local largest = 0

    if button.GetWidth then largest = math.max(largest, button:GetWidth() or 0) end
    if button.GetHeight then largest = math.max(largest, button:GetHeight() or 0) end

    if button.GetRegions then
        local regions = { button:GetRegions() }
        for i = 1, table.getn(regions) do
            local region = regions[i]
            if region and region.GetWidth then
                largest = math.max(largest, region:GetWidth() or 0)
            end
            if region and region.GetHeight then
                largest = math.max(largest, region:GetHeight() or 0)
            end
        end
    end

    return largest
end
function M:CollectMinimapButtons()
    local cfg = self:Config()
    local tray = self:MinimapTray()
    if not tray then return 0 end

    if not cfg.minimapCollect or not Owns() then
        self:ReleaseMinimapButtons()
        if self.minimapToggle then self.minimapToggle:Hide() end
        return 0
    end

    if self.minimapToggle then self.minimapToggle:Show() end

    local buttons = self:MinimapAddonButtons()
    self.minimapHomes = self.minimapHomes or {}

    for i = 1, table.getn(buttons) do
        local button = buttons[i]
        local name = button:GetName()

        if not self.minimapHomes[name] then
            local point, rel, relPoint, x, y = button:GetPoint(1)

            self.minimapHomes[name] = {
                parent = button:GetParent(),
                point = point, rel = rel, relPoint = relPoint, x = x, y = y,
                scale = button.GetScale and button:GetScale() or 1,
            }
        end

        button:SetParent(tray)
    end

    local held = {}
    for name in pairs(self.minimapHomes) do
        local button = getglobal(name)
        if button and button:GetParent() == tray then table.insert(held, button) end
    end

    table.sort(held, function(a, b) return a:GetName() < b:GetName() end)

    local columns, cell, targetVisual = 3, 46, 40

    for i = 1, table.getn(held) do
        local button = held[i]
        local visual = LauncherVisualSize(button)
        local fit = 1

        if visual > targetVisual then fit = targetVisual / visual end
        if fit < 0.45 then fit = 0.45 end
        if button.SetScale then button:SetScale(fit) end

        button:ClearAllPoints()

        local column = mod(i - 1, columns)
        local row = math.floor((i - 1) / columns)
        button:SetPoint("CENTER", tray, "TOPLEFT",
                4 + (column * cell) + (cell / 2),
                -4 - (row * cell) - (cell / 2))
    end

    local count = table.getn(held)
    if count > 0 then
        local usedColumns = count > columns and columns or count
        local rows = math.floor((count - 1) / columns) + 1
        tray:SetWidth(8 + (usedColumns * cell))
        tray:SetHeight(8 + (rows * cell))

        self:PlaceMinimapTray()
    else
        tray:SetWidth(10)
        tray:SetHeight(10)
        tray:Hide()
    end

    self.minimapHeld = count
    return count
end
function M:MinimapChildCount()
    local total = 0

    for _, name in ipairs({ "Minimap", "MinimapCluster" }) do
        local frame = getglobal(name)

        if frame and frame.GetChildren then
            local kids = { frame:GetChildren() }
            total = total + table.getn(kids)
        end
    end

    return total
end
function M:CollectLateArrivals()
    local cfg = self:Config()
    if not cfg.minimapCollect or not Owns() then return false end

    local count = self:MinimapChildCount()
    if count == self.minimapChildren then return false end

    self:CollectMinimapButtons()

    self.minimapChildren = self:MinimapChildCount()

    return true
end
function M:ReclaimMinimapButtons()
    local cfg = self:Config()
    if not cfg.minimapCollect or not Owns() then return 0 end
    if not self.minimapHomes then return 0 end

    local tray = self.minimapTray
    if not tray then return 0 end

    local strayed = 0

    for name in pairs(self.minimapHomes) do
        local button = getglobal(name)

        if button and button.GetParent and button:GetParent() ~= tray then

            button:SetParent(tray)
            strayed = strayed + 1
        end
    end

    if strayed > 0 then self:CollectMinimapButtons() end

    return strayed
end
function M:ReleaseMinimapButtons()
    if not self.minimapHomes then return 0 end

    local put = 0

    for name, home in pairs(self.minimapHomes) do
        local button = getglobal(name)

        if button and button.SetParent then
            button:SetParent(home.parent)
            button:ClearAllPoints()

            if home.point then
                button:SetPoint(home.point, home.rel, home.relPoint,
                        home.x or 0, home.y or 0)
            end
            if button.SetScale and home.scale then button:SetScale(home.scale) end

            put = put + 1
        end
    end

    self.minimapHomes = nil
    self.minimapHeld = 0

    if self.minimapTray then self.minimapTray:Hide() end

    self:RefreshHeaderGlyphs()

    return put
end
function M:ToggleMinimapTray()
    local tray = self:MinimapTray()
    if not tray then return false end

    if tray:IsShown() then
        tray:Hide()
    else

        self:CollectMinimapButtons()
        if (self.minimapHeld or 0) <= 0 then return false end

        self:PlaceMinimapTray()
        tray:Show()
    end

    self:RefreshHeaderGlyphs()

    return tray:IsShown()
end
function M:StyleMinimapSize()
    local cluster = getglobal("MinimapCluster")
    if not cluster or not cluster.SetScale then return false end

    local cfg = self:Config()

    local scale = 1

    if not Owns() then scale = 1 end

    if scale < 0.5 then scale = 0.5 end
    if scale > 2 then scale = 2 end

    cluster:SetScale(scale)
    return true
end
function M:RestoreMinimapShape()
    local map = getglobal("Minimap")
    if not map then return false end

    if map.SetMaskTexture then map:SetMaskTexture(ROUND_MASK) end
    M.minimapSquare = false

    local snap = self.minimapOriginal or {}
    local ring = getglobal("MinimapBorder")

    if ring then
        if snap.ring and ring.SetTexture then ring:SetTexture(snap.ring) end
        if ring.Show then ring:Show() end
    end

    if snap.point and map.SetPoint then
        map:ClearAllPoints()
        map:SetPoint(snap.point[1], getglobal(snap.point[2]) or UIParent,
                snap.point[3], snap.point[4], snap.point[5])
    end

    if self.minimapBorder then self.minimapBorder:Hide() end

    if map.SetScale then map:SetScale(1) end

    local cluster = getglobal("MinimapCluster")
    if cluster and cluster.SetScale then cluster:SetScale(1) end

    return true
end
local HEADER_H = 20
local HEADER_GAP = 3
local TIME_W = 52
local HEADER_BUTTON = 18
function M:MinimapHeader()
    if self.minimapHeader then return self.minimapHeader end

    local map = getglobal("Minimap")
    if not map or not CreateFrame then return nil end

    local holder = CreateFrame("Frame", "EquadisOverhaulMinimapHeader",
            getglobal("MinimapCluster") or map)

    if holder.SetFrameStrata then holder:SetFrameStrata("MEDIUM") end
    if holder.SetFrameLevel and map.GetFrameLevel then
        holder:SetFrameLevel((map:GetFrameLevel() or 0) + 10)
    end

    if holder.SetBackdrop then
        holder:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })

        holder:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
    end

    local function box(name)
        local f = CreateFrame("Frame", name, holder)

        f.text = OB.NewText(f, "OVERLAY", "GameFontNormalSmall")
        f.text:SetPoint("CENTER", f, "CENTER", 0, 0)

        return f
    end

    holder.location = box("EquadisOverhaulMinimapLocation")
    holder.clock = box("EquadisOverhaulMinimapClock")

    holder.location:EnableMouse(true)

    holder.location:SetScript("OnMouseUp", function()

        if holder.justDragged then holder.justDragged = nil return end

        if OB.profile and not OB.profile.locked then return end

        if type(ToggleWorldMap) == "function" then ToggleWorldMap() end
    end)

    holder:SetMovable(true)
    holder:RegisterForDrag("LeftButton")

    local function grab()
        if OB.profile and OB.profile.locked then return end

        holder:StartMoving()
        holder.dragging = true
    end

    local function drop()
        if not holder.dragging then return end

        holder.dragging = nil
        holder:StopMovingOrSizing()
        holder.justDragged = true

        M:StoreMinimapHeader()
    end

    holder:SetScript("OnDragStart", grab)
    holder:SetScript("OnDragStop", drop)

    local boxes = { holder.location, holder.clock }

    for i = 1, table.getn(boxes) do

        if boxes[i] == holder.location then boxes[i]:EnableMouse(true) end

        boxes[i]:RegisterForDrag("LeftButton")
        boxes[i]:SetScript("OnDragStart", grab)
        boxes[i]:SetScript("OnDragStop", drop)
    end

    self.minimapHeader = holder
    return holder
end
function M:MinimapHeaderShown()
    local cfg = self:Config()
    return (Owns() and cfg.locationTimeArt and true or false)
end
function M:StoreMinimapHeader()
    local holder = self.minimapHeader
    if not holder or not holder.GetLeft or not holder:GetLeft() then return false end

    local cfg = self:Config()
    local scale = holder:GetScale() or 1
    if scale <= 0 then scale = 1 end

    cfg.headerPosition = {
        x = OB.Round((holder:GetLeft() + (holder:GetWidth() / 2))
                - ((GetScreenWidth() / 2) / scale)),
        y = OB.Round((holder:GetBottom() + (holder:GetHeight() / 2))
                - ((GetScreenHeight() / 2) / scale)),
    }

    return true
end
function M:PlaceMinimapHeader()
    local holder = self.minimapHeader
    local map = getglobal("Minimap")
    if not holder or not map then return false end

    if holder.dragging then return false end

    local saved = self:Config().headerPosition

    holder:ClearAllPoints()

    if saved and ((saved.x or 0) ~= 0 or (saved.y or 0) ~= 0) then
        holder:SetPoint("CENTER", UIParent, "CENTER", saved.x or 0, saved.y or 0)
        return true
    end

    holder:SetPoint("BOTTOM", map, "TOP", 0, HEADER_GAP)
    return true
end
function M:HeaderSlot(key, scale)
    local holder = self:MinimapHeader()
    if not holder or not CreateFrame then return nil end

    self.headerSlots = self.headerSlots or {}
    if self.headerSlots[key] then return self.headerSlots[key] end

    local slot = CreateFrame("Frame", "EquadisOverhaulMinimapSlot" .. key, holder)
    slot:SetWidth(HEADER_BUTTON)
    slot:SetHeight(HEADER_BUTTON)

    if slot.SetFrameLevel and holder.GetFrameLevel then
        slot:SetFrameLevel((holder:GetFrameLevel() or 0) + 1)
    end

    slot.eqScale = scale
    self.headerSlots[key] = slot

    return slot
end
local GLYPH_PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local GLYPH_MINUS = "Interface\\Buttons\\UI-MinusButton-Up"
local GLYPH_PUSHED = "Interface\\Buttons\\UI-Panel-MinimizeButton-Down"
local function setGlyph(button, want)
    if not button or not button.SetNormalTexture then return false end
    if button.eqGlyph == want then return false end

    button.eqGlyph = want
    button:SetNormalTexture(want)

    local art = button.GetNormalTexture and button:GetNormalTexture()

    if art and art.SetAllPoints then
        art:ClearAllPoints()
        art:SetAllPoints(button)
    end

    button.icon = art or button.icon

    return true
end
function M:RefreshHeaderGlyphs()
    if not self:MinimapHeaderShown() then return false end

    local map = getglobal("Minimap")
    local up = not map or not map.IsShown or map:IsShown()

    local changed = setGlyph(getglobal("MinimapToggleButton"),
            up and GLYPH_MINUS or GLYPH_PLUS)

    local tray = self.minimapTray
    local open = tray and tray.IsShown and tray:IsShown()

    if setGlyph(self.minimapToggle, open and GLYPH_MINUS or GLYPH_PLUS) then
        changed = true
    end

    return changed
end
function M:HeaderButtons()

    self:MinimapTray()

    return {
        { frame = getglobal("MinimapToggleButton"), key = "close" },
        { frame = self.minimapToggle, key = "drawer" },
    }
end
function M:PlaceHeaderButtons(on)
    local holder = self.minimapHeader
    if not holder then return false end

    self:RememberMinimapFurniture()

    local buttons = self:HeaderButtons()
    self.headerButtonHomes = self.headerButtonHomes or {}

    for i = 1, table.getn(buttons) do
        local button = buttons[i].frame

        if button and button.SetPoint then

            if not self.headerButtonHomes[i] then
                local point, rel, relPoint, x, y

                if button.GetPoint then
                    point, rel, relPoint, x, y = button:GetPoint(1)
                end

                local art = button.GetNormalTexture and button:GetNormalTexture()

                self.headerButtonHomes[i] = {
                    parent = button.GetParent and button:GetParent(),
                    scale = (button.GetScale and button:GetScale()) or 1,
                    point = point and { point, rel, relPoint, x or 0, y or 0 } or nil,
                    texture = art and art.GetTexture and art:GetTexture() or nil,
                    width = button.GetWidth and button:GetWidth() or nil,
                    height = button.GetHeight and button:GetHeight() or nil,

                    onEnter = button.GetScript and button:GetScript("OnEnter"),
                    onLeave = button.GetScript and button:GetScript("OnLeave"),
                    hooked = true,
                }
            end

            local home = self.headerButtonHomes[i]

            if on then
                local slot = self:HeaderSlot(buttons[i].key, buttons[i].scale)

                if slot then
                    slot:ClearAllPoints()
                    slot:SetPoint("CENTER", holder, "RIGHT",
                            -(HEADER_BUTTON / 2) - HEADER_GAP
                                    - ((i - 1) * (HEADER_BUTTON + HEADER_GAP)), 0)
                    slot:Show()
                end

                if button.SetParent then button:SetParent(slot or holder) end

                if button.SetScale then button:SetScale(1) end
                if button.SetWidth then button:SetWidth(HEADER_BUTTON) end
                if button.SetHeight then button:SetHeight(HEADER_BUTTON) end

                local art = button.GetNormalTexture and button:GetNormalTexture()

                if art and art.SetAllPoints then
                    art:ClearAllPoints()
                    art:SetAllPoints(button)
                end

                if button.SetPushedTexture then
                    button:SetPushedTexture(GLYPH_PUSHED)
                end

                if button.SetHighlightTexture then
                    button:SetHighlightTexture(
                            "Interface\\Buttons\\UI-Common-MouseHilight")
                end

                button:ClearAllPoints()
                button:SetPoint("CENTER", slot or holder, "CENTER", 0, 0)

                if button.SetFrameLevel and holder.GetFrameLevel then
                    button:SetFrameLevel((holder:GetFrameLevel() or 0) + 2)
                end

                self:RefreshHeaderGlyphs()

                if buttons[i].key == "close" and button.SetScript then
                    button:SetScript("OnEnter", function()
                        if not GameTooltip then return end

                        local map = getglobal("Minimap")
                        local up = not map or not map.IsShown or map:IsShown()

                        OB.OwnTooltip(this, "ANCHOR_LEFT")
                        GameTooltip:SetText(up and "Hide The Minimap"
                                or "Show The Minimap")
                        GameTooltip:Show()
                    end)

                    button:SetScript("OnLeave", function()
                        if GameTooltip then GameTooltip:Hide() end
                    end)
                end
            else
                local slot = self.headerSlots and self.headerSlots[buttons[i].key]
                if slot then slot:Hide() end

                if home.parent and button.SetParent then
                    button:SetParent(home.parent)
                end

                if button.SetScale then button:SetScale(home.scale or 1) end

                if home.texture and button.SetNormalTexture then
                    button:SetNormalTexture(home.texture)
                    button.eqGlyph = nil
                end

                if home.width and button.SetWidth then button:SetWidth(home.width) end
                if home.height and button.SetHeight then button:SetHeight(home.height) end

                if home.hooked and button.SetScript then
                    button:SetScript("OnEnter", home.onEnter)
                    button:SetScript("OnLeave", home.onLeave)
                end

                if home.point then
                    button:ClearAllPoints()
                    button:SetPoint(home.point[1], home.point[2], home.point[3],
                            home.point[4], home.point[5])
                end
            end
        end
    end

    return on and true or false
end
function M:MinimapCoordFrame()
    if self.minimapCoordFrame then return self.minimapCoordFrame end

    local map = getglobal("Minimap")
    if not map or not CreateFrame then return nil end

    local frame = CreateFrame("Frame", "EquadisOverhaulMinimapCoords",
            getglobal("MinimapCluster") or map)

    frame:SetWidth(70)
    frame:SetHeight(14)

    if frame.SetFrameStrata then frame:SetFrameStrata("MEDIUM") end
    if frame.SetFrameLevel and map.GetFrameLevel then
        frame:SetFrameLevel((map:GetFrameLevel() or 0) + 10)
    end

    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")

    frame:SetScript("OnDragStart", function()
        if OB.profile and OB.profile.locked then return end

        frame:StartMoving()
        frame.dragging = true
    end)

    frame:SetScript("OnDragStop", function()
        if not frame.dragging then return end

        frame.dragging = nil
        frame:StopMovingOrSizing()

        M:StoreMinimapCoords()
    end)

    frame.text = OB.NewText(frame, "OVERLAY", "GameFontNormalSmall")
    frame.text:SetPoint("CENTER", frame, "CENTER", 0, 0)

    self.minimapCoordFrame = frame
    self.minimapCoords = frame.text

    return frame
end
function M:MinimapCoordText()
    local frame = self:MinimapCoordFrame()
    return frame and frame.text
end
function M:StoreMinimapCoords()
    local frame = self.minimapCoordFrame
    if not frame or not frame.GetLeft or not frame:GetLeft() then return false end

    local cfg = self:Config()
    local scale = frame:GetScale() or 1
    if scale <= 0 then scale = 1 end

    cfg.coordPosition = {
        x = OB.Round((frame:GetLeft() + (frame:GetWidth() / 2))
                - ((GetScreenWidth() / 2) / scale)),
        y = OB.Round((frame:GetBottom() + (frame:GetHeight() / 2))
                - ((GetScreenHeight() / 2) / scale)),
    }

    return true
end
function M:PlaceMinimapCoords()
    local frame = self.minimapCoordFrame
    local map = getglobal("Minimap")
    if not frame or not map then return false end

    if frame.dragging then return false end

    local saved = self:Config().coordPosition

    local key = saved and ((saved.x or 0) .. ":" .. (saved.y or 0)) or "map"

    if frame.eqPlaceKey == key and frame.GetNumPoints
            and frame:GetNumPoints() > 0 then
        return true
    end

    frame.eqPlaceKey = key
    frame:ClearAllPoints()

    if saved and ((saved.x or 0) ~= 0 or (saved.y or 0) ~= 0) then
        frame:SetPoint("CENTER", UIParent, "CENTER", saved.x or 0, saved.y or 0)
        return true
    end

    frame:SetPoint("TOP", map, "BOTTOM", 0, -2)
    return true
end
local function headerFontSize(cfg)
    local size = tonumber(cfg and cfg.zoneSize)
    if not size or size <= 0 then return 11 end
    return size
end
function M:ApplyMinimapHeader()
    local holder = self:MinimapHeader()
    if not holder then return false end

    local cfg = self:Config()
    local map = getglobal("Minimap")
    local on = Owns() and cfg.locationTimeArt and map

    local zone = getglobal("MinimapZoneTextButton")
    local top = getglobal("MinimapBorderTop")
    local clock = getglobal("GameTimeFrame")

    if not on then
        holder:Hide()
        self:PlaceHeaderButtons(false)

        if zone and cfg.minimapZoneBar and zone.Show then zone:Show() end
        if top and cfg.minimapZoneBar and top.Show then top:Show() end
        if clock and cfg.minimapDayNight and clock.Show then clock:Show() end

        return false
    end

    if zone and zone.Hide then zone:Hide() end
    if top and top.Hide then top:Hide() end
    if clock and clock.Hide then clock:Hide() end

    local width = self:MinimapSize()

    self:PlaceMinimapHeader()
    holder:SetWidth(width)
    holder:SetHeight(HEADER_H)

    local timeShown = cfg.showTime and true or false
    local buttonsW = (2 * HEADER_BUTTON) + (3 * HEADER_GAP)
    local locationW = width - buttonsW - (timeShown and (TIME_W + HEADER_GAP) or 0)

    holder.location:ClearAllPoints()
    holder.location:SetPoint("LEFT", holder, "LEFT", HEADER_GAP, 0)
    holder.location:SetWidth(locationW - HEADER_GAP)
    holder.location:SetHeight(HEADER_H)

    holder.clock:ClearAllPoints()
    holder.clock:SetPoint("RIGHT", holder, "RIGHT", -buttonsW, 0)
    holder.clock:SetWidth(TIME_W)
    holder.clock:SetHeight(HEADER_H)

    self:PlaceHeaderButtons(true)

    if cfg.showLocation then holder.location:Show() else holder.location:Hide() end
    if timeShown then holder.clock:Show() else holder.clock:Hide() end

    holder:Show()

    if OB.MarkMovable then OB.MarkMovable(holder, "Minimap Bar") end

    self:RefreshMinimapHeader()
    return true
end
function M:RefreshMinimapHeader()
    local holder = self.minimapHeader
    if not holder or not holder:IsShown() then return false end

    local cfg = self:Config()

    if cfg.showLocation and type(GetMinimapZoneText) == "function" then
        local zone = GetMinimapZoneText()

        if holder.location.eqText ~= zone then
            holder.location.eqText = zone
            holder.location.text:SetText(zone or "")

            local pvp = getglobal("MinimapZoneText")

            if pvp and pvp.GetTextColor then
                holder.location.text:SetTextColor(pvp:GetTextColor())
            end
        end

        OB.ApplyFont(holder.location.text, headerFontSize(cfg), "map")
    end

    if cfg.showTime then

        local text = self:ClockText()

        if holder.clock.eqText ~= text then
            holder.clock.eqText = text
            holder.clock.text:SetText(text)
        end

        OB.ApplyFont(holder.clock.text, headerFontSize(cfg), "map")
    end

    self:RefreshMinimapCoords()
    return true
end
function M:RefreshMinimapCoords()
    local frame = self:MinimapCoordFrame()
    local text = frame and frame.text
    if not text then return false end

    local cfg = self:Config()
    local map = getglobal("Minimap")

    if not Owns() or not cfg.minimapCoordinates or not map then
        text:Hide()
        frame:Hide()
        return false
    end

    self:PlaceMinimapCoords()
    OB.ApplyFont(text, headerFontSize(cfg), "map")

    local x, y

    if type(GetPlayerMapPosition) == "function" then
        x, y = GetPlayerMapPosition("player")
    end

    if x and y and (x > 0 or y > 0) then
        text:SetText(format("%.1f, %.1f", x * 100, y * 100))
    else
        text:SetText("--, --")
    end

    if text.GetStringWidth then
        local width = text:GetStringWidth()
        if width and width > 0 then frame:SetWidth(width + 8) end
    end

    text:Show()
    frame:Show()

    if OB.MarkMovable then OB.MarkMovable(frame, "Minimap Coordinates") end

    return true
end
local MINIMAP_DIAMETER = {
    indoor  = { [0] = 300, 240, 180, 120, 80, 50 },
    outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
}
function M:DetectIndoors()
    if not Minimap or not Minimap.GetZoom or not Minimap.SetZoom then return nil end
    if type(GetCVar) ~= "function" then return nil end

    if self.probingIndoors then return nil end

    local zoom = Minimap:GetZoom()
    if type(zoom) ~= "number" then return nil end

    local inside = tonumber(OB.CVar("minimapInsideZoom"))
    local outside = tonumber(OB.CVar("minimapZoom"))
    if not inside then return nil end

    local probe = 0
    while probe == zoom or probe == inside or probe == outside do
        probe = probe + 1
    end

    self.probingIndoors = true
    self.probeUntil = (GetTime and GetTime() or 0) + 0.25
    Minimap:SetZoom(probe)
    local insideNow = tonumber(OB.CVar("minimapInsideZoom"))
    local outsideNow = tonumber(OB.CVar("minimapZoom"))
    Minimap:SetZoom(zoom)
    self.probingIndoors = nil

    if insideNow == probe then return true end
    if outsideNow == probe then return false end

    return nil
end
function M:MinimapIndoors()
    if type(GetCVar) ~= "function" or not Minimap or not Minimap.GetZoom then
        return false
    end

    local zoom = Minimap:GetZoom() or 0

    local key = zoom .. ":" .. tostring(OB.CVar("minimapInsideZoom"))
            .. ":" .. tostring(OB.CVar("minimapZoom"))

    if self.indoorsKey == key and self.indoorsIs ~= nil then
        return self.indoorsIs
    end

    local answer = self:DetectIndoors()

    if answer == nil then
        local inside = tonumber(OB.CVar("minimapInsideZoom"))
        local outside = tonumber(OB.CVar("minimapZoom"))

        if not inside then return false end
        if outside and inside == outside then return false end

        answer = (zoom == inside)
    end

    self.indoorsKey = key
    self.indoorsIs = answer

    return answer
end
local STOCK_MINIMAP = 140
local FACING_CHILD = 9
local function facingOf(child)
    if not child or not child.GetFacing then return nil end

    local ok, facing = pcall(child.GetFacing, child)
    if not ok or type(facing) ~= "number" then return nil end

    return facing
end
function M:Facing()
    -- One finder for the whole addon: the client's own answer if it has one,
    -- else the arrow model picked by its file name, never just any child.
    if Map.Facing then
        local ok, facing = pcall(Map.Facing)
        if ok and type(facing) == "number" then return facing end
    end
    if self.facingFrame then
        local facing = facingOf(self.facingFrame)
        if facing then return facing end
        self.facingFrame = nil
    end

    if not Minimap or not Minimap.GetChildren then return nil end

    local children = { Minimap:GetChildren() }

    local named = children[FACING_CHILD]

    if facingOf(named) then
        self.facingFrame = named
        return facingOf(named)
    end

    for i = 1, table.getn(children) do
        local child = children[i]

        if facingOf(child) then
            self.facingFrame = child
            return facingOf(child)
        end
    end

    return nil
end
function M:MinimapScale()
    if not Minimap or not Minimap.GetZoom or not Minimap.GetWidth then
        return nil
    end

    local zoom = Minimap:GetZoom() or 0
    local table_ = self:MinimapIndoors() and MINIMAP_DIAMETER.indoor
            or MINIMAP_DIAMETER.outdoor

    local diameter = table_[zoom]
    if not diameter or diameter <= 0 then return nil end

    local width = Minimap:GetWidth()
    if not width or width <= 0 then width = STOCK_MINIMAP end

    return width / diameter
end
function M:MinimapGroupUnits()
    local out = {}

    if type(GetNumRaidMembers) == "function" and (GetNumRaidMembers() or 0) > 0 then
        for i = 1, GetNumRaidMembers() do
            local unit = "raid" .. i
            if not UnitIsUnit(unit, "player") then table.insert(out, unit) end
        end
        return out
    end

    if type(GetNumPartyMembers) == "function" then
        for i = 1, (GetNumPartyMembers() or 0) do
            table.insert(out, "party" .. i)
        end
    end

    return out
end
function M:MinimapMarker(index)
    self.minimapMarkers = self.minimapMarkers or {}
    if self.minimapMarkers[index] then return self.minimapMarkers[index] end
    if not Minimap or not Minimap.CreateTexture then return nil end

    if not self.markerLayer then
        self.markerLayer = CreateFrame("Frame", nil, Minimap)
        self.markerLayer:SetAllPoints(Minimap)
        self.markerLayer:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 20)
    end

    local icon = self.markerLayer:CreateTexture(nil, "OVERLAY")
    icon:Hide()

    self.minimapMarkers[index] = icon
    return icon
end
function M:StyleMinimapBlips(hide)
    local map = getglobal("Minimap")
    if not map or type(map.SetBlipTexture) ~= "function" then return false end

    hide = hide and true or false

    -- The dots are drawn inside the scaled widget, so an enlarged minimap takes
    -- a sheet with them drawn smaller by the same amount.
    local size = Owns() and self:MinimapSize() or 140
    local step = math.floor(size / 10 + 0.5) * 10
    if step > 260 then step = 260 end

    local path = hide and GROUPLESS_BLIP or CLIENT_BLIP
    if step >= 150 then
        path = Map.root .. "Art\\Minimap\\" .. (hide and "blip-nogroup-" or "blip-") .. step
    end

    self.blipsHidden = hide
    if path == (self.blipPath or CLIENT_BLIP) then return true end

    map:SetBlipTexture(path)
    self.blipPath = path
    return true
end
function M:ForeignMinimapPins()
    local map = getglobal("Minimap")
    if not map or not map.GetChildren then return {} end

    local out = {}
    local children = { map:GetChildren() }

    for i = 1, table.getn(children) do
        local child = children[i]
        local kind = child and child.GetObjectType and child:GetObjectType()

        if kind == "Button" and child.GetName and not child:GetName()
                and child.IsShown and child:IsShown()
                and child.GetCenter and child.SetAlpha then
            table.insert(out, child)
        end
    end

    return out
end
function M:ThinMinimapPins()
    local cfg = self:Config()
    self.thinnedPins = self.thinnedPins or {}

    if not Owns() or not cfg.thinPins then
        return self:RestoreMinimapPins()
    end

    local spacing = tonumber(cfg.pinSpacing) or 12
    if spacing < 1 then spacing = 1 end
    spacing = spacing / self:MinimapZoomFactor()

    local pins = self:ForeignMinimapPins()
    local keptX, keptY, dim = {}, {}, {}
    local kept = 0

    for pass = 1, 2 do
        for i = 1, table.getn(pins) do
            local pin = pins[i]
            local faded = self.thinnedPins[pin] and true or false

            if faded == (pass == 2) then
                local x, y = pin:GetCenter()

                if x and y then
                    local reach = faded and (spacing + 2) or spacing
                    local crowded = false

                    for k = 1, kept do
                        local dx, dy = x - keptX[k], y - keptY[k]
                        if (dx * dx) + (dy * dy) < reach * reach then
                            crowded = true
                            break
                        end
                    end

                    if crowded then
                        dim[pin] = true
                    else
                        kept = kept + 1
                        keptX[kept], keptY[kept] = x, y
                    end
                end
            end
        end
    end

    for pin in pairs(self.thinnedPins) do
        if not dim[pin] then
            if pin.SetAlpha then pin:SetAlpha(1) end
            if pin.EnableMouse then pin:EnableMouse(true) end
            self.thinnedPins[pin] = nil
        end
    end

    local faded = 0
    for pin in pairs(dim) do

        pin:SetAlpha(0)
        if pin.EnableMouse then pin:EnableMouse(false) end
        self.thinnedPins[pin] = true
        faded = faded + 1
    end

    return faded
end
function M:RestoreMinimapPins()
    if not self.thinnedPins then return 0 end

    local restored = 0
    for pin in pairs(self.thinnedPins) do
        if pin and pin.SetAlpha then pin:SetAlpha(1) end
        if pin and pin.EnableMouse then pin:EnableMouse(true) end
        self.thinnedPins[pin] = nil
        restored = restored + 1
    end

    return restored
end
function M:RefreshMinimapMarkers()
    local cfg = self:Config()
    local on = Owns() and cfg.replacePlayerIcons

    local units = on and self:MinimapGroupUnits() or {}
    local scale = on and self:MinimapScale() or nil

    local size = tonumber(cfg.playerIconSize) or 13
    if size < 8 then size = 8 end
    if size > 48 then size = 48 end

    local k = self:MinimapZoomFactor()
    size = size / k
    self:KeepMinimapChrome()
    self:KeepMinimapPins()
    self:KeepQuestieButton()
    self:RaisePlayerArrow()

    local radius = Minimap and Minimap.GetWidth and ((Minimap:GetWidth() or 0) / 2) or 0

    local rotate = OB.CVar("rotateMinimap") == "1"

    local facing
    if rotate then
        facing = self:Facing()
        -- A rotating minimap with no known heading would draw every icon
        -- turned wrong and swing as you turn: draw none, the client's dots stay.
        if not facing then scale = nil end
    end

    local drawn = 0

    local missing = 0

    local px, py

    if type(UnitPosition) == "function" then
        local ok
        ok, px, py = pcall(UnitPosition, "player")
        if not ok or type(px) ~= "number" then px, py = nil, nil end
    end

    if scale then
        for i = 1, table.getn(units) do
            local unit = units[i]
            local east, north = self:UnitOffsetYards(unit, px, py)

            if not east then missing = missing + 1 end

            if east and UnitExists(unit) then
                local x, y = east * scale, north * scale

                if facing then
                    local s, c = math.sin(facing), math.cos(facing)
                    x, y = (x * c) - (y * s), (x * s) + (y * c)
                end

                if math.sqrt((x * x) + (y * y)) + (size / 2) <= radius then
                    drawn = drawn + 1
                    local icon = self:MinimapMarker(drawn)

                    if icon then

                        local texture = OB.PlayerMapIcon(OB.UnitClassToken(unit))

                        if icon.eqTexture ~= texture or icon.eqSize ~= size then
                            icon:SetWidth(size)
                            icon:SetHeight(size)
                            icon:SetTexture(texture)
                            OB.SetPlayerIconCoords(icon, true)
                            if icon.SetVertexColor then
                                icon:SetVertexColor(1, 1, 1, 1)
                            end
                            icon.eqTexture, icon.eqSize = texture, size
                        end

                        if icon.eqX == nil
                                or math.abs(icon.eqX - x) >= 0.05
                                or math.abs(icon.eqY - y) >= 0.05 then
                            icon:ClearAllPoints()
                            icon:SetPoint("CENTER", Minimap, "CENTER", x, y)
                            icon.eqX, icon.eqY = x, y
                        end

                        icon:Show()
                    end

                    if self.blipMatch then
                        local other = self:MinimapScaleOther()
                        local mark = other and self:MatchMarker(drawn)

                        if mark then
                            local mx, my = east * other, north * other

                            if facing then
                                local s, c = math.sin(facing), math.cos(facing)
                                mx, my = (mx * c) - (my * s), (mx * s) + (my * c)
                            end

                            mark:SetWidth(size)
                            mark:SetHeight(size)
                            OB.SetPlayerIconCoords(mark, true)
                            mark:ClearAllPoints()
                            mark:SetPoint("CENTER", Minimap, "CENTER", mx, my)
                            mark:Show()
                        end
                    end
                end
            end
        end
    end

    local pool = self.minimapMarkers or {}
    for i = drawn + 1, table.getn(pool) do pool[i]:Hide() end

    local matches = self.matchMarkers or {}
    for i = (self.blipMatch and drawn or 0) + 1, table.getn(matches) do
        matches[i]:Hide()
    end

    local hide = on and scale and missing == 0
            and table.getn(units) > 0

    self:StyleMinimapBlips(hide)

    return drawn
end
function OB.MinimapElsewhere()
    local eqmaps = getglobal("OpenMapOcto")
    return eqmaps and eqmaps.Mini and eqmaps.Mini.Owns() and true or false
end

---------------------------------------------------------------------------
-- where the group is
---------------------------------------------------------------------------

-- World positions (UnitPosition) come first; map positions are the fallback for a
-- client that has none. SuperWoW and ClassicAPI both
-- define it with the axes in opposite orders, told apart by the value count.
local nextSelect = 0

local function FromWorld(unit)
    local pn, pw = Map.NorthWest("player")
    local un, uw = Map.NorthWest(unit)
    if not (pn and un) then return nil end
    return pw - uw, un - pn -- east, north
end

function M:UnitOffsetYards(unit)
    -- World positions are exact and update every frame, but they are only
    -- believed while the map positions (coarse, always this unit's) agree to
    -- within a short walk. A client that answers a member with the player's own
    -- position, or keeps the player's frozen, gives an offset that does not
    -- change as you move: the icon rides on the player arrow.
    local east, north = FromWorld(unit)
    -- the client goes on moving a member it has lost sight of, without end: only
    -- the server's map position is any good for one of those
    if (UnitIsVisible and not UnitIsVisible(unit)) or (UnitIsConnected and not UnitIsConnected(unit)) then
        east, north = nil, nil
    end
    local mapEast, mapNorth
    if Map.UnitOffset then
        local now = GetTime()
        if now >= nextSelect then
            nextSelect = now + 1
            if Map.ReadPlayer then Map.ReadPlayer() end    -- keeps the zone selected
        end
        mapEast, mapNorth = Map.UnitOffset(unit)
    end
    if east and mapEast then
        local dx, dy = east - mapEast, north - mapNorth
        if dx * dx + dy * dy > 30 * 30 then return mapEast, mapNorth end
        return east, north
    end
    -- nothing to check it against: a member further than you can see has run away
    if east and east * east + north * north <= 250 * 250 then return east, north end
    return mapEast, mapNorth
end

---------------------------------------------------------------------------
-- running it
---------------------------------------------------------------------------

local Mini = {module = M, Owns = Owns}
Map.Mini = Mini

-- Settings come over from Classic Overhaul once.
function Mini.Import()
    local config = M:Config()
    local eco = EqUI or EquadisClassicOverhaul
    local old = eco and eco.profile and eco.profile.modules and eco.profile.modules.map
    if config.imported or not old then return end
    config.imported = true
    local keys = {"headerPosition", "coordPosition", "minimapPosition"}
    for key in pairs(defaults) do table.insert(keys, key) end
    for _, key in ipairs(keys) do
        if old[key] ~= nil then
            if type(old[key]) == "table" then
                local copy = {}
                for k, v in pairs(old[key]) do copy[k] = v end
                config[key] = copy
            else
                config[key] = old[key]
            end
        end
    end
end

local running = false

function Mini.Apply()
    if not Owns() then
        if running then
            running = false
            M:RestoreMinimapPins()
            M:ReleaseMinimapButtons()
            if M.minimapToggle then M.minimapToggle:Hide() end
            M:StyleMinimapBlips(false)
            M:RefreshMinimapMarkers()
            M:RestoreMinimapShape()
            M:RestoreMinimapFurniture()
            Say("type /reload to put the old minimap back completely.")
        end
        return
    end
    running = true
    M:ApplyMinimapHeader()
    M:StyleMinimapShape()
    M:StyleMinimapSize()
    M:StyleMinimapBox()
    M:StyleMinimapFurniturePositions()
    M:StyleMinimapWheel()
    M:StyleMinimapParts()
    M:CollectMinimapButtons()
    M:PlaceMinimap()
end

function Mini.Unlock(on)
    if not Owns() then return end
    OB.profile.locked = not on
    M:SetMinimapMovable(on)
    M:ApplyHeaderMouse(on)
end

function Mini.Unlocked()
    return OB.profile.locked == false
end

local watcher = CreateFrame("Frame")
for _, name in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
                       "ZONE_CHANGED_INDOORS", "MINIMAP_ZONE_CHANGED", "MINIMAP_UPDATE_ZOOM"}) do
    watcher:RegisterEvent(name)
end
watcher:SetScript("OnEvent", function()
    if event == "MINIMAP_UPDATE_ZOOM" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
        if not M.probeUntil or GetTime() >= M.probeUntil then M.indoorsKey, M.indoorsIs = nil, nil end
    end
    if event == "PLAYER_ENTERING_WORLD" then
        M.indoorsKey, M.indoorsIs = nil, nil
        Mini.Import()
        Mini.Apply()
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        Mini.Apply()
    elseif running and event ~= "MINIMAP_UPDATE_ZOOM" then
        M:RefreshMinimapHeader()
    end
end)

local ticker = CreateFrame("Frame")
local quick, slow, tray = 0, 0, 0
ticker:SetScript("OnUpdate", function()
    if not running then return end
    local now = GetTime()
    M:RefreshMinimapMarkers()
    if now >= quick then
        quick = now + 0.25
        M:ThinMinimapPins()
        M:RefreshMinimapHeader()
        M:RefreshHeaderGlyphs()
    end
    if now >= slow then
        slow = now + 0.5
        M:CollectLateArrivals()
        M:ReclaimMinimapButtons()
    end
    if M.minimapTray and M.minimapTray:IsShown() and now >= tray then
        tray = now + 0.5
        M:CollectMinimapButtons()
    end
end)
