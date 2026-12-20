-- Dungeon and raid maps. A meeting-stone marker on the world map opens the
-- dungeon's own map in place of the world map: the same window and border, a
-- black ground, one button per floor, boss skulls and area names. Scroll zooms
-- at the cursor, drag pans. Clicking the marker again, or the close button, goes
-- back to the world map; so does a right click anywhere on the map. The markers themselves come from Dungeons.lua.
local Map = OpenMapOcto
Map.dungeonViewer = true -- Dungeons.lua leaves its in-place pictures off while this is set

local insert, len = table.insert, table.getn
local floor, abs = math.floor, math.abs
local W, H = 1002, 668 -- the window, as the world map's

local frame, buttons, skulls, labels = nil, {}, {}, {}
local current, pages, index, box
local view = {x = 0, y = 0, scale = 1, fit = 1}
local drag, animation, picture, drawn
local tiles = {} -- a battleground's minimap tiles, laid on the window like the picture
local reset, arrow

-- The pages of a dungeon: its minimap pictures, one entry per floor.
-- {token, label}; the token is the picture's name under Art.
function Map.InstancePages(place)
    if place.viewPages then return place.viewPages end
    local list, seen, first = {}, {}, 1
    local source = place.source or place.pages or {}
    local bases = {}
    for i, page in ipairs(source) do
        local art = Map.MiniPage and Map.MiniPage(page[1])
        if art then
            if not seen[art] then
                insert(bases, {art, page[2]})
                seen[art] = len(bases)
            else
                -- floors sharing a picture are one page
                local kept = bases[seen[art]]
                kept[2] = string.gsub(kept[2], " %d+$", "")
            end
            if i == (place.first or 1) then first = seen[art] end
        end
    end
    local single = len(bases) == 1
    local open = 1
    for i, base in ipairs(bases) do
        local art, label = base[1], base[2]
        local count = Map.miniFloors and Map.miniFloors[art] or 0
        if count > 0 and single then label = "All" end
        insert(list, {"Mini\\" .. art, label})
        if i == first then open = len(list) end
        for number = 1, count do
            local word = single and "Floor" or string.gsub(base[2], " %d+$", "")
            insert(list, {"Mini\\" .. art .. "_" .. number, word .. " " .. number})
        end
    end
    place.viewPages, place.viewFirst = list, open
    return list
end

function Map.HasInstanceMap(place)
    return len(Map.InstancePages(place)) > 0
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

-- The picture can be dragged anywhere, at any zoom, so long as its middle
-- stays on the window.
local function ClampView()
    view.x = Clamp(view.x, box.x, box.x + box.w)
    view.y = Clamp(view.y, box.y, box.y + box.h)
end

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = frame.window:GetEffectiveScale()
    return x / scale - frame.window:GetLeft(), frame.window:GetTop() - y / scale
end

-- Window pixels for a spot on the 1002x668 page.
local function Spot(px, py)
    return (px - view.x) * view.scale + W / 2, (py - view.y) * view.scale + H / 2
end

-- A boss's loot as EqDB curates it: the instance's own table, without the world
-- drops the spawn database adds. Nil without EqDB or with nothing listed.
local LOOT_LINES = 30
local renamed = {["Lord Victor Nefarius"] = "Nefarian"} -- the spawn that stands for the fight
function Map.BossLoot(name)
    if not EqDB then return nil end
    name = renamed[name] or name
    local db = EqDB.Module and EqDB.Module()
    local source
    if db and db.MergeCuratedSources then
        source = db:MergeCuratedSources(db:AtlasSource(name), db:AtlasLootSource(name))
    elseif EqDB.LootForName then
        source = EqDB.LootForName(name)
    end
    local items = source and source.items
    if not items or len(items) == 0 then return nil end
    return items
end

local function AddLoot(name, left)
    local items = Map.BossLoot(name)
    if not items then return left end
    for _, row in ipairs(items) do
        if left <= 0 then
            GameTooltip:AddLine("...", 0.6, 0.6, 0.6)
            break
        end
        local label, _, quality = EqDB.ItemInfo(row.id)
        local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        local r, g, b = 1, 1, 1
        if color then r, g, b = color.r, color.g, color.b end
        local chance = tonumber(row.chance) or 0
        if chance > 0 then
            GameTooltip:AddDoubleLine(label or ("Item " .. row.id), chance .. "%", r, g, b, 0.8, 0.8, 0.8)
        else
            GameTooltip:AddLine(label or ("Item " .. row.id), r, g, b)
        end
        left = left - 1
    end
    return left
end

-- The tooltip of a skull: each boss it stands for, and what that boss drops.
-- Holding Ctrl + Alt over a skull opens EqDB on that boss's drop pool, as over any
-- other pin on the map. No click.
function Map.OpenBossInDb(bosses)
    local boss = bosses and bosses[1]
    if not (EqDB and boss and boss[1]) then return false end
    local name = renamed[boss[1]] or boss[1]
    if EqDB.OpenLootFor then return EqDB.OpenLootFor(nil, name) end
    if EqDB.SearchFor then return EqDB.SearchFor(name) end
    return false
end

