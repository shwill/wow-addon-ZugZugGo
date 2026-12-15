# ZugZugGo

Set a pin on the world map (Ctrl-click) and ZugZugGo plans the walk there along paths you can really take: around cliffs, up the switchback to the cave, over the bridge instead of through the river. The route is drawn on the world map and the minimap, and an arrow on the screen points along the way, turned by the camera: at a spot on the route ahead of you, far ahead on a straight way and close on a winding one. Your pin stays where you set it.

The minimap works too: Ctrl-click a spot on it, an ore vein or a herb you see there, and the route leads to it. If you were on your way somewhere, that destination stays and comes next once you have arrived at the spot. The game's ping, which every other click on the minimap sends, is left out for it.

A click on a quest in the quest tracker works like a pin: ZugZugGo leads you to where the game shows that quest. Click your pin again, or untrack the quest, and the quest route ends.

```
ZugZugGo Route: 1843 yd, on foot 4:23, mounted 2:44.
ZugZugGo Route: 2504 yd on foot, 1 flight(s), 0 ride(s) by ship, zeppelin or tram, about 9:00.
ZugZugGo Take the flight to Freewind Post, Thousand Needles.
```

## Down a ledge where it is shorter

Where a ledge or a steep bank up to 12 yards high saves a detour, the route leads down it: off the hill straight to the road below instead of all the way round. A fall of that height does no damage. Such a step goes one way only, so the route never asks you to climb it. Before you reach it the arrow says so ("Down 10 yd in 30 yd"). Example: from the hilltop east of Sun Rock Retreat in Stonetalon down to the flight master, 756 yards instead of 1,193. If you would rather walk around, switch off "Ways down ledges" in the options.

## Waypoints one after another

`/way` sets waypoints by coordinates, as players know it from quest guides. Several waypoints make a chain: ZugZugGo walks you to the first, then on to the next.

```
/way 45.2 61.0 Quest giver
/way 47.9 58.3 The cave
ZugZugGo Arrived at Quest giver. Next: The cave (1 to go).
```

On the world map every waypoint of a chain carries its number, and while the waypoint window is open the way from each waypoint to the next is drawn as well, thinner and paler than the route you are on.

A new map pin (Ctrl-click) replaces the chain and says so in the chat. A clicked quest comes first and the chain goes on after it. When you die and release your spirit, the way back to your corpse comes first; after you are back to life the chain goes on.

For a whole list, `/zug` opens a small window: paste any number of `/way` lines from a guide (with or without the `/way` in front), then **Append** adds them to the chain and **Replace chain** drops the old chain first. Lines that do not fit (unknown zone, no walkable ground there) stay in the box and are named with their line number. Below is the chain, the current waypoint in yellow; the x at the end of a line removes that waypoint, **Delete all** empties the chain.

`/way` is only there when TomTom is not installed (TomTom has its own `/way`). `/zug way ...` works always.

## How it gets its data

