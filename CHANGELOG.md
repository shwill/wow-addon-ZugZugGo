# ZugZugGo

## Unreleased

Working list, one line per change as it is built; condensed into the version's section when a package is made.

- The road is preferred only in a zone that is dangerous for your character; elsewhere the route takes the shortest way
- The map pin stays yours: it is no longer moved to every bend, and the game's own marker stays on your destination
- Click a quest in the tracker and the route leads there (for quests the game itself shows a marker for); untrack it or click the pin to end it
- A dungeon quest without a place on the map leads to the dungeon's entrance
- A quest the game tracks when you accept it starts a route when none is active
- Flight legs on the world map follow the line the taxi really flies; the flight or ship leg you are on stays drawn
- Lifts inside a zone are part of the route
- `/way 45.2,61.0` works (comma between the two numbers)
- Switching the arrow to character mode no longer ends the route
- No replanning while you sit on a taxi; a failed automatic plan is said once, not every few seconds
- The trail log is off by default (`/zug log` turns it on)
- Minimap: the route no longer ends at a zone border, it goes on into the next zone
- Passing a zone crossing a few yards beside it now counts; the route goes on with the next zone
- Swimming off the route now gives a new route, as on land
- The route no longer cuts corners at walls and rocks: bends are kept where the straight line would leave the walkable ground by more than half a yard
- A pin on a spot you cannot reach counts as reached once you are within 40 yards and have not come closer for ten seconds
- Flight times come from the length of the line the taxi flies and are no longer timed on each flight; a flight over several stops counts the start and landing once
- World map: the dashes of a flight line are drawn along its whole length, and they keep their place while you zoom
- The dock timer for ships and zeppelins is gone, other addons do that job better; a route by ship counts an average wait at the dock
- A new map pin that replaces a waypoint chain says so in the chat
- World map: the whole route is drawn on every map that shows a part of it, also on the other continent and on the map of Azeroth; ship and zeppelin legs follow the vessel's course
- A pin set on the map of Azeroth works as a destination; a pin outside the known zones says so instead of doing nothing
- While the waypoint window is open, the world map also shows the way from each waypoint to the next, thinner and paler than the route you are on
- World map: with several waypoints each one carries its number in the chain
- Learning a flight point while a route is active plans the route again, so the new flight is used at once
- A plan that starts within ten yards of the destination counts as arrived

## v1.1.0

- In a zone that starts five or more levels above your character, the route keeps to the roads instead of cutting across the land
- Long swims are avoided: a lake or a river is still crossed, a long stretch along the coast only where there is no way over land
- The route is drawn as a curve instead of from point to point, on the world map for every part of the way
- `/zug` now opens the waypoint window (`/zug ui` still does); `/zug go` plans the route to the map pin again
- The waypoint window in a new look
- In dungeons and raids, where the arrow is hidden, its spot no longer catches the mouse or shows its tooltip
- First route in three steps: a small window at the first login shows how to set a destination, follow the arrow and end the route; `/zug help` shows it again

## v1.0.0

First release.

- Walking routes to the map pin along paths you can really take, in every zone of Kalimdor and the Eastern Kingdoms, the capital cities and Zephras Isle
- Route on the world map and the minimap, an arrow on the screen to the next bend
- Routes across zones and continents: on foot, by flight path, ship and zeppelin, lifts included
- Roads are preferred, swimming costs more
- Dock timer for ships and zeppelins, flight times measured on every flight
- `/way` and waypoint chains, a window to paste whole lists, the way back to your corpse
- API for other addons and a TomTom stand-in when TomTom is not installed
