local _, ns = ...

local G = {}
local CELL = 50
local sqrt, floor, yield = math.sqrt, math.floor, coroutine.yield

local function key(x, y) return floor(x / CELL) * 100000 + floor(y / CELL) end

local function decode(raw)
  local X, Y, Z, A = {}, {}, {}, {}
  local n, k = 0, 0
  for a, b, c in raw.nodes:gmatch("(-?%d+),(-?%d+),(-?%d+);") do
    n = n + 1
    X[n], Y[n], Z[n], A[n] = tonumber(a) / 10, tonumber(b) / 10, tonumber(c) / 10, {}
    k = k + 1
    if k == 5000 then k = 0 yield() end
  end
  local i = 0
  for s in raw.edges:gmatch("([^;]*);") do
    i = i + 1
    local ai = A[i]
    for d in s:gmatch("%d+") do
      local j = i + tonumber(d)
      ai[#ai + 1] = j
      local aj = A[j]
      aj[#aj + 1] = i
    end
    k = k + 1
    if k == 5000 then k = 0 yield() end
  end
  local C, grid, comp = {}, {}, 0
  for s = 1, n do
    local gk = key(X[s], Y[s])
    local cell = grid[gk]
    if not cell then cell = {} grid[gk] = cell end
    cell[#cell + 1] = s
    if not C[s] then
      comp = comp + 1
      C[s] = comp
      local open, top = { s }, 1
      while top > 0 do
        local u = open[top]
        open[top] = nil
        top = top - 1
        for _, v in ipairs(A[u]) do
          if not C[v] then
            C[v] = comp
            top = top + 1
            open[top] = v
          end
        end
      end
    end
    k = k + 1
    if k == 5000 then k = 0 yield() end
  end
  return { raw = raw, X = X, Y = Y, Z = Z, A = A, C = C, grid = grid, n = n }
end

local loading = {}

function ns.graph(ui)
  if G[ui] then return G[ui] end
  if not loading[ui] then
    local raw = ns.graphs[ui]
    loading[ui] = true
    ns.run(function()
      G[ui] = decode(raw)
      raw.nodes, raw.edges = nil, nil
      collectgarbage("collect")
      ns.graphReady(ui)
    end)
  end
end

function ns.near(g, x, y, r)
  local out = {}
  local c = math.ceil(r / CELL)
  local X, Y = g.X, g.Y
  local gx, gy = floor(x / CELL), floor(y / CELL)
  for dx = -c, c do
    for dy = -c, c do
      local cell = g.grid[(gx + dx) * 100000 + gy + dy]
      if cell then
        for _, i in ipairs(cell) do
          local d = sqrt((X[i] - x) ^ 2 + (Y[i] - y) ^ 2)
          if d <= r then out[#out + 1] = { i, d } end
        end
      end
    end
  end
  table.sort(out, function(a, b) return a[2] < b[2] end)
  return out
end

function ns.astar(g, s, t)
  local X, Y, Z, A = g.X, g.Y, g.Z, g.A
  local tx, ty = X[t], Y[t]
  local dist, prev, done = { [s] = 0 }, {}, {}
  local hk, hv, hn = { 0 }, { s }, 1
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
          table.insert(path, 1, v)
          v = prev[v]
        end
        return path, dist[t]
      end
      local du, ux, uy, uz = dist[u], X[u], Y[u], Z[u]
      for _, v in ipairs(A[u]) do
        if not done[v] then
          local nd = du + sqrt((X[v] - ux) ^ 2 + (Y[v] - uy) ^ 2 + (Z[v] - uz) ^ 2)
          local old = dist[v]
          if not old or nd < old then
            dist[v], prev[v] = nd, u
            hn = hn + 1
            hk[hn], hv[hn] = nd + sqrt((X[v] - tx) ^ 2 + (Y[v] - ty) ^ 2), v
            local c = hn
            while c > 1 do
              local p = floor(c / 2)
              if hk[p] <= hk[c] then break end
              hk[p], hk[c], hv[p], hv[c] = hk[c], hk[p], hv[c], hv[p]
              c = p
            end
          end
        end
      end
      steps = steps + 1
      if steps % 1500 == 0 then yield() end
    end
  end
end

local jobs = {}
local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self)
  local t0 = debugprofilestop()
  while jobs[1] and debugprofilestop() - t0 < 10 do
    local co = jobs[1]
    local ok, err = coroutine.resume(co)
    if not ok then
      table.remove(jobs, 1)
      geterrorhandler()(err)
    elseif coroutine.status(co) == "dead" then
      table.remove(jobs, 1)
    end
  end
  if not jobs[1] then self:Hide() end
end)

function ns.run(fn)
  jobs[#jobs + 1] = coroutine.create(fn)
  runner:Show()
end
