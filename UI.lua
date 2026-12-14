local _, ns = ...
local L = ns.L

local W, H, ROW = 380, 484, 34
local win, edit, status, child, count, empty
local rows = {}

local function inset(parent)
  local b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  b:SetBackdropColor(0, 0, 0, 0.55)
  b:SetBackdropBorderColor(0.35, 0.29, 0.2, 1)
  return b
end

local function label(parent, text)
  local t = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  t:SetText(text)
  return t
end

local function button(parent, text, w, fn)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  b:SetBackdropColor(0.16, 0.14, 0.11, 1)
  b:SetBackdropBorderColor(0.6, 0.5, 0.32, 1)
  local t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  t:SetPoint("CENTER")
  t:SetText(text)
  b:SetSize(math.max(w, t:GetStringWidth() + 20), 22)
  b:SetScript("OnEnter", function()
    b:SetBackdropBorderColor(1, 0.82, 0, 1)
    t:SetTextColor(1, 0.82, 0)
  end)
  b:SetScript("OnLeave", function()
    b:SetBackdropBorderColor(0.6, 0.5, 0.32, 1)
    t:SetTextColor(1, 1, 1)
  end)
  b:SetScript("OnClick", fn)
  return b
end

function ns.panel(name, w, sub, close)
  local p = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  p:SetBackdropColor(0.05, 0.045, 0.04, 0.94)
  p:SetBackdropBorderColor(0.6, 0.5, 0.32, 1)
  p:SetWidth(w)
  p:SetClampedToScreen(true)
  p:SetMovable(true)
  p:EnableMouse(true)
  p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart", p.StartMoving)
  p:SetScript("OnDragStop", p.StopMovingOrSizing)
  local head = p:CreateTexture(nil, "BORDER")
  head:SetPoint("TOPLEFT", 1, -1)
  head:SetPoint("TOPRIGHT", -1, -1)
  head:SetHeight(36)
  head:SetColorTexture(1, 0.82, 0, 0.12)
  local line = p:CreateTexture(nil, "ARTWORK")
  line:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
  line:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT")
  line:SetHeight(1)
  line:SetColorTexture(0.6, 0.5, 0.32, 1)
  local logo = p:CreateTexture(nil, "OVERLAY")
  logo:SetTexture("Interface\\AddOns\\ZugZugGo\\Media\\arrow")
  logo:SetVertexColor(1, 0.82, 0)
  logo:SetSize(22, 22)
  logo:SetPoint("TOPLEFT", 14, -8)
  local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  title:SetText("ZugZugGo")
  local s = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  s:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
  s:SetText(sub)
  s:SetAlpha(0.7)
  local x = CreateFrame("Button", nil, p, "UIPanelCloseButton")
  x:SetPoint("TOPRIGHT", 0, -1)
  x:SetScript("OnClick", close)
  return p
end

local function row(k)
  local r = CreateFrame("Frame", nil, child)
  r:SetSize(W - 58, ROW)
  r:SetPoint("TOPLEFT", 0, -(k - 1) * ROW)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 0.82, 0, 0.1)
  r.bar = r:CreateTexture(nil, "BORDER")
  r.bar:SetPoint("TOPLEFT")
  r.bar:SetPoint("BOTTOMLEFT")
  r.bar:SetWidth(2)
  r.bar:SetColorTexture(1, 0.82, 0, 1)
  r.num = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.num:SetPoint("LEFT", 2, 0)
  r.num:SetWidth(20)
  r.num:SetJustifyH("RIGHT")
  r.del = button(r, "x", 22, function() ns.removeStop(r.stop) end)
  r.del:SetPoint("RIGHT", -2, 0)
  r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.title:SetPoint("TOPLEFT", 28, -4)
  r.title:SetWidth(W - 118)
  r.title:SetJustifyH("LEFT")
  r.title:SetWordWrap(false)
  r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -2)
  r.sub:SetWidth(W - 118)
  r.sub:SetJustifyH("LEFT")
  r.sub:SetWordWrap(false)
  rows[k] = r
  return r
end

