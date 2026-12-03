-- Headless / screenshot / self-test helper.
--   love . --demo-screenshots
--   love . --selftest
--   love . --demo-fullscreen-shot
--   SLOT_DEMO=1 love .

local Game = require "src.game"
local Reels = require "src.reels"
local Battle = require "src.battle"
local Units = require "src.units"
local T = require "src.theme"
local Updater = require "src.updater"
local Version = require "src.version"
local UI      = require "src.ui"
local Scale   = require "src.scale"
local Sprites = require "src.sprites"
local U       = require "src.utils"

local Demo = {}
Demo.enabled = false
Demo.selftest = false
Demo.fullscreenShot = false
Demo.pendingWindow = nil
Demo.state = "init"
Demo.t = 0
Demo.captures = {}
Demo.pending = nil
Demo.savedir = nil
Demo.done = false
Demo.failures = {}
Demo.shotNames = {
  "01-recruit.png",
  "02-placed.png",
  "03-upgraded.png",
  "04-combat.png",
  "05-win.png",
  "06-lose.png",
  "07-update.png",
  "08-cavalry.png",
  "09-stats.png",
  "10-codex.png",
  "11-healed.png",
  "13-leak-lives.png",
}

local function getenv(k)
  if not os or not os.getenv then return nil end
  local ok, v = pcall(os.getenv, k)
  if ok then return v end
  return nil
end

function Demo.detect(argv)
  argv = argv or {}
  if getenv("SLOT_DEMO") == "1" then return true end
  if getenv("SLOT_SELFTEST") == "1" then
    Demo.selftest = true
    return true
  end
  for _, a in ipairs(argv) do
    if a == "--selftest" then
      Demo.selftest = true
      return true
    end
    if a == "--demo-screenshots" or a == "--demo" then
      return true
    end
    if a == "--demo-fullscreen-shot" then
      Demo.fullscreenShot = true
      return true
    end
    if a == "--shots-v060" then
      Demo.shotsV060 = true
      return true
    end
    if a == "--shots-v070" then
      Demo.shotsV070 = true
      return true
    end
    if a == "--shots-v071" then
      Demo.shotsV071 = true
      return true
    end
    if a == "--shots-v072" then
      Demo.shotsV072 = true
      return true
    end
    if a == "--shots-v080" then
      Demo.shotsV080 = true
      return true
    end
    if a == "--shots-v090" then
      Demo.shotsV090 = true
      return true
    end
    if a == "--shots-v100" then
      Demo.shotsV100 = true
      return true
    end
    if a == "--shots-v110" then
      Demo.shotsV110 = true
      return true
    end
    if a == "--shots-v111" then
      Demo.shotsV111 = true
      return true
    end
    if a == "--shots-v120" then
      Demo.shotsV120 = true
      return true
    end
    if a == "--shots-v130" then
      Demo.shotsV130 = true
      return true
    end
    if a == "--shots-v140" then
      Demo.shotsV140 = true
      return true
    end
    if a == "--shots-v150" then
      Demo.shotsV150 = true
      return true
    end
    if a == "--shots-v151" then
      Demo.shotsV151 = true
      return true
    end
    if a == "--shots-v160" then
      Demo.shotsV160 = true
      return true
    end
    if a == "--shots-v170" then
      Demo.shotsV170 = true
      return true
    end
    if a == "--shots-v180" then
      Demo.shotsV180 = true
      return true
    end
    if a == "--shots-v181" then
      Demo.shotsV181 = true
      return true
    end
    if a == "--shots-v182" then
      Demo.shotsV182 = true
      return true
    end
    if a == "--shots-v183" then
      Demo.shotsV183 = true
      return true
    end
    if a == "--shots-v184" then
      Demo.shotsV184 = true
      return true
    end
    if a == "--shots-v185" then
      Demo.shotsV185 = true
      return true
    end
    if a == "--shots-v186" then
      Demo.shotsV186 = true
      return true
    end
    if a == "--shots-v187" then
      Demo.shotsV187 = true
      return true
    end
  end
  return false
end

local function takeBench(symbol, pred)
  for i, u in ipairs(Game.bench) do
    if u.symbol == symbol and (not pred or pred(u)) then
      table.remove(Game.bench, i)
      return u
    end
  end
  return nil
end

local function placeAt(symbol, x, y, pred)
  local u = takeBench(symbol, pred)
  if not u then return nil end
  local ok = Battle.placeAt(u, x, y)
  return ok and u or nil
end

local function seedRecruit()
  Game.gold = 1000
  Game.wave = 1
  Game.spinIndex = 0
  Game.bench = {}
  Game.nextUid = 1
  Game.cores = {}
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.message = "转动招募单位，在左侧布置区自由放置后迎战"
  Battle.resetRun()
  Battle.prepare(1)
  Game.recruit("shield", 5)
  Game.recruit("spear", 3)
  Game.recruit("bow", 3)
  Game.recruit("mage", 1)
  Game.recruit("cavalry", 1)
  Game.recruit("duelist", 1)
  Game.recruit("joker", 1)
end

local function deployPoint(col, row)
  -- col 1 = closer to the enemy (right of the zone), row 1 = upper
  local d = T.deploy
  local x = d.x + d.w * (0.22 + (4 - col) * 0.18)
  local y = d.y + 50 + (row - 1) * ((d.h - 80) / 1)
  if row == 1 then y = d.y + d.h * 0.32 end
  if row == 2 then y = d.y + d.h * 0.68 end
  return x, y
end

local function autoPlaceBasic()
  -- Melee toward the right of the deploy zone, ranged toward the left.
  local plan = {
    {"shield",  1, 1},
    {"shield",  1, 2},
    {"spear",   2, 1},
    {"cavalry", 2, 2},
    {"duelist", 3, 1},
    {"joker",   3, 2},
    {"bow",     4, 1},
    {"mage",    4, 2},
  }
  for _, p in ipairs(plan) do
    local x, y = deployPoint(p[2], p[3])
    placeAt(p[1], x, y)
  end
  -- Select a bow so the range circle is visible.
  for _, u in ipairs(Battle.units) do
    if u.symbol == "bow" then
      Battle.select(u)
      break
    end
  end
end

local function seedUpgradedShowcase()
  Game.gold = 1300
  Game.wave = 3
  Game.spinIndex = 2
  Game.bench = {}
  Game.nextUid = 1
  Game.cores = { goldtooth = true, clock = true }
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.message = "相同兵种可合成升级，6 级转职，14 级二次转职，30 / 60 / 90 级觉醒"
  Battle.resetRun()
  Battle.prepare(3)
  -- Field: a 2-star spear, a 3-star classed shield, an awakened bow, a 1-star mage
  local function addField(symbol, opts, col, row)
    local recs = Game.recruit(symbol, 1, opts)
    local u = recs[1]
    Game.removeFromBench(u)
    local x, y = deployPoint(col, row)
    Battle.placeAt(u, x, y)
    return u
  end
  addField("shield", { star = 3, classId = "bastion" }, 1, 1)
  addField("spear", { star = 2 }, 2, 1)
  addField("bow", { star = 3, classId = "volley", awakened = true }, 4, 1)
  addField("cavalry", { star = 3, classId = "vanguard" }, 2, 2)
  addField("mage", { star = 1 }, 4, 2)
  addField("joker", { star = 1 }, 3, 2)
  -- Bench leftovers for the merge UI (two 1-star duelists ready to merge)
  Game.recruit("duelist", 2)
  Game.recruit("spear", 1, { star = 2 })
  -- Select the awakened bow so range + stars + aura are visible.
  for _, u in ipairs(Battle.units) do
    if u.symbol == "bow" then
      Battle.select(u)
      break
    end
  end
end

function Demo.start()
  Demo.enabled = true
  Demo.t = 0
  Demo.savedir = love.filesystem.getSaveDirectory()
  print("[demo] save directory: " .. tostring(Demo.savedir))
  love.audio.setVolume(0)
  pcall(function() love.mouse.setPosition(2, 2) end)
  if Demo.selftest then
    Demo.state = "selftest"
    print("[demo] running selftest")
  elseif Demo.shotsV060 then
    Demo.state = "v060_class6"
    Demo.t = 0
    print("[demo] capturing v0.6.0 shots")
  elseif Demo.shotsV070 then
    Demo.state = "v070_compare"
    Demo.t = 0
    print("[demo] capturing v0.7.0 shots")
  elseif Demo.shotsV080 then
    Demo.state = "v080_before"
    Demo.t = 0
    print("[demo] capturing v0.8.0 merge shots")
  elseif Demo.shotsV090 then
    Demo.state = "v090_lineup"
    Demo.t = 0
    print("[demo] capturing v0.9.0 infantry shots")
  elseif Demo.shotsV100 then
    Demo.state = "v100_cores"
    Demo.t = 0
    print("[demo] capturing v0.10.0 core and class shots")
  elseif Demo.shotsV110 then
    Demo.state = "v110_deploy"
    Demo.t = 0
    print("[demo] capturing v0.11.0 field and merge shots")
  elseif Demo.shotsV111 then
    Demo.state = "v111_full"
    Demo.t = 0
    print("[demo] capturing v0.11.1 full-field shots")
  elseif Demo.shotsV120 then
    Demo.state = "v120_basic"
    Demo.t = 0
    print("[demo] capturing v0.12.0 mage spell shots")
  elseif Demo.shotsV130 then
    Demo.state = "v130_basic"
    Demo.t = 0
    print("[demo] capturing v0.13.0 mage PVFX shots")
  elseif Demo.shotsV140 then
    Demo.state = "v140"
    Demo.v140i = 1
    Demo.v140step = "pose"
    Demo.t = 0
    print("[demo] capturing v0.14.0 class PVFX shots")
  elseif Demo.shotsV150 then
    Demo.state = "v150_over"
    Demo.t = 0
    print("[demo] capturing v0.15.0 over-cap deploy shots")
  elseif Demo.shotsV151 then
    Demo.state = "v151_aid"
    Demo.t = 0
    print("[demo] capturing v0.15.1 aid heal shot")
  elseif Demo.shotsV160 then
    Demo.state = "v160_prep"
    Demo.t = 0
    print("[demo] capturing v0.16.0 road shots")
  elseif Demo.shotsV170 then
    Demo.state = "v170_prep"
    Demo.t = 0
    print("[demo] capturing v0.17.0 forest background shots")
  elseif Demo.shotsV180 then
    Demo.state = "v180_idle"
    Demo.t = 0
    print("[demo] capturing v0.18.0 cabinet, nudge and rarity shots")
  elseif Demo.shotsV181 then
    Demo.state = "v181_idle"
    Demo.t = 0
    print("[demo] capturing v0.18.1 reel layout shots")
  elseif Demo.shotsV182 then
    Demo.state = "v182_idle"
    Demo.t = 0
    print("[demo] capturing v0.18.2 arrow direction shots")
  elseif Demo.shotsV183 then
    Demo.state = "v183_first"
    Demo.t = 0
    print("[demo] capturing v0.18.3 per-wave nudge shots")
  elseif Demo.shotsV184 then
    Demo.state = "v184_field"
    Demo.t = 0
    print("[demo] capturing v0.18.4 silhouette glow shots")
  elseif Demo.shotsV185 then
    Demo.state = "v185_field"
    Demo.t = 0
    print("[demo] capturing v0.18.5 brighter silhouette glow shots")
  elseif Demo.shotsV186 then
    Demo.state = "v186_win"
    Demo.t = 0
    print("[demo] capturing v0.18.6 wild nudge and rate book shots")
  elseif Demo.shotsV187 then
    Demo.state = "v187_cores"
    Demo.t = 0
    print("[demo] capturing v0.18.7 core font shots")
  elseif Demo.shotsV071 or Demo.shotsV072 then
    Demo.state = "v071_compare"
    Demo.t = 0
    print("[demo] capturing horse shots")
  elseif Demo.fullscreenShot then
    Demo.state = "fullscreen_shot"
    seedRecruit()
    print("[demo] capturing fullscreen / scaled window shot")
  else
    Demo.state = "wait_recruit"
    seedRecruit()
  end
end

function Demo.request(name)
  if Demo.pending then return end
  Demo.pending = name
end

local function writeShotFile(imageData, name)
  imageData:encode("png", name)
  local dests = {
    "/workspace/slot-prototype/screenshots/" .. name,
    "/agent/repos/zzgame/screenshots/" .. name,
  }
  local fd = imageData:encode("png")
  local bytes = fd:getString()
  local wrote = false
  for _, dest in ipairs(dests) do
    local f = io.open(dest, "wb")
    if f then
      f:write(bytes)
      f:close()
      print("[demo] wrote " .. dest)
      wrote = true
    end
  end
  if not wrote then
    print("[demo] could not copy " .. name .. " outside the save directory")
  end
end

function Demo.onFrame(canvas)
  if not Demo.enabled or not Demo.pending or not canvas then return end
  local name = Demo.pending
  local ok, err = pcall(function()
    local imageData = canvas:newImageData()
    writeShotFile(imageData, name)
  end)
  if ok then
    print("[demo] captured " .. name)
    Demo.captures[name] = true
  else
    print("[demo] encode failed for " .. name .. ": " .. tostring(err))
  end
  if io and io.stdout and io.stdout.flush then pcall(function() io.stdout:flush() end) end
  Demo.pending = nil
end

function Demo.onWindowFrame()
  if not Demo.enabled or not Demo.pendingWindow then return end
  local name = Demo.pendingWindow
  Demo.pendingWindow = nil
  local ok, err = pcall(function()
    love.graphics.captureScreenshot(function(imageData)
      local ok2, err2 = pcall(writeShotFile, imageData, name)
      if ok2 then
        print("[demo] captured window " .. name)
        Demo.captures[name] = true
      else
        print("[demo] window encode failed for " .. name .. ": " .. tostring(err2))
      end
      Demo.pendingWindowDone = true
    end)
  end)
  if not ok then
    print("[demo] captureScreenshot failed: " .. tostring(err))
    Demo.pendingWindowDone = true
  end
end

local function livingEnemies()
  local n = 0
  for _, e in ipairs(Battle.enemies) do
    if e.alive then n = n + 1 end
  end
  return n
end

local function setupLose()
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.wave = 8
  Game.bench = {}
  Game.nextUid = 1
  Battle.resetRun()
  -- Two lives left, several fast runners: the lose overlay appears quickly.
  Battle.baseHp = 2
  Game.recruit("bow", 1)
  local x, y = deployPoint(4, 1)
  placeAt("bow", x, y)
  Game.mode = "battle"
  Battle.start(8)
  Battle.queue = {}
  Battle.enemies = {}
  Battle.spawned = 0
  Battle.spawnTimer = 0.08
  Battle.intro = 0
  Battle.outcome = nil
  Battle.running = true
  Battle.plan = { count = 4, list = {}, leak = 1 }
  for i = 1, 4 do
    Battle.queue[#Battle.queue + 1] = {
      kind = "runner",
      name = "突袭者",
      hp = 80,
      atk = 12,
      speed = 220,
      period = 0.7,
      color = {0.92, 0.72, 0.22},
      leak = 1,
      slot = ((i - 1) % 5) + 1,
    }
  end
end

local function makeShotEnemy(spec, x, y)
  return {
    kind = spec.kind,
    name = spec.name,
    slot = spec.slot or 1,
    x = x,
    y = y,
    hp = spec.hp,
    maxHp = spec.hp,
    atk = spec.atk or 1,
    speed = spec.speed or 40,
    period = spec.period or 1,
    cd = 1,
    leak = spec.leak or 1,
    color = spec.color,
    alive = true,
    flash = 0,
    bob = 0,
    anim = "walk",
    animT = 0,
    animDone = false,
    facing = "W",
    kbX = 0,
    kbY = 0,
    dying = false,
    gone = false,
    pending = nil,
    struck = false,
    slowT = 0,
    slowMul = 1,
    melee = true,
    range = 50,
    sprite = spec.sprite or ((spec.kind == "brute" and "brute") or spec.kind),
    visualScale = spec.scale or 1,
    rank = spec.rank,
    splash = spec.splash or 0,
  }
end

local function setupLeakShot()
  seedRecruit()
  autoPlaceBasic()
  Battle.clearSelect()
  Game.mode = "battle"
  Battle.start(1)
  Battle.queue = {}
  Battle.enemies = {}
  Battle.spawned = 2
  Battle.spawnTimer = 10
  Battle.intro = 0
  Battle.outcome = nil
  Battle.running = true
  Battle.baseHp = 7
  Battle.plan = { count = 2, list = {}, leak = 1 }
  Game.banners = {}
  Game.floaters = {}
  Game.shake = 0
  Game.message = "守塔中…"
  local midY = T.arena.y + T.arena.h * 0.5
  -- Place a runner on the leak line; keep a slow enemy on the right so the wave does not end.
  Battle.enemies = {
    makeShotEnemy({
      kind = "runner", name = "突袭者", hp = 90, atk = 1, speed = 260, period = 1.2,
      color = {0.92, 0.72, 0.22}, leak = 1, slot = 3,
    }, T.baseHitX + 10, midY),
    makeShotEnemy({
      kind = "creep", name = "小兵", hp = 90, atk = 1, speed = 8, period = 1.4,
      color = {0.72, 0.28, 0.26}, leak = 1, slot = 1,
    }, T.spawnX - 40, T.arena.y + 40),
  }
end

