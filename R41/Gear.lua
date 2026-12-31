-- R41 公會助手：看公會成員的裝備、背包、銀行；團長查龍火護符
-- 身上裝備：對方有裝 R41 就直接問，在附近也可以用觀察（不用對方裝插件）。
-- 背包和銀行：只有對方裝了 R41、自己打開「分享背包和銀行」才看得到（預設關）。
local ADDON_NAME, ns = ...
local R41 = (ns and ns.R41) or _G.R41
local now = R41.Now

local G = {}
R41.Gear = G

G.DRAKEFIRE = 16309          -- 龍火護符
G.NECK = 2
G.ASK_GAP = 20               -- 同一個人 20 秒內只回一次
G.WAIT = 60                  -- 問了之後 60 秒內收對方的回覆
G.CACHE_MAX = 80             -- 最多記幾個人的資料
G.CACHE_DAYS = 30
G.ITEM_MAX = 250             -- 背包、銀行各最多傳幾種物品
G.CHECK_WAIT = 6             -- 查龍火護符等幾秒

G.SLOTS = {
  { id = 1, name = "頭部" }, { id = 2, name = "頸部" }, { id = 3, name = "肩部" },
  { id = 15, name = "背部" }, { id = 5, name = "胸部" }, { id = 4, name = "襯衣" },
  { id = 19, name = "外袍" }, { id = 9, name = "手腕" }, { id = 10, name = "手" },
  { id = 6, name = "腰部" }, { id = 7, name = "腿部" }, { id = 8, name = "腳" },
  { id = 11, name = "戒指 1" }, { id = 12, name = "戒指 2" }, { id = 13, name = "飾品 1" },
  { id = 14, name = "飾品 2" }, { id = 16, name = "主手" }, { id = 17, name = "副手" },
  { id = 18, name = "遠程" },
}
G.SLOT_NAME = {}
for _, s in ipairs(G.SLOTS) do G.SLOT_NAME[s.id] = s.name end

G.DF_NAME = {
  E = "身上戴著", B = "在背包", K = "在銀行", N = "沒有",
  U = "身上和背包沒有（銀行沒看過）", X = "身上沒戴（背包不知道）", ["?"] = "未知（沒裝 R41 或是舊版）",
}
G.DF_GOOD = { E = true, B = true }

local function db()
  local d = R41.db
  if not d then return nil end
  d.gear = d.gear or {}
  if d.shareGear == nil then d.shareGear = true end
  if d.shareBags == nil then d.shareBags = false end
  return d
end
G.DB = db

local function changed(kind, data) if R41.Changed then R41.Changed(kind, data) end end

