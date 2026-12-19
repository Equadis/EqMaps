-- Casts Questie-Octo's world map icons onto the continuous map. Which icons
-- show, their art and their tooltips all come from Questie and its settings.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, len = table.insert, table.getn
local floor = math.floor

-- A zone narrower than this on screen shows only quest givers and turn-ins, as
-- Questie does on its continent maps.
local detailAt = 500
local maxPins, spacing = 1500, 9

local cache, pins = {}, {}
local dirty, button = false, nil

local function Shown()
    return not (type(OpenMapOctoIcons) == "table" and OpenMapOctoIcons.hidden)
end

local services = {
    auctioneer = "showMapAuctioneer", banker = "showMapBanker", flightMaster = "showMapFlightMaster",
    mailbox = "showMapMailbox", battlemaster = "showMapBattlemaster", innkeeper = "showMapInnkeeper",
    repair = "showMapRepair", spiritHealer = "showMapSpiritHealer", stableMaster = "showMapStableMaster",
    vendor = "showMapVendor", rareMob = "showMapRareMonsters",
}

local function Setting(key)
    return QuestieOcto.MinimapSettings:Get(key) and true or false
end

-- Quest icons follow Questie-Octo's world map filters and this map's own
-- switches. Townsfolk are drawn by Icons.lua, and meeting stones by the
-- dungeon markers.
local function Enabled(role)
    if role == "meetingStone" or services[role] then return false end
    if not Setting("enableMapIcons") then return false end
    if Map.IconOn then
        local kind = (role == "available" or role == "turnin" or role == "itemStart") and role or "objective"
        if not Map.IconOn(kind) then return false end
    end
    if role == "itemStart" then
        return Setting("enableAvailable") and Setting("showItemStartQuests") and Setting("showItemStartMap")
    elseif role == "available" then
        return Setting("enableAvailable")
    elseif role == "turnin" then
        return Setting("enableTurnins")
    end
    return Setting("enableObjectives")
end

local function OnOverview(node)
    local role = node.role
    if role ~= "available" and role ~= "turnin" and role ~= "itemStart" then return false end
    if role == "turnin" then
        if not Setting("showCompletedQuestsWorldMap") then return false end
    elseif not Setting("showAvailableQuestsWorldMap") then
        return false
    end
    if node.pvp or node.repeatable or node.event then return Setting("showSpecialQuestsWorldMap") end
    return true
end

-- Some zones share coordinates with an instance; keep the outdoor sources.
local function Outdoors(mapID, node, x, y)
    for _, name in ipairs({"SharedInstanceContext", "KarazhanContext", "GnomereganContext"}) do
        local module = QuestieOcto[name]
        if module and module:IsSharedArea(mapID) then return module:NodeAllowed(node, nil, x, y) end
    end
    return true
end

local function NodeItem(area, desc)
    local item, best
    for _, entry in ipairs(desc.entries or {}) do
        local node = entry.node
        if node and Enabled(node.role) and not (node.pvp and not Setting("showPvPRelatedQuests"))
           and Outdoors(area.id, node, desc.x, desc.y) then
            if not item then item = {entries = {}, count = 1} end
            local key = tostring(node.questID) .. ":" .. tostring(node.role) .. ":" .. tostring(node.sourceKind)
                .. ":" .. tostring(node.sourceID) .. ":" .. tostring(node.itemID or 0)
            item.entries[key] = {node = node}
            if (entry.clusterCount or 1) > item.count then item.count = entry.clusterCount end
            local priority = QuestieOcto.Map:GetVisualPriority(node)
            if not best or priority > best then
                best = priority
                item.node, item.priority = node, priority
                item.full = entry.kind == "objectiveFull" or entry.kind == "itemStartFull"
            end
            if OnOverview(node) then item.overview = true end
        end
    end
    return item
end

local function AreaItem(desc)
    local found = desc.area
    if not found or found.preparedMapContext or not Enabled("itemStart") then return end
    local quest = QuestieOcto.QuestModel:Get(found.questID)
    local pvp = quest and quest.pvp and true or false
    if pvp and not Setting("showPvPRelatedQuests") then return end
    local node = {role = "itemStart", questID = found.questID, pvp = pvp,
                  repeatable = quest and quest.presentationRepeatable and true or false,
                  sourceKind = "area", sourceName = found.displayName}
    return {entries = {}, count = found.n, node = node, found = found,
            priority = QuestieOcto.Map:GetVisualPriority(node), overview = OnOverview(node)}
end

