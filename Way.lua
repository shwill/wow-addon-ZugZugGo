local _, ns = ...
local L = ns.L

local cbs = {}
local deathAt

local function fire(ev, ...)
  for _, fn in pairs(cbs[ev] or {}) do
    local ok, err = pcall(fn, ev, ...)
    if not ok then geterrorhandler()(err) end
  end
end

function ns.stops()
  ns.char.stops = ns.char.stops or {}
  return ns.char.stops
end

function ns.stopLabel(s)
  if s.title and s.title ~= "" then return s.title end
  if s.u then return format("%.1f %.1f", s.u * 100, s.v * 100) end
  return L["Waypoint"]
end

local function same(a, b)
  return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function journal(old, list, reached)
  local gone = 0
  for _, s in ipairs(old) do
    if s ~= reached and not s.corpse then gone = gone + 1 end
  end
  for _, s in ipairs(list) do
    if not s.corpse then gone = gone - 1 end
  end
  if gone < 1 then return end
  local by = {}
  local stack = debugstack(2, 8, 0) or ""
  for file, line in stack:gmatch("([%w_]+%.lua)%]:(%d+)") do by[#by + 1] = file .. ":" .. line end
  if not by[1] then by[1] = stack:sub(1, 300) end
  local log = ns.char.log or {}
  ns.char.log = log
  log[#log + 1] = { at = time(), was = #old, now = #list, by = table.concat(by, " < "), ghost = UnitIsDeadOrGhost("player") or nil,
    map = C_Map.GetBestMapForUnit("player") }
  while #log > 20 do table.remove(log, 1) end
end

function ns.setStops(list, noPlan, reached)
  local old = ns.stops()
  local was = old[1]
  local keep = {}
  for _, s in ipairs(list) do keep[s] = true end
  pcall(journal, old, list, reached)
  ns.char.stops = list
  for _, s in ipairs(old) do
    if not keep[s] then fire("StopRemoved", s, s == reached) end
  end
  local had = {}
  for _, s in ipairs(old) do had[s] = true end
  for _, s in ipairs(list) do
    if not had[s] then fire("StopAdded", s) end
  end
  local now = list[1]
  if now ~= was then
    fire("TargetChanged", now)
    if not noPlan then
      ns.stop(true, true)
      if now then ns.plan(true, now) end
    end
  end
  ns.redraw()
  if ns.refreshUI then ns.refreshUI() end
end

local function notice(text, last)
  UIErrorsFrame:AddMessage(text, 1, 0.82, 0)
  PlaySound(last and SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON)
end

function ns.arrived(dest)
  local s = ns.stops()
  local done = s[1]
  if not same(done, dest) then
    notice(L["Arrived."], true)
    return ns.stop(true)
  end
  local rest = {}
  for k = 2, #s do rest[#rest + 1] = s[k] end
  if rest[1] then
    notice(format(L["Arrived at %s. Next: %s (%d to go)."], ns.stopLabel(done), ns.stopLabel(rest[1]), #rest))
  else
    notice(L["Arrived."], true)
  end
  fire("StopReached", done, #rest)
  ns.setStops(rest, false, done)
  if done.pin then ns.dropPin() end
end

local function walkable(s)
  local k = ns.keyAt(s.map, s[1], s[2], s[3])
  return k and ns.near(ns.graph(k), s[1], s[2], 300)[1]
end

function ns.makeStop(m, u, v, opts)
  local d = ns.pointDest(m, u, v)
  if not d then return end
  opts = opts or {}
  d.map, d.u, d.v, d.title, d.from, d.corpse = m, u, v, opts.title, opts.from, opts.corpse
  return d
end

function ns.addStop(s, at)
  local list = {}
  for _, o in ipairs(ns.stops()) do list[#list + 1] = o end
  table.insert(list, math.min(at or #list + 1, #list + 1), s)
  ns.setStops(list)
  return s
end

function ns.removeStop(s)
  local list = {}
  for _, o in ipairs(ns.stops()) do if o ~= s then list[#list + 1] = o end end
  if not list[1] then return ns.stop(true) end
  ns.setStops(list)
  if s.pin then ns.dropPin() end
end

local zones
local function norm(s) return (s:lower():gsub("[%s%p]", "")) end

local function findZone(name)
  if name:match("^#%d+$") then
    local id = tonumber(name:sub(2))
    return C_Map.GetMapInfo(id) and id
  end
  if not zones then
    zones = {}
    for _, i in ipairs(C_Map.GetMapChildrenInfo(947, nil, true) or {}) do
      zones[#zones + 1] = { i.mapID, norm(i.name), i.mapType }
    end
    table.sort(zones, function(a, b) return a[3] < b[3] end)
  end
  local n, best = norm(name), nil
  for _, z in ipairs(zones) do
    if z[2] == n then return z[1] end
    if not best and z[2]:sub(1, #n) == n then best = z[1] end
  end
  return best
end

local function showList()
  local s = ns.stops()
  if not s[1] then return ns.print(L["No waypoints."]) end
  for k, o in ipairs(s) do
    local info = o.map and C_Map.GetMapInfo(o.map)
    ns.print(format("%d. %s%s", k, ns.stopLabel(o), info and " (" .. info.name .. ")" or ""))
  end
end

local function split(msg)
  local t, at = {}, nil
  for w in msg:gmatch("%S+") do t[#t + 1] = w end
  for k = 1, #t - 1 do
    if tonumber(t[k]) and tonumber(t[k + 1]) then at = k break end
  end
  return t, at
end

local function parse(msg)
  local t, at = split((msg:gsub("(%d),(%d)", "%1.%2"):gsub(",", " ")))
  if not at then t, at = split((msg:gsub(",", " "))) end
  if not at then return nil, L["No coordinates."] end
  local m
  if at > 1 then
    local name = table.concat(t, " ", 1, at - 1)
    m = findZone(name)
    if not m then return nil, format(L["Unknown zone: %s"], name) end
  else
    m = C_Map.GetBestMapForUnit("player")
    if not m then return nil, L["Your position is not known here."] end
  end
  local x, y = tonumber(t[at]), tonumber(t[at + 1])
  if x < 0 or x > 100 or y < 0 or y > 100 then return nil, L["Coordinates go from 0 to 100."] end
  local title = at + 2 <= #t and table.concat(t, " ", at + 2) or nil
  local s = ns.makeStop(m, x / 100, y / 100, { title = title, from = "/way" })
  if not s then return nil, L["That spot is in no zone with a way graph."] end
  if not walkable(s) then return nil, L["No walkable spot near the pin."] end
  return s
end

function ns.way(msg)
  msg = msg or ""
  local c = msg:match("^%s*(%S+)")
  c = c and c:lower()
  if not c or c == "list" then return showList() end
  if c == "clear" or c == "reset" then return ns.stop() end
  if c == "next" or c == "skip" then
    local s = ns.stops()
    if not s[1] then return ns.print(L["No waypoints."]) end
    return ns.removeStop(s[1])
  end
  local s, err = parse(msg)
  if not s then
    return ns.print(err == L["No coordinates."] and L["Usage: /way [zone] x y [title], /way list, /way next, /way clear"] or err)
  end
  ns.addStop(s)
  local n = #ns.stops()
  ns.print(format(L["Waypoint %d: %s"], n, ns.stopLabel(s)))
end

function ns.importWays(text, replace)
  local add, bad, left, n = {}, {}, {}, 0
  for raw in (text .. "\n"):gmatch("(.-)\r?\n") do
    local line = raw:match("^%s*(.-)%s*$")
    if line ~= "" then
      n = n + 1
      local body = line:gsub("^/%a+%s+[Ww][Aa][Yy]%s+", ""):gsub("^/%a+%s+", "")
      local s, err = parse(body)
      if s then
        add[#add + 1] = s
      else
        bad[#bad + 1] = format(L["Line %d: %s"], n, err)
        left[#left + 1] = line
      end
    end
  end
  if add[1] then
    local list = {}
    for _, o in ipairs(ns.stops()) do
      if not replace or o.corpse then list[#list + 1] = o end
    end
    for _, s in ipairs(add) do list[#list + 1] = s end
    ns.setStops(list)
  end
  return #add, bad, table.concat(left, "\n")
end

local function corpseStop()
  for _, s in ipairs(ns.stops()) do if s.corpse then return s end end
end

local function toCorpse()
  if IsInInstance() or not UnitIsGhost("player") or corpseStop() then return end
  local s
  local m = C_Map.GetBestMapForUnit("player")
  local p = m and C_DeathInfo.GetCorpseMapPosition(m)
  if p and p.x and not issecretvalue(p.x) and (p.x ~= 0 or p.y ~= 0) then
    s = ns.makeStop(m, p.x, p.y, { title = L["Your corpse"], corpse = true })
  end
  if not s and deathAt then
    s = ns.makeStop(deathAt[1], deathAt[2], deathAt[3], { title = L["Your corpse"], corpse = true })
  end
  if s then ns.addStop(s, 1) end
end

ns.on("PLAYER_DEAD", function()
  deathAt = nil
  if IsInInstance() then return end
  local m = C_Map.GetBestMapForUnit("player")
  local p = m and C_Map.GetPlayerMapPosition(m, "player")
  if p and not issecretvalue(p.x) then deathAt = { m, p.x, p.y } end
end)

ns.on("PLAYER_ALIVE", function() C_Timer.After(1, toCorpse) end)

ns.on("PLAYER_UNGHOST", function()
  deathAt = nil
  local s = corpseStop()
  if s then ns.removeStop(s) end
end)

ZugZugGo = {}

function ZugZugGo:AddStop(m, x, y, opts)
  local s = ns.makeStop(m, x, y, opts)
  if not s then return nil, "no way graph" end
  return ns.addStop(s)
end

function ZugZugGo:SetStops(points)
  local out = {}
  for _, p in ipairs(points) do
    local s = ns.makeStop(p[1], p[2], p[3], p)
    if s then out[#out + 1] = s end
  end
  if not out[1] then return ns.stop(true) end
  ns.setStops(out)
  return out
end

function ZugZugGo:RemoveStop(s) ns.removeStop(s) end
function ZugZugGo:ClearStops() ns.stop(true) end

function ZugZugGo:GetStops()
  local out = {}
  for k, s in ipairs(ns.stops()) do out[k] = s end
  return out
end

function ZugZugGo:GetDistance()
  local r = ns.route()
  if not r then return end
  return ns.remaining(r.px, r.py)
end

function ZugZugGo.RegisterCallback(owner, ev, fn)
  cbs[ev] = cbs[ev] or {}
  cbs[ev][owner] = fn
end

function ZugZugGo.UnregisterCallback(owner, ev)
  if cbs[ev] then cbs[ev][owner] = nil end
end

function ZugZugGo.UnregisterAllCallbacks(owner)
  for _, t in pairs(cbs) do t[owner] = nil end
end

local function tomtomOn()
  if C_AddOns.IsAddOnLoaded("TomTom") then return true end
  local ok, st = pcall(C_AddOns.GetAddOnEnableState, "TomTom", UnitName("player"))
  return ok and type(st) == "number" and st > 0
end

local function shim()
  local T, uids, ttcbs = {}, {}, {}
  local function uidOf(s)
    for u, o in pairs(uids) do if o == s then return u end end
  end
  local function tfire(ev, ...)
    for _, fn in pairs(ttcbs[ev] or {}) do
      local ok, err = pcall(fn, ev, ...)
      if not ok then geterrorhandler()(err) end
    end
  end
  ZugZugGo.RegisterCallback(T, "StopRemoved", function(_, s)
    local u = uidOf(s)
    if u then uids[u] = nil tfire("WaypointRemoved", u) end
  end)
  ZugZugGo.RegisterCallback(T, "TargetChanged", function(_, s) tfire("ArrowTargetChanged", s and uidOf(s)) end)

  function T:AddWaypoint(m, x, y, opts)
    opts = opts or {}
    if not (m and x and y) then return end
    local title = opts.title
    local wp = opts.from == "OpenMap" and C_Map.GetUserWaypoint()
    if wp and wp.uiMapID == m and math.abs(wp.position.x - x) < 1e-3 and math.abs(wp.position.y - y) < 1e-3 then
      return { m, x, y, title = title, from = "OpenMap" }
    end
    for u in pairs(uids) do
      if u[1] == m and u[2] == x and u[3] == y and u.title == title then return u end
    end
    local s
    for _, o in ipairs(ns.stops()) do
      if o.map == m and o.u == x and o.v == y and o.title == title then s = o end
    end
    local new = not s
    s = s or ns.makeStop(m, x, y, { title = title, from = opts.from or opts.source })
    if not s then return end
    local u = { m, x, y }
    for k, v in pairs(opts) do u[k] = v end
    u.title, u.from = title, opts.from or opts.source or "?"
    uids[u] = s
    if new and opts.crazy then
      local list, rest, pin = {}, {}, nil
      for _, o in ipairs(ns.stops()) do
        if o.corpse then list[#list + 1] = o elseif o.pin then pin = true else rest[#rest + 1] = o end
      end
      list[#list + 1] = s
      for _, o in ipairs(rest) do list[#list + 1] = o end
      ns.setStops(list)
      if pin then ns.dropPin() end
    elseif new then
      ns.addStop(s)
    end
    tfire("WaypointAdded", u)
    return u
  end
  function T:SetCustomWaypoint(m, x, y, opts)
    opts = opts or {}
    opts.persistent = false
    return self:AddWaypoint(m, x, y, opts)
  end
  function T:AddWaypointToCurrentZone(x, y, title)
    local m = C_Map.GetBestMapForUnit("player")
    if m then return self:AddWaypoint(m, x / 100, y / 100, { title = title }) end
  end
  function T:RemoveWaypoint(u)
    local s = type(u) == "table" and uids[u]
    if s then ns.removeStop(s) end
  end
  T.ClearWaypoint = T.RemoveWaypoint
  function T:IsValidWaypoint(u) return uids[u] ~= nil end
  function T:WaypointExists(m, x, y, title)
    for u in pairs(uids) do
      if u[1] == m and u[2] == x and u[3] == y and u.title == title then return true end
    end
    return false
  end
  function T:SetCrazyArrow(u)
    local s = uids[u]
    if not s then return end
    local list = { s }
    for _, o in ipairs(ns.stops()) do if o ~= s then list[#list + 1] = o end end
    ns.setStops(list)
  end
  function T:ClearCrazyArrowPoint(remove)
    local s = ns.stops()[1]
    if s and remove then ns.removeStop(s) end
  end
  function T:GetDistanceToWaypoint(u)
    if uids[u] and uids[u] == ns.stops()[1] then return ZugZugGo:GetDistance() end
  end
  function T:GetCurrentPlayerPosition()
    local m = C_Map.GetBestMapForUnit("player")
    local p = m and C_Map.GetPlayerMapPosition(m, "player")
    if p and not issecretvalue(p.x) then return m, p.x, p.y end
  end
  function T:DefaultCallbacks() return {} end
  function T:HideWaypoint() end
  function T:ShowWaypoint() end
  function T.RegisterCallback(owner, ev, fn)
    ttcbs[ev] = ttcbs[ev] or {}
    ttcbs[ev][owner] = fn
  end
  function T.UnregisterCallback(owner, ev)
    if ttcbs[ev] then ttcbs[ev][owner] = nil end
  end
  function T.UnregisterAllCallbacks(owner)
    for _, t in pairs(ttcbs) do t[owner] = nil end
  end
  T.ZugZugGo = true
  TomTom = T
end

if not TomTom and not tomtomOn() then shim() end

ns.on("PLAYER_LOGIN", function()
  if C_AddOns.IsAddOnLoaded("TomTom") then return end
  SLASH_ZUGZUGGO_WAY1 = "/way"
  SlashCmdList.ZUGZUGGO_WAY = ns.way
end)

ns.on("ZONE_CHANGED_NEW_AREA", function()
  local s = ns.stops()[1]
  if s and not ns.route() then ns.plan(true, s, true) end
end)
