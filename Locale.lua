local _, ns = ...

local de = {
  ["Route: %s, on foot %s, mounted %s."] = "Route: %s, zu Fuß %s, beritten %s.",
  ["No way graph here. Known: %s."] = "Hier gibt es kein Wegenetz. Vorhanden: %s.",
  ["Pin is outside the way graph of %s."] = "Der Pin liegt außerhalb des Wegenetzes von %s.",
  ["No walkable spot near you."] = "Kein begehbarer Punkt in deiner Nähe.",
  ["No walkable spot near the pin."] = "Kein begehbarer Punkt in der Nähe des Pins.",
  ["No way found on foot."] = "Kein Weg zu Fuß gefunden.",
  ["Loading the way graph of %s ..."] = "Lade das Wegenetz von %s ...",
  ["Arrived."] = "Angekommen.",
  ["Route stopped."] = "Route gestoppt.",
  ["Off the route, planning again."] = "Vom Weg abgekommen, plane neu.",
  ["Set a pin on the map first (Ctrl-click)."] = "Setz zuerst einen Pin auf der Karte (Strg-Klick).",
  ["Trail logging %s."] = "Spuraufzeichnung %s.",
  ["on"] = "an",
  ["Test start set at the pin. Set another pin as the destination; /wayf from off goes back to your position."] = "Teststart auf den Pin gesetzt. Setz jetzt einen zweiten Pin als Ziel; /wayf from off nimmt wieder deine Position.",
  ["Test start removed, routes start at you again."] = "Teststart entfernt, Routen beginnen wieder bei dir.",
  ["All zones loaded (%d way graphs)."] = "Alle Zonen geladen (%d Wegenetze).",
  ["Could not load %s: %s"] = "Konnte %s nicht laden: %s",
  ["Drag to move. Ctrl-right-click (Cmd on a Mac) drops the route."] = "Ziehen zum Verschieben. Strg-Rechtsklick (am Mac auch Cmd) verwirft die Route.",
  ["Arrow follows the %s."] = "Der Pfeil richtet sich nach der %s.",
  ["character"] = "Figur",
  ["camera"] = "Kamera",
  ["off"] = "aus",
  ["Arrived at %s. Next: %s (%d to go)."] = "Angekommen bei %s. Weiter zu %s (noch %d).",
  ["Waypoint"] = "Wegpunkt",
  ["No waypoints."] = "Keine Wegpunkte.",
  ["Usage: /way [zone] x y [title], /way list, /way next, /way clear"] = "Aufruf: /way [Zone] x y [Titel], /way list, /way next, /way clear",
  ["Unknown zone: %s"] = "Unbekannte Zone: %s",
  ["Your position is not known here."] = "Deine Position ist hier nicht bekannt.",
  ["Coordinates go from 0 to 100."] = "Koordinaten gehen von 0 bis 100.",
  ["That spot is in no zone with a way graph."] = "Dieser Punkt liegt in keiner Zone mit Wegenetz.",
  ["Waypoint %d: %s"] = "Wegpunkt %d: %s",
  ["Your corpse"] = "Deine Leiche",
  ["Route: %s on foot and %d flight(s), about %s."] = "Route: %s zu Fuß und %d Flug/Flüge, etwa %s.",
  ["Take the flight to %s."] = "Nimm den Flug nach %s.",
}

ns.L = setmetatable({}, { __index = function(_, k)
  if GetLocale() == "deDE" and de[k] then return de[k] end
  return k
end })