The way graph is computed outside the game from the game's own collision geometry (a Recast navmesh of the zone). Every edge of the graph is a straight line that can be walked, so the route never runs through a wall; the arrow may cut a slight bend by a few yards. A pin on a spot you cannot get to (a roof, behind a wall) counts as reached once you are within 40 yards of it and have not come closer for ten seconds. For routes into another zone, a small transit net knows where the zones meet and how far it is between those crossings; ZugZugGo plans over it and leads you leg by leg, the next zone's part when you get to the border. Where flying is faster, a leg leads to the flight master and ZugZugGo tells you where to fly (it learns a character's flight points when you open the flight map at a flight master, so do that once with each character); after the landing the walk goes on from there. Ships and zeppelins work the same way; ZugZugGo does not know when one arrives or leaves, the plan counts half a round trip of waiting. The time on the arrow goes by the speed you have right now, with your mount, form or speed buff; the plan itself (walk or fly) uses the fastest ground speed seen while you were mounted. Water is crossed where that is short: a lake or a river yes, a long swim along the coast only where there is no way over land. In a zone that starts five or more levels above your character, the route keeps to the roads instead of cutting across the land where the mobs stand.

Zones with a way graph: every zone of Kalimdor and the Eastern Kingdoms with the capital cities, and Zephras Isle. All of them ship in the addon (about 45 MB of memory).

## Commands

| Command | What it does |
|---|---|
| `/zug` | (also `/zugzug`, `/zugzuggo`, `/zug ui`) window for the waypoint chain: paste many `/way` lines at once, see the chain, remove waypoints |
| `/zug go` | plan the route to the map pin again (happens on its own when you set a pin) |
| `/way [zone] x y [title]` | add a waypoint at the end of the chain (zone by name or `#mapID`, coordinates 0 to 100); only without TomTom |
| `/way list` / `/way next` / `/way clear` | show the chain, skip the current waypoint, drop all |
| `/zug help` | the three steps of the first route again, with the notes on flights and options (shown on its own at the first login) |
| `/zug way ...` | the same as `/way`, also with TomTom installed |
| `/zug stop` | stop the route (or Ctrl-right-click the arrow; Cmd-right-click works too on a Mac) |
| `/zug log` | trail logging on or off (default off; when on, the planned route and the way you walked are kept in the saved variables, for finding errors in the graph) |
| `/zug cam` | arrow follows the camera (default) or your character |
| `/zug from` | test start: route from the current pin instead of from you; set a second pin as the destination (`/zug from off` ends it) |
| `/zug options` | the options: arrow on or off and its size, route on the minimap on or off, route on the world map on or off, Ctrl-click on the minimap on or off, ways down ledges on or off (also under Options > AddOns > ZugZugGo) |
| `/zug arrow` | put the arrow back to its place at the top (drag it to move it) |
| `/zug debug` | positions, nearest graph node, route state, the last routes worked out |

## Caveats

- Ways down ledges are worked out from the game's terrain and only a few have been walked in the game. Look before you step: a few yards beside the spot the ledge can be higher.
- Nothing is shown inside dungeons and raids: the game gives addons no position there.
- Waypoints in a zone without a way graph are not taken.
- On foot across zone borders, by flight path, ship, zeppelin and (Alliance) the Deeprun Tram between Stormwind and Ironforge where that is faster, also to another continent (Zephras Isle included). Portals are not used.
- The Deeprun Tram counts as about two minutes from door to door (the ride is one minute, the rest is waiting and the walk to the platform). Inside the tram the game gives no position: the arrow is hidden and the route goes on behind the other door.
- Ships and zeppelins: no timetable. The plan counts half a round trip of waiting at the dock, so the time shown for such a route is an average.
- Flight paths count only after you have opened the flight map at a flight master once (that is when the game tells addons which ones you know). Flight times are worked out from the length of the line the taxi flies.
- Quests: those the game itself shows a place for. A dungeon or raid quest without one leads to the entrance of the dungeon it is filed under in the quest log; other quests without a place give no route. A quest the game starts tracking on its own when you accept it starts a route only when no route or waypoint is active; otherwise click it.
- A long route (across zones, with flights or ships) can take a second or two to work out. A spinning ring shows meanwhile where the arrow is, or in the middle of the screen if the arrow is switched off.
- The arrow turns with the camera as long as the game's marker for your pin or quest is on the screen; otherwise it goes by the direction your character faces.
- Not in the graph: jumping down, swimming in deep water, doors and other moving objects, hostile mobs.

## With OpenMap

ZugZugGo works with OpenMap's stitched world map: the route is drawn on top of OpenMap's map art at every zoom, also across the zones next to the one you are in. A Ctrl-click on OpenMap's map drops one of OpenMap's own pins; the pin OpenMap follows is the game's map pin, and that is where ZugZugGo leads you. OpenMap's menu has a switch "Route on the world map" in a section ZugZugGo (right-click: ZugZugGo's options).

If you open the map while you are in combat, OpenMap shows it on a frame of its own and the route does not show on the world map until the fight is over (a map that was open before the fight keeps it; the arrow and the minimap line go on). The same holds with the game's Gamepad UI.

## For other addons

ZugZugGo has a global table `ZugZugGo`. Coordinates are 0 to 1 on a uiMapID.

| Call | What it does |
|---|---|
| `ZugZugGo:AddStop(map, x, y, { title = "..", from = "MyAddon" })` | add a waypoint at the end of the chain; returns it, or `nil` outside the zones with a way graph |
| `ZugZugGo:SetStops({ { map, x, y, title = ".." }, ... })` | replace the chain |
| `ZugZugGo:RemoveStop(stop)`, `ZugZugGo:ClearStops()` | remove one, remove all |
| `ZugZugGo:GetStops()` | the chain, current waypoint first (fields `map`, `u`, `v`, `title`, `from`) |
| `ZugZugGo:GetDistance()` | yards left on the current route |
| `ZugZugGo.RegisterCallback(owner, event, fn)` | events `StopAdded`, `StopRemoved` (stop, reached), `StopReached` (stop, left), `TargetChanged` (stop or nil) |

Without TomTom, ZugZugGo also offers the common part of TomTom's API under `TomTom`, so addons that set TomTom waypoints lead you through ZugZugGo: `AddWaypoint`, `SetCustomWaypoint`, `AddWaypointToCurrentZone`, `RemoveWaypoint`, `ClearWaypoint`, `IsValidWaypoint`, `WaypointExists`, `SetCrazyArrow`, `ClearCrazyArrowPoint`, `GetDistanceToWaypoint`, `GetCurrentPlayerPosition` and the callbacks `WaypointAdded`, `WaypointRemoved`, `ArrowTargetChanged`. `TomTom.ZugZugGo` is `true` there. A waypoint added with `crazy = true` (as Questie does on a Ctrl-click on one of its map icons) becomes the destination at once and takes the place of a map pin; others are appended to the chain. TomTom's arrow controls (`HijackCrazyArrow` and the like) and its settings are not emulated.

## Install

Copy the `ZugZugGo` folder to `_forever_/Interface/AddOns/`.

License: all rights reserved, see `LICENSE`.
