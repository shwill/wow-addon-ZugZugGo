local _, ns = ...

local MEDIA = "Interface\\AddOns\\ZugZugGo\\Media\\"
ns.MEDIA = MEDIA
ns.FILL = { 1, 0.93, 0.55 }

ns.LINE = {
  walk = { 1, 1, 1 },
  next = { 0.66, 0.7, 0.76 },
  fly = { 0.5, 0.85, 1 },
  sail = { 1, 0.71, 0.33 },
  pin = { 0.96, 0.95, 0.92 },
  case = { 0.03, 0.055, 0.094, 0.85 },
}

local P = {}
P.__index = P
local MOSTDASH = 9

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

function P:dashed(p, w, kind)
  local total = 0
  for k = 2, #p do total = total + math.sqrt((p[k][1] - p[k - 1][1]) ^ 2 + (p[k][2] - p[k - 1][2]) ^ 2) end
  if total <= 0 then return end
  local c = ns.LINE[kind] or ns.LINE.walk
  local dots = kind == "sail"
  local dash, space = dots and 0 or w * 2.2, w * (dots and 1.9 or 3.3)
  local f = math.min(MOSTDASH, math.log(math.max(1, total * 2 / space)) / math.log(2))
  local n = math.floor(f)
  local grow = f - n
  grow = grow * grow * (3 - 2 * grow)
  local step = total / 2 ^ n
  local small = math.min(step * 0.9, dash * grow)
  local i, q = 0, 0
  for k = 2, #p do
    local x1, y1, x2, y2 = p[k - 1][1], p[k - 1][2], p[k][1], p[k][2]
    local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    if d > 0 then
      self:line(x1, y1, x2, y2, w, c, "case")
      while q <= d do
        local odd = i % 2 == 1
        local len = odd and small or dash
        local a, b = math.max(0, q - len / 2) / d, math.min(d, q + len / 2) / d
        local ax, ay, bx, by = x1 + (x2 - x1) * a, y1 + (y2 - y1) * a, x1 + (x2 - x1) * b, y1 + (y2 - y1) * b
        if dots then
          if not odd or grow > 0.05 then self:dot(x1 + (x2 - x1) * q / d, y1 + (y2 - y1) * q / d, w, c, "disc", odd and grow or 1) end
        elseif b - a > 0 and len > w * 0.2 then
          self:line(ax, ay, bx, by, w, c, "top")
        end
        i, q = i + 1, q + step
      end
      q = q - d
    end
  end
end

function P:dot(x, y, size, c, tex, alpha)
  self.nd = self.nd + 1
  local d = self.dots[self.nd]
  if not d then
    d = self.parent:CreateTexture(nil, "OVERLAY", nil, 2)
    self.dots[self.nd] = d
  end
  c = c or ns.LINE.pin
  d:SetTexture(MEDIA .. (tex or "dot"))
  d:SetVertexColor(c[1], c[2], c[3])
  d:SetAlpha(alpha or 1)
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

local STEP, MOST = 20, 8

function ns.curve(pts)
  local n = #pts
  if n < 3 then return pts end
  local out = { pts[1] }
  for k = 1, n - 1 do
    local b, c = pts[k], pts[k + 1]
    local a, d = pts[k - 1], pts[k + 2]
    local bx, by, cx, cy = b[1], b[2], c[1], c[2]
    local len = math.sqrt((cx - bx) ^ 2 + (cy - by) ^ 2)
    local m = math.min(MOST, math.ceil(len / STEP))
    if m > 1 then
      local ax, ay = a and a[1] or 2 * bx - cx, a and a[2] or 2 * by - cy
      local dx, dy = d and d[1] or 2 * cx - bx, d and d[2] or 2 * cy - by
      local t1 = ((bx - ax) ^ 2 + (by - ay) ^ 2) ^ 0.25
      local t2 = t1 + len ^ 0.5
      local t3 = t2 + ((dx - cx) ^ 2 + (dy - cy) ^ 2) ^ 0.25
      if t1 > 0 and t3 > t2 then
        for i = 1, m - 1 do
          local t = t1 + (t2 - t1) * i / m
          local u, v, w = t / t1, (t - t1) / (t2 - t1), (t - t2) / (t3 - t2)
          local a1x, a1y = ax + (bx - ax) * u, ay + (by - ay) * u
          local a2x, a2y = bx + (cx - bx) * v, by + (cy - by) * v
          local a3x, a3y = cx + (dx - cx) * w, cy + (dy - cy) * w
          local p, q = t / t2, (t - t1) / (t3 - t1)
          local b1x, b1y = a1x + (a2x - a1x) * p, a1y + (a2y - a1y) * p
          local b2x, b2y = a2x + (a3x - a2x) * q, a2y + (a3y - a2y) * q
          out[#out + 1] = { b1x + (b2x - b1x) * v, b1y + (b2y - b1y) * v }
        end
      end
    end
    out[#out + 1] = c
  end
  return out
end

function ns.ahead(r, px, py, reach, on)
  px, py = px or r.px, py or r.py
  local list = { { px, py } }
  local more
  local function add(p)
    list[#list + 1] = p
    if more then
      more = more - 1
      return more == 0
    elseif reach and (p[1] - px) ^ 2 + (p[2] - py) ^ 2 > reach * reach then
      more = 2
    end
  end
  local full
  for k = r.i, #r.pts do
    if add(r.pts[k]) then full = true break end
  end
  local n = r.leg and r.leg + 1
  while on and not full and r.later and n and not r.flying and not r.sailing do
    local L = r.later[n]
    if not L or L.kind or L.g.cont ~= r.g.cont then break end
    for k = 2, #L.pts do
      if add(L.pts[k]) then full = true break end
    end
    n = n + 1
  end
  return ns.curve(list)
end