local function WatchBossKeys(owner)
    if owner.dbWatched then return end
    owner.dbWatched = true
    local before = owner:GetScript("OnUpdate")
    owner:SetScript("OnUpdate", function()
        if before then before() end
        local held = GetMouseFocus and GetMouseFocus() == this and IsControlKeyDown() and IsAltKeyDown()
        if held and not this.dbOpened then Map.OpenBossInDb(this.dbBosses) end
        this.dbOpened = held and true or false
    end)
end

function Map.BossTooltip(owner, bosses)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local left = LOOT_LINES
    for n, boss in ipairs(bosses) do
        if n == 1 then GameTooltip:SetText(boss[1]) else GameTooltip:AddLine(boss[1], 1, 0.82, 0) end
        left = AddLoot(boss[1], left)
    end
    if EqDB and (EqDB.OpenLootFor or EqDB.SearchFor) then
        GameTooltip:AddLine("Hold Ctrl + Alt: open in the database", 0.5, 0.8, 1)
        owner.dbBosses = bosses
        WatchBossKeys(owner)
    end
    GameTooltip:Show()
end

local function Leave()
    frame:Hide()
    if Map.ShowWorld then Map.ShowWorld() end
end

-- What a boss pin shows: a portrait of the boss when one is baked (Map.bossPortraits[name] is a
-- texture path), a star for an optional rare (Map.rareBosses), a skull for a true dungeon boss.
-- Bosses sharing one pin: the first with a portrait wins, then a skull if any is a true boss.
local SKULL_ART = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
-- the client has no single star file: the star is the first cell of the raid target sheet
local STAR_ART = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
function Map.BossArt(bosses)
    local portraits, rares = Map.bossPortraits, Map.rareBosses
    local allRare = bosses and bosses[1] ~= nil
    for _, boss in ipairs(bosses or {}) do
        local art = portraits and portraits[renamed[boss[1]] or boss[1]]
        if art then return art, "portrait" end
        if not (rares and rares[boss[1]]) then allRare = false end
    end
    if allRare then return STAR_ART, "star" end
    return SKULL_ART, "skull"
end

-- Draw a pin's art; a portrait gets a thin gold edge.
local edges = {}
function Map.PaintBossPin(pin)
    local art, kind = Map.BossArt(pin.bosses)
    pin.icon:SetTexture(art)
    if kind == "portrait" then
        pin.icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
        if not edges[pin] then
            edges[pin] = pin:CreateTexture(nil, "BACKGROUND")
            edges[pin]:SetTexture("Interface\\Buttons\\WHITE8X8")
            edges[pin]:SetVertexColor(0.85, 0.7, 0.25)
            edges[pin]:SetPoint("TOPLEFT", pin, "TOPLEFT", -1, 1)
            edges[pin]:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", 1, -1)
        end
        edges[pin]:Show()
    else
        if kind == "star" then
            pin.icon:SetTexCoord(0, 0.25, 0, 0.25)
        else
            pin.icon:SetTexCoord(0, 1, 0, 1)
        end
        if edges[pin] then edges[pin]:Hide() end
    end
end

