# EqMaps

A continuous world map for the OctoWoW 1.12.1 client. Press **M** to open it.

(Formerly OpenMap-Octo. Saved variables keep their `OpenMapOcto*` names, so settings carry over once `EqUI\migrate_settings.py` has copied `OpenMap-Octo.lua` to `EqMaps.lua`.)

![Both continents on one map, and zone detail](docs/preview.png)

![Zooming from the world into Eastern Kingdoms, Stranglethorn Vale and Zul'Gurub](docs/zoom.gif)

*Previews are rendered offline from the client's map art, so icons and the player arrow are not shown.*

## Screenshots

![Both continents on one map](docs/shot-world.png)
*Both continents on one map.*

![Stranglethorn Vale and its neighbours](docs/shot-zone.png)
*Zoom in and every zone shows its own detailed art.*

![Zul'Gurub inside the map](docs/shot-dungeon.png)
*Keep going and a dungeon opens in place, lined up with the world.*

## Features

* **One map**: Kalimdor and the Eastern Kingdoms sit side by side. Scroll to zoom and drag to pan, with no zone-by-zone clicking.
* **Zoom into dungeons**: Dungeons and raids show on the map with the meeting stone icon (raids in green). Zoom in on one and its inside map fades in, lined up with the entrance. Floors have buttons, or hold Shift and scroll.
* **Caves**: The game's own cave maps (dark ground, orange floor) open in place at their true position when you zoom in, such as The Writhing Deep in Feralas.
* **Even zoom**: Every zone's own art fades in at the same zoom, whatever its size. Dungeon maps and cities wait until they are big enough to read.
* **Cities and zones in place**: Cities and dungeon maps are cut to their shape and placed at their true position, so neighbours join up.
* **Questie icons**: Quest givers, turn-ins, objectives and vendors from Questie-Octo are drawn on the map. A header button turns them on or off.
* **pfQuest nodes**: Quest and spawn nodes from pfQuest are drawn too, with its own icons, colours and tooltips. The same header button hides them.
* **Townsfolk, gathering and guard directions**: The **Types** button switches each kind of icon: quest icons, class and profession trainers, vendors, repairs, innkeepers, flight masters, banks, auctions, mailboxes, stables, rares, herbs, ore, chests, fishing pools, and the flag a guard's directions leave. Trainers are only those this computer has met.
* **Waypoints**: `/way 45 60 Vendor`, `/way Duskwood 45 60`, or Ctrl-click the map. An arrow points the way with the true distance in yards, across zones; the spot is marked on the map and minimap, and where you died is marked for you. `/way help` lists the rest.
* **Minimap**: Classic Overhaul's minimap: square map, zone and clock bar, coordinates, move and resize, addon button drawer, class icons for your group, and stacked quest pins thinned. Its switches are in Options.
* **Minimap terrain**: The world is drawn from the game's own minimap pictures, sharp when zoomed in, with zone and sub-zone names. Untick it in Options for the painted map. Dungeons, raids, Ironforge and Undercity show their minimap floor plans; Shift and the wheel steps through floors. Blackrock Mountain shows one dungeon at a time, picked by button. Hold Alt and drag a dungeon picture to move it; Alt and right-click puts it back.

Skulls mark bosses; point at one for its name and level. They can be turned off in Options. Summoned bosses with no fixed spot, and Gilneas City, have none.
* **Boats, zeppelins and the tram**: Click a route marker to jump to where it lands.
* **You and your group**: Your arrow and party or raid dots show, also on dungeon, raid and battleground maps (class colours, names on hover, faint on other floors; switch under Types), and **Centre** snaps back to you. The map recentres on you each time it opens.
* **Zone names and levels**: Names are coloured by faction and show a level range, coloured by difficulty against your level. Each part can be switched off in Options.
* **Default map**: A button switches to the stock world map. Battlegrounds use it automatically.

## Install

**With EqUpdater**

1. EqUpdater > Add git addon > paste `https://github.com/Equadis/EqMaps` > Add > Done.

**By hand**

1. Open your `Interface\AddOns` folder.
2. Save the zip there and extract it. Done. The folder can stay named `EqMaps-main`.

Restart the game after installing or updating, because new art needs a full restart.

Commands: `/omo` (open) and `/omo stats` (draw statistics).

## Credits

Map art belongs to the game client. See `ATTRIBUTION.txt` and `UPSTREAM-LICENSE.txt`.
