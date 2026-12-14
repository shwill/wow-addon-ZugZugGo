local _, ns = ...

local sqrt, floor, byte, yield = math.sqrt, math.floor, string.byte, coroutine.yield

local B = {}
do
  local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  for i = 1, 64 do B[byte(abc, i)] = i - 1 end
end

local function v3(s, p)
  local a, b, c = byte(s, p, p + 2)
  return (B[a] * 64 + B[b]) * 64 + B[c]
end

local function v4(s, p)
  local a, b, c, d = byte(s, p, p + 3)
  return ((B[a] * 64 + B[b]) * 64 + B[c]) * 64 + B[d]
end

local G = {}
local SWIM = 7 / 4.72
local FREE, LONG = 60, 5
local ROAD = 0.8
local DANGER, ABOVE = 2, 5
local K = 262144
local CELL = 128

function ns.graph(ui)
  local g = G[ui]
  if g then return g end
  local raw = ns.graphs[ui]
  if not raw then return end
  g = { raw = raw, n = raw.n, N = raw.N, O = raw.O, E = raw.E, o = raw.origin, x = {}, w = {}, r = {} }
  for p = 1, raw.W and #raw.W or 0, 3 do g.w[v3(raw.W, p)] = true end
  for p = 1, raw.R and #raw.R or 0, 6 do
    local a, b = v3(raw.R, p), v3(raw.R, p + 3)
    g.r[a * K + b], g.r[b * K + a] = true, true
  end
  local L = ZugZugGoTransit and ZugZugGoTransit.L and ZugZugGoTransit.L[ui]
  for p = 1, L and #L or 0, 8 do
    local a, b, w = v3(L, p), v3(L, p + 3), B[byte(L, p + 6)] * 64 + B[byte(L, p + 7)]
    g.x[a] = g.x[a] or {}
    g.x[b] = g.x[b] or {}
    table.insert(g.x[a], { b, w })
    table.insert(g.x[b], { a, w })
  end
  local D = ZugZugGoDrops and ZugZugGoDrops[ui]
  for p = 1, D and #D or 0, 27 do
    local a = v3(D, p)
    g.x[a] = g.x[a] or {}
    table.insert(g.x[a], { v3(D, p + 3), B[byte(D, p + 6)] * 64 + B[byte(D, p + 7)], p })
  end
  g.D = D
  G[ui] = g
  return g
end

function ns.drop(g, p)
  local D, o = g.D, g.o
  local function at(q) return v3(D, q) / 4 - 64 + o[1], v3(D, q + 3) / 4 - 64 + o[2], v3(D, q + 6) / 4 - 64 + o[3] end
  local tx, ty, tz = at(p + 9)
  local bx, by, bz = at(p + 18)
  return tx, ty, tz, bx, by, bz, B[byte(D, p + 8)]
end

local function drops()
  return not ns.db.opt or ns.db.opt.drops ~= false
end

function ns.danger(g)
  local lo = ZugZugGoLevels and ZugZugGoLevels[g.raw.ui]
  return lo and lo - UnitLevel("player") >= ABOVE or false
end

function ns.node(g, i)
  local p, o = i * 10 + 1, g.o
  return v3(g.N, p) / 4 + o[1], v3(g.N, p + 3) / 4 + o[2], v3(g.N, p + 6) / 4 + o[3]
end

function ns.part(g, i)
  return B[byte(g.N, i * 10 + 10)]
end

function ns.group(g, i)
  local j = g.j
  if not j then
    j = {}
    g.j = j
    for a, list in pairs(g.x) do
      for _, e in ipairs(list) do
        if not e[3] then
          local pa, pb = ns.part(g, a), ns.part(g, e[1])
          while j[pa] do pa = j[pa] end
          while j[pb] do pb = j[pb] end
          if pa ~= pb then j[pb] = pa end
        end
      end
    end
  end
  local p = ns.part(g, i)
  while j[p] do p = j[p] end
  return p
end

