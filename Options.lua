-- Zone name colours by faction, level ranges by difficulty, and the panel that
-- turns these and the markers on and off.
local Map = OpenMapOcto

local ALLIANCE, HORDE = 2, 4

-- {lowest, highest, faction}, keyed by area id. From Questie-Octo's zone level
-- ranges, themselves adapted from LevelRange. No faction means contested.
local zones = {
    [12] = {1, 10, ALLIANCE}, [1] = {1, 10, ALLIANCE}, [85] = {1, 10, HORDE},
    [38] = {10, 20, ALLIANCE}, [130] = {10, 20, HORDE}, [40] = {10, 20, ALLIANCE},
    [44] = {15, 25}, [10] = {18, 30}, [267] = {20, 30}, [11] = {20, 30}, [36] = {30, 40},
    [45] = {30, 40}, [33] = {30, 45}, [3] = {35, 45}, [8] = {35, 45}, [47] = {40, 50},
    [51] = {43, 50}, [4] = {45, 55}, [46] = {50, 58}, [28] = {51, 58}, [139] = {53, 60},
    [41] = {55, 60},
    [14] = {1, 10, HORDE}, [215] = {1, 10, HORDE}, [148] = {10, 20, ALLIANCE},
    [17] = {10, 25, HORDE}, [406] = {15, 27}, [331] = {18, 30}, [400] = {25, 35},
    [405] = {30, 40}, [15] = {35, 45}, [357] = {40, 50}, [440] = {40, 50}, [16] = {45, 55},
    [361] = {48, 55}, [490] = {48, 55}, [1377] = {55, 60}, [618] = {55, 60}, [493] = {1, 60},
    [141] = {1, 10, ALLIANCE},
    [5225] = {1, 10, ALLIANCE}, [5536] = {1, 10, HORDE}, [5179] = {39, 46}, [5024] = {40, 50},
    [408] = {48, 53}, [409] = {48, 53}, [5642] = {50, 56}, [5121] = {54, 60},
    [4012] = {55, 60}, [616] = {58, 60}, [5581] = {28, 34}, [5561] = {29, 34}, [5602] = {33, 38},
    -- Capitals have a faction and no levels.
    [1519] = {nil, nil, ALLIANCE}, [1537] = {nil, nil, ALLIANCE}, [1657] = {nil, nil, ALLIANCE},
    [2040] = {nil, nil, ALLIANCE},
    [1637] = {nil, nil, HORDE}, [1497] = {nil, nil, HORDE}, [1638] = {nil, nil, HORDE},
}
Map.zoneInfo = zones

local function Option(key)
    return not (type(OpenMapOctoOptions) == "table" and OpenMapOctoOptions[key] == false)
end
Map.Option = Option

-- Red and orange are zones above the player, yellow is about their level, green
-- and grey are behind them.
local function Difficulty(low, high)
    local level = UnitLevel and UnitLevel("player") or 0
    if level <= 0 then return 1, 0.82, 0 end
    if level < low then
        if low - level >= 5 then return 1, 0.1, 0.1 end
        if low - level >= 3 then return 1, 0.5, 0.25 end
        return 1, 0.82, 0
    end
    local behind = level - high
    if behind <= 2 then return 1, 0.82, 0 end
    if behind <= (GetQuestGreenRange and GetQuestGreenRange() or 8) then return 0.25, 0.85, 0.25 end
    return 0.6, 0.6, 0.6
end

-- The name's colour, and the level line with its colour, if any.
function Map.LabelStyle(area)
    local info = zones[area.id]
    local r, g, b = 1, 1, 1
    if Option("faction") and info then
        if info[3] == ALLIANCE then
            r, g, b = 65 / 255, 117 / 255, 200 / 255
        elseif info[3] == HORDE then
            r, g, b = 200 / 255, 50 / 255, 50 / 255
        end
    end
    if not (Option("levels") and info and info[1]) then return r, g, b end
    return r, g, b, info[1] .. " - " .. info[2], Difficulty(info[1], info[2])
end

if not OpenMapOctoFrame then return end

local panel = CreateFrame("Frame", nil, OpenMapOctoFrame)
panel:SetPoint("TOPRIGHT", OpenMapOctoFrame, "TOPRIGHT", -14, -72)
panel:SetWidth(450)
panel:SetHeight(356)
panel:SetFrameStrata("FULLSCREEN")
panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 32, edgeSize = 16,
    insets = {left = 4, right = 4, top = 4, bottom = 4},
})
panel:EnableMouse(true)
panel:Hide()

local function Check(key, text, offset, left, get, set)
    local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    box:SetWidth(26)
    box:SetHeight(26)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", left or 10, -offset)
    local label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("LEFT", box, "RIGHT", 2, 0)
    label:SetText(text)
    get = get or function() return Option(key) end
    box:SetChecked(get())
    box:SetScript("OnShow", function() box:SetChecked(get()) end)
    box:SetScript("OnClick", function()
        local ticked = box:GetChecked()
        ticked = ticked == 1 or ticked == true
        if set then set(ticked) return end
        if type(OpenMapOctoOptions) ~= "table" then OpenMapOctoOptions = {} end
        OpenMapOctoOptions[key] = ticked
        if Map.Mini then Map.Mini.Apply() end
        if Map.Way then Map.Way.Apply() end
        Map.Redraw()
    end)
    return box
end

Check("relief", "Generated terrain relief", 151, nil, nil, function(on)
    if type(OpenMapOctoOptions) ~= "table" then OpenMapOctoOptions = {} end
    OpenMapOctoOptions.relief = on
    Map.Redraw()
end)
Check("faction", "Colour names by faction", 11)
Check("levels", "Show level ranges", 39)
Check("dungeons", "Show dungeon icons", 67)
Check("raids", "Show raid icons", 95)
Check("pvp", "Show PvP portals (red)", 319)
Check("transports", "Show boats, zeppelins, tram", 123)
Check("bosses", "Show boss skulls", 179)
Check("wayArrow", "Waypoint arrow", 207)
Check("wayClear", "Remove waypoint on arrival", 235)
Check("wayMinimap", "Waypoint on the minimap", 263)
Check("wayCorpse", "Mark where you died", 291)

-- The minimap's own switches, in the second column.
local Mini = Map.Mini
if Mini then
    local function Setting(key, text, offset)
        Check(key, text, offset, 232, function() return Mini.module:Config()[key] and true or false end,
              function(on)
                  Mini.module:Config()[key] = on
                  Mini.Apply()
              end)
    end
    Check("minimap", "Use this minimap", 11, 232)
    Setting("squareMinimap", "Square minimap", 39)
    Setting("showLocation", "Zone name bar", 67)
    Setting("showTime", "Clock", 95)
    Setting("minimapCoordinates", "Coordinates", 123)
    Setting("minimapCollect", "Gather addon buttons", 151)
    Setting("replacePlayerIcons", "Class icons for your group", 179)
    Setting("thinPins", "Thin stacked quest pins", 207)
    Setting("minimapWheel", "Zoom with the mouse wheel", 235)
    Check("unlock", "Unlock to move and resize", 263, 232, Mini.Unlocked, Mini.Unlock)
end

Check("interiors", "Show building plans", 291, 232)

local button = CreateFrame("Button", nil, OpenMapOctoFrame, "UIPanelButtonTemplate")
button:SetPoint("TOPRIGHT", OpenMapOctoFrame, "TOPRIGHT", -268, -35)
button:SetWidth(74)
button:SetHeight(24)
button:SetText("Options")
button:SetScript("OnClick", function()
    if panel:IsShown() then panel:Hide() else panel:Show() end
end)