local function refresh()
  if not win or not win:IsShown() then return end
  local st = ns.stops()
  for k, s in ipairs(st) do
    local r = rows[k] or row(k)
    local info = s.map and C_Map.GetMapInfo(s.map)
    r.stop = s
    r.num:SetText(k)
    r.title:SetText(ns.stopLabel(s))
    r.sub:SetText((info and info.name or "") .. (s.u and format("  %.1f, %.1f", s.u * 100, s.v * 100) or ""))
    r.bg:SetShown(k == 1)
    r.bar:SetShown(k == 1)
    if k == 1 then r.title:SetTextColor(1, 0.82, 0) else r.title:SetTextColor(1, 1, 1) end
    r:Show()
  end
  for k = #st + 1, #rows do rows[k]:Hide() end
  child:SetHeight(math.max(1, #st * ROW))
  empty:SetShown(#st == 0)
  count:SetText(#st == 1 and L["1 waypoint"] or format(L["%d waypoints"], #st))
end
ns.refreshUI = refresh

local function take(replace)
  local n, bad, left = ns.importWays(edit:GetText(), replace)
  edit:SetText(left)
  edit:ClearFocus()
  local text = "|cff7fd87f" .. format(L["%d taken"], n) .. "|r"
  if bad[1] then text = text .. "  |cffff6b5a" .. table.concat(bad, "; ") .. "|r" end
  status:SetText(text)
end

local function build()
  win = ns.panel("ZugZugGoStopsFrame", W, L["Waypoints"], function() win:Hide() end)
  win:SetHeight(H)
  win:SetFrameStrata("HIGH")
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.ui = { p, rp, x, y }
  end)
  local at = ns.db.ui
  if at then win:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else win:SetPoint("CENTER") end
  tinsert(UISpecialFrames, "ZugZugGoStopsFrame")

  local l1 = label(win, L["Paste /way lines"])
  l1:SetPoint("TOPLEFT", 14, -48)
  local box = inset(win)
  box:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 0, -4)
  box:SetSize(W - 26, 108)
  local es = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
  es:SetPoint("TOPLEFT", 6, -6)
  es:SetPoint("BOTTOMRIGHT", -26, 6)
  edit = CreateFrame("EditBox", nil, es)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetFontObject("ChatFontNormal")
  edit:SetWidth(W - 60)
  edit:SetMaxLetters(0)
  ScrollingEdit_SetCursorOffsets(edit, 0, 0)
  edit:SetScript("OnEscapePressed", edit.ClearFocus)
  edit:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
  edit:SetScript("OnTextChanged", function(self) ScrollingEdit_OnTextChanged(self, es) end)
  edit:SetScript("OnUpdate", function(self, e) ScrollingEdit_OnUpdate(self, e, es) end)
  es:SetScrollChild(edit)
  box:EnableMouse(true)
  box:SetScript("OnMouseDown", function() edit:SetFocus() end)
  es:EnableMouse(true)
  es:SetScript("OnMouseDown", function() edit:SetFocus() end)

  local add = button(win, L["Append"], 100, function() take(false) end)
  add:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
  local rep = button(win, L["Replace chain"], 120, function() take(true) end)
  rep:SetPoint("LEFT", add, "RIGHT", 6, 0)
  status = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  status:SetPoint("TOPLEFT", add, "BOTTOMLEFT", 0, -6)
  status:SetSize(W - 28, 36)
  status:SetJustifyH("LEFT")
  status:SetJustifyV("TOP")

  local l2 = label(win, L["Chain"])
  l2:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
  local clear = button(win, L["Delete all"], 110, function() ns.stop(true) end)
  clear:SetPoint("BOTTOMRIGHT", -12, 10)
  count = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  count:SetPoint("LEFT", win, "BOTTOMLEFT", 14, 21)
  local lb = inset(win)
  lb:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", 0, -4)
  lb:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 38)
  local ls = CreateFrame("ScrollFrame", nil, lb, "UIPanelScrollFrameTemplate")
  ls:SetPoint("TOPLEFT", 4, -4)
  ls:SetPoint("BOTTOMRIGHT", -26, 4)
  child = CreateFrame("Frame", nil, ls)
  child:SetSize(W - 58, 1)
  ls:SetScrollChild(child)
  empty = lb:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  empty:SetPoint("CENTER")
  empty:SetText(L["No waypoints. Paste /way lines above."])
  win:SetScript("OnShow", function()
    ns.showChain(true)
    refresh()
  end)
  win:SetScript("OnHide", function() ns.showChain(false) end)
  ns.showChain(true)
end

function ns.toggleUI()
  if not win then
    build()
    refresh()
  elseif win:IsShown() then
    win:Hide()
  else
    win:Show()
  end
end

local category

local function register()
  if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
  category = Settings.RegisterVerticalLayoutCategory("ZugZugGo")
  local function setting(key, kind, name, apply)
    local s = Settings.RegisterAddOnSetting(category, "ZugZugGo_" .. key, key, ns.db.opt, kind, name, ns.OPT[key])
    s:SetValueChangedCallback(apply)
    return s
  end
  local bool, num = Settings.VarType.Boolean, Settings.VarType.Number
  Settings.CreateCheckbox(category, setting("arrow", bool, L["Arrow"], function() ns.showArrow() end),
    L["The arrow on the screen with the distance and the time left."])
  local sizes = Settings.CreateSliderOptions(50, 150, 10)
  sizes:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return format("%d%%", v) end)
  Settings.CreateSlider(category, setting("size", num, L["Arrow size"], function() ns.sizeArrow() end), sizes,
    L["How large the arrow and its text are."])
  Settings.CreateCheckbox(category, setting("minimap", bool, L["Route on the minimap"], function() ns.redraw() end),
    L["The line of the route on the minimap."])
  Settings.CreateCheckbox(category, setting("map", bool, L["Route on the world map"], function() ns.redraw() end),
    L["The line of the route, its waypoints and their numbers on the world map."])
  Settings.CreateCheckbox(category, setting("click", bool, L["Ctrl-click on the minimap"], function() end),
    L["Ctrl-click a spot on the minimap (an ore vein, a herb) to be led there. An earlier destination stays and comes next."])
  Settings.CreateCheckbox(category, setting("drops", bool, L["Ways down ledges"], function()
    local r = ns.route()
    if r then ns.plan(true, r.dest, true) end
  end), L["Routes may lead down ledges and steep banks up to 12 yards high, where there is no way back up. The arrow says so before you get there."])
  Settings.RegisterAddOnCategory(category)
end

function ns.options()
  register()
  if category then Settings.OpenToCategory(category:GetID()) end
end

ns.on("PLAYER_LOGIN", register)
