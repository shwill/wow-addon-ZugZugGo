local ADDON, ns = ...
local L = ns.L

ZugZugGoGraphs = ZugZugGoGraphs or {}
ns.graphs = ZugZugGoGraphs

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
  print("|cff88ccffZugZugGo|r", ...)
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
  local x, y, _, inst = UnitPosition("player")
  if x and inst == g.map and not issecretvalue(x) and not issecretvalue(y) then return x, y end
  local p = C_Map.GetPlayerMapPosition(g.cont, "player")
  if not p then return end
  local u, v = p.x, p.y
  if issecretvalue and (issecretvalue(u) or issecretvalue(v)) then return end
  return ns.toWorld(g.rect, u, v)
end

function ns.mapWorld(g, m, u, v)
  if ns.contOf(m) ~= g.cont then
    local l, r, t, b = C_Map.GetMapRectOnMap(g.cont, m)
    if not l or r <= l or b <= t then return end
    u, v = (u - l) / (r - l), (v - t) / (b - t)
    if u < 0 or u > 1 or v < 0 or v > 1 then return end
    return ns.toWorld(g.rect, u, v)
  end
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

ns.OPT = { arrow = true, minimap = true, map = true, size = 100, click = true, drops = true }

function ns.mountSpeed()
  return math.max(ns.char.mountSpeed or 0, 7 * 1.6)
end

ns.on("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  ZugZugGoDB = ZugZugGoDB or {}
  ZugZugGoDB.trails = ZugZugGoDB.trails or {}
  ZugZugGoDB.log = nil
  ZugZugGoCharDB = ZugZugGoCharDB or {}
  ns.db, ns.char = ZugZugGoDB, ZugZugGoCharDB
  ns.db.opt = ns.db.opt or {}
  for k, v in pairs(ns.OPT) do
    if ns.db.opt[k] == nil then ns.db.opt[k] = v end
  end
end)

C_Timer.NewTicker(2, function()
  if not ns.char or not IsMounted() or UnitOnTaxi("player") then return end
  local _, run = GetUnitSpeed("player")
  if run and not issecretvalue(run) and run > 7.5 and run > (ns.char.mountSpeed or 0) and run < 30 then ns.char.mountSpeed = run end
end)

SLASH_ZUGZUGGO1 = "/zug"
SLASH_ZUGZUGGO2 = "/zugzug"
SLASH_ZUGZUGGO3 = "/zugzuggo"
SlashCmdList.ZUGZUGGO = function(msg)
  local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
  if cmd == "stop" then
    ns.stop()
  elseif cmd == "log" then
    ns.db.trail = not ns.db.trail
    ns.print(format(L["Trail logging %s."], ns.db.trail and L["on"] or L["off"]))
  elseif cmd == "debug" then
    ns.debug()
  elseif cmd == "from" then
    ns.setOrigin(arg ~= "off")
  elseif cmd == "arrow" then
    ns.resetArrow()
  elseif cmd == "options" or cmd == "config" then
    ns.options()
  elseif cmd == "help" then
    ns.tutorial()
  elseif cmd == "ui" then
    ns.toggleUI()
  elseif cmd == "way" then
    ns.way((msg or ""):match("^%s*%S+%s*(.*)$"))
  elseif cmd == "cam" then
    ns.setMode(ns.char.mode == "char" and "camera" or "char")
    ns.print(format(L["Arrow follows the %s."], ns.char.mode == "char" and L["character"] or L["camera"]))
  elseif cmd == "go" then
    ns.plan()
  else
    ns.toggleUI()
  end
end
