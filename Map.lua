local _, ns = ...

local P = CreateFromMixins(MapCanvasDataProviderMixin)
local layer, paint, tags
local nums = {}

local function number(k, x, y, s)
  local f = nums[k]
  if not f then
    f = CreateFrame("Frame", nil, tags)
    f:SetFrameLevel(tags:GetFrameLevel() + 100 - k)
    local rim = f:CreateTexture(nil, "ARTWORK", nil, 0)
    rim:SetAllPoints()
    rim:SetTexture(ns.MEDIA .. "disc")
    rim:SetVertexColor(0.03, 0.055, 0.094)
    local fill = f:CreateTexture(nil, "ARTWORK", nil, 1)
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetTexture(ns.MEDIA .. "disc")
    local c = ns.LINE.pin
    fill:SetVertexColor(c[1], c[2], c[3])
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFont("Fonts\\ARIALN.TTF", 11, "")
    f.text:SetTextColor(0.08, 0.07, 0.06)
    f.text:SetPoint("CENTER", k == 1 and -1 or 0, 0)
    f.text:SetText(k)
    nums[k] = f
  end
  local size = k == 1 and 21 or 19
  f:SetSize(size, size)
  f:ClearAllPoints()
  f:SetPoint("CENTER", tags, "TOPLEFT", x / s, y / s)
  f:Show()
end

local function numbers()
  for _, f in pairs(nums) do f:Hide() end
end

function P:RemoveAllData()
  if paint then paint:begin() paint:finish() end
  numbers()
end

local rects = {}
local function rectOf(c)
  if rects[c] == nil then
    rects[c] = false
    for _, g in pairs(ns.graphs) do
      if g.cont == c then rects[c] = g.rect break end
    end
  end
  return rects[c]
end

