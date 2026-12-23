local _, ns = ...
local L = ns.L

local ARRIVE, PASS, OFF, EPS, LOOK, SHORE = 10, 25, 40, 0.6, 200, 80
local DROPSOON = 60
local NEAR, WAIT = 40, 10
local SLOW = 20
local SPOT, WORK = 18, 30
local TAILS = 30
local AIM, BEAM, NEAREST, FOOT = 60, 4, 6, 40
local sqrt = math.sqrt
local route, ticker, trail
local lastPlan, gen = 0, 0
local lastErr
local work, workGen
local cur, starved, told, head = nil, 0, nil, nil

local function jam(why)
  local d = ns.db.debug
  local s = { why = why, t = time(), fps = math.floor(GetFramerate()), jobs = ns.jobs(), starved = starved, gen = cur and cur.gen }
  local px, py = ns.here()
  s.x, s.y = px and math.floor(px), py and math.floor(py)
  local r = route
  if r then
    s.ui, s.i, s.n, s.pending, s.leg = r.ui, r.i, #r.pts, r.pending, r.leg
    s.mode = r.flying and "flying" or r.sailing and "sailing" or nil
    s.left = px and r.pts[r.i] and math.floor(ns.remaining(px, py)) or nil
  end
  d.stalls[#d.stalls + 1] = s
  while #d.stalls > 12 do table.remove(d.stalls, 1) end
  if not told then
    told = true
    ns.print(L["Planning is stuck. Recorded; /reload saves the record."])
  end
end

local function note(auto, dest, px, py)
  local d = ns.db.debug or { plans = {}, stalls = {} }
  ns.db.debug = d
  if cur and not cur.out then
    cur.out, cur.took = "superseded", GetTime() - cur.g
    starved = starved + 1
  else
    starved = 0
  end
  cur = { t = time(), g = GetTime(), gen = gen + 1, auto = auto or nil, x = px and math.floor(px), y = py and math.floor(py),
    dx = math.floor(dest[1]), dy = math.floor(dest[2]), dc = dest[3], dmap = dest.map, mini = dest.mini and true or nil }
  d.plans[#d.plans + 1] = cur
  while #d.plans > 40 do table.remove(d.plans, 1) end
  if starved == 2 or starved > 2 and starved % 12 == 0 then jam("starved") end
  return cur
end

local function close(rec, out, r)
  if not rec or rec.out then return end
  rec.out, rec.took = out, GetTime() - rec.g
  rec.n, rec.ms = ns.jobStat()
  if r then rec.yd, rec.pts, rec.ui = math.floor(r.total), #r.pts, r.ui end
end

C_Timer.NewTicker(2, function()
  if cur and not cur.out and not cur.slow and GetTime() - cur.g > SLOW then
    cur.slow = true
    jam("slow")
  end
  local m = ns.headJob()
  if m and m ~= head and GetTime() - m.at > SLOW and ns.db.debug then
    head = m
    jam("job")
  end
end)
local stall = {}

local function d2(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

local function due()
  if work and workGen == gen and coroutine.status(work) ~= "dead" then return end
  return GetTime() - lastPlan > 5
end

local function segDist(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local l = dx * dx + dy * dy
  local t = l > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / l)) or 0
  return d2(px, py, ax + t * dx, ay + t * dy)
end

local function simplify(pts, eps)
  local keep = { [1] = true, [#pts] = true }
  for i = 2, #pts - 1 do
    if pts[i].drop then keep[i], keep[i - 1] = true, true end
  end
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

function ns.pointDest(m, u, v)
  local first
  for _, g in ipairs(conts()) do
    local x, y = ns.mapWorld(g, m, u, v)
    if x then
      local d = { x, y, g.cont, map = m }
      for _, o in pairs(ns.graphs) do
        if o.cont == g.cont and ns.inBox(o, x, y) then return d end
      end
      first = first or d
    end
  end
  return first
end

function ns.pinDest()
  local wp = C_Map.GetUserWaypoint()
  return wp and ns.pointDest(wp.uiMapID, wp.position.x, wp.position.y)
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

function ns.dropAhead(px, py)
  if not route then return end
  local p, i = route.pts, route.i
  local d = d2(px, py, p[i][1], p[i][2])
  for k = i, math.min(#p, i + 4) do
    if p[k].drop then
      if k == i then return p[k].drop, 0 end
      return p[k].drop, d - d2(p[k - 1][1], p[k - 1][2], p[k][1], p[k][2])
    end
    if k < #p then d = d + d2(p[k][1], p[k][2], p[k + 1][1], p[k + 1][2]) end
    if d > DROPSOON then return end
  end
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
  if not ns.db.trail then return end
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

local function passed(p, px, py)
  local next = route.legs and route.legs[route.leg + 1]
  if not next or next.key == "fly" or next.key == "sail" then return end
  local a, b = p[#p - 1], p[#p]
  return (px - b[1]) * (b[1] - a[1]) + (py - b[2]) * (b[2] - a[2]) > 0 and d2(px, py, b[1], b[2]) <= PASS
end

local function stuck(dest, d)
  if d > NEAR or UnitAffectingCombat("player") then
    stall.dest = nil
    return
  end
  local now = GetTime()
  if stall.dest ~= dest or d < stall.d - 1 then
    stall.dest, stall.d, stall.t = dest, d, now
    return
  end
  return now - stall.t >= WAIT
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
    if not (c == sv.c and d2(x, y, sv.x, sv.y) < 150) and ns.offCourse(sv.id, x, y, c) > 60 and due() then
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
    if not UnitOnTaxi("player") and d2(px, py, f.x, f.y) > 150 and due() then
      ns.plan(true, route.dest, true)
    end
    return
  end
  route.px, route.py = px, py
  logStep(px, py)
  local p, i = route.pts, route.i
  while i <= #p do
    local to = i < #p and ahead(p, i, px, py)
    if d2(px, py, p[i][1], p[i][2]) <= (i == #p and route.dest.mini and SPOT or ARRIVE) then
      i = i + 1
    elseif to then
      i = to
    elseif i == #p and passed(p, px, py) then
      i = i + 1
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
  if (not route.legs or route.leg == #route.legs) and stuck(route.dest, d2(px, py, p[#p][1], p[#p][2])) then
    endTrail("arrived")
    ns.arrived(route.dest)
    return
  end
  route.i = i
  if i ~= route.di or px ~= route.dx or py ~= route.dy then
    route.di, route.dx, route.dy = i, px, py
    ns.redraw()
  end
  if not UnitOnTaxi("player") and segDist(px, py, p[i - 1][1], p[i - 1][2], p[i][1], p[i][2]) > OFF and due() then
    local key = IsSwimming() and (ns.keyAt(C_Map.GetBestMapForUnit("player"), px, py, route.g.cont) or route.ui)
    if key and #ns.near(ns.graph(key), px, py, SHORE) == 0 then
      lastPlan = GetTime()
    else
      ns.plan(true, route.dest, true)
    end
  end
end

local function atWork(unit)
  local r = route
  if unit ~= "player" or not r or not r.dest.mini or not r.px or r.flying or r.sailing or r.legs and r.leg < #r.legs then return end
  if d2(r.px, r.py, r.dest[1], r.dest[2]) > WORK then return end
  endTrail("arrived")
  ns.arrived(r.dest)
end

ns.on("UNIT_SPELLCAST_START", atWork)
ns.on("UNIT_SPELLCAST_CHANNEL_START", atWork)

function ns.route() return route end

local function bulge(p, from, to, qx, qy, cx, cy)
  local w = 0
  for m = from, to do w = math.max(w, segDist(p[m][1], p[m][2], qx, qy, cx, cy)) end
  return w
end

function ns.aim(px, py)
  local p, i = route.pts, route.i
  local bd, bk, bt, run = math.huge, i, 0, 0
  for k = math.max(2, i - 1), #p do
    local a, b = p[k - 1], p[k]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = dx * dx + dy * dy
    local t = l > 0 and math.max(0, math.min(1, ((px - a[1]) * dx + (py - a[2]) * dy) / l)) or 0
    local d = d2(px, py, a[1] + t * dx, a[2] + t * dy)
    if d < bd - 0.01 then bd, bk, bt = d, k, t end
    if k >= i then run = run + sqrt(l) end
    if run > FOOT then break end
  end
  local a, b = p[bk - 1], p[bk]
  local qx, qy = a[1] + bt * (b[1] - a[1]), a[2] + bt * (b[2] - a[2])
  local tx, ty, fx, fy, k = qx, qy, qx, qy, bk
  run = 0
  while k <= #p and run < AIM do
    local n = p[k]
    local seg = d2(fx, fy, n[1], n[2])
    local f = seg > 0 and math.min(1, (AIM - run) / seg) or 1
    local cx, cy = fx + (n[1] - fx) * f, fy + (n[2] - fy) * f
    if bulge(p, bk, k - 1, qx, qy, cx, cy) > BEAM then
      local lo, hi = 0, f
      for _ = 1, 7 do
        local mid = (lo + hi) / 2
        if bulge(p, bk, k - 1, qx, qy, fx + (n[1] - fx) * mid, fy + (n[2] - fy) * mid) > BEAM then hi = mid else lo = mid end
      end
      local g = math.max(lo, run < NEAREST and seg > 0 and math.min(1, (NEAREST - run) / seg) or 0)
      return fx + (n[1] - fx) * g, fy + (n[2] - fy) * g
    end
    tx, ty = cx, cy
    if f < 1 then break end
    run, fx, fy, k = run + seg, n[1], n[2], k + 1
  end
  return tx, ty
end

local function walk(ui, px, py, dx, dy, tnode, snode)
  local g = ns.graph(ui)
  local function pick(rf, rt)
    local from = snode and { { snode, 0 } } or ns.near(g, px, py, rf)
    local to = tnode and { { tnode, 0 } } or ns.near(g, dx, dy, rt)
    local goal = {}
    for _, tb in ipairs(to) do
      local p = ns.group(g, tb[1])
      if ns.part(g, tb[1]) < 63 and not goal[p] then goal[p] = tb end
    end
    local s, t, best
    for _, fa in ipairs(from) do
      local tb = goal[ns.group(g, fa[1])]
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

local function walkOn(ui, px, py, cont, tx, ty, tnode, pts, total)
  local x, y, c = ns.here()
  if x and c == cont and d2(x, y, px, py) > ARRIVE then
    local p, t = walk(ui, x, y, tx, ty, tnode)
    if p then return p, t end
  end
  if pts then return pts, total end
  return walk(ui, px, py, tx, ty, tnode)
end

local function gap(k, x, y)
  local n = ns.near(ns.graph(k), x, y, 120)[1]
  return n and n[2] or 120
end

local function direct(sk, dk, px, py, dx, dy)
  local key, pts, total
  for _, k in ipairs({ sk, dk }) do
    local raw = ns.graphs[k]
    if ns.inBox(raw, px, py) and ns.inBox(raw, dx, dy) and gap(k, px, py) <= gap(sk, px, py) + 10 and gap(k, dx, dy) <= gap(dk, dx, dy) + 10 then
      local p, t = walk(k, px, py, dx, dy)
      if p and (not total or t < total) then key, pts, total = k, p, t end
    end
  end
  return key, pts, total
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

local function legLine(legs, n, dest)
  local leg = legs[n]
  if leg.key == "fly" or leg.key == "sail" then
    local ax, ay, ac = ns.hub(legs[n - 1].hub)
    local bx, by, bc = ns.hub(leg.hub)
    local parts = leg.key == "sail" and ns.shipLine(leg.ship[1], leg.ship[2], leg.ship[3])
    if not parts and ac == bc then
      local line = leg.key == "fly" and ns.flightLine(legs[n - 1].hub, leg.taxi)
      local z = line and line[#line]
      if not z or d2(line[1][1], line[1][2], ax, ay) > 150 or d2(z[1], z[2], bx, by) > 150 then line = { { ax, ay }, { bx, by } } end
      parts = { { cont = ac, pts = line } }
    end
    return parts and { kind = leg.key, parts = parts }
  end
  local sx, sy = legEnd(legs[n - 1], dest)
  local tx, ty, tnode = ns.legTarget(leg, dest)
  local pts = walk(leg.key, sx, sy, tx, ty, tnode, ns.hubNode(leg.key, legs[n - 1].hub))
  return pts and { g = ns.graphs[leg.key], pts = pts }
end

local function preview(r)
  if not r.legs then return end
  r.later = {}
  ns.run(function()
    for n = r.leg + 1, #r.legs do
      if route ~= r then return end
      local line = legLine(r.legs, n, r.dest)
      if route ~= r then return end
      if line then
        r.later[n] = line
        r.rev = (r.rev or 0) + 1
        ns.redraw()
      end
    end
  end, "preview")
end

local function trace(a, b)
  local out = {}
  local sk, dk = ns.keyAt(a.map, a[1], a[2], a[3]), ns.keyAt(b.map, b[1], b[2], b[3])
  if not sk or not dk then return out end
  if sk == dk then
    local pts = walk(sk, a[1], a[2], b[1], b[2])
    if pts then
      out[1] = { g = ns.graphs[sk], pts = pts }
      return out
    end
  end
  local legs, sec = ns.chain(sk, a[1], a[2], dk, b[1], b[2])
  local key, one, len = direct(sk, dk, a[1], a[2], b[1], b[2])
  if one and (not legs or len / ns.speed() <= sec) then
    out[1] = { g = ns.graphs[key], pts = one }
    return out
  end
  if not legs then return out end
  local tx, ty, tnode = ns.legTarget(legs[1], b)
  local pts = walk(legs[1].key, a[1], a[2], tx, ty, tnode)
  if pts then out[1] = { g = ns.graphs[legs[1].key], pts = pts } end
  for n = 2, #legs do
    local line = legLine(legs, n, b)
    if line then out[#out + 1] = line end
  end
  return out
end

local tails, wantTails, busy = {}, false, nil

local function tailKey(a, b)
  return format("%.1f %.1f %d %.1f %.1f %d", a[1], a[2], a[3], b[1], b[2], b[3])
end

function ns.showChain(on)
  wantTails = on
  ns.redraw()
end

function ns.chainLines()
  if not wantTails then return end
  local st = ns.stops()
  local keep, out, todo = {}, {}, nil
  for k = 1, math.min(#st - 1, TAILS) do
    local key = tailKey(st[k], st[k + 1])
    keep[key] = tails[key]
    if keep[key] then out[#out + 1] = keep[key] elseif not todo then todo = { st[k], st[k + 1], key } end
  end
  tails = keep
  if todo and not (busy and GetTime() - busy < 30) then
    busy = GetTime()
    ns.run(function()
      tails[todo[3]] = {}
      local lines = trace(todo[1], todo[2])
      busy = nil
      if not wantTails then return end
      if tails[todo[3]] then tails[todo[3]] = lines end
      ns.redraw()
    end, "tail")
  end
  return out
end

function ns.learned()
  tails = {}
  if route and not route.sailing and not ns.char.origin then ns.plan(true, route.dest, true) end
  ns.redraw()
end

local function begin(r, quiet)
  r.i, r.flat, r.px, r.py = 2, flatten(r.pts), r.pts[1][1], r.pts[1][2]
  route = r
  lastErr, lastPlan = nil, GetTime()
  close(cur, "route", r)
  ns.char.dest = r.dest
  startTrail(r)
  if not quiet then
    local t = r.total
    if r.legs and (r.legs.fly or r.legs.sail) then
      ns.print(format(L["Route: %s on foot, %d flight(s), %d ride(s) by ship, zeppelin or tram, about %s."], ns.yards(r.walkYd), r.legs.fly or 0,
        r.legs.sail or 0, ns.clock(r.sec)))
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
    ns.print(format(L["Take the %s."], ns.shipLabel(id, j)))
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
  ns.busy(function()
    local tx, ty, tnode = ns.legTarget(leg, r.dest)
    local pts = walk(leg.key, px, py, tx, ty, tnode, from)
    if mine ~= gen or route ~= r then return end
    if not pts then return ns.plan(true, r.dest, true) end
    r.pending, r.flying = nil, nil
    r.ui, r.g, r.pts, r.leg, r.after, r.afterSec = leg.key, ns.graphs[leg.key], pts, n, leg.after, leg.afterSec
    r.i, r.flat = 2, flatten(pts)
    if trail then trail.plans[#trail.plans + 1] = r.flat end
    ns.redraw()
    ns.showArrow(not ns.char.origin)
  end, "leg " .. n)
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
  local rec
  local function fail(text)
    close(rec, text)
    if auto and text == lastErr then return end
    lastErr = text
    ns.print(text)
  end
  local px, py, cont = ns.here()
  if not dest then
    dest = ns.stops()[1] or route and route.dest
    if not dest and C_Map.HasUserWaypoint() then
      dest = ns.pinDest()
      if dest then
        dest.pin = true
        ns.setStops({ dest }, true)
      end
    end
  end
  if not dest then
    if not quiet then ns.print(L["Set a pin on the map first (Ctrl-click)."]) end
    return
  end
  rec = note(auto, dest, px, py)
  if not px then return fail(L["Your position is not known here."]) end
  local dx, dy = dest[1], dest[2]
  if cont == dest[3] and not ns.char.origin and d2(px, py, dx, dy) <= ARRIVE then
    endTrail("arrived")
    close(rec, "arrived")
    return ns.arrived(dest)
  end
  local ui, raw, known, both = graphFor(px, py, cont, dest)
  local sk, dk = ns.keyAt(startMap(), px, py, cont), ns.keyAt(dest.map, dx, dy, dest[3])
  rec.sk, rec.dk, rec.both = sk, dk, both
  if not ui then return fail(format(L["No way graph here. Known: %s."], known)) end
  if both and sk and dk then
    if sk ~= dk then both = false else ui, raw = sk, ns.graphs[sk] end
  end
  gen = gen + 1
  local mine = gen
  workGen = mine
  if both then
    work = ns.busy(function()
      if mine ~= gen then return end
      local pts, total = walk(ui, px, py, dx, dy)
      rec.walk = GetTime() - rec.g
      if mine ~= gen then return end
      if not pts then return fail(total) end
      local cap = total / ns.speed() - 30
      if total > 1500 and ns.transitBound(px, py, dx, dy, raw.cont) < cap then
        local legs, sec, yd = ns.chain(ui, px, py, ui, dx, dy, cap * ns.speed())
        rec.chain = GetTime() - rec.g
        if mine ~= gen then return end
        if legs and (legs.fly or legs.sail) and sec < cap then
          local leg = legs[1]
          local tx, ty, tnode = ns.legTarget(leg, dest)
          local first = walkOn(leg.key, px, py, cont, tx, ty, tnode)
          if mine ~= gen then return end
          if first then
            return begin({ ui = leg.key, g = ns.graphs[leg.key], pts = first, dest = dest, total = yd, walkYd = yd, sec = sec, legs = legs,
              leg = 1, after = leg.after, afterSec = leg.afterSec }, quiet)
          end
        end
      end
      pts, total = walkOn(ui, px, py, cont, dx, dy, nil, pts, total)
      if mine ~= gen then return end
      begin({ ui = ui, g = raw, pts = pts, dest = dest, total = total }, quiet)
    end, "plan " .. mine)
    return
  end
  if not sk or not dk then
    return fail(format(L["Pin is outside the way graph of %s."], GetLocale() == "deDE" and raw.nameDE or raw.name))
  end
  work = ns.busy(function()
    if mine ~= gen then return end
    local legs, sec, yd = ns.chain(sk, px, py, dk, dx, dy)
    rec.chain = GetTime() - rec.g
    if mine ~= gen then return end
    local key, one, len = direct(sk, dk, px, py, dx, dy)
    rec.walk = GetTime() - rec.g
    if mine ~= gen then return end
    if one and (not legs or len / ns.speed() <= sec) then
      one, len = walkOn(key, px, py, cont, dx, dy, nil, one, len)
      if mine ~= gen then return end
      return begin({ ui = key, g = ns.graphs[key], pts = one, dest = dest, total = len }, quiet)
    end
    if not legs then return fail(L["No way found on foot."]) end
    local leg = legs[1]
    local tx, ty, tnode = ns.legTarget(leg, dest)
    local pts = walkOn(leg.key, px, py, cont, tx, ty, tnode)
    if mine ~= gen then return end
    if not pts then return fail(L["No way found on foot."]) end
    begin({ ui = leg.key, g = ns.graphs[leg.key], pts = pts, dest = dest, total = yd, walkYd = yd, sec = sec, legs = legs, leg = 1,
      after = leg.after, afterSec = leg.afterSec }, quiet)
  end, "plan " .. mine)
end

function ns.stop(silent, keep)
  if not silent then
    endTrail("stopped")
    ns.print(L["Route stopped."])
  end
  if not keep then
    ns.setStops({}, true)
    ns.dropPin()
  end
  gen = gen + 1
  close(cur, "stopped")
  route = nil
  ns.char.dest = nil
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
  for _, j in ipairs(ns.jobs()) do ns.print("job", j) end
  local dbg = ns.db.debug
  for k = math.max(1, dbg and #dbg.plans - 5 or 1), dbg and #dbg.plans or 0 do
    local e = dbg.plans[k]
    ns.print(format("plan %d %s %s -> %s%s%s", e.gen, date("%H:%M:%S", e.t), e.auto and "auto" or "asked", e.out or "running",
      e.took and format(" %.1f s", e.took) or "", e.yd and " " .. e.yd .. " yd" or ""))
  end
  ns.print("stalls", dbg and #dbg.stalls or 0)
  for _, e in ipairs(ns.char.track or {}) do
    ns.print(format("track %s quest %d%s%s%s", date("%H:%M:%S", e.at), e.id or 0, e.click and " click" or "", e.done and " arrived " .. e.done or "",
      e.stop and " in chain" or ""))
  end
  for _, e in ipairs(ns.char.log or {}) do
    ns.print("chain", date("%d.%m. %H:%M:%S", e.at), e.was, "->", e.now, e.ghost and "dead" or "", "map", tostring(e.map), e.by)
  end
  ns.print("map", ns.mapInfo(), "mode", ns.char.mode or "camera", "arrow", ns.arrowInfo(), "nav", tostring(C_Navigation.HasValidScreenPosition()),
    "clamped", tostring(C_Navigation.WasClampedToScreen()), "zoom", tostring(GetCameraZoom()), "fov", tostring(GetCVar("cameraFov")))
end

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