local function Collect(area, list, plan)
    for _, desc in ipairs(plan or {}) do
        local item, x, y
        if desc.type == "itemStartArea" then
            item = AreaItem(desc)
            if item then x, y = desc.area.x, desc.area.y end
        elseif desc.type == "nodeSlot" and not desc.preparedMapContext then
            item = NodeItem(area, desc)
            x, y = desc.x, desc.y
        end
        if item and x and y then
            item.zoneX, item.zoneY = x, y
            item.x, item.y = Map.Project(area, x / 100, y / 100)
            insert(list, item)
        end
    end
end

-- Returns the zone's icons, or nil and whether Questie still has to prepare it.
local function Zone(area, mayBuild)
    local list = cache[area.id]
    if list then return list end
    local prepared = QuestieOcto.PreparedMap
    -- Questie-Octo can be only part loaded for a while at login.
    if not (prepared and prepared.Get and QuestieOcto.Nodes and QuestieOcto.MinimapSettings) then return nil, false end
    local plan = prepared:Get(area.id)
    if not plan then
        local byMap = QuestieOcto.Nodes.byMap
        if not (QuestieOcto.Nodes.ready and byMap and byMap[area.id]) then return nil, false end
        if not mayBuild then return nil, true end
        prepared:BuildMap(area.id)
        plan = prepared:Get(area.id)
        if not plan then return nil, false end
    end
    list = {}
    Collect(area, list, plan)
    Collect(area, list, prepared:GetWorldItemStarts(area.id))
    cache[area.id] = list
    return list
end

local function Pin(index, pool, parent)
    pool = pool or pins
    local pin = pool[index]
    if not pin then
        pin = CreateFrame("Button", nil, parent or Map.top)
        pin:SetWidth(16)
        pin:SetHeight(16)
        pin.on = false
        pin.texture = pin:CreateTexture(nil, "OVERLAY")
        pin.texture:SetAllPoints(pin)
        pin:EnableMouse(true)
        pin:RegisterForClicks("LeftButtonUp")
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pin:SetScript("OnEnter", function() QuestieOcto.Tooltips:Show(pin) end)
        pin:SetScript("OnLeave", function() QuestieOcto.Tooltips:Hide(pin) end)
        -- Shift-click opens the quest in Questie's browser, as on its own map.
        pin:SetScript("OnClick", function()
            local research = QuestieOcto.QuestResearch
            if research and research.OpenQuest and IsShiftKeyDown and IsShiftKeyDown() and pin.questID then
                QuestieOcto.Tooltips:Hide(pin)
                research:OpenQuest(pin.questID)
            end
        end)
        pool[index] = pin
    end
    return pin
end

local function Dress(pin, item)
    local node = item.node
    if pin.item ~= item then
        QuestieOcto.Tooltips:Hide(pin)
        pin.item = item
        pin.entries, pin.itemStartArea, pin.clusterCount = item.entries, item.found, item.count
        pin.role, pin.questID, pin.sourceKind, pin.sourceID = node.role, node.questID, node.sourceKind, node.sourceID
        pin.event, pin.pvp, pin.repeatable = node.event, node.pvp and true or false, node.repeatable and true or false
        pin.displayName = node.sourceName or "Quest source"
        pin.x, pin.y = item.zoneX, item.zoneY
        pin.fullNode, pin.fullNodeNode = nil, nil
        local visuals = QuestieOcto.Visuals
        if visuals then visuals:ClearPin(pin, 1) end
        pin.texture:SetTexture(QuestieOcto.Map:GetTextureForNode(node))
        pin.texture:SetDrawLayer("OVERLAY", QuestieOcto.Map:GetDrawSublevelForRole(node.role))
        if visuals then
            visuals:ApplyPin(pin, node, false, 1)
            if item.full then visuals:ApplyFullNode(pin, node, false, 1) end
        end
        QuestieOcto.Map:ResizePin(pin)
    end
    -- the main map is laid out on first opening; a ground can be opened before that
    -- ever happens, and levels its pins itself
    if Map.top then
        pin:SetFrameLevel(Map.top:GetFrameLevel() + 1 + QuestieOcto.Map:GetFrameLevelBandForRole(node.role))
    end
end

-- Pins follow their items from frame to frame, so zooming only moves them.
local picked, stamp, taken = {}, 0, {}

