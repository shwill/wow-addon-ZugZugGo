local _, ns = ...
local L = ns.L

local sqrt = math.sqrt

local function ships() return ZugZugGoTransit and ZugZugGoTransit.S or {} end

function ns.sailCost(id, i, j)
  local s = ships()[id]
  return s.period / 2 + (s.stops[j].arrive - s.stops[i].depart) % s.period + 10
end

local function zoneName(z)
  local i = C_Map.GetMapInfo(z)
  return i and i.name or "?"
end

function ns.shipLabel(id, j)
  local s = ships()[id]
  if s.kind == "tram" then return format(L["Deeprun Tram to %s"], zoneName(j == 1 and 1453 or 1455)) end
  return format(L[s.kind == "zeppelin" and "Zeppelin to %s" or "Ship to %s"], zoneName(s.stops[j].zone))
end

local function segDist(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local l = dx * dx + dy * dy
  local t = l > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / l)) or 0
  return sqrt((px - ax - t * dx) ^ 2 + (py - ay - t * dy) ^ 2)
end

local mapCont
local function contOfMap(m)
  if not mapCont then
    mapCont = {}
    for _, g in pairs(ns.graphs) do mapCont[g.map] = g.cont end
  end
  return mapCont[m]
end

function ns.offCourse(id, x, y, cont)
  local c, best = ships()[id].course, math.huge
  for k = 1, #c - 3, 3 do
    if c[k] == c[k + 3] and contOfMap(c[k]) == cont then
      best = math.min(best, segDist(x, y, c[k + 1], c[k + 2], c[k + 4], c[k + 5]))
    end
  end
  return best
end

function ns.shipLine(id, i, j)
  local s = ships()[id]
  local c = s.course
  local n = #c / 3
  local function at(st)
    local hx, hy, hc = ns.hub(s.stops[st].hub)
    local best, bd
    for k = 0, n - 1 do
      if contOfMap(c[k * 3 + 1]) == hc then
        local d = (c[k * 3 + 2] - hx) ^ 2 + (c[k * 3 + 3] - hy) ^ 2
        if not bd or d < bd then best, bd = k, d end
      end
    end
    return best
  end
  local a, b = at(i), at(j)
  if not a or not b or a == b then return end
  local parts, k = {}, a
  while true do
    local cont = contOfMap(c[k * 3 + 1])
    local p = parts[#parts]
    if not p or p.cont ~= cont then
      p = { cont = cont, pts = {} }
      parts[#parts + 1] = p
    end
    p.pts[#p.pts + 1] = { c[k * 3 + 2], c[k * 3 + 3] }
    if k == b then break end
    k = (k + 1) % n
  end
  return parts
end

ns.on("PLAYER_LOGIN", function() ns.db.ships = nil end)
