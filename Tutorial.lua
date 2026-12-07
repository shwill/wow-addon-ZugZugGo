local _, ns = ...
local L = ns.L

local W, PAD, SLOT = 380, 14, 84
local GOLD = { 1, 0.82, 0 }
local win, rows, foot, step, since, ticker

local function cap(parent, text)
  local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  c:SetBackdropColor(0.16, 0.14, 0.11, 1)
  c:SetBackdropBorderColor(0.6, 0.5, 0.32, 1)
  local t = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  t:SetPoint("CENTER")
  t:SetText(text)
  c:SetSize(t:GetStringWidth() + 12, 20)
  return c
end

local function mouse(parent, atlas)
  local t = parent:CreateTexture(nil, "ARTWORK")
  local info = C_Texture.GetAtlasInfo(atlas)
  if info then
    t:SetAtlas(atlas)
    t:SetSize(34 * info.width / info.height, 34)
  else
    t:SetSize(1, 34)
  end
  return t
end

local function row(parent, k, text, art)
  local r = CreateFrame("Frame", nil, parent)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 0.82, 0, 0.1)
  r.bar = r:CreateTexture(nil, "BORDER")
  r.bar:SetPoint("TOPLEFT")
  r.bar:SetPoint("BOTTOMLEFT")
  r.bar:SetWidth(2)
  r.bar:SetColorTexture(1, 0.82, 0, 1)
  r.art = CreateFrame("Frame", nil, r)
  r.art:SetSize(SLOT, 36)
  r.art:SetPoint("LEFT", 6, 0)
  if art == "arrow" then
    local a = r.art:CreateTexture(nil, "ARTWORK")
    a:SetTexture("Interface\\AddOns\\ZugZugGo\\Media\\arrow")
    a:SetVertexColor(1, 0.82, 0)
    a:SetSize(34, 34)
    a:SetPoint("CENTER")
  else
    local c = cap(r.art, L["Ctrl"])
    local m = mouse(r.art, art)
    local w = c:GetWidth() + 6 + m:GetWidth()
    c:SetPoint("LEFT", (SLOT - w) / 2, 0)
    m:SetPoint("LEFT", c, "RIGHT", 6, 0)
  end
  r.num = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.num:SetPoint("TOPLEFT", SLOT + 14, -8)
  r.num:SetText(format(L["Step %d"], k))
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.text:SetPoint("TOPLEFT", r.num, "BOTTOMLEFT", 0, -3)
  r.text:SetWidth(W - 2 * PAD - SLOT - 44)
  r.text:SetJustifyH("LEFT")
  r.text:SetSpacing(2)
  r.text:SetText(text)
  r.check = r:CreateTexture(nil, "OVERLAY")
  r.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  r.check:SetSize(16, 16)
  r.check:SetPoint("RIGHT", -8, 0)
  return r
end

local function paint()
  local y = -46
  for k, r in ipairs(rows) do
    local now, done = k == step, k < step
    r.bg:SetShown(now)
    r.bar:SetShown(now)
    r.check:SetShown(done)
    r.art:SetAlpha((now or done) and 1 or 0.45)
    r.num:SetTextColor(GOLD[1], GOLD[2], GOLD[3], (now or done) and 1 or 0.5)
    r.text:SetTextColor(1, 1, 1, now and 1 or done and 0.75 or 0.5)
    local h = math.max(52, r.text:GetStringHeight() + 34)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", PAD, y)
    r:SetSize(W - 2 * PAD, h)
    y = y - h - 4
  end
  foot:SetShown(step > #rows)
  foot:ClearAllPoints()
  foot:SetPoint("TOPLEFT", PAD + 4, y - 4)
  win:SetHeight(-y + (foot:IsShown() and foot:GetStringHeight() + 18 or 8))
end

local function close()
  if ticker then ticker:Cancel() end
  ticker = nil
  win:Hide()
  ns.db.tutorial = true
end

local function watch()
  local r = ns.route()
  if step == 1 and r then
    step, since = 2, GetTime()
  elseif step == 2 and r and GetTime() - since > 8 then
    step = 3
  elseif (step == 2 or step == 3) and not r then
    step = 4
    ticker:Cancel()
    ticker = nil
    C_Timer.After(10, function() if step == 4 and win:IsShown() then close() end end)
  end
  paint()
end

local function build()
  win = CreateFrame("Frame", "ZugZugGoTutorial", UIParent, "BackdropTemplate")
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  win:SetBackdropColor(0.05, 0.045, 0.04, 0.94)
  win:SetBackdropBorderColor(0.6, 0.5, 0.32, 1)
  win:SetWidth(W)
  win:SetPoint("CENTER", 0, 200)
  win:SetFrameStrata("DIALOG")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  local head = win:CreateTexture(nil, "BORDER")
  head:SetPoint("TOPLEFT", 1, -1)
  head:SetPoint("TOPRIGHT", -1, -1)
  head:SetHeight(36)
  head:SetColorTexture(1, 0.82, 0, 0.12)
  local line = win:CreateTexture(nil, "ARTWORK")
  line:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
  line:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT")
  line:SetHeight(1)
  line:SetColorTexture(0.6, 0.5, 0.32, 1)
  local logo = win:CreateTexture(nil, "OVERLAY")
  logo:SetTexture("Interface\\AddOns\\ZugZugGo\\Media\\arrow")
  logo:SetVertexColor(1, 0.82, 0)
  logo:SetSize(22, 22)
  logo:SetPoint("TOPLEFT", PAD, -8)
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  title:SetText("ZugZugGo")
  local sub = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
  sub:SetText(L["Your first route"])
  sub:SetAlpha(0.7)
  local x = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  x:SetPoint("TOPRIGHT", 0, -1)
  x:SetScript("OnClick", close)
  local key = GetBindingKey("TOGGLEWORLDMAP") or "M"
  rows = {
    row(win, 1, format(L["Open the world map (%s) and Ctrl-click where you want to go."], key), "newplayertutorial-icon-mouse-leftbutton"),
    row(win, 2, L["Follow the arrow to the next bend. The line on the map and the minimap shows the whole way."], "arrow"),
    row(win, 3, L["Ctrl-right-click the arrow to end the route."], "newplayertutorial-icon-mouse-rightbutton"),
  }
  foot = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  foot:SetWidth(W - 2 * PAD - 8)
  foot:SetJustifyH("LEFT")
  foot:SetText(L["That is all. /zug help shows this again."])
end

function ns.tutorial()
  if not win then build() end
  step, since = ns.route() and 2 or 1, GetTime()
  win:Show()
  paint()
  if not ticker then ticker = C_Timer.NewTicker(0.5, watch) end
end

ns.on("PLAYER_LOGIN", function()
  if not ns.db.tutorial then C_Timer.After(3, function() if not ns.db.tutorial then ns.tutorial() end end) end
end)
