local _, ns = ...
local L = ns.L

local f, tex, dist, info
local atan2, pi = math.atan2, math.pi

local function save()
  local p, _, rp, x, y = f:GetPoint()
  ns.db.arrow = { p, rp, x, y }
end

local function build()
  f = CreateFrame("Frame", "WayfinderArrow", UIParent)
  f:SetSize(110, 110)
  local a = ns.db.arrow
  if a then f:SetPoint(a[1], UIParent, a[2], a[3], a[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -110) end
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function() f:StopMovingOrSizing() save() end)
  f:SetClampedToScreen(true)
  tex = f:CreateTexture(nil, "ARTWORK")
  tex:SetTexture(ns.MEDIA .. "arrow")
  tex:SetSize(64, 64)
  tex:SetPoint("TOP")
  tex:SetVertexColor(ns.FILL[1], ns.FILL[2], ns.FILL[3])
  dist = f:CreateFontString(nil, "OVERLAY")
  dist:SetFont("Fonts\\FRIZQT__.TTF", 15, "OUTLINE")
  dist:SetPoint("TOP", tex, "BOTTOM", 0, -2)
  info = f:CreateFontString(nil, "OVERLAY")
  info:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
  info:SetPoint("TOP", dist, "BOTTOM", 0, -2)
  info:SetTextColor(0.85, 0.85, 0.85)
  local acc = 0
  f:SetScript("OnUpdate", function(_, e)
    acc = acc + e
    if acc < 0.02 then return end
    acc = 0
    local r = ns.route()
    if not r then f:Hide() return end
    local px, py = ns.playerWorld(r.g)
    if not px then return end
    local t = r.pts[r.i]
    local face = GetPlayerFacing()
    if face and not issecretvalue(face) then
      tex:SetRotation((atan2(t[2] - py, t[1] - px) - face) % (2 * pi))
      tex:Show()
    else
      tex:Hide()
    end
    dist:SetText(ns.yards(math.sqrt((t[1] - px) ^ 2 + (t[2] - py) ^ 2)))
    local left = ns.remaining(px, py)
    local speed = IsMounted() and ns.mountSpeed() or 7
    info:SetText(format(L["Waypoint %d/%d"], r.i - 1, #r.pts - 1) .. "  ·  " .. ns.yards(left) .. "  ·  " .. ns.clock(left / speed))
  end)
  f:Hide()
end

function ns.showArrow(on)
  if not f then build() end
  if on then f:Show() else f:Hide() end
end

function ns.resetArrow()
  if not f then build() end
  ns.db.arrow = nil
  f:ClearAllPoints()
  f:SetPoint("TOP", UIParent, "TOP", 0, -110)
end