local function Skull(i)
    local pin = skulls[i]
    if pin then return pin end
    pin = CreateFrame("Button", nil, frame.window)
    pin:SetWidth(16)
    pin:SetHeight(16)
    pin:SetFrameLevel(frame.window:GetFrameLevel() + 5)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints(pin)
    pin.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    pin:SetScript("OnEnter", function()
        Map.BossTooltip(this, this.bosses)
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:RegisterForDrag("LeftButton")
    pin:SetScript("OnMouseUp", function() if arg1 == "RightButton" then Leave() end end)
    pin:SetScript("OnDragStart", function() frame.StartDrag() end)
    pin:SetScript("OnDragStop", function() frame.StopDrag() end)
    skulls[i] = pin
    return pin
end

local portals = {}
-- The way out: a portal at the dungeon's entrance. A click leaves the map, as a right click does.
local function Portal(i)
    local portal = portals[i]
    if portal then return portal end
    portal = CreateFrame("Button", nil, frame.window)
    portal:SetWidth(24)
    portal:SetHeight(24)
    portal:SetFrameLevel(frame.window:GetFrameLevel() + 6)
    portal.icon = portal:CreateTexture(nil, "ARTWORK")
    portal.icon:SetAllPoints(portal)
    portal.icon:SetTexture(Map.root .. "Icons\\meetingstone")
    portal:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        local raid = current and current.raid
        GameTooltip:SetText(raid and "Raid entrance" or "Dungeon entrance")
        GameTooltip:AddLine("Click to leave this map", 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    portal:SetScript("OnLeave", function() GameTooltip:Hide() end)
    portal:RegisterForDrag("LeftButton")
    -- a drag pans the map; only a click that did not drag, or a right click, leaves it
    portal:SetScript("OnMouseDown", function() portal.dragged = false end)
    portal:SetScript("OnDragStart", function() portal.dragged = true frame.StartDrag() end)
    portal:SetScript("OnDragStop", function() frame.StopDrag() end)
    portal:SetScript("OnMouseUp", function()
        if arg1 == "RightButton" or (arg1 == "LeftButton" and not portal.dragged) then Leave() end
    end)
    portals[i] = portal
    return portal
end

local function Label(i)
    local text = labels[i]
    if text then return text end
    text = frame.words:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetTextColor(1, 0.93, 0.62)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    labels[i] = text
    return text
end

-- The picture is cut to the window by its texture coordinates, since a frame
-- does not clip what it holds.
local function Tiles()
    local g = current.ground
    local size = 256 * view.scale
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
            local x0, y0 = Spot(column * 256, row * 256)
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

-- Which floor the open page is: "Mini\\Art_3" is floor 3 of Art; the base page is none.
local function PageFloor(token)
    local name = string.gsub(token, "^%a+\\", "")
    local _, _, art, number = string.find(name, "^(.-)_(%d+)$")
    if art then return art, tonumber(number) end
    return name, nil
end

-- Floors of one dungeon stack on the same rectangle: the others stay on the window at a
-- fifth of their brightness beneath the floor in front, and the brightness eases over
-- a moment when the floor changes. {tex, now, to} for each floor of the open art.
local floorPics, shade, shadeArt = {}, {}, nil
local SHADE, FADE = 0.2, 0.2
local activeFade = 1

-- A building's picture is turned to north up by its texture corners.
local function Turned(tex, left, top, right, bottom)
    local function At(sx, sy)
        return Map.InteriorUV(current, view.x + (sx - W / 2) / view.scale, view.y + (sy - H / 2) / view.scale)
    end
    local a, b = At(left, top)
    local c, d = At(left, bottom)
    local e, f = At(right, top)
    local g, h = At(right, bottom)
    tex:SetTexCoord(a, b, c, d, e, f, g, h)
end

local function Place(tex, left, top, right, bottom, x0, y0, w, h)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", frame.window, "TOPLEFT", left, -top)
    tex:SetWidth(right - left)
    tex:SetHeight(bottom - top)
    if current and current.building then
        Turned(tex, left, top, right, bottom)
    else
        tex:SetTexCoord((left - x0) / w, (right - x0) / w, (top - y0) / h, (bottom - y0) / h)
    end
    tex:Show()
end

-- Art listed in miniSharp is drawn from four quarter pictures, Art\Sharp\<name>-1..4,
-- for twice the detail; a holder keeps one picture's four textures.
local main = {} -- the holder for the picture in front

local function Unsharp(holder)
    if holder.quads then for q = 1, 4 do holder.quads[q]:Hide() end end
end

local function Tint(tex, holder, v, a)
    tex:SetVertexColor(v, v, v, a)
    if holder.quads then for q = 1, 4 do holder.quads[q]:SetVertexColor(v, v, v, a) end end
end

-- name is the file under Art\Mini, such as "BlackrockDepths_2"
local function Lay(tex, holder, layer, name, left, top, right, bottom, x0, y0, w, h)
    local art = name and string.gsub(name, "_%d+$", "")
    if not (art and Map.miniSharp and Map.miniSharp[art]) then
        Unsharp(holder)
        Place(tex, left, top, right, bottom, x0, y0, w, h)
        return
    end
    tex:Hide()
    if not holder.quads then
        holder.quads = {}
        for q = 1, 4 do holder.quads[q] = frame.window:CreateTexture(nil, layer) end
    end
    if holder.name ~= name then
        holder.name = name
        for q = 1, 4 do holder.quads[q]:SetTexture(Map.root .. "Art\\Sharp\\" .. name .. "-" .. q) end
    end
    for q = 1, 4 do
        local qx = x0 + ((q == 2 or q == 4) and w / 2 or 0)
        local qy = y0 + ((q > 2) and h / 2 or 0)
        local l, t = math.max(left, qx), math.max(top, qy)
        local r, b = math.min(right, qx + w / 2), math.min(bottom, qy + h / 2)
        if r > l and b > t then
            Place(holder.quads[q], l, t, r, b, qx, qy, w / 2, h / 2)
        else
            holder.quads[q]:Hide()
        end
    end
end

local function FloorLayers(left, top, right, bottom, x0, y0, w, h, visible)
    local art, active = nil, nil
    if pages and index and not (current and current.ground) then art, active = PageFloor(pages[index][1]) end
    local count = art and active and Map.miniFloors and Map.miniFloors[art] or 0
    local folder = "Art\\Mini\\"
    if current and current.building then
        count, folder = active and current.model.floors or 0, "Art\\Int\\"
    end
    if count < 2 or not visible then
        for _, item in pairs(floorPics) do item.tex:Hide() Unsharp(item) end
        shadeArt, shade.active = nil, nil
        return
    end
    local fresh = shadeArt ~= art
    local before = shade.active
    for k = 1, count do
        local item = floorPics[k]
        if not item then
            -- below the picture itself: the BORDER layer sits under ARTWORK
            item = {tex = frame.window:CreateTexture(nil, "BORDER")}
            floorPics[k] = item
        end
        if item.art ~= art then
            item.art = art
            item.tex:SetTexture(Map.root .. folder .. art .. "_" .. k)
        end
        Lay(item.tex, item, "BORDER", folder == "Art\\Mini\\" and art .. "_" .. k,
            left, top, right, bottom, x0, y0, w, h)
        item.to = (k == active) and 1 or SHADE
        if fresh or not item.now then item.now = item.to end
        Tint(item.tex, item, item.now, 1)
    end
    for k = count + 1, len(floorPics) do floorPics[k].tex:Hide() Unsharp(floorPics[k]) end
    -- the floor in front fades in over its dimmed copy when the floor changes
    if fresh then
        activeFade = 1
        Tint(picture, main, 1, 1)
    elseif before and before ~= active then
        activeFade = 0
        Tint(picture, main, 1, 0)
    end
    shade.active, shadeArt = active, art
end

local function Picture()
    if current and current.ground then picture:Hide() Unsharp(main) FloorLayers(0, 0, 0, 0, 0, 0, 1, 1, false) Tiles() return end
    for _, tile in pairs(tiles) do tile:Hide() end
    local x0, y0 = Spot(box.x, box.y)
    local w, h = box.w * view.scale, box.h * view.scale
    local left, top = math.max(x0, 0), math.max(y0, 0)
    local right, bottom = math.min(x0 + w, W), math.min(y0 + h, H)
    if right > left and bottom > top then
        picture:ClearAllPoints()
        picture:SetPoint("TOPLEFT", frame.window, "TOPLEFT", left, -top)
        picture:SetWidth(right - left)
        picture:SetHeight(bottom - top)
        if current.building then
            Unsharp(main)
            Turned(picture, left, top, right, bottom)
            picture:Show()
        else
            local _, _, name = string.find(pages[index][1], "^Mini\\(.+)$")
            picture:Show()
            Lay(picture, main, "ARTWORK", name, left, top, right, bottom, x0, y0, w, h)
        end
        FloorLayers(left, top, right, bottom, x0, y0, w, h, true)
    else
        picture:Hide()
        Unsharp(main)
        FloorLayers(0, 0, 0, 0, 0, 0, 1, 1, false)
    end
end

-- Eases every floor's brightness toward its target; run each frame.
local function Shade(elapsed)
    local step = elapsed / FADE
    for _, item in pairs(floorPics) do
        if item.now and item.to and item.now ~= item.to then
            if item.now < item.to then item.now = math.min(item.to, item.now + step * (1 - SHADE))
            else item.now = math.max(item.to, item.now - step * (1 - SHADE)) end
            Tint(item.tex, item, item.now, 1)
        end
    end
    if activeFade < 1 then
        activeFade = math.min(1, activeFade + step)
        Tint(picture, main, 1, activeFade)
    end
end
Map.ShadeStep = Shade
Map.FloorShade = function(k)
    local item = floorPics[k]
    if not item then return nil end
    local tex = item.tex
    if item.quads then
        for q = 4, 1, -1 do
            if item.quads[q]:IsShown() then tex = item.quads[q] end
        end
    end
    return item.now, item.to, tex
end

local function Marks()
    for _, pin in ipairs(portals) do pin:Hide() end
    if current and current.building then
        for _, pin in ipairs(skulls) do pin:Hide() end
        for _, text in ipairs(labels) do text:Hide() end
        -- the quest and NPC pins of the world map, through this building's picture
        if Map.DrawInteriorPins then Map.DrawInteriorPins(current, frame.window, Spot, W, H) end
        return
    end
    if Map.InteriorPinsEnd then Map.InteriorPinsEnd() end
    if not (current and current.ground) and Map.InstanceDoors then
        for i, door in ipairs(Map.InstanceDoors(string.sub(pages[index][1], 6), current)) do
            local x, y = Spot(door[1], door[2])
            if x > 8 and x < W - 8 and y > 8 and y < H - 8 then
                local pin = Portal(i)
                -- a raid door wears the raid stone, as on the world map
                local file = Map.root .. (current and current.raid and "Icons\\meetingstone-raid" or "Icons\\meetingstone")
                if pin.file ~= file then pin.file = file pin.icon:SetTexture(file) end
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
                pin:Show()
            end
        end
    end
    local token = current and current.ground and "" or string.gsub(string.sub(pages[index][1], 6), "_%d+$", "")
    if Map.DrawTomes then Map.DrawTomes(token) end
    local used = 0
    if not Map.Option or Map.Option("bosses") then
        local spots = {}
        for _, boss in ipairs(Map.bosses and Map.bosses[token] or {}) do
            local x, y = Spot(boss[2], boss[3])
            if x > 8 and x < W - 8 and y > 8 and y < H - 8 then
                local near
                for _, other in ipairs(spots) do
                    if abs(x - other.x) < 10 and abs(y - other.y) < 10 then near = other break end
                end
                if near then
                    insert(near.pin.bosses, boss)
                else
                    used = used + 1
                    local pin = Skull(used)
                    pin.bosses = {boss}
                    insert(spots, {x = x, y = y, pin = pin})
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
                    pin:Show()
                end
            end
        end
    end
    for i = used + 1, len(skulls) do skulls[i]:Hide() end
    for i = 1, used do Map.PaintBossPin(skulls[i]) end
    -- a boss known to stand on another floor is faint; boss[5] is its floor
    local _, open = PageFloor(pages[index][1])
    for i = 1, used do
        local here = false
        for _, boss in ipairs(skulls[i].bosses) do
            if not (open and boss[5]) or boss[5] == open then here = true end
        end
        skulls[i]:SetAlpha(here and 1 or 0.35)
    end
    local count = 0
    for _, area in ipairs(Map.areas and Map.areas[token] or {}) do
        local x, y = Spot(area[2], area[3])
        if x > -200 and x < W + 200 and y > 8 and y < H - 8 then
            count = count + 1
            local text = Label(count)
            text:SetText(area[1])
            text:ClearAllPoints()
            text:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
            text:Show()
        end
    end
    for i = count + 1, len(labels) do labels[i]:Hide() end
end

local function World(unit)
    return Map.NorthWest(unit)
end

-- The floor (1, 2, ...) a height stands on, or nil where the floors are not known.
local function FloorAt(token, z)
    local list = Map.floorZ and Map.floorZ[token]
    if not (list and type(z) == "number") then return nil end
    local best, gap = nil, 1e9
    for i = 1, len(list) do
        local d = math.abs(list[i] - z)
        if d < gap then best, gap = i, d end
    end
    return best
end
Map.FloorAt = FloorAt

local lastSelect, fractionAt = -10, nil
-- The client's own map position inside the instance (a fraction of the page), for
-- the dungeons whose map the client has: asked once a second.
local function Fraction()
    if not GetPlayerMapPosition then return nil end
    local now = GetTime and GetTime() or 0
    if now - lastSelect >= 1 then
        lastSelect = now
        local u, v = GetPlayerMapPosition("player")
        if not (u and v and (u ~= 0 or v ~= 0)) and SetMapToCurrentZone then
            SetMapToCurrentZone()
            u, v = GetPlayerMapPosition("player")
        end
        if u and v and (u ~= 0 or v ~= 0) then fractionAt = {u, v} else fractionAt = nil end
    end
    return fractionAt
end

-- Where you stand on the open page, in page pixels, or nil: only inside this
-- dungeon, and only where the game's bounds for the page are known.
local inside, checked = false, -10
-- set when your own reading only lands on the page with the axes swapped
local swapped = false

-- A world position (north, west) as a spot on the page with those bounds, or nil off it.
local function Page(b, north, west)
    local px, py = (b[1] - west) / (b[1] - b[2]) * Map.artWidth, (b[3] - north) / (b[3] - b[4]) * Map.artHeight
    if px < 0 or py < 0 or px > Map.artWidth or py > Map.artHeight then return nil end
    return px, py
end

-- The world spot, unless the client's own map position (a fraction of the page)
-- disagrees with it by much or there is none.
local function Believe(px, py, at)
    if at then
        local mx, my = at[1] * Map.artWidth, at[2] * Map.artHeight
        if not px or (px - mx) ^ 2 + (py - my) ^ 2 > (0.08 * Map.artWidth) ^ 2 then return mx, my end
    end
    return px, py
end

local function Standing()
    if not (current and pages and index) then return nil end
    if current.ground then
        if not Map.GroundStanding then return nil end
        return Map.GroundStanding(current)
    end
    if current.building then
        local px, py, on = Map.InteriorSpot(current, "player")
        if not px then return nil end
        return px, py, on, pages[index][1]
    end
    local now = GetTime and GetTime() or 0
    if now - checked >= 1 then
        checked = now
        local here = Map.CurrentInstance and Map.CurrentInstance()
        -- two entrances to one dungeon (Stratholme's) share its first page
        inside = here and (here == current or Map.InstancePages(here)[1][1] == pages[1][1]) and true or false
    end
    if not inside then return nil end
    local token = string.gsub(string.sub(pages[index][1], 6), "_%d+$", "")
    local b = Map.miniBounds and Map.miniBounds[token]
    if not b or token == "BlackMorass" then return nil end
    local north, west, z = World("player")
    local px, py
    if north then
        px, py = Page(b, north, west)
        if px then
            swapped = false
        else
            -- a client that gives (west, north) where (north, west) is expected lands off the page
            px, py = Page(b, west, north)
            if px then swapped = true end
        end
    end
    -- the client's own map position, where it has one, says which to believe
    px, py = Believe(px, py, Fraction())
    if not px then return nil end
    return px, py, FloorAt(token, z), token
end
Map.InstanceStanding = Standing

local turned
local function Arrow()
    local px, py, floorNow, token = Standing()
    if not px then arrow:Hide() return end
    local x, y = Spot(px, py)
    if x < 12 or y < 12 or x > W - 12 or y > H - 12 then arrow:Hide() return end
    arrow:ClearAllPoints()
    arrow:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
    local facing = Map.Facing and Map.Facing() or 0
    if facing ~= turned then
        turned = facing
        local c, s = math.cos(facing) / 2, math.sin(facing) / 2
        arrow:SetTexCoord(0.5 - c + s, 0.5 - s - c, 0.5 - c - s, 0.5 - s + c,
                          0.5 + c + s, 0.5 + s - c, 0.5 + c - s, 0.5 + s + c)
    end
    -- full strength on the floor you stand on, faint on the others
    local shown
    if token then
        local _, pageFloor = PageFloor(pages[index][1])
        shown = pageFloor
    end
    local strength = (floorNow and shown and floorNow ~= shown) and 0.35 or 1
    if arrow.strength ~= strength then
        arrow.strength = strength
        arrow:SetVertexColor(1, 1, 1, strength)
    end
    arrow:Show()
end

-- Party and raid on the open page, by the same transform as your arrow. Only
-- while you stand in this dungeon, and only members the client can place: one
-- it can see (so is in your instance, not outside at the same coordinates) or
-- one it gives a map position for.
local function Members()
    if current.ground then return end -- Battlegrounds.lua draws its own
    if not Map.BeginMarkers then return end
    Map.BeginMarkers()
    if current.building then
        if Map.GroupShown() then
            local _, shown = PageFloor(pages[index][1])
            Map.EachMember(function(unit)
                if UnitIsVisible and not UnitIsVisible(unit) then return end
                if Map.Drifted and Map.Drifted(unit) then return end
                local px, py, on = Map.InteriorSpot(current, unit)
                if not px then return end
                local x, y = Spot(px, py)
                if x < 8 or y < 8 or x > W - 8 or y > H - 8 then return end
                Map.AddMarker(frame, frame.window, unit, x, y, (on and shown and on ~= shown) and 0.35 or 1)
            end)
        end
        Map.EndMarkers()
        return
    end
    local token = string.gsub(string.sub(pages[index][1], 6), "_%d+$", "")
    local b = Map.miniBounds and Map.miniBounds[token]
    if inside and b and token ~= "BlackMorass" and Map.GroupShown() then
        local _, shown = PageFloor(pages[index][1])
        -- a map position says nothing about which of several pages it is on
        local mapped = false
        if GetPlayerMapPosition and len(pages) == 1 then
            local u, v = GetPlayerMapPosition("player")
            mapped = u and v and (u ~= 0 or v ~= 0)
        end
        Map.EachMember(function(unit)
            local px, py, z
            if (not UnitIsVisible or UnitIsVisible(unit)) and not (Map.Drifted and Map.Drifted(unit)) then
                local north, west, height = World(unit)
                if north and not (north == 0 and west == 0) then
                    if swapped then north, west = west, north end
                    px, py = Page(b, north, west)
                    z = height
                end
            end
            if mapped then
                local u, v = GetPlayerMapPosition(unit)
                if u and v and (u ~= 0 or v ~= 0) then px, py = Believe(px, py, {u, v}) end
            end
            if not px then return end
            local x, y = Spot(px, py)
            if x < 8 or y < 8 or x > W - 8 or y > H - 8 then return end
            local on = FloorAt(token, z)
            Map.AddMarker(frame, frame.window, unit, x, y, (on and shown and on ~= shown) and 0.35 or 1)
        end)
    end
    Map.EndMarkers()
end

local follow -- ShowPage, declared below
local function Draw()
    if current.building then
        -- the page follows you up and down the stairs, unless the whole building is shown
        local _, _, on = Standing()
        if on and on ~= current.lastFloor then
            current.lastFloor = on
            if index > 1 and len(pages) > on then follow(on + 1) return end
        end
    end
    -- quests and NPCs change while you stand still: the building's pins are drawn again twice a second
    if current.building and Map.DrawInteriorPins then
        local now = GetTime and GetTime() or 0
        if now - (current.pinsAt or -10) > 0.5 then
            current.pinsAt = now
            Map.DrawInteriorPins(current, frame.window, Spot, W, H)
        end
    end
    Arrow()
    if Map.GroundOverlay then
        Map.GroundOverlay(frame, frame.window, Spot, current, W, H)
    end
    Members()
    if view.x ~= drawn.x or view.y ~= drawn.y or view.scale ~= drawn.scale then
        drawn.x, drawn.y, drawn.scale = view.x, view.y, view.scale
        Picture()
        Marks()
    end
end

local function Fit()
    view.fit = Map.Fit({w = box.w, h = box.h}, W, H)
    view.scale = view.fit
    view.x, view.y = box.x + box.w / 2, box.y + box.h / 2
    animation = nil
    ClampView()
end

local function Column(a, b) return a - floor(a / b) * b end

local function Floors()
    for i, button in ipairs(buttons) do
        local page = pages[i]
        if page and len(pages) > 1 then
            button:SetText(page[2])
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", frame.window, "BOTTOMLEFT", 6 + Column(i - 1, 8) * 78,
                            6 + floor((i - 1) / 8) * 24)
            if i == index then button:LockHighlight() else button:UnlockHighlight() end
            button:Show()
        else
            button:Hide()
        end
    end
end

local function ShowPage(i)
    index = i
    if current.ground then
        box = current.box
    elseif current.building then
        box = Map.InteriorBox(current)
        picture:SetTexture(Map.root .. "Art\\" .. pages[i][1])
    else
        local cut = Map.cuts[pages[i][1]] or {0, 0, Map.artWidth, Map.artHeight}
        box = {x = cut[1], y = cut[2], w = cut[3], h = cut[4]}
        picture:SetTexture(Map.root .. "Art\\" .. pages[i][1])
    end
    Fit()
    if current.ground then
        -- a ground opens on you when you are in it, as the main map does
        local px, py = Standing()
        if px then
            view.x, view.y = px, py
            view.scale = view.fit * 2.5
            ClampView()
        end
    end
    drawn = {}
    Floors()
    Draw()
end
follow = ShowPage

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "OpenMapOctoInstance", UIParent)
    frame:SetFrameStrata("DIALOG")
    -- Well above the world map's own frames (its names are at about +65).
    -- Levels do not pass down to frames already made, so this comes first and
    -- the children are given theirs below.
    local main = OpenMapOctoFrame
    local base = (main and main:GetFrameLevel() or 1) + 200
    frame:SetFrameLevel(base)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetWidth(1024)
    frame:SetHeight(768)
    -- the world map's own border art around a 1002x668 window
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
    reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.reset = reset
    reset:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -110, -35)
    reset:SetWidth(68)
    reset:SetHeight(24)
    reset:SetText("Centre")
    -- on you when you are standing in this dungeon, otherwise the whole picture
    reset:SetScript("OnClick", function()
        local px, py = Standing()
        if not px then Fit() return end
        animation = nil
        -- on you, even where you stand just off the picture
        view.x, view.y = px, py
        view.scale = math.max(view.scale, view.fit * 2.5)
    end)

    local window = CreateFrame("Frame", nil, frame)
    frame.window = window
    window:SetFrameLevel(base + 1)
    window:SetPoint("TOPLEFT", frame, "TOPLEFT", 11, -70)
    window:SetWidth(W)
    window:SetHeight(H)
    window:EnableMouse(true)
    window:EnableMouseWheel(true)
    window:RegisterForDrag("LeftButton")
    -- black ground
    local ground = window:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints(window)
    ground:SetTexture(0, 0, 0, 1)
    picture = window:CreateTexture(nil, "ARTWORK")
    frame.words = CreateFrame("Frame", nil, window)
    frame.words:SetAllPoints(window)
    frame.words:SetFrameLevel(window:GetFrameLevel() + 8)

    -- your own arrow, above the skulls and names
    local me = CreateFrame("Frame", nil, window)
    me:SetAllPoints(window)
    me:SetFrameLevel(window:GetFrameLevel() + 10)
    arrow = me:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    arrow:SetWidth(34)
    arrow:SetHeight(34)
    arrow:Hide()

    for i = 1, 16 do
        local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
        button:SetWidth(76)
        button:SetHeight(22)
        button:SetFrameLevel(window:GetFrameLevel() + 12)
        local number = i
        button:SetScript("OnClick", function() if pages and pages[number] then ShowPage(number) end end)
        button:Hide()
        buttons[i] = button
    end

    local function StartDrag()
        animation = nil
        local x, y = Cursor()
        drag = {x = x, y = y}
    end
    local function StopDrag() drag = nil end
    frame.StartDrag, frame.StopDrag = StartDrag, StopDrag
    window:SetScript("OnDragStart", StartDrag)
    window:SetScript("OnDragStop", StopDrag)
    -- a right click leaves the dungeon map
    window:SetScript("OnMouseUp", function() if arg1 == "RightButton" then Leave() end end)
    window:SetScript("OnMouseWheel", function()
        local delta = arg1
        if not delta or delta == 0 or not box then return end
        -- shift and the wheel step through the floors, as on the old dungeon map
        if IsShiftKeyDown and IsShiftKeyDown() then
            if len(pages) > 1 then
                local next = Clamp(index + (delta > 0 and 1 or -1), 1, len(pages))
                if next ~= index then ShowPage(next) end
            end
            return
        end
        local target = animation and animation.target or view.scale
        -- a building fills the window when fitted: it may be backed away from
        local least = view.fit * ((current and current.building) and 0.4 or 1)
        local scale = Clamp(target * (1.28 ^ delta), least, view.fit * 40)
        if scale == view.scale then animation = nil return end
        local x, y = Cursor()
        animation = {before = view.scale, target = scale, elapsed = 0, dx = x - W / 2, dy = y - H / 2}
    end)
    frame:SetScript("OnUpdate", function()
        if not box then return end
        local elapsed = arg1 or 0
        Shade(elapsed)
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
        Draw()
    end)
    frame:SetScript("OnHide", function()
        drag, animation = nil, nil
        GameTooltip:Hide()
        -- the world map's names come back
        if Map.words then Map.words:Show() end
        if Map.InteriorPinsEnd then Map.InteriorPinsEnd() end
        -- leaving the dungeon you are in, the world map under it goes to you
        if current and (current.building or (Map.CurrentInstance and Map.CurrentInstance() == current))
           and OpenMapOctoFrame and OpenMapOctoFrame:IsShown() and Map.CentreOnPlayer then
            Map.CentreOnPlayer()
        end
    end)
    frame:Hide()
    table.insert(UISpecialFrames, "OpenMapOctoInstance")
