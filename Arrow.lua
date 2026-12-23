local _, ns = ...
local L = ns.L

local f, tex, dist, info, text
local sides, shade = {}, nil
local top, half, bevels = {}, nil, {}
local LIGHT = { -0.55, 0.83 }
local NORMAL = { { 0.901, -0.434 }, { -0.447, 0.894 }, { 0.447, 0.894 }, { -0.901, -0.434 } }
local DEPTH, SIDES = 10, 7
local atan2, pi, sin, cos, tan, sqrt, abs, rad = math.atan2, math.pi, math.sin, math.cos, math.tan, math.sqrt, math.abs, math.rad
local EYE = 1.8
local psi, phi = 0, rad(30)
local ga, gb = 0, rad(30)
local shown, tilt = nil, pi / 2
local asked, aimed, aimPts
local TURN = 0.15

local function scale() return ns.db.opt.size / 100 end

local function place()
  local a, s = ns.db.arrow, scale()
  f:SetScale(s)
  text:SetScale(1 / s)
  f:ClearAllPoints()
  if a then f:SetPoint(a[1], UIParent, a[2], a[3] / s, a[4] / s) else f:SetPoint("TOP", UIParent, "TOP", 0, -100 / s) end
end

local function bearing(r, px, py, e)
  local tx, ty = ns.aim(px, py)
  local raw = atan2(ty - py, tx - px)
  if aimPts ~= r.pts or not aimed then
    aimPts, aimed = r.pts, raw
  else
    local d = (raw - aimed + pi) % (2 * pi) - pi
    aimed = aimed + (abs(d) > 1.5 and d or d * (1 - math.exp(-e / TURN)))
  end
  return aimed
end

local function pace()
  local _, run, _, swim = GetUnitSpeed("player")
  local v = IsSwimming() and swim or run
  if v and not issecretvalue(v) and v > 1 then return v end
  return IsMounted() and ns.mountSpeed() or 7
end

local function save()
  local p, _, rp, x, y = f:GetPoint()
  local s = scale()
  ns.db.arrow = { p, rp, x * s, y * s }
end

-- the arrow lies on the ground: turned by psi (clockwise from straight ahead), seen from a camera pitched down by phi
local function lay(a, b)
  local k = 0.6 + 0.4 * sin(b)
  local c, s = cos(a), sin(a)
  local function uv(sx, sy)
    local u = c * sx - s * sy / k
    local v = s * sx + c * sy / k
    return u + 0.5, 0.5 - v
  end
  local ulu, ulv = uv(-0.5, 0.5)
  local llu, llv = uv(-0.5, -0.5)
  local uru, urv = uv(0.5, 0.5)
  local lru, lrv = uv(0.5, -0.5)
  for _, t in ipairs(top) do t:SetTexCoord(ulu, ulv, llu, llv, uru, urv, lru, lrv) end
  local lx, ly = c * LIGHT[1] - s * LIGHT[2], -(s * LIGHT[1] + c * LIGHT[2])
  local R, G, B = ns.FILL[1], ns.FILL[2], ns.FILL[3]
  local q = math.min(1, 0.86 + 0.25 * lx)
  tex:SetVertexColor(R * q, G * q, B * q)
  q = math.min(1, 0.86 - 0.25 * lx)
  half:SetVertexColor(R * q, G * q, B * q)
  for i, t in ipairs(bevels) do
    q = math.min(1, 0.72 + 0.4 * (NORMAL[i][1] * lx + NORMAL[i][2] * ly))
    t:SetVertexColor(R * q, G * q, B * q)
  end
  shade:SetTexCoord(ulu, ulv, llu, llv, uru, urv, lru, lrv)
  local drop = DEPTH * cos(b) + 2
  for i, t in ipairs(sides) do
    t:SetTexCoord(ulu, ulv, llu, llv, uru, urv, lru, lrv)
    t:SetPoint("CENTER", tex, "CENTER", 0, -drop * i / SIDES)
  end
  shade:SetPoint("CENTER", tex, "CENTER", 4, -drop - 4)