local function cells(g)
  local c = g.c
  if c then return c end
  c = {}
  local N, s = g.N, CELL * 4
  for i = 0, g.n - 1 do
    local p = i * 10 + 1
    local k = floor(v3(N, p) / s) * 4096 + floor(v3(N, p + 3) / s)
    local t = c[k]
    if not t then
      t = {}
      c[k] = t
    end
    t[#t + 1] = i
  end
  g.c = c
  return c
end

function ns.near(g, x, y, r)
  local out = {}
  local N, c, s = g.N, cells(g), CELL * 4
  local qx, qy, qr = (x - g.o[1]) * 4, (y - g.o[2]) * 4, r * 4
  for cx = math.max(0, floor((qx - qr) / s)), floor((qx + qr) / s) do
    for cy = math.max(0, floor((qy - qr) / s)), floor((qy + qr) / s) do
      for _, i in ipairs(c[cx * 4096 + cy] or {}) do
        local p = i * 10 + 1
        local dx, dy = v3(N, p) - qx, v3(N, p + 3) - qy
        local d = sqrt(dx * dx + dy * dy) / 4
        if d <= r then out[#out + 1] = { i, d } end
      end
    end
  end
  table.sort(out, function(a, b) return a[2] < b[2] end)
  return out
end

function ns.astar(g, s, t)
  local O, E, W, R = g.O, g.E, g.w, g.r
  local X, Y, Z = {}, {}, {}
  local function at(i)
    local x = X[i]
    if not x then
      x, Y[i], Z[i] = ns.node(g, i)
      X[i] = x
    end
    return x, Y[i], Z[i]
  end
  local tx, ty = at(t)
  local danger = ns.danger(g)
  local off, road = danger and DANGER or 1, danger and ROAD or 1
  local lead = road < 1 and road or 1
  local dist, prev, done, sw, via = { [s] = 0 }, {}, {}, {}, {}
  local fall = drops()
  local hk, hv, hn = { 0 }, { s }, 1
  local function relax(u, v, nd, wet, how)
    local old = dist[v]
    if not old or nd < old then
      local vx, vy = at(v)
      dist[v], prev[v], sw[v], via[v] = nd, u, wet, how
      hn = hn + 1
      hk[hn], hv[hn] = nd + sqrt((vx - tx) ^ 2 + (vy - ty) ^ 2) * lead, v
      local c = hn
      while c > 1 do
        local p = floor(c / 2)
        if hk[p] <= hk[c] then break end
        hk[p], hk[c], hv[p], hv[c] = hk[c], hk[p], hv[c], hv[p]
        c = p
      end
    end
  end
  local steps = 0
  while hn > 0 do
    local u = hv[1]
    hk[1], hv[1] = hk[hn], hv[hn]
    hk[hn], hv[hn] = nil, nil
    hn = hn - 1
    local i = 1
    while true do
      local l, m = i * 2, i
      if l <= hn and hk[l] < hk[m] then m = l end
      if l + 1 <= hn and hk[l + 1] < hk[m] then m = l + 1 end
      if m == i then break end
      hk[i], hk[m], hv[i], hv[m] = hk[m], hk[i], hv[m], hv[i]
      i = m
    end
    if not done[u] then
      done[u] = true
      if u == t then
        local path, v = {}, t
        while v do
          local x, y, z = at(v)
          table.insert(path, 1, { x, y, z })
          if via[v] then
            local rx, ry, rz, bx, by, bz, h = ns.drop(g, via[v])
            table.insert(path, 1, { bx, by, bz, drop = h })
            table.insert(path, 1, { rx, ry, rz })
          end
          v = prev[v]
        end
        return path, dist[t]
      end
      local du = dist[u]
      local ux, uy, uz = at(u)
      for k = v4(O, u * 4 + 1), v4(O, u * 4 + 5) - 1 do
        local v = v3(E, k * 3 + 1)
        if not done[v] then
          local vx, vy, vz = at(v)
          local d = sqrt((vx - ux) ^ 2 + (vy - uy) ^ 2 + (vz - uz) ^ 2)
          if W[u] and W[v] then
            local was = sw[u] or 0
            local far = d - (was < FREE and FREE - was or 0)
            relax(u, v, du + (d + (far > 0 and far * (LONG - 1) or 0)) * SWIM * off, was + d)
          else
            relax(u, v, du + d * (R[u * K + v] and road or off))
          end
        end
      end
      for _, e in ipairs(g.x[u] or {}) do
        if not done[e[1]] and (fall or not e[3]) then relax(u, e[1], du + e[2], nil, e[3]) end
      end
      steps = steps + 1
      if steps % 1000 == 0 then yield() end
    end
  end
end

function ns.dijkstra(g, starts, want, limit)
  local O, E, W = g.O, g.E, g.w
  local X, Y, Z = {}, {}, {}
  local function at(i)
    local x = X[i]
    if not x then
      x, Y[i], Z[i] = ns.node(g, i)
      X[i] = x
    end
    return x, Y[i], Z[i]
  end
  local left = 0
  for _ in pairs(want) do left = left + 1 end
  local dist, done, found, sw = {}, {}, {}, {}
  local fall = drops()
  local hk, hv, hn = {}, {}, 0
  local function push(k, v)
    hn = hn + 1
    hk[hn], hv[hn] = k, v
    local c = hn
    while c > 1 do
      local p = floor(c / 2)
      if hk[p] <= hk[c] then break end
      hk[p], hk[c], hv[p], hv[c] = hk[c], hk[p], hv[c], hv[p]
      c = p
    end
  end
  for s, d in pairs(starts) do
    if not dist[s] or d < dist[s] then dist[s] = d push(d, s) end
  end
  local steps = 0
  while hn > 0 and left > 0 do
    local u = hv[1]
    hk[1], hv[1] = hk[hn], hv[hn]
    hk[hn], hv[hn] = nil, nil
    hn = hn - 1
    local i = 1
    while true do
      local l, m = i * 2, i
      if l <= hn and hk[l] < hk[m] then m = l end
      if l + 1 <= hn and hk[l + 1] < hk[m] then m = l + 1 end
      if m == i then break end
      hk[i], hk[m], hv[i], hv[m] = hk[m], hk[i], hv[m], hv[i]
      i = m
    end
    if limit and dist[u] > limit then break end
    if not done[u] then
      done[u] = true
      if want[u] and not found[u] then found[u] = dist[u] left = left - 1 end
      local du = dist[u]
      local ux, uy, uz = at(u)
      for k = v4(O, u * 4 + 1), v4(O, u * 4 + 5) - 1 do
        local v = v3(E, k * 3 + 1)
        if not done[v] then
          local vx, vy, vz = at(v)
          local d = sqrt((vx - ux) ^ 2 + (vy - uy) ^ 2 + (vz - uz) ^ 2)
          local nd, wet = du + d, nil
          if W[u] and W[v] then
            local was = sw[u] or 0
            local far = d - (was < FREE and FREE - was or 0)
            nd, wet = du + (d + (far > 0 and far * (LONG - 1) or 0)) * SWIM, was + d
          end
          if not dist[v] or nd < dist[v] then
            dist[v], sw[v] = nd, wet
            push(nd, v)
          end
        end
      end
      for _, e in ipairs(g.x[u] or {}) do
        local v, nd = e[1], du + e[2]
        if not done[v] and (fall or not e[3]) and (not dist[v] or nd < dist[v]) then
          dist[v], sw[v] = nd, nil
          push(nd, v)
        end
      end
      steps = steps + 1
      if steps % 1000 == 0 then yield() end
    end
  end
  return found
end

local jobs = {}
local info = setmetatable({}, { __mode = "k" })
local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self)
  local t0 = debugprofilestop()
  while jobs[1] and debugprofilestop() - t0 < 8 do
    local co = jobs[1]
    local m, a = info[co], debugprofilestop()
    local ok, err = coroutine.resume(co)
    m.n, m.ms = m.n + 1, m.ms + debugprofilestop() - a
    if not ok then
      table.remove(jobs, 1)
      geterrorhandler()(err)
    elseif coroutine.status(co) == "dead" then
      table.remove(jobs, 1)
    end
  end
  if not jobs[1] then self:Hide() end
end)

function ns.run(fn, label)
  local co = coroutine.create(fn)
  jobs[#jobs + 1] = co
  info[co] = { label = label or "job", at = GetTime(), n = 0, ms = 0 }
  runner:Show()
  return co
end

function ns.jobs()
  local out = {}
  for k, co in ipairs(jobs) do
    local m = info[co]
    out[k] = format("%s %s age %.1f s, %d resumes, %.0f ms", m.label, coroutine.status(co), GetTime() - m.at, m.n, m.ms)
  end
  out[#out + 1] = runner:IsShown() and "runner on" or "runner off"
  return out
end

function ns.headJob()
  return jobs[1] and info[jobs[1]]
end

function ns.jobStat()
  local m = info[coroutine.running()]
  if m then return m.n, floor(m.ms) end
end
