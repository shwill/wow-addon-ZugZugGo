local _, ns = ...
local L = ns.L

local ARRIVE, PASS, OFF, EPS = 10, 25, 40, 6
local sqrt = math.sqrt
local route, ticker, trail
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

function ns.remaining(px, py)
  if not route then return 0 end
  local p = route.pts
  local d = px and d2(px, py, p[route.i][1], p[route.i][2]) or 0
  for k = route.i, #p - 1 do d = d + d2(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2]) end
  return d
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
  route.px, route.py = px, py
  logStep(px, py)
  local p, i = route.pts, route.i
  while i <= #p do
    local here = d2(px, py, p[i][1], p[i][2])
    if here <= ARRIVE then
      i = i + 1
    elseif i < #p and here <= PASS and d2(px, py, p[i + 1][1], p[i + 1][2]) < d2(p[i][1], p[i][2], p[i + 1][1], p[i + 1][2]) then
      i = i + 1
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
  ns.redraw()
  if not IsSwimming() and segDist(px, py, p[i - 1][1], p[i - 1][2], p[i][1], p[i][2]) > OFF and GetTime() - lastPlan > 5 then
    ns.print(L["Off the route, planning again."])
    ns.plan(true)
  end
end

function ns.route() return route end

function ns.plan(quiet)
  lastPlan = GetTime()
  local any = ns.graphs[next(ns.graphs)]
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
  if not px or not ns.inBox(raw, px, py) or not ns.inBox(raw, dx, dy) then
    ns.print(format(L["Pin is outside the way graph of %s."], GetLocale() == "deDE" and raw.nameDE or raw.name))
    return
  end
  local g = ns.graph(ui)
  ns.run(function()
    local function pick(rf, rt)
      local from, to = ns.near(g, px, py, rf), ns.near(g, dx, dy, rt)
      local goal = {}
      for _, tb in ipairs(to) do
        local p = ns.part(g, tb[1])
        if p < 63 and not goal[p] then goal[p] = tb end
      end
      local s, t, best
      for _, fa in ipairs(from) do
        local tb = goal[ns.part(g, fa[1])]
        if tb and (not best or fa[2] + tb[2] < best) then s, t, best = fa[1], tb[1], fa[2] + tb[2] end
      end
      return s, t, #from > 0, #to > 0
    end
    local s, t, hasFrom, hasTo = pick(IsSwimming() and 300 or 80, 120)
    if not s then s, t, hasFrom, hasTo = pick(300, 300) end
    if not hasFrom then ns.print(L["No walkable spot near you."]) return end
    if not hasTo then ns.print(L["No walkable spot near the pin."]) return end
    if not s then ns.print(L["No way found on foot."]) return end
    local path = ns.astar(g, s, t)
    if not path then ns.print(L["No way found on foot."]) return end
    local pts = { { px, py } }
    for _, n in ipairs(path) do pts[#pts + 1] = n end
    pts[#pts + 1] = { dx, dy }
    pts = simplify(pts, EPS)
    local flat, total = {}, 0
    for k, q in ipairs(pts) do
      flat[#flat + 1] = math.floor(q[1] * 10 + 0.5) / 10
      flat[#flat + 1] = math.floor(q[2] * 10 + 0.5) / 10
      if k > 1 then total = total + d2(q[1], q[2], pts[k - 1][1], pts[k - 1][2]) end
    end
    route = { ui = ui, g = raw, pts = pts, i = 2, dest = { dx, dy }, total = total, flat = flat, px = px, py = py }
    startTrail(route)
    if not quiet then
      ns.print(format(L["Route: %s, %d waypoints, on foot %s, mounted %s."], ns.yards(total), #pts - 1, ns.clock(total / 7), ns.clock(total / ns.mountSpeed())))
    end
    ns.redraw()
    ns.showArrow(true)
    if not ticker then ticker = C_Timer.NewTicker(0.25, tick) end
  end)
end

function ns.stop(silent)
  if not silent then
    endTrail("stopped")
    ns.print(L["Route stopped."])
  end
  route = nil
  if ticker then ticker:Cancel() ticker = nil end
  ns.redraw()
  ns.showArrow(false)
end

function ns.debug()
  local any = ns.graphs[next(ns.graphs)]
  local px, py = ns.playerWorld(any)
  local dx, dy = ns.pinWorld(any)
  ns.print("player world", px and format("%.1f %.1f", px, py) or "-", "pin world", dx and format("%.1f %.1f", dx, dy) or "-",
    "facing", tostring(GetPlayerFacing()))
  for ui in pairs(ns.graphs) do
    local g = ns.graph(ui)
    local n = px and ns.near(g, px, py, 80)[1]
    ns.print(ui, "nodes", g.n, "nearest", n and format("%d (%.1f yd, part %d)", n[1], n[2], ns.part(g, n[1])) or "-")
  end
  if route then ns.print("route", route.i, "/", #route.pts, ns.yards(ns.remaining(px, py))) end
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
  if C_Map.HasUserWaypoint() and not route then C_Timer.After(2, function() ns.plan(true) end) end
end)
