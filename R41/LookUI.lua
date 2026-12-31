-- R41 公會助手：查裝等視窗、聊天標示設定
local ADDON_NAME, ns = ...
local R41 = (ns and ns.R41) or _G.R41
local L = R41.Look

local GOLD, GREY, GREEN, RED = "|cfff2b632", "|cffaaaaaa", "|cff40ff40", "|cffff6060"
local W, H, LEFT, RIGHT = 640, 620, 158, 424

local function Button(parent, text, w, h)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 80, h or 22)
  b:SetText(text)
  return b
end
local function Label(parent, text, font, w)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  fs:SetJustifyH("LEFT")
  if w then fs:SetWidth(w) end
  fs:SetText(text or "")
  return fs
end
local function classed(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  return c and c.colorStr and ("|c" .. c.colorStr .. name .. "|r") or name
end
local function qualityText(n, q)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  return c and c.hex and (c.hex .. n .. "|r") or n
end
local function stamp(t) return date("%Y-%m-%d %H:%M", t) end

---------------------------------------------------------------------------
-- 視窗
---------------------------------------------------------------------------
local f = CreateFrame("Frame", "R41LookFrame", UIParent, "BasicFrameTemplateWithInset")
f:SetSize(W, H)
f:SetPoint("CENTER", 60, 20)
f:SetFrameStrata("HIGH")
f:SetToplevel(true)
f:SetMovable(true)
f:EnableMouse(true)
f:SetClampedToScreen(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
tinsert(UISpecialFrames, "R41LookFrame")
R41.lookFrame = f
local title = f.TitleText
if not title then
  title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
end
title:SetText(GOLD .. "R41|r 查裝等 " .. GREY .. "BETA|r")

local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
search:SetSize(200, 22)
search:SetPoint("TOPLEFT", 22, -32)
search:SetAutoFocus(false)
search:SetMaxLetters(60)
local go = Button(f, "查詢", 60, 22)
go:SetPoint("LEFT", search, "RIGHT", 6, 0)
local setBtn = Button(f, "聊天標示設定", 110, 22)
setBtn:SetPoint("TOPRIGHT", -16, -32)

-- 左邊：最近講話的人／搜尋結果
local lhead = Label(f, "", "GameFontNormal", LEFT)
lhead:SetPoint("TOPLEFT", 18, -64)
local lsf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
lsf:SetPoint("TOPLEFT", 16, -82)
lsf:SetSize(LEFT, H - 118)
local lchild = CreateFrame("Frame", nil, lsf)
lchild:SetSize(LEFT, 10)
lsf:SetScrollChild(lchild)
local lrows = {}

-- 右邊
local X = LEFT + 44
local who = Label(f, "", "GameFontNormalLarge", 300)
who:SetPoint("TOPLEFT", X, -64)
local lvl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
lvl:SetPoint("TOPRIGHT", -18, -64)
lvl:SetJustifyH("RIGHT")
local info = Label(f, "", "GameFontHighlightSmall", RIGHT)
info:SetPoint("TOPLEFT", X, -86)
info:SetJustifyV("TOP")
if info.SetSpacing then info:SetSpacing(3) end
local gear = CreateFrame("Frame", nil, f)
gear:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -8)
gear:SetSize(RIGHT, 10)
local grows = {}
local look = Button(f, "當場觀察", 90, 22)
look:SetPoint("BOTTOMLEFT", X, 14)
local tell = Button(f, "密他", 60, 22)
tell:SetPoint("LEFT", look, "RIGHT", 6, 0)
local msg = Label(f, "", "GameFontHighlightSmall", 250)
msg:SetPoint("LEFT", tell, "RIGHT", 8, 0)

local selected, results, resultTotal, query

local function gearRow(i)
  local r = grows[i]
  if r then return r end
  r = CreateFrame("Button", nil, gear)
  r:SetSize(RIGHT, 15)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * 15)
  r.slot = Label(r, "", nil, 52); r.slot:SetPoint("LEFT", 0, 0)
  r.lv = Label(r, "", nil, 26); r.lv:SetPoint("LEFT", 54, 0)
  r.item = Label(r, "", nil, 176); r.item:SetPoint("LEFT", 82, 0)
  r.ench = Label(r, "", nil, 162); r.ench:SetPoint("LEFT", 262, 0)
  for _, fs in ipairs({ r.slot, r.lv, r.item, r.ench }) do fs:SetWordWrap(false) end
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.8, 0.3, 0.12)
  r:SetScript("OnEnter", function(self)
    if not (self.id and self.id > 0 and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id) then GameTooltip:Hide() else GameTooltip:Show() end
  end)
  r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  grows[i] = r
  return r
