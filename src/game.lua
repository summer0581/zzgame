local Symbols = require "src.symbols"
local Audio = require "src.audio"
local T = require "src.theme"
local U = require "src.utils"
local Battle = require "src.battle"
local Units = require "src.units"
local Stage = require "src.stage"

local Game = {}

Game.LINES = {
  { name = "上横", cells = {{1, 1}, {2, 1}, {3, 1}} },
  { name = "中横", cells = {{1, 2}, {2, 2}, {3, 2}} },
  { name = "下横", cells = {{1, 3}, {2, 3}, {3, 3}} },
  { name = "左竖", cells = {{1, 1}, {1, 2}, {1, 3}} },
  { name = "中竖", cells = {{2, 1}, {2, 2}, {2, 3}} },
  { name = "右竖", cells = {{3, 1}, {3, 2}, {3, 3}} },
  { name = "主斜", cells = {{1, 1}, {2, 2}, {3, 3}} },
  { name = "反斜", cells = {{3, 1}, {2, 2}, {1, 3}} },
}

-- Cores change the reels or the gold economy. Names are this prototype's.
Game.CORE_DEFS = {
  goldtooth = {
    id = "goldtooth", short = "金牙", name = "金牙",
    desc = "本波第一次中奖，获得一次免费转动。",
  },
  clock = {
    id = "clock", short = "倒转", name = "倒转时钟",
    desc = "未中奖时，下次转动消耗减半。",
  },
  wildeye = {
    id = "wildeye", short = "百搭", name = "百搭之眼",
    desc = "每次转动至少出现一个小丑。",
  },
  purse = {
    id = "purse", short = "横财", name = "横财",
    desc = "中奖线获得的金币提高一半。",
  },
  extras = {
    id = "extras", short = "加转", name = "加转",
    desc = "每波可以多转动 2 次。",
  },
  magnet = {
    id = "magnet", short = "同列", name = "同列",
    desc = "转动时中列与左列相同，更容易连成一线。",
  },
  stipend = {
    id = "stipend", short = "军饷", name = "军饷",
    desc = "立刻获得 300 金币，之后每开始一波再获得 120 金币。",
  },
  charm = {
    id = "charm", short = "幸运", name = "幸运",
    desc = "每支付一次转动，保底计数减 2。",
  },
}
Game.CORE_ORDER = { "goldtooth", "clock", "wildeye", "purse", "extras", "magnet", "stipend", "charm" }
Game.GOLD_BAG = {
  id = "goldbag", short = "金币", name = "一袋金币",
  desc = "立刻获得 250 金币。这不是永久核心。",
  gold = 250,
}

local START_GOLD = 1000
local BASE_COST = 50
local COST_STEP = 50
local MAX_SPINS = 6
local PITY_MAX = 8
local STIPEND_WAVE = 120
local STIPEND_NOW = 300

local function defaultGrid()
  return {
    {"spear", "shield", "bow"},
    {"mage",  "joker",  "cavalry"},
    {"bow",   "shield", "spear"},
  }
end

function Game.reset()
  Game.gold = START_GOLD
  Game.wave = 1
  Game.spinIndex = 0
  Game.maxSpins = MAX_SPINS
  Game.baseCost = BASE_COST
  Game.costStep = COST_STEP
  Game.costDiscount = 0
  Game.freeSpins = 0
  Game.pityMax = PITY_MAX
  Game.pity = PITY_MAX
  Game.cores = {}
  Game.goldtoothUsedThisWave = false
  Game.roster = {} -- leftover, unused
  Game.bench = {}
  Game.nextUid = 1
  Game.grid = defaultGrid()
  Game.phase = "idle" -- idle | spinning | celebrating
  Game.floaters = {}
  Game.shake = 0
  Game.banners = {}
  Game.lastWins = {}
  Game.lastPayout = 0
  Game.flashT = 0
  Game.time = 0
  Game.pendingCore = nil
  Game.classOffer = nil
  Game.awakenOffer = nil
  Game.mergeOffer = nil
  Game.coreOffer = nil
  Game.mode = "recruit" -- recruit | battle | victory | defeat | corepick
  Game.lastBattleReward = 0
  Game.message = "转动招募。中奖的士兵会直接出现在战场上"
  Battle.resetRun()
  Battle.prepare(1)
