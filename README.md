# Wayfinder

Set a pin on the world map (Ctrl-click) and Wayfinder plans the walk there along paths you can really take: around cliffs, up the switchback to the cave, over the bridge instead of through the river. The route is drawn on the world map and the minimap, and an arrow on the screen points to the next bend, turned by the camera. The next bend is set as the game's map waypoint, so the game's own marker stands on it in the world; your destination is kept by Wayfinder.

```
Wayfinder Route: 1843 yd, on foot 4:23, mounted 2:44.
Wayfinder Route: 2504 yd on foot, 1 flight(s), 0 ship(s) or zeppelin(s), about 9:00.
Wayfinder Take the flight to Freewind Post, Thousand Needles.
```

## Waypoints one after another

`/way` sets waypoints by coordinates, as players know it from quest guides. Several waypoints make a chain: Wayfinder walks you to the first, then on to the next.

```
/way 45.2 61.0 Quest giver
/way 47.9 58.3 The cave
Wayfinder Arrived at Quest giver. Next: The cave (1 to go).
```

A new map pin (Ctrl-click) replaces the chain. When you die and release your spirit, the way back to your corpse comes first; after you are back to life the chain goes on.

For a whole list, `/wayf ui` opens a small window: paste any number of `/way` lines from a guide (with or without the `/way` in front), then **Append** adds them to the chain and **Replace chain** drops the old chain first. Lines that do not fit (unknown zone, no walkable ground there) stay in the box and are named with their line number. Below is the chain, the current waypoint in yellow; the x at the end of a line removes that waypoint, **Delete all** empties the chain.

`/way` is only there when TomTom is not installed (TomTom has its own `/way`). `/wayf way ...` works always.

## How it gets its data

The way graph is computed outside the game from the game's own collision geometry (a Recast navmesh of the zone). Every edge of the graph is a straight line that can be walked, so the arrow never points into a wall. For routes into another zone, a small transit net knows where the zones meet and how far it is between those crossings; Wayfinder plans over it and leads you leg by leg, the next zone's part when you get to the border. Where flying is faster, a leg leads to the flight master and Wayfinder tells you where to fly; after the landing the walk goes on from there. Ships and zeppelins work the same way, and at a dock a small timer shows when each one arrives and leaves. Mounted time uses the fastest ground speed seen while you were mounted.

Zones with a way graph: **Ashenvale**, **Hillsbrad Foothills**, **Alterac Mountains**, **Zephras Isle** (test).

## Commands

| Command | What it does |
|---|---|
| `/wayf` | plan the route to the map pin (also happens on its own when you set a pin) |
| `/way [zone] x y [title]` | add a waypoint at the end of the chain (zone by name or `#mapID`, coordinates 0 to 100); only without TomTom |
| `/way list` / `/way next` / `/way clear` | show the chain, skip the current waypoint, drop all |
| `/wayf ui` | window for the waypoint chain: paste many `/way` lines at once, see the chain, remove waypoints |
| `/wayf way ...` | the same as `/way`, also with TomTom installed |
| `/wayf stop` | stop the route (or Ctrl-right-click the arrow; Cmd-right-click works too on a Mac) |
| `/wayf log` | trail logging on or off (default on: planned route and the way you walked are kept in the saved variables, for finding errors in the graph) |
| `/wayf cam` | arrow follows the camera (default) or your character |
| `/wayf from` | test start: route from the current pin instead of from you; set a second pin as the destination (`/wayf from off` ends it) |
| `/wayf all` | load the way graphs of every zone (addon Wayfinder_AllZones, about 34 MB); happens on its own when you are outside the built-in zones |
| `/wayf arrow` | put the arrow back to its place at the top (drag it to move it) |
| `/wayf debug` | positions, nearest graph node, route state |

## Caveats

- Nothing is shown inside dungeons and raids: the game gives addons no position there.
- Waypoints in a zone without a way graph are not taken. A waypoint in another zone stays in the chain, but the route there is only planned once you are in its zone.
- On foot across zone borders, by flight path, ship and zeppelin where that is faster, also to another continent (Zephras Isle included). The Deeprun Tram and portals are not used.
- Dock timer: the round trips are known, but not where in its round a ship is. Wayfinder learns that the first time you ride it (it sees you leave the dock with it) and keeps it; until then the timer says so and the plan counts half a round trip of waiting. Times for the Riverglades and Zephras Isle lines may be up to about 25 s off.
- Flight paths count only after you have opened the flight map at a flight master once (that is when the game tells addons which ones you know). Flight times start as estimates; every flight you take is timed and the measured time is used from then on.
- Not in the graph: jumping down, swimming in deep water, doors and other moving objects, hostile mobs.

## For other addons

Wayfinder has a global table `Wayfinder`. Coordinates are 0 to 1 on a uiMapID.

| Call | What it does |
|---|---|
| `Wayfinder:AddStop(map, x, y, { title = "..", from = "MyAddon" })` | add a waypoint at the end of the chain; returns it, or `nil` outside the zones with a way graph |
| `Wayfinder:SetStops({ { map, x, y, title = ".." }, ... })` | replace the chain |
| `Wayfinder:RemoveStop(stop)`, `Wayfinder:ClearStops()` | remove one, remove all |
| `Wayfinder:GetStops()` | the chain, current waypoint first (fields `map`, `u`, `v`, `title`, `from`) |
| `Wayfinder:GetDistance()` | yards left on the current route |
| `Wayfinder.RegisterCallback(owner, event, fn)` | events `StopAdded`, `StopRemoved` (stop, reached), `StopReached` (stop, left), `TargetChanged` (stop or nil) |

Without TomTom, Wayfinder also offers the common part of TomTom's API under `TomTom`, so addons that set TomTom waypoints lead you through Wayfinder: `AddWaypoint`, `SetCustomWaypoint`, `AddWaypointToCurrentZone`, `RemoveWaypoint`, `ClearWaypoint`, `IsValidWaypoint`, `WaypointExists`, `SetCrazyArrow`, `ClearCrazyArrowPoint`, `GetDistanceToWaypoint`, `GetCurrentPlayerPosition` and the callbacks `WaypointAdded`, `WaypointRemoved`, `ArrowTargetChanged`. `TomTom.Wayfinder` is `true` there. TomTom's arrow controls (`HijackCrazyArrow` and the like) and its settings are not emulated.

## Install

Copy the `Wayfinder` folder to `_forever_/Interface/AddOns/`.
