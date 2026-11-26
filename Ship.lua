local _, ns = ...
local L = ns.L

local sqrt = math.sqrt

local function ships() return WayfinderTransit and WayfinderTransit.S or {} end

local function now() return GetServerTime() end

function ns.shipPhase(id)
  local s, k = ships()[id], ns.db.ships and ns.db.ships[id]
  if not s or not k then return end
  return (now() - k.off) % s.period
end

local function arrive(id, i)
  local s, k = ships()[id], ns.db.ships and ns.db.ships[id]
  local a = s.stops[i].arrive
  local seen = k and k.arr and k.arr[i]
  if not seen then return a end
  local d = ((seen - k.off) % s.period - a) % s.period
  if d > s.period / 2 then d = d - s.period end
  return (a + d) % s.period
end

function ns.shipWait(id, i, later)
  local s = ships()[id]
  local ph = ns.shipPhase(id)
  if not ph then return nil, s.period / 2 end
  local st = s.stops[i]
  local a = arrive(id, i)
  ph = (ph + (later or 0)) % s.period
  local docked
  if a > st.depart then
    docked = ph >= a or ph < st.depart
  else
    docked = ph >= a and ph < st.depart
  end
  return docked, (st.depart - ph) % s.period, (a - ph) % s.period
end

function ns.shipRide(id, i, j)
  local s = ships()[id]
  return (arrive(id, j) - s.stops[i].depart) % s.period
end

function ns.sailCost(id, i, j, later)
  local _, wait = ns.shipWait(id, i, later)
  if ns.shipPhase(id) and wait < 10 then wait = wait + ships()[id].period end
  return wait + ns.shipRide(id, i, j) + 10
end

local function zoneName(z)
  local i = C_Map.GetMapInfo(z)
  return i and i.name or "?"
end

function ns.shipLabel(id, j)
  local s = ships()[id]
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

local function stopsNear(x, y, cont, r)
  local out = {}
  for id, s in pairs(ships()) do
    for i, st in ipairs(s.stops) do
      local hx, hy, hc = ns.hub(st.hub)
      if hc == cont then
        local d = sqrt((hx - x) ^ 2 + (hy - y) ^ 2)
        if d < r then out[#out + 1] = { id = id, i = i, d = d, x = hx, y = hy } end
      end
    end
  end
  table.sort(out, function(a, b) return a.d < b.d end)
  return out
end

local watch, last
local function observe()
  if not ns.db or UnitOnTaxi("player") then watch = nil return end
  local x, y, c = ns.playerHere()
  if not x then return end
  local t = now()
  local moved = last and sqrt((x - last[1]) ^ 2 + (y - last[2]) ^ 2) or 99
  last = { x, y }
  local own = GetUnitSpeed("player")
  if issecretvalue(own) then return end
  local ride = ns.riding
  if ride then
    if t - ride.t > ride.max then
      ns.riding = nil
    elseif own == 0 and moved < 0.05 then
      local near = stopsNear(x, y, c, 60)[1]
      if near and near.id == ride.id and near.i == ride.j then
        local k = ns.db.ships[ride.id]
        k.arr = k.arr or {}
        k.arr[ride.j] = t
        ns.riding = nil
      end
    end
    return
  end
  if watch then
    if own ~= 0 then
      watch.carried = 0
    elseif moved < 0.05 then
      watch.still, watch.carried = t, 0
      return
    elseif moved > 0.5 then
      watch.carried = (watch.carried or 0) + 1
    end
    if t - watch.still > 120 or ns.offCourse(watch.id, x, y, c) > 40 then
      watch = nil
    elseif (watch.carried or 0) >= 6 then
      local s = ships()[watch.id]
      ns.db.ships = ns.db.ships or {}
      local old = ns.db.ships[watch.id]
      ns.db.ships[watch.id] = { off = (watch.still - s.stops[watch.i].depart) % s.period, at = watch.still, arr = old and old.arr }
      local j = watch.i % #s.stops + 1
      ns.riding = { id = watch.id, j = j, t = watch.still, max = ns.shipRide(watch.id, watch.i, j) + 120 }
      watch = nil
    end
    return
  end
  if own ~= 0 or moved >= 0.3 then return end
  local near = stopsNear(x, y, c, 45)[1]
  if near then watch = { id = near.id, i = near.i, still = t } end
end
C_Timer.NewTicker(0.5, observe)

local frame, lines
local function ensure()
  if frame then return end
  frame = CreateFrame("Frame", nil, UIParent)
  frame:SetSize(320, 60)
  frame:SetPoint("TOP", UIParent, "TOP", 0, -170)
  lines = {}
  for k = 1, 3 do
    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOP", frame, "TOP", 0, -(k - 1) * 18)
    lines[k] = fs
  end
  frame:Hide()
end

local function line(id, i)
  local s = ships()[id]
  local j = i % #s.stops + 1
  local docked, toDepart, toArrive = ns.shipWait(id, i)
  local head = ns.shipLabel(id, j)
  if docked == nil then return head .. ": " .. L["times unknown until you have ridden it once"] end
  local unsure = s.unsure and " (±25 s)" or ""
  if docked then return head .. ": " .. format(L["leaves in %s"], ns.clock(toDepart)) .. unsure end
  return head .. ": " .. format(L["arrives in %s"], ns.clock(toArrive)) .. unsure
end

C_Timer.NewTicker(1, function()
  if not ns.db then return end
  ensure()
  local ride = ns.riding
  if ride then
    local docked, _, toArrive = ns.shipWait(ride.id, ride.j)
    lines[1]:SetText(ns.shipLabel(ride.id, ride.j) .. ": " .. format(L["you arrive in %s"], ns.clock(docked and 0 or toArrive)))
    lines[1]:Show()
    lines[2]:Hide()
    lines[3]:Hide()
    return frame:Show()
  end
  local x, y, c = ns.playerHere()
  local list = {}
  local r = ns.route()
  if r and r.sailing then list[1] = { id = r.sailing.id, i = r.sailing.i } end
  if x then
    for _, n in ipairs(stopsNear(x, y, c, 70)) do
      if #list < 3 and not (list[1] and list[1].id == n.id and list[1].i == n.i) then list[#list + 1] = n end
    end
  end
  if not list[1] then return frame:Hide() end
  for k = 1, 3 do
    if list[k] then lines[k]:SetText(line(list[k].id, list[k].i)) lines[k]:Show() else lines[k]:Hide() end
  end
  frame:Show()
end)
