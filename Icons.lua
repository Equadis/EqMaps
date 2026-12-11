-- Townsfolk, gathering spots and guard directions on the world map, and the
-- panel that switches every kind of icon on and off. Places and art come from
-- Questie-Octo; trainers are picked out by NpcData.lua.
local Map, Data = OpenMapOcto, OpenMapOctoData
local insert, len = table.insert, table.getn
local floor = math.floor

local ART = "Interface\\AddOns\\Questie-Octo\\UI\\Icons\\"

-- {key, label, on unless switched off, art, Questie's list}
local quests = {
    {"available", "Quest givers", true},
    {"turnin", "Quest turn-ins", true},
    {"objective", "Quest objectives", true},
    {"itemStart", "Quests from items", true},
    {"landmarks", "Guard directions", true},
}
local places = {
    {"classTrainer", "Class trainers", true, "Interface\\GossipFrame\\TrainerGossipIcon"},
    {"profTrainer", "Profession trainers", true, "Interface\\Icons\\Trade_BlackSmithing"},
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

function Map.IconOn(key)
    local set = type(OpenMapOctoOptions) == "table" and OpenMapOctoOptions["icon_" .. key]
    if type(OpenMapOctoOptions) ~= "table" or set == nil then return usual[key] and true or false end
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
            insert(list, {x = x, y = y, name = name or label, sub = sub})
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

local detailAt, maxPins, spacing = 500, 400, 13
local pins, marks, taken, stamp = {}, {}, {}, 0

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
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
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
            if found then
                for _, id in ipairs(visible) do
                    for _, place in ipairs(found[id] or {}) do
                        local x, y = toScreen(place.x, place.y)
                        if used < maxPins and x > 8 and y > 8 and x < view.w - 8 and y < view.h - 8
                           and not (Map.Covered and Map.Covered(place.x, place.y)) then
                            local cell = floor(x / spacing) * 10000 + floor(y / spacing)
                            if taken[cell] ~= stamp then
                                taken[cell] = stamp
                                used = used + 1
                                local pin = Pin(pins, used, 15)
                                if pin.art ~= kind[4] then
                                    pin.art = kind[4]
                                    pin.texture:SetTexture(kind[4])
                                end
                                pin.title, pin.sub = place.name, place.sub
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
                pin.texture:SetTexture("Interface\\Minimap\\POIIcons")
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
panel:SetHeight(22 + 24 * len(places))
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
    local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    box:SetWidth(24)
    box:SetHeight(24)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", left, -11 - 24 * row)
    local label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("LEFT", box, "RIGHT", 2, 0)
    label:SetText(kind[2])
    box:SetChecked(Map.IconOn(key))
    box:SetScript("OnShow", function() box:SetChecked(Map.IconOn(key)) end)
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

local button = CreateFrame("Button", nil, OpenMapOctoFrame, "UIPanelButtonTemplate")
button:SetPoint("TOPRIGHT", OpenMapOctoFrame, "TOPRIGHT", -344, -35)
button:SetWidth(60)
button:SetHeight(24)
button:SetText("Types")
button:SetScript("OnClick", function()
    if panel:IsShown() then panel:Hide() else panel:Show() end
end)