end

-- Opens a dungeon's map over the world map. False when it has no picture.
function Map.OpenInstance(place, page)
    if not place then return false end
    local list = Map.InstancePages(place)
    if len(list) == 0 then return false end
    Build()
    current, pages = place, list
    checked, lastSelect, inside, swapped = -10, -10, false, false
    frame.title:SetText(place.name)
    local levels = place.levels and ("Level " .. place.levels .. "    ·    ") or ""
    frame.status:SetText(levels .. "Scroll to zoom · Drag to pan · Right-click for the world map")
    -- sit exactly where the world map does, whatever its scale
    local main = OpenMapOctoFrame
    local scale = 1
    if main and main:IsShown() then
        scale = main:GetScale()
    else
        scale = math.min(1, UIParent:GetWidth() * 0.96 / 1024, UIParent:GetHeight() * 0.96 / 768)
    end
    frame:SetScale(scale)
    -- the world map's names are drawn above everything else: leave them out
    if Map.words then Map.words:Hide() end
    frame:Show()
    ShowPage(page or place.viewFirst or 1)
    return true
end

function Map.CloseInstance()
    if frame and frame:IsShown() then frame:Hide() end
    current = nil
end

function Map.InstanceShown()
    return frame ~= nil and frame:IsShown() and current or nil
