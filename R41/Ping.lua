-- R41 公會助手：標示按鈕面板（測試中，預設關閉）
-- 不用按住快捷鍵轉輪盤，點一下按鈕就對「目前目標」送出遊戲內建的標示。
--
-- 做法：每顆按鈕是遊戲的安全動作按鈕（SecureActionButtonTemplate），
-- 點下去等於你自己按了一個巨集「/ping [@target,exists] 數字」。
-- 標示只會在你親手點按鈕時送出，插件不會自己送，也不碰受保護的 C_Ping 函式。
-- 數字代表種類，和遊戲語言無關：1 攻擊、2 警告、3 我過去、4 協助。
-- 指令名稱用遊戲自己的 SLASH_PING1（中文客戶端可能不是 /ping）。
local ADDON_NAME, ns = ...
local R41 = (ns and ns.R41) or _G.R41

local GOLD = "|cfff2b632"
local GREY = "|cffaaaaaa"

R41.PING_TYPES = {
  { key = "attack",  num = 1, name = "攻擊",   color = { 1.0, 0.35, 0.3 },  tip = "標示目標：打這隻" },
  { key = "warning", num = 2, name = "警告",   color = { 1.0, 0.75, 0.2 },  tip = "標示目標：小心這隻" },
  { key = "onmyway", num = 3, name = "我過去", color = { 0.4, 0.75, 1.0 },  tip = "標示目標：我正在過去" },
  { key = "assist",  num = 4, name = "協助",   color = { 0.4, 1.0, 0.45 },  tip = "標示目標：需要幫忙" },
}

local BTN_W, BTN_H, GAP = 64, 26, 4

local bar            -- 面板（含安全按鈕，戰鬥中不能顯示、隱藏或移動）
local pendingApply = false

local function pingSlash()
  local s = _G.SLASH_PING1
  if type(s) == "string" and s:sub(1, 1) == "/" then return s end
  return "/ping"
end

-- 給測試用：產生某種標示的巨集文字
function R41.PingMacro(num)
  return pingSlash() .. " [@target,exists] " .. num
end

local function pdb()
  local db = R41.db
  if not db then return nil end
  db.ping = db.ping or {}
  local p = db.ping
  if p.on == nil then p.on = false end        -- 預設關
  if p.locked == nil then p.locked = false end
  if p.vertical == nil then p.vertical = false end
  return p
end

local function inCombat()
  return InCombatLockdown and InCombatLockdown()
end

local function layout()
  local p = pdb()
  local n = #R41.PING_TYPES
  for i, b in ipairs(bar.buttons) do
    b:ClearAllPoints()
    if p.vertical then
      b:SetPoint("TOP", bar, "TOP", 0, -14 - (i - 1) * (BTN_H + GAP))
    else
      b:SetPoint("TOPLEFT", bar, "TOPLEFT", 6 + (i - 1) * (BTN_W + GAP), -14)
    end
  end
  if p.vertical then
    bar:SetSize(BTN_W + 12, 18 + n * (BTN_H + GAP))
  else
    bar:SetSize(12 + n * BTN_W + (n - 1) * GAP, BTN_H + 20)
  end
  bar:ClearAllPoints()
  if p.point then
    bar:SetPoint(p.point, UIParent, p.rel or p.point, p.x or 0, p.y or 0)
  else
    bar:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
  end
  bar.title:SetText(p.locked and "" or (GOLD .. "R41 標示|r " .. GREY .. "拖這裡移動|r"))
  bar.bg:SetShown(not p.locked)
end

-- 套用開關、位置（戰鬥中先記著，脫戰再做）
function R41.ApplyPingBar()
  if not bar then return end
  if inCombat() then
    pendingApply = true
    return false
  end
  pendingApply = false
  local p = pdb()
  layout()
  bar:SetShown(p.on)
  return true
end

function R41.SetPingBar(on)
  local p = pdb(); if not p then return end
  p.on = on and true or false
  if R41.ApplyPingBar() == false then
    R41.Print("戰鬥中不能開關標示面板，脫戰後會自動" .. (p.on and "打開" or "關掉") .. "。")
  else
    R41.Print("標示面板：" .. (p.on and "開（點按鈕對目前目標標示）" or "關"))
  end
