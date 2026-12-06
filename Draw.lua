local _, ns = ...

local MEDIA = "Interface\\AddOns\\ZugZugGo\\Media\\"
ns.MEDIA = MEDIA
ns.FILL = { 1, 0.93, 0.55 }

ns.LINE = {
  walk = { 1, 1, 1 },
  fly = { 0.5, 0.85, 1 },
  sail = { 1, 0.71, 0.33 },
  pin = { 0.96, 0.95, 0.92 },
  case = { 0.03, 0.055, 0.094, 0.85 },
}

local P = {}
P.__index = P

function ns.painter(parent, anchor)
  return setmetatable({ parent = parent, anchor = anchor or "TOPLEFT", lines = {}, dots = {}, nl = 0, nd = 0 }, P)
end

function P:begin()
  self.nl, self.nd = 0, 0
end

local function getLine(self, k)
  local l = self.lines[k]
  if not l then
    l = { under = self.parent:CreateLine(nil, "ARTWORK", nil, 0), top = self.parent:CreateLine(nil, "OVERLAY", nil, 0),
      ju = self.parent:CreateTexture(nil, "ARTWORK", nil, 1), jt = self.parent:CreateTexture(nil, "OVERLAY", nil, 1) }
    l.ju:SetTexture(MEDIA .. "disc")
    l.jt:SetTexture(MEDIA .. "disc")
    self.lines[k] = l
  end
  return l
end

local function seg(self, t, x1, y1, x2, y2, w, c, a)
  t:SetColorTexture(c[1], c[2], c[3], a)
  t:SetThickness(w)
  t:SetStartPoint(self.anchor, self.parent, x1, y1)
  t:SetEndPoint(self.anchor, self.parent, x2, y2)
  t:Show()
end

local function joint(self, t, x, y, w, c, a)
  t:SetVertexColor(c[1], c[2], c[3], a)
  t:SetSize(w, w)
  t:ClearAllPoints()
  t:SetPoint("CENTER", self.parent, self.anchor, x, y)
  t:Show()
end

function P:line(x1, y1, x2, y2, w, c, part)
  self.nl = self.nl + 1
  local l = getLine(self, self.nl)
  local case = ns.LINE.case
  c = c or ns.LINE.walk
  if part == "top" then
    l.under:Hide()
    l.ju:Hide()
  else
    seg(self, l.under, x1, y1, x2, y2, w * 1.9, case, case[4])
    joint(self, l.ju, x1, y1, w * 1.9, case, case[4])
  end
  if part == "case" then
    l.top:Hide()
    l.jt:Hide()
    return
  end
  seg(self, l.top, x1, y1, x2, y2, w, c, 1)
  if part == "top" then l.jt:Hide() else joint(self, l.jt, x1, y1, w, c, 1) end
end

function P:dashed(x1, y1, x2, y2, w, kind, inside)
  local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
  if d <= 0 then return end
  local c = ns.LINE[kind] or ns.LINE.walk
  local dash, step = w * 2.2, w * 3.3
  if kind == "sail" then dash, step = 0, w * 1.9 end
  step = math.max(step, d / 150)
  self:line(x1, y1, x2, y2, w, c, "case")
  for q = step / 2, d, step do
    local a, b = math.max(0, q - dash / 2) / d, math.min(d, q + dash / 2) / d
    local ax, ay, bx, by = x1 + (x2 - x1) * a, y1 + (y2 - y1) * a, x1 + (x2 - x1) * b, y1 + (y2 - y1) * b
    if not inside or inside(ax, ay) then
      if dash > 0 then self:line(ax, ay, bx, by, w, c, "top") else self:dot(ax, ay, w, c, "disc") end
    end
  end
end

function P:dot(x, y, size, c, tex)
  self.nd = self.nd + 1
  local d = self.dots[self.nd]
  if not d then
    d = self.parent:CreateTexture(nil, "OVERLAY", nil, 2)
    self.dots[self.nd] = d
  end
  c = c or ns.LINE.pin
  d:SetTexture(MEDIA .. (tex or "dot"))
  d:SetVertexColor(c[1], c[2], c[3])
  d:SetSize(size, size)
  d:ClearAllPoints()
  d:SetPoint("CENTER", self.parent, self.anchor, x, y)
  d:Show()
end

function P:finish()
  for k = self.nl + 1, #self.lines do
    local l = self.lines[k]
    l.under:Hide()
    l.top:Hide()
    l.ju:Hide()
    l.jt:Hide()
  end
  for k = self.nd + 1, #self.dots do self.dots[k]:Hide() end
end

function ns.smooth(pts, cut, rounds)
  for _ = 1, rounds or 2 do
    local out = { pts[1] }
    for k = 1, #pts - 1 do
      local a, b = pts[k], pts[k + 1]
      local dx, dy = b[1] - a[1], b[2] - a[2]
      local len = math.sqrt(dx * dx + dy * dy)
      local t = len > 0 and math.min(0.25, cut / len) or 0
      if k > 1 then out[#out + 1] = { a[1] + dx * t, a[2] + dy * t } end
      if k < #pts - 1 then out[#out + 1] = { b[1] - dx * t, b[2] - dy * t } end
    end
    out[#out + 1] = pts[#pts]
    pts = out
  end
  return pts
end

function ns.ahead(r, px, py, reach)
  px, py = px or r.px, py or r.py
  local list = { { px, py } }
  local more
  for k = r.i, #r.pts do
    local p = r.pts[k]
    list[#list + 1] = p
    if more then
      more = more - 1
      if more == 0 then break end
    elseif reach and (p[1] - px) ^ 2 + (p[2] - py) ^ 2 > reach * reach then
      more = 2
    end
  end
  return ns.smooth(list, 12, 3)
end
