-- Casts pfQuest's world map nodes onto the continuous map. pfQuest keeps them
-- in pfMap.nodes[addon][zoneId]["x|y"][title] with x and y as percentages of
-- the zone; the art, colours and tooltips all come from pfQuest and its settings.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, len = table.insert, table.getn
local floor = math.floor

local maxPins, spacing = 1000, 6
local pins, byName, spots, wrapped = {}, nil, {}, false
local dirty, nextCheck, stamp = false, 0, 0
local taken = {}

local function Shown()
    return not (type(OpenMapOctoIcons) == "table" and OpenMapOctoIcons.hidden)
end

local function Zone(id)
    if not byName then
        byName = {}
        for _, area in pairs(Data.zones) do byName[area.name] = area end
    end
    local names = pfDB and pfDB["zones"] and pfDB["zones"]["loc"]
    return names and byName[names[id] or ""] or nil
end

local function Spot(coords)
    local spot = spots[coords]
    if spot == nil then
        local _, _, x, y = string.find(coords, "([%d%.]+)|([%d%.]+)")
        spot = x and {tonumber(x) / 100, tonumber(y) / 100} or false
        spots[coords] = spot
    end
    return spot
end

-- The entry pfQuest would show for a node: the one on the highest layer.
local function Best(node)
    local best, bestTitle
    for title, tab in pairs(node) do
        if tab.spawn and (not best or (tab.layer or 0) > (best.layer or 0)) then
            best, bestTitle = tab, title
        end
    end
    return best, bestTitle
end

local function Enter(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_LEFT")
    local tab = pin.tab
    GameTooltip:SetText(tab.spawn or UNKNOWN, .3, 1, .8)
    if pfQuest_Loc then
        GameTooltip:AddDoubleLine(pfQuest_Loc["Level"] .. ":", tab.level or UNKNOWN, .8, .8, .8, 1, 1, 1)
        GameTooltip:AddDoubleLine(pfQuest_Loc["Type"] .. ":", tab.spawntype or UNKNOWN, .8, .8, .8, 1, 1, 1)
        GameTooltip:AddDoubleLine(pfQuest_Loc["Respawn"] .. ":", tab.respawn or UNKNOWN, .8, .8, .8, 1, 1, 1)
    end
    for _, meta in pairs(pin.node) do
        if pfMap.ShowTooltip then pfMap:ShowTooltip(meta, GameTooltip) end
    end
    GameTooltip:Show()
end

local function Pin(index)
    local pin = pins[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin:SetWidth(14)
        pin:SetHeight(14)
        pin.on = false
        pin.tex = pin:CreateTexture(nil, "BACKGROUND")
        pin.tex:SetAllPoints(pin)
        pin.pic = pin:CreateTexture(nil, "ARTWORK")
        pin.pic:SetPoint("TOPLEFT", pin, "TOPLEFT", 1, -1)
        pin.pic:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", -1, 1)
        pin:EnableMouse(true)
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pin:SetScript("OnEnter", function() Enter(pin) end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pins[index] = pin
    end
    return pin
end

local function Dress(pin, node, tab, title)
    pin.node, pin.tab = node, tab
    local layer = tab.layer or 0
    pin:SetFrameLevel(Map.top:GetFrameLevel() + 2 + layer)
    local size = (tab.cluster or layer == 4) and 18 or 14
    if pin.c_size ~= size then pin.c_size = size pin:SetWidth(size) pin:SetHeight(size) end
    if tab.texture then
        pin.tex:SetTexture(tab.texture)
        local v = tab.vertex
        if v and (v[1] > 0 or v[2] > 0 or v[3] > 0) then pin.tex:SetVertexColor(v[1], v[2], v[3], 1)
        else pin.tex:SetVertexColor(1, 1, 1, 1) end
        pin.pic:Hide()
    else
        local key = tab.title or title
        if pfQuest_config and pfQuest_config["spawncolors"] == "1" then key = tab.spawn or key end
        local r, g, b = 1, 1, 1
        if pfMap.str2rgb then r, g, b = pfMap.str2rgb(key) end
        local art = pfQuestConfig and pfQuestConfig.path or "Interface\\AddOns\\pfQuest"
        local cut = pfQuest_config and pfQuest_config["cutoutworldmap"] == "1"
        pin.tex:SetTexture(art .. (cut and "\\img\\nodecut" or "\\img\\node"))
        pin.tex:SetVertexColor(r, g, b, 1)
        local icon = (pfQuest and pfQuest.icons and pfQuest.icons[title]) or tab.icon
        if icon then pin.pic:SetTexture(icon) pin.pic:Show() else pin.pic:Hide() end
    end
end

function Map.DrawPfQuest(toScreen, view)
    if not (pfMap and pfMap.nodes) then return end
    stamp = stamp + 1
    local used = 0
    if Shown() and Map.ZoneAlpha(view.scale) > 0.3 then
        for _, zones in pairs(pfMap.nodes) do
            for id, list in pairs(zones) do
                local area = Zone(id)
                if area then
                    local x0, y0 = toScreen(area.x, area.y)
                    local w, h = area.w * view.scale, area.h * view.scale
                    if x0 < view.w and y0 < view.h and x0 + w > 0 and y0 + h > 0 then
                        for coords, node in pairs(list) do
                            local at = Spot(coords)
                            if at and used < maxPins then
                                local x, y = x0 + at[1] * w, y0 + at[2] * h
                                local wx, wy = area.x + at[1] * area.w, area.y + at[2] * area.h
                                if x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8 then
                                    -- by place on the map, so zoom changes nothing
                                    local cell = floor(wx * Map.maxScale / spacing) * 10000000
                                                 + floor(wy * Map.maxScale / spacing)
                                    local tab, title = Best(node)
                                    if tab and (taken[cell] ~= stamp or tab.texture) then
                                        taken[cell] = stamp
                                        used = used + 1
                                        local pin = Pin(used)
                                        Dress(pin, node, tab, title)
                                        pin:ClearAllPoints()
                                        pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                                        if not pin.on then pin.on = true pin:Show() end
                                    end
                                end
                            end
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

-- pfQuest rebuilds its nodes whenever quests change; hear about it.
local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function()
    if not wrapped then
        if pfMap and pfMap.UpdateNodes then
            wrapped = true
            -- pfQuest may have built its nodes before this hook existed: draw once now.
            dirty = true
            local original = pfMap.UpdateNodes
            pfMap.UpdateNodes = function(self, a, b)
                dirty = true
                return original(self, a, b)
            end
        end
        return
    end
    if dirty and GetTime() >= nextCheck and OpenMapOctoFrame and OpenMapOctoFrame:IsShown() then
        dirty, nextCheck = false, GetTime() + 0.3
        if Map.Redraw then Map.Redraw() end
    end
end)
Map.pfPins = pins
