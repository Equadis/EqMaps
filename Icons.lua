-- Townsfolk, gathering spots and guard directions on the world map, and the
-- panel that switches every kind of icon on and off. Places and art come from
-- Questie-Octo; trainers are picked out by NpcData.lua.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, len = table.insert, table.getn
local floor = math.floor

-- Questie's art sits under whichever copy of it is loaded (both are OptionalDeps, so it loads first)
local QUESTIE = IsAddOnLoaded and IsAddOnLoaded("Questie-Octo-EqPatch") and "Questie-Octo-EqPatch" or "Questie-Octo"
local ART = "Interface\\AddOns\\" .. QUESTIE .. "\\UI\\Icons\\"

-- {key, label, on unless switched off, art, Questie's list}
local quests = {
    {"available", "Quest givers", true},
    {"turnin", "Quest turn-ins", true},
    {"itemStart", "Item-started quests", true},
    {"objective", "Quest objectives", true},
    {"landmarks", "Guard directions", true},
}
local places = {
    {"classTrainer", "Class trainers", true, "Interface\\GossipFrame\\TrainerGossipIcon"},
    {"profTrainer", "Profession trainers", true, "Interface\\GossipFrame\\TrainerGossipIcon"},
    {"vendor", "Vendors", false, ART .. "vendor", "vendor"},
    {"repair", "Repairs", true, ART .. "repair", "repair"},
    {"innkeeper", "Innkeepers", true, ART .. "innkeeper", "innkeeper"},
    {"flightMaster", "Flight masters", true, ART .. "flight", "flight"},
    {"banker", "Bankers", true, ART .. "banker", "banker"},
    {"auctioneer", "Auctioneers", true, ART .. "auctioneer", "auctioneer"},
    {"mailbox", "Mailboxes", true, ART .. "mailbox", "mailbox"},
    {"stableMaster", "Stable masters", true, ART .. "stablemaster", "stablemaster"},
    {"battlemaster", "Battlemasters", false, ART .. "battlemaster", "battlemaster"},
    {"spiritHealer", "Spirit healers", false, ART .. "spirithealer", "spirithealer"},
    {"rareMob", "Rare monsters", false, ART .. "rares", "rares"},
    {"herbs", "Herbs", false, "Interface\\Icons\\INV_Misc_Flower_02", "herbs"},
    {"mines", "Ore veins", false, "Interface\\Icons\\INV_Ore_Copper_01", "mines"},
    {"chests", "Chests", false, "Interface\\Icons\\INV_Box_01", "chests"},
    {"fish", "Fishing pools", false, "Interface\\Icons\\Trade_Fishing", "fish"},
}
local usual = {}
for _, list in ipairs({quests, places}) do
    for _, kind in ipairs(list) do usual[kind[1]] = kind[3] end
end

-- Until a switch is touched, a kind follows the Questie setting it used to.
local questieKey = {
    auctioneer = "showMapAuctioneer", banker = "showMapBanker", flightMaster = "showMapFlightMaster",
    mailbox = "showMapMailbox", battlemaster = "showMapBattlemaster", innkeeper = "showMapInnkeeper",
    repair = "showMapRepair", spiritHealer = "showMapSpiritHealer", stableMaster = "showMapStableMaster",
    vendor = "showMapVendor", rareMob = "showMapRareMonsters",
}

local function Usual(key)
    local name = questieKey[key]
    local settings = QuestieOcto and QuestieOcto.MinimapSettings
    if name and settings and settings.Get then
        local value = settings:Get(name)
        if value ~= nil then return value and true or false end
    end
    return usual[key] and true or false
end

function Map.IconOn(key)
    local set = nil
    if type(OpenMapOctoOptions) == "table" then set = OpenMapOctoOptions["icon_" .. key] end
    if set == nil then return Usual(key) end
    return set and true or false
end

---------------------------------------------------------------------------
-- where everyone is
---------------------------------------------------------------------------

-- One list per kind, then per area id, built when the kind is first shown.
local built = {}

local function Side()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    return faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
end

local function Add(out, areas, db, object, id, label, sub)
    local coords
    if object then coords = db:GetObjectCoords(id) else coords = db:GetCreatureCoords(id) end
    if not coords then return end
    local name
    if object then name = db:GetObjectName(id) else name = db:GetCreatureName(id) end
    for _, at in pairs(coords) do
        local area = areas[at[3]]
        if area and at[1] and at[2] then
            local x, y = Map.Project(area, at[1] / 100, at[2] / 100)
            local list = out[at[3]]
            if not list then list = {} out[at[3]] = list end
            insert(list, {x = x, y = y, name = name or label, sub = sub, id = not object and id or nil,
                           respawn = tonumber(at[4])})
        end
    end
end

local function Places(kind)
    if built[kind[1]] then return built[kind[1]] end
    local db = QuestieOcto and QuestieOcto.DatabaseAPI
    if not (db and db.ready and db.GetCreatureCoords and db.GetTrackingMeta) then return nil end
    local side = Side()
    if not side then return nil end
    local areas = {}
    for _, area in pairs(Data.zones) do areas[area.id] = area end
    local out = {}
    local key = kind[1]
    if key == "classTrainer" or key == "profTrainer" then
        local want = key == "classTrainer" and "c" or "p"
        for id, trainer in pairs(Map.trainers or {}) do
            if trainer[1] == want then
                local unit = db.GetCreatureRaw and db:GetCreatureRaw(id)
                local faction = unit and unit["fac"]
                if not faction or string.find(faction, side) then
                    Add(out, areas, db, false, id, trainer[2], trainer[2])
                end
            end
        end
    else
        local list = db:GetTrackingMeta(kind[5])
        if not list then return nil end
        for raw, allowed in pairs(list) do
            -- a string names the factions served; objects have negative ids
            if type(allowed) ~= "string" or string.find(allowed, side) then
                local number = tonumber(raw) or 0
                Add(out, areas, db, number < 0, math.abs(number), kind[2], kind[2])
            end
        end
    end
    built[key] = out
    return out
end
Map.IconPlaces = Places

---------------------------------------------------------------------------
-- drawing
---------------------------------------------------------------------------

local detailAt, maxPins, spacing = 500, 1000, 13
local pins, marks, taken, stamp = {}, {}, {}, 0

-- Time as a player says it: 5 min, 2 h 30 min, 3 days.
local function Span(seconds)
    if seconds >= 172800 then return math.floor(seconds / 86400 + 0.5) .. " days" end
    if seconds >= 3600 then
        local h, m = math.floor(seconds / 3600), math.floor((seconds - math.floor(seconds / 3600) * 3600) / 60 + 0.5)
        return m > 0 and h .. " h " .. m .. " min" or h .. " h"
    end
    if seconds >= 60 then return math.floor(seconds / 60 + 0.5) .. " min" end
    return seconds .. " s"
end

-- A rare's tooltip: level, respawn and its best drops, from Questie's database and ECO's loot table.
local function RareLines(pin)
    local db = QuestieOcto and QuestieOcto.DatabaseAPI
    if not (pin.id and db) then return end
    local level = db.GetCreatureLevel and db:GetCreatureLevel(pin.id)
    if level then GameTooltip:AddLine("Level " .. tostring(level), 1, 1, 1) end
    if pin.respawn and pin.respawn > 0 then
        GameTooltip:AddDoubleLine("Respawn", Span(pin.respawn), 0.7, 0.7, 0.7, 1, 1, 1)
    end
    --[[ Drops come from EqDB's public API and nothing else; without EqDB the
         tooltip simply has no drop list. ]]--
    if not (EqDB and EqDB.LootForUnit) then return end
    local source = EqDB.LootForUnit(pin.id, pin.title)
    local rows = {}
    for _, row in ipairs(source and source.items or {}) do
        if row.id and not (EqDB.IsRetiredDrop and EqDB.IsRetiredDrop(row.id)) then
            insert(rows, {row.id, tonumber(row.chance) or 0})
        end
    end
    table.sort(rows, function(a, b)
        if a[2] ~= b[2] then return a[2] > b[2] end
        return a[1] < b[1]
    end)
    if table.getn(rows) > 0 then GameTooltip:AddLine("Drops", 1, .82, 0) end
    for i = 1, math.min(table.getn(rows), 8) do
        local name, _, quality = EqDB.ItemInfo(rows[i][1])
        local r, g, b = 1, 1, 1
        if quality and GetItemQualityColor then r, g, b = GetItemQualityColor(quality) end
        GameTooltip:AddDoubleLine(name or ("Item " .. rows[i][1]), rows[i][2] .. "%", r, g, b, 0.8, 0.8, 0.8)
    end
    if table.getn(rows) > 8 then GameTooltip:AddLine("and " .. (table.getn(rows) - 8) .. " more", 0.6, 0.6, 0.6) end
end

-- Holding Ctrl + Alt over a pin opens EqDB on it: a rare opens on its own drop
-- pool, anything else on a search for its name. No click.
local function OpenDb(pin)
    if not (EqDB and pin.title and pin.title ~= "") then return false end
    if pin.rare and pin.id and EqDB.OpenLootFor then return EqDB.OpenLootFor(pin.id, pin.title) end
    if EqDB.SearchFor then return EqDB.SearchFor(pin.title) end
    return false
end

local function Pin(pool, index, size)
    local pin = pool[index]
    if not pin then
        pin = CreateFrame("Button", nil, Map.top)
        pin.texture = pin:CreateTexture(nil, "OVERLAY")
        pin.texture:SetAllPoints(pin)
        pin:EnableMouse(true)
        pin:RegisterForDrag("LeftButton")
        pin:SetScript("OnDragStart", function() Map.StartDrag() end)
        pin:SetScript("OnDragStop", function() Map.StopDrag() end)
        pin:SetScript("OnEnter", function()
            GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
            GameTooltip:SetText(pin.title or "", 1, .82, 0)
            if pin.sub and pin.sub ~= pin.title then GameTooltip:AddLine(pin.sub, 1, 1, 1) end
            if pin.rare then RareLines(pin) end
            if pin.title and pin.title ~= "" and EqDB and EqDB.SearchFor then
                GameTooltip:AddLine("Hold Ctrl + Alt: open in the database", 0.5, 0.8, 1)
            end
            GameTooltip:Show()
            pin.hover, pin.opened = true, false
        end)
        pin:SetScript("OnUpdate", function()
            if pin.hover and not pin.opened and IsControlKeyDown() and IsAltKeyDown() then
                pin.opened = true
                OpenDb(pin)
            end
        end)
        pin:SetScript("OnLeave", function()
            pin.hover = false
            GameTooltip:Hide()
        end)
        pool[index] = pin
    end
    pin:SetWidth(size)
    pin:SetHeight(size)
    return pin
end

local function Hidden()
    return type(OpenMapOctoIcons) == "table" and OpenMapOctoIcons.hidden
end

local function Services(toScreen, view)
    stamp = stamp + 1
    local used = 0
    if not Hidden() and Map.referenceWidth * view.scale >= detailAt then
        local visible = {}
        for _, area in pairs(Data.zones) do
            local x, y = toScreen(area.x, area.y)
            if x < view.w and y < view.h and x + area.w * view.scale > 0 and y + area.h * view.scale > 0 then
                insert(visible, area.id)
            end
        end
        for _, kind in ipairs(places) do
            local found = Map.IconOn(kind[1]) and Places(kind)
            -- Two of one kind this close are the same thing listed twice.
            local near = {}
            if found then
                for _, id in ipairs(visible) do
                    for _, place in ipairs(found[id] or {}) do
                        local x, y = toScreen(place.x, place.y)
                        if used < maxPins and x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8 then
                            -- by place on the map, so zoom changes nothing
                            local mx, my = place.x * Map.maxScale, place.y * Map.maxScale
                            local cell = floor(mx / spacing) * 10000000 + floor(my / spacing)
                            local twin = false
                            for _, other in ipairs(near) do
                                if math.abs(other[1] - mx) < 40 and math.abs(other[2] - my) < 40 then twin = true break end
                            end
                            if taken[cell] ~= stamp and not twin then
                                taken[cell] = stamp
                                insert(near, {mx, my})
                                used = used + 1
                                local pin = Pin(pins, used, 15)
                                if pin.art ~= kind[4] then
                                    pin.art = kind[4]
                                    pin.texture:SetTexture(kind[4])
                                end
                                pin.title, pin.sub = place.name, place.sub
                                pin.rare, pin.id, pin.respawn = kind[1] == "rareMob", place.id, place.respawn
                                pin:SetFrameLevel(Map.top:GetFrameLevel() + 1)
                                pin:ClearAllPoints()
                                pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                                pin:Show()
                            end
                        end
                    end
                end
            end
        end
    end
    for i = used + 1, len(pins) do pins[i]:Hide() end
end

-- The red flag a guard's directions leave, and the map's other landmarks.
local function Landmarks(toScreen, view)
    local used = 0
    if not Hidden() and Map.IconOn("landmarks") and Map.ReadLandmarks then
        for _, mark in ipairs(Map.ReadLandmarks()) do
            local x, y = toScreen(mark.x, mark.y)
            if x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8 then
                used = used + 1
                local pin = Pin(marks, used, 22)
                pin.texture:SetTexture(Map.root .. "Art\\Minimap\\poi")
                if WorldMap_GetPOITextureCoords then
                    pin.texture:SetTexCoord(WorldMap_GetPOITextureCoords(mark.icon))
                end
                pin.title, pin.sub = mark.name, mark.description
                pin:SetFrameLevel(Map.top:GetFrameLevel() + 8)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
                pin:Show()
            end
        end
    end
    -- a ghost's body, always shown
    local body = not Hidden() and Map.ReadCorpse and Map.ReadCorpse()
    if body then
        local x, y = toScreen(body.x, body.y)
        if x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8 then
            used = used + 1
            local pin = Pin(marks, used, 22)
            -- the client's own corpse marker: the last icon of POIIcons' first row
            pin.texture:SetTexture(Map.root .. "Art\\Minimap\\poi")
            pin.texture:SetTexCoord(0.875, 1, 0, 0.125)
            pin.title, pin.sub = body.name, body.description
            pin:SetFrameLevel(Map.top:GetFrameLevel() + 9)
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", Map.canvas, "TOPLEFT", x, -y)
            pin:Show()
        end
    end
    for i = used + 1, len(marks) do marks[i]:Hide() end
end

function Map.DrawIcons(toScreen, view)
    Services(toScreen, view)
    Landmarks(toScreen, view)
end
Map.iconPins, Map.landmarkPins = pins, marks

---------------------------------------------------------------------------
-- the switches
---------------------------------------------------------------------------

if not OpenMapOctoFrame then return end

local panel = CreateFrame("Frame", nil, OpenMapOctoFrame)
panel:SetPoint("TOPRIGHT", OpenMapOctoFrame, "TOPRIGHT", -14, -72)
panel:SetWidth(370)
panel:SetHeight(22 + 24 * math.max(len(places), len(quests) + 3))
panel:SetFrameStrata("FULLSCREEN")
panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 32, edgeSize = 16,
    insets = {left = 4, right = 4, top = 4, bottom = 4},
})
panel:EnableMouse(true)
panel:Hide()

