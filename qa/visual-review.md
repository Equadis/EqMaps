# OpenMap-Octo 0.1.0 visual review (2026-12-08)

**Bottom line:** the Orgrimmar mess is a draw-order bug, confirmed in game. A second, separate fault shows as rectangular seams between neighbouring zones.

![Contact sheet](contact-sheet.png)

## Status

- **Captured:** 18 views in [screenshots/baseline](screenshots/baseline), converted to PNG from the client's JPGs.
- **Not captured:** Icepoint Rock, Stormwind and Ironforge close up, Undercity, Gilneas, Northwind, Tel'Abim and Blackstone close up, player marker at a landmark, `/omo stats`.
- **Zoom steps are estimates** from on-screen sizes.
- Character was in Tanaris, so every region was browsed remotely.
- **Missing inputs:** source zip, build zip, `README.md`, `TEST_REPORT.md` and the original Orgrimmar screenshot were not found. This review reads the installed addon.
- Everything below describes 0.1.0. **0.1.1 changes the stacking** (see next section). Originals are in `original-0.1.0/`.

## 0.12.0 Cave maps (not yet seen in game)

- The client's minimap pictures of caves (dark ground, orange floor) now open in place as you zoom in, at their true position. 243 sheets in `Art/Cave###.blp` (16 MB), placed by `CaveData.lua` and drawn by `Caves.lua`. Each starts to show at 450 px wide and is solid at 730, like the dungeons.
- First one: The Writhing Deep in Feralas (two Hive WMOs, `mini-hive_b` and `mini-hive_d`, found through WMOAreaTable area 1101). Preview: `previews-0.2.0/19-writhing-deep.png`.
- Position comes from the ADT object placements (MODF) in terrain.MPQ; the tile layout (2 px per yard, tile corner at the group's lower-left, rotated by the placement heading minus 90 degrees) was fitted against the WMO meshes (IoU 0.96 to 0.99) and the placement boxes. Checked against known dungeons in both continents.
- Included: all `md_*` cave, den, mine, hive, mound, crypt and tunnel WMOs, Moo cave, Dark Troll, Woodtroll temple, Winterspring cave. Left out: ships, buildings, instances that already have a map, and four placements lying inside Ironforge, Stormwind, Orgrimmar and Thunder Bluff.
- Caves sit one level above the zone art and below dungeon maps (`Data.built.highest` is one higher), so a dungeon covers a cave under it. Caves close together share one sheet (up to 1100 yards).
- No markers: a cave shows only by zooming in. Quest icons stay above it.
- Texture format is DXT1 with 1-bit alpha (new here; the other art is DXT3). Decodes offline; **untested in the game client**.
- Offline test (`test.lua`) opens every cave at 800 px and checks it draws and overlaps nothing: failures 0.

## 0.11.1 Zoom speed (not yet seen in game)

- Textures that leave the screen stay loaded (up to 600) instead of being unloaded and re-read, so zooming back out costs nothing.
- While zooming or dragging, at most 24 new map tiles load per frame; the rest finish a few frames after you stop.
- Only changed settings are sent to the game; icons follow their quests between frames; labels cache their text.
- Offline bench (zoom world to zone and back, 320 frames): client calls 5730 to 3150 a frame, garbage 381 KB to about 80 KB a frame (part of that is the test stub), map tile reloads 16 to 5 a frame. Backups of the old files: `qa/original-0.11.0/`.

## 0.11.0 Orgrimmar gap, sea names, floors (not yet seen in game)

- Faction names use a dark shadow again; Alliance blue is #4175c8.
- The blurred gap north of Orgrimmar is covered with Azshara's mountains and its coast with sea (`Sea/Org*.blp`).
- Sea names are painted out of the zone maps; the world view has one whole Great Sea clear of the continent join. Repainted tiles in `Sea/`, listed in `Patches.lua`; built by `.eco-work/omo/repaint.py` from `org-source.png` and the boxes in `sea.py`.
- Floors: the dungeon closed or changed when the pointer was on a floor button. Fixed. Shift+wheel steps floors.
- Preview: `previews-0.2.0/18-org-and-sea.png`.

## 0.10.2 loose outlines with titles, Ragefire later (not yet seen in game)

- Each cut is now one loose outline (convex hull, 34px margin) round the whole plan and its title banner, so nothing between the outermost points is cut. Character sketches inside it show again.
- Ragefire Chasm opens only once about 800px wide and with the view centre on it, so it stays out of Orgrimmar's way.
- 59 MB of textures. Earlier sets are in `D:/Octowow/.eco-work/omo/art-0.10.0` and `art-0.10.1`.
- Preview: `previews-0.2.0/17-loose-cuts.png`.

## 0.10.1 gentler cuts, cities too (not yet seen in game)

- Dungeon cut-outs keep a wider, softer band of parchment (about 22 page pixels, bays between arms filled in).
- The seven capitals are cut out as well, from loose hand-traced outlines in `drops.py`.
- 95 textures, 51 MB. The 0.10.0 set is in `D:/Octowow/.eco-work/omo/art-0.10.0`.
- Preview: `previews-0.2.0/16-cities.png`.

## 0.10.0 cut-out dungeon maps, portals lined up, Naxxramas later (not yet seen in game)

- Dungeon and entrance maps are drawn without their parchment rectangle: 88 textures in `Art/` (42 MB), placed by `Cuts.lua`. Rebuild with `.eco-work/omo/masks.py` then `bake.py` (banner and sketch boxes in `drops.py`).
- Zooming into a painted portal grows the inside map with its own portal on that spot. The entrance map fades back under it. Only the portal being zoomed lines up: the client draws inside maps at a different scale from the entrance caves.
- Naxxramas appears at about the same zoom as Stratholme, and Stratholme wins when you look at it.
- Preview: `previews-0.2.0/15-maraudon.png`.
- Check in game: any map with a missing room or a leftover scrap. Needs a full game restart.

## 0.9.2 fewer buttons, marker options, new faction colours (not yet seen in game)

- Kalimdor and Eastern Kingdoms buttons removed.
- Options now also show or hide dungeon icons, raid icons, and boats/zeppelins/tram. Inside maps still appear by zooming.
- Names are white unless faction owned: Horde #8c1616, Alliance #162c57, with a pale shadow. Timbermaw Tunnels had no faction entry and kept the old cream; it is white now.
- Preview: `previews-0.2.0/14-colours.png`.

## 0.9.1 default border and auto-centre (not yet seen in game)

- The window uses the default world map's border art at 1024x768, scaled down to fit smaller screens.
- Every opening centres on you. Zoom is kept, but at least close enough to see your area. Where your position is unknown (some instances) the last view stays.
- Preview: `previews-0.2.0/13-border.png`.

## 0.9.0 faction colours and level ranges (not yet seen in game)

- **Options** button: colour names by faction (blue Alliance, red Horde, white contested) and show level ranges, both on by default.
- Ranges: red 5+ levels above you, orange 3-4 above, yellow about your level, green behind, grey far behind. Capitals have no range.
- Preview: `previews-0.2.0/12-labels.png`. Needs a full game restart.

## 0.8.0 dungeons on the world, boats and zeppelins (not yet seen in game)

- Dungeons without an entrance map now sit on the world at true size and appear by zooming, like cities. Zul'Gurub, Karazhan, Stratholme and Naxxramas use the client's own coordinates; the others are placed by laying the inside exit over the outdoor door. Preview: `previews-0.2.0/11-dungeon-alignment.png`.
- Where several overlap, the one nearest the middle of the view shows.
- Dungeons with an entrance map (Deadmines, Maraudon, Blackrock, Dire Maul and so on) still open from the painted portals.
- Boats, zeppelins and the tram from Atlas (`Transports.lua`). Click to jump to the other end. Preview: `previews-0.2.0/10-transports.png`.
- Needs a full game restart (new files).

## 0.7.0 party and raid dots (not yet seen in game)

- Dots for party/raid members, hover for names. Members out of your zone are looked up on the continent maps once a second.
- In battlegrounds M opens the client's own map, since this one has no battleground maps.
- Tested offline only; needs a group to check. `/reload` is enough.

## 0.6.0 M opens this map (not yet seen in game)

- `ToggleWorldMap` (M key, minimap button) now opens OpenMap. It is taken back if another addon (ECO's map window) replaces it.
- The **Default map** button still opens the client's map. M closes it.
- Not on this map yet: party and raid member dots. `/reload` is enough.

## 0.5.1 player arrow (not yet seen in game)

- The yellow square is now the client's `MinimapArrow`, turned by facing (read from the minimap's arrow model). `/reload` is enough.

## 0.5.0 Questie icons (confirmed good in game)

- `Questie.lua` draws Questie-Octo's own map icons and tooltips, following Questie's settings. Meeting stones are left to the dungeon markers.
- Zone narrower than 500 px on screen: quest givers and turn-ins only. Zoomed in: objectives, services and rares too. Capped at 500 icons.
- **Icons: on/off** button in the header. Shift-click an icon opens the quest in Questie.
- No icons inside dungeon maps yet.
- Tested only against a stand-in for Questie. Needs a full game restart.

## 0.4.0 zoom straight into dungeons (confirmed good in game)

- No click viewer. Scroll in on a marker and the inside map fades in; scroll out to leave. Floor buttons show for multi-floor maps.
- Entrance maps carry a marker on each painted portal (Blackrock, Scarlet Monastery, Dire Maul, Maraudon and the rest).
- Raids are green (`Icons/meetingstone-raid.tga`, a recolour of the meeting stone). Upper Blackrock Spire counts as a raid.
- Offline test dives into all dungeons with 0 failures. Preview: `previews-0.2.0/09-dungeon-zoom.png`.
- Needs a full game restart (new texture file).

## 0.3.0 dungeon markers (not yet seen in game)

- A meeting stone icon marks every dungeon and raid (`Dungeons.lua`). Hover for name and level; click to see its inside maps; **Back to map** or scroll down to return.
- All 76 inside pages have complete art in the client. Preview: `previews-0.2.0/08-markers-continent.png`.
- Positions come from Atlas-CFM's markers and are not checked at the doorways in game.
- Markers that would overlap are thinned until you zoom in.
- **Needs a full game restart**, not `/reload`: it adds new files.

## 0.2.0 changes (2026-12-08, not yet seen in game)

Previews in [previews-0.2.0](previews-0.2.0) are rendered offline from your client's art through the addon's own code. They are not game screenshots and omit labels and buttons.

| Request | Change | Preview |
| --- | --- | --- |
| Tidy zone borders | Each zone's own background art now sits under its explored art, faded at the edges. 36 art pieces with straight edges are faded on those sides. | `02-redridge`, `07-durotar` |
| One map | Both continents share one map. The east is 4.5% larger so the sheets match in height. | `01-whole` |
| Soft dungeon and city edges | One fade for all cities and entrance maps. | `03-gnomer-entrance`, `04-orgrimmar` |
| Deeper dungeon maps | Zoom past an entrance map to see inside, with floor buttons. Dire Maul: Overview, West 1-3, East 1-2. | `05-diremaul-inside` |

**Offline test:** 337 views, no same-layer overlap, all dungeon pages switch, player position correct on the moved continent, 0 failures.

**Watch for in game:**

- Fades rely on `SetGradientAlpha`; no other addon here uses it. Hard stripes or inverted fades would mean it behaves differently.
- Up to 1108 textures in one view (0.1.0 capped near 236). Dragging could stutter.
- Blurry continent art still shows where no zone has art, such as east of Redridge and just north of Durotar while zoomed out.

**Zooming into a dungeon** works where the client has an entrance map. Every dungeon also opens from its marker (0.3.0).

## Fix applied in 0.1.1 (not yet seen in game)

- Every detail tile now sits one frame level above the tiles it covers (`Map.Stack` in `Geometry.lua`). Cities go above zone art; smaller zones go above larger ones.
- Overlaps inside a single zone are ordered too.
- **Offline test with a stubbed client:** 370 views, 56,863 overlapping tile pairs, 0 stacking failures. Orgrimmar stacks the same after leaving and returning.
- Uses up to 27 frame levels.
- Expect: no "M" patch (P1 fixed). P6 seams may improve. P2's banner end, P3, P4, P5 and P7 are unchanged.

## Configuration

| Item | Value |
| --- | --- |
| Client | `WoW.exe` 1.12.1 (5875) |
| Addon | 0.1.0 |
| Resolution / UI scale | 3440x1440 / 0.81 (from `Config.wtf`) |
| Canvas size (calculated) | 974 x 640 UI units |
| Map-related addons installed | Questie-Octo, FineZoom, Blizzard_BattlefieldMinimap (enabled state not confirmed) |
| SHA-256 prefix, `Map.lua` | `f3d3f85d8034571a` |
| SHA-256 prefix, `Geometry.lua` | `a9be7196a1fae283` |
| SHA-256 prefix, `Data.lua` | `606647712cd26463` |

## Findings

Screenshot numbers refer to `screenshots/baseline/kalimdor-orgrimmar-NN-*.png`.

**To reproduce 1 to 3:** `/omo`, click Kalimdor, hold the cursor on Orgrimmar, scroll up to the step shown.

### P1. Parent zone art draws over city art (confirmed)

- **Seen:** shots 04 to 07 (steps 13 to 16). A rectangle of Durotar art with a huge "M" cuts into the opaque city map. A second patch shows at the lower right.
- **Why it is stacking:** the patch edges match individual city tile edges. Some city tiles sit above Durotar's art and some below.
- **Cause in code:** all detail tiles share one frame and the `ARTWORK` layer (`Map.lua:99`, `Map.lua:158`). `PaintPool` reuses old textures (`Map.lua:156`), so the `order` list does not set what is on top. The list is also sorted by distance, not zone size (`Map.lua:272`).
- **Inferred:** the client stacks by texture creation order.

### P2. Durotar's banner is wider than the city map (confirmed)

- **Seen:** shots 01 and 02 show that Durotar's art holds the large ORGRIMMAR banner. Shot 03 shows it through the half-faded city, with its right end sticking out past the city edge.
- The lettering sits inside the city rectangle, so fixing P1 should hide it. The banner's right end would remain.

### P3. Two or three names at once (confirmed)

- **Seen:** shots 03 to 07. The addon's small "Orgrimmar" label lands on "The Cleft of Shadow", under the city's own banner.
- **Cause:** a label is drawn for any zone over 58 units wide (`Map.lua:265`).

### P4. City map is a hard-edged rectangle (confirmed)

- **Seen:** shots 03 and 04.
- **Cause:** maps with no overlays are drawn whole (`Map.lua:281`). That applies to 22 of 74 zones: cities, instance entrances, Alah'Thalas, Scarlet Enclave and GM Island.

### P5. Blurry gap north of Orgrimmar and in the sea (new)

- **Seen:** shots 01 and 02. A pixelated yellow block above the banner and blocky water to the east, with a hard edge along the banner's top.
- **Likely cause:** no zone art covers those spots, so the stretched continent map shows. Not verified.

### P6. Rectangular seams between zones (new)

- **Seen:** `eastern-kingdoms-elwynn-westfall-duskwood-01-zone`. Along the Elwynn–Duskwood river there are square steps, a brown strip and a cut-off "WOOD".
- **Reproduce:** `/omo`, Eastern Kingdoms, zoom to the Elwynn–Duskwood border.
- **Likely cause:** neighbouring overlay tiles stack unpredictably (same code as P1). Not verified. P1's city-layer fix would not change this.

### P7. Hyjal shows no detail (new)

- **Seen:** `kalimdor-north-01-regional` to `-03-wider`. Hyjal is a flat yellow shape while its neighbours are detailed.
- **Not explained:** the data lists overlays for Hyjal. Either the textures do not load or they are blank. Check **Default map** on Hyjal and `/omo stats`.

### Stacking changes between visits

- `kalimdor-orgrimmar-08-return-city-fading`, taken after returning, has no "M" patch. `kalimdor-orgrimmar-03` has it at a similar zoom. This fits P1.

### Looks good (keep as references)

- Both continent fits: coastlines, sea art and framing are clean. Labels are readable.
- Durotar–Barrens: no visible seam.
- Teldrassil: island, coast and sea join cleanly.
- City art matches the native map (`kalimdor-orgrimmar-10-native-map`).
- Ashenvale, Azshara and The Barrens art is sharp and lines up.

### Minor

- Zone labels land on painted names, such as "Westfall" over "Sentinel Hill" (same cause as P3).
- Sea west of Westfall and east of Durotar is blocky when zoomed (same as P5).
- A short black bar sits on the map's bottom edge in every addon shot. It may be another UI element. Not checked.

## Zoom steps (wheel notches from continent fit, calculated)

| Region | Label | Detail starts | Detail opaque |
| --- | --- | --- | --- |
| Orgrimmar | 2 | 11 | 13 |
| Durotar | 0 | 1 | 5 |
| The Barrens | 0 | 0 | 2 |
| Ashenvale, Stonetalon | 0 | 1 | 4 |
| Teldrassil | 0 | 1 | 5 |
| Darkshore | 0 | 0 | 4 |
| Stormwind | 1 | 10 | 12 |
| Ironforge | 5 | 13 | 15 |
| Undercity | 4 | 12 | 14 |
| Tirisfal | 0 | 2 | 5 |
| Elwynn, Gilneas | 0 | 3 | 6 |
| Northwind | 0 | 3 | 7 |
| Blackstone Island | 0 | 4 | 8 |
| Tel'Abim | 0 | 3 | 7 |
| Icepoint Rock | 2 | 6 | 10 |

## Proposed changes (1 and 4 done in 0.1.1; 2 and 3 not applied)

1. **City layer:** give no-overlay maps their own frame and pool above `detail`, and raise `top` one level. Fixes P1 for cities.
2. **Fade the parent's city overlay** by `1 - city alpha`. Removes P2's leftover. Do only if it still bothers you after change 1, because blurry continent art shows underneath (see P5).
3. **Hide the addon label** once a city map is opaque. Reduces P3.

4. **Fixed stacking for zones** (for P6): one frame level per size rank, so overlap order never changes. Do after change 1, then recheck the Elwynn–Duskwood shot. It may not remove edges that are painted into the art.

**Repeat after change 1:** shots 03, 04, 05 and 07, then pan away and back, then close and reopen.

## Still to capture

| Shots | Steps |
| --- | --- |
| Icepoint Rock, past the art edge | 0, 6, 10 |
| Stormwind, Ironforge, with Default map | opaque step |
| Tirisfal and Undercity | 5, 14 |
| Gilneas, Northwind, Tel'Abim, Blackstone Island | 8 |
| Ashenvale–Stonetalon, Westfall–Redridge side | 6 |
| Centre and player marker at a landmark | any |
| `/omo stats` on Hyjal | any |