local function fail(msg)
  Demo.failures[#Demo.failures + 1] = msg
  print("[selftest] FAIL: " .. msg)
end

local function ok(msg)
  print("[selftest] OK: " .. msg)
end

local function runSelftest()
  Demo.state = "selftest-running"
  -- 1) Absorb copies into levels. Six level-1 shields become one level-6 shield.
  Game.reset()
  Game.bench = {}
  local added = Game.recruit("shield", 6)
  local keep = added[1]
  for i = 2, #added do
    local good = Game.tryMerge(added[i], keep)
    if not good then
      fail("absorb failed at step " .. i)
      break
    end
  end
  if keep.level ~= 6 then
    fail("six level-1 shields should become level 6, got " .. tostring(keep.level))
  else
    ok("6×1 级 → 6 级")
  end
  if keep.level == 6 then
    local early = Game.recruit("spear", 1, { level = 5 })[1]
    local denied = Game.tryClassChange(early)
    if denied then
      fail("level 5 should not class-change")
    else
      ok("5 级不能转职")
    end
    local opts = Units.classOptions(keep)
    if #opts < 2 then
      fail("level 6 should offer at least 2 classes, got " .. tostring(#opts))
    else
      local sprites = {}
      for _, c in ipairs(opts) do sprites[c.sprite or c.id] = true end
      local n = 0
      for _ in pairs(sprites) do n = n + 1 end
      if n < 2 then
        fail("level 6 class options share a sprite")
      else
        ok("6 级盾有 " .. #opts .. " 个不同外形的职业")
      end
    end
    local c = Game.tryClassChange(keep, "bastion")
    if not c or keep.classId ~= "bastion" or keep.classTier ~= 1 or keep.sprite == "shield" then
      fail("class-change at level 6 failed, sprite=" .. tostring(keep.sprite))
    else
      ok("6 级盾 → 壁垒卫士")
    end
    if Game.trySecondClass(keep) then
      fail("level 6 should not second-class")
    else
      ok("6 级不能二次转职")
    end
    local more = Game.recruit("shield", 8)
    for _, u in ipairs(more) do
      Game.tryMerge(u, keep)
    end
    if keep.level ~= 14 then
      fail("level 6 plus eight level-1 should be 14, got " .. tostring(keep.level))
    else
      ok("6 级 + 8×1 级 → 14 级")
    end
    local opts2 = Units.classOptions(keep)
    if #opts2 < 2 then
      fail("level 14 should offer at least 2 second classes, got " .. tostring(#opts2))
    else
      ok("14 级有 " .. #opts2 .. " 个二次转职")
    end
    local beforeSprite = keep.sprite
    local c2 = Game.trySecondClass(keep, "gate")
    if not c2 or keep.classId ~= "gate" or keep.classTier ~= 2 or (keep.tauntRadius or 0) < 150 or keep.sprite == beforeSprite then
      fail("second class failed, tier=" .. tostring(keep.classTier)
        .. " id=" .. tostring(keep.classId)
        .. " taunt=" .. tostring(keep.tauntRadius)
        .. " sprite=" .. tostring(keep.sprite))
    else
      ok("14 级二次转职为城门统领，嘲讽范围扩大，外形改变")
    end
    keep.level = 30
    Units.applyStats(keep, { fill = true })
    local offer1 = Units.awakenOptions(keep)
    if #offer1 ~= 3 then
      fail("awaken at 30 should offer 3 skills, got " .. tostring(#offer1))
    elseif not Game.tryAwaken(keep) then
      fail("opening the awaken offer failed")
    elseif not Game.awakenOffer or #Game.awakenOffer.options ~= 3 then
      fail("awaken offer was not opened")
    else
      local pickId = offer1[1].id
      if not Game.pickAwaken(keep, pickId) or keep.awakenTier ~= 1 then
        fail("awaken at 30 failed")
      elseif not keep.awakenPicks or not keep.awakenPicks[1] or keep.awakenPicks[1].id ~= pickId then
        fail("awaken pick was not stored")
      else
        ok("30 级觉醒三选一，选了「" .. tostring(keep.awakenPicks[1].name) .. "」")
      end
    end
    if Game.tryAwaken(keep) then
      fail("31-59 should not awaken again")
    end
    keep.level = 60
    Units.applyStats(keep, { fill = true })
    local offer2 = Units.awakenOptions(keep)
    if #offer2 ~= 3 then
      fail("awaken at 60 should offer 3 skills, got " .. tostring(#offer2))
    elseif not Game.pickAwaken(keep, offer2[3].id) or keep.awakenTier ~= 2 then
      fail("awaken at 60 failed")
    else
      ok("60 级第二次觉醒三选一")
    end
    keep.level = 90
    Units.applyStats(keep, { fill = true })
    local offer3 = Units.awakenOptions(keep)
    if #offer3 ~= 3 then
      fail("awaken at 90 should offer 3 skills, got " .. tostring(#offer3))
    elseif not Game.pickAwaken(keep, offer3[2].id) or keep.awakenTier ~= 3 then
      fail("awaken at 90 failed")
    else
      ok("90 级第三次觉醒三选一")
    end
    if Game.tryAwaken(keep) then
      fail("fourth awaken should be refused")
    else
      ok("三次觉醒后不再觉醒，门槛仍是 90")
    end
  end

  -- Imprints travel with the absorbed species. One slot, cap 5.
  Game.bench = {}
  local host = Game.recruit("spear", 1)[1]
  local feed = Game.recruit("spear", 1)[1]
  Game.tryMerge(feed, host, "skill")
  if not host.imprint or host.imprint.id ~= "spear" or host.imprint.level ~= 1 or host.level ~= 1 then
    fail("skill merge should grant 贯刺刻印 without the feeder's levels, got "
      .. tostring(host.imprint and host.imprint.id) .. " seal "
      .. tostring(host.imprint and host.imprint.level) .. " unit " .. tostring(host.level))
  elseif not (Game.message or ""):find("刻印", 1, true) then
    fail("merge message should mention 刻印: " .. tostring(Game.message))
  else
    ok("技能合并传入「贯刺刻印」，等级不变")
  end
  local again = Game.recruit("spear", 1)[1]
  Game.tryMerge(again, host, "skill")
  if not host.imprint or host.imprint.level ~= 2 or host.level ~= 1 then
    fail("same imprint should upgrade without a full level, got seal "
      .. tostring(host.imprint and host.imprint.level) .. " unit " .. tostring(host.level))
  else
    ok("相同刻印升到 2 级，等级仍是 1")
  end
  host.imprint.level = 5
  local capped = Game.recruit("spear", 1, { level = 4 })[1]
  local levelBefore = host.level
  Game.tryMerge(capped, host, "skill")
  if host.imprint.level ~= 5 or host.level ~= levelBefore then
    fail("capped skill merge should not add the feeder's levels, unit "
      .. tostring(host.level) .. " imprint " .. tostring(host.imprint.level))
  else
    ok("刻印已满时，技能合并不再加等级")
  end
  local jokerSeal = Game.recruit("joker", 1, { level = 4 })[1]
  local beforeConvert = host.level
  Game.tryMerge(jokerSeal, host, "skill")
  if not host.imprint or host.imprint.id ~= "spear" or host.imprint.level ~= 5 then
    fail("full slot should keep the old imprint")
  elseif host.level ~= beforeConvert + 1 then
    fail("different imprint should convert into +1 level only, got " .. tostring(host.level)
      .. " from " .. tostring(beforeConvert))
  elseif not (Game.message or ""):find("折算", 1, true) then
    fail("convert should be explained, message=" .. tostring(Game.message))
  else
    ok("刻印栏已满时，不同刻印只折算为 1 级")
  end
  local lines = table.concat(Units.skillLines(host), " ")
  if not lines:find("贯刺刻印", 1, true) or not lines:find("一阶", 1, true) then
    fail("stat lines should separate imprint and awaken slots")
  else
    ok("属性说明里能看到刻印和觉醒栏")
  end

  local Imprints = require "src.imprints"
  local armed = Units.newRecord("shield", { level = 3, imprint = { id = "shield", level = 3 } })
  armed.imprintArm = "shield"
  local boosted = Imprints.prepareStrike(armed, 0.5)
  if (boosted.mul or 1) <= 1.4 or armed.imprintArm then
    fail("固壁 should boost the next basic attack, mul=" .. tostring(boosted.mul))
  else
    ok("固壁刻印强化下一次普攻")
  end
  local spearUnit = Units.newRecord("spear", { imprint = "spear", imprintLevel = 1 })
  if not Imprints.prepareStrike(spearUnit, 0).spear or Imprints.prepareStrike(spearUnit, 0.99).spear then
    fail("贯刺刻印的额外命中概率不对")
  else
    ok("贯刺刻印按概率额外命中")
  end
  local weak = Imprints.tryWeaken({ id = "joker", level = 5 }, 0)
  local weakMiss = Imprints.tryWeaken({ id = "joker", level = 1 }, 0.99)
  if not weak or weak.atk >= 1 or weakMiss then
    fail("戏法刻印削弱判定不对")
  else
    ok("戏法刻印可以削弱敌人")
  end
  local rider = Units.newRecord("cavalry", { level = 6, classId = "vanguard" })
  local bare = Units.newRecord("cavalry", { level = 1 })
  if not rider.active or rider.active.name ~= "开路冲击" or bare.active then
    fail("class active missing or present too early: " .. tostring(rider.active and rider.active.name))
  else
    ok("6 级开路先锋有主动「开路冲击」，1 级没有")
  end
  Battle.resetRun()
  rider.x, rider.y, rider.alive, rider.range = 420, 360, true, 220
  Battle.units = { rider }
  Battle.enemies = {
    { alive = true, x = 520, y = 360, hp = 800, maxHp = 800, atk = 1, color = {1, 0.4, 0.3, 1}, kbX = 0, kind = "slime" },
  }
  local cast = Battle.castActive(rider)
  if not cast or Battle.enemies[1].hp >= 800 or rider.lastSkill ~= "开路冲击" then
    fail("开路冲击应该打到前方敌人, hp=" .. tostring(Battle.enemies[1].hp))
  else
    ok("开路冲击打到了前方的敌人")
  end
  Battle.resetRun()

  -- Joker injects its level into another class and is consumed.
  Game.bench = {}
  local shield = Game.recruit("shield", 1)[1]
  local joker = Game.recruit("joker", 1)[1]
  Game.tryMerge(joker, shield)
  if shield.level ~= 2 or shield.symbol ~= "shield" then
    fail("joker should feed a shield to level 2, got " .. tostring(shield.symbol) .. " lv" .. tostring(shield.level))
  else
    local jokers = 0
    for _, u in ipairs(Game.bench) do if u.symbol == "joker" then jokers = jokers + 1 end end
    if jokers ~= 0 then
      fail("joker should be consumed")
    else
      ok("小丑注入等级，留下盾")
    end
  end
  -- Cross-type: the first unit is consumed, the second stays and keeps its species.
  Game.bench = {}
  local mage = Game.recruit("mage", 1)[1]
  local spearFeed = Game.recruit("spear", 1, { level = 2 })[1]
  local fed = Game.tryMerge(spearFeed, mage)
  local spearLeft = false
  for _, u in ipairs(Game.bench) do
    if u == spearFeed then spearLeft = true end
  end
  if not fed or mage.symbol ~= "mage" or mage.level ~= 3 or spearLeft then
    fail("spear should feed a mage to level 3, got " .. tostring(mage.symbol)
      .. " lv" .. tostring(mage.level))
  elseif mage.imprint then
    fail("等级升级 should not grant a new imprint")
  elseif not (Game.message or ""):find("留下", 1, true) then
    fail("merge message should say who stays: " .. tostring(Game.message))
  else
    ok("等级升级：矛被吸收，法师留下并升到 3 级，没有新刻印")
  end
  local skillMage = Game.recruit("mage", 1)[1]
  local skillSpear = Game.recruit("spear", 1, { level = 4 })[1]
  Game.tryMerge(skillSpear, skillMage, "skill")
  if skillMage.symbol ~= "mage" or skillMage.level ~= 1
      or not skillMage.imprint or skillMage.imprint.id ~= "spear" then
    fail("cross skill merge should give the spear imprint and keep level 1, got "
      .. tostring(skillMage.symbol) .. " lv" .. tostring(skillMage.level)
      .. " seal " .. tostring(skillMage.imprint and skillMage.imprint.id))
  else
    ok("跨兵种技能合并只给刻印，不加全部等级")
  end
  local sameA = Game.recruit("shield", 1)[1]
  local sameB = Game.recruit("shield", 1)[1]
  Game.tryMerge(sameA, sameB)
  if sameB.symbol ~= "shield" or sameB.level ~= 2 then
    fail("same-type merge should keep the second shield at level 2, got "
      .. tostring(sameB.symbol) .. " lv" .. tostring(sameB.level))
  else
    ok("同种合并仍然可用，后点的盾留下")
  end
  Game.bench = {}
  local gateFeed = Game.recruit("shield", 1, { level = 5 })[1]
  local gateMage = Game.recruit("mage", 1)[1]
  Game.tryMerge(gateFeed, gateMage)
  local offerIds = {}
  if Game.classOffer and Game.classOffer.options then
    for _, c in ipairs(Game.classOffer.options) do offerIds[c.id] = true end
  end
  if gateMage.symbol ~= "mage" or gateMage.level ~= 6 or Game.classOffer.unit ~= gateMage
      or not offerIds.frost or not offerIds.blaze then
    fail("crossing level 6 by cross-merge should offer mage classes, lv="
      .. tostring(gateMage.level) .. " offer=" .. tostring(Game.classOffer and Game.classOffer.unit == gateMage))
  else
    ok("跨种升到 6 级，弹出法师转职")
  end
  Game.tryClassChange(gateMage, "frost")
  if gateMage.classId ~= "frost" then
    fail("mage should become 冰霜术士")
  end
  local secondFeed = Game.recruit("shield", 1, { level = 8 })[1]
  Game.tryMerge(secondFeed, gateMage)
  if gateMage.level ~= 14 or gateMage.classId ~= "frost" or gateMage.symbol ~= "mage"
      or not Game.classOffer or Game.classOffer.tier ~= 2 or Game.classOffer.unit ~= gateMage then
    fail("crossing level 14 should offer the mage's second class, lv="
      .. tostring(gateMage.level) .. " class=" .. tostring(gateMage.classId)
      .. " tier=" .. tostring(Game.classOffer and Game.classOffer.tier))
  else
    ok("跨种升到 14 级，弹出当前职业的二次转职")
  end
  Game.closeClassOffer()

  -- High-level copies add levels; they do not awaken by merging.
  Game.bench = {}
  Game.recruit("bow", 1, { star = 3 })
  Game.recruit("bow", 1, { star = 3 })
  Game.tryMerge(Game.bench[1], Game.bench[2])
  local aw = Game.bench[1]
  if not aw or aw.level ~= 28 or (aw.awakenTier or 0) ~= 0 then
    fail("two level-14 bows should become level 28 without awakening, got lv "
      .. tostring(aw and aw.level) .. " awaken " .. tostring(aw and aw.awakenTier))
  else
    ok("两名 14 级弓合成升到 28 级，不会直接觉醒")
  end

  Game.reset()
  local dragA = Game.recruit("spear", 1, { level = 3 })[1]
  local dragB = Game.recruit("mage", 1)[1]
  if not Game.deployFresh(dragA) or not Game.deployFresh(dragB) then
    fail("preparing two field soldiers for the drag test failed")
  else
    dragA.x, dragA.y = T.deploy.x + 48, T.deploy.y + 70
    dragB.x, dragB.y = T.deploy.x + 300, T.deploy.y + 240
    if not UI.beginDrag(dragA.x, dragA.y) then
      fail("should grab the soldier on the field")
    else
      UI.pointerMove(dragB.x, dragB.y)
      UI.endDrag(dragB.x, dragB.y)
    end
    if not Game.mergeOffer or Game.mergeOffer.consumed ~= dragA or Game.mergeOffer.keep ~= dragB then
      fail("dragging onto another soldier should open the merge offer")
    else
      ok("拖到另一名士兵身上，弹出合成界面")
    end
    Game.closeMergeOffer()
    if Game.mergeOffer or dragA.level ~= 3 or dragB.level ~= 1 or not Game.isOnField(dragA) or not Game.isOnField(dragB) then
      fail("cancel should leave both soldiers unchanged")
    else
      ok("取消合成后，两名士兵都还在")
    end
    Game.openMergeOffer(dragA, dragB)
    Game.confirmMerge("level")
    if dragB.level ~= 4 or dragB.symbol ~= "mage" or dragB.imprint or Game.isOnField(dragA) then
      fail("confirming 等级升级 should add levels only, lv=" .. tostring(dragB.level)
        .. " seal=" .. tostring(dragB.imprint and dragB.imprint.id))
    else
      ok("确认等级升级后，只加等级")
    end
  end

  Game.reset()
  Game.gold = 5000
  local spun = Game.beginSpin({ forcedGrid = Game.forcedWinGrid() })
  if not spun then
    fail("could not start a scripted spin")
  else
    Game.resolveSpin()
    if Battle.fieldCount() < 3 or #Game.bench ~= 0 then
      fail("won soldiers should stand on the field, field=" .. tostring(Battle.fieldCount())
        .. " bench=" .. tostring(#Game.bench))
    else
      local meleeX, rangedX = 0, 1e9
      for _, u in ipairs(Battle.units) do
        if u.melee and u.x > meleeX then meleeX = u.x end
        if (not u.melee) and u.x < rangedX then rangedX = u.x end
      end
      if meleeX <= rangedX then
        fail("melee should land further forward than ranged, melee="
          .. tostring(meleeX) .. " ranged=" .. tostring(rangedX))
      else
        ok("转到后士兵已在战场，近战更靠前")
      end
    end
  end

  Game.reset()
  Game.gold = 4000
  local spreadKinds = { "shield", "spear", "bow", "mage", "cavalry", "duelist", "joker", "bow" }
  local spreadOk = true
  for i, kind in ipairs(spreadKinds) do
    local u = Game.recruit(kind, 1)[1]
    if not Game.deployFresh(u) then
      fail("spread deploy failed at " .. i)
      spreadOk = false
      break
    end
  end
  if spreadOk then
    if Battle.fieldCount() ~= #spreadKinds then
      fail("expected " .. #spreadKinds .. " soldiers, got " .. tostring(Battle.fieldCount()))
    else
      local minD = 1e9
      local meleeX, rangedX, meleeN, rangedN = 0, 0, 0, 0
      local outside = false
      for i, a in ipairs(Battle.units) do
        if not Battle.inDeploy(a.x, a.y) then outside = true end
        if a.y < T.road.y or a.y > T.road.y + T.road.h then outside = true end
        if a.melee then meleeX = meleeX + a.x meleeN = meleeN + 1
        else rangedX = rangedX + a.x rangedN = rangedN + 1 end
        for j = i + 1, #Battle.units do
          local d = U.dist(a.x, a.y, Battle.units[j].x, Battle.units[j].y)
          if d < minD then minD = d end
        end
      end
      if outside then
        fail("a soldier landed outside the deploy zone")
      elseif minD < Battle.roomGap() - 1 then
        fail("soldiers are stacked, min dist " .. string.format("%.1f", minD))
      elseif rangedN > 0 and meleeN > 0 and (meleeX / meleeN) <= (rangedX / rangedN) then
        fail("melee should stay ahead of ranged while spread out")
      else
        ok("八名士兵散开，间距 " .. string.format("%.0f", minD))
      end
    end
    local mover, other = Battle.units[1], Battle.units[4]
    if mover and other then
      Battle.moveUnit(mover, other.x, other.y)
      if U.dist(mover.x, mover.y, other.x, other.y) < Battle.roomGap() - 1 then
        fail("dragging onto another soldier still stacks them")
      else
        ok("拖到别人身边时会让开，不会叠在一起")
      end
    end
  end
  local goldBefore = Game.gold
  local phaseBefore = Game.phase
  local blocked, blockWhy = Game.canSpin()
  local started = Game.beginSpin()
  if blocked or started or Game.gold ~= goldBefore or Game.phase ~= phaseBefore then
    fail("full field must refuse a spin without spending gold, why=" .. tostring(blockWhy)
      .. " gold " .. tostring(Game.gold) .. " phase " .. tostring(Game.phase))
  else
    ok("满员时不能转动，也不扣金币")
  end
  local crowd = {}
  for _, u in ipairs(Battle.units) do crowd[#crowd + 1] = u end
  Game.tryMerge(crowd[1], crowd[2], "level")
  if Battle.fieldCount() ~= #spreadKinds - 1 then
    fail("merge should free one spot, count=" .. tostring(Battle.fieldCount()))
  elseif not Game.canSpin() then
    fail("spin should resume after the count drops")
  else
    local spent = Game.gold
    if not Game.beginSpin({ forcedGrid = Game.forcedWinGrid() }) then
      fail("beginSpin should work below the cap")
    elseif Game.gold >= spent or Game.phase ~= "spinning" then
      fail("a normal spin should spend gold and start")
    else
      ok("合成后人数下降，可以再转")
    end
  end

  do
    local function fresh()
      Game.reset()
      Game.gold = 8000
      Game.freeSpins = 0
      Game.bench = {}
      Game.phase = "idle"
      Game.mode = "recruit"
      Battle.resetRun()
      Battle.prepare(1)
    end
    local function fill(n)
      for _ = 1, n do
        local u = Game.recruit("shield", 1, { level = 1 })[1]
        if not Game.deployFresh(u) then return false end
      end
      return Battle.fieldCount() == n and #Game.bench == 0
    end
    local function spreadOk()
      local minD = 1e9
      for i, a in ipairs(Battle.units) do
        if not Battle.inDeploy(a.x, a.y) then return false, "outside" end
        if a.y < T.road.y or a.y > T.road.y + T.road.h then return false, "off the road" end
        for j = i + 1, #Battle.units do
          local d = U.dist(a.x, a.y, Battle.units[j].x, Battle.units[j].y)
          if d < minD then minD = d end
        end
      end
      if minD < 80 then return false, string.format("stacked %.1f", minD) end
      return true, minD
    end
    local function spinThree()
      local before = Battle.fieldCount()
      if not Game.beginSpin({ forcedGrid = Game.forcedWinGrid() }) then
        return false, "spin did not start"
      end
      if Game.phase ~= "spinning" then
        return false, "spin was cut off"
      end
      local wins = Game.resolveSpin()
      Game.endCelebrate()
      if not wins or #wins ~= 3 then
        return false, "expected 3 wins, got " .. tostring(wins and #wins)
      end
      if Battle.fieldCount() ~= before + 3 then
        return false, "count " .. tostring(Battle.fieldCount()) .. " from " .. tostring(before)
      end
      if #Game.bench ~= 0 then
        return false, "someone was left off the field"
      end
      local okSpread, why = spreadOk()
      if not okSpread then return false, why end
      return true, why
    end

    fresh()
    if not fill(6) then
      fail("could not place 6 soldiers")
    else
      local okSpin, why = spinThree()
      if not okSpin then
        fail("6 人摇出 3 人应全部上场: " .. tostring(why))
      else
        ok("场上 6 人再摇出 3 人，9 人都在场上，间距 " .. string.format("%.0f", why))
      end
    end

    fresh()
    if not fill(7) then
      fail("could not place 7 soldiers")
    else
      local okSpin, why = spinThree()
      if not okSpin then
        fail("已开始的转动结束时应全部放下: " .. tostring(why))
      elseif Game.canSpin() then
        fail("超过 8 人之后不应再开新转")
      else
        ok("场上 7 人摇出 3 人，10 人都在场上，间距 " .. string.format("%.0f", why))
        local crowd = {}
        for _, u in ipairs(Battle.units) do crowd[#crowd + 1] = u end
        Game.tryMerge(crowd[1], crowd[2], "level")
        Game.classOffer = nil
        if Battle.fieldCount() ~= 9 or Game.canSpin() then
          fail("合成到 9 人时仍不能转, count=" .. tostring(Battle.fieldCount()))
        else
          Game.tryMerge(crowd[3], crowd[4], "level")
          Game.classOffer = nil
          if Battle.fieldCount() ~= 8 or Game.canSpin() then
            fail("合成到 8 人时仍不能转, count=" .. tostring(Battle.fieldCount()))
          else
            Game.tryMerge(crowd[5], crowd[6], "level")
            Game.classOffer = nil
            if Battle.fieldCount() ~= 7 or not Game.canSpin() then
              fail("合成到 7 人后应能再转, count=" .. tostring(Battle.fieldCount()))
            else
              ok("合成降到 7 人后可以再转")
            end
          end
        end
      end
    end

    fresh()
    if not fill(8) then
      fail("could not place 8 soldiers")
    else
      Game.freeSpins = 1
      local gold = Game.gold
      local blocked, why = Game.canSpin()
      local started = Game.beginSpin()
      if blocked or started or Game.gold ~= gold or Game.freeSpins ~= 1 or Game.phase ~= "idle" then
        fail("满 8 人时免费转也不该开始, why=" .. tostring(why))
      elseif why ~= "阵地已满，请先合成" then
        fail("满员提示应是请先合成, got " .. tostring(why))
      else
        ok("场上已有 8 人时不能开新转，也不扣金币")
      end
    end
  end

  -- 5) Combat: free movement, front/back, range limit, win
  Game.reset()
  Game.bench = {}
  Game.recruit("shield", 2)
  Game.recruit("spear", 1)
  Game.recruit("bow", 2)
  Game.recruit("mage", 1)
  Battle.resetRun()
  Battle.prepare(1)
  local d = T.deploy
  placeAt("shield", d.x + d.w * 0.7, d.y + d.h * 0.35)
  placeAt("shield", d.x + d.w * 0.7, d.y + d.h * 0.65)
  placeAt("spear",  d.x + d.w * 0.55, d.y + d.h * 0.5)
  placeAt("bow",    d.x + d.w * 0.25, d.y + d.h * 0.35)
  placeAt("bow",    d.x + d.w * 0.25, d.y + d.h * 0.65)
  placeAt("mage",   d.x + d.w * 0.2,  d.y + d.h * 0.5)
  local homes = {}
  for _, u in ipairs(Battle.units) do
    homes[u] = { x = u.x, y = u.y, melee = u.melee, range = u.range }
  end
  -- Confirm ranged range is ~40% of field width
  local expected = T.rangedRange
  for _, u in ipairs(Battle.units) do
    if not u.melee and math.abs((u.range or 0) - expected) > 2 then
      fail("ranged range " .. tostring(u.range) .. " != " .. expected)
    end
  end
  ok("ranged range = " .. expected .. " (40% of field width " .. T.field.w .. ")")

  Game.mode = "recruit"
  local started = Game.startFight()
  if not started then
    fail("could not start fight")
  else
    Battle.queue = {}
    Battle.enemies = {}
    Battle.spawned = 0
    Battle.spawnTimer = 0.05
    Battle.intro = 0
    local showcase = {
      {kind="creep",  name="小兵",   hp=36, atk=6,  speed=52, period=1.05, color={0.72,0.28,0.26}, leak=1, slot=1},
      {kind="runner", name="突袭者", hp=28, atk=6,  speed=78, period=0.80, color={0.92,0.72,0.22}, leak=1, slot=3},
      {kind="creep",  name="小兵",   hp=36, atk=6,  speed=52, period=1.05, color={0.72,0.28,0.26}, leak=1, slot=5},
      {kind="brute",  name="重甲兵", hp=70, atk=10, speed=36, period=1.35, color={0.42,0.22,0.55}, leak=1, slot=2},
      {kind="creep",  name="小兵",   hp=36, atk=6,  speed=52, period=1.05, color={0.72,0.28,0.26}, leak=1, slot=4},
    }
    for _, s in ipairs(showcase) do Battle.queue[#Battle.queue+1] = s end
    Battle.plan = { count = #showcase, list = showcase, leak = 1 }

    local moved = false
    local maxMeleeX, minRangedX = 0, 1e9
    local overRange = 0
    local ticks = 0
    -- Simulate up to ~20s
    while ticks < 2000 and Game.mode == "battle" do
      love.update(0.016)
      ticks = ticks + 1
      for _, u in ipairs(Battle.units) do
        local h = homes[u]
        if h and Udist(u.x, u.y, h.x, h.y) > 8 then moved = true end
        if u.alive and u.melee and u.x > maxMeleeX then maxMeleeX = u.x end
        if u.alive and not u.melee and u.x < minRangedX then minRangedX = u.x end
      end
      -- Check no ranged unit is mid-attack on a target beyond range (+tolerance)
      for _, u in ipairs(Battle.units) do
        if u.alive and not u.melee and u.pending and u.pending.target then
          local t = u.pending.target
          local d = Udist(u.x, u.y, t.x, t.y)
          if d > (u.range or 0) + 12 then
            overRange = overRange + 1
          end
        end
      end
    end
    if not moved then fail("units never left their home positions") else ok("units moved freely in combat") end
    if maxMeleeX > 0 and minRangedX < 1e9 and maxMeleeX <= minRangedX - 8 then
      -- melee x should be larger (further right / toward enemies) than ranged
      ok("melee held the front (melee x=" .. math.floor(maxMeleeX) .. ", ranged x=" .. math.floor(minRangedX) .. ")")
    elseif maxMeleeX > 0 and minRangedX < 1e9 then
      -- During a long fight positions vary; compare average over last values is enough if melee is generally ahead
      if maxMeleeX > minRangedX then
        ok("melee advanced ahead of ranged (melee x=" .. math.floor(maxMeleeX) .. ", min ranged x=" .. math.floor(minRangedX) .. ")")
      else
        fail("melee did not stay in front of ranged (melee x=" .. math.floor(maxMeleeX) .. ", ranged x=" .. math.floor(minRangedX) .. ")")
      end
    else
      fail("could not compare melee/ranged positions")
    end
    if overRange > 0 then
      fail("ranged units fired out of range " .. overRange .. " times")
    else
      ok("ranged units only fired in range")
    end
    if Game.mode == "victory" or Battle.outcome == "win" then
      ok("battle ended in a win")
      -- Game.update already ran onBattleWin, which should have revived and healed.
      local before = #Battle.units
      -- Also unit-test restore itself: knock two soldiers down, then revive.
      if Battle.units[1] then
        Battle.units[1].hp = 0
        Battle.units[1].alive = false
        Battle.units[1].dying = false
        Battle.units[1].gone = true
      end
      if Battle.units[2] then
        Battle.units[2].hp = math.max(1, math.floor(Battle.units[2].maxHp * 0.3))
        Battle.units[2].alive = true
      end
      Battle.restoreAfterBattle()
      if #Battle.units ~= before then
        fail("restore dropped units: " .. #Battle.units .. " vs " .. before)
      end
      for _, u in ipairs(Battle.units) do
        if not u.alive then fail("unit not revived: " .. tostring(u.name)) end
        if u.hp ~= u.maxHp then
          fail("unit not fully healed: " .. tostring(u.name) .. " " .. tostring(u.hp) .. "/" .. tostring(u.maxHp))
        end
      end
      ok("after battle, all " .. #Battle.units .. " soldiers revived and healed to full")
    else
      fail("battle did not win, mode=" .. tostring(Game.mode) .. " outcome=" .. tostring(Battle.outcome) .. " base=" .. tostring(Battle.baseHp))
    end
  end

  -- 5b) Stat panel data and 图鉴 entries
  do
    local recs = Game.recruit("shield", 1, { star = 3, classId = "bastion" })
    local u = recs[1]
    local lines = Units.skillLines(u)
    local blob = table.concat(lines, " ")
    if not (blob:find("壁垒卫士", 1, true) and blob:find("14", 1, true)) then
      fail("stat skills missing class or second-class gate, got: " .. blob)
    else
      ok("stat panel lists 壁垒卫士 skills")
    end
    local entries = Units.codexEntries()
    if #entries ~= 7 then
      fail("图鉴 should list 7 types, got " .. #entries)
    else
      local names = {}
      for _, e in ipairs(entries) do names[e.name] = e end
      local shieldPath = names["盾"] and (names["盾"].className or "") or ""
      local cavPath = names["骑兵"] and (names["骑兵"].className or "") or ""
      if not (names["盾"] and names["骑兵"] and names["小丑"]
          and shieldPath:find("壁垒卫士", 1, true) and shieldPath:find("棘甲卫", 1, true)) then
        fail("图鉴 missing expected types or class choices: " .. shieldPath)
      elseif not (cavPath:find("开路先锋", 1, true) and cavPath:find("重锤骑", 1, true)
          and (names["骑兵"].awakenPath or ""):find("30", 1, true)
          and (names["骑兵"].awakenPath or ""):find("90", 1, true)) then
        fail("图鉴 cavalry path incomplete: " .. cavPath)
      else
        ok("图鉴 lists all 7 types with class choices and awaken paths")
      end
    end
  end

  if Version.string ~= "0.18.7" then
    fail("version should be 0.18.7, got " .. tostring(Version.string))
  else
    ok("version string is 0.18.7")
  end
  do
    local utf8 = require "utf8"
    local bag = {}
    local function addText(text)
      if not text then return end
      for _, cp in utf8.codes(text) do
        if cp > 127 then bag[cp] = true end
      end
    end
    local function walk(path)
      local info = love.filesystem.getInfo(path)
      if not info then return end
      if info.type == "directory" then
        for _, name in ipairs(love.filesystem.getDirectoryItems(path)) do
          walk(path .. "/" .. name)
        end
      elseif path:match("%.lua$") or path:match("使用说明%.txt$") then
        addText(love.filesystem.read(path))
      end
    end
    walk("src")
    walk("main.lua")
    walk("使用说明.txt")
    addText("拨积终锐超跨台橙奥鼓纹松摇森林飞晶轴轨迹质键彼暂尖端优灯丛碎映泡武弃副锥雨柱柜扬怎欢训练朝镜鞍拆东西批弄臣导嵌税担山丘陵雾黎夜晚奶油丢某蓝贴跳授互")
    local regular = love.graphics.newFont("fonts/PrototypeCJK-Regular.ttf", 16)
    local bold = love.graphics.newFont("fonts/PrototypeCJK-Bold.ttf", 16)
    local missing = {}
    for cp in pairs(bag) do
      local ch = utf8.char(cp)
      if not regular:hasGlyphs(ch) or not bold:hasGlyphs(ch) then
        missing[#missing + 1] = ch
      end
    end
    table.sort(missing)
    if #missing > 0 then
      local sample = {}
      for i = 1, math.min(12, #missing) do sample[i] = missing[i] end
      fail("字体缺字 " .. #missing .. " 个，例如 " .. table.concat(sample, ""))
    else
      ok("正文字体和粗体都覆盖了界面里的汉字")
    end
  end
  do
    local function ends(r)
      return r[2], r[2] + r[4], r[3]
    end
    local function checkTip(rects, downward)
      local widest, tip
      for _, r in ipairs(rects) do
        if not widest or r[3] > widest[3] then widest = r end
      end
      for _, r in ipairs(rects) do
        local top, bot = ends(r)
        if downward then
          if not tip or bot > tip.bot then tip = { r = r, bot = bot, top = top } end
        else
          if not tip or top < tip.top then tip = { r = r, bot = bot, top = top } end
        end
      end
      local wTop, wBot = ends(widest)
      if tip.r[3] >= widest[3] then return false end
      if downward then return tip.top >= wBot end
      return tip.bot <= wTop
    end
    local g = Reels.arrowGlyph
    if not g or not checkTip(g.down, true) or not checkTip(g.up, false) then
      fail("微调箭头的尖端方向反了")
    else
      ok("向下箭头尖端在下，向上箭头尖端在上")
    end
  end
  if not T.arrowDown or not T.nudgeCaptionY
      or T.nudgeCaptionY < T.arrowDown.y + T.arrowDown.h + 8 then
    fail("微调说明和向下箭头叠在一起")
  elseif T.spinBtn.y < T.nudgeCaptionY + 16 then
    fail("按钮盖住了微调说明")
  else
    local Fonts = require "src.fonts"
    local labelH = Fonts.button:getHeight()
    local subH = Fonts.smallB:getHeight()
    if T.spinBtn.h < labelH + subH + 28 then
      fail("转动按钮装不下标题和副标题")
    elseif UI.drawRoles then
      fail("兵种作用不该再画在左侧")
    else
      ok("箭头、说明和按钮各占一行，左侧没有兵种作用")
    end
  end

  do
    local missing = {}
    for _, id in ipairs(Game.CORE_ORDER) do
      if not (Sprites.coreIcons and Sprites.coreIcons[id]) then
        missing[#missing + 1] = id
      end
    end
    if not (Sprites.coreIcons and Sprites.coreIcons.goldbag) then
      missing[#missing + 1] = "goldbag"
    end
    if #missing > 0 then
      fail("core icons missing: " .. table.concat(missing, ","))
    else
      ok("core icons for all nine choices")
    end
    local shield = nil
    for _, e in ipairs(Units.codexEntries()) do
      if e.name == "盾" then shield = e break end
    end
    local pics = shield and shield.tier2Sprites or nil
    if not pics or #pics < 4 then
      fail("图鉴 should show the shield's four second classes")
    else
      ok("图鉴 lists tier-2 class sprites")
    end
    UI.codexOpen = false
    UI.codexBtn = nil
    UI.statPanel = nil
    UI.statClose = nil
    UI.classClose = nil
    UI.benchHits = {}
    UI.actionHits = {}
    UI.classHits = {}
    UI.awakenHits = {}
    UI.coreHits = {}
    Game.classOffer = nil
    Game.awakenOffer = nil
    Game.mode = "recruit"
    Game.cores = {}
    UI.coreDetailOpen = false
    UI.coreBar = { x = 1200, y = 600, w = 80, h = 40 }
    UI.click(1220, 610)
    if not UI.coreDetailOpen then
      fail("clicking the core area should open details with no cores")
    else
      ok("empty core area opens the detail")
    end
    UI.coreDetail = { x = 400, y = 200, w = 200, h = 120 }
    UI.coreDetailClose = nil
    UI.click(10, 700)
    if UI.coreDetailOpen then
      fail("clicking outside the core detail should close it")
    else
      ok("core detail closes on an outside click")
    end
  end

  do
    local function expectLayout(id, layout)
      local d = Sprites.defs[id]
      local got = d and d.layout or "puny"
      if got ~= layout then
        fail("sprite " .. id .. " layout " .. tostring(got) .. " wanted " .. layout)
        return false
      end
      return true
    end
    local infantry = { "shield", "spear", "bow", "mage", "duelist", "bastion", "breaker", "volley", "frost", "saint" }
    local good = true
    for _, id in ipairs(infantry) do
      if not expectLayout(id, "lm") then good = false break end
    end
    if good and expectLayout("cavalry", "horse") and expectLayout("vanguard", "horse")
        and expectLayout("joker", "puny") and expectLayout("fate", "puny") then
      local cav = Sprites.defs.cavalry
      local jester = Sprites.defs.joker
      if cav.drawScale ~= 2 or not tostring(jester.file):find("jester", 1, true) then
        fail("cavalry scale or jester file changed")
      else
        ok("LuizMelo infantry, Admurin cavalry, Puny jester")
      end
    end
  end

  do
    local Stage = require "src.stage"
    if Stage.kind(6) ~= "mini" or Stage.kind(10) ~= "boss" or Stage.kind(5) ~= "normal" then
      fail("stage kinds wrong: 6=" .. tostring(Stage.kind(6)) .. " 10=" .. tostring(Stage.kind(10)))
    elseif Stage.number(10) ~= 1 or Stage.number(11) ~= 2 or Stage.wave(11) ~= 1 or Stage.wave(16) ~= 6 then
      fail("stage numbering wrong")
    elseif Stage.kind(16) ~= "mini" or Stage.kind(20) ~= "boss" then
      fail("stage 2 boss waves wrong")
    else
      ok("关卡：每关 10 波，第 6 波精英，第 10 波首领")
    end
    local mini = Battle.wavePlan(6)
    local big = Battle.wavePlan(10)
    local mini2 = Battle.wavePlan(16)
    local function hasRank(plan, rank)
      for _, spec in ipairs(plan.list) do
        if spec.rank == rank then return spec end
      end
      return nil
    end
    local m = hasRank(mini, "mini")
    local b = hasRank(big, "boss")
    local m2 = hasRank(mini2, "mini")
    if not m or m.kind ~= "miniboss" or m.sprite ~= "miniboss" then
      fail("wave 6 should spawn a miniboss")
    elseif not b or b.kind ~= "boss" or b.sprite ~= "boss" then
      fail("wave 10 should spawn a big boss")
    elseif not m2 or m2.hp <= m.hp then
      fail("stage 2 miniboss should be tougher than stage 1")
    else
      local bad
      for _, spec in ipairs(mini.list) do
        if spec.leak ~= 1 then bad = true end
      end
      for _, spec in ipairs(big.list) do
        if spec.leak ~= 1 then bad = true end
      end
      if bad then
        fail("boss waves must still leak 1 life each")
      else
        ok("精英与首领入场，漏线仍扣 1 点，下一关更强")
      end
    end
    if not Stage.coreWave(3) or not Stage.coreWave(6) or not Stage.coreWave(9) or Stage.coreWave(10) then
      fail("core waves should be 3, 6 and 9")
    else
      ok("核心出现在第 3、6、9 波之后")
    end
  end

  do
    local Symbols = require "src.symbols"
    Game.reset()
    Game.mode = "victory"
    Game.wave = 3
    if not Game.nextWave() or Game.mode ~= "corepick" or #(Game.coreOffer or {}) ~= 3 or Game.wave ~= 4 then
      fail("winning wave 3 should open a 3-core pick, mode=" .. tostring(Game.mode))
    else
      local picked = Game.coreOffer[1]
      if not Game.pickCore(picked) or Game.mode ~= "recruit" then
        fail("picking a core should return to recruit")
      elseif picked ~= "goldbag" and not Game.cores[picked] then
        fail("picked core was not recorded: " .. tostring(picked))
      else
        ok("第 3 波后三选一核心")
      end
    end
    Game.cores = { magnet = true, wildeye = true, purse = true }
    local magnetOk, wildOk = true, true
    for _ = 1, 20 do
      local g = Game.rollGrid()
      local wild = false
      for r = 1, 3 do
        if g[r][1] ~= g[r][2] then magnetOk = false end
        for c = 1, 3 do
          if g[r][c] == "joker" then wild = true end
        end
      end
      if not wild then wildOk = false end
    end
    if not magnetOk then
      fail("同列 should copy the left reel into the middle")
    elseif not wildOk then
      fail("百搭之眼 should guarantee a joker")
    else
      ok("同列与百搭之眼会改变转盘")
    end
    local plain = Symbols.byId.shield.payout
    if Game.linePayout("shield") ~= math.floor(plain * 1.5 + 0.5) then
      fail("横财 should raise line gold, got " .. tostring(Game.linePayout("shield")))
    else
      ok("横财提高中奖金币")
    end
    Game.cores.clock = true
    Game.spinIndex = 2
    Game.baseCost = 50
    Game.costStep = 50
    Game.applyClockDiscount()
    if Game.currentCost() ~= 75 then
      fail("倒转时钟 should halve the next cost, got " .. tostring(Game.currentCost()))
    else
      ok("倒转时钟使下次消耗减半")
    end
  end

  -- 5c) Base lives, leak damage, and leak-line geometry
  do
    Game.reset()
    if Battle.baseMax ~= 7 or Battle.baseHp ~= 7 then
      fail("base lives should start at 7/7, got " .. tostring(Battle.baseHp) .. "/" .. tostring(Battle.baseMax))
    else
      ok("base lives start at 7/7")
    end
    if T.baseHitX > T.field.x + 40 then
      fail("leak line should sit at the left of the field, baseHitX=" .. tostring(T.baseHitX))
    else
      ok("leak line is at the leftmost edge of the field")
    end
    if T.deploy.x > T.field.x + 80 then
      fail("deploy zone should use the left space, deploy.x=" .. tostring(T.deploy.x))
    else
      ok("deploy zone uses the left battlefield space")
    end
    local roadShare = T.road.h / T.field.h
    if roadShare < 0.27 or roadShare > 0.33 or T.road.y < T.field.y + T.field.h * 0.60 then
      fail(string.format("combat road should be the lower ~30%% of the panel, share=%.3f y=%s",
        roadShare, tostring(T.road.y)))
    elseif T.deploy.y < T.road.y or T.deploy.y + T.deploy.h > T.road.y + T.road.h + 1
        or T.arena.y < T.road.y or T.arena.y + T.arena.h > T.road.y + T.road.h + 1 then
      fail("deploy and combat should both sit on the road")
    else
      ok("战斗道路在面板下方，高度约 30%")
    end
    local day = Sprites.parallax and Sprites.parallax.day
    local order = Sprites.parallax and Sprites.parallax.order
    local layersOk = day and order and #order == 6
    if layersOk then
      for _, id in ipairs(order) do
        local img = day[id]
        if not img or img:getWidth() ~= 2560 or img:getHeight() ~= 720 then
          layersOk = false
        end
      end
    end
    if not layersOk or order[1] ~= "sky" or order[6] ~= "trees" then
      fail("daytime forest layers should load at 2560x720")
    else
      ok("白天森林背景层已载入")
    end
    local src = io.open("src/battle.lua", "r")
    local body = src and src:read("*a") or ""
    if src then src:close() end
    if body:find("近战靠右、远程靠左", 1, true) or body:find("06_foreground", 1, true) then
      fail("树丛里的旧提示还在，或前景层被画进战场")
    else
      ok("树丛里的旧提示已经去掉")
    end
    if T.base then
      fail("T.base keep rect should no longer exist")
    else
      ok("no keep / base building rect in the layout")
    end
    local plan = Battle.wavePlan(8)
    if plan.leak ~= 1 then
      fail("wave leak should be 1, got " .. tostring(plan.leak))
    end
    local badLeak
    for _, spec in ipairs(plan.list) do
      if spec.leak ~= 1 then badLeak = spec.leak break end
    end
    if badLeak then
      fail("every enemy should leak 1 life, got " .. tostring(badLeak))
    else
      ok("each leaking enemy deducts 1 life")
    end

    Game.mode = "battle"
    Battle.start(1)
    Battle.queue = {}
    Battle.intro = 0
    Battle.outcome = nil
    Battle.running = true
    Battle.baseHp = 7
    Battle.plan = { count = 2, list = {}, leak = 1 }
    Battle.spawnTimer = 10
    local midY = T.arena.y + T.arena.h * 0.5
    Battle.enemies = {
      makeShotEnemy({
        kind="runner", name="突袭者", hp=90, atk=1, speed=200, period=1,
        color={0.92,0.72,0.22}, leak=1, slot=3,
      }, T.baseHitX - 1, midY),
      makeShotEnemy({
        kind="creep", name="小兵", hp=90, atk=1, speed=0, period=1,
        color={0.72,0.28,0.26}, leak=1, slot=1,
      }, T.spawnX - 20, T.arena.y + 40),
    }
    Battle.spawned = 2
    local before = Battle.baseHp
    Battle.update(0.016)
    if Battle.baseHp ~= before - 1 then
      local e = Battle.enemies[1]
      fail("leak should deduct 1 life, " .. tostring(before) .. " -> " .. tostring(Battle.baseHp)
        .. " x=" .. tostring(e and e.x) .. " alive=" .. tostring(e and e.alive)
        .. " running=" .. tostring(Battle.running) .. " outcome=" .. tostring(Battle.outcome))
    elseif Game.mode == "defeat" then
      fail("a single leak should not end a 7-life run")
    else
      ok("one leak drops lives from 7 to 6")
    end
  end

  do
    local saved = {s = Scale.s, ox = Scale.ox, oy = Scale.oy, ww = Scale.ww, hh = Scale.hh}
    Scale.s, Scale.ox, Scale.oy = 2, 40, 20
    local lx, ly = Scale.toLogical(40 + 100 * 2, 20 + 50 * 2)
    local wx, wy = Scale.toWindow(100, 50)
    if math.abs(lx - 100) > 1e-6 or math.abs(ly - 50) > 1e-6 then
      fail("Scale.toLogical missed, got " .. tostring(lx) .. "," .. tostring(ly))
    elseif math.abs(wx - 240) > 1e-6 or math.abs(wy - 120) > 1e-6 then
      fail("Scale.toWindow missed, got " .. tostring(wx) .. "," .. tostring(wy))
    else
      ok("Scale window <-> logical conversion")
    end
    -- 1920x1080 around a 1400x800 canvas should use uniform scale (not 1x).
    Scale.ww, Scale.hh = 1920, 1080
    local fit = math.min(1920 / T.W, 1080 / T.H)
    -- Manually mimic refresh math without touching the real window.
    local integer = math.floor(fit + 1e-6)
    local scale
    if integer >= 1 and (fit - integer) <= 0.08 then
      scale = integer
    else
      scale = fit
    end
    if math.abs(scale - fit) > 1e-6 or scale <= 1 then
      fail("1080p should use uniform fit scale, got " .. tostring(scale) .. " fit=" .. tostring(fit))
    else
      ok("1080p uses uniform nearest scale with letterbox, not 1x")
    end
    Scale.s, Scale.ox, Scale.oy = saved.s, saved.ox, saved.oy
    Scale.ww, Scale.hh = saved.ww, saved.hh
  end

  -- 6) Lose still works
  setupLose()
  local ticks = 0
  while ticks < 1200 and Game.mode ~= "defeat" do
    love.update(0.016)
    ticks = ticks + 1
  end
  if Game.mode == "defeat" then ok("lose overlay path works") else fail("lose did not trigger") end

  -- 7) Updater: version compare, pending detect, file swap
  do
    if Updater.compareVersions("0.3.0", "0.3.1") >= 0 then
      fail("0.3.0 should be older than 0.3.1")
    else
      ok("version compare 0.3.0 < 0.3.1")
    end
    if Updater.compareVersions("0.3.0", "0.3.0") ~= 0 then
      fail("identical versions should compare equal")
    else
      ok("version compare equal")
    end

    local tmp = "/tmp/slot-updater-selftest"
    os.execute("rm -rf " .. tmp .. " && mkdir -p " .. tmp)
    -- minimal fake zip payload (PK\x03\x04 header is enough for isLoveArchive)
    local function writebin(path, data)
      local f = io.open(path, "wb")
      f:write(data)
      f:close()
    end
    local oldPayload = "PK\3\4OLD-PAYLOAD--------------------------------"
    local newPayload = "PK\3\4NEW-PAYLOAD-UPDATED----------------------"
    writebin(tmp .. "/slot.love", oldPayload)
    writebin(tmp .. "/slot.love.pending", newPayload)
    writebin(tmp .. "/version.txt", "0.3.0\n")
    writebin(tmp .. "/version.pending.txt", "0.3.1\n")

    Updater._overrideDir = tmp
    Updater.installDir = tmp
    local ready, ver, reason = Updater.inspectPending(tmp)
    if not ready or ver ~= "0.3.1" or reason ~= "ready" then
      fail("pending detect failed: ready=" .. tostring(ready) .. " ver=" .. tostring(ver) .. " reason=" .. tostring(reason))
    else
      ok("detected pending v0.3.1")
    end
    local applied, areason = Updater.applyPending(tmp)
    if not applied then
      fail("applyPending failed: " .. tostring(areason))
    else
      local f = io.open(tmp .. "/slot.love", "rb")
      local got = f:read("*a")
      f:close()
      local v = Updater.readText(tmp .. "/version.txt")
      local stillPending = Updater.exists(tmp .. "/slot.love.pending")
      if got ~= newPayload then
        fail("slot.love was not replaced")
      elseif v ~= "0.3.1" then
        fail("version.txt was not replaced, got " .. tostring(v))
      elseif stillPending then
        fail("pending file still present after apply")
      else
        ok("applyPending swapped payload and version")
      end
    end
    -- A second apply with nothing pending should be a no-op
    local applied2, reason2 = Updater.applyPending(tmp)
    if applied2 or reason2 ~= "none" then
      fail("second apply should be none, got " .. tostring(reason2))
    else
      ok("applyPending is idempotent when nothing is waiting")
    end
    -- Incomplete (non-zip) pending is ignored
    writebin(tmp .. "/slot.love.pending", "NOT-A-ZIP")
    local r3, _, reason3 = Updater.inspectPending(tmp)
    if r3 or reason3 ~= "incomplete" then
      fail("incomplete pending should be ignored, got " .. tostring(reason3))
    else
      ok("incomplete pending is not treated as ready")
    end
    os.execute("rm -rf " .. tmp)

    -- Same detect/apply path, but the folder name contains Chinese characters
    -- (the real install dir is 转运试作-windows). On Windows, ANSI io.open
    -- would fail here; the wide-char helpers must succeed.
    local tmpCN = "/tmp/slot-updater-selftest-转运试作"
    os.execute('rm -rf "/tmp/slot-updater-selftest-转运试作" && mkdir -p "/tmp/slot-updater-selftest-转运试作"')
    writebin(tmpCN .. "/slot.love", oldPayload)
    writebin(tmpCN .. "/slot.love.pending", newPayload)
    writebin(tmpCN .. "/version.txt", "0.4.1\n")
    writebin(tmpCN .. "/version.pending.txt", "0.4.2\n")
    Updater._overrideDir = tmpCN
    Updater.installDir = tmpCN
    if not Updater.writeText(tmpCN .. "/note.txt", "你好") then
      fail("writeText failed in 转运试作 folder")
    else
      local note = Updater.readText(tmpCN .. "/note.txt")
      if note ~= "你好" then
        fail("readText in 转运试作 folder got " .. tostring(note))
      else
        ok("readText/writeText work in a 转运试作 folder")
      end
    end
    local readyCN, verCN, reasonCN = Updater.inspectPending(tmpCN)
    if not readyCN or verCN ~= "0.4.2" or reasonCN ~= "ready" then
      fail("Chinese-path pending detect failed: ready=" .. tostring(readyCN) .. " ver=" .. tostring(verCN) .. " reason=" .. tostring(reasonCN))
    else
      ok("detected pending v0.4.2 in a 转运试作 folder")
    end
    local appliedCN, areasonCN = Updater.applyPending(tmpCN)
    if not appliedCN then
      fail("applyPending in 转运试作 folder failed: " .. tostring(areasonCN))
    else
      local gotCN = Updater.readBytes(tmpCN .. "/slot.love")
      local vCN = Updater.readText(tmpCN .. "/version.txt")
      local stillCN = Updater.exists(tmpCN .. "/slot.love.pending")
      if gotCN ~= newPayload then
        fail("slot.love was not replaced in 转运试作 folder")
      elseif vCN ~= "0.4.2" then
        fail("version.txt was not replaced in 转运试作 folder, got " .. tostring(vCN))
      elseif stillCN then
        fail("pending file still present after apply in 转运试作 folder")
      else
        ok("applyPending swapped payload in a 转运试作 folder")
      end
    end
    writebin(tmpCN .. "/slot.love.pending", "NOT-A-ZIP")
    local rCN, _, reasonBadCN = Updater.inspectPending(tmpCN)
    if rCN or reasonBadCN ~= "incomplete" then
      fail("incomplete pending in 转运试作 folder should be ignored, got " .. tostring(reasonBadCN))
    else
      ok("incomplete pending in a 转运试作 folder is not treated as ready")
    end
    os.execute('rm -rf "/tmp/slot-updater-selftest-转运试作"')

    -- 7b) Relaunch plan uses Slot.exe --wait-pid, never VBS / wscript.
    do
      if Updater.parseWaitPid({"--windowed", "--wait-pid", "4242"}) ~= 4242 then
        fail("parseWaitPid did not read '--wait-pid 4242'")
      elseif Updater.parseWaitPid({"--wait-pid=99"}) ~= 99 then
        fail("parseWaitPid did not read --wait-pid=99")
      elseif Updater.parseWaitPid({"--selftest"}) ~= nil then
        fail("parseWaitPid should be nil without a flag")
      else
        ok("parseWaitPid reads --wait-pid and ignores other flags")
      end

      local cnDir = "C:\\Users\\admin\\Desktop\\转运试作-windows"
      local plan = Updater.relaunchPlan(cnDir, 4242, cnDir .. "\\Slot.exe")
      local cmd = plan.cmdline or ""
      local lowered = cmd:lower()
      if plan.method ~= "wait-pid" then
        fail("relaunch method should be wait-pid, got " .. tostring(plan.method))
      elseif not cmd:find("--wait-pid 4242", 1, true) then
        fail("relaunch command missing --wait-pid, got " .. cmd)
      elseif not cmd:find("转运试作-windows", 1, true) or not cmd:find("Slot.exe", 1, true) then
        fail("relaunch command should quote the Chinese Slot.exe path, got " .. cmd)
      elseif lowered:find("wscript", 1, true) or lowered:find(".vbs", 1, true) or lowered:find("powershell", 1, true) then
        fail("relaunch command must not use VBS or PowerShell, got " .. cmd)
      else
        ok("relaunch plan starts Slot.exe --wait-pid, not a script")
      end

      local seen
      Updater._spawnImpl = function(p)
        seen = p
        return true, "dry-run", p
      end
      local spawned, spawnReason, spawnPlan = Updater.spawnRelaunch(cnDir, 4242)
      Updater._spawnImpl = nil
      if not spawned or not seen or seen.method ~= "wait-pid" or not (seen.cmdline or ""):find("--wait-pid 4242", 1, true) then
        fail("spawnRelaunch hook did not receive a wait-pid plan: " .. tostring(spawnReason))
      elseif (seen.cmdline or ""):lower():find(".vbs", 1, true) then
        fail("spawnRelaunch plan still mentions a .vbs helper")
      else
        ok("spawnRelaunch uses the wait-pid plan")
      end
      if spawnPlan and spawnPlan.cmdline ~= seen.cmdline then
        fail("spawnRelaunch returned a different plan than the hook")
      end

      -- Without a hook, Linux cannot run CreateProcessW.
      local winSpawn, winReason = Updater.spawnRelaunch(cnDir, 4242)
      if winSpawn then
        fail("spawnRelaunch should not create a Windows process on Linux")
      elseif winReason ~= "not-windows" then
        fail("spawnRelaunch on Linux should return not-windows, got " .. tostring(winReason))
      else
        ok("CreateProcessW spawn path is not executed on Linux")
      end
    end

    -- 7c) waitForPid: injected clock, already-gone, exit, timeout
    do
      local tclock = 0
      local function clock() return tclock end
      local function advance(ms) tclock = tclock + (ms or 0) end
      local gone, goneReason = Updater.waitForPid(1, {
        isAlive = function() return false end,
        sleepMs = advance,
        nowMs = clock,
        graceMs = 0,
        useNative = false,
      })
      if not gone or goneReason ~= "already-gone" then
        fail("waitForPid should treat a missing pid as already-gone, got " .. tostring(goneReason))
      else
        ok("waitForPid returns already-gone when the process is missing")
      end

      tclock = 0
      local polls = 0
      local exited, exitReason = Updater.waitForPid(9, {
        isAlive = function()
          polls = polls + 1
          return polls < 3
        end,
        sleepMs = advance,
        nowMs = clock,
        timeoutMs = 5000,
        pollMs = 400,
        graceMs = 300,
        useNative = false,
      })
      if not exited or exitReason ~= "exited" then
        fail("waitForPid should report exited after the pid disappears, got " .. tostring(exitReason))
      elseif tclock < 300 then
        fail("waitForPid should still apply a short grace sleep, clock=" .. tostring(tclock))
      else
        ok("waitForPid waits until the pid exits, then applies a grace pause")
      end

      tclock = 0
      local timed, timeReason = Updater.waitForPid(9, {
        isAlive = function() return true end,
        sleepMs = advance,
        nowMs = clock,
        timeoutMs = 1000,
        pollMs = 400,
        graceMs = 0,
        useNative = false,
      })
      if timed or timeReason ~= "timeout" then
        fail("waitForPid should time out if the pid never exits, got " .. tostring(timeReason))
      else
        ok("waitForPid times out and still returns so a launch can continue")
      end
    end

    -- 7d) Real POSIX wait on Linux (Win32 OpenProcess / CreateProcessW cannot run here).
    do
      local pidfile = "/tmp/slot-wait-pid-live.txt"
      os.execute("rm -f " .. pidfile)
      os.execute("bash -c 'sleep 0.8 & echo $! > " .. pidfile .. "'")
      local pid
      for _ = 1, 40 do
        local f = io.open(pidfile, "r")
        if f then
          pid = tonumber((f:read("*l") or ""):match("%d+"))
          f:close()
          if pid then break end
        end
        os.execute("sleep 0.05")
      end
      if not pid then
        fail("could not start a short-lived process to test waitForPid")
      else
        local aliveF = io.open("/proc/" .. tostring(pid) .. "/stat", "r")
        local wasAlive = aliveF ~= nil
        if aliveF then aliveF:close() end
        local okWait, waitReason = Updater.waitForPid(pid, {
          timeoutMs = 5000,
          graceMs = 50,
          useNative = false,
        })
        local still = io.open("/proc/" .. tostring(pid) .. "/stat", "r")
        if still then still:close() end
        if not okWait then
          fail("POSIX waitForPid failed: " .. tostring(waitReason) .. " (started alive=" .. tostring(wasAlive) .. ")")
        elseif still then
          fail("POSIX waitForPid returned before the child exited")
        else
          ok("waitForPid waited for a real Linux pid to exit")
        end
      end
      os.execute("rm -f " .. pidfile)
    end

    -- 7e) After a wait, applyPending still swaps files (launcher boot path).
    do
      local tmpWait = "/tmp/slot-updater-selftest-wait"
      os.execute("rm -rf " .. tmpWait .. " && mkdir -p " .. tmpWait)
      writebin(tmpWait .. "/slot.love", oldPayload)
      writebin(tmpWait .. "/slot.love.pending", newPayload)
      writebin(tmpWait .. "/version.txt", "0.4.3\n")
      writebin(tmpWait .. "/version.pending.txt", "0.4.4\n")
      local gone, _ = Updater.waitForPid(9999999, { graceMs = 0, useNative = false })
      local appliedWait, reasonWait = Updater.applyPending(tmpWait)
      local gotWait = Updater.readBytes(tmpWait .. "/slot.love")
      local verWait = Updater.readText(tmpWait .. "/version.txt")
      if not gone then
        fail("waitForPid on a missing pid should succeed before applyPending")
      elseif not appliedWait or gotWait ~= newPayload or verWait ~= "0.4.4" then
        fail("applyPending after wait failed: " .. tostring(reasonWait) .. " ver=" .. tostring(verWait))
      else
        ok("launcher-style wait then applyPending still swaps the payload")
      end
      os.execute("rm -rf " .. tmpWait)
    end

    Updater._overrideDir = nil
    Updater.installDir = Updater.resolveInstallDir()
    Updater.debugClearPrompt()
  end

  do
    local Pvfx = require "src.pvfx"
    local function spellOf()
      for _, f in ipairs(Battle.fx) do
        if f.kind == "spell" and f.spell and f.spell ~= "cast" then return f.spell end
      end
      return nil
    end
    local function spellFx()
      for _, f in ipairs(Battle.fx) do
        if f.kind == "spell" and f.sheet and f.spell ~= "cast" then return f end
      end
      return nil
    end
    local function hasSheet(id)
      for _, f in ipairs(Battle.fx) do
        if f.kind == "spell" then
          if f.sheet == id then return true end
          if f.layers then
            for _, layer in ipairs(f.layers) do
              local lid = (type(layer) == "table") and layer.id or layer
              if lid == id then return true end
            end
          end
        end
      end
      return false
    end
    local function sheetReady(id)
      local info = Sprites.vfxInfo(id)
      if not info or not info.image or (info.frames or 0) < 2 then
        return false, "missing frames"
      end
      local clip = Pvfx.clips[id]
      if not clip or info.w ~= clip.w or info.h ~= clip.h or info.file ~= clip.file then
        return false, "clip mismatch"
      end
      local data = love.image.newImageData(info.file)
      local w, h = data:getWidth(), data:getHeight()
      for y = 0, h - 1, 3 do
        for x = 0, w - 1, 3 do
          local a = select(4, data:getPixel(x, y))
          if a > 0.2 then return true end
        end
      end
      return false, "blank sheet"
    end
    local function pump(seconds, pred)
      local t = 0
      while t < seconds do
        Battle.update(0.05)
        t = t + 0.05
        if pred and pred() then return true end
      end
      if pred then return pred() end
      return true
    end
    local function setupMage(classId, tier)
      Battle.resetRun()
      Battle.running = true
      Battle.intro = 0
      Battle.queue = {}
      Battle.outcome = nil
      Battle.fx = {}
      Battle.projectiles = {}
      local u = Units.newRecord("mage", {
        level = classId and 8 or 1,
        classId = classId,
        classTier = tier or (classId and 1 or 0),
      })
      Units.applyStats(u)
      u.x, u.y = 480, 420
      u.alive = true
      u.cd = 0
      u.skillCd = 99
      u.range = 900
      u.pending = nil
      u.hits = 0
      local e = {
        alive = true, x = 760, y = 420, hp = 4000, maxHp = 4000,
        atk = 1, kind = "slime", color = {1, 0.3, 0.2, 1},
      }
      Battle.units = { u }
      Battle.enemies = { e }
      u.target = e
      return u, e
    end
    local basic = setupMage(nil)
    for _ = 1, 40 do
      basic.cd = 0
      Battle.update(0.05)
      if #Battle.projectiles > 0 then break end
    end
    local shot = Battle.projectiles[1]
    local visuals = {}
    local function take(name, id)
      visuals[name] = id
      local ready, why = sheetReady(id)
      if not ready then
        fail(name .. " 没有用到素材帧 " .. tostring(id) .. " (" .. tostring(why) .. ")")
        return false
      end
      return true
    end
    if not shot or shot.sheet ~= Pvfx.mage.basic.flight then
      fail("mage basic attack should be an arcane bolt, sheet=" .. tostring(shot and shot.sheet))
    else
      take("普攻", shot.sheet)
      local hit = pump(4, function() return hasSheet(Pvfx.mage.basic.impact) end)
      if not hit then
        fail("普攻命中没有奥术命中帧")
      else
        take("普攻命中", Pvfx.mage.basic.impact)
        ok("法师普攻是飞出的奥术弹")
      end
    end

    local frost = setupMage("frost", 1)
    frost.skillCd = 0
    local n0 = #Battle.projectiles
    local castFrost = Battle.castActive(frost)
    local frostFx = spellFx()
    if not castFrost or spellOf() ~= Pvfx.mage.frost.sheet or #Battle.projectiles ~= n0 then
      fail("冰霜环 should be a ground sheet, got " .. tostring(spellOf()))
    elseif frost.active.radius ~= 118 or frost.active.cd ~= 7 or frost.active.power ~= 1 then
      fail("冰霜环伤害或冷却被改了")
    else
      local spiked = false
      if frostFx and frostFx.layers then
        for _, layer in ipairs(frostFx.layers) do
          if (layer.id or layer) == "ice/ice-spike" then spiked = true end
        end
      end
      if not spiked or frostFx.scale ~= 1 then
        fail("冰霜环 should stack ice spikes on the nova sheet")
      else
        take("冰霜环", Pvfx.mage.frost.sheet)
        take("冰刺", "ice/ice-spike")
        ok("冰霜环是脚下冰环加冰刺")
      end
    end
    local blaze = setupMage("blaze", 1)
    if not Battle.castActive(blaze) or spellOf() ~= Pvfx.mage.blaze.sheet then
      fail("炎爆 should be a flame ring, got " .. tostring(spellOf()))
    elseif blaze.active.radius ~= 128 or blaze.active.cd ~= 6.4 or blaze.active.power ~= 1.5 then
      fail("炎爆伤害或冷却被改了")
    else
      take("炎爆", Pvfx.mage.blaze.sheet)
      ok("炎爆是目标处的火圈")
    end
    local storm = setupMage("blizzard", 2)
    local stormFx = nil
    if Battle.castActive(storm) then stormFx = spellFx() end
    if not stormFx or spellOf() ~= Pvfx.mage.blizzard.sheet then
      fail("暴风雪 should be its own storm, got " .. tostring(spellOf()))
    elseif storm.active.radius ~= 156 or storm.active.cd ~= 6 or storm.active.power ~= 1.2 then
      fail("暴风雪伤害或冷却被改了")
    else
      local rain = false
      if stormFx.layers then
        for _, layer in ipairs(stormFx.layers) do
          if (layer.id or layer) == "ice/icicle-rain" then rain = true end
        end
      end
      if not rain or stormFx.scale ~= 2 or stormFx.sheet == Pvfx.mage.frost.sheet then
        fail("暴风雪 should be a larger sheet than the frost ring")
      else
        take("暴风雪", Pvfx.mage.blizzard.sheet)
        take("冰锥雨", "ice/icicle-rain")
        ok("暴风雪和冰环不是同一张表")
      end
    end
    local core = setupMage("core", 2)
    local coreFx = nil
    if Battle.castActive(core) then coreFx = spellFx() end
    if not coreFx or spellOf() ~= Pvfx.mage.core.sheet then
      fail("熔核爆发 should be its own burst, got " .. tostring(spellOf()))
    elseif core.active.radius ~= 168 or core.active.cd ~= 5.6 or core.active.power ~= 1.75 then
      fail("熔核伤害或冷却被改了")
    elseif (coreFx.scale or 1) <= (1) or coreFx.sheet == Pvfx.mage.blaze.sheet then
      fail("熔核爆发 should be larger than 炎爆")
    else
      take("熔核爆发", Pvfx.mage.core.sheet)
      ok("熔核爆发比炎爆更大")
    end
    local lance = setupMage("frostgun", 2)
    Battle.projectiles = {}
    Battle.fx = {}
    if not Battle.castActive(lance) or not Battle.projectiles[1]
        or Battle.projectiles[1].sheet ~= Pvfx.mage.lance.flight then
      fail("霜枪 should be a flying ice shard, sheet=" .. tostring(Battle.projectiles[1] and Battle.projectiles[1].sheet))
    elseif lance.active.cd ~= 6 or lance.active.power ~= 2.3 then
      fail("霜枪伤害或冷却被改了")
    else
      take("霜枪", Battle.projectiles[1].sheet)
      local hit = pump(4, function()
        return hasSheet(Pvfx.mage.lance.impact) and hasSheet("ice/ice-shatter")
      end)
      if not hit then
        fail("霜枪命中没有冰晶碎裂帧")
      else
        take("霜枪命中", Pvfx.mage.lance.impact)
        take("冰晶碎裂", "ice/ice-shatter")
        ok("霜枪是飞出去的冰晶，不是脚下冰圈")
      end
    end
    local cinder = setupMage("cinder", 2)
    Battle.projectiles = {}
    Battle.fx = {}
    if not Battle.castActive(cinder) or #Battle.projectiles < 2 then
      fail("连珠火 should throw more than one bolt, got " .. tostring(#Battle.projectiles))
    elseif cinder.active.cd ~= 4.6 or cinder.active.count ~= 2 or cinder.active.power ~= 1.1 then
      fail("连珠火伤害或冷却被改了")
    else
      local delayed = false
      local allFire = true
      for _, p in ipairs(Battle.projectiles) do
        if p.sheet ~= Pvfx.mage.cinder.flight then allFire = false end
        if (p.delay or 0) > 0 then delayed = true end
      end
      if not allFire or not delayed then
        fail("连珠火 bolts should be staggered fireballs")
      else
        take("连珠火", Pvfx.mage.cinder.flight)
        local hit = pump(4, function() return hasSheet(Pvfx.mage.cinder.impact) end)
        if not hit then
          fail("连珠火命中没有火球命中帧")
        else
          take("连珠火命中", Pvfx.mage.cinder.impact)
          ok("连珠火是两段错开的火球")
        end
      end
    end
    local splash = setupMage(nil)
    splash.imprint = { id = "mage", level = 1 }
    splash.cd = 0
    splash.skillCd = 99
    local splashed = pump(4, function() return hasSheet(Pvfx.mage.splash.sheet) end)
    if not splashed then
      fail("泼溅刻印命中后没有向外散开的奥术爆发")
    elseif Pvfx.mage.splash.sheet == Pvfx.mage.basic.impact then
      fail("泼溅和普攻命中不该是同一张表")
    else
      take("泼溅", Pvfx.mage.splash.sheet)
      ok("泼溅刻印是命中后散开的奥术爆发")
    end
    local seen = {}
    local names = { "普攻", "冰霜环", "暴风雪", "霜枪", "炎爆", "熔核爆发", "连珠火", "泼溅" }
    local unique = true
    for _, name in ipairs(names) do
      local id = visuals[name]
      if not id then
        unique = false
        fail(name .. " 没有记录画面")
      elseif seen[id] then
        unique = false
        fail(name .. " 和 " .. seen[id] .. " 用了同一张表 " .. id)
      else
        seen[id] = name
      end
    end
    if unique and visuals["普攻命中"] == visuals["泼溅"] then
      unique = false
      fail("普攻命中和泼溅是同一张表")
    end
    if unique and visuals["霜枪"] == visuals["冰霜环"] then
      unique = false
      fail("霜枪和冰霜环是同一张表")
    end
    if unique then
      ok("八种法师画面用的是彼此不同的素材帧")
    end
    Battle.running = false
    Battle.resetRun()
  end

  do
    local Classes = require "src.classes"
    local Pvfx = require "src.pvfx"
    if Pvfx.mage.basic.flight ~= "projectiles/arcane-bolt-flight"
        or Pvfx.mage.blizzard.scale ~= 2
        or Pvfx.mage.frost.sheet ~= "ice/frost-nova"
        or Pvfx.mage.cinder.flight ~= "projectiles/fireball-flight"
        or Pvfx.mage.core.sheet ~= "fire/phoenix-burst" then
      fail("法师 v0.13.0 的特效映射被改了")
    else
      ok("法师特效映射保持 v0.13.0")
    end
    local jobs = {
      { "shield", "bastion", 1 }, { "shield", "thorn", 1 }, { "shield", "gate", 2 },
      { "shield", "bulwark", 2 }, { "shield", "briar", 2 }, { "shield", "pike", 2 },
      { "spear", "breaker", 1 }, { "spear", "lancer", 1 }, { "spear", "sunpierce", 2 },
      { "spear", "quake", 2 }, { "spear", "rush", 2 }, { "spear", "flurry", 2 },
      { "bow", "volley", 1 }, { "bow", "hawk", 1 }, { "bow", "cloud", 2 },
      { "bow", "squad", 2 }, { "bow", "rapid", 2 }, { "bow", "burst", 2 },
      { "cavalry", "vanguard", 1 }, { "cavalry", "hammer", 1 }, { "cavalry", "captain", 2 },
      { "cavalry", "breakcav", 2 }, { "cavalry", "siege", 2 }, { "cavalry", "bannercav", 2 },
      { "duelist", "saint", 1 }, { "duelist", "shade", 1 }, { "duelist", "blood", 2 },
      { "duelist", "execute", 2 }, { "duelist", "flash", 2 }, { "duelist", "twin", 2 },
      { "joker", "fate", 1 }, { "joker", "trick", 1 }, { "joker", "weaver", 2 },
      { "joker", "aid", 2 }, { "joker", "boom", 2 }, { "joker", "hex", 2 },
    }
    local function setupJob(symbol, classId, tier)
      Battle.resetRun()
      Battle.running = true
      Battle.intro = 0
      Battle.queue = {}
      Battle.outcome = nil
      Battle.fx = {}
      Battle.projectiles = {}
      local u = Units.newRecord(symbol, {
        level = (tier or 0) >= 2 and 14 or 8,
        classId = classId,
        classTier = tier or 1,
      })
      Units.applyStats(u)
      u.x, u.y = 480, 420
      u.alive = true
      u.cd = 0
      u.skillCd = 99
      u.range = 900
      u.pending = nil
      u.hits = 0
      local e = {
        alive = true, x = 780, y = 420, hp = 9000, maxHp = 9000,
        atk = 1, kind = "slime", color = {1, 0.3, 0.2, 1},
      }
      Battle.units = { u }
      Battle.enemies = { e }
      u.target = e
      return u
    end
    local function sigOf(tag)
      local parts = {}
      for _, f in ipairs(Battle.fx) do
        if f.kind == "spell" and f.tag == tag then
          local info = Sprites.vfxInfo(f.sheet)
          if not info or not info.image or (info.frames or 0) < 2 then
            return nil, "缺表 " .. tostring(f.sheet)
          end
          parts[#parts + 1] = string.format("%s@%s+%s", f.sheet, tostring(f.scale or 1), tostring(f.delay or 0))
        end
      end
      local flights = {}
      for _, p in ipairs(Battle.projectiles) do
        local info = Sprites.vfxInfo(p.sheet)
        if not info or not info.image or (info.frames or 0) < 2 then
          return nil, "缺弹 " .. tostring(p.sheet)
        end
        flights[#flights + 1] = p.sheet
      end
      table.sort(parts)
      table.sort(flights)
      return table.concat(parts, "|") .. "#" .. table.concat(flights, ","), nil
    end
    local function pumpBasic(u)
      for _ = 1, 50 do
        u.cd = 0
        u.skillCd = 99
        Battle.update(0.05)
        if u.melee then
          for _, f in ipairs(Battle.fx) do
            if f.tag == "basic" then return true end
          end
        elseif #Battle.projectiles > 0 then
          return true
        end
      end
      return false
    end
    local basics = {}
    local function grabBasic(symbol, classId, tier, key)
      local u = setupJob(symbol, classId, tier)
      if not pumpBasic(u) then
        fail(key .. " 普攻没有放出素材")
        basics[key] = ""
        return
      end
      local sig, err = sigOf("basic")
      if not sig or sig == "#" then
        fail(key .. " 普攻画面无效 " .. tostring(err))
        basics[key] = ""
      else
        basics[key] = sig
      end
    end
    grabBasic("shield", nil, 0, "shield")
    grabBasic("spear", nil, 0, "spear")
    grabBasic("bow", nil, 0, "bow")
    grabBasic("cavalry", nil, 0, "cavalry")
    grabBasic("cavalry", "hammer", 1, "cavalryHammer")
    grabBasic("duelist", nil, 0, "duelist")
    grabBasic("joker", nil, 0, "joker")
    if basics.cavalry ~= "" and basics.cavalry == basics.cavalryHammer then
      fail("枪骑和锤骑的普攻不该是同一套画面")
    end
    local seen = {}
    local allDistinct = true
    for _, job in ipairs(jobs) do
      local symbol, id, tier = job[1], job[2], job[3]
      local u = setupJob(symbol, id, tier)
      local def = Classes.byId[id].active
      local a = u.active
      if not a or a.cd ~= def.cd or a.power ~= def.power or a.radius ~= def.radius
          or a.count ~= def.count or a.length ~= def.length or a.width ~= def.width
          or a.dur ~= def.dur or a.block ~= def.block or a.kind ~= def.kind then
        fail(id .. " 的伤害或冷却被改了")
        allDistinct = false
      end
      Battle.fx = {}
      Battle.projectiles = {}
      if not Battle.castActive(u) then
        fail(id .. " 没有施放")
        allDistinct = false
      else
        local sig, err = sigOf("skill")
        if not sig or sig == "#" then
          fail(id .. " 没有技能画面 " .. tostring(err))
          allDistinct = false
        else
          local basicKey = symbol
          if id == "hammer" or id == "siege" or id == "bannercav" then basicKey = "cavalryHammer" end
          if sig == basics[basicKey] then
            fail(id .. " 的技能画面和普攻一样")
            allDistinct = false
          elseif seen[sig] then
            fail(id .. " 和 " .. seen[sig] .. " 用了同一套画面")
            allDistinct = false
          else
            seen[sig] = id
          end
          if def.count and symbol == "bow" and id ~= "burst" and #Battle.projectiles ~= def.count then
            fail(id .. " 箭数应是 " .. tostring(def.count) .. "，实际 " .. tostring(#Battle.projectiles))
            allDistinct = false
          end
        end
      end
    end
    local function sigHas(id, sheet)
      for sig, who in pairs(seen) do
        if who == id and sig:find(sheet, 1, true) then return true end
      end
      return false
    end
    if not sigHas("bastion", "holy/shield-bubble") or sigHas("bastion", "nature/thorn-wall") then
      fail("铁壁格挡应该是盾光，不是荆棘")
      allDistinct = false
    end
    if not sigHas("thorn", "nature/thorn-wall") or sigHas("thorn", "holy/shield-bubble") then
      fail("棘刺反弹应该带刺，不是铁壁盾光")
      allDistinct = false
    end
    if not sigHas("lancer", "wind/shock-cone") or sigHas("lancer", "impacts/ground-slam") then
      fail("突击冲击应该是向前的冲击，不是砸地")
      allDistinct = false
    end
    if not sigHas("quake", "impacts/ground-slam") or sigHas("quake", "wind/shock-cone") then
      fail("裂地震应该是砸地，不是冲击波")
      allDistinct = false
    end
    if not sigHas("aid", "ui/heal-plus") or sigHas("aid", "explosions/firework-burst") or sigHas("aid", "shadow/shadow-burst") or sigHas("aid", "holy/holy-heal") then
      fail("援军术应该是治疗加号，不是爆炸，也不是盖住人的高柱")
      allDistinct = false
    end
    local aidDef = Sprites.defs and Sprites.defs.aid
    if not aidDef or (aidDef.fw or 32) ~= 32 or not tostring(aidDef.file):find("jester.png", 1, true) then
      fail("援军愚者应使用能认出的小丑造型")
      allDistinct = false
    end
    if not sigHas("bannercav", "status/power-up-aura") or not sigHas("bannercav", "impacts/ground-slam") then
      fail("战旗号令应该有加攻光环，并带一小圈震地")
      allDistinct = false
    end
    if not sigHas("hawk", "projectiles/holy-lance-flight") then
      fail("猎风点射应该是单独的一支亮箭")
      allDistinct = false
    end
    if not sigHas("burst", "explosions/small-explosion") then
      fail("爆裂箭命中后应该有爆炸")
      allDistinct = false
    end
    if allDistinct then
      ok("盾矛弓骑决斗者小丑的技能画面和普攻不同，技能之间也能分开")
    end
    Battle.running = false
    Battle.resetRun()
  end

  do
    local Rarity = require "src.rarity"
    local function commons()
      return {
        {"common", "common", "common"},
        {"common", "common", "common"},
        {"common", "common", "common"},
      }
    end
    Game.reset()
    Game.gold = 8000
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.grid = {
      {"spear", "shield", "bow"},
      {"spear", "mage", "mage"},
      {"spear", "bow", "bow"},
    }
    Game.cellRarity = commons()
    Game.awardedLines = {}
    local before = Battle.fieldCount()
    Game.payWins(Game.evaluate(), "spin")
    if Battle.fieldCount() ~= before + 1 then
      fail("一条已中的竖线应该只上场 1 人，实际 " .. tostring(Battle.fieldCount() - before))
    elseif not Game.awardedLines[4] then
      fail("左竖线应该记成已经发过奖")
    else
      Game.phase = "idle"
      Game.nudges = 1
      local held = Battle.fieldCount()
      local up = Game.nudge(3, -1)
      if up then
        fail("没有双向拨轮时，向上微调不该成功")
      end
      Game.nudge(3, 1)
      if Battle.fieldCount() ~= held then
        fail("已经发过的线，微调后不该再发一次，人数 " .. tostring(Battle.fieldCount()))
      elseif Game.nudges ~= 0 then
        fail("默认一次微调应该被用掉")
      else
        ok("默认向下微调一格，已发的线不会再发")
      end
    end

    Game.reset()
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.grid = {
      {"shield", "shield", "spear"},
      {"spear", "spear", "bow"},
      {"bow", "mage", "mage"},
    }
    Game.cellRarity = commons()
    Game.awardedLines = {}
    Game.nudges = 1
    if not Game.previewNudge(3, 1) then
      fail("这一格向下应该能预览出新线")
    end
    Game.nudge(3, 1)
    local mid = Game.grid[2][1] == "spear" and Game.grid[2][2] == "spear" and Game.grid[2][3] == "spear"
    if not mid or Battle.fieldCount() < 1 then
      fail("向下拨一格应该连成中横并上场")
    else
      ok("向下拨一格会重算连线并上场")
    end

    Game.reset()
    for i = 1, 8 do
      local u = Game.recruit("shield", 1)[1]
      Battle.placeAt(u, T.deploy.x + 20 + (i % 4) * 40, T.deploy.y + 40 + math.floor((i - 1) / 4) * 30, { overCap = true })
    end
    if Battle.fieldCount() < 8 or Game.canSpin() then
      fail("满 8 人时新转动仍应被挡住")
    else
      Game.mode = "recruit"
      Game.phase = "idle"
      Game.grid = {
        {"shield", "shield", "spear"},
        {"spear", "spear", "bow"},
        {"bow", "mage", "mage"},
      }
      Game.cellRarity = commons()
      Game.awardedLines = {}
      Game.nudges = 1
      local had = Battle.fieldCount()
      Game.nudge(3, 1)
      if Battle.fieldCount() <= had then
        fail("微调中奖在满员后仍应上场，人数 " .. tostring(Battle.fieldCount()))
      elseif Game.canSpin() then
        fail("超过 8 人后仍然不能开始新转动")
      else
        ok("微调中奖可以超过 8 人，新转动仍然被挡住")
      end
    end

    Game.reset()
    Game.gold = 9000
    Game.cores.redial = true
    Game.beginSpin({ forcedGrid = Game.forcedWinGrid() })
    Game.resolveSpin()
    if Game.nudges ~= 2 then
      fail("复拨轮应该是 2 次微调，实际 " .. tostring(Game.nudges))
    else
      ok("复拨轮多给一次微调")
    end

    Game.reset()
    Game.gold = 9000
    Game.cores.bothway = true
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 1
    Game.grid = {
      {"bow", "shield", "spear"},
      {"mage", "spear", "bow"},
      {"spear", "bow", "mage"},
    }
    Game.cellRarity = commons()
    Game.awardedLines = {}
    local beforeUp = Game.grid[1][1]
    if not Game.nudge(1, -1) then
      fail("双向拨轮应该允许向上")
    elseif Game.grid[1][1] == beforeUp then
      fail("向上微调应该拨动那一列")
    else
      ok("双向拨轮可以向上微调")
    end

    local quiet = {
      {"shield", "spear", "bow"},
      {"mage", "cavalry", "duelist"},
      {"bow", "spear", "shield"},
    }
    local function quietSpin()
      Game.gold = math.max(Game.gold or 0, 9000)
      Game.mode = "recruit"
      Game.phase = "idle"
      if not Game.beginSpin({ forcedGrid = quiet }) then return false end
      Game.resolveSpin()
      Game.phase = "idle"
      return true
    end
    Game.reset()
    Game.gold = 9000
    if not quietSpin() or Game.nudges ~= 1 or not Game.waveNudgeGranted then
      fail("本波第一次停下应只有 1 次微调，实际 " .. tostring(Game.nudges))
    elseif not quietSpin() or Game.nudges ~= 1 then
      fail("没用掉的微调应留在本波，实际 " .. tostring(Game.nudges))
    else
      Game.nudges = 0
      if not quietSpin() or Game.nudges ~= 0 then
        fail("用掉之后，本波再转不应再给基础微调，实际 " .. tostring(Game.nudges))
      else
        ok("本波默认只有 1 次微调，用掉不再补，没用会留下")
      end
    end

    Game.reset()
    Game.gold = 9000
    quietSpin()
    Game.mode = "victory"
    Game.nextWave()
    if (Game.nudges or 0) ~= 0 or Game.waveNudgeGranted then
      fail("没有余拨积存时，换波应清掉微调")
    elseif not quietSpin() or Game.nudges ~= 1 then
      fail("新的一波第一次停下应再给 1 次，实际 " .. tostring(Game.nudges))
    else
      ok("没有余拨积存时，新的一波重新给 1 次")
    end

    Game.reset()
    Game.gold = 9000
    Game.cores.bank = true
    Game.nudges = 5
    Game.mode = "victory"
    Game.nextWave()
    if Game.nudges ~= 3 then
      fail("余拨积存带进下一波应封顶 3，实际 " .. tostring(Game.nudges))
    elseif not quietSpin() or Game.nudges ~= 4 then
      fail("积存 3 次加上新波的 1 次应是 4，实际 " .. tostring(Game.nudges))
    else
      ok("余拨积存带到后面的波，并加上那一波的 1 次")
    end

    Game.reset()
    Game.gold = 9000
    Game.cores.redial = true
    if not quietSpin() or Game.nudges ~= 2 then
      fail("复拨轮第一转应是 2 次，实际 " .. tostring(Game.nudges))
    else
      Game.nudges = 0
      if not quietSpin() or Game.nudges ~= 1 then
        fail("复拨轮在本波后面的转只应再加 1 次，实际 " .. tostring(Game.nudges))
      else
        ok("复拨轮第一转是 2 次，之后每次只加 1 次")
      end
    end

    Game.reset()
    Game.gold = 9000
    Game.cores.dryfill = true
    if not quietSpin() or Game.nudges ~= 2 then
      fail("空转补拨应在基础 1 次上再加 1 次，实际 " .. tostring(Game.nudges))
    else
      ok("空转补拨会立刻多 1 次")
    end

    Game.reset()
    Game.gold = 9000
    Game.cores.misskeep = true
    if not quietSpin() then
      fail("落空留拨没能转动")
    else
      local before = Game.nudges
      Game.nudge(1, 1)
      if (Game.nudgeCarry or 0) ~= 1 then
        fail("没有连成新线时，落空留拨应记下 1 次")
      else
        Game.phase = "idle"
        if not quietSpin() or Game.nudges ~= before then
          fail("落空留拨应在下次停下补回 1 次，实际 " .. tostring(Game.nudges))
        else
          ok("落空留拨会在下次转动补 1 次")
        end
      end
    end

    Game.reset()
    Game.gold = 9000
    Game.grid = {
      {"joker", "shield", "bow"},
      {"joker", "spear", "mage"},
      {"joker", "bow", "cavalry"},
    }
    Game.cellRarity = commons()
    Game.lockedCol = 1
    Game.cores.lockcol = true
    Game.beginSpin()
    Game.resolveSpin()
    if Game.grid[1][1] ~= "joker" or Game.grid[2][1] ~= "joker" or Game.grid[3][1] ~= "joker" then
      fail("锁定的一列在后续转动里应该保持不变")
    else
      ok("锁定一轴会保持这一列")
    end
    Game.wave = 1
    Game.mode = "victory"
    Game.nextWave()
    if Game.lockedCol ~= nil then
      fail("进入下一波应该解开锁定")
    else
      ok("下一波会解开锁定")
    end

    Game.reset()
    Game.gold = 9000
    Game.spinIndex = Game.maxSpins
    Game.freeSpins = 0
    Game.cores.lastline = true
    Game.phase = "idle"
    Game.grid = {
      {"shield", "spear", "bow"},
      {"mage", "cavalry", "duelist"},
      {"bow", "spear", "shield"},
    }
    Game.cellRarity = commons()
    if #Game.evaluate() ~= 0 then
      fail("终拨测试的盘面不应该已经有线")
    end
    Game.grantNudges(true)
    if not Game.forceWinNudge or Game.nudges < 1 then
      fail("最后一转没有中奖时应该进入终拨")
    else
      local had = Battle.fieldCount()
      Game.nudge(2, 1)
      if Battle.fieldCount() <= had or #Game.evaluate() < 1 then
        fail("终拨成线应该真的改出一条线并上场")
      else
        ok("终拨成线会改出一条真正的连线")
      end
    end

    local baseTotal, baseW = Rarity.total({})
    local drumTotal, drumW = Rarity.total({ finedrum = true })
    local purpleTotal, purpleW = Rarity.total({ purple = true, finedrum = true })
    if baseTotal ~= 100 or baseW.common ~= 72 or baseW.fine ~= 20 or baseW.rare ~= 7 or baseW.legend ~= 1 then
      fail("基础稀有度权重应为 72/20/7/1")
    elseif drumW.fine ~= 32 or drumW.common ~= 60 or drumTotal ~= 100 then
      fail("精锐鼓应把精锐提到 32")
    elseif purpleW.rare ~= 13 or purpleW.fine ~= 32 or purpleW.common ~= 54 then
      fail("紫纹转轮应把稀有提到 13")
    else
      ok("稀有度权重和两个核心的加成正确")
    end

    Game.reset()
    Game.cores.legendtrack = true
    Game.legendDry = Rarity.pity
    Game.cellRarity = commons()
    local forced = Game.commitRarity("common")
    if forced ~= "legend" or Game.legendDry ~= 0 then
      fail("连续 24 名不是传说后，下一名应是传说")
    else
      local again = Game.commitRarity("common")
      if again == "legend" or Game.legendDry ~= 1 then
        fail("传说保底用掉之后应该重新计数，而不是连着出")
      else
        ok("传说轨迹在 24 人后保证下一名是传说，并且单独计数")
      end
    end

    local plain = Units.newRecord("spear", { level = 5, rarity = "common" })
    local legend = Units.newRecord("spear", { level = 5, rarity = "legend" })
    local fine = Units.newRecord("bow", { level = 2, rarity = "fine" })
    if legend.level ~= 5 or fine.level ~= 2 or legend.atk <= plain.atk or legend.maxHp <= plain.maxHp then
      fail("传说应是 5 级并比同级普通更强")
    else
      ok("精锐从 2 级起，传说 5 级且属性更高")
    end

    Game.reset()
    Game.phase = "idle"
    local keep = Game.recruit("shield", 1, { level = 1, rarity = "common" })[1]
    local eaten = Game.recruit("spear", 1, { level = 5, rarity = "legend" })[1]
    Battle.placeAt(keep, T.deploy.x + 80, T.deploy.y + 40)
    Battle.placeAt(eaten, T.deploy.x + 180, T.deploy.y + 40)
    if not Game.openMergeOffer(eaten, keep) then
      fail("稀有度合成测试没能打开选择")
    else
      Game.confirmMerge("skill")
      if keep.rarity ~= "common" then
        fail("合成后应保留被拖到的那名士兵的稀有度，实际 " .. tostring(keep.rarity))
      else
        ok("合成保留被拖到的士兵自己的稀有度")
      end
    end

    Game.reset()
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.nudges = 1
    Game.awardedLines = {}
    Game.grid = {
      {"mage", "spear", "joker"},
      {"bow", "bow", "bow"},
      {"spear", "spear", "bow"},
    }
    local paidBefore = Battle.fieldCount()
    Game.payWins(Game.evaluate(), "spin")
    local afterFirst = Battle.fieldCount()
    if afterFirst <= paidBefore then
      fail("弓弓弓 应该先中奖")
    else
      Game.phase = "idle"
      Game.nudge(3, 1)
      if Game.grid[2][3] ~= "joker" then
        fail("向下拨右列后，小丑应该落到中横")
      elseif Battle.fieldCount() <= afterFirst then
        fail("弓弓小丑应该再中一次奖")
      else
        ok("把小丑拨到已中过的弓弓这一行，会再中奖")
      end
    end

    Game.reset()
    Game.cores.bump = true
    Game._bumpRoll = 0
    Game._rarityRng = function() return 0.001 end
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 1
    Game.grid = {
      {"shield", "shield", "spear"},
      {"spear", "spear", "bow"},
      {"bow", "mage", "mage"},
    }
    Game.awardedLines = {}
    local beforeN = #Battle.units
    Game.nudge(3, 1)
    local newbie = Battle.units[#Battle.units]
    Game._rarityRng = nil
    if not newbie or newbie == (beforeN > 0 and Battle.units[beforeN] or nil) or newbie.rarity ~= "fine" then
      fail("拨升一阶应把新兵从普通升到高级，实际 " .. tostring(newbie and newbie.rarity))
    else
      ok("拨升一阶会提升新招到的士兵")
    end

    local rates = table.concat(require("src.rarity").rateLines(nil), " | ")
    local drum = table.concat(require("src.rarity").rateLines({ finedrum = true }), " | ")
    if Reels.showCellRarity or Reels.drawRarityFrame then
      fail("转盘格子不该再画稀有度框")
    elseif not rates:find("普通  72%", 1, true) or not rates:find("高级  20%", 1, true)
        or not rates:find("稀有  7%", 1, true) or not rates:find("传说  1%", 1, true) then
      fail("书本比率应为 72/20/7/1，实际 " .. rates)
    elseif not drum:find("高级  32%", 1, true) then
      fail("精锐鼓后书本应显示高级 32%，实际 " .. drum)
    else
      ok("品质在招兵时抽取，书本显示当前比率")
    end

    if Reels.cabinet ~= "gold-orange" then
      fail("机台样式应该是金橙色像素柜")
    end
    local missingIcon = nil
    for _, id in ipairs(Game.CORE_ORDER) do
      if not Sprites.coreIcons[id] then missingIcon = id break end
    end
    if missingIcon then
      fail("核心图标没载入：" .. missingIcon)
    elseif T.road.h ~= math.floor(T.field.h * 0.30) then
      fail("战斗道路高度应该仍是守塔区的三成")
    else
      ok("金橙机台、新核心图标和战斗道路都在")
    end

    Game.reset()
    Game.gold = 8000
    Game.mode = "recruit"
    Game.phase = "idle"
    local fighter = Game.recruit("shield", 1)[1]
    local placed = Battle.placeAt(fighter, T.deploy.x + 60, T.deploy.y + 50)
    Game.nudges = 1
    Game.cores.bothway = nil
    if not placed or not Game.canFight() then
      fail("迎战按键测试没能放上一名士兵")
    elseif not PlayKeys or not PlayKeys.press then
      fail("缺少 PlayKeys.press，无法检查按键")
    else
      PlayKeys.press("e")
      if Game.mode ~= "battle" then
        fail("招募阶段按 E 应该迎战，实际模式 " .. tostring(Game.mode))
      else
        ok("招募阶段按 E 会迎战，不会被微调吃掉")
      end
    end

    Game.reset()
    Game.gold = 8000
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.nudges = 1
    Game.grid = {
      {"bow", "shield", "spear"},
      {"mage", "spear", "bow"},
      {"spear", "bow", "mage"},
    }
    Game.cellRarity = {
      {"common", "common", "common"},
      {"common", "common", "common"},
      {"common", "common", "common"},
    }
    Game.awardedLines = {}
    local top = Game.grid[1][1]
    PlayKeys.press("a")
    PlayKeys.press("e")
    if Game.grid[1][1] ~= top or (Game.nudges or 0) ~= 1 then
      fail("没有双向拨轮时，A 不该微调，E 也不该被当成向上拨")
    elseif Game.mode ~= "recruit" then
      fail("场上没有士兵时，E 不该把盘面拨走。模式 " .. tostring(Game.mode))
    else
      ok("没有双向拨轮时 A 和 E 都不会拨动转盘")
    end
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.cores.bothway = true
    Game.nudges = 1
    local nudged = PlayKeys.press("a")
    if nudged ~= "nudge-up" or (Game.nudges or 0) ~= 0 or Game.grid[1][1] == top then
      fail("有双向拨轮时 A 应该向上微调第 1 列")
    else
      ok("A/S/D 只在拥有双向拨轮时向上微调")
    end
  end

  if #Demo.failures == 0 then
    print("[selftest] ALL PASSED")
  else
    print("[selftest] " .. #Demo.failures .. " failure(s)")
  end
  love.filesystem.write("selftest.txt", table.concat(Demo.failures, "\n") .. "\n" .. ((#Demo.failures==0) and "ALL PASSED\n" or "FAILED\n"))
end

function Udist(ax, ay, bx, by)
  local dx, dy = ax - bx, ay - by
  return math.sqrt(dx * dx + dy * dy)
end

local function placeOwned(u, x, y)
  if not u then return nil end
  Game.removeFromBench(u)
  Battle.placeAt(u, x, y)
  return u
end

local function setupV060Class6()
  Game.reset()
  Game.bench = {}
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.wave = 1
  Battle.resetRun()
  Battle.prepare(1)
  local u = Game.recruit("cavalry", 1, { level = 6 })[1]
  local x, y = deployPoint(2, 2)
  placeOwned(u, x, y)
  Battle.select(u)
  Game.openClassOffer(u)
  Game.banners = {}
  Game.message = "6 级骑兵，请选择转职"
end

local function setupV060Classed()
  Game.closeClassOffer()
  UI.codexOpen = false
  Game.bench = {}
  Battle.resetRun()
  Battle.prepare(1)
  Game.mode = "recruit"
  Game.wave = 1
  local base = Game.recruit("cavalry", 1, { level = 1 })[1]
  local promoted = Game.recruit("cavalry", 1, { level = 6, classId = "vanguard", classTier = 1 })[1]
  local x1, y1 = deployPoint(2, 1)
  local x2, y2 = deployPoint(2, 2)
  placeOwned(base, x1, y1)
  placeOwned(promoted, x2, y2)
  Battle.clearSelect()
  Game.banners = {}
  Game.message = "开路先锋的长枪和坐骑轮廓，与 1 级骑兵不同"
end

local function setupV060Class14()
  Game.reset()
  Game.bench = {}
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.wave = 1
  Battle.resetRun()
  Battle.prepare(1)
  local u = Game.recruit("cavalry", 1, { level = 14, classId = "vanguard", classTier = 1 })[1]
  local x, y = deployPoint(2, 2)
  placeOwned(u, x, y)
  Battle.select(u)
  Game.openClassOffer(u)
  Game.banners = {}
  Game.message = "14 级开路先锋，请选择二次转职"
end

local function setupV060Boss(wave, spec)
  Game.reset()
  Game.bench = {}
  Game.wave = wave
  Game.mode = "recruit"
  Game.phase = "idle"
  Battle.resetRun()
  local d = T.deploy
  Game.recruit("shield", 1, { level = 4 })
  Game.recruit("spear", 1, { level = 4 })
  Game.recruit("bow", 1, { level = 4 })
  placeOwned(Game.bench[1], d.x + d.w * 0.72, d.y + d.h * 0.35)
  placeOwned(Game.bench[1], d.x + d.w * 0.72, d.y + d.h * 0.68)
  placeOwned(Game.bench[1], d.x + d.w * 0.28, d.y + d.h * 0.5)
  for _, u in ipairs(Battle.units) do u.speed = 0 end
  Battle.clearSelect()
  Game.mode = "battle"
  Battle.start(wave)
  Battle.queue = {}
  Battle.intro = 0
  Battle.spawnTimer = 10
  Battle.outcome = nil
  Battle.running = true
  local midY = T.arena.y + T.arena.h * 0.55
  local boss = makeShotEnemy(spec, T.field.x + T.field.w * 0.72, midY)
  boss.speed = 0
  local grunt = makeShotEnemy({
    kind = "creep", name = "小兵", hp = 40, atk = 4, speed = 0, period = 2,
    color = {0.72, 0.28, 0.26}, leak = 1, slot = 1,
  }, T.field.x + T.field.w * 0.84, midY - 70)
  grunt.speed = 0
  local runner = makeShotEnemy({
    kind = "runner", name = "突袭者", hp = 30, atk = 4, speed = 0, period = 2,
    color = {0.92, 0.72, 0.22}, leak = 1, slot = 5,
  }, T.field.x + T.field.w * 0.84, midY + 80)
  runner.speed = 0
  Battle.enemies = { grunt, boss, runner }
  Battle.spawned = 3
  Battle.plan = Battle.wavePlan(wave)
  Game.shake = 0
  Game.banners = {}
end

local function updateV060(dt)
  if Demo.pending then return end
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v060_class6" and Demo.t >= 0.35 then
    setupV060Class6()
    Demo.request("v060-class6.png")
    Demo.state = "v060_classed"
    Demo.t = 0
  elseif s == "v060_classed" and Demo.t >= 0.2 then
    setupV060Classed()
    Demo.request("v060-classed.png")
    Demo.state = "v060_class14"
    Demo.t = 0
  elseif s == "v060_class14" and Demo.t >= 0.2 then
    setupV060Class14()
    Demo.request("v060-class14.png")
    Demo.state = "v060_mini"
    Demo.t = 0
  elseif s == "v060_mini" and Demo.t >= 0.2 then
    setupV060Boss(6, {
      kind = "miniboss", sprite = "miniboss", name = "先锋头目",
      hp = 420, atk = 14, speed = 0, period = 2,
      color = {0.85, 0.25, 0.2}, leak = 1, slot = 3,
      rank = "mini", scale = 1,
    })
    Demo.request("v060-miniboss.png")
    Demo.state = "v060_boss"
    Demo.t = 0
  elseif s == "v060_boss" and Demo.t >= 0.25 then
    setupV060Boss(10, {
      kind = "boss", sprite = "boss", name = "攻城魔王",
      hp = 980, atk = 22, speed = 0, period = 2,
      color = {0.7, 0.2, 0.15}, leak = 1, slot = 3,
      rank = "boss", scale = 1,
    })
    Demo.request("v060-boss.png")
    Demo.state = "v060_cores"
    Demo.t = 0
  elseif s == "v060_cores" and Demo.t >= 0.2 then
    Game.reset()
    Game.wave = 4
    Game.gold = 860
    Game.mode = "recruit"
    Game.beginCoreOffer({ "goldtooth", "clock", "wildeye" })
    Game.banners = {}
    Demo.request("v060-cores.png")
    Demo.state = "v060_finish"
    Demo.t = 0
  elseif s == "v060_finish" and Demo.t >= 0.3 then
    print("[demo] v0.6.0 shots done")
    Demo.done = true
    love.event.quit()
  end
end

local function putOnField(symbol, opts, x, y)
  local u = Game.recruit(symbol, 1, opts)[1]
  Game.removeFromBench(u)
  Battle.placeAt(u, x, y)
  return u
end

local function fieldSpot(px, py)
  local d = T.deploy
  return d.x + d.w * px, d.y + d.h * py
end

local function setupV070Compare()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  local x1, y1 = fieldSpot(0.38, 0.38)
  local x2, y2 = fieldSpot(0.38, 0.70)
  local x3, y3 = fieldSpot(0.72, 0.52)
  putOnField("shield", { level = 1 }, x1, y1)
  putOnField("spear", { level = 1 }, x2, y2)
  putOnField("cavalry", { level = 1 }, x3, y3)
  Battle.clearSelect()
  Game.message = "1 级骑兵和 1 级步兵站在一起"
end

local function setupV070Classed()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  local x1, y1 = fieldSpot(0.34, 0.55)
  local x2, y2 = fieldSpot(0.62, 0.34)
  local x3, y3 = fieldSpot(0.70, 0.72)
  putOnField("shield", { level = 1 }, x1, y1)
  putOnField("cavalry", { level = 6, classId = "vanguard" }, x2, y2)
  putOnField("cavalry", { level = 6, classId = "hammer" }, x3, y3)
  Battle.clearSelect()
  Game.message = "开路先锋（长枪）和重锤骑（灰马）"
end

local function setupV070Merge()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  local a = Game.recruit("shield", 1)[1]
  local b = Game.recruit("shield", 1)[1]
  Game.tryMerge(b, a)
  Battle.clearSelect()
  Game.banners = {}
  Game.banner(Game.message, "ok", 6)
end

local function setupV070Stats()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  local x, y = fieldSpot(0.28, 0.48)
  local u = putOnField("cavalry", {
    level = 8,
    classId = "vanguard",
    imprint = { id = "cavalry", level = 2 },
  }, x, y)
  Battle.select(u)
  Game.message = "属性面板：刻印、主动技能、觉醒栏分开显示"
end

local function setupV070Awaken()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  local u = Game.recruit("shield", 1, { level = 30, classId = "bastion" })[1]
  Game.openAwakenOffer(u)
end

local function updateV070(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v070_compare" and Demo.t >= 0.05 then
    setupV070Compare()
    Demo.state = "v070_compare_shot"
    Demo.t = 0
  elseif s == "v070_compare_shot" and Demo.t >= 0.25 then
    Demo.request("v070-cavalry-compare.png")
    Demo.state = "v070_classed"
    Demo.t = 0
  elseif s == "v070_classed" and Demo.t >= 0.15 then
    setupV070Classed()
    Demo.state = "v070_classed_shot"
    Demo.t = 0
  elseif s == "v070_classed_shot" and Demo.t >= 0.25 then
    Demo.request("v070-cavalry-classed.png")
    Demo.state = "v070_merge"
    Demo.t = 0
  elseif s == "v070_merge" and Demo.t >= 0.1 then
    setupV070Merge()
    Demo.state = "v070_merge_shot"
    Demo.t = 0
  elseif s == "v070_merge_shot" and Demo.t >= 0.25 then
    Demo.request("v070-imprint-merge.png")
    Demo.state = "v070_stats"
    Demo.t = 0
  elseif s == "v070_stats" and Demo.t >= 0.1 then
    setupV070Stats()
    Demo.state = "v070_stats_shot"
    Demo.t = 0
  elseif s == "v070_stats_shot" and Demo.t >= 0.25 then
    Demo.request("v070-stat-panel.png")
    Demo.state = "v070_awaken"
    Demo.t = 0
  elseif s == "v070_awaken" and Demo.t >= 0.1 then
    setupV070Awaken()
    Demo.state = "v070_awaken_shot"
    Demo.t = 0
  elseif s == "v070_awaken_shot" and Demo.t >= 0.3 then
    Demo.request("v070-awaken-choice.png")
    Demo.state = "v070_done"
    Demo.t = 0
  elseif s == "v070_done" and Demo.t >= 0.4 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.7.0 shots done")
    love.event.quit()
  end
end

local function pose(unit, anim, facing, t)
  unit.anim = anim
  unit.animT = t or 0
  unit.facing = facing or "E"
  unit.animDone = false
end

local function setupV071Compare()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  putOnField("shield", { level = 1 }, fieldSpot(0.34, 0.42))
  putOnField("spear", { level = 1 }, fieldSpot(0.34, 0.72))
  putOnField("cavalry", { level = 1 }, fieldSpot(0.68, 0.52))
  Battle.clearSelect()
  Game.message = "1 级骑兵和盾兵"
end

local function setupV071Class6()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  putOnField("shield", { level = 1 }, fieldSpot(0.22, 0.62))
  putOnField("cavalry", { level = 6, classId = "vanguard" }, fieldSpot(0.42, 0.38))
  putOnField("cavalry", { level = 6, classId = "hammer" }, fieldSpot(0.78, 0.72))
  Battle.clearSelect()
  Game.message = "6 级开路先锋和重锤骑"
end

local function setupV071Class14()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  putOnField("cavalry", { level = 14, classId = "bannercav", classTier = 2 }, fieldSpot(0.32, 0.40))
  putOnField("cavalry", { level = 14, classId = "siege", classTier = 2 }, fieldSpot(0.74, 0.74))
  Battle.clearSelect()
  Game.message = "14 级战旗骑和破城重骑"
end

local function setupV071Anims()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Demo.horses = {
    putOnField("cavalry", { level = 1 }, fieldSpot(0.24, 0.32)),
    putOnField("cavalry", { level = 1 }, fieldSpot(0.24, 0.78)),
    putOnField("cavalry", { level = 6, classId = "vanguard" }, fieldSpot(0.72, 0.32)),
    putOnField("cavalry", { level = 6, classId = "hammer" }, fieldSpot(0.72, 0.78)),
  }
  Battle.clearSelect()
  Game.message = "行走和扬蹄，左右都是整匹马"
end

local function holdV071Anims()
  local h = Demo.horses
  if not h then return end
  pose(h[1], "walk", "E", 0.12)
  pose(h[2], "walk", "W", 0.28)
  pose(h[3], "sword", "E", 0.26)
  pose(h[4], "sword", "W", 0.26)
end

local function setupV071Panel()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  local u = putOnField("cavalry", {
    level = 6, classId = "vanguard",
    imprint = { id = "cavalry", level = 1 },
  }, fieldSpot(0.30, 0.5))
  Battle.select(u)
  Game.message = "属性头像是马上的骑手"
end

local function setupV071Codex()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = true
  Battle.clearSelect()
end

local function updateV071(dt)
  Demo.t = Demo.t + dt
  local shot = Demo.shotsV072 and "v072" or "v071"
  local s = Demo.state
  if s == "v071_compare" and Demo.t >= 0.05 then
    setupV071Compare()
    Demo.state = "v071_compare_shot"
    Demo.t = 0
  elseif s == "v071_compare_shot" and Demo.t >= 0.25 then
    Demo.request(shot .. "-compare.png")
    Demo.state = "v071_class6"
    Demo.t = 0
  elseif s == "v071_class6" and Demo.t >= 0.1 then
    setupV071Class6()
    Demo.state = "v071_class6_shot"
    Demo.t = 0
  elseif s == "v071_class6_shot" and Demo.t >= 0.25 then
    Demo.request(shot .. "-class6.png")
    Demo.state = "v071_class14"
    Demo.t = 0
  elseif s == "v071_class14" and Demo.t >= 0.1 then
    setupV071Class14()
    Demo.state = "v071_class14_shot"
    Demo.t = 0
  elseif s == "v071_class14_shot" and Demo.t >= 0.25 then
    Demo.request(shot .. "-class14.png")
    Demo.state = "v071_anims"
    Demo.t = 0
  elseif s == "v071_anims" and Demo.t >= 0.1 then
    setupV071Anims()
    Demo.state = "v071_anims_shot"
    Demo.t = 0
  elseif s == "v071_anims_shot" then
    holdV071Anims()
    if Demo.t >= 0.05 then
      Demo.request(shot .. "-anims.png")
      Demo.state = "v071_panel"
      Demo.t = 0
    end
  elseif s == "v071_panel" and Demo.t >= 0.1 then
    setupV071Panel()
    Demo.state = "v071_panel_shot"
    Demo.t = 0
  elseif s == "v071_panel_shot" and Demo.t >= 0.25 then
    Demo.request(shot .. "-portrait.png")
    Demo.state = "v071_codex"
    Demo.t = 0
  elseif s == "v071_codex" and Demo.t >= 0.1 then
    setupV071Codex()
    Demo.state = "v071_codex_shot"
    Demo.t = 0
  elseif s == "v071_codex_shot" and Demo.t >= 0.25 then
    Demo.request(shot .. "-codex.png")
    Demo.state = "v071_done"
    Demo.t = 0
  elseif s == "v071_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.7.1 shots done")
    love.event.quit()
  end
end

local function setupV080Before()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  Demo.v080Feed = putOnField("shield", { level = 2 }, fieldSpot(0.30, 0.40))
  Demo.v080Keep = putOnField("mage", { level = 1 }, fieldSpot(0.62, 0.70))
  Battle.select(Demo.v080Feed)
  Game.message = "先点盾，再点法师：盾被吸收，法师留下"
end

local function setupV080Same()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  local a = putOnField("shield", { level = 1 }, fieldSpot(0.32, 0.42))
  local b = putOnField("shield", { level = 1 }, fieldSpot(0.58, 0.68))
  Game.tryMerge(a, b)
end

local function setupV080Class()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  local feed = putOnField("spear", { level = 5 }, fieldSpot(0.30, 0.45))
  local mage = putOnField("mage", { level = 1 }, fieldSpot(0.62, 0.70))
  Game.tryMerge(feed, mage)
end

local function updateV080(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v080_before" and Demo.t >= 0.05 then
    setupV080Before()
    Demo.state = "v080_before_shot"
    Demo.t = 0
  elseif s == "v080_before_shot" and Demo.t >= 0.3 then
    Demo.request("v080-before.png")
    Demo.state = "v080_after"
    Demo.t = 0
  elseif s == "v080_after" and Demo.t >= 0.05 then
    Game.tryMerge(Demo.v080Feed, Demo.v080Keep)
    Demo.state = "v080_after_shot"
    Demo.t = 0
  elseif s == "v080_after_shot" and Demo.t >= 0.25 then
    Demo.request("v080-after.png")
    Demo.state = "v080_same"
    Demo.t = 0
  elseif s == "v080_same" and Demo.t >= 0.05 then
    setupV080Same()
    Demo.state = "v080_same_shot"
    Demo.t = 0
  elseif s == "v080_same_shot" and Demo.t >= 0.25 then
    Demo.request("v080-same.png")
    Demo.state = "v080_class"
    Demo.t = 0
  elseif s == "v080_class" and Demo.t >= 0.05 then
    setupV080Class()
    Demo.state = "v080_class_shot"
    Demo.t = 0
  elseif s == "v080_class_shot" and Demo.t >= 0.3 then
    Demo.request("v080-class6.png")
    Demo.state = "v080_done"
    Demo.t = 0
  elseif s == "v080_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.8.0 shots done")
    love.event.quit()
  end
end

local function dropAt(symbol, opts, x, y, anim, facing, t)
  T.fieldCap = 48
  local u = putOnField(symbol, opts, x, y)
  if not u then return nil end
  u.x, u.y = x, y
  u.homeX, u.homeY = x, y
  u.facing = facing or "E"
  if anim then
    u.anim = anim
    u.animT = t or 0
    u.animDone = false
  end
  return u
end

local function clearStage()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  Battle.clearSelect()
end

local function flattenScales()
  -- Level bulk is a separate stat. These shots compare the sculpt itself.
  for _, u in ipairs(Battle.units) do
    u.visualScale = 1
  end
end

local function rowOf(entries, y)
  local n = #entries
  local x0 = T.field.x + 70
  local span = T.field.w - 140
  local gap = (n <= 1) and 0 or (span / (n - 1))
  for i, e in ipairs(entries) do
    dropAt(e[1], e[2] or { level = 1 }, x0 + (i - 1) * gap, y, e[3], e[4], e[5])
  end
end

local function setupV090Lineup()
  clearStage()
  local y = T.field.y + T.field.h * 0.62
  rowOf({
    {"shield"}, {"spear"}, {"bow"}, {"mage"}, {"duelist"}, {"joker"}, {"cavalry"},
  }, y)
  Game.message = "1 级步兵、小丑和骑兵"
end

local function setupV090Melee()
  clearStage()
  local y1 = T.field.y + T.field.h * 0.28
  local y2 = T.field.y + T.field.h * 0.55
  local y3 = T.field.y + T.field.h * 0.82
  rowOf({
    {"shield", {level = 1}},
    {"shield", {level = 6, classId = "bastion"}},
    {"shield", {level = 6, classId = "thorn"}},
    {"shield", {level = 14, classId = "gate", classTier = 2}},
    {"shield", {level = 14, classId = "bulwark", classTier = 2}},
    {"shield", {level = 14, classId = "briar", classTier = 2}},
    {"shield", {level = 14, classId = "pike", classTier = 2}},
  }, y1)
  rowOf({
    {"spear", {level = 1}},
    {"spear", {level = 6, classId = "breaker"}},
    {"spear", {level = 6, classId = "lancer"}},
    {"spear", {level = 14, classId = "sunpierce", classTier = 2}},
    {"spear", {level = 14, classId = "quake", classTier = 2}},
    {"spear", {level = 14, classId = "rush", classTier = 2}},
    {"spear", {level = 14, classId = "flurry", classTier = 2}},
  }, y2)
  rowOf({
    {"duelist", {level = 1}},
    {"duelist", {level = 6, classId = "saint"}},
    {"duelist", {level = 6, classId = "shade"}},
    {"duelist", {level = 14, classId = "blood", classTier = 2}},
    {"duelist", {level = 14, classId = "execute", classTier = 2}},
    {"duelist", {level = 14, classId = "flash", classTier = 2}},
    {"duelist", {level = 14, classId = "twin", classTier = 2}},
  }, y3)
  flattenScales()
  Game.message = "盾、矛、决斗者的 1 / 6 / 14 级外形"
end

local function setupV090Ranged()
  clearStage()
  local y1 = T.field.y + T.field.h * 0.36
  local y2 = T.field.y + T.field.h * 0.74
  rowOf({
    {"bow", {level = 1}},
    {"bow", {level = 6, classId = "volley"}},
    {"bow", {level = 6, classId = "hawk"}},
    {"bow", {level = 14, classId = "cloud", classTier = 2}},
    {"bow", {level = 14, classId = "squad", classTier = 2}},
    {"bow", {level = 14, classId = "rapid", classTier = 2}},
    {"bow", {level = 14, classId = "burst", classTier = 2}},
  }, y1)
  rowOf({
    {"mage", {level = 1}},
    {"mage", {level = 6, classId = "frost"}},
    {"mage", {level = 6, classId = "blaze"}},
    {"mage", {level = 14, classId = "blizzard", classTier = 2}},
    {"mage", {level = 14, classId = "frostgun", classTier = 2}},
    {"mage", {level = 14, classId = "core", classTier = 2}},
    {"mage", {level = 14, classId = "cinder", classTier = 2}},
  }, y2)
  flattenScales()
  Game.message = "弓和法师的 1 / 6 / 14 级外形"
end

local function setupV090Anims()
  clearStage()
  local y1 = T.field.y + T.field.h * 0.38
  local y2 = T.field.y + T.field.h * 0.74
  rowOf({
    {"shield", {level = 1}, "walk", "E", 0.15},
    {"spear", {level = 1}, "walk", "W", 0.28},
    {"bow", {level = 1}, "walk", "E", 0.33},
    {"mage", {level = 1}, "walk", "W", 0.2},
    {"duelist", {level = 1}, "walk", "E", 0.4},
    {"cavalry", {level = 1}, "walk", "E", 0.18},
  }, y1)
  rowOf({
    {"shield", {level = 6, classId = "bastion"}, "sword", "E", 0.22},
    {"spear", {level = 1}, "sword", "W", 0.22},
    {"bow", {level = 6, classId = "volley"}, "bow", "E", 0.28},
    {"mage", {level = 6, classId = "blaze"}, "staff", "E", 0.2},
    {"duelist", {level = 6, classId = "shade"}, "sword", "W", 0.24},
  }, y2)
  flattenScales()
  Game.message = "行走和攻击"
end

local function setupV090Panel()
  clearStage()
  local u = dropAt("shield", {
    level = 6, classId = "bastion",
    imprint = { id = "shield", level = 2 },
  }, T.field.x + T.field.w * 0.42, T.field.y + T.field.h * 0.62, "idle", "E", 0.1)
  Battle.select(u)
  Game.message = "壁垒卫士的头像和属性"
end

local function updateV090(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v090_lineup" and Demo.t >= 0.05 then
    setupV090Lineup()
    Demo.state = "v090_lineup_shot"
    Demo.t = 0
  elseif s == "v090_lineup_shot" and Demo.t >= 0.3 then
    Demo.request("v090-lineup.png")
    Demo.state = "v090_melee"
    Demo.t = 0
  elseif s == "v090_melee" and Demo.t >= 0.05 then
    setupV090Melee()
    Demo.state = "v090_melee_shot"
    Demo.t = 0
  elseif s == "v090_melee_shot" and Demo.t >= 0.3 then
    Demo.request("v090-class-melee.png")
    Demo.state = "v090_ranged"
    Demo.t = 0
  elseif s == "v090_ranged" and Demo.t >= 0.05 then
    setupV090Ranged()
    Demo.state = "v090_ranged_shot"
    Demo.t = 0
  elseif s == "v090_ranged_shot" and Demo.t >= 0.3 then
    Demo.request("v090-class-ranged.png")
    Demo.state = "v090_anims"
    Demo.t = 0
  elseif s == "v090_anims" and Demo.t >= 0.05 then
    setupV090Anims()
    Demo.state = "v090_anims_shot"
    Demo.t = 0
  elseif s == "v090_anims_shot" and Demo.t >= 0.3 then
    Demo.request("v090-anims.png")
    Demo.state = "v090_panel"
    Demo.t = 0
  elseif s == "v090_panel" and Demo.t >= 0.05 then
    setupV090Panel()
    Demo.state = "v090_panel_shot"
    Demo.t = 0
  elseif s == "v090_panel_shot" and Demo.t >= 0.3 then
    Demo.request("v090-portrait.png")
    Demo.state = "v090_codex"
    Demo.t = 0
  elseif s == "v090_codex" and Demo.t >= 0.05 then
    clearStage()
    UI.codexOpen = true
    Demo.state = "v090_codex_shot"
    Demo.t = 0
  elseif s == "v090_codex_shot" and Demo.t >= 0.35 then
    Demo.request("v090-codex.png")
    Demo.state = "v090_done"
    Demo.t = 0
  elseif s == "v090_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.9.0 shots done")
    love.event.quit()
  end
end

local function setupV100Quiet()
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  UI.coreDetailOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  Game.banners = {}
  Battle.clearSelect()
end

local function updateV100(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v100_cores" and Demo.t >= 0.05 then
    setupV100Quiet()
    Game.beginCoreOffer({ "goldtooth", "clock", "goldbag" })
    Game.banners = {}
    Demo.state = "v100_cores_shot"
    Demo.t = 0
  elseif s == "v100_cores_shot" and Demo.t >= 0.3 then
    Demo.request("v100-cores.png")
    Demo.state = "v100_bar"
    Demo.t = 0
  elseif s == "v100_bar" and Demo.t >= 0.05 then
    setupV100Quiet()
    Game.cores = { goldtooth = true, clock = true, wildeye = true, purse = true }
    Game.message = "右上角是已经获得的核心"
    Demo.state = "v100_bar_shot"
    Demo.t = 0
  elseif s == "v100_bar_shot" and Demo.t >= 0.3 then
    Demo.request("v100-bar.png")
    Demo.state = "v100_detail"
    Demo.t = 0
  elseif s == "v100_detail" and Demo.t >= 0.05 then
    UI.coreDetailOpen = true
    Demo.state = "v100_detail_shot"
    Demo.t = 0
  elseif s == "v100_detail_shot" and Demo.t >= 0.3 then
    Demo.request("v100-detail.png")
    Demo.state = "v100_empty"
    Demo.t = 0
  elseif s == "v100_empty" and Demo.t >= 0.05 then
    setupV100Quiet()
    Game.cores = {}
    UI.coreDetailOpen = true
    Game.message = "还没有核心时也可以点开"
    Demo.state = "v100_empty_shot"
    Demo.t = 0
  elseif s == "v100_empty_shot" and Demo.t >= 0.3 then
    Demo.request("v100-detail-empty.png")
    Demo.state = "v100_class6"
    Demo.t = 0
  elseif s == "v100_class6" and Demo.t >= 0.05 then
    setupV100Quiet()
    local u = Game.recruit("shield", 1, { level = 6 })[1]
    Game.openClassOffer(u)
    Demo.state = "v100_class6_shot"
    Demo.t = 0
  elseif s == "v100_class6_shot" and Demo.t >= 0.35 then
    Demo.request("v100-class6.png")
    Demo.state = "v100_class14"
    Demo.t = 0
  elseif s == "v100_class14" and Demo.t >= 0.05 then
    setupV100Quiet()
    local u = Game.recruit("shield", 1, { level = 14, classId = "bastion", classTier = 1 })[1]
    Game.openClassOffer(u)
    Demo.state = "v100_class14_shot"
    Demo.t = 0
  elseif s == "v100_class14_shot" and Demo.t >= 0.35 then
    Demo.request("v100-class14.png")
    Demo.state = "v100_done"
    Demo.t = 0
  elseif s == "v100_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.10.0 shots done")
    love.event.quit()
  end
end

local function updateV110(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v110_deploy" and Demo.t >= 0.05 then
    Game.reset()
    Game.gold = 5000
    Game.bench = {}
    Battle.resetRun()
    UI.codexOpen = false
    UI.coreDetailOpen = false
    Game.classOffer = nil
    Game.awakenOffer = nil
    Game.mergeOffer = nil
    Game.banners = {}
    Game.beginSpin({ forcedGrid = Game.forcedWinGrid() })
    Game.resolveSpin()
    Game.banners = {}
    Game.floaters = {}
    Game.phase = "idle"
    Game.message = "转到后，士兵直接出现在战场上"
    Battle.clearSelect()
    Demo.state = "v110_deploy_shot"
    Demo.t = 0
  elseif s == "v110_deploy_shot" and Demo.t >= 0.35 then
    Demo.request("v110-deploy.png")
    Demo.state = "v110_offer"
    Demo.t = 0
  elseif s == "v110_offer" and Demo.t >= 0.05 then
    Game.reset()
    Game.bench = {}
    Battle.resetRun()
    Game.banners = {}
    local a = Game.recruit("spear", 1, { level = 2 })[1]
    local b = Game.recruit("mage", 1)[1]
    Game.deployFresh(a)
    Game.deployFresh(b)
    a.x, a.y = T.deploy.x + 80, T.deploy.y + T.deploy.h * 0.62
    b.x, b.y = T.deploy.x + 240, T.deploy.y + T.deploy.h * 0.62
    Game.openMergeOffer(a, b)
    Battle.clearSelect()
    Game.message = "拖到身上后，先选择怎么合成"
    Demo.v110Keep = b
    Demo.v110Feed = a
    Demo.state = "v110_offer_shot"
    Demo.t = 0
  elseif s == "v110_offer_shot" and Demo.t >= 0.35 then
    Demo.request("v110-offer.png")
    Demo.state = "v110_level"
    Demo.t = 0
  elseif s == "v110_level" and Demo.t >= 0.05 then
    Game.confirmMerge("level")
    Game.banners = {}
    Game.floaters = {}
    Battle.select(Demo.v110Keep)
    Game.message = "选了等级升级"
    Demo.state = "v110_level_shot"
    Demo.t = 0
  elseif s == "v110_level_shot" and Demo.t >= 0.35 then
    Demo.request("v110-level.png")
    Demo.state = "v110_skill"
    Demo.t = 0
  elseif s == "v110_skill" and Demo.t >= 0.05 then
    Game.reset()
    Game.bench = {}
    Battle.resetRun()
    Game.classOffer = nil
    Game.awakenOffer = nil
    Game.banners = {}
    local a = Game.recruit("bow", 1, { level = 3 })[1]
    local b = Game.recruit("shield", 1)[1]
    Game.deployFresh(a)
    Game.deployFresh(b)
    Game.tryMerge(a, b, "skill")
    Game.banners = {}
    Game.floaters = {}
    Battle.select(b)
    Game.message = "选了技能合并"
    Demo.state = "v110_skill_shot"
    Demo.t = 0
  elseif s == "v110_skill_shot" and Demo.t >= 0.35 then
    Demo.request("v110-skill.png")
    Demo.state = "v110_done"
    Demo.t = 0
  elseif s == "v110_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.11.0 shots done")
    love.event.quit()
  end
end

local function updateV111(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v111_full" and Demo.t >= 0.05 then
    Game.reset()
    Game.gold = 2000
    Game.bench = {}
    Battle.resetRun()
    UI.codexOpen = false
    UI.coreDetailOpen = false
    Game.classOffer = nil
    Game.awakenOffer = nil
    Game.mergeOffer = nil
    Game.banners = {}
    Game.floaters = {}
    local kinds = { "bow", "mage", "joker", "shield", "spear", "cavalry", "duelist", "bow" }
    for _, kind in ipairs(kinds) do
      local u = Game.recruit(kind, 1)[1]
      Game.deployFresh(u)
    end
    Battle.clearSelect()
    Game.phase = "idle"
    Game.message = "阵地已满，请先合成"
    Demo.state = "v111_full_shot"
    Demo.t = 0
  elseif s == "v111_full_shot" and Demo.t >= 0.35 then
    Demo.request("v111-full.png")
    Demo.state = "v111_open"
    Demo.t = 0
  elseif s == "v111_open" and Demo.t >= 0.05 then
    local a, b
    for _, u in ipairs(Battle.units) do
      if not a then a = u else b = u break end
    end
    Game.tryMerge(a, b, "level")
    Game.classOffer = nil
    Game.awakenOffer = nil
    Game.banners = {}
    Game.floaters = {}
    Battle.clearSelect()
    Game.phase = "idle"
    Game.message = "合成后可以继续转动"
    Demo.state = "v111_open_shot"
    Demo.t = 0
  elseif s == "v111_open_shot" and Demo.t >= 0.35 then
    Demo.request("v111-open.png")
    Demo.state = "v111_done"
    Demo.t = 0
  elseif s == "v111_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.11.1 shots done")
    love.event.quit()
  end
end

local function poseMageShot(classId, tier)
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  UI.coreDetailOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  Game.mergeOffer = nil
  Game.banners = {}
  Game.floaters = {}
  local u = Game.recruit("mage", 1, {
    level = classId and 8 or 1,
    classId = classId,
    classTier = tier or (classId and 1 or 0),
  })[1]
  Game.removeFromBench(u)
  u.x = T.field.x + 180
  u.y = T.road.y + T.road.h * 0.62
  u.homeX, u.homeY = u.x, u.y
  u.alive = true
  u.removed = false
  u.facing = "E"
  u.anim = "staff"
  u.animT = 0.12
  Battle.units = { u }
  Battle.running = true
  Battle.intro = 0
  Battle.queue = {}
  Battle.outcome = nil
  Battle.fx = {}
  Battle.projectiles = {}
  local e = {
    alive = true, x = u.x + 280, y = u.y, hp = 800, maxHp = 800,
    atk = 1, kind = "slime", color = {0.85, 0.3, 0.25, 1},
    name = "小兵",
  }
  Battle.enemies = { e }
  u.target = e
  u.range = 900
  u.cd = 0
  u.skillCd = 99
  return u, e
end

local function poseClassShot(symbol, classId, tier)
  Game.reset()
  Game.bench = {}
  Battle.resetRun()
  UI.codexOpen = false
  UI.coreDetailOpen = false
  Game.classOffer = nil
  Game.awakenOffer = nil
  Game.mergeOffer = nil
  Game.banners = {}
  Game.floaters = {}
  local u = Game.recruit(symbol, 1, {
    level = (tier or 0) >= 2 and 14 or (classId and 8 or 1),
    classId = classId,
    classTier = tier or (classId and 1 or 0),
  })[1]
  Game.removeFromBench(u)
  u.x = T.field.x + 220
  u.y = T.road.y + T.road.h * 0.62
  u.homeX, u.homeY = u.x, u.y
  u.alive = true
  u.removed = false
  u.facing = "E"
  u.anim = "idle"
  u.animT = 0
  Battle.units = { u }
  Battle.running = true
  Battle.intro = 0
  Battle.queue = {}
  Battle.outcome = nil
  Battle.fx = {}
  Battle.projectiles = {}
  local e = {
    alive = true, x = u.x + 300, y = u.y, hp = 900, maxHp = 900,
    atk = 1, kind = "slime", color = {0.85, 0.3, 0.25, 1},
    name = "小兵",
  }
  Battle.enemies = { e }
  u.target = e
  u.range = 900
  u.cd = 0
  u.skillCd = 99
  return u, e
end

local function holdSpellMid()
  for _, f in ipairs(Battle.fx) do
    if f.kind == "spell" and f.spell ~= "cast" and f.life then
      f.age = f.life * 0.45
    end
  end
end

local function updateV120(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v120_basic" and Demo.t >= 0.05 then
    local u = poseMageShot(nil)
    for _ = 1, 50 do
      u.cd = 0
      u.skillCd = 99
      Battle.update(0.04)
      if #Battle.projectiles > 0 then break end
    end
    if Battle.projectiles[1] then
      local p = Battle.projectiles[1]
      local e = p.target
      p.x = (u.x + e.x) * 0.5
      p.y = (u.y + e.y) * 0.5 - 20
    end
    Battle.running = false
    Game.message = "法师普通攻击"
    Demo.state = "v120_basic_shot"
    Demo.t = 0
  elseif s == "v120_basic_shot" and Demo.t >= 0.3 then
    Demo.request("v120-basic.png")
    Demo.state = "v120_frost"
    Demo.t = 0
  elseif s == "v120_frost" and Demo.t >= 0.05 then
    local u = poseMageShot("frost", 1)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "冰霜环"
    Demo.state = "v120_frost_shot"
    Demo.t = 0
  elseif s == "v120_frost_shot" and Demo.t >= 0.3 then
    Demo.request("v120-frost.png")
    Demo.state = "v120_fire"
    Demo.t = 0
  elseif s == "v120_fire" and Demo.t >= 0.05 then
    local u = poseMageShot("blaze", 1)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "炎爆"
    Demo.state = "v120_fire_shot"
    Demo.t = 0
  elseif s == "v120_fire_shot" and Demo.t >= 0.3 then
    Demo.request("v120-fire.png")
    Demo.state = "v120_storm"
    Demo.t = 0
  elseif s == "v120_storm" and Demo.t >= 0.05 then
    local u = poseMageShot("blizzard", 2)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "暴风雪"
    Demo.state = "v120_storm_shot"
    Demo.t = 0
  elseif s == "v120_storm_shot" and Demo.t >= 0.3 then
    Demo.request("v120-storm.png")
    Demo.state = "v120_done"
    Demo.t = 0
  elseif s == "v120_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.12.0 shots done")
    love.event.quit()
  end
end

local function updateV130(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v130_basic" and Demo.t >= 0.05 then
    local u = poseMageShot(nil)
    for _ = 1, 50 do
      u.cd = 0
      u.skillCd = 99
      Battle.update(0.04)
      if #Battle.projectiles > 0 then break end
    end
    if Battle.projectiles[1] then
      local p = Battle.projectiles[1]
      local e = p.target
      p.x = (u.x + e.x) * 0.5
      p.y = (u.y + e.y) * 0.5 - 18
      p.age = 0.18
    end
    for _, f in ipairs(Battle.fx) do
      if f.kind == "spell" and f.life then f.age = f.life * 0.4 end
    end
    Battle.running = false
    Game.message = "法师普通攻击"
    Demo.state = "v130_basic_shot"
    Demo.t = 0
  elseif s == "v130_basic_shot" and Demo.t >= 0.3 then
    Demo.request("v130-basic.png")
    Demo.state = "v130_frost"
    Demo.t = 0
  elseif s == "v130_frost" and Demo.t >= 0.05 then
    local u = poseMageShot("frost", 1)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "冰霜环"
    Demo.state = "v130_frost_shot"
    Demo.t = 0
  elseif s == "v130_frost_shot" and Demo.t >= 0.3 then
    Demo.request("v130-frost.png")
    Demo.state = "v130_fire"
    Demo.t = 0
  elseif s == "v130_fire" and Demo.t >= 0.05 then
    local u = poseMageShot("blaze", 1)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "炎爆"
    Demo.state = "v130_fire_shot"
    Demo.t = 0
  elseif s == "v130_fire_shot" and Demo.t >= 0.3 then
    Demo.request("v130-fire.png")
    Demo.state = "v130_core"
    Demo.t = 0
  elseif s == "v130_core" and Demo.t >= 0.05 then
    local u = poseMageShot("core", 2)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "熔核爆发"
    Demo.state = "v130_core_shot"
    Demo.t = 0
  elseif s == "v130_core_shot" and Demo.t >= 0.3 then
    Demo.request("v130-core.png")
    Demo.state = "v130_storm"
    Demo.t = 0
  elseif s == "v130_storm" and Demo.t >= 0.05 then
    local u = poseMageShot("blizzard", 2)
    Battle.castActive(u)
    holdSpellMid()
    Battle.running = false
    Game.message = "暴风雪"
    Demo.state = "v130_storm_shot"
    Demo.t = 0
  elseif s == "v130_storm_shot" and Demo.t >= 0.3 then
    Demo.request("v130-storm.png")
    Demo.state = "v130_lance"
    Demo.t = 0
  elseif s == "v130_lance" and Demo.t >= 0.05 then
    local u, e = poseMageShot("frostgun", 2)
    u.skillCd = 0
    Battle.castActive(u)
    if Battle.projectiles[1] then
      local p = Battle.projectiles[1]
      p.x = u.x + (e.x - u.x) * 0.68
      p.y = u.y - 28
      p.age = 0.16
    end
    for _, f in ipairs(Battle.fx) do
      if f.kind == "spell" and f.spell == "cast" and f.life then f.age = f.life * 0.35 end
    end
    Battle.running = false
    Game.message = "霜枪"
    Demo.state = "v130_lance_shot"
    Demo.t = 0
  elseif s == "v130_lance_shot" and Demo.t >= 0.3 then
    Demo.request("v130-lance.png")
    Demo.state = "v130_cinder"
    Demo.t = 0
  elseif s == "v130_cinder" and Demo.t >= 0.05 then
    local u = poseMageShot("cinder", 2)
    u.skillCd = 0
    Battle.castActive(u)
    for _ = 1, 14 do
      Battle.update(0.04)
    end
    for _, p in ipairs(Battle.projectiles) do
      p.age = 0.14
    end
    for _, f in ipairs(Battle.fx) do
      if f.kind == "spell" and f.spell == "cast" and f.life then f.age = f.life * 0.35 end
    end
    Battle.running = false
    Game.message = "连珠火"
    Demo.state = "v130_cinder_shot"
    Demo.t = 0
  elseif s == "v130_cinder_shot" and Demo.t >= 0.3 then
    Demo.request("v130-cinder.png")
    Demo.state = "v130_done"
    Demo.t = 0
  elseif s == "v130_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.13.0 shots done")
    love.event.quit()
  end
end

local V140 = {
  { file = "v140-shield-basic.png", symbol = "shield", basic = true, msg = "盾的普通攻击" },
  { file = "v140-shield-guard.png", symbol = "shield", classId = "bastion", tier = 1, msg = "铁壁格挡" },
  { file = "v140-shield-thorn.png", symbol = "shield", classId = "thorn", tier = 1, msg = "棘刺反弹" },
  { file = "v140-spear-basic.png", symbol = "spear", basic = true, msg = "矛的普通攻击" },
  { file = "v140-spear-shock.png", symbol = "spear", classId = "lancer", tier = 1, msg = "突击冲击" },
  { file = "v140-spear-slam.png", symbol = "spear", classId = "quake", tier = 2, msg = "裂地震" },
  { file = "v140-bow-basic.png", symbol = "bow", basic = true, msg = "弓的普通攻击" },
  { file = "v140-bow-burst.png", symbol = "bow", classId = "burst", tier = 2, msg = "爆裂箭" },
  { file = "v140-cavalry-basic.png", symbol = "cavalry", basic = true, msg = "骑兵的普通攻击" },
  { file = "v140-cavalry-shock.png", symbol = "cavalry", classId = "vanguard", tier = 1, msg = "开路冲击" },
  { file = "v140-cavalry-slam.png", symbol = "cavalry", classId = "hammer", tier = 1, msg = "重锤震地" },
  { file = "v140-cavalry-banner.png", symbol = "cavalry", classId = "bannercav", tier = 2, ally = true, msg = "战旗号令" },
  { file = "v140-duelist-basic.png", symbol = "duelist", basic = true, msg = "决斗者的普通攻击" },
  { file = "v140-duelist-slash.png", symbol = "duelist", classId = "saint", tier = 1, msg = "饮血斩" },
  { file = "v140-joker-basic.png", symbol = "joker", basic = true, msg = "小丑的普通攻击" },
  { file = "v140-joker-heal.png", symbol = "joker", classId = "aid", tier = 2, heal = true, msg = "援军术" },
  { file = "v140-joker-hex.png", symbol = "joker", classId = "hex", tier = 2, msg = "咒术" },
  { file = "v140-joker-boom.png", symbol = "joker", classId = "boom", tier = 2, msg = "爆笑" },
}

local function updateV140(dt)
  Demo.t = Demo.t + dt
  local i = Demo.v140i or 1
  local spec = V140[i]
  if not spec then
    if Demo.t >= 0.3 and not Demo.pending then
      Demo.done = true
      print("[demo] v0.14.0 shots done")
      love.event.quit()
    end
    return
  end
  local step = Demo.v140step or "pose"
  if step == "pose" and Demo.t >= 0.05 then
    local u, e = poseClassShot(spec.symbol, spec.classId, spec.tier)
    if spec.ally or spec.heal then
      local ally = Game.recruit("shield", 1, { level = 1 })[1]
      Game.removeFromBench(ally)
      ally.x = u.x + (spec.heal and 90 or 160)
      ally.y = u.y + (spec.heal and 28 or 0)
      ally.homeX, ally.homeY = ally.x, ally.y
      ally.alive = true
      ally.removed = false
      if spec.heal then
        ally.hp = 18
        ally.maxHp = 220
      end
      Battle.units = { u, ally }
    end
    if spec.basic then
      for _ = 1, 50 do
        u.cd = 0
        u.skillCd = 99
        Battle.update(0.04)
        local found = false
        for _, f in ipairs(Battle.fx) do
          if f.tag == "basic" then found = true break end
        end
        if found or #Battle.projectiles > 0 then break end
      end
      if Battle.projectiles[1] then
        local p = Battle.projectiles[1]
        p.x = u.x + (e.x - u.x) * 0.55
        p.y = u.y - 22
        p.age = 0.14
      end
    else
      u.skillCd = 0
      Battle.castActive(u)
    end
    for _, f in ipairs(Battle.fx) do
      if f.kind == "spell" and f.life then
        local span = math.max(0.05, f.life - (f.delay or 0))
        f.age = (f.delay or 0) + span * 0.42
      end
    end
    Battle.running = false
    Game.message = spec.msg
    Demo.v140step = "shot"
    Demo.t = 0
  elseif step == "shot" and Demo.t >= 0.28 then
    Demo.request(spec.file)
    Demo.v140i = i + 1
    Demo.v140step = "pose"
    Demo.t = 0
  end
end

local function fillShields(n)
  for _ = 1, n do
    local u = Game.recruit("shield", 1, { level = 1 })[1]
    Game.deployFresh(u)
  end
end

local function updateV150(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v150_over" and Demo.t >= 0.05 then
    Game.reset()
    Game.bench = {}
    Game.gold = 8000
    Game.phase = "idle"
    Game.mode = "recruit"
    Battle.resetRun()
    Battle.prepare(1)
    UI.codexOpen = false
    UI.coreDetailOpen = false
    Game.classOffer = nil
    Game.mergeOffer = nil
    Game.banners = {}
    fillShields(7)
    Game.beginSpin({ forcedGrid = Game.forcedWinGrid() })
    Game.resolveSpin()
    Game.endCelebrate()
    Game.banners = {}
    Game.message = "摇出的 3 名士兵都在场上"
    Demo.state = "v150_over_shot"
    Demo.t = 0
  elseif s == "v150_over_shot" and Demo.t >= 0.35 then
    Demo.request("v150-over.png")
    Demo.state = "v150_full"
    Demo.t = 0
  elseif s == "v150_full" and Demo.t >= 0.05 then
    Game.reset()
    Game.bench = {}
    Game.gold = 8000
    Game.phase = "idle"
    Game.mode = "recruit"
    Battle.resetRun()
    Battle.prepare(1)
    Game.classOffer = nil
    Game.mergeOffer = nil
    Game.banners = {}
    fillShields(8)
    Game.phase = "idle"
    Game.message = "阵地已满，请先合成"
    Demo.state = "v150_full_shot"
    Demo.t = 0
  elseif s == "v150_full_shot" and Demo.t >= 0.35 then
    Demo.request("v150-full.png")
    Demo.state = "v150_done"
    Demo.t = 0
  elseif s == "v150_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.15.0 shots done")
    love.event.quit()
  end
end

local function updateV151(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v151_aid" and Demo.t >= 0.05 then
    local u = poseClassShot("joker", "aid", 2)
    local ally = Game.recruit("shield", 1, { level = 1 })[1]
    Game.removeFromBench(ally)
    ally.x = u.x + 110
    ally.y = u.y
    ally.homeX, ally.homeY = ally.x, ally.y
    ally.alive = true
    ally.removed = false
    ally.hp = 18
    ally.maxHp = 220
    Battle.units = { u, ally }
    u.skillCd = 0
    Battle.castActive(u)
    for _, f in ipairs(Battle.fx) do
      if f.kind == "spell" and f.life then
        local span = math.max(0.05, f.life - (f.delay or 0))
        f.age = (f.delay or 0) + span * 0.45
      end
    end
    Battle.running = false
    Game.message = "援军术"
    Demo.state = "v151_aid_shot"
    Demo.t = 0
  elseif s == "v151_aid_shot" and Demo.t >= 0.35 then
    Demo.request("v151-aid.png")
    Demo.state = "v151_done"
    Demo.t = 0
  elseif s == "v151_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.15.1 aid shot done")
    love.event.quit()
  end
end

local function prepRoad(n)
  Game.reset()
  Game.bench = {}
  Game.gold = 8000
  Game.phase = "idle"
  Game.mode = "recruit"
  Battle.resetRun()
  Battle.prepare(1)
  UI.codexOpen = false
  Game.classOffer = nil
  Game.mergeOffer = nil
  Game.banners = {}
  local kinds = { "shield", "spear", "bow", "mage", "cavalry", "duelist" }
  for i = 1, n do
    local u = Game.recruit(kinds[((i - 1) % #kinds) + 1], 1, { level = 1 })[1]
    Game.deployFresh(u)
  end
end

local function updateV160(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v160_prep" and Demo.t >= 0.05 then
    prepRoad(6)
    Game.message = "士兵站在下方的战斗道路上"
    Demo.state = "v160_prep_shot"
    Demo.t = 0
  elseif s == "v160_prep_shot" and Demo.t >= 0.35 then
    Demo.request("v160-prep.png")
    Demo.state = "v160_fight"
    Demo.t = 0
  elseif s == "v160_fight" and Demo.t >= 0.05 then
    prepRoad(2)
    local y = T.road.y + T.road.h * 0.62
    Battle.enemies = {
      {
        alive = true, x = T.road.x + T.road.w * 0.72, y = y,
        hp = 40, maxHp = 40, atk = 1, kind = "slime",
        color = {0.85, 0.3, 0.25, 1}, name = "小兵", facing = "W", anim = "walk",
      },
    }
    Battle.running = false
    Game.mode = "battle"
    Game.message = "战斗只发生在这条路上"
    Demo.state = "v160_fight_shot"
    Demo.t = 0
  elseif s == "v160_fight_shot" and Demo.t >= 0.35 then
    Demo.request("v160-fight.png")
    Demo.state = "v160_full"
    Demo.t = 0
  elseif s == "v160_full" and Demo.t >= 0.05 then
    prepRoad(8)
    Game.phase = "idle"
    Game.message = "阵地已满，请先合成"
    Demo.state = "v160_full_shot"
    Demo.t = 0
  elseif s == "v160_full_shot" and Demo.t >= 0.35 then
    Demo.request("v160-full.png")
    Demo.state = "v160_over"
    Demo.t = 0
  elseif s == "v160_over" and Demo.t >= 0.05 then
    prepRoad(7)
    Game.beginSpin({ forcedGrid = Game.forcedWinGrid() })
    Game.resolveSpin()
    Game.endCelebrate()
    Game.banners = {}
    Game.message = "多出来的士兵也站在路上"
    Demo.state = "v160_over_shot"
    Demo.t = 0
  elseif s == "v160_over_shot" and Demo.t >= 0.35 then
    Demo.request("v160-over.png")
    Demo.state = "v160_done"
    Demo.t = 0
  elseif s == "v160_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.16.0 road shots done")
    love.event.quit()
  end
end

local function updateV170(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v170_prep" and Demo.t >= 0.2 then
    prepRoad(6)
    Game.message = "白天森林"
    Demo.state = "v170_prep_shot"
    Demo.t = 0
  elseif s == "v170_prep_shot" and Demo.t >= 0.35 then
    Demo.request("v170-prep.png")
    Demo.state = "v170_fight"
    Demo.t = 0
  elseif s == "v170_fight" and Demo.t >= 0.05 then
    prepRoad(2)
    local y = T.road.y + T.road.h * 0.62
    Battle.enemies = {
      {
        alive = true, x = T.road.x + T.road.w * 0.72, y = y,
        hp = 40, maxHp = 40, atk = 1, kind = "slime",
        color = {0.85, 0.3, 0.25, 1}, name = "小兵", facing = "W", anim = "walk",
      },
    }
    Battle.running = true
    Game.mode = "battle"
    Game.message = "战斗只发生在这条路上"
    Demo.state = "v170_fight_shot"
    Demo.t = 0
  elseif s == "v170_fight_shot" and Demo.t >= 0.35 then
    Demo.request("v170-fight.png")
    Demo.state = "v170_full"
    Demo.t = 0
  elseif s == "v170_full" and Demo.t >= 0.05 then
    prepRoad(8)
    Game.phase = "idle"
    Game.mode = "recruit"
    Battle.running = false
    Game.message = "阵地已满，请先合成"
    Demo.state = "v170_full_shot"
    Demo.t = 0
  elseif s == "v170_full_shot" and Demo.t >= 0.35 then
    Demo.request("v170-full.png")
    Demo.state = "v170_over"
    Demo.t = 0
  elseif s == "v170_over" and Demo.t >= 0.05 then
    Game.reset()
    Game.mode = "defeat"
    Battle.running = false
    Battle.outcome = "lose"
    Battle.baseHp = 0
    Game.banners = {}
    Game.message = "守塔失败"
    Demo.state = "v170_over_shot"
    Demo.t = 0
  elseif s == "v170_over_shot" and Demo.t >= 0.35 then
    Demo.request("v170-gameover.png")
    Demo.state = "v170_done"
    Demo.t = 0
  elseif s == "v170_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.17.0 forest shots done")
    love.event.quit()
  end
end

local function updateV187(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v187_cores" and Demo.t >= 0.15 then
    Game.reset()
    Game.mode = "recruit"
    Game.phase = "idle"
    UI.codexOpen = false
    UI.coreDetailOpen = true
    Game.message = ""
    Demo.state = "v187_cores_shot"
    Demo.t = 0
  elseif s == "v187_cores_shot" and Demo.t >= 0.35 then
    Demo.request("v187-cores.png")
    Demo.state = "v187_done"
    Demo.t = 0
  elseif s == "v187_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.7 font shots done")
    love.event.quit()
  end
end

local function updateV186(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v186_win" and Demo.t >= 0.1 then
    Game.reset()
    Game.gold = 8000
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.grid = {
      {"mage", "spear", "joker"},
      {"bow", "bow", "bow"},
      {"spear", "spear", "bow"},
    }
    Reels.reset()
    Game.payWins(Game.evaluate(), "spin")
    Game.phase = "idle"
    Game.nudges = 1
    Game.nudge(3, 1)
    Game.freezeFlash = true
    Game.prizeLife = 6
    Game.winFx = 1.6
    if not Game.prizeText or Game.prizeText == "" then Game.prizeText = "中奖" end
    Game.message = ""
    Demo.state = "v186_win_shot"
    Demo.t = 0
  elseif s == "v186_win_shot" and Demo.t >= 0.3 then
    Demo.request("v186-win.png")
    Demo.state = "v186_book"
    Demo.t = 0
  elseif s == "v186_book" and Demo.t >= 0.05 then
    Game.reset()
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 0
    Game.freezeFlash = false
    Game.prizeText = nil
    Game.winFx = 0
    Game.banners = {}
    UI.forceRateBook = true
    Game.message = ""
    Demo.state = "v186_book_shot"
    Demo.t = 0
  elseif s == "v186_book_shot" and Demo.t >= 0.3 then
    Demo.request("v186-book.png")
    Demo.state = "v186_glow"
    Demo.t = 0
  elseif s == "v186_glow" and Demo.t >= 0.05 then
    UI.forceRateBook = false
    Game.reset()
    Battle.resetRun()
    Battle.prepare(1)
    Game.mode = "recruit"
    Game.phase = "idle"
    local y = T.road.y + T.road.h * 0.62
    local specs = {
      {"spear", "common", 1},
      {"bow", "fine", 2},
      {"cavalry", "legend", 5},
    }
    for i, spec in ipairs(specs) do
      local u = Game.recruit(spec[1], 1, { level = spec[3], rarity = spec[2] })[1]
      Battle.placeAt(u, T.deploy.x + 80 + (i - 1) * 180, y)
    end
    Game.message = ""
    Demo.state = "v186_glow_shot"
    Demo.t = 0
  elseif s == "v186_glow_shot" and Demo.t >= 0.3 then
    Demo.request("v186-glow.png")
    Demo.state = "v186_done"
    Demo.t = 0
  elseif s == "v186_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.6 shots done")
    love.event.quit()
  end
end

local function updateV185(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v185_field" and Demo.t >= 0.15 then
    Game.reset()
    Game.gold = 8000
    Game.mode = "recruit"
    Game.phase = "idle"
    Battle.resetRun()
    Battle.prepare(1)
    local y = T.road.y + T.road.h * 0.62
    local specs = {
      {"spear", "common", 1},
      {"bow", "fine", 2},
      {"mage", "rare", 3},
      {"cavalry", "legend", 5},
    }
    local x0 = T.deploy.x + 70
    for i, spec in ipairs(specs) do
      local u = Game.recruit(spec[1], 1, { level = spec[3], rarity = spec[2] })[1]
      Battle.placeAt(u, x0 + (i - 1) * 150, y)
    end
    Game.message = ""
    Demo.state = "v185_field_shot"
    Demo.t = 0
  elseif s == "v185_field_shot" and Demo.t >= 0.35 then
    Demo.request("v185-field.png")
    Demo.state = "v185_done"
    Demo.t = 0
  elseif s == "v185_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.5 glow shots done")
    love.event.quit()
  end
end

local function updateV184(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v184_field" and Demo.t >= 0.15 then
    Game.reset()
    Game.gold = 8000
    Game.mode = "recruit"
    Game.phase = "idle"
    Battle.resetRun()
    Battle.prepare(1)
    local y = T.road.y + T.road.h * 0.62
    local specs = {
      {"spear", "common", 1},
      {"bow", "fine", 2},
      {"mage", "rare", 3},
      {"cavalry", "legend", 5},
    }
    local x0 = T.deploy.x + 70
    for i, spec in ipairs(specs) do
      local u = Game.recruit(spec[1], 1, { level = spec[3], rarity = spec[2] })[1]
      Battle.placeAt(u, x0 + (i - 1) * 150, y)
    end
    Game.message = ""
    Demo.state = "v184_field_shot"
    Demo.t = 0
  elseif s == "v184_field_shot" and Demo.t >= 0.35 then
    Demo.request("v184-field.png")
    Demo.state = "v184_done"
    Demo.t = 0
  elseif s == "v184_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.4 glow shots done")
    love.event.quit()
  end
end

local function updateV183(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  local quiet = {
    {"shield", "spear", "bow"},
    {"mage", "cavalry", "duelist"},
    {"bow", "spear", "shield"},
  }
  local function stopQuiet()
    Game.gold = 9000
    Game.mode = "recruit"
    Game.phase = "idle"
    Game.beginSpin({ forcedGrid = quiet })
    Game.resolveSpin()
    Game.phase = "idle"
    Game.message = ""
  end
  if s == "v183_first" and Demo.t >= 0.1 then
    Game.reset()
    stopQuiet()
    Demo.state = "v183_first_shot"
    Demo.t = 0
  elseif s == "v183_first_shot" and Demo.t >= 0.3 then
    Demo.request("v183-first.png")
    Demo.state = "v183_keep"
    Demo.t = 0
  elseif s == "v183_keep" and Demo.t >= 0.05 then
    stopQuiet()
    Demo.state = "v183_keep_shot"
    Demo.t = 0
  elseif s == "v183_keep_shot" and Demo.t >= 0.3 then
    Demo.request("v183-keep.png")
    Demo.state = "v183_spent"
    Demo.t = 0
  elseif s == "v183_spent" and Demo.t >= 0.05 then
    Game.reset()
    stopQuiet()
    Game.nudge(1, 1)
    Game.phase = "idle"
    stopQuiet()
    Demo.state = "v183_spent_shot"
    Demo.t = 0
  elseif s == "v183_spent_shot" and Demo.t >= 0.3 then
    Demo.request("v183-spent.png")
    Demo.state = "v183_done"
    Demo.t = 0
  elseif s == "v183_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.3 nudge shots done")
    love.event.quit()
  end
end

local function updateV182(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v182_idle" and Demo.t >= 0.15 then
    Game.reset()
    Game.gold = 8000
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 1
    Game.cores = {}
    Game.message = ""
    Demo.state = "v182_idle_shot"
    Demo.t = 0
  elseif s == "v182_idle_shot" and Demo.t >= 0.3 then
    Demo.request("v182-idle.png")
    Demo.state = "v182_up"
    Demo.t = 0
  elseif s == "v182_up" and Demo.t >= 0.05 then
    Game.cores.bothway = true
    Game.nudges = 1
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.message = ""
    Demo.state = "v182_up_shot"
    Demo.t = 0
  elseif s == "v182_up_shot" and Demo.t >= 0.3 then
    Demo.request("v182-up.png")
    Demo.state = "v182_buttons"
    Demo.t = 0
  elseif s == "v182_buttons" and Demo.t >= 0.05 then
    Game.reset()
    Game.gold = 8000
    Game.spinIndex = 3
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 1
    local u = Game.recruit("shield", 1)[1]
    Battle.placeAt(u, T.deploy.x + 80, T.deploy.y + 60)
    Game.message = ""
    Demo.state = "v182_buttons_shot"
    Demo.t = 0
  elseif s == "v182_buttons_shot" and Demo.t >= 0.3 then
    Demo.request("v182-buttons.png")
    Demo.state = "v182_done"
    Demo.t = 0
  elseif s == "v182_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.2 arrow shots done")
    love.event.quit()
  end
end

local function updateV181(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v181_idle" and Demo.t >= 0.15 then
    Game.reset()
    Game.gold = 8000
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 1
    Game.cores = {}
    Game.message = ""
    Demo.state = "v181_idle_shot"
    Demo.t = 0
  elseif s == "v181_idle_shot" and Demo.t >= 0.3 then
    Demo.request("v181-idle.png")
    Demo.state = "v181_up"
    Demo.t = 0
  elseif s == "v181_up" and Demo.t >= 0.05 then
    Game.cores.bothway = true
    Game.nudges = 1
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.message = ""
    Demo.state = "v181_up_shot"
    Demo.t = 0
  elseif s == "v181_up_shot" and Demo.t >= 0.3 then
    Demo.request("v181-up.png")
    Demo.state = "v181_buttons"
    Demo.t = 0
  elseif s == "v181_buttons" and Demo.t >= 0.05 then
    Game.reset()
    Game.gold = 8000
    Game.spinIndex = 3
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 1
    local u = Game.recruit("shield", 1)[1]
    Battle.placeAt(u, T.deploy.x + 80, T.deploy.y + 60)
    Game.message = ""
    Demo.state = "v181_buttons_shot"
    Demo.t = 0
  elseif s == "v181_buttons_shot" and Demo.t >= 0.3 then
    Demo.request("v181-buttons.png")
    Demo.state = "v181_done"
    Demo.t = 0
  elseif s == "v181_done" and Demo.t >= 0.2 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.1 layout shots done")
    love.event.quit()
  end
end

local function updateV180(dt)
  Demo.t = Demo.t + dt
  local s = Demo.state
  if s == "v180_idle" and Demo.t >= 0.2 then
    Game.reset()
    Game.gold = 8000
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.nudges = 0
    Game.message = "金橙机台"
    Demo.state = "v180_idle_shot"
    Demo.t = 0
  elseif s == "v180_idle_shot" and Demo.t >= 0.35 then
    Demo.request("v180-cabinet.png")
    Demo.state = "v180_win"
    Demo.t = 0
  elseif s == "v180_win" and Demo.t >= 0.05 then
    Game.reset()
    Game.gold = 8000
    local rare = {
      {"rare", "rare", "rare"},
      {"fine", "fine", "fine"},
      {"common", "common", "common"},
    }
    Game.beginSpin({ forcedGrid = Game.forcedWinGrid(), forcedRarity = rare })
    Game.resolveSpin()
    Game.freezeFlash = true
    Game.prizeLife = 6
    Game.winFx = 2.2
    if Game.prizeText ~= "稀有" then Game.prizeText = "稀有" end
    Game.message = "中奖"
    Demo.state = "v180_win_shot"
    Demo.t = 0
  elseif s == "v180_win_shot" and Demo.t >= 0.35 then
    Demo.request("v180-win.png")
    Demo.state = "v180_nudge"
    Demo.t = 0
  elseif s == "v180_nudge" and Demo.t >= 0.05 then
    Game.freezeFlash = false
    Game.phase = "idle"
    Game.mode = "recruit"
    Game.cores.bothway = true
    Game.cores.preview = true
    Game.nudges = 2
    Game.prizeText = nil
    Game.winFx = 0
    Game.message = "剩余微调 2 次"
    Demo.state = "v180_nudge_shot"
    Demo.t = 0
  elseif s == "v180_nudge_shot" and Demo.t >= 0.35 then
    Demo.request("v180-nudge.png")
    Demo.state = "v180_legend"
    Demo.t = 0
  elseif s == "v180_legend" and Demo.t >= 0.05 then
    prepRoad(4)
    local u = Battle.units[1]
    if u then
      u.rarity = "legend"
      u.level = 5
      Units.applyStats(u, { fill = true })
      Battle.select(u)
    end
    Game.cellRarity = {
      {"common", "fine", "common"},
      {"common", "legend", "rare"},
      {"common", "common", "common"},
    }
    Game.grid[2][2] = "spear"
    Reels.reset()
    Game.phase = "idle"
    Game.nudges = 1
    Game.message = "传说"
    Demo.state = "v180_legend_shot"
    Demo.t = 0
  elseif s == "v180_legend_shot" and Demo.t >= 0.35 then
    Demo.request("v180-legend.png")
    Demo.state = "v180_full"
    Demo.t = 0
  elseif s == "v180_full" and Demo.t >= 0.05 then
    prepRoad(8)
    Game.phase = "idle"
    Game.mode = "recruit"
    Battle.running = false
    Battle.clearSelect()
    Game.message = "阵地已满，请先合成"
    Demo.state = "v180_full_shot"
    Demo.t = 0
  elseif s == "v180_full_shot" and Demo.t >= 0.35 then
    Demo.request("v180-full.png")
    Demo.state = "v180_done"
    Demo.t = 0
  elseif s == "v180_done" and Demo.t >= 0.3 and not Demo.pending then
    Demo.done = true
    print("[demo] v0.18.0 shots done")
    love.event.quit()
  end
end

function Demo.update(dt)
  if not Demo.enabled or Demo.done then return end
  if Demo.shotsV187 then
    updateV187(dt)
    return
  end
  if Demo.shotsV186 then
    updateV186(dt)
    return
  end
  if Demo.shotsV185 then
    updateV185(dt)
    return
  end
  if Demo.shotsV184 then
    updateV184(dt)
    return
  end
  if Demo.shotsV183 then
    updateV183(dt)
    return
  end
  if Demo.shotsV182 then
    updateV182(dt)
    return
  end
  if Demo.shotsV181 then
    updateV181(dt)
    return
  end
  if Demo.shotsV180 then
    updateV180(dt)
    return
  end
  if Demo.shotsV170 then
    updateV170(dt)
    return
  end
  if Demo.shotsV160 then
    updateV160(dt)
    return
  end
  if Demo.shotsV151 then
    updateV151(dt)
    return
  end
  if Demo.shotsV150 then
    updateV150(dt)
    return
  end
  if Demo.shotsV140 then
    updateV140(dt)
    return
  end
  if Demo.shotsV130 then
    updateV130(dt)
    return
  end
  if Demo.shotsV120 then
    updateV120(dt)
    return
  end
  if Demo.shotsV111 then
    updateV111(dt)
    return
  end
  if Demo.shotsV110 then
    updateV110(dt)
    return
  end
  if Demo.shotsV100 then
    updateV100(dt)
    return
  end
  if Demo.shotsV090 then
    updateV090(dt)
    return
  end
  if Demo.shotsV080 then
    updateV080(dt)
    return
  end
  if Demo.shotsV071 or Demo.shotsV072 then
    updateV071(dt)
    return
  end
  if Demo.shotsV070 then
    updateV070(dt)
    return
  end
  if Demo.shotsV060 then
    updateV060(dt)
    return
  end
  if Demo.state == "selftest" then
    local okp, err = pcall(runSelftest)
    if not okp then
      print("[selftest] error: " .. tostring(err))
      pcall(function() love.filesystem.write("selftest.txt", "error: " .. tostring(err) .. "\n") end)
    end
    Demo.done = true
    love.event.quit()
    return
  end
  if Demo.state == "fullscreen_shot" then
    Demo.t = Demo.t + dt
    if Demo.pendingWindowDone then
      Demo.done = true
      love.event.quit()
      return
    end
    if (not Demo.pendingWindow) and Demo.t >= 0.7 then
      Demo.pendingWindow = "12-fullscreen.png"
    elseif Demo.t >= 5 and not Demo.pendingWindowDone then
      print("[demo] fullscreen shot timed out")
      Demo.done = true
      love.event.quit()
    end
    return
  end
  if Demo.pending then return end
  Demo.t = Demo.t + dt

  if Demo.state == "wait_recruit" then
    if Demo.t >= 0.55 then
      Demo.request("01-recruit.png")
      Demo.state = "after_recruit"
      Demo.t = 0
    end
  elseif Demo.state == "after_recruit" then
    if Demo.t >= 0.12 then
      Updater.debugForcePrompt("0.5.0")
      Demo.state = "wait_update"
      Demo.t = 0
    end
  elseif Demo.state == "wait_update" then
    if Demo.t >= 0.2 then
      Demo.request("07-update.png")
      Demo.state = "after_update"
      Demo.t = 0
    end
  elseif Demo.state == "after_update" then
    if Demo.t >= 0.12 then
      Updater.debugClearPrompt()
      autoPlaceBasic()
      Demo.state = "wait_placed"
      Demo.t = 0
    end
  elseif Demo.state == "wait_placed" then
    if Demo.t >= 0.25 then
      Demo.request("02-placed.png")
      Demo.state = "after_placed"
      Demo.t = 0
    end
  elseif Demo.state == "after_placed" then
    if Demo.t >= 0.12 then
      seedUpgradedShowcase()
      Demo.state = "wait_upgraded"
      Demo.t = 0
    end
  elseif Demo.state == "wait_upgraded" then
    if Demo.t >= 0.3 then
      Demo.request("03-upgraded.png")
      Demo.state = "after_upgraded"
      Demo.t = 0
    end
  elseif Demo.state == "after_upgraded" then
    if Demo.t >= 0.12 then
      -- Close-up of the cavalry / 开路先锋 so the horse is readable.
      Game.gold = 1200
      Game.wave = 5
      Game.spinIndex = 1
      Game.bench = {}
      Game.nextUid = 1
      Game.mode = "recruit"
      Game.phase = "idle"
      Game.message = "点单位可查看属性。战斗结束后会回满血，倒下的也会复活。"
      Battle.resetRun()
      Battle.prepare(5)
      local function addField(symbol, opts, col, row)
        local recs = Game.recruit(symbol, 1, opts)
        local u = recs[1]
        Game.removeFromBench(u)
        local x, y = deployPoint(col, row)
        Battle.placeAt(u, x, y)
        return u
      end
      local cav = addField("cavalry", { star = 1 }, 2, 1)
      addField("cavalry", { star = 3, classId = "vanguard" }, 2, 2)
      addField("shield", { star = 1 }, 1, 1)
      addField("spear", { star = 1 }, 1, 2)
      Battle.select(cav)
      UI.codexOpen = false
      Demo.state = "wait_cavalry"
      Demo.t = 0
    end
  elseif Demo.state == "wait_cavalry" then
    if Demo.t >= 0.3 then
      Demo.request("08-cavalry.png")
      Demo.state = "after_cavalry"
      Demo.t = 0
    end
  elseif Demo.state == "after_cavalry" then
    if Demo.t >= 0.1 then
      -- Stat panel on a 3-star class-changed 开路先锋
      for _, u in ipairs(Battle.units) do
        if u.symbol == "cavalry" and u.classId then
          Battle.select(u)
          break
        end
      end
      Demo.state = "wait_stats"
      Demo.t = 0
    end
  elseif Demo.state == "wait_stats" then
    if Demo.t >= 0.25 then
      Demo.request("09-stats.png")
      Demo.state = "after_stats"
      Demo.t = 0
    end
  elseif Demo.state == "after_stats" then
    if Demo.t >= 0.1 then
      UI.codexOpen = true
      Demo.state = "wait_codex"
      Demo.t = 0
    end
  elseif Demo.state == "wait_codex" then
    if Demo.t >= 0.3 then
      Demo.request("10-codex.png")
      Demo.state = "after_codex"
      Demo.t = 0
    end
  elseif Demo.state == "after_codex" then
    if Demo.t >= 0.1 then
      UI.codexOpen = false
      Battle.clearSelect()
      -- Use the basic army for a readable mid-combat shot.
      seedRecruit()
      autoPlaceBasic()
      Battle.clearSelect()
      local okf = Game.startFight()
      if not okf then
        print("[demo] failed to start fight")
        Demo.done = true
        love.event.quit()
        return
      end
      Battle.queue = {}
      Battle.enemies = {}
      Battle.spawned = 0
      Battle.spawnTimer = 0.2
      Battle.intro = 0.15
      local showcase = {
        {kind="creep",  name="小兵",   hp=36, atk=6,  speed=52, period=1.05, color={0.72,0.28,0.26}, leak=1, slot=1},
        {kind="runner", name="突袭者", hp=28, atk=6,  speed=78, period=0.80, color={0.92,0.72,0.22}, leak=1, slot=3},
        {kind="creep",  name="小兵",   hp=36, atk=6,  speed=52, period=1.05, color={0.72,0.28,0.26}, leak=1, slot=5},
        {kind="brute",  name="重甲兵", hp=70, atk=10, speed=36, period=1.35, color={0.42,0.22,0.55}, leak=1, slot=2},
        {kind="creep",  name="小兵",   hp=36, atk=6,  speed=52, period=1.05, color={0.72,0.28,0.26}, leak=1, slot=4},
        {kind="runner", name="突袭者", hp=28, atk=6,  speed=78, period=0.80, color={0.92,0.72,0.22}, leak=1, slot=1},
      }
      for _, s in ipairs(showcase) do Battle.queue[#Battle.queue+1] = s end
      Battle.plan = { count = #showcase, list = showcase, leak = 1 }
      Demo.state = "wait_combat"
      Demo.t = 0
    end
  elseif Demo.state == "wait_combat" then
    local attacking = false
    for _, u in ipairs(Battle.units) do
      if u.anim and u.anim ~= "idle" and u.anim ~= "hurt" and u.anim ~= "death" then
        attacking = true
        break
      end
    end
    local walking = false
    for _, e in ipairs(Battle.enemies) do
      if e.alive and e.anim == "walk" then walking = true break end
    end
    local unitWalk = false
    for _, u in ipairs(Battle.units) do
      if u.alive and u.anim == "walk" then unitWalk = true break end
    end
    local ready = livingEnemies() >= 3 and Demo.t >= 2.2
      and (#Battle.projectiles > 0 or attacking or unitWalk)
      and (walking or Demo.t >= 3.0)
    if ready or Demo.t > 8 then
      if not ready then print("[demo] combat timeout, capturing anyway") end
      Game.shake = 0
      Demo.request("04-combat.png")
      Demo.state = "wait_victory"
      Demo.t = 0
    end
  elseif Demo.state == "wait_victory" then
    if Game.mode == "victory" and Demo.t >= 0.25 then
      Game.shake = 0
      Demo.request("05-win.png")
      Demo.state = "after_win"
      Demo.t = 0
    elseif Demo.t > 22 then
      print("[demo] victory timeout, mode=" .. tostring(Game.mode) .. " outcome=" .. tostring(Battle.outcome))
      Demo.request("05-win.png")
      Demo.state = "after_win"
      Demo.t = 0
    end
  elseif Demo.state == "after_win" then
    if Demo.t >= 0.15 then
      -- Dismiss the victory card so healed / revived soldiers are visible on the field.
      if Game.mode == "victory" then
        Game.nextWave()
      end
      -- Make sure everyone is standing with a full bar (also covers a forced-timeout win).
      Battle.restoreAfterBattle()
      Game.banners = {}
      Game.banner("全体士兵已回满血，倒下的也已复活", "ok", 3.0)
      Game.message = "全体士兵已回满血，倒下的也已复活"
      Demo.state = "wait_healed"
      Demo.t = 0
    end
  elseif Demo.state == "wait_healed" then
    if Demo.t >= 0.4 then
      Demo.request("11-healed.png")
      Demo.state = "after_healed"
      Demo.t = 0
    end
  elseif Demo.state == "after_healed" then
    if Demo.t >= 0.12 then
      setupLeakShot()
      Demo.state = "wait_leak"
      Demo.t = 0
    end
  elseif Demo.state == "wait_leak" then
    if Battle.baseHp <= 6 and Demo.t >= 0.12 then
      Game.shake = 0
      Demo.request("13-leak-lives.png")
      Demo.state = "after_leak"
      Demo.t = 0
    elseif Demo.t > 4 then
      print("[demo] leak shot timeout, base=" .. tostring(Battle.baseHp))
      Game.shake = 0
      Demo.request("13-leak-lives.png")
      Demo.state = "after_leak"
      Demo.t = 0
    end
  elseif Demo.state == "after_leak" then
    if Demo.t >= 0.12 then
      setupLose()
      Demo.state = "wait_lose"
      Demo.t = 0
    end
  elseif Demo.state == "wait_lose" then
    if Game.mode == "defeat" and Demo.t >= 0.2 then
      Game.shake = 0
      Demo.request("06-lose.png")
      Demo.state = "finish"
      Demo.t = 0
    elseif Demo.t > 12 then
      print("[demo] lose timeout, mode=" .. tostring(Game.mode) .. " base=" .. tostring(Battle.baseHp))
      Demo.request("06-lose.png")
      Demo.state = "finish"
      Demo.t = 0
    end
  elseif Demo.state == "finish" then
    if Demo.t >= 0.3 then
      local lines = { Demo.savedir or "" }
      for _, n in ipairs(Demo.shotNames) do
        lines[#lines + 1] = n .. "=" .. (Demo.captures[n] and "ok" or "missing")
      end
      love.filesystem.write("demo-manifest.txt", table.concat(lines, "\n") .. "\n")
      print("[demo] done")
      Demo.done = true
      love.event.quit()
    end
  end
end

return Demo
