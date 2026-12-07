local _, ns = ...
local L = ns.L

local W = 340
local win, lines, foot, step, since, ticker

local function paint()
  for k, t in ipairs(lines) do
    if k < step then
      t:SetTextColor(0.4, 0.8, 0.4)
    elseif k == step then
      t:SetTextColor(1, 0.82, 0)
    else
      t:SetTextColor(0.5, 0.5, 0.5)
    end
  end
  foot:SetShown(step > #lines)
  local h = 44
  for _, t in ipairs(lines) do h = h + t:GetStringHeight() + 8 end
  win:SetHeight(h + (foot:IsShown() and foot:GetStringHeight() + 8 or 0))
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
  win:SetBackdropColor(0, 0, 0, 0.8)
  win:SetBackdropBorderColor(0.35, 0.29, 0.2, 1)
  win:SetWidth(W)
  win:SetPoint("CENTER", 0, 200)
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText(L["ZugZugGo: your first route"])
  local x = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  x:SetPoint("TOPRIGHT", 2, 2)
  x:SetScript("OnClick", close)
  local key = GetBindingKey("TOGGLEWORLDMAP") or "M"
  local text = {
    format(L["1. Open the world map (%s) and Ctrl-click where you want to go."], key),
    L["2. Follow the arrow: it points to the next bend. The line on the map and the minimap shows the whole way."],
    L["3. Ctrl-right-click the arrow to end the route."],
  }
  lines = {}
  local above = title
  for k, s in ipairs(text) do
    local t = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
    t:SetWidth(W - 24)
    t:SetJustifyH("LEFT")
    t:SetText(s)
    lines[k], above = t, t
  end
  foot = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  foot:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
  foot:SetWidth(W - 24)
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
