# ZugZugGo

## Unreleased

Fixed

- A long route that took more than five seconds to work out started over again and again while you moved off the old route, so the arrow never got a new one. It now finishes, and starts at the place you have reached by then
- "Planning is stuck" no longer shows after a route was simply stopped or just took a little longer

## v1.6.0

New

- Ways down: where a ledge or a steep bank up to 12 yards high saves a detour, the route leads down it instead of all the way round. A fall of that height does no damage. Such a step goes one way only, so no route asks you to climb it
- Before you reach such a step the arrow says so: "Down 10 yd in 30 yd"

Changed

- If working out a route hangs or keeps starting over, ZugZugGo notes what it was doing and says so once in the chat; `/zug debug` shows the last routes it worked out

## v1.5.0

New

- Works with OpenMap: the route on the world map is drawn on top of OpenMap's stitched map at every zoom (it was faint when zoomed out and hidden when zoomed in). If you open the map during a fight, the route shows once the fight is over
- OpenMap's menu has a switch "Route on the world map" in a section ZugZugGo; right-click opens ZugZugGo's options
- With OpenMap MiniMap the route on the minimap stays visible over the painted map, also zoomed far out
- While a long route is worked out, a spinning ring shows where the arrow is (in the middle of the screen with the arrow switched off), with a line from the goblin workshop under it
- In the game's addon list ZugZugGo is filed under Map and shows its logo

Changed

- A long route on the world map costs less while you zoom and pan the map

Fixed

- With OpenMap and without TomTom, a Ctrl-click on OpenMap's map gave two stops at the same place

## v1.4.0

New

- Options (`/zug options`, or Options > AddOns > ZugZugGo): arrow on or off, arrow size from 50 to 150 % (the text under it keeps its size), route on the minimap on or off, route on the world map on or off
- Ctrl-click a spot on the minimap (an ore vein, a herb, anything you see there) and ZugZugGo leads you to it; the destination you had before stays and comes next. No ping is sent for it. You have arrived within 18 yards of the spot, or as soon as you start to mine or pick within 30 yards. Can be switched off in the options
- Ctrl-click on the world map sets your pin also on top of a map icon that swallows the click (a flight master's icon, for one)

Changed

- The arrow points at a spot that glides along the route ahead of you instead of at the next bend: up to 60 yards ahead on a straight way, only a few yards on a winding one, so it turns calmly and no longer swings when you walk a little beside the line
- The time on the arrow goes by your speed right now (mount, form, speed buff, swimming) instead of a fixed walking speed
- A waypoint another addon sets as the place to go now (Questie: Ctrl-click on one of its map icons) becomes the destination and takes the place of your map pin, instead of queueing up behind it as waypoint 2
- The help window (`/zug help`) says how ZugZugGo learns your flight points (open the flight map once with each character) and where the options are

## v1.3.0

New

- Deeprun Tram (Alliance): routes between Stormwind and Ironforge take the tram where that is faster. The chat says "Take the Deeprun Tram to Ironforge", and the route goes on behind the other door

Fixed

- Routes into and out of a city take the direct way; they no longer detour to the flight master or up a gate tower (seen between Stormwind, Goldshire and Westfall)
- Stormwind: routes no longer cut straight through the houses to some pins
- Arrival no longer repeats when the game drops a quest from tracking and takes it up again, or when another addon puts its map pin back at the place you just arrived at (seen with DaylightUI's quest marker)
- Standing near the destination counts as arrived only out of combat; fighting your way to the spot keeps the route
- A quest you arrived at can be clicked again for a new route once you are more than 100 yards away

## v1.2.1

- Arriving at a clicked quest's place is said once; the arrival message and its sound no longer repeat while you stay there

## v1.2.0

New

- Click a quest in the tracker and the route leads there (for quests the game itself shows a place for); a dungeon quest without a place leads to the dungeon's entrance. Untrack the quest or click your pin to end it
- The map pin stays yours: it is no longer moved to every bend of the route
- World map: the whole route is drawn on every map that shows a part of it, also on the other continent and on the map of Azeroth. Flights follow the line the taxi really flies, ships and zeppelins the vessel's course
- World map: with several waypoints each one carries its number, and while the waypoint window is open the way from each waypoint to the next is drawn too
- A pin set on the map of Azeroth works as a destination
- Lifts inside a zone are part of the route
- `/way 45.2,61.0` works (comma between the two numbers)

Changed

- Roads are preferred only in a zone that is dangerous for your character; elsewhere the route takes the shortest way
- The route no longer cuts corners at walls and rocks
- The dock timer for ships and zeppelins is gone, other addons do that job better; a route by ship counts an average wait at the dock
- Flight times are worked out from the line the taxi flies and are no longer timed on each flight
- Learning a flight point while a route is active plans the route again, so the new flight is used at once
- A new map pin that replaces a waypoint chain says so in the chat; a pin outside the known zones says so instead of doing nothing
- The trail log is off by default (`/zug log` turns it on)

Fixed

- Minimap: the route ended at a zone border instead of going on into the next zone
- Passing a zone crossing a few yards beside it did not count, the route stayed on the old zone
- Swimming off the route gave no new route
- A pin on a spot you cannot reach never counted as reached; it now does once you are within 40 yards and have not come closer for ten seconds
- World map: parts of a flight line were drawn without their dashes, and the dashes slid along the line while zooming
- Switching the arrow to character mode ended the route
- The route was planned again and again while you sat on a taxi; a failed automatic plan was repeated in the chat every few seconds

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
