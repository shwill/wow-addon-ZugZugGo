local _, ns = ...

local P = CreateFromMixins(MapCanvasDataProviderMixin)
local layer, paint

function P:RemoveAllData()
  if paint then paint:begin() paint:finish() end
end

function P:RefreshAllData()
  P.why = "no layer"
  if not layer then return end
  paint:begin()
  local r = ns.route()
  local map = self:GetMap()
  local m = map:GetMapID()
  local o = ns.char.origin
  if not r and o then
    for _, g in pairs(ns.graphs) do
      if g.cont == o[3] then
        r = { g = g, pts = { o }, i = 2, px = o[1], py = o[2] }
        break
      end
    end
  end
  P.why = "no route or map"
  if not r or not m then return paint:finish() end
  local cont = r.g.cont
  local l, rr, t, b = 0, 1, 0, 1
  if m ~= cont then
    l, rr, t, b = C_Map.GetMapRectOnMap(m, cont)
    P.why = "no rect of " .. m
    if not l or rr == l or b == t then return paint:finish() end
  end
  local canvas = map:GetCanvas()
  local lm = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
  layer:SetFrameLevel((lm and lm:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION") or 2002) + 10)
  local w, h = canvas:GetSize()
  local s = 1 / map:GetCanvasScale()
  local function at(x, y, g)
    local u, v = ns.toCont((g or r.g).rect, x, y)
    return (u - l) / (rr - l) * w, -(v - t) / (b - t) * h
  end
  local list = ns.ahead(r)
  local px, py = at(list[1][1], list[1][2])
  for k = 2, #list do
    local x, y = at(list[k][1], list[k][2])
    paint:line(px, py, x, y, 2.5 * s)
    px, py = x, y
  end
  local ex, ey = r.i <= #r.pts and px, py
  for n, L in pairs(r.later or {}) do
    if n > r.leg and L.g.cont == cont then
      local p = L.pts
      local ax, ay = at(p[1][1], p[1][2], L.g)
      for k = 2, #p do
        local x, y = at(p[k][1], p[k][2], L.g)
        if L.dots then
          local d = math.sqrt((x - ax) ^ 2 + (y - ay) ^ 2)
          local step = math.max(18 * s, d / 150)
          local dash = step * 0.6
          for q = 0, d - dash, step do
            local x1, y1 = ax + (x - ax) * q / d, ay + (y - ay) * q / d
            local x2, y2 = ax + (x - ax) * (q + dash) / d, ay + (y - ay) * (q + dash) / d
            if x1 >= 0 and x1 <= w and y1 <= 0 and y1 >= -h then paint:line(x1, y1, x2, y2, 2.5 * s) end
          end
        else
          paint:line(ax, ay, x, y, 2.5 * s)
        end
        ax, ay = x, y
      end
      if n == #r.legs then ex, ey = ax, ay end
    end
  end
  if ex then paint:dot(ex, ey, 14 * s) end
  local st = ns.stops()
  for k = 2, #st do
    if st[k][3] == cont then
      local x, y = at(st[k][1], st[k][2])
      paint:dot(x, y, 10 * s)
    end
  end
  if ns.char.origin then
    local ox, oy = at(list[1][1], list[1][2])
    paint:dot(ox, oy, 12 * s)
  end
  paint:finish()
  P.why = format("drawn on %d", m)
end

function P:OnMapChanged() self:RefreshAllData() end
function P:OnCanvasScaleChanged() self:RefreshAllData() end
function P:OnCanvasSizeChanged() self:RefreshAllData() end

local function attach()
  if layer or not WorldMapFrame then return end
  layer = CreateFrame("Frame", nil, WorldMapFrame:GetCanvas())
  layer:SetAllPoints()
  paint = ns.painter(layer, "TOPLEFT")
  WorldMapFrame:AddDataProvider(P)
end

function ns.mapInfo()
  if not layer then return "no layer" end
  return format("layer vis %s lvl %d lines %d | %s", tostring(layer:IsVisible()), layer:GetFrameLevel(), paint.nl, P.why or "never refreshed")
end

function ns.redraw()
  if layer and WorldMapFrame:IsShown() then P:RefreshAllData() end
  if ns.redrawMinimap then ns.redrawMinimap() end
end

ns.on("PLAYER_LOGIN", attach)
ns.on("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then attach() end end)
