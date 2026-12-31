-- R41 公會助手：聊天時看裝等、查人
-- 資料在 LookData.lua（插件不能上網，所以把抓好的資料包進來，每週換一次檔案）。
-- 裝等只看裝備，不代表技術；這裡不評好壞。
-- 首領戰、PvP 等遊戲把聊天內容鎖起來的時候，讀不到講話的人，就不標（不會跳錯）。
local ADDON_NAME, ns = ...
local R41 = (ns and ns.R41) or _G.R41
local now = R41.Now

local L = {}
R41.Look = L

L.MAX_AGE = 30 * 86400     -- 資料滿 30 天就不顯示
L.MIN_ITEMS = 13           -- 看到的裝備少於 13 件，不算平均（多半是脫了裝備才登出）
L.RECENT_MAX = 30
L.INSPECT_GAP = 10         -- 同一個人 10 秒內不重複觀察
L.INSPECT_ANY = 2          -- 任兩次觀察至少隔 2 秒

L.CLASS = {
  [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
  [7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID",
}
L.CLASS_NAME = {
  WARRIOR = "戰士", PALADIN = "聖騎士", HUNTER = "獵人", ROGUE = "盜賊", PRIEST = "牧師",
  SHAMAN = "薩滿", MAGE = "法師", WARLOCK = "術士", DRUID = "德魯伊",
}

-- 哪些頻道要標（打開設定可以改）
L.CHANNELS = {
  { key = "guild", name = "公會、幹部", on = true, ev = { "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER" } },
  { key = "party", name = "隊伍", on = true, ev = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" } },
  { key = "raid", name = "團隊", on = true, ev = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING" } },
  { key = "whisper", name = "密語", on = true, ev = { "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" } },
  { key = "say", name = "說、大喊", on = false, ev = { "CHAT_MSG_SAY", "CHAT_MSG_YELL" } },
  { key = "lfg", name = "尋求組隊頻道", on = true, ev = {} },   -- 也是 CHAT_MSG_CHANNEL，用 L.IsLFG 分出來
  { key = "channel", name = "綜合、交易等其他頻道", on = false, ev = { "CHAT_MSG_CHANNEL" } },
}
local evKey = {}
for _, c in ipairs(L.CHANNELS) do for _, e in ipairs(c.ev) do evKey[e] = c.key end end

local function secret(...)
  if issecretvalue then
    for i = 1, select("#", ...) do
      if issecretvalue((select(i, ...))) then return true end
    end
  end
  return false
end

-- 是不是「尋求組隊」頻道。先看官方的頻道編號（26；舊的經典版是 24），再看名字
-- （玩家自己開的同名頻道沒有編號，英文客戶端叫 LookingForGroup）。頻道的編號和名字不會被鎖住。
L.LFG_ID = { [26] = true, [24] = true }
local LFG_NAMES = { "尋求組隊", "寻求组队", "lookingforgroup" }
function L.IsLFG(channelName, zoneID, baseName)
  if not secret(zoneID) and L.LFG_ID[zoneID or 0] then return true end
  for _, n in ipairs({ baseName or "", channelName or "" }) do
    if not secret(n) and type(n) == "string" then
      n = n:lower():gsub("%s", "")
      for _, w in ipairs(LFG_NAMES) do if n:find(w, 1, true) then return true end end
    end
  end
  return false
end

function L.DB()
  local d = R41.db
  if not d then return nil end
  if type(d.look) ~= "table" then d.look = {} end
  local k = d.look
  if k.on == nil then k.on = true end
  if k.unknown == nil then k.unknown = true end   -- 資料裡沒有的人也標（顯示 ?，可以點開觀察）
  if type(k.ch) ~= "table" then k.ch = {} end
  for _, c in ipairs(L.CHANNELS) do if k.ch[c.key] == nil then k.ch[c.key] = c.on end end
  return k
end

local function inCombat() return InCombatLockdown and InCombatLockdown() or false end

---------------------------------------------------------------------------
-- 包進來的資料
---------------------------------------------------------------------------
local data = (ns and ns.LookData) or { people = {}, items = "", enchs = "", guilds = {}, newest = 0 }
L.data = data

local function splitBy(s, sep)
  local t, start = {}, 1
  while true do
    local i = s:find(sep, start, true)
    if not i then t[#t + 1] = s:sub(start); return t end
    t[#t + 1] = s:sub(start, i - 1)
    start = i + 1
  end
end

-- 物品和附魔表：第一次用到才拆，之後把原本的長字串丟掉
local items, levelById, enchs
local function loadItems()
  if items then return end
  items, levelById = {}, {}
  if data.items ~= "" then
    for i, s in ipairs(splitBy(data.items, "~")) do
      local id, lv, q, n = s:match("^(%d+);(%d*);(%d+);(.*)$")
      id, lv = tonumber(id), tonumber(lv)
      items[i] = { id = id, lv = lv, q = tonumber(q), n = n }
      if id and id > 0 and lv then levelById[id] = lv end
    end
  end
  enchs = data.enchs ~= "" and splitBy(data.enchs, "~") or {}
  data.items, data.enchs = "", ""
end

-- 滿 30 天的一筆都不留（登入時清一次，查的時候也再看一次）
local function readAt(s) return tonumber(s:match("^%d+;%d+;(%d+);")) or 0 end
function L.DropOld()
  local cut, n, old = now() - L.MAX_AGE, 0, 0
  for name, s in pairs(data.people) do
    if readAt(s) <= cut then data.people[name] = nil; old = old + 1 else n = n + 1 end
  end
  L.count, L.dropped = n, (L.dropped or 0) + old
  if old > 0 then L.ClearIndex() end
  return old
end

-- 名字比對：先照「主名 次名」；對不到再不看空白和大小寫，要剛好只有一個人才算
local function squash(n) return (n:gsub("%s", ""):lower()) end
local index
function L.ClearIndex() index = nil end
function L.Find(name)
  name = R41.Norm(name)
  if not name then return nil end
  if data.people[name] then return name end
  if not index then
    index = {}
    for n in pairs(data.people) do
      local k = squash(n)
      if index[k] == nil then index[k] = n else index[k] = false end
    end
  end
  return index[squash(name)] or nil
end

local parsed = setmetatable({}, { __mode = "v" })
-- 拿一個人的資料。full = 連裝備一起拆
function L.Shipped(name)
  local key = L.Find(name)
  local s = key and data.people[key]
  if not s then return nil end
  if readAt(s) <= now() - L.MAX_AGE then
    data.people[key] = nil
    parsed[key] = nil
    L.ClearIndex()
    return nil
  end
  local r = parsed[key]
  if r then return r end
  loadItems()
  local f = splitBy(s, ";")
  r = {
    name = key, class = L.CLASS[tonumber(f[1])], guild = data.guilds[tonumber(f[2])],
    at = tonumber(f[3]) or 0, src = "data", pin = f[5] == "1", talents = f[6] ~= "" and f[6] or nil,
    hp = tonumber(f[7]), gear = {},
  }
  if r.guild == "" then r.guild = nil end
  if f[4] ~= "" then r.seen = f[4] end
  -- 生命、數值、專業可能是另一次讀的，有自己的時間，也照 30 天算
  r.statAt = tonumber(f[11])
  if r.statAt and r.statAt <= now() - L.MAX_AGE then f[7], f[8], f[9], r.hp, r.statAt = "", "", "", nil, nil end
  if f[8] ~= "" then
    local v = splitBy(f[8], ",")
    for i = 1, #v do v[i] = tonumber(v[i]) or false end
    r.stats = { armor = v[1], hit = { v[2], v[3], v[4] }, crit = { v[5], v[6], v[7] }, heal = v[8],
                res = { v[9], v[10], v[11], v[12], v[13] } }
  end
  if f[9] ~= "" then r.prof = splitBy(f[9], "~") end
  for part in (f[10] or ""):gmatch("[^,]+") do
    local slot, idx, en = part:match("^(%d+)%.(%d+)%.?(%d*)$")
    local it = items[tonumber(idx)]
    if it then
      r.gear[tonumber(slot)] = { id = it.id, lv = it.lv, q = it.q, n = it.n, ench = enchs[tonumber(en)] }
    end
  end
  r.ilvl, r.worn, r.unknownLv = L.Average(r.gear)
  parsed[key] = r
  return r
end

-- 平均裝等：不含襯衣（4）和外袍（19），空欄和查不到等級的不算
function L.Average(gear)
  local sum, n, worn = 0, 0, 0
  for slot, e in pairs(gear) do
    if slot ~= 4 and slot ~= 19 then
      worn = worn + 1
      if e.lv then sum, n = sum + e.lv, n + 1 end
    end
  end
  if n < L.MIN_ITEMS then return nil, worn, worn - n end
  return sum / n, worn, worn - n
end

function L.Fmt(v) return v and string.format("%.1f", v) or "?" end

---------------------------------------------------------------------------
-- 當場看到的（觀察、對方的 R41、自己）
---------------------------------------------------------------------------
local function levelOf(id, link)
  loadItems()
  if levelById[id] then return levelById[id] end
  local f = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  if f then
    local ok, lv = pcall(f, link or ("item:" .. id))
    if ok and not secret(lv) and type(lv) == "number" and lv > 0 then return lv end
  end
  return nil
end

local selfCache
function L.Live(name)
  local Gear = R41.Gear
  if not Gear then return nil end
  local eq, at, src, cls, rec
  if name == R41.Me() then
    if selfCache and now() - selfCache.at < 10 then return selfCache end
    eq, at, src = Gear.ReadEquipped("player"), now(), "self"
    local _, c = UnitClass("player")
    cls = c
  else
    local d = Gear.DB()
    rec = d and d.gear[name]
    if not rec or not rec.eq or not next(rec.eq) then return nil end
    eq, at, src = rec.eq, rec.eqT or 0, rec.eqSrc
    cls = (R41.rosterClass and R41.rosterClass[name]) or rec.cls
  end
  if at <= now() - L.MAX_AGE then return nil end
  local r = { name = name, class = cls, at = at, src = src, gear = {} }
  for slot, e in pairs(eq) do
    local g = { id = e[1], lv = levelOf(e[1]), hasEnch = (e[2] or 0) > 0 or nil }
    if Gear.ItemName then
      local n, _, q = Gear.ItemName(e[1], e[2], e[3])
      g.n, g.q = n, q
    end
    r.gear[slot] = g
  end
  r.ilvl, r.worn, r.unknownLv = L.Average(r.gear)
  if src == "self" then selfCache = r end
  return r
end

-- 顯示用：指定保留的（天地 無用）用保留的那套；其他人用比較新的那份
function L.Get(name)
  name = R41.Norm(name)
  if not name then return nil end
  local s = L.Shipped(name)
  if s and s.pin then return s end
  local v = L.Live(s and s.name or name)
  if not s then return v end
  if not v or v.at <= s.at then return s end
  -- 裝備用當場看到的，天賦、生命那些還是資料檔的，另外標時間
  v.base = s
  v.class = v.class or s.class
  return v
end

---------------------------------------------------------------------------
-- 聊天標示
---------------------------------------------------------------------------
local markCache, markAt = {}, 0
function L.ClearMarks() markCache = {} end

-- 標示裡的字，例如「裝等:61.1」（不寫職業，也不用職業顏色）；沒有可以標的回 nil
function L.MarkText(name, guidClass, guidLevel)
  local t = now()
  if t - markAt > 60 then markCache, markAt = {}, t end
  local c = markCache[name]
  if c ~= nil then return c or nil end
  local r = L.Get(name)
  local class = (r and r.class) or guidClass or (R41.rosterClass and R41.rosterClass[name])
  local lv = guidLevel or (R41.rosterLevel and R41.rosterLevel[name])
  local text
  if r and r.ilvl then text = "裝等:" .. L.Fmt(r.ilvl)
  elseif lv and lv > 0 and lv < 60 then text = lv .. "級"
  else
    local d = L.DB()
    if r or (d and d.unknown) then text = "裝等:?" end
  end
  if text then text = "|cfff2b632" .. text .. "|r" end
  -- 不知道職業的先不記，免得下次知道了還顯示舊的
  if class or r then markCache[name] = text or false end
  return text
end

-- 聊天事件的寄件人 → 「主名 次名」＋職業＋等級。讀不到（被鎖住）回 nil
function L.Sender(sender, guid)
  if secret(sender) or type(sender) ~= "string" or sender == "" then return nil end
  local class, first, second, level
  if not secret(guid) and type(guid) == "string" and guid ~= "" and GetPlayerInfoByGUID then
    local ok, _, ec, _, _, _, n, s, lv = pcall(GetPlayerInfoByGUID, guid)
    if ok and not secret(ec, n, s, lv) then
      if type(ec) == "string" and ec ~= "" then class = ec end
      first, second = n, s
      if type(lv) == "number" and lv > 0 then level = lv end
    end
  end
  local name = R41.Norm(sender)
  if name and not name:find(" ", 1, true) then
    -- 只給了主名：用角色資料補次名（主名要一樣才補）
    local full = R41.JoinName(first, second)
    if full and full:sub(1, #name + 1) == name .. " " then name = full end
  end
  return name, class, level
end

-- 後面三個只有頻道訊息才用得到：頻道全名、官方編號、不含地區的名字
function L.Wants(event, channelName, zoneID, baseName)
  local d, k = L.DB(), evKey[event]
  if k == "channel" and L.IsLFG(channelName, zoneID, baseName) then k = "lfg" end
  return d ~= nil and d.on and k ~= nil and d.ch[k] == true
end

-- 官方的名字過濾器：回傳的字會放進 [名字] 裡，
-- 所以先把名字的連結收尾，再開一個自己的連結，最後的「]」和收尾由遊戲補上。
-- 只動顯示的名字，不碰訊息和寄件人，回密語（R）才不會受影響。
local function addMark(event, decorated, ...)
  local _, sender, _, chName, _, _, zoneID, _, baseName, _, _, guid, _, _, discord = ...
  if not L.Wants(event, chName, zoneID, baseName) then return nil end
  if secret(decorated, sender) or type(decorated) ~= "string" then return nil end
  if type(discord) == "table" and not secret(discord.userID) and discord.userID and discord.userID ~= 0 then return nil end
  local name, class, level = L.Sender(sender, guid)
  if not name or name:find("[|:%]]") then return nil end
  local text = L.MarkText(name, class, level)
  if not text then return nil end
  return decorated .. "]|h |Haddon:R41:" .. name .. "|h[" .. text
end
L.NameFilter = function(...)
  local ok, res = pcall(addMark, ...)
  if ok then return res end
  L.lastError = tostring(res)
  return nil
end

-- 點標示、滑過標示
local PRE = "addon:R41:"
function L.LinkName(link)
  if secret(link) or type(link) ~= "string" then return nil end
  if link:sub(1, #PRE) ~= PRE then return nil end
  return R41.Norm(link:sub(#PRE + 1))
end
local function onLink(...)
  for i = 1, select("#", ...) do
    local n = L.LinkName((select(i, ...)))
    if n then if R41.OpenLook then R41.OpenLook(n) end return end
  end
end

function L.InstallHooks()
  if L.hooked then return end
  L.hooked = true
  if ChatFrameUtil and ChatFrameUtil.AddSenderNameFilter then
    L.canMark = pcall(ChatFrameUtil.AddSenderNameFilter, L.NameFilter)
  end
  if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", onLink, L)
  end
end

---------------------------------------------------------------------------
-- 最近講話的人（查詢視窗左邊；聊天視窗標不出來時也能從這裡點）
---------------------------------------------------------------------------
L.recent = {}
function L.Note(event, sender, guid, chName, zoneID, baseName)
  if event == "CHAT_MSG_CHANNEL" and not secret(chName, zoneID) then
    L.lastChannel = tostring(chName) .. "（編號 " .. tostring(zoneID) .. "）" .. (secret(sender) and "鎖住" or "")
  end
  if not L.Wants(event, chName, zoneID, baseName) then return end
  local name, class = L.Sender(sender, guid)
  if not name or name == R41.Me() then return end
  for i, e in ipairs(L.recent) do
    if e.name == name then
      class = class or e.class
      table.remove(L.recent, i)
      break
    end
  end
  table.insert(L.recent, 1, { name = name, class = class, t = now() })
  if #L.recent > L.RECENT_MAX then table.remove(L.recent) end
  R41.Changed("lookrecent")
end

---------------------------------------------------------------------------
-- 查名字（可以只打一部分）
---------------------------------------------------------------------------
function L.Search(text, max)
  local q = squash(R41.Norm(text) or "")
  if q == "" then return {}, 0 end
  local hit, seen = {}, {}
  local function add(n, class)
    if seen[n] then return end
    local p = squash(n):find(q, 1, true)
    if p then seen[n] = true; hit[#hit + 1] = { name = n, p = p, len = #n, class = class } end
  end
  local cut = now() - L.MAX_AGE
  for n, s in pairs(data.people) do
    if readAt(s) > cut then add(n, L.CLASS[tonumber(s:match("^%d+"))]) end
  end
  local d = R41.Gear and R41.Gear.DB()
  if d then for n, c in pairs(d.gear) do if c.eq then add(n, c.cls) end end end
  for n, c in pairs(R41.rosterClass or {}) do add(n, c) end
  for _, e in ipairs(L.recent) do add(e.name, e.class) end
  table.sort(hit, function(a, b)
    if a.p ~= b.p then return a.p < b.p end
    if a.len ~= b.len then return a.len < b.len end
    return a.name < b.name
  end)
  local total = #hit
  for i = total, (max or 40) + 1, -1 do hit[i] = nil end
  return hit, total
end

---------------------------------------------------------------------------
-- 當場觀察（只在你點開或按按鈕時，一次一個，戰鬥中不做）
---------------------------------------------------------------------------
local lastBy, lastAnyInspect = {}, -1e9
-- 回傳 true，或 false + 原因
function L.Inspect(name)
  name = R41.Norm(name)
  local Gear = R41.Gear
  if not name or not Gear then return false, "沒有名字" end
  if inCombat() then return false, "戰鬥中不觀察，脫戰再按一次" end
  local t = GetTime and GetTime() or now()
  if lastBy[name] and t - lastBy[name] < L.INSPECT_GAP then return false, "剛剛才看過，等幾秒再按" end
  if t - lastAnyInspect < L.INSPECT_ANY then return false, "太快了，等 2 秒再按" end
  local cls
  local u = Gear.UnitFor(name)
  if u then
    local _, c = UnitClass(u)
    if not secret(c) then cls = c end
  end
  local ran, ok, why = pcall(Gear.Inspect, name, function(eq, err)
    if not eq or not next(eq) then
      L.note = { name = name, text = "沒看到裝備" .. (err and ("（" .. err .. "）") or "") }
      R41.Changed("look", name)
      return
    end
    Gear.Store(name, eq, "inspect", cls)
    L.note = nil
    L.ClearMarks()
    R41.Changed("gear", name)
    R41.Changed("look", name)
  end)
  if not ran then return false, "現在不能觀察" end
  if not ok then return false, why end
  lastBy[name], lastAnyInspect = t, t
  return true
end

---------------------------------------------------------------------------
-- 事件
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
L.frame = ev
ev:RegisterEvent("PLAYER_LOGIN")
for e in pairs(evKey) do
  if C_EventUtils and C_EventUtils.IsEventValid then
    if C_EventUtils.IsEventValid(e) then ev:RegisterEvent(e) end
  else
    pcall(ev.RegisterEvent, ev, e)
  end
end
ev:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    L.DB()
    L.DropOld()
    L.InstallHooks()
  else
    local _, sender, _, chName, _, _, zoneID, _, baseName, _, _, guid = ...
    local ok, err = pcall(L.Note, event, sender, guid, chName, zoneID, baseName)
    if not ok then L.lastError = tostring(err) end
  end
end)
R41.OnChange(function(kind, name)
  if kind == "gear" and name then markCache[name] = nil end
  if kind == "roster" then L.ClearMarks() end
end)