end

function R41.TogglePingBar()
  local p = pdb(); if not p then return end
  R41.SetPingBar(not p.on)
end

function R41.SetPingLock(locked)
  local p = pdb(); if not p then return end
  p.locked = locked and true or false
  if R41.ApplyPingBar() == false then
    R41.Print("戰鬥中不能調整標示面板，脫戰後會套用。")
  else
    R41.Print("標示面板：" .. (p.locked and "已鎖定" or "已解鎖，可以拖曳標題列移動"))
  end
end

function R41.SetPingVertical(v)
  local p = pdb(); if not p then return end
  p.vertical = v and true or false
  R41.ApplyPingBar()
end

function R41.ResetPingBar()
  local p = pdb(); if not p then return end
  p.point, p.rel, p.x, p.y = nil, nil, nil, nil
  if R41.ApplyPingBar() == false then R41.Print("脫戰後會把標示面板放回畫面中間。") end
end

local function createBar()
  if bar then return end
  if inCombat() then pendingApply = true; return end   -- 戰鬥中不建立安全按鈕，脫戰再建
  bar = CreateFrame("Frame", "R41PingBar", UIParent)
  bar:SetFrameStrata("MEDIUM")
  bar:SetClampedToScreen(true)
  bar:SetMovable(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.45)
  bar.bg = bg
  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  title:SetPoint("TOPLEFT", 6, -2)
  bar.title = title
  bar:SetScript("OnDragStart", function(self)
    local p = pdb()
    if p.locked or inCombat() then return end
    self:StartMoving()
  end)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint(1)
    local p = pdb()
    p.point, p.rel, p.x, p.y = point, rel, x, y
  end)

  bar.buttons = {}
  for i, t in ipairs(R41.PING_TYPES) do
    local b = CreateFrame("Button", "R41PingButton" .. i, bar, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    b:SetSize(BTN_W, BTN_H)
    b:SetText(t.name)
    local fs = b:GetFontString()
    if fs then fs:SetTextColor(t.color[1], t.color[2], t.color[3]) end
    -- 新版客戶端依「按下就施放」設定決定在按下或放開時觸發，兩個都要註冊
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", R41.PingMacro(t.num))
    -- 只在你點完之後看一下有沒有目標，沒有就提醒（不影響標示本身）
    b:HookScript("OnClick", function(_, _, down)
      if down then return end
      if not UnitExists("target") then
        R41.Print("先選一個目標再按「" .. t.name .. "」。")
      end
    end)
    b:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(t.name, t.color[1], t.color[2], t.color[3])
      GameTooltip:AddLine(t.tip, 1, 1, 1)
      GameTooltip:AddLine("要先選目標。/r41 ping 開關面板", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    bar.buttons[i] = b
  end
  bar:Hide()
end

do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
      createBar()
      R41.ApplyPingBar()
    elseif event == "PLAYER_REGEN_ENABLED" and pendingApply then
      if not bar then createBar() end
      if R41.ApplyPingBar() then R41.Print("已套用標示面板的設定。") end
    end
  end)
end

-- /r41 ping ...
function R41.PingCommand(arg)
  arg = arg or ""
  if arg == "" then
    R41.TogglePingBar()
  elseif arg == "lock" or arg == "鎖定" then
    R41.SetPingLock(true)
  elseif arg == "unlock" or arg == "解鎖" then
    R41.SetPingLock(false)
  elseif arg == "v" or arg == "直" then
    R41.SetPingVertical(true)
  elseif arg == "h" or arg == "橫" then
    R41.SetPingVertical(false)
  elseif arg == "reset" or arg == "重設" then
    R41.ResetPingBar()
  else
    R41.Print("/r41 ping 開關標示面板 · ping lock 鎖定 · ping unlock 解鎖 · ping v 直排 · ping h 橫排 · ping reset 放回中間")
  end
end
