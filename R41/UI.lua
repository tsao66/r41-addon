-- R41 公會助手：介面
local ADDON_NAME, ns = ...
local R41 = (ns and ns.R41) or _G.R41

local ROW_H = 58
local W, H = 580, 470
local GOLD = "|cfff2b632"
local GREY = "|cffaaaaaa"
local GREEN = "|cff40ff40"
local RED = "|cffff6060"

---------------------------------------------------------------------------
-- 元件小工具
---------------------------------------------------------------------------
local function Button(parent, text, w, h)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 80, h or 22)
  b:SetText(text)
  return b
end

local function Label(parent, text, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  fs:SetText(text or "")
  fs:SetJustifyH("LEFT")
  return fs
end

local function Input(parent, w, maxLetters)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 22)
  e:SetAutoFocus(false)
  if maxLetters then e:SetMaxLetters(maxLetters) end
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return e
end

local function MultiInput(parent, w, h, maxLetters)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(w, h)
  local bg = holder:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.6)
  local border = holder:CreateTexture(nil, "BORDER")
  border:SetPoint("TOPLEFT", -1, 1)
  border:SetPoint("BOTTOMRIGHT", 1, -1)
  border:SetColorTexture(0.6, 0.5, 0.2, 0.6)
  local e = CreateFrame("EditBox", nil, holder)
  e:SetMultiLine(true)
  e:SetFontObject(ChatFontNormal)
  e:SetPoint("TOPLEFT", 6, -6)
  e:SetPoint("BOTTOMRIGHT", -6, 6)
  e:SetAutoFocus(false)
  if maxLetters then e:SetMaxLetters(maxLetters) end
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  holder:EnableMouse(true)
  holder:SetScript("OnMouseDown", function() e:SetFocus() end)
  holder.edit = e
  return holder
end

-- 可以選取複製的網址框
local function UrlBox(parent, w)
  local e = Input(parent, w)
  local url = "https://" .. R41.SITE
  e:SetText(url)
  e:SetCursorPosition(0)
  e:SetScript("OnTextChanged", function(self, user) if user then self:SetText(url); self:HighlightText() end end)
  e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  e:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  return e
end

local function Overlay(parent)
  local o = CreateFrame("Frame", nil, parent)
  o:SetAllPoints()
  o:SetFrameLevel(parent:GetFrameLevel() + 20)
  o:EnableMouse(true)
  local bg = o:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.04, 0.02, 0.97)
  o:Hide()
  return o
end