local function Check(kind, left, row)
    local key = kind[1]
    local shown = key == "group" and Map.GroupShown or function() return Map.IconOn(key) end
    local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    box:SetWidth(24)
    box:SetHeight(24)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", left, -11 - 24 * row)
    local label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("LEFT", box, "RIGHT", 2, 0)
    label:SetText(kind[2])
    box:SetChecked(shown())
    box:SetScript("OnShow", function() box:SetChecked(shown()) end)
    box:SetScript("OnClick", function()
        if type(OpenMapOctoOptions) ~= "table" then OpenMapOctoOptions = {} end
        local ticked = box:GetChecked()
        OpenMapOctoOptions["icon_" .. key] = ticked == 1 or ticked == true
        if Map.ResetIcons then Map.ResetIcons() end
        Map.Redraw()
    end)
end

for i, kind in ipairs(quests) do Check(kind, 10, i - 1) end
for i, kind in ipairs(places) do Check(kind, 190, i - 1) end
Check({"group", "Party and raid members"}, 10, len(quests))
Check({"tome", "Dusty Tomes (Dire Maul)"}, 10, len(quests) + 1)

do
    local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10 - 24 * (len(quests) + 2))
    box:SetWidth(24)
    box:SetHeight(24)
    local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", box, "RIGHT", 2, 0)
    label:SetText("Always use the game's map")
    box:SetScript("OnShow", function() box:SetChecked(Map.UseDefault()) end)
    box:SetScript("OnClick", function()
        if type(OpenMapOctoOptions) ~= "table" then OpenMapOctoOptions = {} end
        OpenMapOctoOptions.defaultMap = box:GetChecked() and true or false
        if OpenMapOctoOptions.defaultMap then
            panel:Hide()
            Map.ShowWorld()
        end
    end)
