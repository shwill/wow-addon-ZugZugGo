local _, ns = ...

local byte, yield = string.byte, coroutine.yield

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

local hubs, on, adj

local function load()
  if hubs then return true end
  local T = WayfinderTransit
  if not T then return false end
  hubs, on, adj = {}, {}, {}
  local H, o = T.H, T.origin
  for i = 0, T.n - 1 do
    local p = i * 7 + 1
    hubs[i] = { dec(H, p, 3) / 4 + o[1], dec(H, p + 3, 3) / 4 + o[2], B[byte(H, p + 6)] }
  end
  for k, s in pairs(T.at) do
    local t = {}
    for p = 1, #s, 5 do t[dec(s, p, 2)] = dec(s, p + 2, 3) end
    on[k] = t
  end
  for k, s in pairs(T.W) do
    for p = 1, #s, 7 do
      local a, b, yd = dec(s, p, 2), dec(s, p + 2, 2), dec(s, p + 4, 3)
      adj[a] = adj[a] or {}
      adj[b] = adj[b] or {}
      adj[a][#adj[a] + 1] = { b, yd, k }
      adj[b][#adj[b] + 1] = { a, yd, k }
    end
  end
  return true
end

local function within(g, x, y)
  local b = g.box
  return x >= b[1] and x <= b[2] and y >= b[3] and y <= b[4]
end

function ns.keyAt(m, x, y, cont)
  local id, info = m, m and C_Map.GetMapInfo(m)
  while info and info.mapType and info.mapType > 3 and info.parentMapID and info.parentMapID > 0 do
    id = info.parentMapID
    info = C_Map.GetMapInfo(id)
  end
  if not info or info.mapType ~= 3 then
    local best, area
    for k, g in pairs(ns.graphs) do
      if g.cont == cont and within(g, x, y) then
        local a = (g.box[2] - g.box[1]) * (g.box[4] - g.box[3])
        if not area or a < area then best, area = k, a end
      end
    end
    return best
  end
  if ns.graphs[id] then return id end
  for k = 1, 9 do
    local key = id .. "-" .. k
    local g = ns.graphs[key]
    if not g then break end
    if within(g, x, y) then return key end
  end
end

local function start(g, x, y)
  for _, r in ipairs({ 80, 300 }) do
    for _, c in ipairs(ns.near(g, x, y, r)) do
      if ns.part(g, c[1]) < 63 then return c[1], c[2] end
    end
  end
end

function ns.chain(sk, px, py, dk, dx, dy)
  if not load() then return end
  local hs, hd = on[sk], on[dk]
  local gs, gd = ns.graph(sk), ns.graph(dk)
  if not hs or not hd or not gs or not gd then return end
  local s, s0 = start(gs, px, py)
  local t, t0 = start(gd, dx, dy)
  if not s or not t then return end
  local want = {}
  for _, n in pairs(hs) do want[n] = true end
  local dS = ns.dijkstra(gs, { [s] = s0 }, want)
  want = {}
  for _, n in pairs(hd) do want[n] = true end
  local dD = ns.dijkstra(gd, { [t] = t0 }, want)
  local dist, prev, via, done, last = {}, {}, {}, {}, {}
  for h, n in pairs(hs) do if dS[n] then dist[h] = dS[n] end end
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
    if last[u] and du + last[u] < best then best, bestH = du + last[u], u end
    for _, e in ipairs(adj[u] or {}) do
      local v, nd = e[1], du + e[2]
      if not done[v] and (not dist[v] or nd < dist[v]) then dist[v], prev[v], via[v] = nd, u, e[3] end
    end
    steps = steps + 1
    if steps % 50 == 0 then yield() end
  end
  if not bestH then return end
  local seq, h = {}, bestH
  while h do
    table.insert(seq, 1, h)
    h = prev[h]
  end
  local legs = { { key = sk, hub = seq[1], at = dist[seq[1]] } }
  for i = 2, #seq do
    local k, L = via[seq[i]], legs[#legs]
    if L.key == k then
      L.hub, L.at = seq[i], dist[seq[i]]
    else
      legs[#legs + 1] = { key = k, hub = seq[i], at = dist[seq[i]] }
    end
  end
  if legs[#legs].key == dk then
    legs[#legs].hub, legs[#legs].at = nil, best
  else
    legs[#legs + 1] = { key = dk, at = best }
  end
  for _, L in ipairs(legs) do L.after = best - L.at end
  return legs, best
end

function ns.legTarget(leg, dest)
  if not leg.hub then return dest[1], dest[2] end
  local h = hubs[leg.hub]
  return h[1], h[2], on[leg.key][leg.hub]
end
