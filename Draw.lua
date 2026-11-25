local _, ns = ...

local MEDIA = "Interface\\AddOns\\Wayfinder\\Media\\"
ns.MEDIA = MEDIA
ns.FILL = { 1, 0.93, 0.55 }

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
    l.under:SetColorTexture(0.05, 0.04, 0.02, 0.9)
    l.top:SetColorTexture(ns.FILL[1], ns.FILL[2], ns.FILL[3], 1)
    l.ju:SetTexture(MEDIA .. "disc")
    l.ju:SetVertexColor(0.05, 0.04, 0.02, 0.9)
    l.jt:SetTexture(MEDIA .. "disc")
    l.jt:SetVertexColor(ns.FILL[1], ns.FILL[2], ns.FILL[3], 1)
    self.lines[k] = l
  end
  return l
end

function P:line(x1, y1, x2, y2, w)
  self.nl = self.nl + 1
  local l = getLine(self, self.nl)
  for _, part in ipairs({ { l.under, w + 2.5 }, { l.top, w } }) do
    local t = part[1]
    t:SetThickness(part[2])
    t:SetStartPoint(self.anchor, self.parent, x1, y1)
    t:SetEndPoint(self.anchor, self.parent, x2, y2)
    t:Show()
  end
  for _, part in ipairs({ { l.ju, w + 2.5 }, { l.jt, w } }) do
    local t = part[1]
    t:SetSize(part[2], part[2])
    t:ClearAllPoints()
    t:SetPoint("CENTER", self.parent, self.anchor, x1, y1)
    t:Show()
  end
end

function P:dot(x, y, size)
  self.nd = self.nd + 1
  local d = self.dots[self.nd]
  if not d then
    d = self.parent:CreateTexture(nil, "OVERLAY", nil, 2)
    d:SetTexture(MEDIA .. "dot")
    d:SetVertexColor(ns.FILL[1], ns.FILL[2], ns.FILL[3])
    self.dots[self.nd] = d
  end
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

function ns.ahead(r, px, py)
  local list = { { px or r.px, py or r.py } }
  for k = r.i, #r.pts do list[#list + 1] = r.pts[k] end
  return ns.smooth(list, 12, 3)
end
