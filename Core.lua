local ADDON, ns = ...
local L = ns.L

WayfinderGraphs = WayfinderGraphs or {}
ns.graphs = WayfinderGraphs

local f = CreateFrame("Frame")
local handlers = {}
f:SetScript("OnEvent", function(_, ev, ...)
  for _, fn in ipairs(handlers[ev]) do fn(...) end
end)

function ns.on(ev, fn)
  if not handlers[ev] then
    handlers[ev] = {}
    f:RegisterEvent(ev)
  end
  table.insert(handlers[ev], fn)
end

function ns.print(...)
  print("|cff88ccffWayfinder|r", ...)
end

function ns.toWorld(rect, u, v)
  return rect[2] - v * (rect[2] - rect[1]), rect[4] - u * (rect[4] - rect[3])
end

function ns.toCont(rect, x, y)
  return (rect[4] - y) / (rect[4] - rect[3]), (rect[2] - x) / (rect[2] - rect[1])
end

local contCache = {}
function ns.contOf(m)
  if not m then return end
  if contCache[m] ~= nil then return contCache[m] or nil end
  local id, info = m, C_Map.GetMapInfo(m)
  while info and info.mapType and info.mapType > 2 and info.parentMapID and info.parentMapID > 0 do
    local up = C_Map.GetMapInfo(info.parentMapID)
    if not up or not up.mapType or up.mapType < 2 then break end
    id, info = info.parentMapID, up
  end
  local c = info and info.mapType and info.mapType >= 2 and id or false
  contCache[m] = c
  return c or nil
end

function ns.playerWorld(g)
  if ns.contOf(C_Map.GetBestMapForUnit("player")) ~= g.cont then return end
  local p = C_Map.GetPlayerMapPosition(g.cont, "player")
  if not p then return end
  local u, v = p.x, p.y
  if issecretvalue and (issecretvalue(u) or issecretvalue(v)) then return end
  return ns.toWorld(g.rect, u, v)
end

function ns.mapWorld(g, m, u, v)
  if ns.contOf(m) ~= g.cont then return end
  if m ~= g.cont then
    local l, r, t, b = C_Map.GetMapRectOnMap(m, g.cont)
    if not l or r <= l or b <= t then return end
    u, v = l + u * (r - l), t + v * (b - t)
  end
  return ns.toWorld(g.rect, u, v)
end

function ns.pinWorld(g)
  local p = C_Map.GetUserWaypoint()
  if not p then return end
  return ns.mapWorld(g, p.uiMapID, p.position.x, p.position.y)
end

function ns.inBox(g, x, y)
  local b = g.box
  return x >= b[1] - 150 and x <= b[2] + 150 and y >= b[3] - 150 and y <= b[4] + 150
end

function ns.clock(s)
  s = math.floor(s + 0.5)
  if s >= 3600 then return format("%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60) end
  return format("%d:%02d", s / 60, s % 60)
end

function ns.yards(d)
  return format("%d yd", d + 0.5)
end

function ns.mountSpeed()
  return math.max(ns.char.mountSpeed or 0, 7 * 1.6)
end

ns.on("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  WayfinderDB = WayfinderDB or {}
  WayfinderDB.trails = WayfinderDB.trails or {}
  if WayfinderDB.log == nil then WayfinderDB.log = true end
  WayfinderCharDB = WayfinderCharDB or {}
  ns.db, ns.char = WayfinderDB, WayfinderCharDB
end)

C_Timer.NewTicker(2, function()
  if not ns.char or not IsMounted() or UnitOnTaxi("player") then return end
  local _, run = GetUnitSpeed("player")
  if run and not issecretvalue(run) and run > 7.5 and run > (ns.char.mountSpeed or 0) and run < 30 then ns.char.mountSpeed = run end
end)

function ns.loadAll(auto)
  if C_AddOns.IsAddOnLoaded("Wayfinder_AllZones") then return false end
  local ok, why = C_AddOns.LoadAddOn("Wayfinder_AllZones")
  if not ok then
    if not auto then ns.print(format(L["Could not load %s: %s"], "Wayfinder_AllZones", tostring(why))) end
    return false
  end
  local n = 0
  for _ in pairs(ns.graphs) do n = n + 1 end
  ns.print(format(L["All zones loaded (%d way graphs)."], n))
  return true
end

SLASH_WAYFINDER1 = "/wayf"
SLASH_WAYFINDER2 = "/wayfinder"
SlashCmdList.WAYFINDER = function(msg)
  local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
  if cmd == "stop" then
    ns.stop()
  elseif cmd == "log" then
    ns.db.log = not ns.db.log
    ns.print(format(L["Trail logging %s."], ns.db.log and L["on"] or L["off"]))
  elseif cmd == "debug" then
    ns.debug()
  elseif cmd == "from" then
    ns.setOrigin(arg ~= "off")
  elseif cmd == "all" then
    ns.loadAll()
  elseif cmd == "arrow" then
    ns.resetArrow()
  elseif cmd == "ui" then
    ns.toggleUI()
  elseif cmd == "way" then
    ns.way((msg or ""):match("^%s*%S+%s*(.*)$"))
  elseif cmd == "cam" then
    ns.setMode(ns.char.mode == "char" and "camera" or "char")
    ns.print(format(L["Arrow follows the %s."], ns.char.mode == "char" and L["character"] or L["camera"]))
  else
    ns.plan()
  end
end
