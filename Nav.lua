local _, ns = ...
local L = ns.L

local ARRIVE, PASS, OFF, EPS = 10, 25, 40, 6
local sqrt = math.sqrt
local route, pending, uid, ticker, trail
local lastPlan = 0

local function d2(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

local function segDist(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local l = dx * dx + dy * dy
  local t = l > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / l)) or 0
  return d2(px, py, ax + t * dx, ay + t * dy)
end

local function simplify(pts, eps)
  local keep = { [1] = true, [#pts] = true }
  local stack = { { 1, #pts } }
  while #stack > 0 do
    local a, b = unpack(table.remove(stack))
    local best, at = 0, nil
    for i = a + 1, b - 1 do
      local d = segDist(pts[i][1], pts[i][2], pts[a][1], pts[a][2], pts[b][1], pts[b][2])
      if d > best then best, at = d, i end
    end
    if at and best > eps then
      keep[at] = true
      stack[#stack + 1] = { a, at }
      stack[#stack + 1] = { at, b }
    end
  end
  local out = {}
  for i = 1, #pts do if keep[i] then out[#out + 1] = pts[i] end end
  return out
end

local function graphFor(px, py, dx, dy)
  local names = {}
  for ui, g in pairs(ns.graphs) do
    names[#names + 1] = g.name
    if ns.inBox(g, px, py) or ns.inBox(g, dx, dy) then return ui, g end
  end
  return nil, nil, table.concat(names, ", ")
end

local function remaining()
  if not route then return 0 end
  local px, py = ns.playerWorld(route.g)
  local p = route.pts
  local d = px and d2(px, py, p[route.i][1], p[route.i][2]) or 0
  for k = route.i, #p - 1 do d = d + d2(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2]) end
  return d
end

local function clearArrow()
  if uid and TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, uid) end
  uid = nil
end

local function arrow()
  clearArrow()
  if not route or not (TomTom and TomTom.AddWaypoint) then return end
  local p = route.pts[route.i]
  local u, v = ns.toCont(route.g.rect, p[1], p[2])
  local title = format(L["Waypoint %d/%d"], route.i - 1, #route.pts - 1) .. " · " .. ns.yards(remaining())
  uid = TomTom:AddWaypoint(route.g.cont, u, v, { title = "Wayfinder: " .. title, persistent = false, minimap = true, world = false,
    crazy = true, from = "Wayfinder", silent = true, cleardistance = 0, arrivaldistance = ARRIVE })
  if uid and TomTom.SetCrazyArrow then TomTom:SetCrazyArrow(uid, ARRIVE, title) end
end

local function endTrail(result)
  if not trail then return end
  trail.result = result
  trail = nil
end

local function startTrail(r)
  if not ns.db.log then return end
  if trail and trail.dest[1] == r.dest[1] and trail.dest[2] == r.dest[2] then
    trail.replans = trail.replans + 1
    trail.plans[#trail.plans + 1] = r.flat
    return
  end
  endTrail("new route")
  trail = { at = time(), ui = r.ui, dest = r.dest, plans = { r.flat }, walk = {}, replans = 0 }
  local list = ns.db.trails
  list[#list + 1] = trail
  while #list > 30 do table.remove(list, 1) end
end

local function logStep(px, py)
  if not trail then return end
  local w = trail.walk
  local n = #w
  if n >= 2 and d2(px, py, w[n - 1], w[n]) < 3 then return end
  if n >= 8000 then return end
  w[n + 1] = math.floor(px * 10 + 0.5) / 10
  w[n + 2] = math.floor(py * 10 + 0.5) / 10
end

local function tick()
  if not route then return end
  local px, py = ns.playerWorld(route.g)
  if not px then return end
  logStep(px, py)
  local p, i = route.pts, route.i
  local moved = false
  while i <= #p do
    local here = d2(px, py, p[i][1], p[i][2])
    if here <= ARRIVE then
      i = i + 1
      moved = true
    elseif i < #p and here <= PASS and d2(px, py, p[i + 1][1], p[i + 1][2]) < d2(p[i][1], p[i][2], p[i + 1][1], p[i + 1][2]) then
      i = i + 1
      moved = true
    else
      break
    end
  end
  if i > #p then
    ns.print(L["Arrived."])
    endTrail("arrived")
    ns.stop(true)
    return
  end
  route.i = i
  if moved then
    arrow()
    ns.redraw()
  elseif segDist(px, py, p[i - 1][1], p[i - 1][2], p[i][1], p[i][2]) > OFF and GetTime() - lastPlan > 5 then
    ns.print(L["Off the route, planning again."])
    ns.plan(true)
  end
end

function ns.route() return route end

function ns.plan(quiet)
  lastPlan = GetTime()
  local any = next(ns.graphs) and ns.graphs[next(ns.graphs)]
  if not any then return end
  local px, py = ns.playerWorld(any)
  local dx, dy = ns.pinWorld(any)
  if not dx then
    if not quiet then ns.print(L["Set a pin on the map first (Ctrl-click)."]) end
    return
  end
  local ui, raw, known = graphFor(px or dx, py or dy, dx, dy)
  if not ui then
    ns.print(format(L["No way graph here. Known: %s."], known))
    return
  end
  local g = ns.graph(ui)
  if not g then
    pending = quiet and "quiet" or true
    if not quiet then ns.print(format(L["Loading the way graph of %s ..."], GetLocale() == "deDE" and raw.nameDE or raw.name)) end
    return
  end
  if not px or not ns.inBox(raw, px, py) or not ns.inBox(raw, dx, dy) then
    ns.print(format(L["Pin is outside the way graph of %s."], raw.name))
    return
  end
  local from, to = ns.near(g, px, py, 80), ns.near(g, dx, dy, 120)
  if not from[1] then ns.print(L["No walkable spot near you."]) return end
  if not to[1] then ns.print(L["No walkable spot near the pin."]) return end
  local s, t, best
  for a = 1, math.min(#from, 12) do
    for b = 1, math.min(#to, 12) do
      local fa, tb = from[a], to[b]
      if g.C[fa[1]] == g.C[tb[1]] and (not best or fa[2] + tb[2] < best) then
        s, t, best = fa[1], tb[1], fa[2] + tb[2]
      end
    end
  end
  if not s then ns.print(L["No way found on foot."]) return end
  ns.run(function()
    local path = ns.astar(g, s, t)
    if not path then ns.print(L["No way found on foot."]) return end
    local pts = { { px, py } }
    for _, n in ipairs(path) do pts[#pts + 1] = { g.X[n], g.Y[n] } end
    pts[#pts + 1] = { dx, dy }
    pts = simplify(pts, EPS)
    local flat, total = {}, 0
    for k, q in ipairs(pts) do
      flat[#flat + 1] = math.floor(q[1] * 10 + 0.5) / 10
      flat[#flat + 1] = math.floor(q[2] * 10 + 0.5) / 10
      if k > 1 then total = total + d2(q[1], q[2], pts[k - 1][1], pts[k - 1][2]) end
    end
    route = { ui = ui, g = raw, pts = pts, i = 2, dest = { dx, dy }, total = total, flat = flat }
    startTrail(route)
    if not quiet then
      ns.print(format(L["Route: %s, %d waypoints, on foot %s, mounted %s."], ns.yards(total), #pts - 1, ns.clock(total / 7), ns.clock(total / ns.mountSpeed())))
    end
    arrow()
    ns.redraw()
    if not ticker then ticker = C_Timer.NewTicker(0.5, tick) end
  end)
end

function ns.graphReady()
  if pending then
    local quiet = pending == "quiet"
    pending = nil
    ns.plan(quiet)
  end
end

function ns.stop(silent)
  if not silent then
    endTrail("stopped")
    ns.print(L["Route stopped."])
  end
  route = nil
  clearArrow()
  if ticker then ticker:Cancel() ticker = nil end
  ns.redraw()
end

function ns.debug()
  local any = ns.graphs[next(ns.graphs)]
  local px, py = ns.playerWorld(any)
  local dx, dy = ns.pinWorld(any)
  ns.print("player world", px and format("%.1f %.1f", px, py) or "-", "pin world", dx and format("%.1f %.1f", dx, dy) or "-")
  local wp = C_Map.GetBestMapForUnit("player")
  local zp = wp and C_Map.GetPlayerMapPosition(wp, "player")
  if zp then ns.print("map", wp, format("%.2f %.2f", zp.x * 100, zp.y * 100)) end
  local cont, v = C_Map.GetWorldPosFromMapPos(any.ui, CreateVector2D(0, 0))
  if v then ns.print("api topleft of", any.ui, cont, format("%.1f %.1f", v:GetXY()), "data", any.box[2], any.box[4]) end
  for ui in pairs(ns.graphs) do
    local g = ns.graph(ui)
    if g and px then
      local n = ns.near(g, px, py, 80)[1]
      ns.print(ui, "nodes", g.n, "nearest", n and format("%d (%.1f yd, z %.1f)", n[1], n[2], g.Z[n[1]]) or "-")
    else
      ns.print(ui, g and "ready" or "loading")
    end
  end
  if route then ns.print("route", route.i, "/", #route.pts, ns.yards(remaining())) end
  ns.print("map", ns.mapInfo())
end

ns.on("USER_WAYPOINT_UPDATED", function()
  if C_Map.HasUserWaypoint() then
    C_Timer.After(0.1, function() ns.plan() end)
  elseif route then
    endTrail("pin removed")
    ns.stop(true)
  end
end)

ns.on("PLAYER_ENTERING_WORLD", function()
  for ui in pairs(ns.graphs) do ns.graph(ui) end
  if C_Map.HasUserWaypoint() and not route then C_Timer.After(2, function() ns.plan(true) end) end
end)
