local _, ns = ...

local de = {
  ["Route: %s, %d waypoints, on foot %s, mounted %s."] = "Route: %s, %d Wegpunkte, zu Fuß %s, beritten %s.",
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
  ["Waypoint %d/%d"] = "Wegpunkt %d/%d",
  ["Trail logging %s."] = "Spuraufzeichnung %s.",
  ["on"] = "an",
  ["Drag to move. Ctrl-right-click (Cmd on a Mac) drops the route."] = "Ziehen zum Verschieben. Strg-Rechtsklick (am Mac auch Cmd) verwirft die Route.",
  ["Arrow follows the %s."] = "Der Pfeil richtet sich nach der %s.",
  ["character"] = "Figur",
  ["camera"] = "Kamera",
  ["off"] = "aus",
}

ns.L = setmetatable({}, { __index = function(_, k)
  if GetLocale() == "deDE" and de[k] then return de[k] end
  return k
end })
