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
    l = { under = self.parent:CreateLine(nil, "ARTWORK"), top = self.parent:CreateLine(nil, "OVERLAY") }
    l.under:SetColorTexture(0.05, 0.04, 0.02, 0.9)
    l.top:SetColorTexture(ns.FILL[1], ns.FILL[2], ns.FILL[3], 1)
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
    self.lines[k].under:Hide()
    self.lines[k].top:Hide()
  end
  for k = self.nd + 1, #self.dots do self.dots[k]:Hide() end
end