end

local function show(on)
  for _, t in ipairs(top) do t:SetShown(on) end
  shade:SetShown(on)
  for _, t in ipairs(sides) do t:SetShown(on) end
end

-- where a ground point (distance d, angle a from the camera's heading) lands on screen, camera pitched down by b
local function project(d, a, b, zoom, F)
  local x, y = d * sin(a), d * cos(a) + zoom * cos(b)
  local h = zoom * sin(b) + EYE
  local depth = y * cos(b) + h * sin(b)
  if depth < 0.1 then return end
  local up = y * sin(b) - h * cos(b)
  return x / depth * F, up / depth * F
end

local function solve(d, xs, ys, zoom, F)
  local a, b = ga, gb
  local function err(a1, b1)
    local px, py = project(d, a1, b1, zoom, F)
    if not px then return end
    return px - xs, py - ys
  end
  for _ = 1, 6 do
    local ex, ey = err(a, b)
    if not ex then break end
    if ex * ex + ey * ey < 1 then break end
    local h = 0.002
    local ax, ay = err(a + h, b)
    local bx, by = err(a, b + h)
    if not ax or not bx then break end
    local j11, j21, j12, j22 = (ax - ex) / h, (ay - ey) / h, (bx - ex) / h, (by - ey) / h
    local det = j11 * j22 - j12 * j21
    if abs(det) < 1e-6 then break end
    a = a - (j22 * ex - j12 * ey) / det
    b = b - (-j21 * ex + j11 * ey) / det
    b = math.min(math.max(b, rad(-30)), rad(88))
  end
  local ex, ey = err(a, b)
  if ex and ex * ex + ey * ey < 400 then return a, b end
  local best, ba, bb = math.huge, nil, nil
  for i = -18, 17 do
    for j = -6, 17 do
      local x1, y1 = err(i * pi / 18, j * pi / 36)
      if x1 then
        local e = x1 * x1 + y1 * y1
        if e < best then best, ba, bb = e, i * pi / 18, j * pi / 36 end
      end
    end
  end
  return ba, bb
end

local function fromCamera(r, px, py, to)
  if not (C_Navigation and C_Navigation.GetFrame) then return end
  local tx, ty = ns.anchor(r.g.cont)
  if not tx then return end
  local d = sqrt((tx - px) ^ 2 + (ty - py) ^ 2)
  if d < 5 then return end
  local turn = atan2(ty - py, tx - px) - to
  local nav = C_Navigation.GetFrame()
  if not nav or not C_Navigation.HasValidScreenPosition() then return end
  local us = UIParent:GetEffectiveScale()
  local nx, ny = nav:GetCenter()
  if not nx then return end
  local ns_ = nav:GetEffectiveScale() / us
  local wx, wy = WorldFrame:GetCenter()
  local ws = WorldFrame:GetEffectiveScale() / us
  local W = WorldFrame:GetWidth() * ws
  local xs, ys = nx * ns_ - wx * ws, ny * ns_ - wy * ws
  if C_Navigation.WasClampedToScreen() then
    psi = atan2(xs, ys) + turn
    return true
  end
  local hfov = rad(tonumber(GetCVar("cameraFov")) or 90)
  local F = (W / 2) / tan(hfov / 2)
  local zoom = GetCameraZoom and GetCameraZoom() or 15
  local a, b = solve(d, xs, ys, zoom, F)
  if not a then return end
  ga, gb = a, b
  psi, phi = a + turn, b
  return true
end

local function fromFacing(to)
  local face = GetPlayerFacing()
  if not face or issecretvalue(face) then return end
  psi = -(to - face)
  phi = pi / 2
  return true
end

local function build()
  f = CreateFrame("Frame", "ZugZugGoArrow", UIParent)
  f:SetSize(120, 120)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function() f:StopMovingOrSizing() save() end)
  f:SetClampedToScreen(true)
  f:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and (IsControlKeyDown() or IsMetaKeyDown()) then ns.stop() end
  end)
  f:SetScript("OnEnter", function()
    GameTooltip:SetOwner(f, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("ZugZugGo")
    GameTooltip:AddLine(L["Drag to move. Ctrl-right-click (Cmd on a Mac) drops the route."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tex = f:CreateTexture(nil, "ARTWORK")
  tex:SetTexture(ns.MEDIA .. "arrow-solid", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  tex:SetSize(80, 80)
  tex:SetPoint("TOP")
  top[1] = tex
  local function piece(name, level)
    local t = f:CreateTexture(nil, "ARTWORK", nil, level)
    t:SetTexture(ns.MEDIA .. name, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    t:SetAllPoints(tex)
    top[#top + 1] = t
    return t
  end
  half = piece("arrow-left", 1)
  for i = 1, 4 do bevels[i] = piece("arrow-bevel" .. i, 2) end
  piece("arrow-rim", 3):SetVertexColor(ns.FILL[1] * 0.1, ns.FILL[2] * 0.1, ns.FILL[3] * 0.1)
  shade = f:CreateTexture(nil, "BACKGROUND")
  shade:SetTexture(ns.MEDIA .. "arrow-shadow", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  shade:SetSize(84, 84)
  shade:SetVertexColor(0, 0, 0, 0.45)
  for i = SIDES, 1, -1 do
    local t = f:CreateTexture(nil, "BORDER", nil, SIDES - i - 8 + 1)
    t:SetTexture(ns.MEDIA .. "arrow-solid", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    t:SetSize(80, 80)
    local k = i == SIDES and 0.12 or 0.42 - 0.12 * i / SIDES
    t:SetVertexColor(ns.FILL[1] * k, ns.FILL[2] * k, ns.FILL[3] * k)
    sides[i] = t
  end
  text = CreateFrame("Frame", nil, f)
  text:SetSize(1, 1)
  text:SetPoint("TOP", tex, "BOTTOM", 0, 2)
  dist = text:CreateFontString(nil, "OVERLAY")
  dist:SetFont("Fonts\\FRIZQT__.TTF", 15, "OUTLINE")
  dist:SetPoint("TOP")
  info = text:CreateFontString(nil, "OVERLAY")
  info:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
  info:SetPoint("TOP", dist, "BOTTOM", 0, -2)
  info:SetTextColor(0.85, 0.85, 0.85)
  place()
  local acc = 0
  local live = true
  local function seen(on)
    if on == live then return end
    live = on
    f:SetAlpha(on and 1 or 0)
    f:EnableMouse(on)
    if not on and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
  end
  f:SetScript("OnUpdate", function(_, e)
    acc = acc + e
    if acc < 0.02 then return end
    e, acc = acc, 0
    local r = ns.route()
    if not r then f:Hide() return end
    if IsInInstance() then return seen(false) end
    local px, py = ns.playerWorld(r.g)
    if not px then return seen(false) end
    seen(true)
    local to = bearing(r, px, py, e)
    local ok = ns.char.mode ~= "char" and fromCamera(r, px, py, to) or fromFacing(to)
    if ok then
      if not shown then shown = psi end
      local d = (psi - shown + pi) % (2 * pi) - pi
      shown = shown + (abs(d) > 1.5 and d or d * 0.35)
      local want = ns.char.mode ~= "char" and math.min(math.max(phi, 0), pi / 2) or pi / 2
      tilt = tilt + (want - tilt) * 0.08
      lay(shown, tilt)
      show(true)
    else
      show(false)
    end
    local left = ns.remaining(px, py)
    dist:SetText(ns.yards(left))
    local st = ns.stops()
    local head = st[1] and (st[1].title or #st > 1) and ns.stopLabel(st[1]) .. (#st > 1 and format(" (+%d)", #st - 1) or "") .. "  ·  " or ""
    local h, far = ns.dropAhead(px, py)
    if h then head = format(far > 3 and L["Down %d yd in %s"] or L["Down %d yd here"], math.max(h, 1), ns.yards(far)) .. "  ·  " end
    info:SetText(head .. ns.clock(left / pace() + (r.afterSec or 0)))
  end)
  f:Hide()
end

local QUIPS = {
  "Hold on, the map is upside down.",
  "Measuring the road with a piece of string...",
  "Who took the good compass?",
  "Asking a kodo for directions.",
  "Time is money, friend. Almost done.",
  "Oiling the cogs of the route machine.",
  "The intern is counting the steps again.",
  "Shortcut found. Shortcut exploded. Looking again.",
  "Bribing the cartographers' guild...",
  "Zug zug. Work work.",
  "Checking for cliffs. You are welcome.",
  "Nine out of ten goblins would walk this way.",
  "Rounding up the corners. Corners are expensive.",
  "Somebody sat on the blueprint.",
  "Drawing the line with the good crayon.",
  "Checking if the bridge is still there.",
  "Two goblins, three opinions, one route.",
  "Arguing with the zeppelin timetable...",
  "Do not touch that lever. Not that one either.",
  "Paying the troll at the bridge. Again.",
  "Calculating... carry the one... drop the wrench.",
  "The route is in here somewhere.",
  "Satisfaction guaranteed. Refunds not.",
  "Avoiding the murlocs. Mostly.",
  "Sharpening the pencil with an axe.",
  "Left at the big rock. No, the other big rock.",
  "Winding up the gyrocompass...",
  "Good routes take time. Cheap ones too.",
}
local spin, job, since, quip, said, saidAt

local function say()
  local k
  repeat k = math.random(#QUIPS) until k ~= said
  said, saidAt = k, GetTime()
  quip:SetText(L[QUIPS[k]])
end
local watch = CreateFrame("Frame")
watch:Hide()
watch:SetScript("OnUpdate", function(self)
  if not job or coroutine.status(job) == "dead" then
    job = nil
    if spin then spin:Hide() end
    return self:Hide()
  end
  if spin and spin:IsShown() then
    if GetTime() - saidAt > 2.5 then say() end
    return
  end
  if GetTime() - since < 0.3 or IsInInstance() then return end
  if not f then build() end
  if not spin then
    spin = CreateFrame("Frame", nil, UIParent, "SpinnerWithShadowTemplate")
    quip = spin:CreateFontString(nil, "OVERLAY")
    quip:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    quip:SetTextColor(1, 0.93, 0.55)
    quip:SetWidth(280)
    quip:SetPoint("TOP", spin, "BOTTOM", 0, -6)
  end
  spin:ClearAllPoints()
  say()
  quip:SetShown(not (ns.db.opt.arrow and f:IsShown() and f:GetAlpha() > 0))
  if not ns.db.opt.arrow then
    spin:SetSize(48, 48)
    spin:SetPoint("CENTER", UIParent, "CENTER")
  elseif f:IsShown() and f:GetAlpha() > 0 then
    spin:SetSize(22, 22)
    spin:SetPoint("CENTER", tex, "TOPRIGHT", 6, -6)
  else
    spin:SetSize(48, 48)
    spin:SetPoint("CENTER", tex, "CENTER")
  end
  spin:Show()
end)

function ns.busy(fn, label)
  job, since = ns.run(fn, label), GetTime()
  watch:Show()
  return job
end

function ns.showArrow(on)
  if not f then build() end
  if on ~= nil then asked = on end
  if asked and ns.db.opt.arrow then f:Show() else f:Hide() end
  if spin then spin:Hide() end
end

function ns.sizeArrow()
  if f then place() end
end

function ns.resetArrow()
  if not f then build() end
  ns.db.arrow = nil
  place()
end

function ns.arrowInfo()
  return format("psi %.0f phi %.0f", math.deg(psi), math.deg(phi))
end
