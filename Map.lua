local _, ns = ...

local P = CreateFromMixins(MapCanvasDataProviderMixin)
local lines, dots = {}, {}
local layer

local function line(i, under)
  local key = under and -i or i
  local l = lines[key]
  if not l then
    l = layer:CreateLine(nil, under and "ARTWORK" or "OVERLAY")
    l:SetTexture("Interface\\Buttons\\WHITE8X8")
    if under then l:SetVertexColor(0, 0, 0, 0.85) else l:SetVertexColor(1, 0.95, 0.6, 1) end
    lines[key] = l
  end
  return l
end

local function dot(i)
  local d = dots[i]
  if not d then
    d = CreateFrame("Frame", nil, layer)
    d.edge = d:CreateTexture(nil, "OVERLAY", nil, 1)
    d.edge:SetAllPoints()
    d.edge:SetColorTexture(0, 0, 0, 1)
    d.fill = d:CreateTexture(nil, "OVERLAY", nil, 2)
    d.fill:SetPoint("TOPLEFT", 2, -2)
    d.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    dots[i] = d
  end
  return d
end

local function hideAll()
  for _, l in pairs(lines) do l:Hide() end
  for _, d in pairs(dots) do d:Hide() end
end

function P:RemoveAllData() hideAll() end

function P:RefreshAllData()
  P.why = "no layer"
  if not layer then return end
  hideAll()
  local r = ns.route()
  local map = self:GetMap()
  local m = map:GetMapID()
  P.why = "no route or map"
  if not r or not m then return end
  local cont = r.g.cont
  local l, rr, t, b = 0, 1, 0, 1
  if m ~= cont then
    l, rr, t, b = C_Map.GetMapRectOnMap(m, cont)
    P.why = "no rect of " .. m
    if not l or rr == l or b == t then return end
  end
  P.why = format("drawn on %d, rect %.3f %.3f %.3f %.3f", m, l, rr, t, b)
  local canvas = map:GetCanvas()
  local lm = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
  layer:SetFrameLevel((lm and lm:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION") or 2002) + 10)
  local w, h = canvas:GetSize()
  local s = 1 / map:GetCanvasScale()
  local pos = {}
  for k, p in ipairs(r.pts) do
    local u, v = ns.toCont(r.g.rect, p[1], p[2])
    pos[k] = { (u - l) / (rr - l) * w, -(v - t) / (b - t) * h }
  end
  for k = 1, #pos - 1 do
    for _, under in ipairs({ true, false }) do
      local ln = line(k, under)
      ln:SetThickness((under and 6 or 3) * s)
      ln:SetStartPoint("TOPLEFT", canvas, pos[k][1], pos[k][2])
      ln:SetEndPoint("TOPLEFT", canvas, pos[k + 1][1], pos[k + 1][2])
      if not under and k < r.i - 1 then ln:SetVertexColor(0.6, 0.6, 0.6, 0.6) elseif not under then ln:SetVertexColor(1, 0.95, 0.6, 1) end
      ln:Show()
    end
  end
  for k = 2, #pos do
    local d = dot(k)
    local next = k == r.i
    local size = (next and 14 or (k == #pos and 12 or 8)) * s
    d:SetSize(size, size)
    d:ClearAllPoints()
    d:SetPoint("CENTER", canvas, "TOPLEFT", pos[k][1], pos[k][2])
    if next then d.fill:SetColorTexture(1, 1, 1, 1) else d.fill:SetColorTexture(1, 0.95, 0.6, 1) end
    d:Show()
  end
end

function P:OnMapChanged() self:RefreshAllData() end
function P:OnCanvasScaleChanged() self:RefreshAllData() end
function P:OnCanvasSizeChanged() self:RefreshAllData() end

local function attach()
  if layer or not WorldMapFrame then return end
  layer = CreateFrame("Frame", nil, WorldMapFrame:GetCanvas())
  layer:SetAllPoints()
  WorldMapFrame:AddDataProvider(P)
end

function ns.mapInfo()
  if not layer then return "no layer" end
  local n, first = 0, nil
  for k, l in pairs(lines) do
    if l:IsShown() then
      n = n + 1
      if k == 1 then
        local _, _, _, x, y = l:GetStartPoint()
        first = format("%.0f %.0f", x or -1, y or -1)
      end
    end
  end
  local c = WorldMapFrame:GetCanvas()
  return format("layer vis %s %dx%d lvl %d canvas %dx%d lvl %d scale %.2f lines %d first %s | %s",
    tostring(layer:IsVisible()), layer:GetWidth(), layer:GetHeight(), layer:GetFrameLevel(), c:GetWidth(), c:GetHeight(),
    c:GetFrameLevel(), WorldMapFrame:GetCanvasScale(), n, first or "-", P.why or "never refreshed")
end

function ns.redraw()
  if layer and WorldMapFrame:IsShown() then P:RefreshAllData() end
end

ns.on("PLAYER_LOGIN", attach)
ns.on("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then attach() end end)
