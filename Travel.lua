local _, ns = ...

local byte, yield, sqrt = string.byte, coroutine.yield, math.sqrt

local B = {}
do
  local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  for i = 1, 64 do B[byte(abc, i)] = i - 1 end
end

local function dec(s, p, n)
  local v = 0
  for k = p, p + n - 1 do v = v * 64 + B[byte(s, k)] end
  return v
end

local hubs, on, sail, hubCont, zones
local walks = {}

local function load()
  if hubs then return true end
  local T = ZugZugGoTransit
  if not T then return false end
  hubs, on, sail, hubCont, zones = {}, {}, {}, {}, {}
  local H, o = T.H, T.origin
  for i = 0, T.n - 1 do
    local p = i * 7 + 1
    hubs[i] = { dec(H, p, 3) / 4 + o[1], dec(H, p + 3, 3) / 4 + o[2], B[byte(H, p + 6)] }
  end
  for k, s in pairs(T.at) do
    local t = {}
    local c = ns.contOf(tonumber(tostring(k):match("^%d+")))
    for p = 1, #s, 5 do
      local h = dec(s, p, 2)
      t[h] = dec(s, p + 2, 3)
      hubCont[h] = hubCont[h] or c
      zones[h] = zones[h] or {}
      zones[h][#zones[h] + 1] = k
    end
    on[k] = t
  end
  for id, sh in pairs(T.S or {}) do
    local n = #sh.stops
    for i, st in ipairs(sh.stops) do
      local j = i % n + 1
      sail[st.hub] = sail[st.hub] or {}
      table.insert(sail[st.hub], { sh.stops[j].hub, id, i, j })
    end
  end
  return true
end

local function walked(k)
  local d = walks[k]
  if d then return d end
  d = {}
  local s = ZugZugGoTransit.W[k]
  for p = 1, s and #s or 0, 7 do
    local a, b = dec(s, p, 2), dec(s, p + 2, 2)
    d[a < b and a * 4096 + b or b * 4096 + a] = dec(s, p + 4, 3)
  end
  walks[k] = d
  return d
end

function ns.hub(h)
  if not load() then return end
  local p = hubs[h]
  return p[1], p[2], hubCont[h]
end

local function within(g, x, y)
  local b = g.box
  return x >= b[1] and x <= b[2] and y >= b[3] and y <= b[4]
end

local function zoneKey(id, x, y)
  if ns.graphs[id] then return id end
  for k = 1, 9 do
    local key = id .. "-" .. k
    local g = ns.graphs[key]
    if not g then break end
    if within(g, x, y) then return key end
  end
end

local function zoneAt(x, y, cont)
  for _, g in pairs(ns.graphs) do
    if g.cont == cont then
      local u, v = ns.toCont(g.rect, x, y)
      if u < 0 or u > 1 or v < 0 or v > 1 then return end
      local info = C_Map.GetMapInfoAtPosition(cont, u, v)
      return info and info.mapType == 3 and zoneKey(info.mapID, x, y)
    end
  end
end

function ns.keyAt(m, x, y, cont)
  local id, info = m, m and C_Map.GetMapInfo(m)
  while info and info.mapType and info.mapType > 3 and info.parentMapID and info.parentMapID > 0 do
    id = info.parentMapID
    info = C_Map.GetMapInfo(id)
  end
  if info and info.mapType == 3 then return zoneKey(id, x, y) end
  local key = zoneAt(x, y, cont)
  if key then return key end
  local best, area
  for k, g in pairs(ns.graphs) do
    if g.cont == cont and within(g, x, y) then
      local a = (g.box[2] - g.box[1]) * (g.box[4] - g.box[3])
      if not area or a < area then best, area = k, a end
    end
  end
  return best
end

local function start(g, x, y)
  for _, r in ipairs({ 80, 300 }) do
    local out, seen, first = {}, {}, nil
    for _, c in ipairs(ns.near(g, x, y, r)) do
      local p = ns.part(g, c[1])
      if p < 63 and not seen[p] then
        first = first or c[2]
        if c[2] > first + 25 then break end
        seen[p], out[c[1]] = true, c[2]
      end
    end
    if first then return out end
  end
end

local OVERHEAD, FLY_SPEED = 10, 32

function ns.speed()
  return (ns.char.mountSpeed or 0) > 7.5 and ns.mountSpeed() or 7
end

local function side()
  local f = UnitFactionGroup("player")
  return f == "Alliance" and "alliance" or f == "Horde" and "horde" or nil
end

local fly
local function flights()
  if fly then return fly end
  fly = {}
  local T, F = ZugZugGoTransit, ZugZugGoTransit.F
  for i = 1, #F, 3 do
    local a, b = T.taxi[F[i]], T.taxi[F[i + 1]]
    if a and b then
      fly[a.hub] = fly[a.hub] or {}
      table.insert(fly[a.hub], { b.hub, F[i + 2], F[i], F[i + 1] })
    end
  end
  return fly
end

local lines = {}
function ns.flightLine(hub, to)
  for id, t in pairs(ZugZugGoTransit.taxi) do
    local key = t.hub == hub and id .. ":" .. to
    local s = key and ZugZugGoFlights and ZugZugGoFlights[key]
    if s then
      local p = lines[key]
      if not p then
        p = {}
        for x, y in s:gmatch("(-?%d+) (-?%d+)") do p[#p + 1] = { tonumber(x), tonumber(y) } end
        lines[key] = p
      end
      return p
    end
  end
end

function ns.flightTime(from, to, yards)
  local t = ns.db.flights and ns.db.flights[from .. ":" .. to]
  return t or yards / FLY_SPEED + OVERHEAD
end

local function usable(id)
  local t = ZugZugGoTransit.taxi[id]
  local f = side()
  return t and ns.char.taxi and ns.char.taxi[id] and f and t[f]
end

function ns.canFly()
  return ns.char.taxi and next(ns.char.taxi) ~= nil
end

local stations
local function transit()
  if stations then return stations end
  stations = {}
  for id, t in pairs(ZugZugGoTransit.taxi) do
    if t.hub then
      local x, y, c = ns.hub(t.hub)
      stations[#stations + 1] = { x, y, c, t.hub, id }
    end
  end
  for _, sh in pairs(ZugZugGoTransit.S or {}) do
    for _, st in ipairs(sh.stops) do
      local x, y, c = ns.hub(st.hub)
      stations[#stations + 1] = { x, y, c, st.hub }
    end
  end
  return stations
end

function ns.transitBound(px, py, dx, dy, cont)
  if not load() then return math.huge end
  local v, air = ns.speed(), ns.canFly()
  local quick = math.huge
  for _, t in pairs(ns.db.flights or {}) do
    if t < quick then quick = t end
  end
  local near = {}
  for _, s in ipairs(transit()) do
    if s[3] == cont and (not s[5] or air and usable(s[5])) then near[#near + 1] = s end
  end
  local best = math.huge
  for _, a in ipairs(near) do
    local da = sqrt((px - a[1]) ^ 2 + (py - a[2]) ^ 2) / v
    if da < best then
      for _, b in ipairs(near) do
        if b[4] ~= a[4] then
          local t = da + sqrt((dx - b[1]) ^ 2 + (dy - b[2]) ^ 2) / v
          if a[5] and b[5] then t = t + math.min(quick, sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) / FLY_SPEED + OVERHEAD) end
          if t < best then best = t end
        end
      end
    end
  end
  return best
end

function ns.chain(sk, px, py, dk, dx, dy, limit)
  if not load() then return end
  local hs, hd = on[sk], on[dk]
  local gs, gd = ns.graph(sk), ns.graph(dk)
  if not hs or not hd or not gs or not gd then return end
  local s = start(gs, px, py)
  local t = start(gd, dx, dy)
  if not s or not t then return end
  local v = ns.speed()
  local want = {}
  for _, n in pairs(hs) do want[n] = true end
  local dS = ns.dijkstra(gs, s, want, limit)
  want = {}
  for _, n in pairs(hd) do want[n] = true end
  local dD = ns.dijkstra(gd, t, want, limit)
  local air = ns.canFly() and flights() or {}
  local dist, yd, prev, via, taxi, ship, done, last = {}, {}, {}, {}, {}, {}, {}, {}
  for h, n in pairs(hs) do if dS[n] then dist[h], yd[h] = dS[n] / v, dS[n] end end
  for h, n in pairs(hd) do if dD[n] then last[h] = dD[n] end end
  local best, bestH = math.huge, nil
  local steps = 0
  while true do
    local u, du
    for h, d in pairs(dist) do
      if not done[h] and (not du or d < du) then u, du = h, d end
    end
    if not u or du >= best then break end
    done[u] = true
    if last[u] and du + last[u] / v < best then best, bestH = du + last[u] / v, u end
    for _, k in ipairs(zones[u] or {}) do
      local d = walked(k)
      for w in pairs(on[k]) do
        local e = not done[w] and w ~= u and d[u < w and u * 4096 + w or w * 4096 + u]
        if e then
          local nd = du + e / v
          if not dist[w] or nd < dist[w] then
            dist[w], yd[w], prev[w], via[w], taxi[w], ship[w] = nd, yd[u] + e, u, k, nil, nil
          end
        end
      end
    end
    for _, e in ipairs(air[u] or {}) do
      if usable(e[3]) and usable(e[4]) then
        local w, nd = e[1], du + ns.flightTime(e[3], e[4], e[2])
        if not done[w] and (not dist[w] or nd < dist[w]) then
          dist[w], yd[w], prev[w], via[w], taxi[w], ship[w] = nd, yd[u], u, "fly", e[4], nil
        end
      end
    end
    for _, e in ipairs(sail[u] or {}) do
      local w, nd = e[1], du + ns.sailCost(e[2], e[3], e[4], du)
      if not done[w] and (not dist[w] or nd < dist[w]) then
        dist[w], yd[w], prev[w], via[w], taxi[w], ship[w] = nd, yd[u], u, "sail", nil, { e[2], e[3], e[4] }
      end
    end
    steps = steps + 1
    if steps % 50 == 0 then yield() end
  end
  if not bestH then return end
  local bestYd = yd[bestH] + last[bestH]
  local seq, h = {}, bestH
  while h do
    table.insert(seq, 1, h)
    h = prev[h]
  end
  local legs = { { key = sk, hub = seq[1], at = dist[seq[1]], yd = yd[seq[1]] } }
  for i = 2, #seq do
    local w = seq[i]
    local k, L = via[w], legs[#legs]
    if L.key == k and (k ~= "sail" or L.ship[1] == ship[w][1]) then
      L.hub, L.at, L.yd, L.taxi = w, dist[w], yd[w], taxi[w]
      if k == "sail" then L.ship[3] = ship[w][3] end
    else
      legs[#legs + 1] = { key = k, hub = w, at = dist[w], yd = yd[w], taxi = taxi[w], ship = ship[w] and { ship[w][1], ship[w][2], ship[w][3] } }
      if k == "fly" or k == "sail" then legs[k] = (legs[k] or 0) + 1 end
    end
  end
  if legs[#legs].key == dk then
    legs[#legs].hub, legs[#legs].at, legs[#legs].yd = nil, best, bestYd
  else
    legs[#legs + 1] = { key = dk, at = best, yd = bestYd }
  end
  for _, L in ipairs(legs) do
    L.after = bestYd - L.yd
    L.afterSec = (best - L.at) - L.after / v
  end
  return legs, best, bestYd
end

function ns.taxiName(id)
  local t = ZugZugGoTransit and ZugZugGoTransit.taxi[id]
  if not t then return "?" end
  return GetLocale() == "deDE" and t.nameDE or t.name
end

local mapCont
local function nearestTaxi(x, y, cont)
  if not mapCont then
    mapCont = {}
    for _, g in pairs(ns.graphs) do mapCont[g.map] = g.cont end
  end
  if not load() then return end
  local best, bd
  for id, t in pairs(ZugZugGoTransit.taxi) do
    if mapCont[t.map] == cont then
      local h = hubs[t.hub]
      local d = (h[1] - x) ^ 2 + (h[2] - y) ^ 2
      if not bd or d < bd then best, bd = id, d end
    end
  end
  if bd and bd < 100 * 100 then return best end
end

local flight
C_Timer.NewTicker(0.5, function()
  if not ns.db then return end
  local up = UnitOnTaxi("player")
  if up and not flight then
    local x, y, c = ns.playerHere()
    flight = { t = GetTime(), from = ns.lastTaxi or (x and nearestTaxi(x, y, c)) }
  elseif not up and flight then
    local x, y, c = ns.playerHere()
    local to = x and nearestTaxi(x, y, c)
    if flight.from and to and to ~= flight.from then
      ns.db.flights = ns.db.flights or {}
      ns.db.flights[flight.from .. ":" .. to] = math.floor(GetTime() - flight.t + 0.5)
    end
    flight, ns.lastTaxi = nil, nil
    if ns.landed then ns.landed() end
  end
end)

ns.on("TAXIMAP_OPENED", function()
  local m = GetTaxiMapID and GetTaxiMapID()
  local list = m and C_TaxiMap.GetAllTaxiNodes(m) or {}
  ns.char.taxi = ns.char.taxi or {}
  for _, n in ipairs(list) do
    if n.state == Enum.FlightPathState.Current or n.state == Enum.FlightPathState.Reachable then ns.char.taxi[n.nodeID] = true end
    if n.state == Enum.FlightPathState.Current then ns.lastTaxi = n.nodeID end
  end
end)

local function flyTo()
  local r = ns.route()
  if not r then return end
  if r.flying then return r.flying.to end
  local nx = r.legs and r.legs[r.leg + 1]
  return nx and nx.key == "fly" and nx.taxi
end

local mark
local function markAt(btn)
  if not mark then
    mark = CreateFrame("Frame")
    local t = mark:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints()
    t:SetAtlas("UI-QuestPoi-OuterGlow")
    t:SetBlendMode("ADD")
    t:SetVertexColor(1, 0.85, 0.1)
    local a = mark:CreateAnimationGroup()
    a:SetLooping("BOUNCE")
    local f = a:CreateAnimation("Alpha")
    f:SetFromAlpha(1)
    f:SetToAlpha(0.3)
    f:SetDuration(0.6)
    a:Play()
  end
  mark:SetParent(btn)
  mark:ClearAllPoints()
  mark:SetPoint("CENTER")
  mark:SetSize(btn:GetWidth() * 2.2, btn:GetHeight() * 2.2)
  mark:SetFrameLevel(btn:GetFrameLevel() + 5)
  mark:Show()
end

local function markTaxi()
  if mark then mark:Hide() end
  local id = flyTo()
  if not id then return end
  if FlightMapFrame and FlightMapFrame:IsShown() then
    for pin in FlightMapFrame:EnumeratePinsByTemplate("FlightMap_FlightPointPinTemplate") do
      if pin.taxiNodeData and pin.taxiNodeData.nodeID == id then return markAt(pin) end
    end
  elseif TaxiFrame and TaxiFrame:IsShown() then
    for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID()) or {}) do
      local b = n.nodeID == id and _G["TaxiButton" .. n.slotIndex]
      if b then return markAt(b) end
    end
  end
end

ns.on("TAXIMAP_OPENED", function() C_Timer.After(0.1, markTaxi) end)
ns.on("TAXIMAP_CLOSED", function() if mark then mark:Hide() end end)

function ns.hubNode(k, h)
  return h and load() and on[k] and on[k][h] or nil
end

function ns.legTarget(leg, dest)
  if not leg.hub then return dest[1], dest[2] end
  local h = hubs[leg.hub]
  return h[1], h[2], on[leg.key][leg.hub]
end