end

-- A marker click: open this dungeon, or close it if it is already open.
function Map.ClickInstance(place)
    if not place then return end
    if frame and frame:IsShown() and current == place then
        frame:Hide()
        return
    end
    Map.OpenInstance(place)
end

local aliases = {
    ["lower blackrock spire"] = "Blackrock Spire", ["upper blackrock spire"] = "Blackrock Spire",
    ["the temple of atal'hakkar"] = "The Sunken Temple", ["temple of ahn'qiraj"] = "Ahn'Qiraj",
    ["ruins of ahn'qiraj"] = "Ahn'Qiraj", ["dire maul"] = "Dire Maul East",
}

-- Dire Maul's three wings are one instance map with one zone name, so the wing
-- is told by where you stand: the same split the three pictures were cut on.
local function DireMaulWing()
    local b = Map.miniBounds and Map.miniBounds.DireMaulEast
    local north, west = World("player")
    if not (b and north) or (north == 0 and west == 0) then return nil end
    local px, py = Page(b, north, west)
    if not px then px, py = Page(b, west, north) end
    if not px then return nil end
    if px >= 589 and py >= 278 then return "dire maul east" end
    if py < 392 then return "dire maul north" end
    return "dire maul west"
end

-- Scarlet Monastery's four wings share one instance map and one zone name too; each is its own
-- dungeon here, told by which wing's picture the world position falls on.
local wings = {
    {"ScarletMonastery", "scarlet monastery: graveyard"}, {"ScarletMonastery4f", "scarlet monastery: cathedral"},
    {"ScarletMonastery3f", "scarlet monastery: armory"}, {"ScarletMonastery2f", "scarlet monastery: library"},
}
local function MonasteryWing()
    local north, west = World("player")
    if not north or (north == 0 and west == 0) then return nil end
    for _, wing in ipairs(wings) do
        local b = Map.miniBounds and Map.miniBounds[wing[1]]
        if b and (Page(b, north, west) or Page(b, west, north)) then return wing[2] end
    end
    return nil
