local _, ns = ...
local L = ns.L

local ARRIVE, PASS, OFF, EPS, LOOK = 10, 25, 40, 6, 200
local sqrt = math.sqrt
local route, ticker, trail, own
local lastPlan, gen = 0, 0
local lastErr, dropped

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

local contList
local function conts()
  if contList then return contList end
  local out, seen = {}, {}
  for _, g in pairs(ns.graphs) do
    if not seen[g.cont] then seen[g.cont] = true out[#out + 1] = g end
  end
  if out[1] then contList = out end
  return out
end

function ns.here()
  local o = ns.char.origin
  if o then return o[1], o[2], o[3] end
  for _, g in ipairs(conts()) do
    local x, y = ns.playerWorld(g)
    if x then return x, y, g.cont end
  end
end

function ns.pinDest()
  local wp = C_Map.GetUserWaypoint()
  for _, g in ipairs(conts()) do
    local x, y = ns.pinWorld(g)
    if x then return { x, y, g.cont, map = wp.uiMapID } end
  end
end

function ns.pointDest(m, u, v)
  for _, g in ipairs(conts()) do
    local x, y = ns.mapWorld(g, m, u, v)
    if x then return { x, y, g.cont, map = m } end
  end
end

local function graphFor(px, py, cont, d)
  local names, near = {}, nil
  for ui, g in pairs(ns.graphs) do
    names[#names + 1] = GetLocale() == "deDE" and g.nameDE or g.name
    if g.cont == cont and px and ns.inBox(g, px, py) then
      if d and d[3] == cont and ns.inBox(g, d[1], d[2]) then return ui, g, nil, true end
      near = near or { ui, g }
    end
  end
  table.sort(names)
  if near then return near[1], near[2] end
  return nil, nil, table.concat(names, ", ")
end

function ns.remaining(px, py)
  if not route then return 0 end
  local p = route.pts
  local d = px and d2(px, py, p[route.i][1], p[route.i][2]) or 0
  for k = route.i, #p - 1 do d = d + d2(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2]) end
  return d + (route.after or 0)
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

local function camera() return ns.char.mode ~= "char" end

local function mapPos(r, x, y)
  local cu, cv = ns.toCont(r.g.rect, x, y)
  local l, rr, t, b = C_Map.GetMapRectOnMap(r.g.ui, r.g.cont)
  if l and rr ~= l and b ~= t then
    local u, v = (cu - l) / (rr - l), (cv - t) / (b - t)
    if u >= 0 and u <= 1 and v >= 0 and v <= 1 then return r.g.ui, u, v end
  end
  return r.g.cont, cu, cv
end

local function forget()
  own = nil
  ns.char.own = nil
end

local function clearBend()
  own = own or ns.char.own
  if own then
    own = nil
    ns.char.own = nil
    dropped = C_Map.HasUserWaypoint() or nil
    C_Map.ClearUserWaypoint()
  end
end

local function setBend()
  if not route or not camera() or ns.char.origin then return clearBend() end
  local p = route.pts[route.i]
  local m, u, v = mapPos(route, p[1], p[2])
  if own and own.i == route.i and own.m == m then return end
  if not C_Map.CanSetUserWaypointOnMap(m) then return end
  own = { m = m, u = u, v = v, i = route.i }
  ns.char.own = own
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(m, u, v))
  C_SuperTrack.SetSuperTrackedUserWaypoint(true)
end

local function isOwn(wp)
  own = own or ns.char.own
  if not own or not wp then return false end
  local u, v = wp.position.x, wp.position.y
  return wp.uiMapID == own.m and math.abs(u - own.u) < 1e-3 and math.abs(v - own.v) < 1e-3
end

local function ahead(p, i, px, py)
  local best, at = segDist(px, py, p[i - 1][1], p[i - 1][2], p[i][1], p[i][2]) + 0.01, nil
  local run = d2(px, py, p[i][1], p[i][2])
  for k = i, #p - 1 do
    if run > LOOK then break end
    local d = segDist(px, py, p[k][1], p[k][2], p[k + 1][1], p[k + 1][2])
    if d <= best and d <= OFF then best, at = d, k end
    run = run + d2(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2])
  end
  if at then return at + 1 end
  local a, b = p[i], p[i + 1]
  if d2(px, py, b[1], b[2]) < d2(a[1], a[2], b[1], b[2]) and segDist(a[1], a[2], px, py, b[1], b[2]) <= PASS then return i + 1 end