---------------------------------------------------------------------------
-- 讀自己的東西
---------------------------------------------------------------------------
-- 物品連結 → 編號、附魔、隨機屬性
local function parseLink(link)
  if type(link) ~= "string" then return nil end
  local s = link:match("item:([%-%d:]+)")
  if not s then return nil end
  local t = {}
  for v in (s .. ":"):gmatch("([^:]*):") do t[#t + 1] = v end
  local id = tonumber(t[1])
  if not id or id <= 0 then return nil end
  return id, tonumber(t[2]) or 0, tonumber(t[7]) or 0
end
G.ParseLink = parseLink

function G.ReadEquipped(unit)
  local out = {}
  for _, s in ipairs(G.SLOTS) do
    local id, ench, suf = parseLink(GetInventoryItemLink and GetInventoryItemLink(unit, s.id))
    if not id and GetInventoryItemID then
      id = GetInventoryItemID(unit, s.id)
      ench, suf = 0, 0
    end
    if type(id) == "number" and id > 0 then out[s.id] = { id, ench or 0, suf or 0 } end
  end
  return out
end

local function numSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  if GetContainerNumSlots then return GetContainerNumSlots(bag) or 0 end
  return 0
end

local function slotItem(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if type(info) == "table" and info.itemID then return info.itemID, info.stackCount or 1 end
    return nil
  end
  if GetContainerItemInfo then
    local _, count, _, _, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
    id = id or parseLink(link)
    if id then return id, count or 1 end
  end
  return nil
end

function G.BagIds()
  local t, n = {}, NUM_BAG_SLOTS or 4
  for b = 0, n do t[#t + 1] = b end
  return t
end

function G.BankIds()
  local t = { BANK_CONTAINER or -1 }
  local first = (NUM_BAG_SLOTS or 4) + 1
  for b = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do t[#t + 1] = b end
  return t
end

function G.ReadContainers(ids)
  local items = {}
  for _, bag in ipairs(ids) do
    for slot = 1, numSlots(bag) do
      local id, count = slotItem(bag, slot)
      if id then items[id] = (items[id] or 0) + (count or 1) end
    end
  end
  return items
end

-- 銀行只有打開時讀得到，所以打開時記下來
G.bankOpen = false
function G.SnapshotBank()
  local d = db()
  if not d then return end
  local items = G.ReadContainers(G.BankIds())
  d.myBank = { t = now(), items = items }
end

---------------------------------------------------------------------------
-- 編碼
---------------------------------------------------------------------------
function G.EncodeEq(eq)
  local parts = {}
  for _, s in ipairs(G.SLOTS) do
    local e = eq[s.id]
    if e then
      local p = s.id .. "." .. e[1]
      if (e[2] or 0) > 0 or (e[3] or 0) ~= 0 then p = p .. "." .. (e[2] or 0) end
      if (e[3] or 0) ~= 0 then p = p .. "." .. e[3] end
      parts[#parts + 1] = p
    end
  end
  return table.concat(parts, ",")
end

function G.DecodeEq(s)
  local eq, n = {}, 0
  for part in tostring(s or ""):gmatch("[^,]+") do
    local slot, id, ench, suf = part:match("^(%d+)%.(%d+)%.?(%d*)%.?(%-?%d*)$")
    slot, id = tonumber(slot), tonumber(id)
    if slot and id and G.SLOT_NAME[slot] and id > 0 and id < 10000000 then
      eq[slot] = { id, tonumber(ench) or 0, tonumber(suf) or 0 }
      n = n + 1
      if n >= 19 then break end
    end
  end
  return eq
end

function G.EncodeItems(items)
  local ids = {}
  for id in pairs(items) do ids[#ids + 1] = id end
  table.sort(ids)
  local parts = {}
  for i = 1, math.min(#ids, G.ITEM_MAX) do
    local id, c = ids[i], items[ids[i]]
    parts[i] = (c and c > 1) and (id .. "." .. c) or tostring(id)
  end
  return table.concat(parts, ","), #ids > G.ITEM_MAX
end

function G.DecodeItems(s)
  local items, n = {}, 0
  for part in tostring(s or ""):gmatch("[^,]+") do
    local id, c = part:match("^(%d+)%.?(%d*)$")
    id = tonumber(id)
    if id and id > 0 and id < 10000000 then
      items[id] = math.min(tonumber(c) or 1, 100000)
      n = n + 1
      if n >= G.ITEM_MAX then break end
    end
  end
  return items
end

---------------------------------------------------------------------------
-- 別人的資料（存在自己電腦）
---------------------------------------------------------------------------
local function entry(name)
  local d = db()
  if not d then return {} end
  local c = d.gear[name]
  if not c then c = {}; d.gear[name] = c end
  c.t = now()
  return c
end

-- 記下觀察到的裝備（聊天查裝等也用這份）
function G.Store(name, eq, src, class)
  local c = entry(name)
  if c.eqSrc == "r41" and now() - (c.eqT or 0) < 30 then return end
  c.eq, c.eqT, c.eqSrc = eq, now(), src
  if class then c.cls = class end
end

function G.Get(name)
  local d = db()
  if name == R41.Me() then return G.Mine() end
  return d and d.gear[name]
end

function G.Mine()
  local d = db()
  local t = now()
  local c = { eq = G.ReadEquipped("player"), eqT = t, eqSrc = "self",
              bags = G.ReadContainers(G.BagIds()), bagsT = t }
  if d and d.myBank then c.bank, c.bankT = d.myBank.items, d.myBank.t end
  return c
end

function G.Prune()
  local d = db()
  if not d then return end
  local list, cut = {}, now() - G.CACHE_DAYS * 86400
  for name, c in pairs(d.gear) do
    if (c.t or 0) < cut then d.gear[name] = nil else list[#list + 1] = { name, c.t or 0 } end
  end
  if #list > G.CACHE_MAX then
    table.sort(list, function(a, b) return a[2] > b[2] end)
    for i = G.CACHE_MAX + 1, #list do d.gear[list[i][1]] = nil end
  end
end

-- 名單上要顯示的人：自己、線上有裝 R41 的、看過資料的
function G.People()
  local d = db()
  local seen, out = {}, {}
  local function add(name, tag)
    if not name or seen[name] then return end
    seen[name] = true
    out[#out + 1] = { name = name, tag = tag, c = R41.rosterClass and R41.rosterClass[name] }
  end
  local mine = R41.Me()
  add(mine, "me")
  for _, u in ipairs(R41.AddonUsers and R41.AddonUsers() or {}) do add(u.name, "r41") end
  if d then
    local cached = {}
    for name, c in pairs(d.gear) do cached[#cached + 1] = { name, c.t or 0 } end
    table.sort(cached, function(a, b) return a[2] > b[2] end)
    for _, x in ipairs(cached) do add(x[1], "cache") end
  end
  return out
end

---------------------------------------------------------------------------
-- 問別人（密語）
---------------------------------------------------------------------------
G.pending = {}       -- 名字 -> 問的時間
local answered = {}  -- 名字 -> 上次回他的時間

local function targetOf(name)
  return R41.fullOf[name] or (R41.rosterFull and R41.rosterFull[name]) or name
end

local function waiting(sender)
  local t = G.pending[sender]
  return t ~= nil and now() - t < G.WAIT
end

function G.Ask(name, wantBags)
  if not name or name == R41.Me() then return false end
  G.pending[name] = now()
  R41.SendWhisper({ "GA", wantBags and "1" or "" }, targetOf(name))
  return true
end

-- 有人問我
R41.whisperKinds.GA = function(sender) return R41.IsMember(sender) end
R41.kinds.GA = function(f, sender, fullSender)
  if sender == R41.Me() then return end
  local d = db()
  if not d then return end
  local t = now()
  if answered[sender] and t - answered[sender] < G.ASK_GAP then return end
  answered[sender] = t
  if d.shareGear == false then
    R41.SendWhisper({ "GN", "G" }, fullSender)
  else
    R41.SendWhisper({ "GE", t, G.EncodeEq(G.ReadEquipped("player")) }, fullSender)
  end
  if f[2] == "1" then
    if d.shareBags then
      R41.SendWhisper({ "GB", "B", t, (G.EncodeItems(G.ReadContainers(G.BagIds()))) }, fullSender)
      if d.myBank then
        R41.SendWhisper({ "GB", "K", d.myBank.t or 0, (G.EncodeItems(d.myBank.items or {})) }, fullSender)
      else
        R41.SendWhisper({ "GN", "K" }, fullSender)
      end
    else
      R41.SendWhisper({ "GN", "B" }, fullSender)
    end
  end
end

-- 對方回我
R41.whisperKinds.GE = waiting
R41.whisperKinds.GB = waiting
R41.whisperKinds.GN = waiting
R41.kinds.GE = function(f, sender)
  if not waiting(sender) then return end
  local c = entry(sender)
  c.eq = G.DecodeEq(f[3])
  c.eqT = math.min(tonumber(f[2]) or now(), now())
  c.eqSrc = "r41"
  c.noGear = nil
  c.hasR41 = true
  changed("gear", sender)
end
R41.kinds.GB = function(f, sender)
  if not waiting(sender) then return end
  local c = entry(sender)
  local t = math.min(tonumber(f[3]) or now(), now())
  if f[2] == "B" then
    c.bags, c.bagsT, c.noBags = G.DecodeItems(f[4]), t, nil
  elseif f[2] == "K" then
    c.bank, c.bankT, c.noBank = G.DecodeItems(f[4]), t, nil
  end
  c.hasR41 = true
  changed("gear", sender)
end
R41.kinds.GN = function(f, sender)
  if not waiting(sender) then return end
  local c = entry(sender)
  if f[2] == "G" then c.noGear = true
  elseif f[2] == "B" then c.noBags, c.bags, c.bank = true, nil, nil
  elseif f[2] == "K" then c.noBank = true end
  c.hasR41 = true
  changed("gear", sender)
end

---------------------------------------------------------------------------
-- 觀察（對方在附近，不用裝插件）
---------------------------------------------------------------------------
local function groupUnits()
  local units = {}
  if IsInRaid and IsInRaid() then
    for i = 1, 40 do units[#units + 1] = "raid" .. i end
  else
    units[#units + 1] = "player"
    for i = 1, 4 do units[#units + 1] = "party" .. i end
  end
  return units
end

local function unitName(u)
  if not (UnitExists and UnitExists(u)) then return nil end
  if UnitIsPlayer and not UnitIsPlayer(u) then return nil end
  return R41.JoinName(UnitName(u))
end

function G.UnitFor(name, groupOnly)
  local units = groupOnly and {} or { "target", "mouseover", "focus" }
  for _, u in ipairs(groupUnits()) do units[#units + 1] = u end
  for _, u in ipairs(units) do
    if unitName(u) == name then return u end
  end
  return nil
end

G.inspectQueue = {}
G.inspecting = nil

local function nextInspect()
  if G.inspecting then return end
  local job = table.remove(G.inspectQueue, 1)
  if not job then return end
  if InCombatLockdown and InCombatLockdown() then
    job.cb(nil, "戰鬥中不觀察")
    return nextInspect()
  end
  -- 位置可能換了，再找一次
  local unit = job.unit
  if not (UnitGUID and UnitGUID(unit) == job.guid) then unit = G.UnitFor(job.name) end
  if not unit or not (CanInspect and CanInspect(unit))
     or (CheckInteractDistance and not CheckInteractDistance(unit, 1)) then
    job.cb(nil, "不在觀察距離")
    return nextInspect()
  end
  job.unit = unit
  G.inspecting = job
  NotifyInspect(unit)
  local mine = job
  C_Timer.After(3, function()
    if G.inspecting == mine then
      G.inspecting = nil
      if ClearInspectPlayer then ClearInspectPlayer() end
      mine.cb(nil, "觀察沒有回應")
      nextInspect()
    end
  end)
end

function G.OnInspectReady(guid)
  local job = G.inspecting
  if not job or guid ~= job.guid then return end
  G.inspecting = nil
  local eq = G.ReadEquipped(job.unit)
  if ClearInspectPlayer then ClearInspectPlayer() end
  job.cb(eq)
  C_Timer.After(0.5, nextInspect)
end

-- 排進觀察；回傳 false + 原因表示現在不能看
function G.Inspect(name, cb)
  if not NotifyInspect then return false, "這個版本不能觀察" end
  if InCombatLockdown and InCombatLockdown() then return false, "戰鬥中不觀察" end
  if InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown() then return false, "你正打開觀察視窗" end
  local unit = G.UnitFor(name)
  if not unit then return false, "不在隊伍裡，也不是你的目標" end
  if not (CanInspect and CanInspect(unit)) then return false, "現在不能觀察" end
  if CheckInteractDistance and not CheckInteractDistance(unit, 1) then return false, "太遠了" end
  for _, j in ipairs(G.inspectQueue) do if j.name == name then return true end end
  G.inspectQueue[#G.inspectQueue + 1] = { name = name, unit = unit, guid = UnitGUID and UnitGUID(unit), cb = cb }
  nextInspect()
  return true
end

---------------------------------------------------------------------------
-- 看某個人：有 R41 就問，在附近就觀察
---------------------------------------------------------------------------
function G.View(name)
  name = R41.Norm(name)
  if not name then return false, "請輸入角色名字" end
  if name == R41.Me() then changed("gear", name); return true, "這是你自己" end
  G.Ask(name, true)
  local ok, why = G.Inspect(name, function(eq)
    if not eq then return end
    local c = entry(name)
    -- R41 剛回的比較完整，就不蓋掉
    if c.eqSrc == "r41" and now() - (c.eqT or 0) < 30 then return end
    c.eq, c.eqT, c.eqSrc = eq, now(), "inspect"
    changed("gear", name)
  end)
  return true, ok and "已經問對方，也在觀察" or ("已經問對方（觀察：" .. tostring(why) .. "）")
end

---------------------------------------------------------------------------
-- 物品名稱、搜尋
---------------------------------------------------------------------------
local requested = {}
function G.ItemName(id, ench, suf)
  local key = "item:" .. id
  if (suf or 0) ~= 0 then key = "item:" .. id .. ":" .. (ench or 0) .. ":::::" .. suf end
  local name, link, quality = nil, nil, nil
  if GetItemInfo then name, link, quality = GetItemInfo(key) end
  if not name and GetItemInfo and key ~= "item:" .. id then name, link, quality = GetItemInfo(id) end
  if not name then
    if not requested[id] then
      requested[id] = true
      if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    return nil, nil, nil
  end
  return name, link, quality
end

-- 在記下來的資料裡找物品名稱
function G.Search(text)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return {} end
  local q = text:lower()
  local out = {}
  local d = db()
  local function scan(name, c)
    if not c then return end
    local function test(id, where, count)
      local n, link = G.ItemName(id)
      if n and n:lower():find(q, 1, true) then
        out[#out + 1] = { name = name, where = where, id = id, count = count or 1, link = link or n }
      end
    end
    if c.eq then for slot, e in pairs(c.eq) do test(e[1], "身上", 1) end end
    if c.bags then for id, n in pairs(c.bags) do test(id, "背包", n) end end
    if c.bank then for id, n in pairs(c.bank) do test(id, "銀行", n) end end
  end
  scan(R41.Me(), G.Mine())
  if d then for name, c in pairs(d.gear) do if name ~= R41.Me() then scan(name, c) end end end
  table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.where < b.where end)
  while #out > 80 do table.remove(out) end
  return out
end

---------------------------------------------------------------------------
-- 團長查龍火護符
---------------------------------------------------------------------------
function G.MyDrakefire()
  local id = G.DRAKEFIRE
  if GetInventoryItemID and GetInventoryItemID("player", G.NECK) == id then return "E" end
  if (G.ReadContainers(G.BagIds())[id] or 0) > 0 then return "B" end
  local d = db()
  if G.bankOpen then
    if (G.ReadContainers(G.BankIds())[id] or 0) > 0 then return "K" end
    return "N"
  end
  if GetItemCount and (GetItemCount(id, true) or 0) > 0 then return "K" end
  if d and d.myBank then
    if d.myBank.items and (d.myBank.items[id] or 0) > 0 then return "K" end
    return "N"
  end
  return "U"
end

local function isLeadUnit(u)
  if UnitIsGroupLeader and UnitIsGroupLeader(u) then return true end
  if IsInRaid and IsInRaid() and UnitIsGroupAssistant and UnitIsGroupAssistant(u) then return true end
  return false
end

function G.AmLead()
  return isLeadUnit("player")
end

function G.GroupMembers()
  local out = {}
  if not (IsInGroup and IsInGroup()) then return out end
  for _, u in ipairs(groupUnits()) do
    local n = unitName(u)
    if n then
      local _, cls = UnitClass(u)
      out[#out + 1] = { name = n, unit = u, c = cls }
    end
  end
  return out
end

G.check = nil

R41.groupKinds.GK = true
R41.kinds.GK = function(f, sender, fullSender)
  local nonce = f[2]
  if type(nonce) ~= "string" or not nonce:match("^%x+$") or #nonce > 8 then return end
  if sender == R41.Me() then return end
  local u = G.UnitFor(sender, true)
  if not u or not isLeadUnit(u) then return end
  R41.SendWhisper({ "GKR", nonce, G.MyDrakefire() }, fullSender)
end

R41.whisperKinds.GKR = function(sender)
  local c = G.check
  return c ~= nil and now() - c.started < 120 and c.inGroup[sender] == true
end
R41.kinds.GKR = function(f, sender)
  local c = G.check
  if not c or f[2] ~= c.nonce or not c.inGroup[sender] then return end
  local st = f[3]
  if not G.DF_NAME[st] or st == "X" or st == "?" then return end
  c.res[sender] = { st = st, src = "r41" }
  changed("drakefire", sender)
end

function G.StartDrakefireCheck()
  if not (IsInGroup and IsInGroup()) then return false, "你不在隊伍或團隊裡" end
  if not G.AmLead() then return false, "只有隊長或團隊助理可以查" end
  local members = G.GroupMembers()
  local inGroup = {}
  for _, m in ipairs(members) do inGroup[m.name] = true end
  local nonce = string.format("%x", math.random(0x10000, 0xfffff))
  G.check = { nonce = nonce, started = now(), members = members, inGroup = inGroup, res = {}, done = false }
  G.check.res[R41.Me()] = { st = G.MyDrakefire(), src = "r41" }
  R41.SendGroup({ "GK", nonce })
  local mine = G.check
  C_Timer.After(G.CHECK_WAIT, function() G.FinishCheck(mine) end)
  changed("drakefire")
  return true
end

-- 沒回的人：在附近就觀察看脖子，不然就是未知
function G.FinishCheck(c)
  if c ~= G.check or c.done then return end
  c.done = true
  local left = 0
  local function summary()
    if c.printed or G.check ~= c then return end
    c.printed = true
    local have, miss, unk = G.CheckCounts()
    R41.Print("龍火護符：有帶 " .. have .. " 人 · 沒帶 " .. miss .. " 人 · 不知道 " .. unk .. " 人，輸入 /r41 龍火 看名單。")
  end
  for _, m in ipairs(c.members) do
    if not c.res[m.name] then
      c.res[m.name] = { st = "?", src = "none" }
      local name = m.name
      local queued = G.Inspect(name, function(eq)
        left = left - 1
        if G.check == c and eq and not (c.res[name] and c.res[name].src == "r41") then
          local neck = eq[G.NECK]
          c.res[name] = { st = (neck and neck[1] == G.DRAKEFIRE) and "E" or "X", src = "inspect" }
          changed("drakefire", name)
        end
        if left <= 0 then summary() end
      end)
      if queued then left = left + 1 end
    end
  end
  changed("drakefire")
  if left <= 0 then summary() else C_Timer.After(20, summary) end
end

-- 有帶、沒帶、不知道的人數
function G.CheckCounts()
  local c = G.check
  if not c then return 0, 0, 0 end
  local have, miss, unk = 0, 0, 0
  for _, m in ipairs(c.members) do
    local r = c.res[m.name]
    local st = r and r.st or "?"
    if G.DF_GOOD[st] then have = have + 1
    elseif st == "N" or st == "K" or st == "X" then miss = miss + 1
    else unk = unk + 1 end
  end
  return have, miss, unk
end

-- 名單：沒帶的排前面
function G.CheckList()
  local c = G.check
  if not c then return {} end
  local order = { N = 1, K = 2, X = 3, U = 4, ["?"] = 5, B = 6, E = 7 }
  local list = {}
  for _, m in ipairs(c.members) do
    local r = c.res[m.name] or { st = "?" }
    list[#list + 1] = { name = m.name, c = m.c, st = r.st, src = r.src }
  end
  table.sort(list, function(a, b)
    local x, y = order[a.st] or 9, order[b.st] or 9
    if x ~= y then return x < y end
    return a.name < b.name
  end)
  return list
end

---------------------------------------------------------------------------
-- 事件
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
R41.gearFrame = ev
ev:RegisterEvent("INSPECT_READY")
ev:RegisterEvent("BANKFRAME_OPENED")
ev:RegisterEvent("BANKFRAME_CLOSED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
local itemRefresh = false
ev:SetScript("OnEvent", function(self, event, ...)
  if event == "INSPECT_READY" then
    G.OnInspectReady(...)
  elseif event == "BANKFRAME_OPENED" then
    G.bankOpen = true
    G.SnapshotBank()
  elseif event == "BANKFRAME_CLOSED" then
    -- 關掉時銀行可能已經讀不到，不在這裡記，免得記成空的
    G.bankOpen = false
  elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYERBANKSLOTS_CHANGED" then
    if G.bankOpen then G.SnapshotBank() end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    -- 物品資料陸續載入，0.5 秒後畫面重畫一次
    if not itemRefresh then
      itemRefresh = true
      C_Timer.After(0.5, function() itemRefresh = false; changed("gearitems") end)
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    G.Prune()
  end
end)