end

local SRC = { data = "暴雪官方資料，上次登出時穿的", inspect = "你當場觀察", r41 = "對方的 R41 回傳", self = "你現在身上" }

-- 一個人的說明文字（一行一項；沒有的不寫）。測試也用這個。
function L.InfoLines(r)
  local out = {}
  local function add(s) out[#out + 1] = s end
  local b = r.base or r
  local head = {}
  if r.class then head[#head + 1] = L.CLASS_NAME[r.class] end
  if b.talents then head[#head + 1] = b.talents end
  if b.guild then head[#head + 1] = "<" .. b.guild .. ">" end
  if #head > 0 then add(table.concat(head, " · ")) end
  local n = function(v) return v and tostring(v) or "-" end
  local s = b.stats
  local a = {}
  if b.hp then a[#a + 1] = "生命 " .. b.hp end
  if s then
    if s.armor then a[#a + 1] = "護甲 " .. s.armor end
    if s.heal and s.heal > 0 then a[#a + 1] = "治療加成 " .. s.heal end
  end
  if #a > 0 then add(table.concat(a, " · ")) end
  if s then
    add("命中% 近 " .. n(s.hit[1]) .. " 遠 " .. n(s.hit[2]) .. " 法 " .. n(s.hit[3])
      .. " · 爆擊% 近 " .. n(s.crit[1]) .. " 遠 " .. n(s.crit[2]) .. " 法 " .. n(s.crit[3]))
    add("抗性 火 " .. n(s.res[1]) .. " 冰 " .. n(s.res[2]) .. " 自然 " .. n(s.res[3]) .. " 暗影 " .. n(s.res[4]) .. " 秘法 " .. n(s.res[5]))
  end
  if b.prof then add("專業 " .. table.concat(b.prof, "、")) end
  if b.seen then add("最後上線 " .. b.seen) end
  if r.base then
    add(GREY .. "裝備：" .. (SRC[r.src] or "") .. "（" .. stamp(r.at) .. "）|r")
    if b.talents then add(GREY .. "天賦：資料檔（" .. stamp(b.at) .. " 讀取）|r") end
  elseif r.pin then
    add(GREY .. "這是 " .. stamp(r.at) .. " 保留的那套裝備|r")
  else
    add(GREY .. "裝備：" .. (SRC[r.src] or "") .. "（" .. stamp(r.at) .. (r.src == "data" and " 讀取" or "") .. "）|r")
  end
  if b.hp and (b.statAt or r.base) then add(GREY .. "生命、數值：資料檔（" .. stamp(b.statAt or b.at) .. " 讀取）|r") end
  if not b.hp then add(GREY .. "生命、護甲這些沒有資料|r") end
  if not r.ilvl then
    add(GREY .. "只看到 " .. (r.worn or 0) .. " 件裝備，所以不算平均|r")
  elseif (r.unknownLv or 0) > 0 then
    add(GREY .. r.unknownLv .. " 件查不到等級，沒算進平均|r")
  end
  return out
end

local function FillRight()
  for _, r in ipairs(grows) do r:Hide() end
  lvl:SetText("")
  if not selected then
    who:SetText(GOLD .. "查裝等|r")
    info:SetText("在聊天視窗點名字旁邊的標示，或在上面輸入名字（可以只打一部分）。\n\n"
      .. "資料檔裡有 " .. (L.count or 0) .. " 位 60 級角色"
      .. ((L.data.newest or 0) > 0 and (L.count or 0) > 0 and ("，" .. stamp(L.data.newest) .. " 讀取") or "")
      .. "。\n範圍：" .. (L.data.scope or "") .. "\n\n"
      .. "不在裡面的人：他在你附近時選他當目標，再按「當場觀察」。\n\n"
      .. GREY .. "裝等是裝備的平均物品等級，不含襯衣和外袍。|r"
      .. (((L.count or 0) == 0) and ("\n\n" .. RED .. "資料檔超過 30 天了，請換新版。|r") or ""))
    look:Hide(); tell:Hide(); msg:SetText("")
    return
  end
  look:Show(); tell:Show()
  local r = L.Get(selected)
  local name = r and ((r.base and r.base.name) or r.name) or selected
  who:SetText(classed(name, (r and r.class) or (R41.rosterClass and R41.rosterClass[name])))
  if not r then
    local lv = R41.rosterLevel and R41.rosterLevel[name]
    info:SetText((lv and lv < 60) and ("公會成員，現在 " .. lv .. " 級。資料檔只放 60 級。")
      or "資料檔裡沒有這個人。\n他在你附近時選他當目標，再按「當場觀察」。")
  else
    lvl:SetText("裝等 " .. L.Fmt(r.ilvl))
    info:SetText(table.concat(L.InfoLines(r), "\n"))
    local i = 0
    for _, s in ipairs(R41.Gear.SLOTS) do
      local e = r.gear[s.id]
      if e then
        i = i + 1
        local row = gearRow(i)
        row.id = e.id
        row.slot:SetText(GREY .. s.name .. "|r")
        row.lv:SetText((s.id == 4 or s.id == 19) and "" or (e.lv and tostring(e.lv) or GREY .. "?|r"))
        row.item:SetText(qualityText(e.n or ("物品 #" .. tostring(e.id)), e.q))
        row.ench:SetText(e.ench and (GREEN .. e.ench .. "|r") or (e.hasEnch and (GREEN .. "已附魔|r") or ""))
        row:Show()
      end
    end
  end
  msg:SetText(L.note and L.note.name == selected and (GREY .. L.note.text .. "|r") or "")
end

local function FillLeft()
  local list = results
  if list then
    lhead:SetText(GOLD .. "找到 " .. resultTotal .. " 位|r" .. (resultTotal > #list and (GREY .. "（列前 " .. #list .. "）|r") or ""))
  else
    list = L.recent
    lhead:SetText(GOLD .. "最近講話的人|r")
  end
  for i, e in ipairs(list) do
    local b = lrows[i]
    if not b then
      b = CreateFrame("Button", nil, lchild)
      b:SetSize(LEFT - 4, 18)
      b:SetPoint("TOPLEFT", 0, -(i - 1) * 19)
      b.fs = Label(b, "", nil, LEFT - 44); b.fs:SetPoint("LEFT", 3, 0); b.fs:SetWordWrap(false)
      b.lv = Label(b, "", nil, 34); b.lv:SetPoint("RIGHT", -2, 0); b.lv:SetJustifyH("RIGHT")
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(1, 0.8, 0.3, 0.15)
      lrows[i] = b
    end
    local r = L.Get(e.name)
    b.fs:SetText((e.name == selected and (GOLD .. "> |r") or "") .. classed(e.name, (r and r.class) or e.class))
    b.lv:SetText(r and L.Fmt(r.ilvl) or GREY .. "?|r")
    b:SetScript("OnClick", function() R41.OpenLook(e.name, true) end)
    b:Show()
  end
  for i = #list + 1, #lrows do lrows[i]:Hide() end
  lchild:SetHeight(math.max(10, #list * 19))
end

local function Refresh()
  if not f:IsShown() then return end
  FillLeft()
  FillRight()
end
R41.RefreshLook = Refresh

local function tryInspect()
  local ok, why = L.Inspect(selected)
  L.note = { name = selected, text = ok and "觀察中…" or why }
end

-- 打開某個人。資料裡沒有、他又剛好在附近，就自動觀察一次
function R41.OpenLook(name, keepList)
  name = R41.Norm(name)
  if not keepList then results = nil end
  selected = name and (L.Find(name) or name) or nil
  L.note = nil
  f:Show()
  if f.Raise then f:Raise() end
  if selected and not L.Get(selected) and R41.Gear.UnitFor(selected) then tryInspect() end
  Refresh()
end

local function DoSearch()
  local text = search:GetText() or ""
  search:ClearFocus()
  local n = R41.Norm(text)
  if not n then results = nil; selected = nil; Refresh(); return end
  if L.Get(n) then R41.OpenLook(n); return end
  results, resultTotal = L.Search(n, 60)
  if resultTotal == 1 then
    R41.OpenLook(results[1].name, true)
  elseif resultTotal == 0 then
    results = nil
    R41.OpenLook(n)
  else
    selected = nil
    Refresh()
  end
end
go:SetScript("OnClick", DoSearch)
search:SetScript("OnEnterPressed", DoSearch)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
look:SetScript("OnClick", function() if selected then tryInspect(); Refresh() end end)
tell:SetScript("OnClick", function()
  if not selected then return end
  if ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(selected)
  elseif ChatFrame_SendTell then ChatFrame_SendTell(selected) end
end)
f:SetScript("OnShow", Refresh)

---------------------------------------------------------------------------
-- 設定
---------------------------------------------------------------------------
local o = CreateFrame("Frame", nil, f)
o:SetPoint("TOPLEFT", 8, -26)
o:SetPoint("BOTTOMRIGHT", -8, 8)
o:SetFrameLevel(f:GetFrameLevel() + 20)
o:EnableMouse(true)
local bg = o:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.05, 0.04, 0.02, 0.98)
o:Hide()
local oh = Label(o, GOLD .. "聊天標示設定|r", "GameFontNormalLarge")
oh:SetPoint("TOPLEFT", 16, -14)
local ohint = Label(o, "打開的頻道，有人講話時名字旁會顯示職業和裝等，點一下就能查他。", nil, 560)
ohint:SetPoint("TOPLEFT", 16, -40)
local toggles = {}
local function Toggle(i, text, get, set)
  local b = Button(o, "", 260, 24)
  b:SetPoint("TOPLEFT", 16, -62 - (i - 1) * 30)
  b.paint = function() b:SetText(text .. "：" .. (get() and (GREEN .. "開|r") or (RED .. "關|r"))) end
  b:SetScript("OnClick", function() set(not get()); L.ClearMarks(); b.paint() end)
  toggles[i] = b
end
Toggle(1, "聊天標示", function() return L.DB().on end, function(v) L.DB().on = v end)
for i, c in ipairs(L.CHANNELS) do
  Toggle(i + 1, c.name, function() return L.DB().ch[c.key] end, function(v) L.DB().ch[c.key] = v end)
end
Toggle(#L.CHANNELS + 2, "查不到的人也標「裝等?」", function() return L.DB().unknown end, function(v) L.DB().unknown = v end)
local onote = Label(o, "", nil, 560)
onote:SetPoint("TOPLEFT", 16, -62 - (#L.CHANNELS + 2) * 30 - 6)
local oc = Button(o, "關閉設定", 100, 24)
oc:SetPoint("BOTTOMRIGHT", -14, 12)
oc:SetScript("OnClick", function() o:Hide(); Refresh() end)
function R41.OpenLookSettings()
  f:Show()
  for _, b in ipairs(toggles) do b.paint() end
  onote:SetText(GREY .. "只影響之後的新訊息。首領戰、PvP 時遊戲會鎖住聊天內容，那時不會標。|r"
    .. (L.canMark == false and ("\n" .. RED .. "這個版本沒辦法在聊天視窗加標示，請改用左邊「最近講話的人」。|r") or ""))
  o:Show()
end
setBtn:SetScript("OnClick", R41.OpenLookSettings)

R41.OnChange(function(kind)
  if kind == "look" or kind == "gear" or kind == "gearitems" or kind == "lookrecent" then Refresh() end
end)
