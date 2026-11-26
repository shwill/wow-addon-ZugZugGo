# Wayfinder

Set a pin on the world map (Ctrl-click) and Wayfinder plans the walk there along paths you can really take: around cliffs, up the switchback to the cave, over the bridge instead of through the river. The route is drawn on the world map and the minimap, and an arrow on the screen points to the next bend, turned by the camera. The next bend is set as the game's map waypoint, so the game's own marker stands on it in the world; your destination is kept by Wayfinder.

```
Wayfinder Route: 1843 yd, 14 waypoints, on foot 4:23, mounted 2:44.
```

## How it gets its data

The way graph is computed outside the game from the game's own collision geometry (a Recast navmesh of the zone). Every edge of the graph is a straight line that can be walked, so the arrow never points into a wall. Mounted time uses the fastest ground speed seen while you were mounted.

Zones with a way graph: **Ashenvale**, **Hillsbrad Foothills**, **Alterac Mountains**, **Zephras Isle** (test).

## Commands

| Command | What it does |
|---|---|
| `/wf` | plan the route to the map pin (also happens on its own when you set a pin) |
| `/wf stop` | stop the route (or Ctrl-right-click the arrow; Cmd-right-click works too on a Mac) |
| `/wf log` | trail logging on or off (default on: planned route and the way you walked are kept in the saved variables, for finding errors in the graph) |
| `/wf cam` | arrow follows the camera (default) or your character |
| `/wf from` | test start: route from the current pin instead of from you; set a second pin as the destination (`/wf from off` ends it) |
| `/wf all` | load the way graphs of every zone (addon Wayfinder_AllZones, about 34 MB); happens on its own when you are outside the built-in zones |
| `/wf arrow` | put the arrow back to its place at the top (drag it to move it) |
| `/wf debug` | positions, nearest graph node, route state |

## Caveats

- Nothing is shown inside dungeons and raids: the game gives addons no position there.
- Walking only, inside a zone with a way graph. No flight paths, boats or zone changes yet.
- Not in the graph: jumping down, swimming in deep water, doors and other moving objects, hostile mobs.

## Install

Copy the `Wayfinder` folder to `_forever_/Interface/AddOns/`.
