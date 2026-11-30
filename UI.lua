local _, ns = ...
local L = ns.L

local W, H, ROW = 380, 470, 34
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
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  b:SetText(text)
  b:SetScript("OnClick", fn)
  return b
end

local function row(k)
  local r = CreateFrame("Frame", nil, child)
  r:SetSize(W - 58, ROW)
  r:SetPoint("TOPLEFT", 0, -(k - 1) * ROW)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 0.82, 0, 0.1)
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
  win = CreateFrame("Frame", "WayfinderStopsFrame", UIParent, "BasicFrameTemplateWithInset")
  win:SetSize(W, H)
  win:SetFrameStrata("HIGH")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.ui = { p, rp, x, y }
  end)
  local at = ns.db.ui
  if at then win:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else win:SetPoint("CENTER") end
  if win.TitleText then win.TitleText:SetText(L["Wayfinder: Waypoints"]) end
  tinsert(UISpecialFrames, "WayfinderStopsFrame")

  local l1 = label(win, L["Paste /way lines"])
  l1:SetPoint("TOPLEFT", 14, -34)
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
  win:SetScript("OnShow", refresh)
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
