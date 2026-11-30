local Symbols = require "src.symbols"
local Audio = require "src.audio"
local T = require "src.theme"
local U = require "src.utils"
local Battle = require "src.battle"
local Units = require "src.units"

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

Game.CORE_DEFS = {
  goldtooth = {
    id = "goldtooth",
    name = "金牙",
    desc = "本波第一次中奖，获得一次免费转动。",
  },
  clock = {
    id = "clock",
    name = "倒转时钟",
    desc = "未中奖时，下次消耗减少 25 金币。",
  },
}

local START_GOLD = 1000
local BASE_COST = 50
local COST_STEP = 50
local MAX_SPINS = 6
local PITY_MAX = 8
local CLOCK_DISCOUNT = 25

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
  Game.mode = "recruit" -- recruit | battle | victory | defeat
  Game.lastBattleReward = 0
  Game.message = "转动招募单位，在左侧布置区自由放置后迎战"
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
  if Battle.boardCount() <= 0 then return false, "请先把单位布置到左侧布置区" end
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
        payout = def.payout,
      }
    end
  end
  return wins
end

function Game.rollGrid()
  local g = {}
  for r = 1, 3 do
    g[r] = {}
    for c = 1, 3 do
      g[r][c] = Symbols.randomId()
    end
  end
  return g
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

function Game.tryMerge(a, b)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能合成" end
  local ok, kind = Units.canMerge(a, b)
  if not ok then
    Game.message = kind or "无法合成"
    Audio.play("error")
    return false, Game.message
  end
  local keep, consumed = Units.pickKeep(a, b, kind)
  -- Keep a unit that is already on the field, except when a joker is being
  -- fed into another class: the other class must remain.
  if kind ~= "absorb_joker" then
    if Game.isOnField(a) and not Game.isOnField(b) then
      keep, consumed = a, b
    elseif Game.isOnField(b) and not Game.isOnField(a) then
      keep, consumed = b, a
    end
  end
  Units.mergeInto(keep, consumed, kind)
  if Game.isOnField(consumed) then
    Battle.removeUnit(consumed)
  else
    Game.removeFromBench(consumed)
  end
  if Battle.selected == consumed then
    Battle.select(keep)
  end
  local label = string.format(
    "合成成功：「%s」升至 %d 级",
    Units.displayName(keep),
    keep.level or 1
  )
  Game.message = label
  Game.banner(label, "ok", 2.0)
  Audio.play("core")
  return true, keep
end

function Game.tryClassChange(u)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能转职" end
  local c, err = Units.classChange(u)
  if not c then
    Game.message = err or "无法转职"
    Audio.play("error")
    return false
  end
  Game.message = "已转职为「" .. c.name .. "」"
  Game.banner(Game.message, "core", 2.2)
  Audio.play("place")
  return true, c
end

function Game.trySecondClass(u)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能转职" end
  local c, err = Units.secondClass(u)
  if not c then
    Game.message = err or "无法二次转职"
    Audio.play("error")
    return false
  end
  Game.message = "「" .. c.name .. "」已二次转职，技能得到强化"
  Game.banner(Game.message, "core", 2.2)
  Audio.play("place")
  return true, c
end

function Game.tryAwaken(u)
  if Game.mode ~= "recruit" or Battle.running then return false, "现在不能觉醒" end
  local tier, err = Units.awaken(u)
  if not tier then
    Game.message = err or "无法觉醒"
    Audio.play("error")
    return false
  end
  local names = { "觉醒", "二次觉醒", "三次觉醒" }
  Game.message = "「" .. Units.displayName(u) .. "」完成" .. (names[tier] or "觉醒")
  Game.banner(Game.message, "core", 2.2)
  Audio.play("core")
  return true, tier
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
  if not Game.cores.goldtooth then pool[#pool + 1] = "goldtooth" end
  if not Game.cores.clock then pool[#pool + 1] = "clock" end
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
    Game.pity = Game.pity - 1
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
  for _, w in ipairs(wins) do
    total = total + w.payout
    Game.recruit(w.symbol, 1)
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
    Game.message = "共获得 " .. U.formatNum(total) .. " 金币"
  else
    Game.phase = "idle"
    if Game.cores.clock then
      Game.costDiscount = CLOCK_DISCOUNT
      Game.banner("倒转时钟：下次消耗减少 25", "info", 1.8)
    end
    if Game.spinIndex >= Game.maxSpins then
      Game.message = "本波转动已用完，请在布置区放置单位并迎战"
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
      Game.message = "本波转动已用完，请在布置区放置单位并迎战"
    elseif Game.freeSpins > 0 then
      Game.message = "可进行一次免费转动"
    else
      Game.message = "继续转动，或把单位放到布置区后迎战"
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
  Game.mode = "battle"
  Battle.start(Game.wave)
  Game.message = "守塔中…"
  Game.banner("第 " .. Game.wave .. " 波敌军来袭！", "warn", 1.8)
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

function Game.nextWave()
  if not Game.canNextWave() then return false end
  Game.wave = Game.wave + 1
  Game.spinIndex = 0
  Game.costDiscount = 0
  Game.goldtoothUsedThisWave = false
  Game.mode = "recruit"
  Game.phase = "idle"
  Game.lastWins = {}
  Game.lastPayout = 0
  Battle.restoreAfterBattle()
  Battle.prepare(Game.wave)
  Game.banner("第 " .. Game.wave .. " 波招募开始", "ok", 2.0)
  Game.message = "第 " .. Game.wave .. " 波：可继续转动或直接迎战"
  Audio.play("wave")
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
