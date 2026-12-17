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
title:SetText(GOLD .. "R41|r 公會助手 · 羅斯福路四段一號")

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

local tabDefs = { { "posts", "需求互助" }, { "raids", "開團報名" }, { "info", "公會資訊" } }
for i, d in ipairs(tabDefs) do
  local t = Button(main, d[2], 110, 24)
  t:SetPoint("TOPLEFT", 14 + (i - 1) * 114, -30)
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
      R41.Print("需求已送出。")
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
  local head = Label(p, "團長開團，大家選坦、補或輸出報名；人數照報名先後自動排正取和候補。", "GameFontHighlightSmall")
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
  local tIn = Input(form, 320, R41.MAX_TITLE)
  tIn:SetPoint("TOPLEFT", 22, -64)
  local l2 = Label(form, "時間（例如：今晚 21:00）")
  l2:SetPoint("TOPLEFT", 360, -46)
  local wIn = Input(form, 170, 20)
  wIn:SetPoint("TOPLEFT", 366, -64)

  local l3 = Label(form, "人數")
  l3:SetPoint("TOPLEFT", 16, -100)
  local nIn = {}
  local nx = 60
  for _, role in ipairs(R41.ROLES) do
    local lb = Label(form, R41.ROLE_NAME[role])
    lb:SetPoint("TOPLEFT", nx, -100)
    local e = Input(form, 36, 2)
    e:SetNumeric(true)
    e:SetPoint("TOPLEFT", nx + 34, -96)
    nIn[role] = e
    nx = nx + 90
  end
  local presets = { { "5 人", 1, 1, 3 }, { "10 人", 2, 3, 5 }, { "20 人", 2, 4, 14 }, { "40 人", 4, 8, 28 } }
  local function setN(t, h, d) nIn.T:SetText(t); nIn.H:SetText(h); nIn.D:SetText(d) end
  local px = 16
  for _, ps in ipairs(presets) do
    local b = Button(form, ps[1], 60, 20)
    b:SetPoint("TOPLEFT", px, -128)
    b:SetScript("OnClick", function() setN(ps[2], ps[3], ps[4]) end)
    px = px + 64
  end
  local l4 = Label(form, "備註（最多 " .. R41.MAX_BODY .. " 字，例如裝備要求、集合地點）")
  l4:SetPoint("TOPLEFT", 16, -164)
  local noteIn = MultiInput(form, 520, 70, R41.MAX_BODY)
  noteIn:SetPoint("TOPLEFT", 18, -184)
  local send = Button(form, "開團", 90, 24)
  send:SetPoint("BOTTOMRIGHT", -110, 16)
  local cancel = Button(form, "取消", 90, 24)
  cancel:SetPoint("BOTTOMRIGHT", -14, 16)
  cancel:SetScript("OnClick", function() form:Hide() end)
  send:SetScript("OnClick", function()
    if Warn(R41.CreateRaid(tIn:GetText(), wIn:GetText(), nIn.T:GetText(), nIn.H:GetText(), nIn.D:GetText(), noteIn.edit:GetText())) then
      tIn:SetText(""); wIn:SetText(""); noteIn.edit:SetText("")
      form:Hide()
      R41.Print("已開團，公會裡有裝插件的人都看得到。")
    end
  end)
  newBtn:SetScript("OnClick", function()
    if not IsInGuild() then R41.Print("要先加入公會才能開團"); return end
    setN(2, 4, 14)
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
    dt:SetText(GOLD .. r.title .. "|r  " .. GREY .. (r.when ~= "" and r.when or "") .. " · 團長 " .. r.leader .. "|r")
    local ro = R41.Roster(r)
    local lines = {}
    if r.note and r.note ~= "" then lines[#lines + 1] = GREY .. "備註：|r" .. r.note; lines[#lines + 1] = " " end
    for _, role in ipairs(R41.ROLES) do
      local x = ro[role]
      lines[#lines + 1] = GOLD .. R41.ROLE_NAME[role] .. "|r  " .. #x.main .. " / " .. x.need
      for _, s in ipairs(x.main) do lines[#lines + 1] = "   " .. ClassColored(s.name, s.class) end
      for _, s in ipairs(x.wait) do lines[#lines + 1] = "   " .. GREY .. "候補 |r" .. ClassColored(s.name, s.class) end
      lines[#lines + 1] = " "
    end
    dtext:SetText(table.concat(lines, "\n"))
    dchild:SetHeight(dtext:GetStringHeight() + 10)
    if r.leader == R41.Me() and not r.closed then dinvite:Show() else dinvite:Hide() end
  end
  dinvite:SetScript("OnClick", function() if detailId then R41.InviteRoster(detailId) end end)

  local function myRole(r)
    local s = r.signups and r.signups[R41.Me()]
    if s and s.role ~= "X" then return s.role end
  end

  local function render(sf, row, r)
    local ro = R41.Roster(r)
    local counts = {}
    for _, role in ipairs(R41.ROLES) do
      local x = ro[role]
      local c = (#x.main >= x.need) and GREEN or ""
      counts[#counts + 1] = R41.ROLE_NAME[role] .. " " .. c .. #x.main .. "/" .. x.need .. (c ~= "" and "|r" or "")
        .. (#x.wait > 0 and (GREY .. "+" .. #x.wait .. "|r") or "")
    end
    local mine = myRole(r)
    local status = ""
    if mine then
      local inMain = false
      for _, s in ipairs(ro[mine].main) do if s.name == R41.Me() then inMain = true end end
      status = "  · 你：" .. R41.ROLE_NAME[mine] .. (inMain and (GREEN .. "（正取）|r") or (GREY .. "（候補）|r"))
    end
    local closed = r.closed and (RED .. "【已關團】|r ") or ""
    local full = (not r.closed and R41.IsFull(r)) and (GREEN .. " 滿團|r") or ""
    row.text:SetText(closed .. GOLD .. r.title .. "|r  " .. (r.when or "") .. "  " .. GREY .. "團長 " .. r.leader .. "|r" .. full
      .. "\n" .. table.concat(counts, "   ") .. status)
    local specs = {}
    if not r.closed then
      for _, role in ipairs(R41.ROLES) do
        specs[#specs + 1] = { R41.ROLE_NAME[role], function() Warn(R41.SetSignup(r.id, R41.Me(), role)) end,
                              w = 46, disabled = (mine == role) }
      end
      if mine then specs[#specs + 1] = { "取消", function() Warn(R41.SetSignup(r.id, R41.Me(), "X")) end, w = 46 } end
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
      return (a.created or 0) > (b.created or 0)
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
  local ver = Label(p, GREY .. "R41 v" .. R41.VERSION .. "|r", "GameFontHighlightSmall")
  ver:SetPoint("BOTTOMRIGHT", -4, 6)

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
    if R41.IsOfficer() then edit:Show() else edit:Hide() end
  end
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
main:SetScript("OnShow", function() ShowPanel(current) end)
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
  elseif msg == "debug" then
    R41.db.debug = not R41.db.debug
    R41.Print("除錯訊息：" .. (R41.db.debug and "開" or "關") .. "，待送訊息 " .. R41.QueueSize() .. " 則，你的公會階級 "
      .. tostring(R41.RankOf(R41.Me())) .. (R41.IsOfficer() and "（幹部）" or "")
      .. "，角色全名 " .. R41.FullName(R41.Me()) .. (R41.IsSuperAdmin() and "（最高權限）" or ""))
  else
    R41.Print("/r41 打開視窗 · /r41 post 需求互助 · /r41 raid 開團報名 · /r41 info 公告 · /r41 sync 同步 · /r41 popup 開關登入跳窗")
  end
end