-- Interiors whose ground lies over the outdoor map: Questie keeps their quests
-- under the interior's own area (Zul'Farrak 1176; 978 is the outdoor subzone), on the same page as Dungeons.lua draws.
Map.instanceAreas = {
    {id = 1176, name = "Zul'Farrak", world = 1, x = 2108, y = 5948, w = 1383, h = 923},
}

-- Quest givers, turn-ins and objectives come from Questie-Octo's data and are
-- drawn here, as on its own map.
local drawQuests = true

-- Two icons of one giver or objective, or any two within a few pixels, are one
-- icon: a pin is not drawn where another stands, or near another of the same
-- source (a giver with spawn points close together).
local radius, sameRadius = 12, 40
local grid, gridStamp, from, fromStamp = {}, {}, {}, {}

local function pick_node(item) return item.node end

local function Source(node)
    if not node then return nil end
    return tostring(node.sourceKind) .. ":" .. tostring(node.sourceID or node.questID)
        .. ":" .. tostring(node.role) .. ":" .. tostring(node.questID)
end

local function Crowded(x, y, key)
    local cx, cy = floor(x / radius), floor(y / radius)
    for ax = cx - 1, cx + 1 do
        for ay = cy - 1, cy + 1 do
            local c = ax * 10000000 + ay
            if gridStamp[c] == stamp then
                local list = grid[c]
                for i = 1, len(list), 2 do
                    local dx, dy = list[i] - x, list[i + 1] - y
                    if dx * dx + dy * dy < radius * radius then return true end
                end
            end
        end
    end
    if key and fromStamp[key] == stamp then
        local list = from[key]
        for i = 1, len(list), 2 do
            local dx, dy = list[i] - x, list[i + 1] - y
            if dx * dx + dy * dy < sameRadius * sameRadius then return true end
        end
    end
    return false
end

local function Take(x, y, key)
    local c = floor(x / radius) * 10000000 + floor(y / radius)
    if gridStamp[c] ~= stamp then
        gridStamp[c] = stamp
        grid[c] = grid[c] or {}
        for i = len(grid[c]), 1, -1 do grid[c][i] = nil end
    end
    insert(grid[c], x) insert(grid[c], y)
    if key then
        if fromStamp[key] ~= stamp then
            fromStamp[key] = stamp
            from[key] = from[key] or {}
            for i = len(from[key]), 1, -1 do from[key][i] = nil end
        end
        insert(from[key], x) insert(from[key], y)
    end
end

function Map.DrawQuestie(toScreen, view)
    if not QuestieOcto then return end
    stamp = stamp + 1
    local used = 0
    if drawQuests and Shown() then
        local visible, builds = {}, 2
        local every = {}
        for _, area in pairs(Data.zones) do insert(every, area) end
        for _, area in ipairs(Map.instanceAreas) do insert(every, area) end
        for _, area in ipairs(every) do
            local x, y = toScreen(area.x, area.y)
            local w, h = area.w * view.scale, area.h * view.scale
            if x < view.w and y < view.h and x + w > 0 and y + h > 0 then
                local detailed = Map.referenceWidth * view.scale >= detailAt
                local list, waiting = Zone(area, detailed and builds > 0)
                if list then
                    insert(visible, {list = list, detail = detailed})
                elseif waiting and detailed then
                    if builds > 0 then builds = builds - 1 else dirty = true end
                end
            end
        end
        -- Pickups and turn-ins claim their spot first.
        for pass = 1, 2 do
            for _, zone in ipairs(visible) do
                for _, item in ipairs(zone.list) do
                    if used < maxPins and (item.priority >= 400) == (pass == 1)
                       and (zone.detail or item.overview) then
                        local x, y = toScreen(item.x, item.y)
                        if x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8 then
                            local key = Source(pick_node(item))
                            -- Thinned by distance on the map, not on screen, so the
                            -- same icons show at every zoom: as at the closest one.
                            local mx, my = item.x * Map.maxScale, item.y * Map.maxScale
                            if not Crowded(mx, my, key) then
                                Take(mx, my, key)
                                used = used + 1
                                local pick = picked[used]
                                if not pick then pick = {} picked[used] = pick end
                                pick.item, pick.x, pick.y = item, x, y
                            end
                        end
                    end
                end
            end
        end
    end
    -- Items that had a pin last time keep it.
    for i = 1, used do
        local pick = picked[i]
        local pin = pick.item.pin
        if pin and pin.item == pick.item and pin.stamp ~= stamp then
            pin.stamp = stamp
            pick.pin = pin
        else
            pick.pin = nil
        end
    end
    local free = 1
    for i = 1, used do
        local pick = picked[i]
        local pin = pick.pin
        if not pin then
            while pins[free] and pins[free].stamp == stamp do free = free + 1 end
            pin = Pin(free)
            pin.stamp = stamp
            pick.item.pin = pin
            Dress(pin, pick.item)
        else
            Dress(pin, pick.item)
        end
        pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", pick.x, -pick.y)
        if not pin.on then pin.on = true pin:Show() end
    end
    for i = 1, len(pins) do
        local pin = pins[i]
        if pin.stamp ~= stamp and pin.on then
            pin.on = false
            pin.item = nil
            pin:Hide()
        end
    end