end
Map.MonasteryWing = MonasteryWing

-- Where A Dusty Tome can appear in Dire Maul: object 179548's spawns from
-- Questie-Octo's data, as pixels on the page. Off until ticked under Types.
local tomes = {
    DireMaulEast = {{635, 568}, {662, 447}, {709, 515}, {750, 358}, {754, 508}},
    DireMaulNorth = {{219, 236}, {268, 63}, {348, 357}},
    DireMaulWest = {{138, 587}, {228, 556}, {334, 554}},
}
Map.tomes = tomes
local books = {}

local function Tomes(token)
    local list = tomes[token]
    if not (list and Map.IconOn and Map.IconOn("tome")) then list = nil end
    local used = 0
    for _, at in ipairs(list or {}) do
        local x, y = Spot(at[1], at[2])
        if x > 8 and x < W - 8 and y > 8 and y < H - 8 then
            used = used + 1
            local pin = books[used]
            if not pin then
                pin = CreateFrame("Button", nil, frame.window)
                pin:SetWidth(14)
                pin:SetHeight(14)
                pin:SetFrameLevel(frame.window:GetFrameLevel() + 5)
                pin.icon = pin:CreateTexture(nil, "ARTWORK")
                pin.icon:SetAllPoints(pin)
                pin.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
                pin:SetScript("OnEnter", function()
                    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
                    GameTooltip:SetText("A Dusty Tome")
                    GameTooltip:AddLine("One of its possible spawn spots", 1, 1, 1)
                    GameTooltip:Show()
                end)
                pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
                pin:RegisterForDrag("LeftButton")
                pin:SetScript("OnDragStart", function() frame.StartDrag() end)
                pin:SetScript("OnDragStop", function() frame.StopDrag() end)
                pin:SetScript("OnMouseUp", function() if arg1 == "RightButton" then Leave() end end)
                books[used] = pin
            end
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", frame.window, "TOPLEFT", x, -y)
            pin:Show()
        end
    end
    for i = used + 1, len(books) do books[i]:Hide() end