end

function Game.currentCost()
  if Game.freeSpins > 0 then return 0 end
  local raw = Game.baseCost + Game.spinIndex * Game.costStep
  return math.max(0, raw - Game.costDiscount)
end

function Game.spinsLeft()
  return math.max(0, Game.maxSpins - Game.spinIndex)
end

function Game.canSpin()
  if Game.mode ~= "recruit" then return false, "现在不能转动" end
  if Game.phase ~= "idle" then return false, "正在转动" end
  if Battle.fieldCount() >= T.fieldCap then
    return false, "阵地已满，请先合成"
  end
  if Game.freeSpins > 0 then return true end
  if Game.spinIndex >= Game.maxSpins then return false, "本波转动已用完" end
  if Game.gold < Game.currentCost() then return false, "金币不足" end
  return true
end

function Game.canNextWave()
  return Game.mode == "victory"
end

function Game.canFight()
  if Game.mode ~= "recruit" then return false, "现在不能迎战" end
  if Game.phase == "spinning" then return false, "请等待转盘停稳" end
  if Battle.boardCount() <= 0 then return false, "请先转动，让士兵出现在战场上" end
  return true
end

function Game.canRestart()
  return Game.mode == "defeat"
end

function Game.battleReward()
  return 220 + Game.wave * 45
end

function Game.waveBonus()
  return 350 + Game.wave * 50
end

function Game.banner(text, kind, duration)
  table.insert(Game.banners, 1, {
    text = text,
    kind = kind or "info",
    age = 0,
    life = duration or 2.4,
  })
  while #Game.banners > 3 do
    table.remove(Game.banners)
  end
end

function Game.addFloater(text, x, y, color)
  table.insert(Game.floaters, {
    text = text,
    x = x,
    y = y,
    vy = -42,
    age = 0,
    life = 1.25,
    color = color or {0.99, 0.90, 0.45, 1},
  })
end

function Game.evaluate(grid)
  grid = grid or Game.grid
  local wins = {}
  for i, line in ipairs(Game.LINES) do
    local a = grid[line.cells[1][2]][line.cells[1][1]]
    local b = grid[line.cells[2][2]][line.cells[2][1]]
    local c = grid[line.cells[3][2]][line.cells[3][1]]
    -- grid is [row][col]
    local winId = Symbols.lineWinner(a, b, c)
    if winId then
      local def = Symbols.byId[winId]
      wins[#wins + 1] = {
        lineIndex = i,
        name = line.name,
        cells = line.cells,
        symbol = winId,
        payout = Game.linePayout(winId),
      }
    end
  end
  return wins
end

function Game.linePayout(symbolId)
  local def = Symbols.byId[symbolId]
  local pay = def and def.payout or 0
  if Game.cores and Game.cores.purse then
    pay = math.floor(pay * 1.5 + 0.5)
  end
  return pay
end

function Game.rollGrid()
  local g = {}
  for r = 1, 3 do
    g[r] = {}
    for c = 1, 3 do
      g[r][c] = Symbols.randomId()
    end
  end
  if Game.cores and Game.cores.magnet then
    for r = 1, 3 do
      g[r][2] = g[r][1]
    end
  end
  if Game.cores and Game.cores.wildeye then
    local has = false
    for r = 1, 3 do
      for c = 1, 3 do
        if g[r][c] == "joker" then has = true end
      end
    end
    if not has then
      -- Keep a copied column intact: drop the wild on the right reel.
      local r = love.math.random(1, 3)
      g[r][3] = "joker"
    end
  end
  return g
end

function Game.applyClockDiscount()
  if not (Game.cores and Game.cores.clock) then return end
  local nextRaw = Game.baseCost + Game.spinIndex * Game.costStep
  Game.costDiscount = math.floor(nextRaw / 2)
end

