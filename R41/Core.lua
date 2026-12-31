-- R41 公會助手：核心（資料、傳訊、同步）
-- 羅斯福路四段一號 · r41.site
local ADDON_NAME, ns = ...
ns = ns or {}

local R41 = {}
ns.R41 = R41
_G.R41 = R41

---------------------------------------------------------------------------
-- 設定
---------------------------------------------------------------------------
R41.VERSION = "0.7.2"
R41.BETA = true
R41.SHOWN_VERSION = nil    -- 試用版才填：畫面上顯示的版本。正式放上網站時改 R41.VERSION，這行和 BUILD 改回 nil
R41.BUILD = nil            -- 試用版才填標記；對外報到的版本是 R41.VERSION（免得別人被提醒去下載還沒公開的版本）
R41.VERSION_LABEL = (R41.SHOWN_VERSION or R41.VERSION) .. (R41.BETA and " BETA" or "") .. (R41.BUILD and (" " .. R41.BUILD) or "")
R41.PREFIX = "R41"
R41.PROTO = "1"
R41.SITE = "r41.site"
-- 公會階級編號：會長 = 0，數字越大階級越低。小於或等於這個數字的人算幹部，
-- 可以編輯公告，也可以刪別人的需求、關別人的團。
R41.OFFICER_MAX_RANK = 2
-- 寫死的最高權限角色（不管公會階級都算幹部）。
-- 永恆的角色名是「主名 次名」兩段（公會名單、插件訊息的寄件人都是這樣，中間半形空白），
-- 比對時不管空白，也不管後面有沒有「-伺服器」。
R41.SUPER_ADMINS = { "天地 無用" }
R41.CATS = { "任務團", "副本", "求幫忙做東西", "其他" }
R41.ROLES = { "T", "H", "D" }
R41.ROLE_NAME = { T = "坦", H = "補", D = "輸出" }
R41.POST_TTL = 3 * 86400       -- 需求保留 3 天
R41.RAID_TTL = 2 * 86400       -- 沒設時間的團保留 2 天
R41.RAID_AFTER = 86400         -- 有設時間的團，開打後再保留 1 天
R41.REMIND_BEFORE = 15 * 60    -- 開打前 15 分鐘提醒
R41.STATUS = { "Y", "M", "L" }
R41.STATUS_NAME = { Y = "會來", M = "可能", L = "晚到" }
R41.WEEKDAY = { "日", "一", "二", "三", "四", "五", "六" }
R41.MAX_TITLE = 30
R41.MAX_BODY = 80
R41.MAX_NOTICE = 200
R41.MAX_EVENTS = 200
R41.MAX_RULE_LINE = 120        -- 分裝規則每行最多幾個字（傳出去每行還會再限 250 位元組）
R41.MAX_RULE_LINES = 5
R41.DEFAULT_RULES = {
  "【分裝規則】主天賦用得到、而且比身上好的才按「需求」，其他一律「貪婪」。",
  "副天賦想要的裝備，請先在隊伍頻道問，沒人主天賦需求再拿。",
  "材料、圖紙、世界掉落的綠藍裝全部貪婪。有疑問先喊，不要先按，謝謝！",
  "紫色裝綁大家全部按「需求」",
}
-- 0.4.0 以前的預設第 4 行（紫色裝綁開頭、後面還有起標等文字）；還在用舊預設的人會自動換成新的
R41.OLD_RULE4_PREFIX = "紫色裝綁大家全部按「需求」"

-- 音效：都用遊戲內建的聲音（SOUNDKIT 名稱，找不到就用編號），不附音效檔。
-- kits 照順序試，第一個存在的就用。on = 預設開或關。
R41.SOUNDS = {
  { key = "remind15", name = "開打前 15 分鐘", desc = "鬧鐘聲", on = true,
    kits = { "ALARM_CLOCK_WARNING_2", 12867, "RAID_WARNING", 8959 } },
  { key = "remind5", name = "開打前 5 分鐘", desc = "急促鬧鐘聲", on = true,
    kits = { "ALARM_CLOCK_WARNING_3", 12889, "RAID_WARNING", 8959 } },
  { key = "start", name = "開打時間到", desc = "團隊警告聲", on = true,
    kits = { "RAID_WARNING", 8959 } },
  { key = "promoted", name = "你從候補補上正取", desc = "史詩戰利品提示聲", on = true,
    kits = { "UI_EPICLOOT_TOAST", 31578, "READY_CHECK", 8960 } },
  { key = "signup", name = "有人報名你的團（團長）", desc = "組隊邀請聲", on = true,
    kits = { "IG_PLAYER_INVITE", 880 } },
  { key = "full", name = "你的團人數到齊（團長）", desc = "就位確認聲", on = true,
    kits = { "READY_CHECK", 8960 } },
  { key = "newraid", name = "有人開新團", desc = "好友上線提示聲", on = true,
    kits = { "UI_BNET_TOAST", 18019, "TELL_MESSAGE", 3081 } },
  { key = "newpost", name = "有人發新需求", desc = "密語聲", on = false,
    kits = { "TELL_MESSAGE", 3081 } },
  { key = "notice", name = "公會公告更新", desc = "升級聲", on = true,
    kits = { "LEVELUPSOUND", 888, "READY_CHECK", 8960 } },
}

local SEP = "\t"
local NL = "\031"          -- 文字裡的換行在傳送時改用這個字元
local CHUNK = 230          -- 每段訊息內容的位元組數（上限 255）

---------------------------------------------------------------------------
-- 小工具
---------------------------------------------------------------------------
local function now()
  if GetServerTime then return GetServerTime() end
  return time()
end
R41.Now = now

function R41.Print(msg)
  local f = DEFAULT_CHAT_FRAME
  local line = "|cfff2b632[R41]|r " .. tostring(msg)
  if f and f.AddMessage then f:AddMessage(line) else print(line) end
end

function R41.Debug(msg)
  if R41DB and R41DB.debug then R41.Print("|cff888888" .. tostring(msg) .. "|r") end
end

local function myRealm()
  local r = GetNormalizedRealmName and GetNormalizedRealmName()
  if (not r or r == "") and GetRealmName then r = GetRealmName() end
  if type(r) ~= "string" then return "" end
  return (r:gsub("%s", ""))
end
R41.MyRealm = myRealm