end
Map.DrawTomes = Tomes

-- The dungeon the player is standing in, or nil.
function Map.CurrentInstance()
    if not (IsInInstance and GetRealZoneText and Map.DungeonPlaces) then return nil end
    local inside, kind = IsInInstance()
    if not (inside == true or inside == 1) or kind == "pvp" or kind == "arena" then return nil end
    local zone = string.lower(GetRealZoneText() or "")
    if zone == "" then return nil end
    zone = string.lower((zone == "dire maul" and DireMaulWing()) or (zone == "scarlet monastery" and MonasteryWing())
                        or aliases[zone] or zone)
    local near
    for _, place in ipairs(Map.DungeonPlaces()) do
        local name = string.lower(place.name)
        if name == zone and Map.HasInstanceMap(place) then return place end
        if not near and string.find(name, zone, 1, true) == 1 and not string.find(name, "(", 1, true)
           and Map.HasInstanceMap(place) then
            near = place
        end
    end
    return near
end

-- The map key: closes an open dungeon map (and the world map under it); inside
-- a dungeon it opens that dungeon's map. False when neither applies.
function Map.ToggleInstance()
    if frame and frame:IsShown() then
        frame:Hide()
        if OpenMapOctoFrame and OpenMapOctoFrame:IsShown() then OpenMapOctoFrame:Hide() end
        return true
    end
    local place = Map.CurrentInstance()
    if not place then return false end
    if OpenMapOctoFrame and OpenMapOctoFrame:IsShown() then
        OpenMapOctoFrame:Hide()
        return true
    end
    return Map.OpenInstance(place)
end
