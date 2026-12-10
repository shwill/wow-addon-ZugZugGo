local _, ns = ...

local abs = math.abs
local anchor, spot, done, gone, auto, pending, conts, doors
local quiet = math.huge
local me = {}

local function find(key)
  for _, s in ipairs(ns.stops()) do if s[key] then return s end end
end

local function close(a, b)
  return a[3] == b[3] and (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 < 900
end

local function away(s)
  local x, y, c = ns.here()
  return not x or c ~= s[3] or (x - s[1]) ^ 2 + (y - s[2]) ^ 2 > 10000
end

local function lead(s, all)
  local list, rest = {}, {}
  for _, o in ipairs(ns.stops()) do
    if o.corpse then list[#list + 1] = o elseif not all and not o.quest and not o.pin then rest[#rest + 1] = o end
  end
  list[#list + 1] = s
  for _, o in ipairs(rest) do list[#list + 1] = o end
  ns.setStops(list)
end

local function without(s)
  local list = {}
  for _, o in ipairs(ns.stops()) do if o ~= s then list[#list + 1] = o end end
  ns.setStops(list)
end

local function pinStop()
  local d = C_Map.HasUserWaypoint() and ns.pinDest()
  if d then d.pin = true end
  return d or nil
end

local function aim()
  if C_SuperTrack.IsSuperTrackingUserWaypoint() then
    anchor = C_Map.HasUserWaypoint() and ns.pinDest() or nil
  else
    anchor = spot
  end
end

function ns.anchor(cont)
  if anchor and anchor[3] == cont then return anchor[1], anchor[2] end
end

function ns.dropPin()
  if C_Map.HasUserWaypoint() then C_Map.ClearUserWaypoint() end
end

local function door(id)
  local tag = C_QuestLog.GetQuestTagInfo(id)
  if not tag or tag.tagID ~= 81 and tag.tagID ~= 62 then return end
  if not doors then
    doors = {}
    for area, d in pairs(ZugZugGoDungeons or {}) do
      local name = C_Map.GetAreaInfo(area)
      if name then doors[name] = d end
    end
  end
  local head
  for i = 1, C_QuestLog.GetNumQuestLogEntries() do
    local q = C_QuestLog.GetInfo(i)
    if q and q.isHeader then
      head = q.title
    elseif q and q.questID == id then
      local d = head and doors[head]
      return d and { d[1], d[2], d[3], door = true } or nil
    end
  end
end

local function questSpot(id)
  if not conts then
    conts = {}
    local seen = {}
    for _, g in pairs(ns.graphs) do
      if not seen[g.cont] then seen[g.cont] = true conts[#conts + 1] = g.cont end
    end
  end
  for _, c in ipairs(conts) do
    for _, q in ipairs(C_QuestLog.GetQuestsOnMap(c) or {}) do
      if q.questID == id and q.x and not issecretvalue(q.x) then
        local d = ns.pointDest(c, q.x, q.y)
        if d then return d end
      end
    end
  end
  return door(id)
end

local function sync(click, idle)
  local id = C_SuperTrack.IsSuperTrackingQuest() and C_SuperTrack.GetSuperTrackedQuestID() or 0
  local d = id ~= 0 and questSpot(id) or nil
  spot = d and not d.door and d or nil
  aim()
  local cur = find("quest")
  if d then
    if cur and cur.quest == id and close(cur, d) then return end
    local free = idle and not ns.route() and not ns.stops()[1]
    if not (click or free or cur and cur.quest == id or done and done.id == id and not close(done, d)) then return end
    d.quest, d.title, d.from = id, C_QuestLog.GetTitleForQuestID(id), "quest"
    lead(d)
  elseif click then
    local pin = C_SuperTrack.IsSuperTrackingUserWaypoint() and not find("pin") and pinStop() or nil
    if cur or pin then lead(pin or find("pin")) end
  end
end

local function stale(wp)
  local o = ns.char.own
  if not o then return end
  ns.char.own = nil
  if wp.uiMapID == o.m and abs(wp.position.x - o.u) < 1e-3 and abs(wp.position.y - o.v) < 1e-3 then
    C_Map.ClearUserWaypoint()
    return true
  end
end

ns.on("USER_WAYPOINT_UPDATED", function()
  local wp = C_Map.GetUserWaypoint()
  if wp then
    if stale(wp) then return end
    local seen = ns.char.pin
    if not (seen and seen[1] == wp.uiMapID and abs(seen[2] - wp.position.x) < 1e-5 and abs(seen[3] - wp.position.y) < 1e-5) then
      ns.char.pin = { wp.uiMapID, wp.position.x, wp.position.y }
      local d = pinStop()
      if d and gone and close(gone, d) and not away(gone) then return aim() end
      gone = nil
      if d then
        local n = 0
        for _, o in ipairs(ns.stops()) do
          if not o.pin and not o.corpse then n = n + 1 end
        end
        lead(d, true)
        if n > 0 then ns.print(format(ns.L["New map pin: it replaces the waypoint chain (%d dropped)."], n)) end
      else
        if find("pin") then without(find("pin")) end
        ns.print(ns.L["This pin is outside the zones ZugZugGo knows."])
      end
    end
  else
    ns.char.pin = nil
    local s, r = find("pin"), ns.route()
    if s and r and r.dest == s and r.px and (r.px - s[1]) ^ 2 + (r.py - s[2]) ^ 2 < 1600 then
      ns.arrived(s)
    elseif s then
      without(s)
    end
  end
  aim()
end)

local press

local function onCanvas(f)
  local canvas = WorldMapFrame:GetCanvas()
  for _ = 1, 8 do
    if not f then return end
    if f == canvas then return true end
    f = f:GetParent()
  end
end

ns.on("GLOBAL_MOUSE_DOWN", function(button)
  press = nil
  if button ~= "LeftButton" or not IsControlKeyDown() or not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
  local f = GetMouseFoci()[1]
  if not f or f == WorldMapFrame.ScrollContainer or not onCanvas(f) then return end
  if f.pinTemplate == "WaypointLocationPinTemplate" or f:HasScript("OnClick") and f:GetScript("OnClick") then return end
  local wp = C_Map.GetUserWaypoint()
  local x, y = GetCursorPosition()
  press = { x, y, wp and wp.uiMapID, wp and wp.position.x, wp and wp.position.y }
end)

ns.on("GLOBAL_MOUSE_UP", function(button)
  local p = press
  press = nil
  if not p or button ~= "LeftButton" or not WorldMapFrame:IsShown() then return end
  local x, y = GetCursorPosition()
  if abs(x - p[1]) > 4 or abs(y - p[2]) > 4 then return end
  local sc = WorldMapFrame.ScrollContainer
  local u, v = sc:NormalizeUIPosition(sc:GetCursorPosition())
  local m = WorldMapFrame:GetMapID()
  C_Timer.After(0.05, function()
    local wp = C_Map.GetUserWaypoint()
    if (wp and wp.uiMapID) ~= p[3] or wp and (wp.position.x ~= p[4] or wp.position.y ~= p[5]) then return end
    if not m or not C_Map.CanSetUserWaypointOnMap(m) then return end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(m, u, v))
    PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK)
  end)
end)

ns.on("SUPER_TRACKING_CHANGED", function()
  C_Timer.After(0, function()
    local id = C_SuperTrack.GetSuperTrackedQuestID()
    local live = GetTime() > quiet
    local own = auto and auto[1] == id and GetTime() - auto[2] < 1
    if done and away(done) then done = nil end
    local click = live and not own and not (done and done.id == id)
    local ev = ns.char.track or {}
    ns.char.track = ev
    ev[#ev + 1] = { at = time(), id = id, click = click or nil, done = done and done.id or nil, stop = find("quest") and true or nil }
    while #ev > 30 do table.remove(ev, 1) end
    if click and id and id ~= 0 then done = nil end
    sync(click, live and own)
  end)
end)

ns.on("QUEST_ACCEPTED", function(id)
  auto = { id, GetTime() }
end)

ns.on("QUEST_LOG_UPDATE", function()
  if pending or not (done or find("quest")) then return end
  pending = true
  C_Timer.After(1, function()
    pending = nil
    sync(false)
  end)
end)

ns.on("PLAYER_ENTERING_WORLD", function()
  quiet = GetTime() + 3
  C_Timer.After(3, function() sync(false) end)
end)

ns.on("PLAYER_LOGIN", function()
  local wp = C_Map.GetUserWaypoint()
  if wp then stale(wp) end
  ns.char.own = nil
  ZugZugGo.RegisterCallback(me, "StopRemoved", function(_, s, reached)
    if s.quest then done = reached and { s[1], s[2], s[3], id = s.quest } or nil end
    if s.pin and reached then gone = { s[1], s[2], s[3] } end
  end)
end)