function P:RefreshAllData()
  P.why = "no layer"
  P.scale = nil
  if not layer then return end
  paint:begin()
  numbers()
  P.why = "switched off"
  if not ns.db.opt.map then return paint:finish() end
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
  local canvas = map:GetCanvas()
  local lm = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
  local om = OpenMapAPI
  local top = om and om.IsStitched and om.ArtTopLevel and om.IsStitched() and om.ArtTopLevel()
  layer:SetFrameLevel(top and top + 1 or (lm and lm:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION") or 2002) + 10)
  local w, h = canvas:GetSize()
  P.scale = map:GetCanvasScale()
  local s = 1 / P.scale
  local gap = (4 * s) ^ 2
  local on = {}
  local function proj(c)
    local f = on[c]
    if f ~= nil then return f end
    f = false
    local rect = rectOf(c)
    local l, rr, t, b, up = 0, 1, 0, 1, nil
    if rect and m ~= c then
      if ns.contOf(m) == c then
        l, rr, t, b = C_Map.GetMapRectOnMap(m, c)
      else
        l, rr, t, b = C_Map.GetMapRectOnMap(c, m)
        up = true
      end
    end
    if rect and l and rr ~= l and b ~= t then
      f = function(x, y)
        local u, v = ns.toCont(rect, x, y)
        if up then
          u, v = l + u * (rr - l), t + v * (b - t)
        else
          u, v = (u - l) / (rr - l), (v - t) / (b - t)
        end
        return u * w, -v * h
      end
    end
    on[c] = f
    return f
  end
  local drawn = 0
  local at = proj(r.g.cont)
  local list = ns.ahead(r)
  if at then
    local px, py = at(list[1][1], list[1][2])
    for k = 2, #list do
      local x, y = at(list[k][1], list[k][2])
      if k == #list or (x - px) ^ 2 + (y - py) ^ 2 >= gap then
        paint:line(px, py, x, y, 3 * s)
        px, py = x, y
      end
    end
    drawn = drawn + 1
  end
  local function leg(L, wd, col)
    if L.kind then
      local c = {}
      for _, part in ipairs(L.parts) do
        local f = proj(part.cont)
        local pts = f and part.pts or {}
        for k, p in ipairs(pts) do
          local x, y = f(p[1], p[2])
          local q = k > 1 and k < #pts and c[#c]
          if not q or (x - q[1]) ^ 2 + (y - q[2]) ^ 2 >= gap then c[#c + 1] = { x, y } end
        end
      end
      if not c[2] then return end
      paint:dashed(c, wd, L.kind)
    else
      local f = proj(L.g.cont)
      if not f then return end
      if L.from ~= L.pts then L.from, L.curve = L.pts, ns.curve(L.pts) end
      local p = L.curve
      local ax, ay = f(p[1][1], p[1][2])
      for k = 2, #p do
        local x, y = f(p[k][1], p[k][2])
        if k == #p or (x - ax) ^ 2 + (y - ay) ^ 2 >= gap then
          paint:line(ax, ay, x, y, wd, col)
          ax, ay = x, y
        end
      end
    end
    drawn = drawn + 1
  end
  for _, T in ipairs(ns.chainLines() or {}) do
    for _, L in ipairs(T) do leg(L, 2 * s, ns.LINE.next) end
  end
  for n, L in pairs(r.later or {}) do
    if L.kind and n >= r.leg or not L.kind and n > r.leg then leg(L, 3 * s) end
  end
  local d = r.dest
  local f = d and proj(d[3])
  if f then
    local x, y = f(d[1], d[2])
    paint:dot(x, y, 14 * s)
  end
  local st = ns.stops()
  local many = #st > 1 and #st < 100
  tags:SetScale(s)
  for k = 1, #st do
    f = proj(st[k][3])
    if f then
      local x, y = f(st[k][1], st[k][2])
      if many then number(k, x, y, s) elseif k > 1 then paint:dot(x, y, 10 * s) end
    end
  end
  if ns.char.origin and at then
    local ox, oy = at(list[1][1], list[1][2])
    paint:dot(ox, oy, 12 * s)
  end
  paint:finish()
  P.why = format("%d parts drawn on %d", drawn, m)
end

function P:OnMapChanged() self:RefreshAllData() end
function P:OnCanvasScaleChanged()
  if self:GetMap():GetCanvasScale() ~= P.scale then self:RefreshAllData() end
end
function P:OnCanvasSizeChanged() self:RefreshAllData() end

local function attach()
  if layer or not WorldMapFrame then return end
  layer = CreateFrame("Frame", nil, WorldMapFrame:GetCanvas())
  layer:SetAllPoints()
  paint = ns.painter(layer, "TOPLEFT")
  tags = CreateFrame("Frame", nil, layer)
  tags:SetSize(1, 1)
  tags:SetPoint("TOPLEFT")
  WorldMapFrame:AddDataProvider(P)
  local om = OpenMapAPI
  if om and om.RegisterCallback then
    om.RegisterCallback(P, "OpenMap_StitchedChanged", function() ns.redraw() end)
  end
  if om and om.RegisterMenuToggle then
    om.RegisterMenuToggle("ZugZugGo", {
      id = "route",
      label = ns.L["Route on the world map"],
      section = "ZugZugGo",
      icon = ns.MEDIA .. "logo",
      get = function() return ns.db.opt.map end,
      set = function(on)
        ns.db.opt.map = on and true or false
        ns.redraw()
      end,
      onRightClick = function() ns.options() end,
    })
  end
end

function ns.mapInfo()
  if not layer then return "no layer" end
  local ms = 0
  if WorldMapFrame:IsShown() then
    local t = debugprofilestop()
    P:RefreshAllData()
    ms = debugprofilestop() - t
  end
  return format("layer vis %s lvl %d lines %d dots %d redraw %.2f ms | %s", tostring(layer:IsVisible()), layer:GetFrameLevel(), paint.nl, paint.nd, ms,
    P.why or "never refreshed")
end

function ns.redraw()
  if layer and WorldMapFrame:IsShown() then P:RefreshAllData() else ns.chainLines() end
  if ns.redrawMinimap then ns.redrawMinimap() end
end

ns.on("PLAYER_LOGIN", attach)
ns.on("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then attach() end end)
