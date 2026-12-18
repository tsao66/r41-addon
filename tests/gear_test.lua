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
  env.frames = {}
  env.CreateFrame = function() local fr = {events={}, RegisterEvent=function(s,e) s.events[e]=true end, SetScript=function(s,k,f) s[k]=f end}; env.frames[#env.frames+1] = fr; return fr end
  -- 裝備、背包
  env.equip = {}      -- slot -> link
  env.bags = {}       -- bag -> { {id, count}, ... }
  env.GetInventoryItemLink = function(unit, slot) if unit == "player" then return env.equip[slot] end local o = env.peers and env.peers[unit]; if o then return o.equip[slot] end end
  env.GetInventoryItemID = function(unit, slot) local l = env.GetInventoryItemLink(unit, slot); return l and tonumber(l:match("item:(%d+)")) end
  env.C_Container = { GetContainerNumSlots = function(b) return env.bags[b] and #env.bags[b] or 0 end,
                      GetContainerItemInfo = function(b, s) local x = env.bags[b] and env.bags[b][s]; if x then return { itemID = x[1], stackCount = x[2] } end end }
  env.itemNames = { [16309] = "龍火護符", [12345] = "測試之劍", [2589] = "亞麻布", [13444] = "特效法力藥水" }
  env.GetItemInfo = function(k) local id = tonumber(tostring(k):match("(%d+)")); local n = env.itemNames[id]; if n then return n, "|cff0070dd|Hitem:"..id.."|h["..n.."]|h|r", 3 end end
  env.GetItemCount = function(id, bank) local n = 0; for b, list in pairs(env.bags) do if b >= 0 and b <= 4 or bank then for _, x in ipairs(list) do if x[1] == id then n = n + x[2] end end end end return n end
  env.UnitExists = function(u) return u == "player" or (env.group and env.group[u] ~= nil) end
  env.UnitIsPlayer = function() return true end
  env.UnitName = function(u) local n = name; if u and u ~= "player" then n = env.group and env.group[u] end; if not n then return nil end; if u == "player" and env.unitName2 then return env.unitName2[1], env.unitName2[2] end local a,b = n:match("^(%S+) (.+)$"); if a then return a,b end return n end
  env.UnitGUID = function(u) local n = (u == "player") and name or (env.group and env.group[u]); return n and ("G-"..n) end
  env.UnitIsGroupLeader = function(u) if u == nil or u == "player" then return env.leader == true end return env.groupLeader == (env.group and env.group[u]) end
  env.UnitIsGroupAssistant = function() return false end
  env.CanInspect = function(u) return env.group and env.group[u] ~= nil end
  env.CheckInteractDistance = function() return true end
  env.inspected = {}
  env.NotifyInspect = function(u) env.inspected[#env.inspected+1] = u; env.pendingInspect = u end
  env.ClearInspectPlayer = function() end
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) env.printed[#env.printed+1]=m end }
  env.printed = {}
  env.PlaySound = function() end
  env.SOUNDKIT = { READY_CHECK = 1 }
  env.IsInRaid = function() return false end
  env.GetNumGroupMembers = function() return env.groupN or 0 end
  env.UnitInParty = function() return false end
  env.Enum = { SendAddonMessageResult = { Success = 0 } }
  local ns = {}
  for _, f in ipairs({"Core.lua", "Gear.lua"}) do
    local chunk = assert(loadfile(ADDON_DIR.."/"..f))
    setfenv(chunk, env)
    chunk("R41", ns)
  end
  env.frame = env.frames[1]
  return env
end

local function fire(c, ev, ...) for _, fr in ipairs(c.frames) do if fr.events[ev] and fr.OnEvent then fr.OnEvent(fr, ev, ...) end end end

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
          or ((m.chan == "PARTY" or m.chan == "RAID") and clients[m.from] and clients[m.from].inGroupWith and clients[m.from].inGroupWith[n])
        if deliver then fire(c, "CHAT_MSG_ADDON", m.prefix, m.msg, m.chan, m.from.."-R") end
      end
    end
  end
end

local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function check(cond, label) print((cond and "PASS " or "FAIL ")..label); if not cond then FAILED=true end end

local function setGroup(members, leaderName)
  for _, c in ipairs(members) do
    local cname = c.myName
    c.groupN = #members
    c.group, c.inGroupWith, c.peers = {}, {}, {}
    local k = 0
    for _, o in ipairs(members) do
      if o.myName ~= cname then
        k = k + 1
        c.group["party" .. k] = o.myName
        c.inGroupWith[o.myName] = true
        c.peers["party" .. k] = o
      end
    end
    c.leader = (cname == leaderName)
    c.groupLeader = leaderName
  end
end

local A = login("Aa 甲"); local B = login("Bb 乙"); local C = login("Cc 丙")
for n, c in pairs(clients) do c.myName = n end
for _, c in ipairs({A, B, C}) do
  local env = c
  env.NotifyInspect = function(u) env.inspected[#env.inspected+1] = u; schedule(clock + 0.2, function() fire(env, "INSPECT_READY", env.UnitGUID(u)) end) end
end
run(25)
local G_A, G_B = A.R41.Gear, B.R41.Gear

-- 1. 身上裝備
A.equip[16] = "|cffa335ee|Hitem:12345:1900:0:0:0:0:0:0:60|h[測試之劍]|h|r"
A.equip[2] = "|cffa335ee|Hitem:16309::::::::60|h[龍火護符]|h|r"
check(A.R41.Gear.ParseLink(A.equip[16]) == 12345, "parse link")
G_B.Ask("Aa 甲", true)
run(5)
local c = B.R41.db.gear["Aa 甲"]
check(c and c.eq and c.eq[16] and c.eq[16][1] == 12345 and c.eq[16][2] == 1900, "gear received with enchant")
check(c and c.eq[2] and c.eq[2][1] == 16309, "neck received")
check(c and c.noBags == true and c.bags == nil, "bags not shared by default")

-- 2. 打開分享背包
A.R41.db.shareBags = true
A.bags[0] = { {2589, 20}, {2589, 15}, {13444, 5} }
A.bags[1] = { {12345, 1} }
run(25)
G_B.Ask("Aa 甲", true)
run(5)
c = B.R41.db.gear["Aa 甲"]
check(c.bags and c.bags[2589] == 35 and c.bags[13444] == 5 and c.bags[12345] == 1, "bags received and summed")
check(c.noBank == true and c.bank == nil, "bank unknown before visiting bank")
-- 去銀行
A.bags[-1] = { {16309, 1}, {2589, 40} }
fire(A, "BANKFRAME_OPENED")
fire(A, "BANKFRAME_CLOSED")
check(A.R41.db.myBank and A.R41.db.myBank.items[2589] == 40, "bank snapshot saved")
A.bags[-1] = nil
run(25)
G_B.Ask("Aa 甲", true)
run(5)
c = B.R41.db.gear["Aa 甲"]
check(c.bank and c.bank[16309] == 1 and c.bank[2589] == 40, "bank received")

-- 同一個人 20 秒內再問不回
local savedEq = c.eq
c.eq = nil
G_B.Ask("Aa 甲", false)
run(5)
check(B.R41.db.gear["Aa 甲"].eq == nil, "no reply within 20 s")
B.R41.db.gear["Aa 甲"].eq = savedEq

-- 3. 非公會成員問，不回
local sent = 0
local orig = A.C_ChatInfo.SendAddonMessage
A.C_ChatInfo.SendAddonMessage = function(p, m, ch, t) if t == "Zz 外人-R" then sent = sent + 1 end return orig(p, m, ch, t) end
fire(A, "CHAT_MSG_ADDON", "R41", "1\tGA\t1", "WHISPER", "Zz 外人-R")
run(3)
check(sent == 0, "GA from non-member ignored")
A.C_ChatInfo.SendAddonMessage = orig

-- 4. 沒問就送來的裝備不收
fire(B, "CHAT_MSG_ADDON", "R41", "1\tGE\t" .. math.floor(clock) .. "\t16.999", "WHISPER", "Cc 丙-R")
check(B.R41.db.gear["Cc 丙"] == nil, "unsolicited gear ignored")

-- 不分享身上裝備
C.R41.db.shareGear = false
G_B.Ask("Cc 丙", false)
run(5)
check(B.R41.db.gear["Cc 丙"] and B.R41.db.gear["Cc 丙"].noGear == true, "gear sharing off honoured")

-- 5. 搜尋
local res = G_B.Search("劍")
local found = false
for _, r in ipairs(res) do if r.name == "Aa 甲" and r.where == "身上" and r.id == 12345 then found = true end end
check(found, "search finds equipped item")
res = G_B.Search("亞麻")
local bag, bank = false, false
for _, r in ipairs(res) do if r.name == "Aa 甲" and r.where == "背包" and r.count == 35 then bag = true end if r.name == "Aa 甲" and r.where == "銀行" then bank = true end end
check(bag and bank, "search finds bag and bank items with counts")

-- 6. 很多物品要分段
local many = {}
for i = 1, 230 do many[i] = { 20000 + i, i } end
A.bags[2] = many
run(25)
G_B.Ask("Aa 甲", true)
run(10)
c = B.R41.db.gear["Aa 甲"]
local n = 0; for _ in pairs(c.bags) do n = n + 1 end
check(n == 233 and c.bags[20230] == 230, "large bag list chunked and decoded (" .. n .. ")")
A.bags[2] = nil

-- 編碼
local eq = { [16] = {12345, 1900, 0}, [11] = {100, 0, -5} }
local d = G_A.DecodeEq(G_A.EncodeEq(eq))
check(d[16][1] == 12345 and d[16][2] == 1900 and d[11][3] == -5, "equip encode/decode round trip")
check(next(G_A.DecodeEq("99.1,abc,16.x")) == nil, "bad equip strings rejected")

-- 7. 龍火護符
-- D 沒裝 R41，在隊伍裡，脖子戴著龍火（用觀察）
local D = { myName = "Dd 丁", equip = { [2] = "item:16309" } }
B.bags[0] = { {16309, 1} }
setGroup({A, B, C}, "Aa 甲")
for _, x in ipairs({A, B, C}) do x.group["party" .. 3] = "Dd 丁"; x.peers["party3"] = D; x.groupN = 4 end
-- 非隊長不能查
local ok, err = B.R41.Gear.StartDrakefireCheck()
check(not ok and err and err:find("隊長"), "non-leader cannot start check")
-- 非隊長送 GK，大家不回
local replies = 0
for _, x in ipairs({A, B, C}) do
  local o = x.C_ChatInfo.SendAddonMessage
  x.C_ChatInfo.SendAddonMessage = function(p, m, ch, t) if m:find("^1\tGKR") then replies = replies + 1 end return o(p, m, ch, t) end
end
bus[#bus+1] = { from = "Cc 丙", msg = "1\tGK\tabcde", chan = "PARTY", prefix = "R41" }
run(3)
check(replies == 0, "GK from non-leader ignored")
ok = A.R41.Gear.StartDrakefireCheck()
check(ok, "leader starts check")
run(10)
local got = {}
for _, r in ipairs(A.R41.Gear.CheckList()) do got[r.name] = r.st end
check(got["Aa 甲"] == "E", "leader self equipped")
check(got["Bb 乙"] == "B", "member with amulet in bags")
check(got["Cc 丙"] == "U", "member without amulet, bank never seen")
check(got["Dd 丁"] == "E", "member without R41 inspected wearing it")
local have, miss, unk = A.R41.Gear.CheckCounts()
check(have == 3 and miss == 0 and unk == 1, "counts " .. have .. "/" .. miss .. "/" .. unk)
local printed = false
for _, m in ipairs(A.printed) do if m:find("龍火護符：有帶 3 人") then printed = true end end
check(printed, "summary printed")
-- D 沒戴 → 身上沒戴（背包不知道）
D.equip[2] = nil
C.R41.db.myBank = { t = 1, items = {} }
A.R41.Gear.StartDrakefireCheck()
run(10)
got = {}
for _, r in ipairs(A.R41.Gear.CheckList()) do got[r.name] = r.st end
check(got["Dd 丁"] == "X" and got["Cc 丙"] == "N", "inspect without amulet + bank checked none")
check(A.R41.Gear.CheckList()[1].st == "N", "missing listed first")

-- GKR 不在隊伍的人送來不收
local chk = A.R41.Gear.check
fire(A, "CHAT_MSG_ADDON", "R41", "1\tGKR\t" .. chk.nonce .. "\tE", "WHISPER", "Zz 外人-R")
check(chk.res["Zz 外人"] == nil, "GKR from outsider ignored")

-- 舊的同步密語規則還在
fire(B, "CHAT_MSG_ADDON", "R41", "1\tP\tx:1\t1\t副本\tt\tb\tCc 丙\t1\t", "WHISPER", "Cc 丙-R")
check(B.R41.db.posts["x:1"] == nil, "sync whisper outside window still ignored")

if FAILED then os.exit(1) end
print("done")