end

local button = CreateFrame("Button", nil, OpenMapOctoFrame, "UIPanelButtonTemplate")
button:SetPoint("TOPRIGHT", OpenMapOctoFrame, "TOPRIGHT", -344, -35)
button:SetWidth(60)
button:SetHeight(24)
button:SetText("Types")
button:SetScript("OnClick", function()
    if panel:IsShown() then panel:Hide() else panel:Show() end
end)

--[[ The townsfolk, rares and gathering spots come from Questie-Octo's database,
     which is built some time after login. Until it says it is ready `Places`
     answers nothing, and nothing would ask again: the icons stayed missing
     until the map was nudged. Poll for readiness and redraw once. ]]--
do
    local poll, waited, tries = CreateFrame("Frame"), 0, 0
    poll:SetScript("OnUpdate", function()
        waited = waited + (arg1 or 0)
        if waited < 0.5 then return end
        waited = 0
        tries = tries + 1
        local db = QuestieOcto and QuestieOcto.DatabaseAPI
        if db and db.ready then
            poll:SetScript("OnUpdate", nil)
            if Map.ResetIcons then Map.ResetIcons() end
            if Map.Redraw and OpenMapOctoFrame and OpenMapOctoFrame:IsShown() then Map.Redraw() end
        elseif tries > 600 then
            poll:SetScript("OnUpdate", nil)
        end
    end)
end