-- A clearly readable forced board used by the demo / screenshot mode.
function Game.forcedWinGrid()
  return {
    {"shield",  "shield",  "shield"},
    {"spear",   "joker",   "spear"},
    {"bow",     "bow",     "bow"},
  }
  -- Row 1 shield, row 2 spear (wild), row 3 bow = 3 winning rows.
end

function Game.allocUid()
  local id = Game.nextUid or 1
  Game.nextUid = id + 1
  return id
end

function Game.recruit(symbolId, count, opts)
  count = count or 1
  opts = opts or {}
  local added = {}
  for _ = 1, count do
    local u = Units.newRecord(symbolId, {
      star = opts.star,
      level = opts.level,
      classTier = opts.classTier,
      classId = opts.classId,
      awakenTier = opts.awakenTier,
      awakened = opts.awakened,
      awakenPicks = opts.awakenPicks,
      imprint = opts.imprint,
      imprintLevel = opts.imprintLevel,
      hp = opts.hp,
    })
    u.uid = Game.allocUid()
    Game.bench[#Game.bench + 1] = u
    added[#added + 1] = u
  end
  return added
end

function Game.benchStacks()
  local order = {}
  local map = {}
  for _, u in ipairs(Game.bench) do
    local key = Units.stackKey(u)
    local s = map[key]
    if not s then
      s = {
        key = key,
        symbol = u.symbol,
        level = u.level or 1,
        star = u.star or 1,
        classTier = u.classTier or 0,
        classId = u.classId,
        awakenTier = u.awakenTier or 0,
        awakened = u.awakened and true or false,
        name = Units.displayName(u),
        role = Units.roleText(u),
        def = Symbols.byId[u.symbol],
        units = {},
        count = 0,
        sample = u,
      }
      map[key] = s
      order[#order + 1] = s
    end
    s.units[#s.units + 1] = u
    s.count = s.count + 1
  end
  return order
end

-- Back-compat for anything still expecting id/count rows.
function Game.rosterList()
  return Game.benchStacks()
end

function Game.isOnField(u)
  if not u then return false end
  for _, f in ipairs(Battle.units) do
    if f == u then return true end
  end
  return false
end

function Game.removeFromBench(u)
  for i = #Game.bench, 1, -1 do
    if Game.bench[i] == u then
      table.remove(Game.bench, i)
      return true
    end
  end
  return false
end

function Game.armyEditable()
  return Game.mode == "recruit" and not Battle.running
    and Game.phase ~= "spinning" and Game.phase ~= "celebrating"
    and not Game.classOffer and not Game.awakenOffer and not Game.mergeOffer
    and not Game.coreOffer
end

function Game.deployFresh(u, opts)
  opts = opts or {}
  if not u or Battle.running then return false, "现在不能上场" end
  if not opts.overCap and not Battle.canPlace() then return false, "阵地已满" end
  Game.removeFromBench(u)
  local x, y = Battle.spreadAnchor(u)
  if not x and opts.overCap then
    -- Still inside the deploy zone, still not stacked. Only used when 112px has no hole.
    x, y = Battle.spreadAnchor(u, 96)
    if not x then x, y = Battle.spreadAnchor(u, 84) end
  end
  if not x then
    Game.bench[#Game.bench + 1] = u
    return false, "这里太挤了"
  end
  local ok, err = Battle.placeAt(u, x, y, opts)
  if not ok then
    Game.bench[#Game.bench + 1] = u
    return false, err or "无法上场"
  end
  return true, u
end

function Game.openMergeOffer(consumed, keep)
  if not Game.armyEditable() then return false, "现在不能合成" end
  local ok, err = Units.canMerge(consumed, keep)
  if not ok then
    Game.message = err or "无法合成"
    Audio.play("error")
    return false, Game.message
  end
  Game.mergeOffer = { consumed = consumed, keep = keep }
  Battle.select(keep)
  return true
end

function Game.closeMergeOffer()
  Game.mergeOffer = nil
end

function Game.confirmMerge(mode)
  local offer = Game.mergeOffer
  if not offer then return false, "没有待确认的合成" end
  local consumed, keep = offer.consumed, offer.keep
  Game.mergeOffer = nil
  return Game.tryMerge(consumed, keep, mode)
end

function Game.tryMerge(a, b, mode)
  mode = (mode == "skill") and "skill" or "level"
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能合成" end
  local ok, kind = Units.canMerge(a, b)
  if not ok then
    Game.message = kind or "无法合成"
    Audio.play("error")
    return false, Game.message
  end
  local keep, consumed = Units.pickKeep(a, b, kind)
  local consumedName = Units.displayName(consumed)
  local keepName = Units.displayName(keep)
  local levelBefore = keep.level or 1
  local imprintBefore = keep.imprint and keep.imprint.id
  local _, report = Units.mergeInto(keep, consumed, mode)
  local offered = Game.offerNextGrowth(keep)
  if Game.isOnField(consumed) then
    Battle.removeUnit(consumed)
  else
    Game.removeFromBench(consumed)
  end
  Battle.select(keep)
  local label
  if mode == "skill" then
    label = string.format("技能合并：「%s」被吸收，「%s」留下", consumedName, keepName)
    if report and report.action == "gain" then
      label = string.format("%s，获得刻印「%s」%d 级", label, report.name, report.level or 1)
    elseif report and report.action == "upgrade" then
      label = string.format("%s，刻印「%s」升至 %d 级", label, report.name, report.level or 1)
    elseif report and report.action == "capped" then
      label = string.format("%s，刻印「%s」已满 %d 级", label, report.name, report.level or 5)
    elseif report and report.action == "convert" then
      label = string.format("%s，刻印栏已有「%s」，「%s」折算为 %d 级",
        label, report.kept or "刻印", report.name, report.levels or 1)
    elseif not imprintBefore and (not keep.imprint) then
      label = label .. "，没有新的刻印"
    end
    if (keep.level or 1) == levelBefore then
      label = label .. "。等级不变"
    end
  else
    label = string.format(
      "等级升级：「%s」被吸收，「%s」留下，升至 %d 级。这次不加新刻印",
      consumedName, keepName, keep.level or 1
    )
  end
  if keep.x and consumed.x then
    Game.addFloater("被吸收", consumed.x, (consumed.y or 0) - 24, {1, 0.55, 0.45, 1})
    Game.addFloater("留下", keep.x, (keep.y or 0) - 36, {0.55, 1, 0.55, 1})
  end
  keep.lastImprintReport = report
  Game.message = label
  if not offered then
    Game.banner(label, "ok", 2.6)
  end
  Audio.play("core")
  return true, keep
end

function Game.offerNextGrowth(u)
  if Units.canClassChange(u) or Units.canSecondClass(u) then
    return Game.openClassOffer(u)
  end
  if Units.canAwaken(u) then
    return Game.openAwakenOffer(u)
  end
  return false
end

function Game.openClassOffer(u)
  if Game.mode ~= "recruit" or Battle.running then return false end
  local opts = Units.classOptions(u)
  if not u or #opts == 0 then return false end
  Game.classOffer = {
    unit = u,
    options = opts,
    tier = opts[1].tier or 1,
  }
  Battle.select(u)
  return true
end

function Game.closeClassOffer()
  Game.classOffer = nil
  Game.awakenOffer = nil
end

function Game.tryClassChange(u, classId)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能转职" end
  local c, err = Units.applyClass(u, classId)
  if not c then
    Game.message = err or "无法转职"
    Audio.play("error")
    return false
  end
  Game.classOffer = nil
  Game.awakenOffer = nil
  local tierName = (c.tier == 2) and "二次转职" or "转职"
  Game.message = tierName .. "为「" .. c.name .. "」"
  Game.banner(Game.message, "core", 2.2)
  Audio.play("place")
  -- A merge can jump past both gates. Offer the next choice immediately.
  Game.offerNextGrowth(u)
  return true, c
end

function Game.trySecondClass(u, classId)
  return Game.tryClassChange(u, classId)
end

function Game.openAwakenOffer(u)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能觉醒" end
  local opts = Units.awakenOptions(u)
  if not u or #opts == 0 then
    local _, err = Units.awaken(u, nil)
    Game.message = err or "现在不能觉醒"
    return false, Game.message
  end
  Game.classOffer = nil
  Game.awakenOffer = {
    unit = u,
    options = opts,
    tier = (u.awakenTier or 0) + 1,
  }
  Battle.select(u)
  return true
end

function Game.closeAwakenOffer()
  Game.awakenOffer = nil
end

function Game.pickAwaken(u, boonId)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能觉醒" end
  u = u or (Game.awakenOffer and Game.awakenOffer.unit)
  local tier, err = Units.awaken(u, boonId)
  if not tier then
    Game.message = err or "无法觉醒"
    Audio.play("error")
    return false, Game.message
  end
  Game.awakenOffer = nil
  local pick = u.awakenPicks and u.awakenPicks[tier]
  local names = { "觉醒", "二次觉醒", "三次觉醒" }
  Game.message = "「" .. Units.displayName(u) .. "」完成" .. (names[tier] or "觉醒")
    .. "，选择「" .. ((pick and pick.name) or "") .. "」"
  Game.banner(Game.message, "core", 2.4)
  Audio.play("core")
  return true, tier
end

function Game.tryAwaken(u, boonId)
  if boonId then
    return Game.pickAwaken(u, boonId)
  end
  return Game.openAwakenOffer(u)
end

function Game.tryUnplace(u)
  if Game.mode ~= "recruit" or Battle.running then return false end
  if not Game.isOnField(u) then return false end
  local rec = Battle.unplace(u)
  if rec then
    Game.bench[#Game.bench + 1] = rec
    if Battle.selected == rec then Battle.clearSelect() end
    Game.message = "已撤下「" .. Units.displayName(rec) .. "」，退回招募列表"
    return true
  end
  return false
end

function Game.tryPlaceAt(x, y)
  if Game.mode ~= "recruit" then return false end
  if Game.phase == "spinning" then return false end
  if Game.phase == "celebrating" then Game.endCelebrate() end
  local sel = Battle.selected
  if not sel then return false end
  if Game.isOnField(sel) then
    local ok, err = Battle.moveUnit(sel, x, y)
    if not ok then
      Game.message = err or "无法移动"
      Audio.play("error")
    end
    return ok
  end
  if not Battle.canPlace() then
    Game.message = "阵地已满（最多 " .. T.fieldCap .. " 人），请先合成或撤下单位"
    Audio.play("error")
    return false
  end
  Game.removeFromBench(sel)
  local ok, err = Battle.placeAt(sel, x, y)
  if ok then
    Game.message = "已布置「" .. Units.displayName(sel) .. "」"
    -- Keep it selected if more of the same remain? Deselect if it was unique.
    local still = false
    for _, b in ipairs(Game.bench) do
      if Units.stackKey(b) == Units.stackKey(sel) then still = true break end
    end
    if not still then
      -- stay selected on the placed unit so the player can merge / class-change
      Battle.select(sel)
    end
    return true
  else
    -- put it back
    Game.bench[#Game.bench + 1] = sel
    Game.message = err or "无法布置"
    Audio.play("error")
    return false
  end
end

local function grantPityCore()
  local pool = {}
  for _, id in ipairs(Game.CORE_ORDER) do
    if not Game.cores[id] then pool[#pool + 1] = id end
  end
  if #pool == 0 then
    Game.gold = Game.gold + 150
    Game.banner("保底：已拥有全部核心，获得 150 金币", "gold", 2.6)
    Game.addFloater("+150 金币", T.goldAnchor.x + 50, T.goldAnchor.y + 18, {1, 0.92, 0.45, 1})
    Audio.play("coin")
    return
  end
  local id = pool[love.math.random(1, #pool)]
  Game.cores[id] = true
  local def = Game.CORE_DEFS[id]
  Game.banner("获得核心：「" .. def.name .. "」", "core", 3.0)
  Audio.play("core")
end

function Game.beginSpin(opts)
  opts = opts or {}
  local ok, reason = Game.canSpin()
  if not ok then
    Game.message = reason or "无法转动"
    Audio.play("error")
    Game.banner(Game.message, "warn", 1.6)
    return false
  end

  local cost = Game.currentCost()
  local usedFree = Game.freeSpins > 0
  Game.gold = Game.gold - cost
  if usedFree then
    Game.freeSpins = Game.freeSpins - 1
  else
    Game.costDiscount = 0
    Game.spinIndex = Game.spinIndex + 1
    local pityStep = (Game.cores.charm and 2 or 1)
    Game.pity = Game.pity - pityStep
    if Game.pity <= 0 then
      Game.pity = Game.pityMax
      Game.pendingCore = true
    end
  end

  local result
  if opts.forcedGrid then
    result = U.deepCopy(opts.forcedGrid)
  else
    result = Game.rollGrid()
  end
  Game.upcomingGrid = result
  Game.phase = "spinning"
  Game.lastWins = {}
  Game.lastPayout = 0
  Game.message = usedFree and "免费转动中…" or "转动中…"
  return true, result, {usedFree = usedFree, cost = cost}
end

function Game.resolveSpin()
  if Game.upcomingGrid then
    Game.grid = Game.upcomingGrid
    Game.upcomingGrid = nil
  end

  if Game.pendingCore then
    Game.pendingCore = nil
    grantPityCore()
  end

  local wins = Game.evaluate(Game.grid)
  Game.lastWins = wins
  local total = 0
  local deployed, skipped = 0, 0
  for _, w in ipairs(wins) do
    total = total + w.payout
    local fresh = Game.recruit(w.symbol, 1)
    for _, u in ipairs(fresh) do
      local placed = Game.deployFresh(u, { overCap = true })
      if placed then
        deployed = deployed + 1
      else
        skipped = skipped + 1
        Game.removeFromBench(u)
      end
    end
  end
  Game.lastPayout = total
  Game.gold = Game.gold + total

  -- Floaters: one total near the gold counter, so winning lines stay visible.
  if total > 0 then
    local fx = T.goldAnchor.x + 50
    local fy = T.goldAnchor.y + 18
    Game.addFloater("+" .. U.formatNum(total) .. " 金币", fx, fy, {1.0, 0.92, 0.40, 1})
  end

  local isBig = (total >= 320) or (#wins >= 3) or (total >= 200 and #wins >= 2)
  for _, w in ipairs(wins) do
    if w.symbol == "joker" or w.symbol == "duelist" then isBig = true end
  end

  if #wins > 0 then
    Game.phase = "celebrating"
    Game.flashT = 0
    if isBig then
      Game.shake = 10
      Audio.play("bigwin")
      Game.banner("大奖！共中 " .. #wins .. " 线，+" .. U.formatNum(total) .. " 金币", "gold", 2.6)
    else
      Game.shake = 4
      Audio.play("win")
      Game.banner("中奖 " .. #wins .. " 线，+" .. U.formatNum(total) .. " 金币", "ok", 2.0)
    end
    if Game.cores.goldtooth and not Game.goldtoothUsedThisWave then
      Game.goldtoothUsedThisWave = true
      Game.freeSpins = Game.freeSpins + 1
      Game.banner("金牙：获得一次免费转动", "core", 2.6)
    end
    if skipped > 0 then
      Game.banner("阵地已满（最多 " .. T.fieldCap .. " 人），有 " .. skipped .. " 名士兵没有上场", "warn", 2.4)
    end
    if deployed > 0 then
      Game.message = "新兵已出现在战场上。共获得 " .. U.formatNum(total) .. " 金币"
    else
      Game.message = "共获得 " .. U.formatNum(total) .. " 金币"
    end
  else
    Game.phase = "idle"
    if Game.cores.clock then
      Game.applyClockDiscount()
      Game.banner("倒转时钟：下次消耗减半", "info", 1.8)
    end
    if Game.spinIndex >= Game.maxSpins then
      Game.message = "本波转动已用完。可以调整站位，或直接迎战"
    else
      Game.message = "未中奖"
    end
  end

  return wins, total, isBig
end

function Game.endCelebrate()
  if Game.phase == "celebrating" then
    Game.phase = "idle"
    if Game.spinIndex >= Game.maxSpins and Game.freeSpins <= 0 then
      Game.message = "本波转动已用完。可以调整站位，或直接迎战"
    elseif Game.freeSpins > 0 then
      Game.message = "可进行一次免费转动"
    else
      Game.message = "可以继续转动，或拖动场上的士兵调整站位"
    end
  end
end

function Game.tryPlace(col, row)
  -- Legacy grid entry point kept only so older helpers fail safely.
  return false
end

function Game.startFight()
  local ok, reason = Game.canFight()
  if not ok then
    Game.message = reason or "无法迎战"
    Audio.play("error")
    Game.banner(Game.message, "warn", 1.6)
    return false
  end
  if Game.phase == "celebrating" then Game.endCelebrate() end
  Battle.clearSelect()
  Game.classOffer = nil
  Game.awakenOffer = nil
  Game.mode = "battle"
  Battle.start(Game.wave)
  Game.message = "守塔中…"
  local tag = Stage.tag(Game.wave)
  local banner = Stage.title(Game.wave)
  if tag == "精英" then
    banner = banner .. "：精英头目来袭"
  elseif tag == "首领" then
    banner = banner .. "：首领来袭"
  else
    banner = banner .. "：敌军来袭"
  end
  Game.banner(banner, "warn", 1.8)
  return true
end

function Game.onBattleWin()
  Game.mode = "victory"
  -- Bench units are already at full HP; restore everyone who was on the field,
  -- including those who fell during the wave.
  for _, u in ipairs(Game.bench) do
    Units.applyStats(u, { fill = true })
  end
  Battle.restoreAfterBattle()
  local reward = Game.battleReward()
  Game.gold = Game.gold + reward
  Game.lastBattleReward = reward
  Game.addFloater("+" .. U.formatNum(reward) .. " 金币", T.goldAnchor.x + 50, T.goldAnchor.y + 18, {0.55, 0.95, 0.70, 1})
  Game.banners = {}
  Game.banner("全体士兵已回满血，倒下的也已复活", "ok", 2.6)
  Game.message = "防守成功。全体士兵已回满血，倒下的也已复活。点击「下一波」继续招募"
end

function Game.onBattleLose()
  Game.mode = "defeat"
  Game.banners = {}
  Game.message = "基地被攻破"
end

function Game.restartRun()
  Game.reset()
  Game.banner("新的一局开始", "ok", 1.8)
  return true
end

function Game.rollCoreOptions(n)
  n = n or 3
  local pool = {}
  for _, id in ipairs(Game.CORE_ORDER) do
    if not Game.cores[id] then pool[#pool + 1] = id end
  end
  for i = #pool, 2, -1 do
    local j = love.math.random(1, i)
    pool[i], pool[j] = pool[j], pool[i]
  end
  local out = {}
  for i = 1, math.min(n, #pool) do
    out[#out + 1] = pool[i]
  end
  while #out < n do
    out[#out + 1] = Game.GOLD_BAG.id
  end
  return out
end

function Game.beginCoreOffer(forced)
  local options = forced or Game.rollCoreOptions(3)
  if not options or #options == 0 then return false end
  Game.coreOffer = options
  Game.classOffer = nil
  Game.awakenOffer = nil
  Game.mode = "corepick"
  Game.message = "选一个核心。它会改变转盘或金币。"
  Game.banner(Stage.title(Game.wave - 1) .. " 结束，请选择核心", "core", 2.4)
  return true
end

function Game.coreDef(id)
  if id == Game.GOLD_BAG.id then return Game.GOLD_BAG end
  return Game.CORE_DEFS[id]
end

function Game.pickCore(id)
  if Game.mode ~= "corepick" then return false end
  local offered = false
  for _, cid in ipairs(Game.coreOffer or {}) do
    if cid == id then offered = true break end
  end
  if not offered then return false end
  if id == Game.GOLD_BAG.id then
    local gold = Game.GOLD_BAG.gold or 250
    Game.gold = Game.gold + gold
    Game.addFloater("+" .. gold .. " 金币", T.goldAnchor.x + 50, T.goldAnchor.y + 18, {1, 0.92, 0.45, 1})
    Game.banner("一袋金币：获得 " .. gold .. " 金币", "gold", 2.2)
    Audio.play("coin")
  else
    local def = Game.CORE_DEFS[id]
    if not def or Game.cores[id] then return false end
    Game.cores[id] = true
    if id == "extras" then
      Game.maxSpins = MAX_SPINS + 2
    end
    if id == "stipend" then
      Game.gold = Game.gold + STIPEND_NOW
      Game.addFloater("+" .. STIPEND_NOW .. " 金币", T.goldAnchor.x + 50, T.goldAnchor.y + 18, {1, 0.92, 0.45, 1})
    end
    Game.banner("获得核心：「" .. def.name .. "」", "core", 2.6)
    Audio.play("core")
  end
  Game.coreOffer = nil
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.message = Stage.title(Game.wave) .. "：可继续转动或直接迎战"
  return true
end

function Game.nextWave()
  if not Game.canNextWave() then return false end
  local finished = Game.wave
  Game.wave = Game.wave + 1
  Game.spinIndex = 0
  Game.costDiscount = 0
  Game.goldtoothUsedThisWave = false
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.lastWins = {}
  Game.lastPayout = 0
  Game.classOffer = nil
  Game.awakenOffer = nil
  Battle.restoreAfterBattle()
  Battle.prepare(Game.wave)
  if Game.cores.stipend then
    Game.gold = Game.gold + STIPEND_WAVE
    Game.addFloater("+" .. STIPEND_WAVE .. " 金币", T.goldAnchor.x + 50, T.goldAnchor.y + 18, {0.55, 0.95, 0.70, 1})
  end
  Audio.play("wave")
  if Stage.coreWave(finished) then
    Game.beginCoreOffer()
    return true
  end
  Game.banner(Stage.title(Game.wave) .. " 招募开始", "ok", 2.0)
  Game.message = Stage.title(Game.wave) .. "：可继续转动或直接迎战"
  return true
end

function Game.update(dt)
  Game.time = Game.time + dt
  if Game.shake > 0 then
    Game.shake = math.max(0, Game.shake - dt * 18)
  end
  if Game.mode == "battle" then
    Battle.update(dt)
    if Battle.outcome == "win" and Game.mode == "battle" then
      Game.onBattleWin()
    elseif Battle.outcome == "lose" and Game.mode == "battle" then
      Game.onBattleLose()
    end
  end
  if Game.phase == "celebrating" then
    Game.flashT = Game.flashT + dt
    -- Auto return to idle after the highlight has been visible for a bit.
    if Game.flashT > 1.65 then
      Game.endCelebrate()
    end
  end

  for i = #Game.floaters, 1, -1 do
    local f = Game.floaters[i]
    f.age = f.age + dt
    f.y = f.y + f.vy * dt
    f.vy = f.vy + 28 * dt
    if f.age >= f.life then
      table.remove(Game.floaters, i)
    end
  end

  for i = #Game.banners, 1, -1 do
    local b = Game.banners[i]
    b.age = b.age + dt
    if b.age >= b.life then
      table.remove(Game.banners, i)
    end
  end
end

function Game.flashAmount()
  if Game.phase ~= "celebrating" and not Game.freezeFlash then return 0 end
  if Game.freezeFlash then return 1 end
  -- Pulse between 0.45 and 1.0
  return 0.55 + 0.45 * (0.5 + 0.5 * math.sin(Game.flashT * 8.5))
end

function Game.cellHighlighted(col, row)
  if Game.flashAmount() <= 0 then return 0 end
  for _, w in ipairs(Game.lastWins) do
    for _, cell in ipairs(w.cells) do
      if cell[1] == col and cell[2] == row then
        return Game.flashAmount()
      end
    end
  end
  return 0
end

return Game