-- 名字統一成「主名 次名」：去掉後面的「-伺服器」、前後空白，中間多個空白算一個
local function norm(name)
  if issecretvalue and issecretvalue(name) then return nil end
  if type(name) ~= "string" or name == "" then return nil end
  local n = name:gsub("^%s+", ""):gsub("%s+$", "")
  n = n:gsub("%-[^%s%-]*$", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if n == "" then return nil end
  return n
end
R41.Norm = norm

-- UnitName 的兩個回傳值 → 「主名 次名」（永恆把次名放在原本伺服器名的位置；是自己伺服器名才不接）
function R41.JoinName(name, second)
  if issecretvalue and (issecretvalue(name) or issecretvalue(second)) then return nil end
  if type(name) ~= "string" or name == "" then return nil end
  if type(second) == "string" and second ~= "" and not name:find(" ", 1, true)
     and second:gsub("%s", "") ~= myRealm() then
    name = name .. " " .. second
  end
  return norm(name)
end

local myName
local function me()
  if myName then return myName end
  local n = R41.JoinName(UnitName("player"))
  if n and n ~= UNKNOWNOBJECT and n ~= "Unknown" then myName = n end
  return n
end
R41.Me = me

-- 依 UTF-8 字元數截斷
local function utf8cut(s, maxChars)
  if not s then return "" end
  local out, count, i = {}, 0, 1
  local len = #s
  while i <= len do
    if count >= maxChars then break end
    local c = s:byte(i)
    local n = 1
    if c >= 240 then n = 4 elseif c >= 224 then n = 3 elseif c >= 192 then n = 2 end
    out[#out + 1] = s:sub(i, i + n - 1)
    i = i + n
    count = count + 1
  end
  return table.concat(out)
end
R41.Cut = utf8cut

-- 清掉會壞掉協定或顯示的字元
local function clean(s, maxChars, keepNewline)
  s = tostring(s or "")
  s = s:gsub("%z", ""):gsub("[\t\031]", " "):gsub("|", "／"):gsub("\r", "")
  if keepNewline then
    s = s:gsub("\n\n\n+", "\n\n")
  else
    s = s:gsub("\n", " ")
  end
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  if maxChars then s = utf8cut(s, maxChars) end
  return s
end
R41.Clean = clean

local function enc(s) return (tostring(s or ""):gsub("\n", NL)) end
local function dec(s) return (tostring(s or ""):gsub(NL, "\n")) end

local function split(s)
  local t, start = {}, 1
  while true do
    local i = s:find(SEP, start, true)
    if not i then t[#t + 1] = s:sub(start); break end
    t[#t + 1] = s:sub(start, i - 1)
    start = i + 1
  end
  return t
end

local function newId()
  return string.format("%s:%d%03d", me() or "?", now(), math.random(0, 999))
end

function R41.Ago(t)
  local d = now() - (t or 0)
  if d < 60 then return "剛剛" end
  if d < 3600 then return math.floor(d / 60) .. " 分鐘前" end
  if d < 86400 then return math.floor(d / 3600) .. " 小時前" end
  return math.floor(d / 86400) .. " 天前"
end

---------------------------------------------------------------------------
-- 資料庫
---------------------------------------------------------------------------
-- 還沒自己改過、仍是舊版預設的分裝規則：前 3 行和預設一樣，第 4 行是舊的長版本
function R41.IsOldDefaultRules(lines)
  local d = R41.DEFAULT_RULES
  if type(lines) ~= "table" or #lines ~= #d then return false end
  for i = 1, #d - 1 do if lines[i] ~= d[i] then return false end end
  local last = lines[#d]
  if type(last) ~= "string" or last == d[#d] then return false end
  return last:sub(1, #R41.OLD_RULE4_PREFIX) == R41.OLD_RULE4_PREFIX
end

local function initDB()
  R41DB = R41DB or {}
  local db = R41DB
  db.posts = db.posts or {}
  db.raids = db.raids or {}
  db.notice = db.notice or nil
  if db.popup == nil then db.popup = true end
  if db.alert == nil then db.alert = true end           -- 新需求、新團提示
  if db.autoInvite == nil then db.autoInvite = true end -- 密語 inv 自動邀請
  if db.minimap == nil then db.minimap = true end
  -- 小地圖圖示右下角的數字：all = 新的則數＋開團中的團數，new = 只顯示新的則數，off = 不顯示
  if db.badge ~= "all" and db.badge ~= "new" and db.badge ~= "off" then db.badge = "all" end
  -- 分裝規則（預設關：只有自己打開的人當隊長才會說）
  db.loot = db.loot or {}
  if db.loot.on == nil then db.loot.on = false end
  if db.loot.inRaid == nil then db.loot.inRaid = false end
  if type(db.loot.lines) ~= "table" then
    db.loot.lines = {}
    for i, l in ipairs(R41.DEFAULT_RULES) do db.loot.lines[i] = l end
  elseif R41.IsOldDefaultRules(db.loot.lines) then
    for i, l in ipairs(R41.DEFAULT_RULES) do db.loot.lines[i] = l end
    for i = #R41.DEFAULT_RULES + 1, #db.loot.lines do db.loot.lines[i] = nil end
  end
  -- 音效開關
  db.sound = db.sound or {}
  if db.sound.on == nil then db.sound.on = true end
  for _, d in ipairs(R41.SOUNDS) do
    if db.sound[d.key] == nil then db.sound[d.key] = d.on end
  end
  -- DKP（先預留資料位置，計分規則等會長決定後再做）
  db.dkp = db.dkp or { points = {}, log = {}, u = 0 }
  db.minimapAngle = db.minimapAngle or 200
  db.reminded = db.reminded or {}
  db.lastPopupDay = db.lastPopupDay or ""
  db.seenNotice = db.seenNotice or 0
  R41.db = db
end

function R41.RaidExpiry(r)
  if r.start and r.start > 0 then return r.start + R41.RAID_AFTER end
  return (r.created or 0) + R41.RAID_TTL
end

function R41.FormatTime(ts)
  if not ts or ts <= 0 then return "" end
  local d = date("*t", ts)
  return string.format("%d/%d（%s）%02d:%02d", d.month, d.day, R41.WEEKDAY[d.wday], d.hour, d.min)
end

function R41.Prune()
  local db = R41.db
  if not db then return end
  local t = now()
  for id, p in pairs(db.posts) do
    if (p.created or 0) + R41.POST_TTL < t then db.posts[id] = nil end
  end
  for id, r in pairs(db.raids) do
    if R41.RaidExpiry(r) < t then db.raids[id] = nil end
  end
  if R41.PruneUsers then R41.PruneUsers() end
end

function R41.MaxUpdated()
  local m = 0
  local db = R41.db
  for _, p in pairs(db.posts) do if (p.u or 0) > m then m = p.u end end
  for _, r in pairs(db.raids) do
    if (r.u or 0) > m then m = r.u end
    for _, s in pairs(r.signups or {}) do if (s.u or 0) > m then m = s.u end end
  end
  if db.notice and (db.notice.u or 0) > m then m = db.notice.u end
  return m
end

---------------------------------------------------------------------------
-- 音效
---------------------------------------------------------------------------
local soundDef = {}
for _, d in ipairs(R41.SOUNDS) do soundDef[d.key] = d end
local lastAny, lastByKey, loginAt, loginPlayed = 0, {}, nil, false
local queuedSound           -- 戰鬥中錯過的提醒，脫戰後補響一次
R41.soundLog = {}           -- 測試用：實際響過的聲音

local function kitOf(d)
  for _, k in ipairs(d.kits) do
    if type(k) == "number" then return k end
    if SOUNDKIT and SOUNDKIT[k] then return SOUNDKIT[k] end
  end
end

local function rawPlay(key)
  local d = soundDef[key]
  local kit = d and kitOf(d)
  if not kit or not PlaySound then return false end
  local ok, will = pcall(PlaySound, kit, "Master")
  R41.soundLog[#R41.soundLog + 1] = key
  return ok and will ~= false
end

local function busy()
  if InCombatLockdown and InCombatLockdown() then return true end
  if IsEncounterInProgress then
    local ok, v = pcall(IsEncounterInProgress)
    if ok and v == true then return true end
  end
  return false
end

-- 試聽（設定頁按鈕用）：不管開關和限制
function R41.PreviewSound(key) return rawPlay(key) end

-- 照設定播放：總開關、各自開關、戰鬥中不響、2 秒內只響一個、同一種 10 秒內不重複、
-- 登入後 30 秒內（同步的時候）最多響一次
function R41.PlaySfx(key)
  local db = R41.db
  if not db or not db.sound or not db.sound.on or not db.sound[key] then return false end
  if not soundDef[key] then return false end
  local t = GetTime and GetTime() or now()
  if busy() then
    if key == "remind15" or key == "remind5" or key == "start" or key == "promoted" then
      queuedSound = { key = key, at = t }
    end
    return false
  end
  if t - lastAny < 2 then return false end
  if lastByKey[key] and t - lastByKey[key] < 10 then return false end
  if loginAt and t - loginAt < 30 then
    if loginPlayed then return false end
    loginPlayed = true
  end
  lastAny, lastByKey[key] = t, t
  return rawPlay(key)
end

function R41.OnCombatEnd()
  local q = queuedSound
  queuedSound = nil
  if not q then return end
  local t = GetTime and GetTime() or now()
  if t - q.at <= 120 then R41.PlaySfx(q.key) end
end

function R41.MarkLogin()
  loginAt = GetTime and GetTime() or now()
  loginPlayed = false
end

---------------------------------------------------------------------------
-- 公會名單（判斷幹部）
---------------------------------------------------------------------------
R41.rank = {}
R41.online = {}       -- 公會名單上誰在線上（名字 -> true/false）
R41.rosterClass = {}
R41.rosterLevel = {}
R41.rosterAt = 0
R41.rosterFull = {}   -- 名字 -> 公會名單上的完整名字（密語用）
local flagCache = {}

function R41.RefreshRoster()
  if not IsInGuild or not IsInGuild() then return end
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  if n == 0 then return end
  local rank, online, cls, lvl = {}, {}, {}, {}
  for i = 1, n do
    local name, _, rankIndex, level, _, _, _, _, isOnline, _, classToken = GetGuildRosterInfo(i)
    if name then
      local k = norm(name)
      if k then R41.rosterFull[k] = name end
      rank[k] = rankIndex
      online[k] = isOnline and true or false
      if type(classToken) == "string" then cls[k] = classToken end
      if type(level) == "number" then lvl[k] = level end
    end
  end
  R41.rank = rank
  R41.online = online
  R41.rosterClass = cls
  R41.rosterLevel = lvl
  R41.rosterAt = now()
  flagCache = {}
end

function R41.RankOf(name)
  name = norm(name)
  if not name then return nil end
  if name == me() and GetGuildInfo then
    local _, _, ri = GetGuildInfo("player")
    if ri then return ri end
  end
  return R41.rank[name]
end

-- 幹部判斷：不寫死人名，照遊戲裡公會階級的權限。
-- 那個階級有「編輯幹部註記」或「修改公會資訊」權限就算幹部；
-- 遊戲讀不到權限時，才退回用階級編號（R41.OFFICER_MAX_RANK）。
local function rankHasOfficerFlags(rankIndex)
  if rankIndex == 0 then return true end
  local cached = flagCache[rankIndex]
  if cached ~= nil then return cached end
  local getFlags = (C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags) or GuildControlGetRankFlags
  local result = nil
  if getFlags then
    local ok, flags = pcall(getFlags, rankIndex + 1)
    if ok and type(flags) == "table" and next(flags) ~= nil then
      result = (flags[12] == true) or (flags[13] == true)
    end
  end
  if result == nil then result = rankIndex <= R41.OFFICER_MAX_RANK end
  flagCache[rankIndex] = result
  return result
end

-- 顯示用的全名（「主名 次名」）
function R41.FullName(name)
  return norm(name) or ""
end

-- 比對用：拿掉所有空白
local function squash(name)
  return ((norm(name) or ""):gsub("%s", ""))
end

function R41.IsSuperAdmin(name)
  local full = squash(name or me())
  if full == "" then return false end
  for _, a in ipairs(R41.SUPER_ADMINS) do
    if full == squash(a) then return true end
  end
  return false
end

function R41.IsOfficer(name)
  name = norm(name) or me()
  if R41.IsSuperAdmin(name) then return true end
  if name == me() then
    if IsGuildLeader and IsGuildLeader() then return true end
    local canEdit = (C_GuildInfo and C_GuildInfo.CanEditOfficerNote) or CanEditOfficerNote
    if canEdit then
      local ok, v = pcall(canEdit)
      if ok and v then return true end
    end
  end
  local r = R41.RankOf(name)
  if r == nil then return false end
  return rankHasOfficerFlags(r)
end

function R41.IsMember(name)
  name = norm(name)
  if name == me() then return true end
  return R41.rank[name] ~= nil
end

---------------------------------------------------------------------------
-- 傳送佇列（照官方節流：每個前綴 10 則額度，每秒補 1 則）
---------------------------------------------------------------------------
local queue = {}
local tokens = 8
local pauseUntil = 0
local lastTick = 0

local function rawSend(msg, chan, target)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    return C_ChatInfo.SendAddonMessage(R41.PREFIX, msg, chan, target)
  elseif SendAddonMessage then
    return SendAddonMessage(R41.PREFIX, msg, chan, target)
  end
  return 9
end

local function resultOk(res)
  if res == nil or res == true or res == 0 then return true end
  if Enum and Enum.SendAddonMessageResult and res == Enum.SendAddonMessageResult.Success then return true end
  return false
end

local function enqueue(msg, chan, target)
  if #msg <= 250 then
    queue[#queue + 1] = { msg = msg, chan = chan, target = target }
    return
  end
  -- 太長就切段
  local mid = string.format("%x", math.random(0x1000, 0xffff))
  local parts = {}
  local i = 1
  while i <= #msg do
    parts[#parts + 1] = msg:sub(i, i + CHUNK - 1)
    i = i + CHUNK
  end
  for k, part in ipairs(parts) do
    local m = R41.PROTO .. SEP .. "M" .. SEP .. mid .. SEP .. k .. SEP .. #parts .. SEP .. part
    queue[#queue + 1] = { msg = m, chan = chan, target = target }
  end
end

function R41.Pump()
  local t = GetTime and GetTime() or now()
  if lastTick > 0 then
    tokens = math.min(8, tokens + (t - lastTick))
  end
  lastTick = t
  if t < pauseUntil then return end
  local sentThisTick = 0
  while queue[1] and sentThisTick < 4 do
    local e = queue[1]
    local isGuild = e.chan ~= "WHISPER"
    if isGuild and tokens < 1 then return end
    local res = rawSend(e.msg, e.chan, e.target)
    if resultOk(res) then
      table.remove(queue, 1)
      if isGuild then tokens = tokens - 1 end
      sentThisTick = sentThisTick + 1
    elseif res == 11 then
      -- 副本首領戰 / 傳奇+ / PvP 中，暫停一下再試
      pauseUntil = t + 15
      R41.Debug("插件訊息被鎖定，15 秒後再送")
      return
    elseif res == 3 or res == 8 then
      tokens = 0
      pauseUntil = t + 2
      return
    else
      R41.Debug("送不出去，代碼 " .. tostring(res))
      table.remove(queue, 1)
    end
  end
end

function R41.QueueSize() return #queue end

local function buildMsg(fields)
  local parts = { R41.PROTO }
  for i = 1, #fields do parts[#parts + 1] = tostring(fields[i] == nil and "" or fields[i]) end
  return table.concat(parts, SEP)
end

local function sendGuild(fields)
  if not IsInGuild or not IsInGuild() then return end
  enqueue(buildMsg(fields), "GUILD")
end

local function sendWhisper(fields, target)
  enqueue(buildMsg(fields), "WHISPER", target)
end

-- 給其他檔案用
R41.SendGuild = sendGuild
R41.SendWhisper = sendWhisper
function R41.SendGroup(fields)
  local chan
  if IsInRaid and IsInRaid() then chan = "RAID"
  elseif IsInGroup and IsInGroup() then chan = "PARTY" end
  if not chan then return false end
  enqueue(buildMsg(fields), chan)
  return true
end

---------------------------------------------------------------------------
-- 物件 <-> 欄位
---------------------------------------------------------------------------
local function postFields(p)
  return { "P", p.id, p.author, p.cat, enc(p.title), enc(p.body), p.created, p.u, p.deleted and 1 or 0 }
end

local function raidFields(r)
  return { "R", r.id, r.leader, enc(r.title), enc(r.when), r.need.T, r.need.H, r.need.D,
           r.created, r.u, r.closed and 1 or 0, enc(r.note), r.start or 0 }
end

local function signupFields(raidId, s)
  return { "S", raidId, s.name, s.role, s.class or "", s.t, s.u, s.st or "Y" }
end

local function noticeFields(n)
  return { "N", n.author, n.u, enc(n.text), enc(n.events) }
end

---------------------------------------------------------------------------
-- 合併（後寫的贏）
---------------------------------------------------------------------------
R41.listeners = {}
function R41.OnChange(fn) R41.listeners[#R41.listeners + 1] = fn end
local function changed(kind, data)
  for _, fn in ipairs(R41.listeners) do
    local ok, err = pcall(fn, kind, data)
    if not ok then R41.Debug("畫面更新出錯：" .. tostring(err)) end
  end
end
R41.Changed = changed

local pending = {}   -- 等公會名單載入後再判斷的訊息

local function applyPost(f, sender, relay)
  local id, author = f[2], norm(f[3])
  if not id or id == "" or not author then return end
  local u = tonumber(f[8]) or 0
  local deleted = f[9] == "1"
  if not relay and sender ~= author then
    -- 不是本人：只有幹部可以刪
    if not (deleted and R41.IsOfficer(sender)) then
      if R41.RankOf(sender) == nil then pending[#pending + 1] = { f, sender, relay, "P" } end
      return
    end
  end
  local cat = clean(f[4], 10)
  local ok = false
  for _, c in ipairs(R41.CATS) do if c == cat then ok = true end end
  if not ok then cat = "其他" end
  local old = R41.db.posts[id]
  if old and (old.u or 0) >= u then return end
  local created = tonumber(f[7]) or u
  if created + R41.POST_TTL < now() then return end
  R41.db.posts[id] = {
    id = id, author = author, cat = cat,
    title = clean(dec(f[5]), R41.MAX_TITLE),
    body = clean(dec(f[6]), R41.MAX_BODY),
    created = created, u = u, deleted = deleted or nil,
  }
  changed("posts")
  if not old and not relay and not deleted and author ~= me() then changed("newpost", R41.db.posts[id]) end
end

local function applyRaid(f, sender, relay)
  local id, leader = f[2], norm(f[3])
  if not id or id == "" or not leader then return end
  local u = tonumber(f[10]) or 0
  if not relay and sender ~= leader and not R41.IsOfficer(sender) then
    if R41.RankOf(sender) == nil then pending[#pending + 1] = { f, sender, relay, "R" } end
    return
  end
  local old = R41.db.raids[id]
  if old and (old.u or 0) >= u then return end
  local created = tonumber(f[9]) or u
  local start = tonumber(f[13]) or 0
  if start < 0 or start > now() + 10 * 86400 then start = 0 end
  if R41.RaidExpiry({ created = created, start = start }) < now() then return end
  local function n(x, max) x = math.floor(tonumber(x) or 0); if x < 0 then x = 0 end; if x > max then x = max end; return x end
  R41.db.raids[id] = {
    id = id, leader = leader,
    title = clean(dec(f[4]), R41.MAX_TITLE),
    when = clean(dec(f[5]), 20),
    need = { T = n(f[6], 10), H = n(f[7], 15), D = n(f[8], 35) },
    created = created, u = u, closed = (f[11] == "1") or nil,
    note = clean(dec(f[12]), R41.MAX_BODY),
    start = (start > 0) and start or nil,
    signups = old and old.signups or {},
  }
  changed("raids")
  if not old and not relay and leader ~= me() then changed("newraid", R41.db.raids[id]) end
end

local function applySignup(f, sender, relay)
  local raidId, name, role = f[2], norm(f[3]), f[4]
  local r = R41.db.raids[raidId]
  if not name then return end
  if not r then
    -- 團還沒收到，先記著
    pending[#pending + 1] = { f, sender, relay, "S", tries = 0 }
    return
  end
  if role ~= "T" and role ~= "H" and role ~= "D" and role ~= "X" then return end
  if not relay and sender ~= name and sender ~= r.leader and not R41.IsOfficer(sender) then return end
  local u = tonumber(f[7]) or 0
  r.signups = r.signups or {}
  local old = r.signups[name]
  if old and (old.u or 0) >= u then return end
  local wasMain = R41.InMainSlot and R41.InMainSlot(r, me())
  local st = f[8]
  if st ~= "Y" and st ~= "M" and st ~= "L" then st = "Y" end
  r.signups[name] = { name = name, role = role, class = clean(f[5], 20), t = tonumber(f[6]) or u, u = u, st = st }
  changed("raids")
  if r.leader == me() and role ~= "X" and (not old or old.role ~= role or old.st ~= st) then
    R41.Print(string.format("%s 報名了你的團「%s」：%s（%s）", name, r.title, R41.ROLE_NAME[role], R41.STATUS_NAME[st]))
    local full = R41.IsFull(r)
    if full then
      R41.Print("|cff00ff00「" .. r.title .. "」人數到齊了！|r 打開 /r41 按「邀請」就能組人。")
      if not relay then R41.PlaySfx("full") end
    elseif not relay then
      R41.PlaySfx("signup")
    end
  end
  if wasMain == false and name ~= me() and R41.InMainSlot(r, me()) and not r.closed then
    R41.Print("|cff00ff00你在「" .. r.title .. "」從候補補上正取了！|r")
    if not relay then R41.PlaySfx("promoted") end
  end
end

local applyNoticeInner
local function applyNotice(f, sender, relay)
  local before = R41.db.notice and R41.db.notice.u or 0
  applyNoticeInner(f, sender, relay)
  local n = R41.db.notice
  if not relay and n and (n.u or 0) > before and n.author ~= me() then R41.PlaySfx("notice") end
end
applyNoticeInner = function(f, sender, relay)
  local author = norm(f[2])
  if not author then return end
  if not relay and sender ~= author then return end
  if not R41.IsOfficer(author) then
    if R41.RankOf(author) == nil then pending[#pending + 1] = { f, sender, relay, "N" } end
    return
  end
  local u = tonumber(f[3]) or 0
  local old = R41.db.notice
  if old and (old.u or 0) >= u then return end
  R41.db.notice = {
    author = author, u = u,
    text = clean(dec(f[4]), R41.MAX_NOTICE, true),
    events = clean(dec(f[5]), R41.MAX_EVENTS, true),
  }
  changed("notice")
end

local appliers = { P = applyPost, R = applyRaid, S = applySignup, N = applyNotice }

function R41.RetryPending()
  if #pending == 0 then return end
  local list = pending
  pending = {}
  for _, e in ipairs(list) do
    e.tries = (e.tries or 0) + 1
    if e.tries <= 3 then
      local before = #pending
      appliers[e[4]](e[1], e[2], e[3])
      -- 再失敗就留著，最多試 3 次
      if #pending > before then pending[#pending].tries = e.tries end
    end
  end
end

---------------------------------------------------------------------------
-- 同步：上線時問一次，線上的一個人用密語回傳
---------------------------------------------------------------------------
local served = {}     -- 誰已經被別人回應過
local syncFrom = nil  -- 第一個認領幫我同步的人
local syncOpenUntil = 0
local scheduled = {}

local function sendAllSince(target, since)
  local db = R41.db
  local count = 0
  if db.notice and (db.notice.u or 0) > since then
    sendWhisper(noticeFields(db.notice), target); count = count + 1
  end
  for _, p in pairs(db.posts) do
    if (p.u or 0) > since then sendWhisper(postFields(p), target); count = count + 1 end
  end
  for _, r in pairs(db.raids) do
    local any = (r.u or 0) > since
    for _, s in pairs(r.signups or {}) do if (s.u or 0) > since then any = true end end
    if any then
      sendWhisper(raidFields(r), target); count = count + 1
      for _, s in pairs(r.signups or {}) do sendWhisper(signupFields(r.id, s), target); count = count + 1 end
    end
  end
  R41.Debug("回傳 " .. count .. " 筆給 " .. target)
end

local function onSyncRequest(sender, fullSender, since)
  if sender == me() then return end
  since = tonumber(since) or 0
  if R41.MaxUpdated() <= since then return end
  if scheduled[sender] then return end
  scheduled[sender] = true
  local delay = 1 + math.random() * 5
  C_Timer.After(delay, function()
    scheduled[sender] = nil
    if served[sender] and served[sender] > now() - 30 then return end
    served[sender] = now()
    sendGuild({ "B", sender })
    sendAllSince(fullSender, since)
  end)
end

function R41.RequestSync()
  if not IsInGuild or not IsInGuild() then return end
  local since = R41.MaxUpdated() - 3600
  local floor = now() - R41.POST_TTL
  if since < floor then since = floor end
  if since < 0 then since = 0 end
  syncFrom = nil
  syncOpenUntil = now() + 90
  sendGuild({ "Q", since })
  R41.Debug("要求同步，從 " .. since)
end

---------------------------------------------------------------------------
-- 誰有裝插件（報到）
-- 登入時在公會插件頻道說一聲「我在，版本 x」並問大家；
-- 收到問的人，隨機等 1~8 秒用密語回自己的版本（同一個人 60 秒內只回一次）。
-- 不帶公會階級。
---------------------------------------------------------------------------
R41.users = {}             -- 這次上線收到的報到：名字 -> { v = 版本, c = 職業, t = 時間 }
R41.HELLO_GAP = 60         -- 手動重新整理、回覆同一個人的最短間隔（秒）
local helloReplied = {}    -- 名字 -> 上次回他的時間
local helloPending = {}
local lastHello = -1e9
local newerNoticed = false

local function myClass()
  if not UnitClass then return "" end
  local _, c = UnitClass("player")
  return type(c) == "string" and c or ""
end

local function verNums(v)
  local t = {}
  for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
  return t
end

-- a < b 回 -1，相同回 0，a > b 回 1
function R41.CompareVersion(a, b)
  local x, y = verNums(a), verNums(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p < q and -1 or 1 end
  end
  return 0
end

local function cleanVer(v)
  v = tostring(v or ""):sub(1, 16)
  if not v:match("^%d+[%w%.%-]*$") then return "?" end
  return v
end

local function noteUser(name, ver, cls)
  if not name or name == "" then return end
  ver = cleanVer(ver)
  cls = tostring(cls or ""):match("^%u+$") or ""
  R41.users[name] = { v = ver, c = cls, t = now() }
  local db = R41.db
  if db then
    db.users = db.users or {}
    db.users[name] = { v = ver, t = now() }
  end
  if name ~= me() and ver ~= "?" and R41.CompareVersion(ver, R41.VERSION) > 0 then
    if not R41.newestSeen or R41.CompareVersion(ver, R41.newestSeen) > 0 then R41.newestSeen = ver end
    if not newerNoticed then
      -- 每次上線只提醒一次
      newerNoticed = true
      R41.Print("有新版 R41（" .. ver .. "），請到 " .. R41.SITE .. "/addon 下載。你現在是 " .. R41.VERSION .. "。")
      changed("newer", ver)
    end
  end
  changed("users", name)
end

local function helloFields(ask)
  return { "H", R41.VERSION, ask and "?" or "", myClass() }
end

-- 在公會插件頻道報到並問大家（60 秒內只能一次）。回傳 true，或 false + 還要等幾秒
function R41.RefreshUsers()
  local t = now()
  if t - lastHello < R41.HELLO_GAP then
    return false, math.ceil(R41.HELLO_GAP - (t - lastHello))
  end
  lastHello = t
  noteUser(me(), R41.VERSION, myClass())
  sendGuild(helloFields(true))
  return true
end

local function onHello(f, sender, fullSender, relay)
  if sender == me() then return end
  noteUser(sender, f[2], f[4])
  if f[3] ~= "?" or relay then return end
  if helloPending[sender] then return end
  if helloReplied[sender] and now() - helloReplied[sender] < R41.HELLO_GAP then return end
  helloPending[sender] = true
  C_Timer.After(1 + math.random() * 7, function()
    helloPending[sender] = nil
    helloReplied[sender] = now()
    sendWhisper(helloFields(false), fullSender)
  end)
end

-- 現在線上、有裝插件的人（含自己）。依名字排序。
function R41.AddonUsers()
  local list, seen = {}, {}
  local haveRoster = next(R41.online) ~= nil
  local mine = me()
  local function add(name, u)
    if seen[name] then return end
    seen[name] = true
    local c = (u.c ~= "" and u.c) or R41.rosterClass[name] or ""
    local cmp = (u.v == "?") and -1 or R41.CompareVersion(u.v, R41.VERSION)
    list[#list + 1] = { name = name, v = u.v, c = c, me = (name == mine), old = cmp < 0, newer = cmp > 0 }
  end
  if mine then add(mine, { v = R41.VERSION, c = myClass() }) end
  for name, u in pairs(R41.users) do
    -- 名單說在線上，或是名單更新之後才報到的（剛上線、名單還沒跟上）
    if not haveRoster or R41.online[name] or (u.t or 0) > (R41.rosterAt or 0) then add(name, u) end
  end
  table.sort(list, function(a, b)
    if a.me ~= b.me then return a.me end
    return a.name < b.name
  end)
  return list
end

-- 最近幾天出現過、有裝插件的人數（只算這台電腦看過的）
function R41.RecentUserCount(days)
  local db = R41.db
  if not db or not db.users then return 0 end
  local since, n = now() - (days or 7) * 86400, 0
  for _, u in pairs(db.users) do if (u.t or 0) >= since then n = n + 1 end end
  return n
end

function R41.PruneUsers()
  local db = R41.db
  if not db or not db.users then return end
  local old = now() - 30 * 86400
  for k, u in pairs(db.users) do if (u.t or 0) < old then db.users[k] = nil end end
end

---------------------------------------------------------------------------
-- 收訊
---------------------------------------------------------------------------
local chunks = {}

R41.kinds = {}          -- 其他檔案加的訊息種類：種類 -> function(f, sender, fullSender, chan)
R41.whisperKinds = {}   -- 可以用密語收的種類：種類 -> function(sender) 回傳要不要收
R41.groupKinds = {}     -- 可以在隊伍／團隊頻道收的種類：種類 -> true
R41.fullOf = {}         -- 名字 -> 對方傳訊時的完整名字（密語回覆用）

local function handle(msg, sender, fullSender, relay, chan)
  local f = split(msg)
  if f[1] ~= R41.PROTO then return end
  table.remove(f, 1)
  local kind = f[1]
  if kind == "Q" then
    onSyncRequest(sender, fullSender, f[2])
  elseif kind == "H" then
    onHello(f, sender, fullSender, relay)
  elseif kind == "B" then
    local who = norm(f[2])
    if who then served[who] = now() end
    if who == me() and not syncFrom and now() < syncOpenUntil then syncFrom = sender end
  elseif appliers[kind] then
    appliers[kind](f, sender, relay)
  elseif R41.kinds[kind] then
    R41.kinds[kind](f, sender, fullSender, chan)
  end
end

local function addChunk(sender, mid, idx, total, part)
  idx, total = tonumber(idx), tonumber(total)
  if not idx or not total or total > 20 or idx < 1 or idx > total then return nil end
  local key = sender .. ":" .. mid
  local c = chunks[key]
  if not c then
    -- 太久沒收齊的就丟掉
    local t, n = now(), 0
    for k, v in pairs(chunks) do
      if t - (v.t or 0) > 120 then chunks[k] = nil else n = n + 1 end
    end
    if n >= 60 then return nil end
    c = { n = 0, total = total, parts = {}, t = t }
    chunks[key] = c
  end
  if not c.parts[idx] then c.parts[idx] = part; c.n = c.n + 1 end
  if c.n == c.total then
    chunks[key] = nil
    return table.concat(c.parts)
  end
  return nil
end

local CHUNK_PAT = "^" .. R41.PROTO .. "\tM\t(%x+)\t(%d+)\t(%d+)\t(.*)$"
local KIND_PAT = "^" .. R41.PROTO .. "\t(%w+)"

function R41.OnAddonMessage(prefix, msg, chan, fullSender)
  if prefix ~= R41.PREFIX then return end
  if issecretvalue and (issecretvalue(msg) or issecretvalue(fullSender) or issecretvalue(chan)) then return end
  if type(msg) ~= "string" or type(fullSender) ~= "string" then return end
  local sender = norm(fullSender)
  if not sender then return end
  if chan == "PARTY" or chan == "RAID" or chan == "INSTANCE_CHAT" then
    -- 隊伍頻道只收特定種類（例如團長查龍火護符），不分段
    local kind = msg:match(KIND_PAT)
    if kind and R41.groupKinds[kind] then handle(msg, sender, fullSender, false, chan) end
    return
  end
  if chan ~= "GUILD" and chan ~= "WHISPER" then return end
  if chan == "GUILD" then
    R41.fullOf[sender] = fullSender
    local mid, idx, total, part = msg:match(CHUNK_PAT)
    if mid then
      local whole = addChunk(sender, mid, idx, total, part)
      if whole then handle(whole, sender, fullSender, false, chan) end
      return
    end
    handle(msg, sender, fullSender, false, chan)
    return
  end
  -- 以下是密語
  if msg:match("^" .. R41.PROTO .. "\tH\t") then
    -- 報到的回覆：公會成員密我的就收（名單還沒載入時先收）
    if R41.IsMember(sender) or next(R41.rank) == nil then
      R41.fullOf[sender] = fullSender
      handle(msg, sender, fullSender, true, chan)
    end
    return
  end
  local kind = msg:match(KIND_PAT)
  if kind == "M" then
    -- 分段的密語：先確認對方是可以收的人，收齊再看內容
    local mid, idx, total, part = msg:match(CHUNK_PAT)
    if not mid then return end
    local okSender = R41.IsMember(sender) or (R41.whisperFrom and R41.whisperFrom(sender))
    if not okSender then return end
    msg = addChunk(sender, mid, idx, total, part)
    if not msg then return end
    kind = msg:match(KIND_PAT)
  end
  local accept = kind and R41.whisperKinds[kind]
  if accept then
    if accept(sender) then
      R41.fullOf[sender] = fullSender
      handle(msg, sender, fullSender, true, chan)
    end
    return
  end
  -- 其他密語只收「剛剛認領幫我同步的那個人」送來的資料
  if now() >= syncOpenUntil then return end
  if not syncFrom and R41.IsMember(sender) then syncFrom = sender end
  if syncFrom ~= sender then return end
  handle(msg, sender, fullSender, true, chan)
end

---------------------------------------------------------------------------
-- 自己的操作
---------------------------------------------------------------------------
function R41.CreatePost(cat, title, body)
  title = clean(title, R41.MAX_TITLE)
  if title == "" then return false, "請填標題" end
  local t = now()
  local p = { id = newId(), author = me(), cat = cat or "其他", title = title,
              body = clean(body, R41.MAX_BODY), created = t, u = t }
  R41.db.posts[p.id] = p
  sendGuild(postFields(p))
  changed("posts")
  return true
end

function R41.DeletePost(id)
  local p = R41.db.posts[id]
  if not p then return end
  if p.author ~= me() and not R41.IsOfficer() then return false, "只有發文的人或幹部可以刪" end
  p.deleted = true
  p.u = math.max(now(), (p.u or 0) + 1)
  sendGuild(postFields(p))
  changed("posts")
  return true
end

function R41.CreateRaid(title, start, nT, nH, nD, note)
  title = clean(title, R41.MAX_TITLE)
  if title == "" then return false, "請填團名" end
  start = math.floor(tonumber(start) or 0)
  if start <= 0 then return false, "請選開團時間" end
  if start < now() - 300 then return false, "開團時間已經過了" end
  if start > now() + 8 * 86400 then return false, "只能開 7 天內的團" end
  nT, nH, nD = tonumber(nT) or 0, tonumber(nH) or 0, tonumber(nD) or 0
  if nT + nH + nD < 2 then return false, "人數太少" end
  if nT + nH + nD > 40 then return false, "最多 40 人" end
  local t = now()
  local r = { id = newId(), leader = me(), title = title, when = R41.FormatTime(start), start = start,
              need = { T = nT, H = nH, D = nD }, created = t, u = t,
              note = clean(note, R41.MAX_BODY), signups = {} }
  R41.db.raids[r.id] = r
  sendGuild(raidFields(r))
  changed("raids")
  return true
end

function R41.CloseRaid(id)
  local r = R41.db.raids[id]
  if not r then return end
  if r.leader ~= me() and not R41.IsOfficer() then return false, "只有團長或幹部可以關團" end
  r.closed = true
  r.u = math.max(now(), (r.u or 0) + 1)
  sendGuild(raidFields(r))
  changed("raids")
  return true
end

function R41.SetSignup(raidId, name, role, st)
  local r = R41.db.raids[raidId]
  if not r then return end
  name = norm(name) or me()
  if name ~= me() and r.leader ~= me() and not R41.IsOfficer() then return false, "沒有權限" end
  if r.closed and role ~= "X" then return false, "這團已經關了" end
  r.signups = r.signups or {}
  local old = r.signups[name]
  local t = now()
  local class = ""
  if name == me() then
    local _, cls = UnitClass("player")
    class = cls or ""
  elseif old then
    class = old.class or ""
  end
  if st ~= "Y" and st ~= "M" and st ~= "L" then st = (old and old.st) or "Y" end
  local s = { name = name, role = role, class = class, st = st,
              t = (old and old.role == role and old.t) or t,
              u = math.max(t, old and (old.u or 0) + 1 or 0) }
  r.signups[name] = s
  sendGuild(signupFields(raidId, s))
  changed("raids")
  return true
end

function R41.SetNotice(text, events)
  if not R41.IsOfficer() then return false, "只有幹部可以改公告" end
  local t = now()
  local n = { author = me(), u = math.max(t, R41.db.notice and (R41.db.notice.u or 0) + 1 or 0),
              text = clean(text, R41.MAX_NOTICE, true), events = clean(events, R41.MAX_EVENTS, true) }
  R41.db.notice = n
  sendGuild(noticeFields(n))
  changed("notice")
  return true
end

-- 依報名先後排出正取與候補
function R41.Roster(r)
  local byRole = { T = {}, H = {}, D = {} }
  for _, s in pairs(r.signups or {}) do
    if byRole[s.role] then table.insert(byRole[s.role], s) end
  end
  local result = {}
  for _, role in ipairs(R41.ROLES) do
    local list = byRole[role]
    -- 「會來」「晚到」先排，「可能」排後面；同一種照報名先後
    local function w(s) return (s.st == "M") and 1 or 0 end
    table.sort(list, function(a, b)
      if w(a) ~= w(b) then return w(a) < w(b) end
      if a.t == b.t then return a.name < b.name end
      return a.t < b.t
    end)
    local need = r.need[role] or 0
    local main, wait = {}, {}
    for i, s in ipairs(list) do
      if i <= need then main[#main + 1] = s else wait[#wait + 1] = s end
    end
    result[role] = { main = main, wait = wait, need = need }
  end
  return result
end

function R41.IsFull(r)
  local ro = R41.Roster(r)
  for _, role in ipairs(R41.ROLES) do
    if #ro[role].main < ro[role].need then return false end
  end
  return true
end

-- 邀請正取的人（要按鈕觸發）
R41.pendingRaidConvert = false
function R41.InviteRoster(raidId)
  local r = R41.db.raids[raidId]
  if not r then return end
  local ro = R41.Roster(r)
  local names = {}
  for _, role in ipairs(R41.ROLES) do
    for _, s in ipairs(ro[role].main) do
      if s.name ~= me() then names[#names + 1] = s.name end
    end
  end
  if #names == 0 then R41.Print("還沒有人可以邀請"); return end
  if #names + 1 > 5 and not (IsInRaid and IsInRaid()) then R41.pendingRaidConvert = true end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  for _, n in ipairs(names) do
    if UnitInParty and UnitInParty(n) then
      -- 已在隊伍
    else
      invite(n)
    end
  end
  R41.Print("已送出 " .. #names .. " 個邀請。超過 5 人時，第一個人進隊後會自動轉成團隊。")
end

---------------------------------------------------------------------------
-- 團前提醒
---------------------------------------------------------------------------
-- 這個人現在是不是正取：true 正取、false 候補、nil 沒報名
function R41.InMainSlot(r, name)
  local s = r.signups and r.signups[name]
  if not s or s.role == "X" then return nil end
  local ro = R41.Roster(r)
  local slot = ro[s.role]
  if not slot then return nil end
  for _, m in ipairs(slot.main) do if m.name == name then return true end end
  return false
end

function R41.MySignup(r)
  local s = r.signups and r.signups[me()]
  if s and s.role ~= "X" then return s end
end

function R41.CheckReminders()
  local db = R41.db
  if not db then return end
  db.reminded = db.reminded or {}
  local t = now()
  local bestStage = 0      -- 同時有好幾團要提醒時，只響最急的那一聲
  for id, r in pairs(db.raids) do
    local done = db.reminded[id]
    if done == true then done = 1 end
    done = tonumber(done) or 0
    if r.start and not r.closed and done < 3 and (r.leader == me() or R41.MySignup(r)) then
      local left = r.start - t
      -- 三段：15 分鐘前、5 分鐘前、開打時間到；跳過的段落只響最新那一段
      local stage = 0
      if left <= 0 and left > -600 then stage = 3
      elseif left > 0 and left <= 300 then stage = 2
      elseif left > 300 and left <= R41.REMIND_BEFORE then stage = 1 end
      if stage > done then
        db.reminded[id] = stage
        local mins = math.max(0, math.ceil(left / 60))
        local msg = string.format("「%s」%s開打（%s）", r.title,
          (stage < 3 and mins > 0) and (mins .. " 分鐘後") or "現在", R41.FormatTime(r.start))
        R41.Print("|cffff8000" .. msg .. "|r")
        if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
          pcall(RaidNotice_AddMessage, RaidWarningFrame, "R41：" .. msg, ChatTypeInfo["RAID_WARNING"])
        end
        if stage > bestStage then bestStage = stage end
        changed("remind", r)
      end
    end
  end
  for id in pairs(db.reminded) do if not db.raids[id] then db.reminded[id] = nil end end
  if bestStage > 0 then R41.PlaySfx(bestStage == 1 and "remind15" or bestStage == 2 and "remind5" or "start") end
end

function R41.RaidWhen(r)
  if r and r.start then return R41.FormatTime(r.start) end
  return (r and r.when) or ""
end

---------------------------------------------------------------------------
-- 密語 inv 自動邀請
---------------------------------------------------------------------------
R41.INV_WORDS = { ["inv"] = true, ["邀"] = true, ["邀請"] = true, ["+1"] = true }

function R41.OnWhisper(text, fullSender)
  if issecretvalue and (issecretvalue(text) or issecretvalue(fullSender)) then return end
  if type(text) ~= "string" or type(fullSender) ~= "string" then return end
  if not R41.db or R41.db.autoInvite == false then return end
  local word = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
  if not R41.INV_WORDS[word] then return end
  local sender = norm(fullSender)
  local t = now()
  -- 找我當團長、還開著、而且對方有報名的團（以開打時間最近的為準）
  local best
  for _, r in pairs(R41.db.raids) do
    if r.leader == me() and not r.closed then
      local s = r.signups and r.signups[sender]
      if s and s.role ~= "X" then
        local dist = math.abs((r.start or r.created or t) - t)
        if not best or dist < best.dist then best = { r = r, dist = dist } end
      end
    end
  end
  if not best then
    local mine = false
    for _, r in pairs(R41.db.raids) do if r.leader == me() and not r.closed then mine = true end end
    if mine then R41.Print(sender .. " 密你「" .. word .. "」，但沒有報名你的團，沒有自動邀請。") end
    return false
  end
  if UnitInParty and UnitInParty(sender) then return false end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if not invite then return false end
  local signed = 0
  for _, s in pairs(best.r.signups) do if s.role ~= "X" then signed = signed + 1 end end
  if signed + 1 > 5 and not (IsInRaid and IsInRaid()) then R41.pendingRaidConvert = true end
  local ok = pcall(invite, sender)
  if not ok then R41.Print("遊戲擋下了自動邀請 " .. sender .. "，請手動邀請。"); return false end
  R41.Print("已自動邀請 " .. sender .. "（「" .. best.r.title .. "」報名者）")
  return true
end

---------------------------------------------------------------------------
-- 分裝規則：當隊長、有人進隊時，在隊伍頻道說一次
---------------------------------------------------------------------------
-- 依位元組截斷（不切壞中文字），聊天訊息每行最多 255 位元組
local function bytecut(s, maxBytes)
  if #s <= maxBytes then return s end
  local i = maxBytes
  while i > 0 do
    local c = s:byte(i + 1)
    if not c or c < 0x80 or c >= 0xC0 then break end
    i = i - 1
  end
  return s:sub(1, i)
end

function R41.LootLines()
  local out = {}
  local lines = (R41.db and R41.db.loot and R41.db.loot.lines) or {}
  for _, l in ipairs(lines) do
    l = tostring(l):gsub("|", "／"):gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if l ~= "" then out[#out + 1] = bytecut(l, 250) end
    if #out >= R41.MAX_RULE_LINES then break end
  end
  return out
end

function R41.SetLootLines(text)
  local lines = {}
  for l in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do
    l = l:gsub("^%s+", ""):gsub("%s+$", "")
    if l ~= "" then lines[#lines + 1] = utf8cut(l, R41.MAX_RULE_LINE) end
    if #lines >= R41.MAX_RULE_LINES then break end
  end
  R41.db.loot.lines = lines
  return true
end

function R41.ResetLootLines()
  local lines = {}
  for i, l in ipairs(R41.DEFAULT_RULES) do lines[i] = l end
  R41.db.loot.lines = lines
end

-- 隊伍頻道：一般隊伍 PARTY、團隊 RAID、隨機隊伍 INSTANCE_CHAT
local function groupChannel()
  local home = LE_PARTY_CATEGORY_HOME
  local inst = LE_PARTY_CATEGORY_INSTANCE
  if IsInRaid and IsInRaid() then
    if inst and not IsInRaid(home) then return "INSTANCE_CHAT" end
    return "RAID"
  end
  if IsInGroup and IsInGroup() then
    if inst and home and not IsInGroup(home) then return "INSTANCE_CHAT" end
    return "PARTY"
  end
  return nil
end

-- 現在不能說話的原因（戰鬥中、聊天被鎖），可以說回傳 nil
local function cantTalk()
  if InCombatLockdown and InCombatLockdown() then return "戰鬥中" end
  if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
    local ok, on = pcall(C_ChatInfo.InChatMessagingLockdown)
    if ok and on == true then return "首領戰／聊天限制中" end
  end
  return nil
end

R41.lootBlocked = false

-- 把規則說到隊伍頻道。manual = 玩家自己按按鈕或打指令
function R41.PostLootRules(manual)
  local chan = groupChannel()
  if not chan then
    if manual then R41.Print("你不在隊伍裡，沒有發出分裝規則。") end
    return false, "not_in_group"
  end
  local why = cantTalk()
  if why then
    if manual then R41.Print("現在" .. why .. "，等一下再發。") end
    return false, "busy"
  end
  local lines = R41.LootLines()
  if #lines == 0 then
    if manual then R41.Print("分裝規則是空的，先到「分裝規則」分頁寫好。") end
    return false, "empty"
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send then return false, "no_api" end
  R41.lootBlocked = false
  local okAll = true
  for i, l in ipairs(lines) do
    local function say()
      local ok = pcall(send, l, chan)
      if not ok then okAll = false end
      if (not ok or R41.lootBlocked) and i == #lines then
        R41.Print("遊戲沒讓插件自己發話。請按「分裝規則」分頁的「發到隊伍」，或打 /r41 規則。")
      end
    end
    -- 第一行馬上說（按按鈕時還算是玩家的點擊），後面每行隔 0.4 秒，避免洗頻
    if i == 1 then say() else C_Timer.After((i - 1) * 0.4, say) end
  end
  return okAll
end

-- 自動：自己當隊長、隊伍裡有別人時，同一個隊伍只說一次
local lootState = { posted = false, waiting = false, tries = 0 }
R41.lootState = lootState

local function lootEligible()
  local db = R41.db
  if not db or not db.loot or not db.loot.on then return false end
  if not (IsInGroup and IsInGroup()) then return false end
  if not (UnitIsGroupLeader and UnitIsGroupLeader("player")) then return false end
  if (GetNumGroupMembers and GetNumGroupMembers() or 0) < 2 then return false end
  if IsInRaid and IsInRaid() and not db.loot.inRaid then return false end
  return true
end

local function lootTry()
  lootState.waiting = false
  if lootState.posted or not lootEligible() then return end
  if cantTalk() then
    lootState.tries = lootState.tries + 1
    if lootState.tries <= 30 then          -- 每 10 秒再試，最多 5 分鐘
      lootState.waiting = true
      C_Timer.After(10, lootTry)
    end
    return
  end
  lootState.posted = true
  R41.PostLootRules(false)
end

function R41.OnGroupChanged()
  if not (IsInGroup and IsInGroup()) then
    lootState.posted = false            -- 隊伍散了，下次組隊再說一次
    lootState.tries = 0
    return
  end
  if lootState.posted or lootState.waiting then return end
  if not lootEligible() then return end
  -- 等 3 秒，讓同時進來的人一起看到，只說一次
  lootState.waiting = true
  C_Timer.After(3, lootTry)
end

---------------------------------------------------------------------------
-- DKP（預留）：資料放在 R41DB.dkp，同步訊息類型保留 "K"（加減分）和 "KL"（紀錄）。
-- 怎麼加分、怎麼扣分、要不要衰減、誰能改，等會長決定後再寫。
---------------------------------------------------------------------------
R41.DKP_RESERVED = { "K", "KL" }
function R41.DKPReady() return false end

---------------------------------------------------------------------------
-- 事件
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
R41.eventFrame = ev
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("GUILD_ROSTER_UPDATE")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("CHAT_MSG_WHISPER")
ev:RegisterEvent("PARTY_LEADER_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("ADDON_ACTION_BLOCKED")
ev:RegisterEvent("ADDON_ACTION_FORBIDDEN")

local synced = false

ev:SetScript("OnEvent", function(self, event, ...)
  if event == "ADDON_LOADED" then
    local name = ...
    if name ~= ADDON_NAME then return end
    initDB()
    R41.Prune()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
      C_ChatInfo.RegisterAddonMessagePrefix(R41.PREFIX)
    elseif RegisterAddonMessagePrefix then
      RegisterAddonMessagePrefix(R41.PREFIX)
    end
    C_Timer.NewTicker(0.25, R41.Pump)
    C_Timer.NewTicker(300, function() R41.Prune(); changed("prune") end)
    C_Timer.NewTicker(20, R41.CheckReminders)
  elseif event == "PLAYER_ENTERING_WORLD" then
    local isLogin, isReload = ...
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
    elseif GuildRoster then GuildRoster() end
    if not synced then
      synced = true
      R41.MarkLogin()
      C_Timer.After(10, R41.RequestSync)
      C_Timer.After(14, function() R41.RefreshUsers() end)
      if isLogin or isReload then
        C_Timer.After(8, function() if R41.ShowLoginPopup then R41.ShowLoginPopup() end end)
      end
    end
  elseif event == "CHAT_MSG_ADDON" then
    local prefix, msg, chan, sender = ...
    R41.OnAddonMessage(prefix, msg, chan, sender)
  elseif event == "CHAT_MSG_WHISPER" then
    local text, sender = ...
    R41.OnWhisper(text, sender)
  elseif event == "GUILD_ROSTER_UPDATE" then
    R41.RefreshRoster()
    changed("roster")
    R41.RetryPending()
  elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
    local who, fn = ...
    if who == ADDON_NAME then
      R41.Debug(event .. " " .. tostring(fn))
      if type(fn) == "string" and fn:find("SendChatMessage", 1, true) then R41.lootBlocked = true end
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    R41.OnCombatEnd()
  elseif event == "PARTY_LEADER_CHANGED" then
    R41.OnGroupChanged()
  elseif event == "GROUP_ROSTER_UPDATE" then
    R41.OnGroupChanged()
    if R41.pendingRaidConvert and not IsInRaid() and GetNumGroupMembers() >= 2 then
      R41.pendingRaidConvert = false
      local convert = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
      if convert then pcall(convert) end
    end
  end
end)

ns.R41 = R41
