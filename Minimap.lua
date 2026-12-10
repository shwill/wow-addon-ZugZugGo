local _, ns = ...

local layer, paint
local last = 0
local sin, cos, sqrt = math.sin, math.cos, math.sqrt

local function clipSquare(x1, y1, x2, y2, hw, hh)
  local t0, t1 = 0, 1
  local dx, dy = x2 - x1, y2 - y1
  for _, e in ipairs({ { -dx, x1 + hw }, { dx, hw - x1 }, { -dy, y1 + hh }, { dy, hh - y1 } }) do
    local p, q = e[1], e[2]
    if p == 0 then
      if q < 0 then return end
    else
      local r = q / p
      if p < 0 then
        if r > t1 then return end
        if r > t0 then t0 = r end
      else
        if r < t0 then return end
        if r < t1 then t1 = r end
      end
    end
  end
  return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

local function clipCircle(x1, y1, x2, y2, R)
  local dx, dy = x2 - x1, y2 - y1
  local a = dx * dx + dy * dy
  if a == 0 then return end
  local b = 2 * (x1 * dx + y1 * dy)
  local c = x1 * x1 + y1 * y1 - R * R
  local disc = b * b - 4 * a * c
  if disc <= 0 then return end
  local s = sqrt(disc)
  local t0, t1 = math.max(0, (-b - s) / (2 * a)), math.min(1, (-b + s) / (2 * a))
  if t0 >= t1 then return end
  return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

local was = {}

local function clear()
  was.pts = nil
  paint:begin()
  paint:finish()
end

local function draw()
  if not ns.db.opt.minimap then
    if paint.nl > 0 or paint.nd > 0 then clear() end
    return
  end
  local r = ns.route()
  if not r or IsInInstance() or ns.char.origin then return clear() end
  local px, py = ns.playerWorld(r.g)
  if not px then return clear() end
  local w, h = Minimap:GetSize()
  local view = C_Minimap.GetViewRadius()
  local scale = (w / 2) / view
  local rot = GetCVar("rotateMinimap") == "1" and GetPlayerFacing()
  if rot and issecretvalue(rot) then rot = nil end
  if was.pts == r.pts and was.i == r.i and was.rev == r.rev and was.px == px and was.py == py
    and was.w == w and was.h == h and was.view == view and was.rot == rot then return end
  was.pts, was.i, was.rev, was.px, was.py, was.w, was.h, was.view, was.rot = r.pts, r.i, r.rev, px, py, w, h, view, rot
  paint:begin()
  local cs, sn = 1, 0
  if rot then cs, sn = cos(rot), sin(rot) end
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local function at(x, y)
    local sx, sy = -(y - py) * scale, (x - px) * scale
    return sx * cs + sy * sn, -sx * sn + sy * cs
  end
  local list = ns.ahead(r, px, py, view * 1.5 + 60, true)
  local ax, ay = 0, 0
  for k = 2, #list do
    local bx, by = at(list[k][1], list[k][2])
    local x1, y1, x2, y2
    if square then x1, y1, x2, y2 = clipSquare(ax, ay, bx, by, w / 2 - 2, h / 2 - 2)
    else x1, y1, x2, y2 = clipCircle(ax, ay, bx, by, w / 2 - 2) end
    if x1 then paint:line(x1, y1, x2, y2, 2) elseif k > 2 then break end
    ax, ay = bx, by
  end
  local inside = square and math.abs(ax) < w / 2 - 4 and math.abs(ay) < h / 2 - 4 or (not square and ax * ax + ay * ay < (w / 2 - 4) ^ 2)
  if inside then paint:dot(ax, ay, 9) end
  paint:finish()
end

function ns.redrawMinimap()
  if paint then draw() end
end

ns.on("PLAYER_LOGIN", function()
  layer = CreateFrame("Frame", nil, Minimap)
  layer:SetAllPoints()
  layer:SetFrameLevel(Minimap:GetFrameLevel() + 5)
  paint = ns.painter(layer, "CENTER")
  layer:SetScript("OnUpdate", function(_, e)
    last = last + e
    if last < 0.05 then return end
    last = 0
    if ns.route() then draw() elseif paint.nl > 0 or paint.nd > 0 then clear() end
  end)
end)