end

-- A zone that is a world of its own has no place on the continent map: its
-- icons go on the window that shows it. spot turns zone percent into window
-- pixels, or nil when off the page. No area hides them.
local groundPins = {}
function Map.DrawQuestieGround(areaID, window, spot)
    local used = 0
    if areaID and window and QuestieOcto and Shown() then
        local list = Zone({id = areaID, x = 0, y = 0, w = 1, h = 1}, true)
        stamp = stamp + 1
        for pass = 1, 2 do
            for _, item in ipairs(list or {}) do
                if (item.priority >= 400) == (pass == 1) then
                    local x, y = spot(item.zoneX, item.zoneY)
                    local key = x and Source(item.node)
                    -- zone percent on a page some 2000 by 1400, whatever the zoom
                    local mx, my = item.zoneX * 20, item.zoneY * 14
                    if x and not Crowded(mx, my, key) then
                        Take(mx, my, key)
                        used = used + 1
                        local pin = groundPins[used]
                        if not pin then
                            pin = Pin(used, groundPins, window)
                            pin:SetScript("OnDragStart", nil)
                            pin:SetScript("OnDragStop", nil)
                        end
                        Dress(pin, item)
                        pin:SetFrameLevel(window:GetFrameLevel() + 2)
                        pin:ClearAllPoints()
                        pin:SetPoint("CENTER", window, "TOPLEFT", x, -y)
                        pin.on = true
                        pin:Show()
                    end
                end
            end
        end
    end
    for i = used + 1, len(groundPins) do
        if groundPins[i].on then
            groundPins[i].on = false
            groundPins[i].item = nil
            groundPins[i]:Hide()
        end
    end
end

function Map.ResetIcons()
    cache, dirty = {}, false
    for i = 1, len(pins) do
        pins[i].item = nil
        pins[i].on = false
        pins[i]:Hide()
    end
end

--[[ Questie-Octo may finish loading after this file (or build its database
     well after login), so the hookup is retried until it is there instead of
     being given up on once at load. ]]--
local hooked = false
local function Hook()
    if hooked then return true end
    if not (QuestieOcto and QuestieOcto.RegisterMessage and OpenMapOctoFrame) then return false end
    hooked = true
    cache, dirty = {}, true

    local watcher = {}
    function watcher:Prepared(mapID)
        cache[tonumber(mapID) or 0] = nil
        dirty = true
    end
    function watcher:Changed()
        cache, dirty = {}, true
    end
    QuestieOcto:RegisterMessage("PREPARED_MAP_READY", watcher, "Prepared")
    QuestieOcto:RegisterMessage("NODES_CHANGED", watcher, "Changed")

    local function Label()
        button:SetText(Shown() and "Icons: on" or "Icons: off")
    end

    button = CreateFrame("Button", nil, OpenMapOctoFrame, "UIPanelButtonTemplate")
    button:SetPoint("TOPRIGHT", OpenMapOctoFrame, "TOPRIGHT", -182, -35)
    button:SetWidth(84)
    button:SetHeight(24)
    button:SetScript("OnShow", function() Label() end)
    button:SetScript("OnClick", function()
        OpenMapOctoIcons = {hidden = Shown()}
        Label()
        Map.Redraw()
    end)
    Label()

    local ticker = CreateFrame("Frame", nil, OpenMapOctoFrame)
    local wait = 0
    ticker:SetScript("OnUpdate", function()
        wait = wait + (arg1 or 0)
        if wait < 0.5 then return end
        wait = 0
        if dirty then
            dirty = false
            Map.Redraw()
        end
    end)
    return true
end

if not Hook() then
    local poll, waited = CreateFrame("Frame"), 0
    poll:SetScript("OnUpdate", function()
        waited = waited + (arg1 or 0)
        if waited < 0.5 then return end
        waited = 0
        if Hook() then poll:SetScript("OnUpdate", nil) end
    end)
end