end

local function tick()
  if not route or route.pending or ns.char.origin then return end
  if route.sailing then
    local sv = route.sailing
    local x, y, c = ns.playerHere()
    if not x then return end
    if c == sv.tc and d2(x, y, sv.tx, sv.ty) < 80 then
      local d = route.dest
      ns.stop(true, true)
      return ns.plan(true, d, true)
    end
    if not (c == sv.c and d2(x, y, sv.x, sv.y) < 150) and ns.offCourse(sv.id, x, y, c) > 60 and GetTime() - lastPlan > 5 then
      ns.plan(true, route.dest, true)
    end
    return
  end
  local px, py = ns.playerWorld(route.g)
  if not px then
    if ns.playerHere() then
      local d = route.dest
      ns.stop(true, true)
      ns.plan(true, d, true)
    end
    return
  end
  if route.flying then
    local f = route.flying
    if not UnitOnTaxi("player") and d2(px, py, f.x, f.y) > 150 and GetTime() - lastPlan > 5 then
      ns.plan(true, route.dest, true)
    end
    return
  end
  route.px, route.py = px, py
  logStep(px, py)
  local p, i = route.pts, route.i
  while i <= #p do
    local to = i < #p and ahead(p, i, px, py)
    if d2(px, py, p[i][1], p[i][2]) <= ARRIVE then
      i = i + 1
    elseif to then
      i = to
    else
      break
    end
  end
  if i > #p then
    if route.legs and route.leg < #route.legs then return ns.nextLeg() end
    endTrail("arrived")
    ns.arrived(route.dest)
    return
  end
  route.i = i
  if camera() then
    if not C_Map.HasUserWaypoint() then forget() end
    setBend()
  end
  if i ~= route.di or px ~= route.dx or py ~= route.dy then
    route.di, route.dx, route.dy = i, px, py
    ns.redraw()
  end
  if not IsSwimming() and not UnitOnTaxi("player") and segDist(px, py, p[i - 1][1], p[i - 1][2], p[i][1], p[i][2]) > OFF and GetTime() - lastPlan > 5 then
    ns.plan(true, route.dest, true)
  end
end

function ns.route() return route end

