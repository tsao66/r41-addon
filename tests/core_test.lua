local ADDON_DIR = arg[1]
local clock = 1000000
local timers = {}
local function schedule(t, fn) timers[#timers+1] = {t=t, fn=fn} end
local clients, bus = {}, {}
local offline = {}
local roster = { {"Aa 甲-R",0,"WARRIOR"}, {"Bb 乙-R",3,"PRIEST"}, {"Cc 丙-R",1,"DRUID"}, {"Dd 丁-R",3,"MAGE"} }
local rankFlags = { [1]={[12]=true,[13]=true}, [2]={[12]=true}, [3]={}, [4]={} }

local function makeEnv(name)
  local env = {}
  setmetatable(env, {__index=_G})
  env._G = env
  env.GetServerTime = function() return math.floor(clock) end
  env.GetTime = function() return clock end
  env.UnitName = function() if env.unitName2 then return env.unitName2[1], env.unitName2[2] end local a,b = name:match("^(%S+) (.+)$"); if a then return a,b end return name end
  env.date = os.date
  env.time = os.time
  env.chat = {}
  env.SendChatMessage = function(msg, chan) assert(#msg <= 255, "chat too long "..#msg); env.chat[#env.chat+1] = {msg=msg, chan=chan} end
  env.invited = {}
  env.C_PartyInfo = { InviteUnit = function(n) env.invited[#env.invited+1] = n end }
  env.IsInGroup = function() return env.groupN and env.groupN >= 2 end
  env.UnitIsGroupLeader = function() return env.leader == true end
  env.InCombatLockdown = function() return env.combat == true end
  env.UnitClass = function() for _, r in ipairs(roster) do if r[1] == name.."-R" then return "x", r[3] end end return "x", "DRUID" end
  env.GetNormalizedRealmName = function() return "R" end
  env.Ambiguate = function(n) return (n:gsub("%-R$","")) end
  env.IsInGuild = function() return true end
  env.GetNumGuildMembers = function() return #roster end
  env.GetGuildRosterInfo = function(i)
    local r = roster[i]; local short = r[1]:gsub("%-R$", "")
    local online = clients[short] ~= nil and not (offline and offline[short])
    return r[1], "rank", r[2], 60, "cls", "zone", "", "", online, 0, r[3]
  end
  env.GetGuildInfo = function() for _, r in ipairs(roster) do if r[1]==name.."-R" then return "G","rank",r[2] end end end
  env.IsGuildLeader = function() return name == "Aa 甲" end
  env.CanEditOfficerNote = function() for _, r in ipairs(roster) do if r[1]==name.."-R" then return rankFlags[r[2]+1][12]==true end end end
  env.C_GuildInfo = { GuildControlGetRankFlags = function(o) return rankFlags[o] or {} end, GuildRoster=function() end }
  env.C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    SendAddonMessage = function(prefix, msg, chan, target)
      assert(#msg <= 255, "too long "..#msg)
      bus[#bus+1] = {from=name, msg=msg, chan=chan, target=target, prefix=prefix}
      return 0
    end }
  env.C_Timer = { After = function(d, fn) schedule(clock + d, fn) end,
                  NewTicker = function(d, fn) local function tick() fn(); schedule(clock + d, tick) end; schedule(clock + d, tick) end }
  local frame
  env.CreateFrame = function() frame = {events={}, RegisterEvent=function(s,e) s.events[e]=true end, SetScript=function(s,k,f) s[k]=f end}; return frame end
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) env.printed[#env.printed+1]=m end }
  env.printed = {}
  env.PlaySound = function() end
  env.SOUNDKIT = { READY_CHECK = 1 }
  env.IsInRaid = function() return false end
  env.GetNumGroupMembers = function() return env.groupN or 0 end
  env.UnitInParty = function() return false end
  env.Enum = { SendAddonMessageResult = { Success = 0 } }
  local ns = {}
  local chunk = assert(loadfile(ADDON_DIR.."/Core.lua"))
  setfenv(chunk, env)
  chunk("R41", ns)
  env.frame = frame
  return env
end

local function fire(c, ev, ...) c.frame.OnEvent(c.frame, ev, ...) end

local function login(name)
  local c = makeEnv(name)
  clients[name] = c
  for n, o in pairs(clients) do if o ~= c then fire(o, "GUILD_ROSTER_UPDATE") end end
  fire(c, "ADDON_LOADED", "R41")
  fire(c, "GUILD_ROSTER_UPDATE")
  fire(c, "PLAYER_ENTERING_WORLD", true, false)
  return c
end

local function run(seconds)
  local stop = clock + seconds
  while clock < stop do
    clock = clock + 0.05
    local due = {}
    for i = #timers, 1, -1 do if timers[i].t <= clock then table.insert(due, timers[i]); table.remove(timers, i) end end
    table.sort(due, function(a,b) return a.t < b.t end)
    for _, t in ipairs(due) do t.fn() end
    local msgs = bus; bus = {}
    for _, m in ipairs(msgs) do
      for n, c in pairs(clients) do
        local deliver = (m.chan == "GUILD") or (m.chan == "WHISPER" and (m.target == n or m.target == n.."-R"))
        if deliver then fire(c, "CHAT_MSG_ADDON", m.prefix, m.msg, m.chan, m.from.."-R") end
      end
    end
  end
end

local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function check(cond, label) print((cond and "PASS " or "FAIL ")..label); if not cond then FAILED=true end end

local A = login("Aa 甲"); local B = login("Bb 乙"); local C = login("Cc 丙")
run(20)
-- officer detection
check(A.R41.IsOfficer() and C.R41.IsOfficer() and not B.R41.IsOfficer(), "self officer detection")
check(B.R41.IsOfficer("Cc 丙") and not A.R41.IsOfficer("Bb 乙"), "other officer detection via rank flags")

-- long post (chunked)
local long = string.rep("找人一起打黑石深淵", 10)
assert(B.R41.CreatePost("副本", "黑石深淵缺補，等級五十五以上，有空來", long))
run(30)
local function onlyPost(c) for _, p in pairs(c.R41.db.posts) do return p end end
local pa = onlyPost(A)
check(pa and pa.author == "Bb 乙" and pa.cat == "副本" and pa.body == B.R41.Cut(long, 80), "chunked post received by A")
check(count(C.R41.db.posts) == 1, "post received by C")

-- raid + signups
assert(A.R41.CreateRaid("熔火之心", clock + 3600, 1, 1, 1, "帶抗火"))
run(5)
local rid = next(A.R41.db.raids)
check(B.R41.db.raids[rid] ~= nil, "raid received by B")
B.R41.SetSignup(rid, "Bb 乙", "H")
C.R41.SetSignup(rid, "Cc 丙", "T")
run(5)
A.R41.SetSignup(rid, "Aa 甲", "D")
run(5)
check(A.R41.IsFull(A.R41.db.raids[rid]), "raid full at leader")
check(C.R41.db.raids[rid].signups["Bb 乙"].role == "H", "signups propagate")
-- B switches to D -> wait list
B.R41.SetSignup(rid, "Bb 乙", "D")
run(5)
local ro = C.R41.Roster(C.R41.db.raids[rid])
check(#ro.D.main == 1 and #ro.D.wait == 1 and ro.D.main[1].name == "Aa 甲", "earlier signup keeps main slot")
check(not C.R41.IsFull(C.R41.db.raids[rid]), "healer slot open after switch")

-- notice permission
local ok = B.R41.SetNotice("hack", "")
check(not ok, "member cannot set notice")
assert(C.R41.SetNotice("週四團練\n記得帶藥", "週四 21:00 熔火之心\n週六 20:00 黑翼"))
run(5)
check(A.R41.db.notice and A.R41.db.notice.text == "週四團練\n記得帶藥", "notice received with newline")
-- spoof: B sends raw notice claiming to be B
B.C_ChatInfo.SendAddonMessage("R41", "1\tN\tBb\t"..(clock+100).."\tspoof\t", "GUILD")
-- spoof: B claims to be Cc 丙
B.C_ChatInfo.SendAddonMessage("R41", "1\tN\tCc\t"..(clock+100).."\tspoof2\t", "GUILD")
run(5)
check(A.R41.db.notice.text == "週四團練\n記得帶藥", "spoofed notices rejected")
-- B tries to delete A's... B tries to close A's raid via raw message
B.C_ChatInfo.SendAddonMessage("R41", "1\tR\t"..rid.."\tAa\tx\ty\t1\t1\t1\t"..clock.."\t"..(clock+200).."\t1\t", "GUILD")
run(5)
check(not A.R41.db.raids[rid].closed, "member cannot close others' raid")
-- officer C deletes B's post
local pid = next(C.R41.db.posts)
assert(C.R41.DeletePost(pid))
run(5)
check(A.R41.db.posts[pid].deleted, "officer delete propagates")
check(not B.R41.DeletePost and true or true, "noop")

-- late login sync
local D = login("Dd 丁")
run(40)
check(count(D.R41.db.posts) == 1 and D.R41.db.posts[pid].deleted, "late joiner got post tombstone")
check(D.R41.db.raids[rid] and count(D.R41.db.raids[rid].signups) == 3, "late joiner got raid + signups")
check(D.R41.db.notice and D.R41.db.notice.author == "Cc 丙", "late joiner got notice")
-- only one responder should claim
print("done")
-- whisper forgery outside sync window
B.C_ChatInfo.SendAddonMessage("R41", "1\tN\tCc\t"..(clock+500).."\tforged\t", "WHISPER", "Aa 甲-R")
run(5)
check(A.R41.db.notice.text ~= "forged", "unsolicited whisper rejected")
-- super admin: rank-3 member Dd 丁 hard-coded as admin on every client
for _, c in pairs(clients) do c.R41.SUPER_ADMINS = { "Dd 丁" } end
check(D.R41.IsOfficer() and A.R41.IsOfficer("Dd 丁") and A.R41.IsSuperAdmin("Dd 丁-R") and A.R41.IsSuperAdmin("Dd丁"), "super admin recognised by name with/without realm")
check(not A.R41.IsOfficer("Bb 乙"), "others still go by rank")
assert(D.R41.SetNotice("最高權限公告", ""))
run(5)
check(A.R41.db.notice.text == "最高權限公告" and C.R41.db.notice.author == "Dd 丁", "super admin notice accepted by others")
assert(A.R41.CreatePost("其他", "A 的需求", ""))
run(5)
local apid; for id, p in pairs(D.R41.db.posts) do if p.author == "Aa 甲" then apid = id end end
assert(D.R41.DeletePost(apid)); run(5)
check(A.R41.db.posts[apid].deleted, "super admin can delete others' post")
assert(D.R41.CloseRaid(rid)); run(5)
check(B.R41.db.raids[rid].closed, "super admin can close others' raid")

-- ===== v0.3.0 =====
-- 名字：UnitName 兩段 → 「主名 次名」；第二段是自己伺服器名時不接
check(A.R41.Me() == "Aa 甲", "me() joins two-part name")
local E = makeEnv("Ee")
E.unitName2 = { "Ee", "R" }
check(E.R41.Me() == "Ee", "second value equal to realm is not joined")
local J = makeEnv("天地 無用")
check(J.R41.Me() == "天地 無用" and J.R41.IsSuperAdmin(), "default super admin 天地 無用 matches own character")
check(J.R41.IsSuperAdmin("天地 無用-某伺服器") and J.R41.IsSuperAdmin("天地無用") and not J.R41.IsSuperAdmin("天地 有用"), "super admin match ignores spaces and realm")
check(A.R41.Norm("  Bb   乙-R ") == "Bb 乙", "norm strips realm and extra spaces")

-- 開團時間、狀態、提醒
local start = clock + 1200
assert(A.R41.CreateRaid("黑翼之巢", start, 1, 1, 2, ""))
run(5)
local rid2; for id, r in pairs(B.R41.db.raids) do if r.title == "黑翼之巢" then rid2 = id end end
check(rid2 and B.R41.db.raids[rid2].start == math.floor(start), "raid start time synced")
check(A.R41.RaidWhen(A.R41.db.raids[rid2]):find("（") ~= nil, "RaidWhen formats start time")
check(not A.R41.CreateRaid("過去的團", clock - 1000, 1, 1, 1, ""), "raid in the past rejected")
B.R41.SetSignup(rid2, "Bb 乙", "D", "M")
run(2)
C.R41.SetSignup(rid2, "Cc 丙", "D", "Y")
run(5)
local ro2 = A.R41.Roster(A.R41.db.raids[rid2])
check(ro2.D.main[1].name == "Cc 丙" and ro2.D.main[2].name == "Bb 乙", "maybe sorts after coming")
check(A.R41.db.raids[rid2].signups["Bb 乙"].st == "M", "status synced")
B.printed = {}
clock = start - 800
run(25)
local reminded = false
for _, m in ipairs(B.printed) do if m:find("黑翼之巢") then reminded = true end end
check(reminded, "signed-up member reminded before start")
local before = #B.printed
run(40)
local again = 0
for i = before + 1, #B.printed do if B.printed[i]:find("黑翼之巢") then again = again + 1 end end
check(again == 0, "reminder only once")

-- 密語 inv
fire(A, "CHAT_MSG_WHISPER", "inv", "Bb 乙-R")
check(A.invited[#A.invited] == "Bb 乙", "whisper inv invites signed-up member")
local n = #A.invited
fire(A, "CHAT_MSG_WHISPER", "inv", "Dd 丁-R")
check(#A.invited == n, "whisper inv ignores non-signed-up")
fire(A, "CHAT_MSG_WHISPER", "你好", "Cc 丙-R")
check(#A.invited == n, "other whispers ignored")
A.R41.db.autoInvite = false
fire(A, "CHAT_MSG_WHISPER", "inv", "Cc 丙-R")
check(#A.invited == n, "auto invite switch off")

-- 分裝規則
local L = makeEnv("Ll 戊")
L.frame.OnEvent(L.frame, "ADDON_LOADED", "R41")
L.leader = true; L.groupN = 2
L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
run(5)
check(#L.chat == 0, "loot rules off by default")
L.R41.db.loot.on = true
L.groupN = 1; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
L.groupN = 2; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
L.groupN = 3; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
run(5)
check(#L.chat == 4 and L.chat[1].chan == "PARTY" and L.chat[1].msg:find("分裝規則"), "rules posted once when group forms")
check(L.chat[4].msg == "紫色裝綁大家全部按「需求」", "purple BoE line is the new short one")
check(not L.chat[4].msg:find("10G"), "no 10G auction text in default")
L.groupN = 4; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
run(5)
check(#L.chat == 4, "no repeat for same group")
L.groupN = 0; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
L.combat = true
L.groupN = 2; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
run(15)
check(#L.chat == 4, "not posted in combat")
L.combat = false
run(15)
check(#L.chat == 8, "posted after combat")
L.groupN = 0; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
L.leader = false
L.groupN = 2; L.frame.OnEvent(L.frame, "GROUP_ROSTER_UPDATE")
run(5)
check(#L.chat == 8, "not leader: silent")
L.R41.SetLootLines(string.rep("很長的規則", 60) .. "\n\n第二行\n三\n四\n五\n六\n七")
check(#L.R41.db.loot.lines == 5, "max 5 lines")
L.R41.PostLootRules(true)
run(5)
local okLen = true
for _, c in ipairs(L.chat) do if #c.msg > 255 then okLen = false end end
check(#L.chat == 13 and okLen, "manual post works when not leader, lines under 255 bytes")
L.groupN = 0
check(not L.R41.PostLootRules(true), "manual post outside group refused")
check(L.R41.db.dkp and L.R41.db.dkp.points and not L.R41.DKPReady(), "dkp storage reserved")

-- ===== v0.4.0 音效 =====
local function heard(c, key, from)
  for i = (from or 1), #c.R41.soundLog do if c.R41.soundLog[i] == key then return true end end
  return false
end
A.R41.CloseRaid(rid2)
run(40)
local s3 = clock + 1000
assert(A.R41.CreateRaid("音效團", s3, 1, 1, 1, ""))
run(5)
local rid3; for id, r in pairs(C.R41.db.raids) do if r.title == "音效團" then rid3 = id end end
local a0 = #A.R41.soundLog
C.R41.SetSignup(rid3, "Cc 丙", "T", "Y")
run(12)
check(heard(A, "signup", a0 + 1), "leader hears signup sound")
B.R41.SetSignup(rid3, "Bb 乙", "D", "Y")
run(12)
D.R41.SetSignup(rid3, "Dd 丁", "D", "Y")
run(12)
A.R41.SetSignup(rid3, "Aa 甲", "H", "Y")
run(12)
check(A.R41.IsFull(A.R41.db.raids[rid3]), "sound raid full")
local d0 = #D.R41.soundLog
B.R41.SetSignup(rid3, "Bb 乙", "X")
run(12)
check(heard(D, "promoted", d0 + 1) and D.R41.InMainSlot(D.R41.db.raids[rid3], "Dd 丁"), "standby member hears promoted sound")
local promotedMsg = false
for _, m in ipairs(D.printed) do if m:find("補上正取") then promotedMsg = true end end
check(promotedMsg, "promoted message printed")
-- 三段提醒
local c0 = #C.R41.soundLog
clock = s3 - 850; run(25)
check(heard(C, "remind15", c0 + 1), "15-minute reminder sound")
clock = s3 - 250; run(25)
check(heard(C, "remind5", c0 + 1), "5-minute reminder sound")
clock = s3 + 5; run(25)
check(heard(C, "start", c0 + 1), "start-time sound")
local c1 = #C.R41.soundLog
run(60)
check(#C.R41.soundLog == c1, "each stage only once")
-- 戰鬥中不響，脫戰補響
local s4 = clock + 1000
assert(A.R41.CreateRaid("戰鬥團", s4, 1, 1, 1, ""))
run(5)
local rid4; for id, r in pairs(C.R41.db.raids) do if r.title == "戰鬥團" then rid4 = id end end
C.R41.SetSignup(rid4, "Cc 丙", "T", "Y")
run(5)
C.combat = true
local c2 = #C.R41.soundLog
clock = s4 - 850; run(25)
check(not heard(C, "remind15", c2 + 1), "no sound in combat")
C.combat = false
fire(C, "PLAYER_REGEN_ENABLED")
check(heard(C, "remind15", c2 + 1), "reminder sound after combat")
-- 開關、登入時只響一次
check(not C.R41.PlaySfx("newpost"), "new-post sound off by default")
run(15)
C.R41.db.sound.on = false
check(not C.R41.PlaySfx("start"), "master mute")
C.R41.db.sound.on = true
C.R41.MarkLogin()
run(3)
local first = C.R41.PlaySfx("newraid")
run(12)
local second = C.R41.PlaySfx("signup")
check(first and not second, "only one sound during login sync")

-- 舊預設分裝規則換新；自訂的不動
local function loadWith(name, db)
  local e = makeEnv(name); e.R41DB = db
  e.frame.OnEvent(e.frame, "ADDON_LOADED", "R41")
  return e
end
local d3 = {}
for i = 1, 3 do d3[i] = A.R41.DEFAULT_RULES[i] end
local oldLines = { d3[1], d3[2], d3[3], "紫色裝綁大家全部按「需求」，骰到的人先保管。當場 10G 起標，出價最高的隊友拿走，金幣全隊平分；沒人出價就歸骰到的人。" }
local M1 = loadWith("Mm 舊", { loot = { on = true, lines = oldLines } })
check(#M1.R41.db.loot.lines == 4 and M1.R41.db.loot.lines[4] == "紫色裝綁大家全部按「需求」" and M1.R41.db.loot.on, "old default rules migrated, switch kept")
local older = { d3[1], d3[2], d3[3], "紫色裝綁大家全部按「需求」，當場 10G 起標" }
local M2 = loadWith("Mm 更舊", { loot = { lines = older } })
check(M2.R41.db.loot.lines[4] == "紫色裝綁大家全部按「需求」", "earlier 0.3 default also migrated")
local custom = { d3[1], d3[2], d3[3], "紫裝一律 roll，自己喊價" }
local M3 = loadWith("Mm 自訂", { loot = { lines = custom } })
check(M3.R41.db.loot.lines[4] == "紫裝一律 roll，自己喊價", "custom rules kept")
local custom2 = { "我的規則第一行", d3[2], d3[3], oldLines[4] }
local M4 = loadWith("Mm 自訂二", { loot = { lines = custom2 } })
check(M4.R41.db.loot.lines[1] == "我的規則第一行" and M4.R41.db.loot.lines[4] == oldLines[4], "edited first line means custom, nothing replaced")
local custom3 = { d3[1], d3[2], d3[3], oldLines[4], "第五行" }
local M5 = loadWith("Mm 自訂三", { loot = { lines = custom3 } })
check(#M5.R41.db.loot.lines == 5, "five-line custom rules kept")

-- 誰有裝插件
local function names(c) local t = {} for _, u in ipairs(c.R41.AddonUsers()) do t[#t+1] = u.name end return table.concat(t, ",") end
-- A、B、C、D 都已登入超過 14 秒，應該互相知道
check(names(A) == "Aa 甲,Bb 乙,Cc 丙,Dd 丁", "A sees all four users (self first): " .. names(A))
check(names(D) == "Dd 丁,Aa 甲,Bb 乙,Cc 丙", "late login D sees earlier users: " .. names(D))
local ua = A.R41.AddonUsers()
check(ua[1].me and ua[1].v == A.R41.VERSION and ua[2].c == "PRIEST", "version and class recorded")
-- 沒有公會階級
local hasRank = false
for _, u in ipairs(ua) do for k in pairs(u) do if k:find("rank") then hasRank = true end end end
check(not hasRank, "user list carries no guild rank")
-- 舊版標記
bus[#bus+1] = { from = "Bb 乙", msg = "1\tH\t0.3.0\t\tPRIEST", chan = "GUILD", prefix = "R41" }
run(2)
local bOld; for _, u in ipairs(A.R41.AddonUsers()) do if u.name == "Bb 乙" then bOld = u.old end end
check(bOld == true, "old version flagged")
-- 比較新的版本會提醒一次
bus[#bus+1] = { from = "Cc 丙", msg = "1\tH\t9.9.9\t\tDRUID", chan = "GUILD", prefix = "R41" }
bus[#bus+1] = { from = "Bb 乙", msg = "1\tH\t9.9.8\t\tPRIEST", chan = "GUILD", prefix = "R41" }
run(2)
local newerMsgs = 0
for _, m in ipairs(A.printed) do if m:find("有新版 R41") then newerMsgs = newerMsgs + 1 end end
check(newerMsgs == 1, "newer version notice printed once")
check(A.R41.newestSeen == "9.9.9", "newest version remembered")
-- 下線的人不列
offline["Cc 丙"] = true
fire(A, "GUILD_ROSTER_UPDATE")
check(not names(A):find("Cc 丙"), "offline member not listed")
offline["Cc 丙"] = nil
fire(A, "GUILD_ROSTER_UPDATE")
-- 手動重新整理：60 秒一次；回覆有隨機延遲、不洗頻
run(70)
local sent = 0
local saveBus = {}
local ok1 = B.R41.RefreshUsers()
local ok2, wait2 = B.R41.RefreshUsers()
check(ok1 and not ok2 and wait2 and wait2 > 50, "manual refresh limited to once per 60 s")
-- 看接下來 10 秒內的報到流量
local hello = { GUILD = 0, WHISPER = 0 }
local origSend = {}
for n, c in pairs(clients) do
  local f = c.C_ChatInfo.SendAddonMessage
  origSend[n] = f
  c.C_ChatInfo.SendAddonMessage = function(prefix, msg, chan, target)
    if msg:find("^1\tH\t") then hello[chan] = hello[chan] + 1 end
    return f(prefix, msg, chan, target)
  end
end
run(10)
check(hello.GUILD == 1 and hello.WHISPER == 3, "one guild hello, three whispered replies (" .. hello.GUILD .. "/" .. hello.WHISPER .. ")")
-- 對方 60 秒內再問，不再回
hello.GUILD, hello.WHISPER = 0, 0
bus[#bus+1] = { from = "Bb 乙", msg = "1\tH\t" .. B.R41.VERSION .. "\t?\tPRIEST", chan = "GUILD", prefix = "R41" }
run(10)
check(hello.WHISPER == 0, "no second reply within 60 s")
for n, c in pairs(clients) do c.C_ChatInfo.SendAddonMessage = origSend[n] end
-- 非公會成員密語報到不收
fire(A, "CHAT_MSG_ADDON", "R41", "1\tH\t0.4.1\t\tMAGE", "WHISPER", "Zz 外人-R")
check(not names(A):find("Zz"), "whisper hello from non-member ignored")
check(A.R41.RecentUserCount(7) >= 4, "7-day count")
if FAILED then os.exit(1) end