local function ClassColored(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c and c.colorStr then return "|c" .. c.colorStr .. name .. "|r" end
  return name
end

local function Whisper(name)
  if ChatFrame_SendTell then
    ChatFrame_SendTell(name)
  elseif ChatFrameUtil and ChatFrameUtil.SendTell then
    ChatFrameUtil.SendTell(name)
  elseif ChatFrame_OpenChat then
    ChatFrame_OpenChat("/w " .. name .. " ")
  end
end

local function Warn(ok, err)
  if not ok and err then R41.Print(RED .. err .. "|r") end
  return ok
end

---------------------------------------------------------------------------
-- 可捲動清單
---------------------------------------------------------------------------
local function CreateList(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(1, 1)
  sf:SetScrollChild(child)
  sf.child = child
  sf.rows = {}
  local empty = Label(sf, "", "GameFontDisable")
  empty:SetPoint("TOP", sf, "TOP", 0, -40)
  sf.empty = empty

  function sf:GetRow(i)
    local row = self.rows[i]
    if row then return row end
    row = CreateFrame("Frame", nil, child)
    row:SetHeight(ROW_H)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    row.bg = bg
    local text = Label(row, "", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", 8, -6)
    text:SetPoint("TOPRIGHT", -8, -6)
    text:SetJustifyV("TOP")
    text:SetWordWrap(true)
    text:SetMaxLines(2)
    row.text = text
    row.buttons = {}
    self.rows[i] = row
    return row
  end

  function sf:SetButtons(row, specs)
    for _, b in ipairs(row.buttons) do b:Hide() end
    local x = -6
    for k = #specs, 1, -1 do
      local s = specs[k]
      local b = row.buttons[k]
      if not b then b = Button(row, "", 56, 20); row.buttons[k] = b end
      b:SetText(s[1])
      b:SetWidth(s.w or 56)
      b:ClearAllPoints()
      b:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", x, 5)
      b:SetScript("OnClick", s[2])
      if s.disabled then b:Disable() else b:Enable() end
      b:Show()
      x = x - (s.w or 56) - 4
    end
  end

  function sf:Render(items, render, emptyText)
    local width = self:GetWidth()
    child:SetWidth(width)
    for i, item in ipairs(items) do
      local row = self:GetRow(i)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * (ROW_H + 2))
      row:SetWidth(width)
      if i % 2 == 0 then row.bg:SetColorTexture(1, 1, 1, 0.04) else row.bg:SetColorTexture(1, 0.8, 0.3, 0.06) end
      render(self, row, item)
      row:Show()
    end
    for i = #items + 1, #self.rows do self.rows[i]:Hide() end
    child:SetHeight(math.max(1, #items * (ROW_H + 2)))
    if #items == 0 then self.empty:SetText(emptyText or "目前沒有資料"); self.empty:Show() else self.empty:Hide() end
  end

  return sf
end

---------------------------------------------------------------------------
-- 主視窗
---------------------------------------------------------------------------
local main = CreateFrame("Frame", "R41MainFrame", UIParent, "BasicFrameTemplateWithInset")
main:SetSize(W, H)
main:SetPoint("CENTER")
main:SetMovable(true)
main:EnableMouse(true)
main:RegisterForDrag("LeftButton")
main:SetScript("OnDragStart", main.StartMoving)
main:SetScript("OnDragStop", main.StopMovingOrSizing)
main:SetFrameStrata("HIGH")
main:SetClampedToScreen(true)
main:Hide()
tinsert(UISpecialFrames, "R41MainFrame")
R41.main = main

local title = main.TitleText
if not title then
  title = main:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
end
title:SetText(GOLD .. "R41|r 公會助手 " .. GREY .. "v" .. R41.VERSION_LABEL .. "|r · 羅斯福路四段一號")

local body = CreateFrame("Frame", nil, main)
body:SetPoint("TOPLEFT", 12, -62)
body:SetPoint("BOTTOMRIGHT", -12, 12)

local panels, tabs = {}, {}
local current = "posts"

local function ShowPanel(key)
  current = key
  for k, p in pairs(panels) do if k == key then p:Show() else p:Hide() end end
  for k, t in pairs(tabs) do if k == key then t:LockHighlight() else t:UnlockHighlight() end end
  if panels[key] and panels[key].Refresh then panels[key]:Refresh() end
end
R41.ShowPanel = ShowPanel

local tabDefs = { { "posts", "需求互助" }, { "raids", "開團報名" }, { "info", "公會資訊" },
                  { "loot", "分裝規則" }, { "dkp", "DKP" } }
for i, d in ipairs(tabDefs) do
  local t = Button(main, d[2], 104, 24)
  t:SetPoint("TOPLEFT", 14 + (i - 1) * 108, -30)
  t:SetScript("OnClick", function() ShowPanel(d[1]) end)
  tabs[d[1]] = t
end

local function NewPanel(key)
  local p = CreateFrame("Frame", nil, body)
  p:SetAllPoints()
  p:Hide()
  panels[key] = p
  return p
end

---------------------------------------------------------------------------
-- 需求互助
---------------------------------------------------------------------------
do
  local p = NewPanel("posts")
  local filter = "全部"
  local filterBtns = {}
  local x = 0
  for _, c in ipairs({ "全部", unpack(R41.CATS) }) do
    local w = (c == "求幫忙做東西") and 104 or 64
    local b = Button(p, c, w, 22)
    b:SetPoint("TOPLEFT", x, 0)
    b:SetScript("OnClick", function() filter = c; p:Refresh() end)
    filterBtns[c] = b
    x = x + w + 4
  end
  local newBtn = Button(p, "發需求", 80, 22)
  newBtn:SetPoint("TOPRIGHT", 0, 0)

  local list = CreateList(p)
  list:SetPoint("TOPLEFT", 0, -30)
  list:SetPoint("BOTTOMRIGHT", -24, 0)

  -- 發文表單
  local form = Overlay(p)
  local ft = Label(form, GOLD .. "發一則需求|r", "GameFontNormalLarge")
  ft:SetPoint("TOPLEFT", 16, -14)
  local cat = R41.CATS[1]
  local catBtns = {}
  local cx = 16
  for _, c in ipairs(R41.CATS) do
    local w = (c == "求幫忙做東西") and 110 or 76
    local b = Button(form, c, w, 22)
    b:SetPoint("TOPLEFT", cx, -46)
    b:SetScript("OnClick", function()
      cat = c
      for k, bb in pairs(catBtns) do if k == c then bb:LockHighlight() else bb:UnlockHighlight() end end
    end)
    catBtns[c] = b
    cx = cx + w + 6
  end
  local l1 = Label(form, "標題（最多 " .. R41.MAX_TITLE .. " 字）")
  l1:SetPoint("TOPLEFT", 16, -84)
  local tIn = Input(form, 500, R41.MAX_TITLE)
  tIn:SetPoint("TOPLEFT", 22, -102)
  local l2 = Label(form, "內容（最多 " .. R41.MAX_BODY .. " 字，例如時間、地點、要幾個人）")
  l2:SetPoint("TOPLEFT", 16, -136)
  local bIn = MultiInput(form, 500, 90, R41.MAX_BODY)
  bIn:SetPoint("TOPLEFT", 18, -156)
  local hint = Label(form, GREY .. "同公會、有裝 R41 插件的人都看得到，保留 3 天。|r", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", 16, -256)
  local send = Button(form, "送出", 90, 24)
  send:SetPoint("BOTTOMRIGHT", -110, 16)
  local cancel = Button(form, "取消", 90, 24)
  cancel:SetPoint("BOTTOMRIGHT", -14, 16)
  cancel:SetScript("OnClick", function() form:Hide() end)
  send:SetScript("OnClick", function()
    if Warn(R41.CreatePost(cat, tIn:GetText(), bIn.edit:GetText())) then
      tIn:SetText(""); bIn.edit:SetText("")
      form:Hide()
      -- 篩選在別的分類時，新貼文會被藏起來：切回「全部」並捲到最上面，馬上看得到自己這則
      if filter ~= "全部" and filter ~= cat then filter = "全部" end
      p:Refresh()
      if list.SetVerticalScroll then list:SetVerticalScroll(0) end
      R41.Print("需求已送出（" .. cat .. "）。")
    end
  end)
  newBtn:SetScript("OnClick", function()
    if not IsInGuild() then R41.Print("要先加入公會才能發需求"); return end
    catBtns[cat]:Click()
    form:Show()
    tIn:SetFocus()
  end)

  local function render(sf, row, it)
    local who = it.author == R41.Me() and (GREEN .. "你|r") or it.author
    local line1 = GOLD .. "[" .. it.cat .. "]|r " .. it.title .. "  " .. GREY .. who .. " · " .. R41.Ago(it.created) .. "|r"
    row.text:SetText(line1 .. "\n" .. (it.body ~= "" and it.body or (GREY .. "（沒有內容）|r")))
    local specs = {}
    if it.author ~= R41.Me() then specs[#specs + 1] = { "密他", function() Whisper(it.author) end } end
    if it.author == R41.Me() or R41.IsOfficer() then
      specs[#specs + 1] = { "刪除", function() Warn(R41.DeletePost(it.id)) end }
    end
    sf:SetButtons(row, specs)
  end

  function p:Refresh()
    for c, b in pairs(filterBtns) do if c == filter then b:LockHighlight() else b:UnlockHighlight() end end
    local items = {}
    for _, it in pairs(R41.db.posts) do
      if not it.deleted and (filter == "全部" or it.cat == filter) then items[#items + 1] = it end
    end
    table.sort(items, function(a, b) return (a.created or 0) > (b.created or 0) end)
    list:Render(items, render, "目前沒有需求。按右上角「發需求」發第一則。")
  end
end

---------------------------------------------------------------------------
-- 開團報名
---------------------------------------------------------------------------
do
  local p = NewPanel("raids")
  local head = Label(p, "選坦、補或輸出報名，再按狀態鍵切換會來／可能／晚到。「可能」排在後面。已報名的人密團長 inv 會自動邀。", "GameFontHighlightSmall")
  head:SetPoint("TOPLEFT", 0, -4)
  head:SetPoint("RIGHT", p, "RIGHT", -90, 0)
  local newBtn = Button(p, "開團", 80, 22)
  newBtn:SetPoint("TOPRIGHT", 0, 0)

  local list = CreateList(p)
  list:SetPoint("TOPLEFT", 0, -30)
  list:SetPoint("BOTTOMRIGHT", -24, 0)

  -- 開團表單
  local form = Overlay(p)
  local ft = Label(form, GOLD .. "開一個團|r", "GameFontNormalLarge")
  ft:SetPoint("TOPLEFT", 16, -14)
  local l1 = Label(form, "團名（例如：黑石塔上層、熔火之心）")
  l1:SetPoint("TOPLEFT", 16, -46)
  local tIn = Input(form, 500, R41.MAX_TITLE)
  tIn:SetPoint("TOPLEFT", 22, -64)

  -- 開打時間：日期用左右鍵選（今天起 7 天內），時、分自己填
  local l2 = Label(form, "開打時間（24 小時制，開打前 15 分鐘會提醒報名的人）")
  l2:SetPoint("TOPLEFT", 16, -96)
  local dayOffset = 0
  local prevDay = Button(form, "<", 26, 22)
  prevDay:SetPoint("TOPLEFT", 16, -114)
  local dayText = Label(form, "", "GameFontHighlight")
  dayText:SetPoint("LEFT", prevDay, "RIGHT", 6, 0)
  dayText:SetWidth(120)
  dayText:SetJustifyH("CENTER")
  local nextDay = Button(form, ">", 26, 22)
  nextDay:SetPoint("LEFT", dayText, "RIGHT", 6, 0)
  local hourIn = Input(form, 30, 2)
  hourIn:SetNumeric(true)
  hourIn:SetPoint("LEFT", nextDay, "RIGHT", 18, 0)
  local colon = Label(form, "：", "GameFontHighlight")
  colon:SetPoint("LEFT", hourIn, "RIGHT", 2, 0)
  local minIn = Input(form, 30, 2)
  minIn:SetNumeric(true)
  minIn:SetPoint("LEFT", colon, "RIGHT", 6, 0)
  local function dayTable()
    return date("*t", time() + dayOffset * 86400)
  end
  local function showDay()
    local d = dayTable()
    local label = (dayOffset == 0 and "今天 " or (dayOffset == 1 and "明天 " or ""))
    dayText:SetText(label .. d.month .. "/" .. d.day .. "（" .. R41.WEEKDAY[d.wday] .. "）")
    if dayOffset <= 0 then prevDay:Disable() else prevDay:Enable() end
    if dayOffset >= 7 then nextDay:Disable() else nextDay:Enable() end
  end
  prevDay:SetScript("OnClick", function() dayOffset = math.max(0, dayOffset - 1); showDay() end)
  nextDay:SetScript("OnClick", function() dayOffset = math.min(7, dayOffset + 1); showDay() end)
  local function startTime()
    local h, m = tonumber(hourIn:GetText()), tonumber(minIn:GetText() ~= "" and minIn:GetText() or "0")
    if not h or h > 23 or not m or m > 59 then return nil end
    local d = dayTable()
    return time({ year = d.year, month = d.month, day = d.day, hour = h, min = m, sec = 0 })
  end

  local l3 = Label(form, "人數")
  l3:SetPoint("TOPLEFT", 16, -150)
  local nIn = {}
  local nx = 60
  for _, role in ipairs(R41.ROLES) do
    local lb = Label(form, R41.ROLE_NAME[role])
    lb:SetPoint("TOPLEFT", nx, -150)
    local e = Input(form, 36, 2)
    e:SetNumeric(true)
    e:SetPoint("TOPLEFT", nx + 34, -146)
    nIn[role] = e
    nx = nx + 90
  end
  local presets = { { "5 人", 1, 1, 3 }, { "10 人", 2, 3, 5 }, { "20 人", 2, 4, 14 }, { "40 人", 4, 8, 28 } }
  local function setN(t, h, d) nIn.T:SetText(t); nIn.H:SetText(h); nIn.D:SetText(d) end
  local px = 16
  for _, ps in ipairs(presets) do
    local b = Button(form, ps[1], 60, 20)
    b:SetPoint("TOPLEFT", px, -176)
    b:SetScript("OnClick", function() setN(ps[2], ps[3], ps[4]) end)
    px = px + 64
  end
  local l4 = Label(form, "備註（最多 " .. R41.MAX_BODY .. " 字，例如裝備要求、集合地點）")
  l4:SetPoint("TOPLEFT", 16, -208)
  local noteIn = MultiInput(form, 520, 56, R41.MAX_BODY)
  noteIn:SetPoint("TOPLEFT", 18, -228)
  local send = Button(form, "開團", 90, 24)
  send:SetPoint("BOTTOMRIGHT", -110, 16)
  local cancel = Button(form, "取消", 90, 24)
  cancel:SetPoint("BOTTOMRIGHT", -14, 16)
  cancel:SetScript("OnClick", function() form:Hide() end)
  send:SetScript("OnClick", function()
    local start = startTime()
    if not start then R41.Print(RED .. "請填開打的時和分，例如 21 和 00|r"); return end
    if Warn(R41.CreateRaid(tIn:GetText(), start, nIn.T:GetText(), nIn.H:GetText(), nIn.D:GetText(), noteIn.edit:GetText())) then
      tIn:SetText(""); noteIn.edit:SetText("")
      form:Hide()
      R41.Print("已開團，公會裡有裝插件的人都看得到。")
    end
  end)
  newBtn:SetScript("OnClick", function()
    if not IsInGuild() then R41.Print("要先加入公會才能開團"); return end
    setN(2, 4, 14)
    dayOffset = 0
    hourIn:SetText("21"); minIn:SetText("00")
    showDay()
    form:Show()
    tIn:SetFocus()
  end)

  -- 名單
  local detail = Overlay(p)
  local dt = Label(detail, "", "GameFontNormalLarge")
  dt:SetPoint("TOPLEFT", 16, -14)
  dt:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
  local dsf = CreateFrame("ScrollFrame", nil, detail, "UIPanelScrollFrameTemplate")
  dsf:SetPoint("TOPLEFT", 16, -44)
  dsf:SetPoint("BOTTOMRIGHT", -36, 50)
  local dchild = CreateFrame("Frame", nil, dsf)
  dchild:SetSize(480, 10)
  dsf:SetScrollChild(dchild)
  local dtext = Label(dchild, "", "GameFontHighlight")
  dtext:SetPoint("TOPLEFT")
  dtext:SetWidth(480)
  dtext:SetJustifyV("TOP")
  local dclose = Button(detail, "關閉", 90, 24)
  dclose:SetPoint("BOTTOMRIGHT", -14, 16)
  dclose:SetScript("OnClick", function() detail:Hide() end)
  local dinvite = Button(detail, "邀請正取", 100, 24)
  dinvite:SetPoint("BOTTOMRIGHT", -110, 16)
  local detailId

  local function fillDetail()
    local r = detailId and R41.db.raids[detailId]
    if not r then detail:Hide(); return end
    dt:SetText(GOLD .. r.title .. "|r  " .. GREY .. R41.RaidWhen(r) .. " · 團長 " .. r.leader .. "|r")
    local ro = R41.Roster(r)
    local lines = {}
    if r.note and r.note ~= "" then lines[#lines + 1] = GREY .. "備註：|r" .. r.note; lines[#lines + 1] = " " end
    for _, role in ipairs(R41.ROLES) do
      local x = ro[role]
      lines[#lines + 1] = GOLD .. R41.ROLE_NAME[role] .. "|r  " .. #x.main .. " / " .. x.need
      local function tag(s) return (s.st and s.st ~= "Y") and (GREY .. "（" .. R41.STATUS_NAME[s.st] .. "）|r") or "" end
      for _, s in ipairs(x.main) do lines[#lines + 1] = "   " .. ClassColored(s.name, s.class) .. tag(s) end
      for _, s in ipairs(x.wait) do lines[#lines + 1] = "   " .. GREY .. "候補 |r" .. ClassColored(s.name, s.class) .. tag(s) end
      lines[#lines + 1] = " "
    end
    dtext:SetText(table.concat(lines, "\n"))
    dchild:SetHeight(dtext:GetStringHeight() + 10)
    if r.leader == R41.Me() and not r.closed then dinvite:Show() else dinvite:Hide() end
  end
  dinvite:SetScript("OnClick", function() if detailId then R41.InviteRoster(detailId) end end)

  local function myRole(r)
    local s = R41.MySignup(r)
    if s then return s.role, s.st or "Y" end
  end
  local nextStatus = { Y = "M", M = "L", L = "Y" }

  local function render(sf, row, r)
    local ro = R41.Roster(r)
    local counts = {}
    for _, role in ipairs(R41.ROLES) do
      local x = ro[role]
      local c = (#x.main >= x.need) and GREEN or ""
      counts[#counts + 1] = R41.ROLE_NAME[role] .. " " .. c .. #x.main .. "/" .. x.need .. (c ~= "" and "|r" or "")
        .. (#x.wait > 0 and (GREY .. "+" .. #x.wait .. "|r") or "")
    end
    local mine, myst = myRole(r)
    local status = ""
    if mine then
      local inMain = false
      for _, s in ipairs(ro[mine].main) do if s.name == R41.Me() then inMain = true end end
      status = "  · 你：" .. R41.ROLE_NAME[mine] .. "・" .. R41.STATUS_NAME[myst]
        .. (inMain and (GREEN .. "（正取）|r") or (GREY .. "（候補）|r"))
    end
    local closed = r.closed and (RED .. "【已關團】|r ") or ""
    local full = (not r.closed and R41.IsFull(r)) and (GREEN .. " 滿團|r") or ""
    row.text:SetText(closed .. GOLD .. r.title .. "|r  " .. R41.RaidWhen(r) .. "  " .. GREY .. "團長 " .. r.leader .. "|r" .. full
      .. "\n" .. table.concat(counts, "   ") .. status)
    local specs = {}
    if not r.closed then
      for _, role in ipairs(R41.ROLES) do
        specs[#specs + 1] = { R41.ROLE_NAME[role], function() Warn(R41.SetSignup(r.id, R41.Me(), role)) end,
                              w = 46, disabled = (mine == role) }
      end
      if mine then
        specs[#specs + 1] = { R41.STATUS_NAME[myst] .. " ▸", function() Warn(R41.SetSignup(r.id, R41.Me(), mine, nextStatus[myst])) end, w = 58 }
        specs[#specs + 1] = { "取消", function() Warn(R41.SetSignup(r.id, R41.Me(), "X")) end, w = 46 }
      end
    end
    specs[#specs + 1] = { "名單", function() detailId = r.id; fillDetail(); detail:Show() end, w = 50 }
    if (r.leader == R41.Me() or R41.IsOfficer()) and not r.closed then
      specs[#specs + 1] = { "關團", function() Warn(R41.CloseRaid(r.id)) end, w = 50 }
    end
    sf:SetButtons(row, specs)
  end

  function p:Refresh()
    local items = {}
    for _, r in pairs(R41.db.raids) do items[#items + 1] = r end
    table.sort(items, function(a, b)
      if (a.closed and 1 or 0) ~= (b.closed and 1 or 0) then return not a.closed end
      local sa, sb = a.start or a.created or 0, b.start or b.created or 0
      return sa < sb
    end)
    list:Render(items, render, "目前沒有開團。按右上角「開團」開一個。")
    if detail:IsShown() then fillDetail() end
  end
end

---------------------------------------------------------------------------
-- 公會資訊
---------------------------------------------------------------------------
local function NoticeText()
  local n = R41.db and R41.db.notice
  if not n then return GREY .. "幹部還沒有發公告。|r", "" end
  local text = n.text ~= "" and n.text or (GREY .. "（沒有公告）|r")
  local events = n.events ~= "" and n.events or (GREY .. "（本週還沒有排活動）|r")
  return text, events, n
end

do
  local p = NewPanel("info")
  local h1 = Label(p, GOLD .. "公告|r", "GameFontNormalLarge")
  h1:SetPoint("TOPLEFT", 4, -4)
  local notice = Label(p, "", "GameFontHighlight")
  notice:SetPoint("TOPLEFT", 4, -28)
  notice:SetWidth(530)
  notice:SetJustifyV("TOP")
  local h2 = Label(p, GOLD .. "本週活動|r", "GameFontNormalLarge")
  h2:SetPoint("TOPLEFT", 4, -150)
  local events = Label(p, "", "GameFontHighlight")
  events:SetPoint("TOPLEFT", 4, -174)
  events:SetWidth(530)
  events:SetJustifyV("TOP")
  local meta = Label(p, "", "GameFontHighlightSmall")
  meta:SetPoint("TOPLEFT", 4, -280)
  local h3 = Label(p, GOLD .. "公會網站|r  " .. GREY .. "點一下網址，按 Ctrl+C 複製|r")
  h3:SetPoint("TOPLEFT", 4, -306)
  local url = UrlBox(p, 260)
  url:SetPoint("TOPLEFT", 10, -324)

  local edit = Button(p, "編輯公告", 100, 24)
  edit:SetPoint("BOTTOMLEFT", 0, 0)
  local popupBtn = Button(p, "", 150, 24)
  popupBtn:SetPoint("BOTTOMLEFT", 104, 0)
  popupBtn:SetScript("OnClick", function()
    R41.db.popup = not R41.db.popup
    p:Refresh()
  end)
  local syncBtn = Button(p, "立即同步", 100, 24)
  syncBtn:SetPoint("BOTTOMLEFT", 258, 0)
  syncBtn:SetScript("OnClick", function() R41.RequestSync(); R41.Print("已向線上會員要資料，稍等幾秒。") end)
  local ver = Label(p, GREY .. "R41 v" .. R41.VERSION_LABEL .. "|r", "GameFontHighlightSmall")
  ver:SetPoint("BOTTOMRIGHT", -4, 6)

  -- 音效設定
  local soundBtn = Button(p, "音效設定", 100, 24)
  soundBtn:SetPoint("BOTTOMLEFT", 362, 0)
  local sf = Overlay(p)
  local st = Label(sf, GOLD .. "音效設定|r " .. GREY .. "（都是遊戲內建的聲音，按「試聽」聽聽看）|r", "GameFontNormalLarge")
  st:SetPoint("TOPLEFT", 16, -14)
  local master = Button(sf, "", 160, 24)
  master:SetPoint("TOPLEFT", 16, -42)
  local sn = Label(sf, GREY .. "戰鬥中、首領戰不響（開打提醒會等脫戰補響）；上線同步時最多響一聲。|r", "GameFontHighlightSmall")
  sn:SetPoint("LEFT", master, "RIGHT", 10, 0)
  local rows = {}
  for i, d in ipairs(R41.SOUNDS) do
    local y = -76 - (i - 1) * 30
    local name = Label(sf, d.name, "GameFontHighlight")
    name:SetPoint("TOPLEFT", 20, y - 4)
    local desc = Label(sf, GREY .. d.desc .. "|r", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", 230, y - 6)
    local tog = Button(sf, "", 60, 22)
    tog:SetPoint("TOPLEFT", 380, y)
    tog:SetScript("OnClick", function() R41.db.sound[d.key] = not R41.db.sound[d.key]; sf:Fill() end)
    local play = Button(sf, "試聽", 60, 22)
    play:SetPoint("TOPLEFT", 446, y)
    play:SetScript("OnClick", function() R41.PreviewSound(d.key) end)
    rows[i] = { key = d.key, tog = tog }
  end
  local close = Button(sf, "關閉", 90, 24)
  close:SetPoint("BOTTOMRIGHT", -14, 12)
  close:SetScript("OnClick", function() sf:Hide() end)
  master:SetScript("OnClick", function() R41.db.sound.on = not R41.db.sound.on; sf:Fill() end)
  function sf:Fill()
    master:SetText("全部音效：" .. (R41.db.sound.on and (GREEN .. "開|r") or (RED .. "關|r")))
    for _, r in ipairs(rows) do
      r.tog:SetText(R41.db.sound[r.key] and (GREEN .. "開|r") or "關")
    end
  end
  soundBtn:SetScript("OnClick", function() sf:Fill(); sf:Show() end)
  R41.OpenSoundSettings = function() main:Show(); ShowPanel("info"); sf:Fill(); sf:Show() end

  -- 誰有裝插件（不顯示公會階級）
  local uh = Label(p, GOLD .. "有裝 R41 的人|r")
  uh:SetPoint("TOPLEFT", 300, -306)
  local usersLbl = Label(p, "", "GameFontHighlight")
  usersLbl:SetPoint("TOPLEFT", 300, -329)
  local usersBtn = Button(p, "名單", 70, 22)
  usersBtn:SetPoint("TOPLEFT", 450, -324)
  local uf = Overlay(p)
  local ut = Label(uf, "", "GameFontNormalLarge")
  ut:SetPoint("TOPLEFT", 16, -14)
  local un = Label(uf, GREY .. "只列現在線上、有裝 R41 的公會成員。登入時會自動報到，按「重新整理」再問一次（60 秒一次）。|r", "GameFontHighlightSmall")
  un:SetPoint("TOPLEFT", 16, -40)
  un:SetWidth(520)
  local usf = CreateFrame("ScrollFrame", nil, uf, "UIPanelScrollFrameTemplate")
  usf:SetPoint("TOPLEFT", 16, -62)
  usf:SetPoint("BOTTOMRIGHT", -36, 48)
  local uchild = CreateFrame("Frame", nil, usf)
  uchild:SetSize(480, 10)
  usf:SetScrollChild(uchild)
  local utext = Label(uchild, "", "GameFontHighlight")
  utext:SetPoint("TOPLEFT", 4, -2)
  utext:SetWidth(470)
  utext:SetJustifyV("TOP")
  if utext.SetSpacing then utext:SetSpacing(3) end
  local urefresh = Button(uf, "重新整理", 100, 24)
  urefresh:SetPoint("BOTTOMLEFT", 14, 12)
  local uclose = Button(uf, "關閉", 90, 24)
  uclose:SetPoint("BOTTOMRIGHT", -14, 12)
  uclose:SetScript("OnClick", function() uf:Hide() end)

  local function UsersLine()
    local n = #R41.AddonUsers()
    return "線上 " .. GREEN .. n .. "|r 人" .. GREY .. "（7 天內 " .. R41.RecentUserCount(7) .. " 人）|r"
  end
  function uf:Fill()
    local list = R41.AddonUsers()
    ut:SetText(GOLD .. "有裝 R41 的人|r  線上 " .. #list .. " 人")
    local lines = {}
    for i, u in ipairs(list) do
      local tag = ""
      if u.me then tag = GREY .. "（你）|r"
      elseif u.old then tag = RED .. "（舊版）|r"
      elseif u.newer then tag = GREEN .. "（比你新）|r" end
      lines[i] = ClassColored(u.name, u.c) .. "  " .. GREY .. "v" .. u.v .. "|r" .. tag
    end
    utext:SetText(#lines > 0 and table.concat(lines, "\n") or (GREY .. "還沒有收到報到，按「重新整理」問一次。|r"))
    local h = (utext.GetStringHeight and utext:GetStringHeight()) or (#lines * 16)
    uchild:SetHeight(math.max(10, (tonumber(h) or 0) + 8))
  end
  local function AskUsers()
    local ok, wait = R41.RefreshUsers()
    if ok then R41.Print("已向公會問誰有裝 R41，幾秒內會陸續回來。")
    else R41.Print("剛剛問過了，" .. (wait or 60) .. " 秒後可以再問。") end
  end
  urefresh:SetScript("OnClick", AskUsers)
  usersBtn:SetScript("OnClick", function() uf:Fill(); uf:Show() end)
  R41.OpenUsers = function() main:Show(); ShowPanel("info"); uf:Fill(); uf:Show() end
  R41.AskUsers = AskUsers
  p.usersLbl, p.usersLine, p.uf = usersLbl, UsersLine, uf

  -- 第二排開關
  local alertBtn = Button(p, "", 118, 24)
  alertBtn:SetPoint("BOTTOMLEFT", 0, 30)
  alertBtn:SetScript("OnClick", function() R41.db.alert = not R41.db.alert; p:Refresh() end)
  local invBtn = Button(p, "", 148, 24)
  invBtn:SetPoint("BOTTOMLEFT", 120, 30)
  invBtn:SetScript("OnClick", function() R41.db.autoInvite = not R41.db.autoInvite; p:Refresh() end)
  local mmBtn = Button(p, "", 112, 24)
  mmBtn:SetPoint("BOTTOMLEFT", 270, 30)
  mmBtn:SetScript("OnClick", function() R41.SetMinimap(not R41.db.minimap); p:Refresh() end)
  local badgeBtn = Button(p, "", 170, 24)
  badgeBtn:SetPoint("BOTTOMLEFT", 384, 30)
  badgeBtn:SetScript("OnClick", function() R41.CycleBadge(); p:Refresh() end)
  p.toggles = { alertBtn, invBtn, mmBtn, badgeBtn }

  -- 編輯表單（幹部）
  local form = Overlay(p)
  local ft = Label(form, GOLD .. "編輯公告|r " .. GREY .. "（存檔後會傳給公會裡有裝插件的人）|r", "GameFontNormalLarge")
  ft:SetPoint("TOPLEFT", 16, -14)
  local l1 = Label(form, "公告（最多 " .. R41.MAX_NOTICE .. " 字）")
  l1:SetPoint("TOPLEFT", 16, -44)
  local nIn = MultiInput(form, 520, 110, R41.MAX_NOTICE)
  nIn:SetPoint("TOPLEFT", 18, -64)
  local l2 = Label(form, "本週活動（一行一個，最多 " .. R41.MAX_EVENTS .. " 字）")
  l2:SetPoint("TOPLEFT", 16, -184)
  local eIn = MultiInput(form, 520, 110, R41.MAX_EVENTS)
  eIn:SetPoint("TOPLEFT", 18, -204)
  local save = Button(form, "儲存並發送", 110, 24)
  save:SetPoint("BOTTOMRIGHT", -110, 16)
  local cancel = Button(form, "取消", 90, 24)
  cancel:SetPoint("BOTTOMRIGHT", -14, 16)
  cancel:SetScript("OnClick", function() form:Hide() end)
  save:SetScript("OnClick", function()
    if Warn(R41.SetNotice(nIn.edit:GetText(), eIn.edit:GetText())) then
      form:Hide()
      R41.Print("公告已更新並發送。")
    end
  end)
  edit:SetScript("OnClick", function()
    local n = R41.db.notice
    nIn.edit:SetText(n and n.text or "")
    eIn.edit:SetText(n and n.events or "")
    form:Show()
  end)

  function p:Refresh()
    local t, e, n = NoticeText()
    notice:SetText(t)
    events:SetText(e)
    meta:SetText(n and (GREY .. "由 " .. n.author .. " 更新於 " .. R41.Ago(n.u) .. "|r") or "")
    popupBtn:SetText("登入跳公告：" .. (R41.db.popup and "開" or "關"))
    p.toggles[1]:SetText("新需求提示：" .. (R41.db.alert and "開" or "關"))
    p.toggles[2]:SetText("密我 inv 自動邀請：" .. (R41.db.autoInvite and "開" or "關"))
    p.toggles[3]:SetText("小地圖按鈕：" .. (R41.db.minimap and "開" or "關"))
    p.toggles[4]:SetText("圖示數字：" .. R41.BadgeName())
    if R41.IsOfficer() then edit:Show() else edit:Hide() end
    p.usersLbl:SetText(p.usersLine())
    if p.uf:IsShown() then p.uf:Fill() end
  end
end

---------------------------------------------------------------------------
-- 分裝規則
---------------------------------------------------------------------------
do
  local p = NewPanel("loot")
  local h1 = Label(p, GOLD .. "分裝規則|r", "GameFontNormalLarge")
  h1:SetPoint("TOPLEFT", 4, -4)
  local d = Label(p, GREY .. "你當隊長、有人進隊時，自動在隊伍頻道說一次（同一隊只說一次）。只替打開的人說話。|r", "GameFontHighlightSmall")
  d:SetPoint("TOPLEFT", 4, -28)
  d:SetWidth(540)
  local box = MultiInput(p, 540, 140, R41.MAX_RULE_LINE * R41.MAX_RULE_LINES)
  box:SetPoint("TOPLEFT", 6, -50)
  local hint = Label(p, GREY .. "一行一句，最多 " .. R41.MAX_RULE_LINES .. " 行，每行最多 " .. R41.MAX_RULE_LINE .. " 字。|r", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", 4, -198)

  local save = Button(p, "存檔", 90, 24)
  save:SetPoint("TOPLEFT", 4, -220)
  local reset = Button(p, "恢復預設", 100, 24)
  reset:SetPoint("TOPLEFT", 98, -220)
  local post = Button(p, "發到隊伍", 100, 24)
  post:SetPoint("TOPLEFT", 202, -220)
  local saved = Label(p, "", "GameFontHighlightSmall")
  saved:SetPoint("LEFT", post, "RIGHT", 10, 0)

  local onBtn = Button(p, "", 200, 24)
  onBtn:SetPoint("TOPLEFT", 4, -260)
  local raidBtn = Button(p, "", 200, 24)
  raidBtn:SetPoint("TOPLEFT", 208, -260)
  local note = Label(p, "", "GameFontHighlightSmall")
  note:SetPoint("TOPLEFT", 4, -296)
  note:SetWidth(540)
  note:SetJustifyV("TOP")

  local function fill()
    box.edit:SetText(table.concat(R41.db.loot.lines, "\n"))
  end
  save:SetScript("OnClick", function()
    R41.SetLootLines(box.edit:GetText())
    box.edit:ClearFocus()
    fill()
    saved:SetText(GREEN .. "已存檔|r")
    C_Timer.After(3, function() saved:SetText("") end)
  end)
  reset:SetScript("OnClick", function() R41.ResetLootLines(); fill(); saved:SetText(GREY .. "已恢復預設（記得存檔）|r") end)
  post:SetScript("OnClick", function()
    R41.SetLootLines(box.edit:GetText())
    R41.PostLootRules(true)
  end)
  onBtn:SetScript("OnClick", function() R41.db.loot.on = not R41.db.loot.on; p:Refresh() end)
  raidBtn:SetScript("OnClick", function() R41.db.loot.inRaid = not R41.db.loot.inRaid; p:Refresh() end)

  local shown = false
  p:SetScript("OnShow", function() fill() end)
  function p:Refresh()
    if not shown then fill(); shown = true end
    onBtn:SetText("當隊長自動說：" .. (R41.db.loot.on and (GREEN .. "開|r") or "關"))
    raidBtn:SetText("團隊也自動說：" .. (R41.db.loot.inRaid and (GREEN .. "開|r") or "關"))
    note:SetText(GREY .. "戰鬥中、首領戰時不會說，會等脫戰再說（最多等 5 分鐘）。隊伍散掉後重新組隊會再說一次。"
      .. "隨時可以按「發到隊伍」或打 /r41 規則 再發一次。|r")
  end
end

---------------------------------------------------------------------------
-- DKP（準備中）
---------------------------------------------------------------------------
do
  local p = NewPanel("dkp")
  local h1 = Label(p, GOLD .. "DKP 統計|r  " .. GREY .. "準備中|r", "GameFontNormalLarge")
  h1:SetPoint("TOPLEFT", 4, -4)
  local d = Label(p, "", "GameFontHighlight")
  d:SetPoint("TOPLEFT", 4, -36)
  d:SetWidth(540)
  d:SetJustifyV("TOP")
  d:SetText("DKP 會放在這裡：每個人的分數、加扣分紀錄，公會裡有裝 R41 的人會自動同步。\n\n"
    .. "加分和扣分的規則等會長決定後才會打開，現在這一頁還不能用。")
  function p:Refresh() end
end

---------------------------------------------------------------------------
-- 登入公告視窗
---------------------------------------------------------------------------
local pop = CreateFrame("Frame", "R41LoginPopup", UIParent, "BasicFrameTemplateWithInset")
pop:SetSize(420, 330)
pop:SetPoint("CENTER", 0, 80)
pop:SetFrameStrata("DIALOG")
pop:SetMovable(true)
pop:EnableMouse(true)
pop:RegisterForDrag("LeftButton")
pop:SetScript("OnDragStart", pop.StartMoving)
pop:SetScript("OnDragStop", pop.StopMovingOrSizing)
pop:Hide()
tinsert(UISpecialFrames, "R41LoginPopup")
do
  local t = pop.TitleText or pop:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if not pop.TitleText then t:SetPoint("TOP", 0, -5) end
  t:SetText(GOLD .. "羅斯福路四段一號|r 公會資訊")
  local notice = Label(pop, "", "GameFontHighlight")
  notice:SetPoint("TOPLEFT", 18, -36)
  notice:SetWidth(384)
  notice:SetJustifyV("TOP")
  notice:SetMaxLines(6)
  local h2 = Label(pop, GOLD .. "本週活動|r")
  h2:SetPoint("TOPLEFT", 18, -140)
  local events = Label(pop, "", "GameFontHighlightSmall")
  events:SetPoint("TOPLEFT", 18, -160)
  events:SetWidth(384)
  events:SetJustifyV("TOP")
  events:SetMaxLines(5)
  local counts = Label(pop, "", "GameFontHighlightSmall")
  counts:SetPoint("BOTTOMLEFT", 18, 76)
  local url = UrlBox(pop, 220)
  url:SetPoint("BOTTOMLEFT", 24, 46)
  local urlHint = Label(pop, GREY .. "Ctrl+C 複製|r", "GameFontHighlightSmall")
  urlHint:SetPoint("LEFT", url, "RIGHT", 8, 0)
  local open = Button(pop, "打開 R41", 110, 24)
  open:SetPoint("BOTTOMRIGHT", -110, 14)
  open:SetScript("OnClick", function() pop:Hide(); main:Show(); ShowPanel("posts") end)
  local close = Button(pop, "關閉", 90, 24)
  close:SetPoint("BOTTOMRIGHT", -14, 14)
  close:SetScript("OnClick", function() pop:Hide() end)

  function pop:Fill()
    local tx, ev = NoticeText()
    notice:SetText(tx)
    events:SetText(ev)
    local np, nr = 0, 0
    for _, it in pairs(R41.db.posts) do if not it.deleted then np = np + 1 end end
    for _, r in pairs(R41.db.raids) do if not r.closed then nr = nr + 1 end end
    counts:SetText("需求互助 " .. np .. " 則 · 開團中 " .. nr .. " 團 · 輸入 " .. GOLD .. "/r41|r 打開")
  end
end

function R41.ShowLoginPopup(force)
  if not R41.db then return end
  if not force then
    if not R41.db.popup then return end
    if not IsInGuild() then return end
    local today = date("%Y-%m-%d")
    local n = R41.db.notice
    local newNotice = n and (n.u or 0) > (R41.db.seenNotice or 0)
    if R41.db.lastPopupDay == today and not newNotice then return end
    R41.db.lastPopupDay = today
  end
  local n = R41.db.notice
  if not force and n and (n.u or 0) > (R41.db.seenNotice or 0) and n.author ~= R41.Me() then
    R41.PlaySfx("notice")
  end
  if R41.db.notice then R41.db.seenNotice = R41.db.notice.u or 0 end
  pop:Fill()
  pop:Show()
end

---------------------------------------------------------------------------
-- 更新畫面
---------------------------------------------------------------------------
R41.OnChange(function(kind)
  if main:IsShown() and panels[current] and panels[current].Refresh then panels[current]:Refresh() end
  if kind == "notice" and pop:IsShown() then pop:Fill() end
  if kind == "notice" and R41.db.notice and R41.db.popup and not pop:IsShown()
     and (R41.db.notice.u or 0) > (R41.db.seenNotice or 0) and R41.db.notice.author ~= R41.Me() then
    R41.Print("公會公告更新了，輸入 " .. GOLD .. "/r41 info|r 查看。")
  end
end)
main:SetScript("OnShow", function()
  ShowPanel(current)
  R41.unread = 0
  if R41.UpdateMinimap then R41.UpdateMinimap() end
end)

---------------------------------------------------------------------------
-- 新需求、新團提示
---------------------------------------------------------------------------
R41.unread = 0
R41.OnChange(function(kind, item)
  if kind ~= "newpost" and kind ~= "newraid" then return end
  if not R41.db or R41.db.alert == false or type(item) ~= "table" then return end
  R41.unread = (R41.unread or 0) + 1
  if kind == "newpost" then
    R41.Print(GOLD .. "新需求|r [" .. (item.cat or "其他") .. "] " .. (item.title or "") .. GREY .. " — " .. (item.author or "") .. "，/r41 post 查看|r")
  else
    R41.Print(GOLD .. "新開團|r " .. (item.title or "") .. " " .. R41.RaidWhen(item) .. GREY .. " — 團長 " .. (item.leader or "") .. "，/r41 raid 報名|r")
  end
  R41.PlaySfx(kind)
  if R41.UpdateMinimap then R41.UpdateMinimap() end
end)

---------------------------------------------------------------------------
-- 小地圖按鈕（左鍵開視窗、右鍵看公告、拖曳移動）
---------------------------------------------------------------------------
local function Counts()
  local np, nr = 0, 0
  if R41.db then
    for _, it in pairs(R41.db.posts) do if not it.deleted then np = np + 1 end end
    for _, r in pairs(R41.db.raids) do if not r.closed then nr = nr + 1 end end
  end
  return np, nr
end

local mm
local function PlaceMinimap()
  if not mm or not Minimap then return end
  local a = math.rad(R41.db and R41.db.minimapAngle or 200)
  local r = (Minimap:GetWidth() / 2) + 5
  mm:ClearAllPoints()
  mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function CreateMinimapButton()
  if mm or not Minimap then return end
  mm = CreateFrame("Button", "R41MinimapButton", Minimap)
  mm:SetSize(31, 31)
  mm:SetFrameStrata("MEDIUM")
  mm:SetFrameLevel(8)
  mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mm:RegisterForDrag("LeftButton")
  mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = mm:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)
  local icon = mm:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetTexture("Interface\\Icons\\INV_Shirt_GuildTabard_01")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = mm:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")
  local glow = mm:CreateTexture(nil, "OVERLAY", nil, 1)
  glow:SetSize(44, 44)
  glow:SetPoint("CENTER", 0, 0)
  glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.8, 0.2)
  glow:Hide()
  local badge = mm:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  badge:SetPoint("BOTTOMRIGHT", -2, 3)
  mm.glow, mm.badge = glow, badge

  mm:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      R41.ShowLoginPopup(true)
    elseif main:IsShown() then
      main:Hide()
    else
      main:Show()
    end
  end)
  mm:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local sc = Minimap:GetEffectiveScale()
      cx, cy = cx / sc, cy / sc
      local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
      R41.db.minimapAngle = math.deg(atan2(cy - my, cx - mx)) % 360
      PlaceMinimap()
    end)
  end)
  mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mm:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(GOLD .. "R41|r 公會助手 v" .. R41.VERSION_LABEL)
    local np, nr = Counts()
    GameTooltip:AddLine("需求互助 " .. np .. " 則 · 開團中 " .. nr .. " 團", 1, 1, 1)
    if (R41.unread or 0) > 0 then GameTooltip:AddLine("新的 " .. R41.unread .. " 則（打開視窗就歸零）", 0.25, 1, 0.25) end
    GameTooltip:AddLine("線上有裝 R41：" .. #R41.AddonUsers() .. " 人", 1, 1, 1)
    GameTooltip:AddLine("左鍵：打開視窗　右鍵：公告　拖曳：移動", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("右下數字：" .. R41.BadgeName() .. "（/r41 數字 切換）", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  mm:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

function R41.UpdateMinimap()
  if not R41.db then return end
  if not R41.db.minimap then if mm then mm:Hide() end return end
  CreateMinimapButton()
  if not mm then return end
  PlaceMinimap()
  local n = R41.unread or 0
  local mode = R41.db.badge or "all"
  if mode ~= "off" and n > 0 then
    mm.badge:SetText(n > 9 and "9+" or tostring(n))
    mm.glow:Show()
  else
    local _, nr = Counts()
    mm.badge:SetText((mode == "all" and nr > 0) and (GREY .. nr .. "|r") or "")
    mm.glow:Hide()
  end
  mm:Show()
end

-- 小地圖圖示右下角的數字
R41.BADGE_MODES = { "all", "new", "off" }
R41.BADGE_NAME = { all = "新訊息＋開團數", new = "只顯示新訊息", off = "不顯示" }
function R41.BadgeName() return R41.BADGE_NAME[(R41.db and R41.db.badge) or "all"] or R41.BADGE_NAME.all end
function R41.SetBadge(mode)
  if not R41.BADGE_NAME[mode] then return end
  R41.db.badge = mode
  R41.UpdateMinimap()
end
function R41.CycleBadge()
  local cur, nxt = R41.db.badge or "all", "all"
  for i, m in ipairs(R41.BADGE_MODES) do
    if m == cur then nxt = R41.BADGE_MODES[i % #R41.BADGE_MODES + 1] end
  end
  R41.SetBadge(nxt)
end

function R41.SetMinimap(on)
  R41.db.minimap = on and true or false
  R41.UpdateMinimap()
end

-- 遊戲內建的插件選單（小地圖旁的方塊按鈕）
function R41_OnAddonCompartmentClick(_, button)
  if main:IsShown() then main:Hide() else main:Show() end
end

do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function() R41.UpdateMinimap() end)
end
R41.OnChange(function(kind)
  if kind == "posts" or kind == "raids" or kind == "prune" then
    if R41.UpdateMinimap then R41.UpdateMinimap() end
  end
end)
C_Timer.NewTicker(30, function()
  if main:IsShown() and panels[current] and panels[current].Refresh then panels[current]:Refresh() end
end)

---------------------------------------------------------------------------
-- 指令
---------------------------------------------------------------------------
SLASH_R411 = "/r41"
SlashCmdList["R41"] = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "" then
    if main:IsShown() then main:Hide() else main:Show() end
  elseif msg == "post" or msg == "需求" then
    main:Show(); ShowPanel("posts")
  elseif msg == "raid" or msg == "開團" then
    main:Show(); ShowPanel("raids")
  elseif msg == "info" or msg == "公告" then
    R41.ShowLoginPopup(true)
  elseif msg == "sync" then
    R41.RequestSync(); R41.Print("已向線上會員要資料。")
  elseif msg == "popup" then
    R41.db.popup = not R41.db.popup
    R41.Print("登入跳公告：" .. (R41.db.popup and "開" or "關"))
  elseif msg == "loot" or msg == "rules" or msg == "規則" then
    R41.PostLootRules(true)
  elseif msg == "sound" or msg == "音效" then
    R41.OpenSoundSettings()
  elseif msg == "mute" or msg == "靜音" then
    R41.db.sound.on = not R41.db.sound.on
    R41.Print("R41 音效：" .. (R41.db.sound.on and "開" or "關"))
  elseif msg == "who" or msg == "名單" or msg == "users" then
    R41.OpenUsers()
    local list = R41.AddonUsers()
    local names = {}
    for i, u in ipairs(list) do names[i] = u.name .. " v" .. u.v .. (u.old and "（舊版）" or "") end
    R41.Print("線上有裝 R41：" .. #list .. " 人" .. (#names > 0 and ("：" .. table.concat(names, "、")) or ""))
  elseif msg == "badge" or msg == "數字" then
    R41.CycleBadge()
    R41.Print("小地圖圖示數字：" .. R41.BadgeName())
  elseif msg == "dkp" then
    main:Show(); ShowPanel("dkp")
  elseif msg == "alert" or msg == "提示" then
    R41.db.alert = not R41.db.alert
    R41.Print("新需求提示：" .. (R41.db.alert and "開" or "關"))
  elseif msg == "inv" or msg == "autoinv" then
    R41.db.autoInvite = not R41.db.autoInvite
    R41.Print("密我 inv 自動邀請：" .. (R41.db.autoInvite and "開" or "關"))
  elseif msg == "minimap" or msg == "小地圖" then
    R41.SetMinimap(not R41.db.minimap)
    R41.Print("小地圖按鈕：" .. (R41.db.minimap and "開" or "關"))
  elseif msg == "debug" then
    R41.db.debug = not R41.db.debug
    R41.Print("除錯訊息：" .. (R41.db.debug and "開" or "關") .. "，待送訊息 " .. R41.QueueSize() .. " 則，你的公會階級 "
      .. tostring(R41.RankOf(R41.Me())) .. (R41.IsOfficer() and "（幹部）" or "")
      .. "，角色全名 " .. R41.FullName(R41.Me()) .. (R41.IsSuperAdmin() and "（最高權限）" or ""))
  else
    R41.Print("R41 v" .. R41.VERSION_LABEL .. "：/r41 打開視窗 · post 需求互助 · raid 開團報名 · info 公告 · who 有裝插件的人 · 規則 發分裝規則 · sync 同步")
    R41.Print("開關：popup 登入跳窗 · alert 新需求提示 · inv 密語自動邀請 · minimap 小地圖按鈕 · sound 音效設定 · mute 靜音 · 數字 小地圖圖示數字 · debug 除錯")
  end
end