local function walk(ui, px, py, dx, dy, tnode, snode)
  local g = ns.graph(ui)
  local function pick(rf, rt)
    local from = snode and { { snode, 0 } } or ns.near(g, px, py, rf)
    local to = tnode and { { tnode, 0 } } or ns.near(g, dx, dy, rt)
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
  if not hasFrom then return nil, L["No walkable spot near you."] end
  if not hasTo then return nil, L["No walkable spot near the pin."] end
  if not s then return nil, L["No way found on foot."] end
  local path = ns.astar(g, s, t)
  if not path then return nil, L["No way found on foot."] end
  local pts = { { px, py } }
  for _, n in ipairs(path) do pts[#pts + 1] = n end
  pts[#pts + 1] = { dx, dy }
  pts = simplify(pts, EPS)
  local total = 0
  for k = 2, #pts do total = total + d2(pts[k][1], pts[k][2], pts[k - 1][1], pts[k - 1][2]) end
  return pts, total
end

local function flatten(pts)
  local flat = {}
  for _, q in ipairs(pts) do
    flat[#flat + 1] = math.floor(q[1] * 10 + 0.5) / 10
    flat[#flat + 1] = math.floor(q[2] * 10 + 0.5) / 10
  end
  return flat
end

local function legEnd(leg, dest)
  if leg.key == "fly" or leg.key == "sail" then return ns.hub(leg.hub) end
  return ns.legTarget(leg, dest)
end

local function preview(r)
  if not r.legs then return end
  r.later = {}
  ns.run(function()
    for n = r.leg + 1, #r.legs do
      if route ~= r then return end
      local leg = r.legs[n]
      if leg.key == "fly" or leg.key == "sail" then
        local ax, ay, ac = ns.hub(r.legs[n - 1].hub)
        local bx, by, bc = ns.hub(leg.hub)
        local g
        for _, o in pairs(ns.graphs) do if o.cont == ac then g = o break end end
        if g and ac == bc then
          r.later[n] = { g = g, pts = { { ax, ay }, { bx, by } }, kind = leg.key }
          ns.redraw()
        end
      else
        local sx, sy = legEnd(r.legs[n - 1], r.dest)
        local tx, ty, tnode = ns.legTarget(leg, r.dest)
        local pts = walk(leg.key, sx, sy, tx, ty, tnode, ns.hubNode(leg.key, r.legs[n - 1].hub))
        if route ~= r then return end
        if pts then
          r.later[n] = { g = ns.graphs[leg.key], pts = pts }
          ns.redraw()
        end
      end
    end
  end)
end

local function begin(r, quiet)
  r.i, r.flat, r.px, r.py = 2, flatten(r.pts), r.pts[1][1], r.pts[1][2]
  route = r
  lastErr = nil
  ns.char.dest = r.dest
  forget()
  setBend()
  startTrail(r)
  if not quiet then
    local t = r.total
    if r.legs and (r.legs.fly or r.legs.sail) then
      ns.print(format(L["Route: %s on foot, %d flight(s), %d ship(s) or zeppelin(s), about %s."], ns.yards(r.walkYd), r.legs.fly or 0, r.legs.sail or 0,
        ns.clock(r.sec)))
    else
      ns.print(format(L["Route: %s, on foot %s, mounted %s."], ns.yards(t), ns.clock(t / 7), ns.clock(t / ns.mountSpeed())))
    end
  end
  ns.redraw()
  preview(r)
  ns.showArrow(not ns.char.origin)
  if not ticker then ticker = C_Timer.NewTicker(0.25, tick) end
end

local function startMap()
  local o = ns.char.origin
  if o then return o.map end
  return C_Map.GetBestMapForUnit("player")
end

function ns.nextLeg()
  local r = route
  local n = r.leg + 1
  local leg = r.legs[n]
  if leg.key == "fly" then
    local last = r.pts[#r.pts]
    r.flying, r.leg, r.after, r.afterSec = { x = last[1], y = last[2], to = leg.taxi }, n, leg.after, leg.afterSec
    ns.print(format(L["Take the flight to %s."], ns.taxiName(leg.taxi)))
    ns.showArrow(false)
    return
  end
  if leg.key == "sail" then
    local id, i, j = leg.ship[1], leg.ship[2], leg.ship[3]
    local S = ZugZugGoTransit.S[id]
    local x, y, c = ns.hub(S.stops[i].hub)
    local tx, ty, tc = ns.hub(S.stops[j].hub)
    r.sailing, r.leg, r.after, r.afterSec = { id = id, i = i, j = j, x = x, y = y, c = c, tx = tx, ty = ty, tc = tc }, n, leg.after, leg.afterSec
    local known, wait = ns.shipWait(id, i)
    local label = ns.shipLabel(id, j)
    if known == nil then
      ns.print(format(L["Take the %s."], label))
    else
      ns.print(format(L["Take the %s, it leaves in %s."], label, ns.clock(wait)))
    end
    ns.showArrow(false)
    return
  end
  local px, py = ns.playerWorld(ns.graphs[leg.key])
  if not px then px, py = r.pts[#r.pts][1], r.pts[#r.pts][2] end
  local h = r.legs[r.leg].hub
  local hx, hy = ns.hub(h or 0)
  local from = h and d2(px, py, hx, hy) < 60 and ns.hubNode(leg.key, h) or nil
  r.pending = true
  local mine = gen
  ns.run(function()
    local tx, ty, tnode = ns.legTarget(leg, r.dest)
    local pts = walk(leg.key, px, py, tx, ty, tnode, from)
    if mine ~= gen or route ~= r then return end
    if not pts then return ns.plan(true, r.dest, true) end
    r.pending, r.flying = nil, nil
    r.ui, r.g, r.pts, r.leg, r.after, r.afterSec = leg.key, ns.graphs[leg.key], pts, n, leg.after, leg.afterSec
    r.i, r.flat = 2, flatten(pts)
    if trail then trail.plans[#trail.plans + 1] = r.flat end
    forget()
    setBend()
    ns.redraw()
    ns.showArrow(not ns.char.origin)
  end)
end

function ns.landed()
  if route and route.flying then
    local d = route.dest
    ns.stop(true, true)
    ns.plan(true, d, true)
  end
end

function ns.playerHere()
  for _, g in ipairs(conts()) do
    local x, y = ns.playerWorld(g)
    if x then return x, y, g.cont end
  end
end

function ns.plan(quiet, dest, auto)
  lastPlan = GetTime()
  if not next(ns.graphs) then return end
  local function fail(text)
    if auto and text == lastErr then return end
    lastErr = text
    ns.print(text)
  end
  local px, py, cont = ns.here()
  if not dest then
    local wp = C_Map.GetUserWaypoint()
    if wp and not isOwn(wp) then
      dest = ns.pinDest()
      if dest then ns.setStops({ dest }, true) end
    end
    dest = dest or ns.stops()[1] or route and route.dest
  end
  if not dest then
    if not quiet then ns.print(L["Set a pin on the map first (Ctrl-click)."]) end
    return
  end
  if not px then return fail(L["Your position is not known here."]) end
  local dx, dy = dest[1], dest[2]
  local ui, raw, known, both = graphFor(px, py, cont, dest)
  local sk, dk = ns.keyAt(startMap(), px, py, cont), ns.keyAt(dest.map, dx, dy, dest[3])
  if not ui then return fail(format(L["No way graph here. Known: %s."], known)) end
  if both and sk and dk then
    if sk ~= dk then both = false else ui, raw = sk, ns.graphs[sk] end
  end
  gen = gen + 1
  local mine = gen
  if both then
    ns.run(function()
      if mine ~= gen then return end
      local pts, total = walk(ui, px, py, dx, dy)
      if mine ~= gen then return end
      if not pts then return fail(total) end
      local cap = total / ns.speed() - 30
      if total > 1500 and ns.transitBound(px, py, dx, dy, raw.cont) < cap then
        local legs, sec, yd = ns.chain(ui, px, py, ui, dx, dy, cap * ns.speed())
        if mine ~= gen then return end
        if legs and (legs.fly or legs.sail) and sec < cap then
          local leg = legs[1]
          local tx, ty, tnode = ns.legTarget(leg, dest)
          local first = walk(leg.key, px, py, tx, ty, tnode)
          if mine ~= gen then return end
          if first then
            return begin({ ui = leg.key, g = ns.graphs[leg.key], pts = first, dest = dest, total = yd, walkYd = yd, sec = sec, legs = legs,
              leg = 1, after = leg.after, afterSec = leg.afterSec }, quiet)
          end
        end
      end
      begin({ ui = ui, g = raw, pts = pts, dest = dest, total = total }, quiet)
    end)
    return
  end
  if not sk or not dk then
    return fail(format(L["Pin is outside the way graph of %s."], GetLocale() == "deDE" and raw.nameDE or raw.name))
  end
  ns.run(function()
    if mine ~= gen then return end
    local legs, sec, yd = ns.chain(sk, px, py, dk, dx, dy)
    if mine ~= gen then return end
    if not legs then return fail(L["No way found on foot."]) end
    local leg = legs[1]
    local tx, ty, tnode = ns.legTarget(leg, dest)
    local pts = walk(leg.key, px, py, tx, ty, tnode)
    if mine ~= gen then return end
    if not pts then return fail(L["No way found on foot."]) end
    begin({ ui = leg.key, g = ns.graphs[leg.key], pts = pts, dest = dest, total = yd, walkYd = yd, sec = sec, legs = legs, leg = 1,
      after = leg.after, afterSec = leg.afterSec }, quiet)
  end)
end

function ns.stop(silent, keep)
  if not silent then
    endTrail("stopped")
    ns.print(L["Route stopped."])
  end
  if not keep then ns.setStops({}, true) end
  gen = gen + 1
  route = nil
  ns.char.dest = nil
  clearBend()
  if ticker then ticker:Cancel() ticker = nil end
  ns.redraw()
  ns.showArrow(false)
end

function ns.setOrigin(on)
  if on then
    local d = ns.pinDest()
    if not d then return ns.print(L["Set a pin on the map first (Ctrl-click)."]) end
    ns.stop(true)
    ns.char.origin = d
    ns.redraw()
    ns.print(L["Test start set at the pin. Set another pin as the destination; /zug from off goes back to your position."])
  else
    ns.char.origin = nil
    ns.stop(true)
    ns.print(L["Test start removed, routes start at you again."])
  end
end

function ns.setMode(m)
  ns.char.mode = m
  if route then
    if m == "char" then clearBend() else forget() setBend() end
  end
end

function ns.debug()
  local px, py, cont = ns.here()
  local d = ns.pinDest()
  local dx, dy = d and d[1], d and d[2]
  ns.print("continent", tostring(cont), "player world", px and format("%.1f %.1f", px, py) or "-", "pin world", dx and format("%.1f %.1f", dx, dy) or "-",
    "facing", tostring(GetPlayerFacing()))
  for ui, raw in pairs(ns.graphs) do
    if px and raw.cont == cont and ns.inBox(raw, px, py) then
      local g = ns.graph(ui)
      local n = ns.near(g, px, py, 80)[1]
      ns.print(ui, "nodes", g.n, "nearest", n and format("%d (%.1f yd, part %d)", n[1], n[2], ns.part(g, n[1])) or "-")
    end
  end
  local sm = startMap()
  local si = sm and C_Map.GetMapInfo(sm)
  local dest = ns.stops()[1] or d
  ns.print("start map", tostring(sm), si and si.mapType or "-", si and si.parentMapID or "-", "key", tostring(px and ns.keyAt(sm, px, py, cont)),
    "dest map", tostring(dest and dest.map), "key", tostring(dest and ns.keyAt(dest.map, dest[1], dest[2], dest[3])))
  if route then ns.print("route", route.i, "/", #route.pts, ns.yards(ns.remaining(px, py))) end
  ns.print("map", ns.mapInfo(), "mode", ns.char.mode or "camera", "arrow", ns.arrowInfo(), "nav", tostring(C_Navigation.HasValidScreenPosition()),
    "clamped", tostring(C_Navigation.WasClampedToScreen()), "zoom", tostring(GetCameraZoom()), "fov", tostring(GetCVar("cameraFov")))
end

ns.on("USER_WAYPOINT_UPDATED", function()
  local wp = C_Map.GetUserWaypoint()
  if wp then
    dropped = nil
    if isOwn(wp) then return end
    forget()
    local d = ns.pinDest()
    if d then ns.setStops({ d }) end
  else
    local ours = dropped
    dropped = nil
    if not route or ours then return end
    if own then
      local p = route.pts[route.i]
      forget()
      if route.px and d2(route.px, route.py, p[1], p[2]) < 30 then return end
    end
    endTrail("pin removed")
    ns.stop(true)
  end
end)

ns.on("PLAYER_ENTERING_WORLD", function()
  if route then return end
  local d = ns.stops()[1] or ns.char.dest
  if d and not d[3] then
    ns.char.dest, d = nil, nil
  end
  if d then
    C_Timer.After(2, function() ns.plan(true, d, true) end)
  elseif C_Map.HasUserWaypoint() then
    C_Timer.After(2, function() ns.plan(true, nil, true) end)
  end
end)
