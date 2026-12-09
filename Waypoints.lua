-- Draws the waypoints set with Equadis' Classic Overhaul on the continuous map,
-- and lets Ctrl-click set one. They live in EquadisClassicOverhaulDB.waypoints
-- by zone name, as fractions of the zone.
local Map, Data = OpenMapOcto, OpenMapOctoData
local len = table.getn

local pins, byName = {}, nil
local dirty, wrapped, nextCheck = false, false, 0
local maxPins = 64

local function Module()
    local eco = EquadisClassicOverhaul
    local w = eco and eco.modules and eco.modules.waypoints
    if w and w.Store and eco.ModuleEnabled and eco.ModuleEnabled("waypoints") then return w end
    return nil
end

local function Area(name)
    if not byName then
        byName = {}
        for _, area in pairs(Data.zones) do byName[area.name] = area end
    end
    return byName[name]
end

local function Pin(index, w)
    local pin = pins[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(18)
        pin:SetHeight(18)
        pin.on = false
        pin.icon = pin:CreateTexture(nil, "OVERLAY")
        pin.icon:SetAllPoints(pin)
        pin.icon:SetTexture("Interface\\WorldMap\\WorldMapPartyIcon")
        pin:EnableMouse(true)
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pin:SetScript("OnEnter", function()
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            GameTooltip:SetText(pin.point.name or "Waypoint", 1, .82, 0)
            GameTooltip:AddLine(pin.zone, .8, .8, .8)
            GameTooltip:AddLine("Right-click for options", .6, .6, .6)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        if w.AttachMenu then w:AttachMenu(pin) end
        pins[index] = pin
    end
    return pin
end

function Map.DrawWaypoints(toScreen, view)
    local w = Module()
    local used = 0
    local store = w and w:Store()
    if store then
        local active = w.active
        for zone, list in pairs(store) do
            local area = Area(zone)
            if area then
                for _, point in ipairs(list) do
                    if used < maxPins then
                        local wx, wy = area.x + point.x * area.w, area.y + point.y * area.h
                        local x, y = toScreen(wx, wy)
                        if x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8
                           and not (Map.Covered and Map.Covered(wx, wy)) then
                            used = used + 1
                            local pin = Pin(used, w)
                            pin.point, pin.zone = point, zone
                            pin:SetFrameLevel(Map.top:GetFrameLevel() + 9)
                            if point == active then pin.icon:SetVertexColor(1, .82, 0)
                            else pin.icon:SetVertexColor(.6, .6, .6) end
                            pin:ClearAllPoints()
                            pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                            if not pin.on then pin.on = true pin:Show() end
                        end
                    end
                end
            end
        end
    end
    for i = used + 1, len(pins) do
        if pins[i].on then pins[i].on = false pins[i]:Hide() end
    end
end

-- Ctrl-click on the map sets a waypoint in the zone under the cursor.
function Map.CanvasClick(button)
    local w = Module()
    if not (w and IsControlKeyDown and IsControlKeyDown()) then return end
    local cfg = w.Config and w:Config()
    if not (cfg and cfg.mapClick) then return end
    if cfg.mapClickButton == "left" and button == "RightButton" then return end
    if cfg.mapClickButton == "right" and button == "LeftButton" then return end
    local x, y = Map.CursorWorld()
    local best
    for _, area in pairs(Data.zones) do
        if x >= area.x and x <= area.x + area.w and y >= area.y and y <= area.y + area.h
           and (not best or area.w < best.w) then
            best = area
        end
    end
    if not best then return end
    w:Add((x - best.x) / best.w * 100, (y - best.y) / best.h * 100, nil, best.name)
    dirty = true
end

-- The overhaul redraws its own pins whenever the list changes; hear about it.
local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function()
    if not wrapped then
        local w = Module()
        if w and w.ApplyMapPin then
            wrapped = true
            local original = w.ApplyMapPin
            w.ApplyMapPin = function(self, a)
                dirty = true
                return original(self, a)
            end
        end
        return
    end
    if dirty and GetTime() >= nextCheck and OpenMapOctoFrame and OpenMapOctoFrame:IsShown() then
        dirty, nextCheck = false, GetTime() + 0.2
        if Map.Redraw then Map.Redraw() end
    end
end)
Map.wpPins = pins
