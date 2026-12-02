local T = require "src.theme"
local U = require "src.utils"
local Symbols = require "src.symbols"
local Audio = require "src.audio"
local Fonts = require "src.fonts"
local Sprites = require "src.sprites"
local Units = require "src.units"
local Stage = require "src.stage"
local Imprints = require "src.imprints"
local Pvfx = require "src.pvfx"
local Rarity = require "src.rarity"

local Battle = {}

local BASE_MAX = 7
local ENGAGE = 50
local HIT_SOUND_GAP = 0.10
local ASSIGN_GAP = 0.16
local SEPARATION = 28

local function now()
  return Battle.time or 0
end

function Battle.wavePlan(wave)
  wave = wave or 1
  local stage = Stage.number(wave)
  local sw = Stage.wave(wave)
  local kind = Stage.kind(wave)
  -- Each leaking enemy always costs 1 of the 7 base lives, regardless of kind or wave.
  local scale = 1 + (stage - 1) * 0.60
  local creepHp = math.max(16, math.floor((28 + sw * 7) * scale))
  local creepAtk = math.max(4, math.floor((6 + sw * 1.15) * scale))
  local creepSpd = 50 + sw * 2.0 + (stage - 1) * 4

  local function creep(i, n)
    local ekind, name, mulHp, mulSp, mulAtk, color = "creep", "小兵", 1, 1, 1, {0.72, 0.28, 0.26}
    if sw >= 3 and (i == 2 or i == n) then
      ekind, name, mulHp, mulSp, mulAtk, color = "runner", "突袭者", 0.7, 1.55, 0.85, {0.92, 0.72, 0.22}
    end
    if (sw >= 5 or stage >= 2) and i == math.ceil(n * 0.5) then
      ekind, name, mulHp, mulSp, mulAtk, color = "brute", "重甲兵", 2.3, 0.62, 1.4, {0.42, 0.22, 0.55}
    end
    if sw >= 8 and n > 2 and i == n - 1 then
      ekind, name, mulHp, mulSp, mulAtk, color = "brute", "重甲兵", 2.5, 0.6, 1.5, {0.42, 0.22, 0.55}
    end
    return {
      kind = ekind,
      sprite = ekind,
      name = name,
      hp = math.max(16, math.floor(creepHp * mulHp)),
      atk = math.max(4, math.floor(creepAtk * mulAtk)),
      speed = creepSpd * mulSp,
      period = (ekind == "runner" and 0.8) or (ekind == "brute" and 1.35) or 1.05,
      color = color,
      leak = 1,
      slot = ((i - 1) % 5) + 1,
    }
  end

  local plan = {
    count = 0, list = {}, leak = 1,
    kind = kind, stage = stage, stageWave = sw,
  }
  if kind == "mini" or kind == "boss" then
    local escorts = (kind == "mini") and 4 or 3
    for i = 1, escorts do
      local e = creep(i, escorts)
      e.hp = math.max(16, math.floor(e.hp * 0.85))
      plan.list[#plan.list + 1] = e
    end
    local boss
    if kind == "mini" then
      boss = {
        kind = "miniboss", sprite = "miniboss", name = "先锋头目",
        hp = math.floor(creepHp * (11 + stage * 2)),
        atk = math.max(8, math.floor(creepAtk * 2.1)),
        speed = 34 + stage * 2,
        period = 1.20,
        color = {0.85, 0.25, 0.20},
        leak = 1, slot = 3,
        rank = "mini", splash = 70, scale = 1,
      }
    else
      boss = {
        kind = "boss", sprite = "boss", name = "攻城魔王",
        hp = math.floor(creepHp * (26 + stage * 5)),
        atk = math.max(12, math.floor(creepAtk * 2.8)),
        speed = 26 + stage * 1.5,
        period = 1.45,
        color = {0.70, 0.20, 0.15},
        leak = 1, slot = 3,
        rank = "boss", splash = 96, scale = 1,
      }
    end
    table.insert(plan.list, 2, boss)
  else
    local n = math.min(12, 4 + math.floor((sw - 1) * 0.85) + (stage - 1))
    for i = 1, n do
      plan.list[#plan.list + 1] = creep(i, n)
    end
  end
  plan.count = #plan.list
  return plan
end

local function resetCombatState()
  Battle.enemies = {}
  Battle.projectiles = {}
  Battle.fx = {}
  Battle.queue = {}
  Battle.spawned = 0
  Battle.spawnTimer = 0
  Battle.running = false
  Battle.outcome = nil
  Battle.lastHitSound = -1
  Battle.intro = 0
  Battle.assignTimer = 0
end

function Battle.resetRun()
  Battle.time = 0
  Battle.nextId = 1
  Battle.selected = nil
  Battle.baseMax = BASE_MAX
  Battle.baseHp = BASE_MAX
  Battle.units = {}
  resetCombatState()
end

function Battle.fieldCount()
  local n = 0
  for _, u in ipairs(Battle.units) do
    if not u.removed then n = n + 1 end
  end
  return n
end

function Battle.boardCount()
  return Battle.fieldCount()
end

function Battle.livingCount()
  local n = 0
  for _, u in ipairs(Battle.units) do
    if u.alive then n = n + 1 end
  end
  return n
end

function Battle.inDeploy(px, py)
  local d = T.deploy
  return px >= d.x and py >= d.y and px <= d.x + d.w and py <= d.y + d.h
end

function Battle.inArena(px, py)
  local a = T.arena
  return px >= a.x and py >= a.y and px <= a.x + a.w and py <= a.y + a.h
end

function Battle.clampTo(rect, x, y, pad)
  pad = pad or 8
  return U.clamp(x, rect.x + pad, rect.x + rect.w - pad),
         U.clamp(y, rect.y + pad, rect.y + rect.h - pad)
end

function Battle.unitAtPoint(px, py, maxDist)
  maxDist = maxDist or 32
  local best, bestD = nil, 1e9
  for _, u in ipairs(Battle.units) do
    if not u.removed and (u.alive or not Battle.running) then
      local kind = u.sprite or u.symbol
      local def = Sprites.defs and Sprites.defs[kind]
      if def and def.layout == "lm" then
        -- Cover the whole sculpt and the weapon, not only the feet.
        local scale = (u.visualScale or 1) * (def.drawScale or 1)
        local half = math.max(18, (def.hitHalf or 16) * scale)
        local above = ((def.footY or 0) - (def.topY or 0)) * scale + 12
        local dx = math.abs(px - u.x)
        local dy = u.y - py
        if dx <= half and dy >= -12 and dy <= above and dx < bestD then
          best, bestD = u, dx
        end
      else
        local reach = maxDist
        local lifts = { 0, 18 }
        if u.symbol == "cavalry" then
          -- The rider sits above the hoof anchor. Sample the horse and the rider.
          reach = math.max(maxDist, 42)
          lifts = { 0, 20, 44 }
        end
        local d = reach + 1
        for _, lift in ipairs(lifts) do
          d = math.min(d, U.dist(px, py, u.x, u.y - lift))
        end
        if d <= reach and d < bestD then
          best, bestD = u, d
        end
      end
    end
  end
  return best
end

local function tooClose(x, y, ignore)
  for _, u in ipairs(Battle.units) do
    if u ~= ignore and not u.removed then
      if U.dist(x, y, u.x, u.y) < T.unitRadius * 1.6 then
        return u
      end
    end
  end
  return nil
end

local function findOpen(x, y, ignore)
  x, y = Battle.clampTo(T.deploy, x, y, 16)
  if not tooClose(x, y, ignore) then return x, y end
  for r = 16, 64, 8 do
    for a = 0, 7 do
      local ang = a * math.pi / 4
      local nx = x + math.cos(ang) * r
      local ny = y + math.sin(ang) * r
      nx, ny = Battle.clampTo(T.deploy, nx, ny, 16)
      if Battle.inDeploy(nx, ny) and not tooClose(nx, ny, ignore) then
        return nx, ny
      end
    end
  end
  return nil
end

function Battle.select(unit)
  Battle.selected = unit
end

function Battle.clearSelect()
  Battle.selected = nil
end

function Battle.canPlace()
  return Battle.fieldCount() < T.fieldCap and not Battle.running
end

-- `record` is a unit table already populated by Units.applyStats.
function Battle.placeAt(record, x, y, opts)
  opts = opts or {}
  if Battle.running then return false, "战斗中不能调整阵容" end
  if not record or not record.symbol then return false, "无法布置" end
  -- The cap blocks a new spin. A spin that already hit still lands everyone.
  if not opts.overCap and not Battle.canPlace() then return false, "阵地已满" end
  local nx, ny = findOpen(x, y, nil)
  if not nx then return false, "这里太挤了" end
  record.id = record.id or Battle.nextId
  Battle.nextId = math.max(Battle.nextId, (record.id or 0) + 1)
  record.x, record.y = nx, ny
  record.homeX, record.homeY = nx, ny
  record.alive = true
  record.removed = false
  record.flash = 0
  record.attackAnim = 0
  record.hits = record.hits or 0
  record.anim = "idle"
  record.animT = love.math.random() * 0.4
  record.animDone = false
  record.facing = "E"
  record.kbX, record.kbY = 0, 0
  record.dying, record.gone = false, false
  record.pending, record.struck = nil, false
  record.cd = 0.15
  record.target = nil
  record.dash = 0
  Units.applyStats(record, { keepRatio = true })
  Battle.units[#Battle.units + 1] = record
  Audio.play("place")
  return true, record
end

-- Keep standing soldiers far enough apart that their bodies do not stack.
function Battle.roomGap()
  -- Short road: still enough air that bodies do not pile up.
  return 100
end

function Battle.pointClear(x, y, ignore, gap)
  if not Battle.inDeploy(x, y) then return false end
  gap = gap or Battle.roomGap()
  for _, u in ipairs(Battle.units) do
    if u ~= ignore and not u.removed and U.dist(x, y, u.x, u.y) < gap then
      return false
    end
  end
  return true
end

function Battle.findRoom(x, y, ignore, gap)
  gap = gap or Battle.roomGap()
  x, y = Battle.clampTo(T.deploy, x, y, 20)
  if Battle.pointClear(x, y, ignore, gap) then return x, y end
  local bestX, bestY, bestScore
  local d = T.deploy
  for py = d.y + 22, d.y + d.h - 22, 24 do
    for px = d.x + 28, d.x + d.w - 28, 28 do
      if Battle.pointClear(px, py, ignore, gap) then
        local dx, dy = px - x, py - y
        local score = dx * dx + dy * dy * 0.45
        if not bestScore or score < bestScore then
          bestX, bestY, bestScore = px, py, score
        end
      end
    end
  end
  return bestX, bestY
end

-- Preferred standing spots: ranged on the left, melee on the right,
-- a few nearby ground lines so eight soldiers still have air between them.
function Battle.spreadAnchor(u, gap)
  gap = gap or Battle.roomGap()
  local d = T.deploy
  -- Feet stay on the dirt. The rear line is only a short step back, and it
  -- sits between the front soldiers so the two lines do not stack.
  local yFront = d.y + d.h * 0.76
  local yBack = yFront - 46
  local dy = yFront - yBack
  local dxNeed = math.sqrt(math.max(0, gap * gap - dy * dy))
  if dxNeed < 72 then dxNeed = 72 end
  local pitch = dxNeed * 2
  local x0 = d.x + 28
  local x1 = d.x + d.w - 28
  local function rowXs(xStart)
    local xs = {}
    local x = xStart
    while x <= x1 + 0.5 do
      xs[#xs + 1] = x
      x = x + pitch
    end
    return xs
  end
  local front = rowXs(x0 + dxNeed)
  local back = rowXs(x0)
  local spots = {}
  local function append(list, y, fromRight)
    if fromRight then
      for i = #list, 1, -1 do spots[#spots + 1] = { list[i], y } end
    else
      for i = 1, #list do spots[#spots + 1] = { list[i], y } end
    end
  end
  if u and u.melee then
    append(front, yFront, true)
    append(back, yBack, true)
  else
    append(back, yBack, false)
    append(front, yFront, false)
  end
  for _, s in ipairs(spots) do
    local x, y = Battle.clampTo(d, s[1], s[2], 16)
    if Battle.pointClear(x, y, nil, gap) then
      return x, y
    end
  end
  local ax = d.x + d.w * ((u and u.melee) and 0.78 or 0.22)
  return Battle.findRoom(ax, yFront, nil, gap)
end

function Battle.moveUnit(unit, x, y)
  if Battle.running or not unit or unit.removed then return false end
  local nx, ny = Battle.findRoom(x, y, unit, Battle.roomGap())
  if not nx then return false, "这里太挤了" end
  unit.x, unit.y = nx, ny
  unit.homeX, unit.homeY = nx, ny
  Audio.play("place")
  return true
end

function Battle.unplace(unit)
  if Battle.running or not unit then return nil end
  unit.alive = false
  unit.removed = true
  for i = #Battle.units, 1, -1 do
    if Battle.units[i] == unit then
      table.remove(Battle.units, i)
      break
    end
  end
  unit.alive = true
  unit.removed = false
  unit.target = nil
  unit.pending = nil
  Audio.play("click")
  return unit
end

function Battle.removeUnit(unit)
  for i = #Battle.units, 1, -1 do
    if Battle.units[i] == unit then
      table.remove(Battle.units, i)
      break
    end
  end
  if Battle.selected == unit then Battle.selected = nil end
end

function Battle.prepare(wave)
  resetCombatState()
  Battle.plan = Battle.wavePlan(wave)
  Battle.queue = U.deepCopy(Battle.plan.list)
  Battle.spawnTimer = 0.45
  Battle.intro = 0.55
end

-- After a won wave (and whenever returning to prep), every placed soldier
-- is revived and healed to full. Star / class-change / awaken are kept.
function Battle.restoreAfterBattle()
  for _, u in ipairs(Battle.units) do
    if not u.removed then
      Units.applyStats(u, { fill = true })
      u.alive = true
      u.hp = u.maxHp
      u.x, u.y = u.homeX or u.x, u.homeY or u.y
      u.kbX, u.kbY = 0, 0
      u.pending, u.struck, u.dying, u.gone = nil, false, false, false
      u.removed = false
      u.target = nil
      u.dash = 0
      u.flash = 0
      u.attackAnim = 0
      u.cd = 0.15
      u.guardT = 0
      u.imprintArm = nil
      u.riposteArmed = false
      u.hasteStacks = 0
      u.sinceHit = 0
      u.bannerT = 0
      u.skillCd = 0.8
      Sprites.play(u, "idle", true)
      u.facing = "E"
      u.animT = love.math.random() * 0.4
    end
  end
  Battle.enemies = {}
  Battle.projectiles = {}
  Battle.fx = {}
end

-- Old name kept so any leftover caller still heals instead of deleting.
function Battle.pruneDead()
  Battle.restoreAfterBattle()
end

function Battle.start(wave)
  Battle.prepare(wave)
  Battle.running = true
  Battle.outcome = nil
  Battle.assignTimer = 0.05
  for _, u in ipairs(Battle.units) do
    if u.alive then
      u.cd = 0.2 + love.math.random() * 0.15
      u.flash = 0
      u.attackAnim = 0
      u.x, u.y = u.homeX, u.homeY
      u.kbX, u.kbY = 0, 0
      u.dying, u.gone = false, false
      u.pending, u.struck = nil, false
      u.target = nil
      u.dash = 0
      u.guardT = 0
      u.imprintArm = nil
      u.riposteArmed = false
      u.hasteStacks = 0
      u.sinceHit = 0
      u.bannerT = 0
      u.skillCd = 0.6 + love.math.random() * 0.4
      Units.applyStats(u, { keepRatio = true })
      Sprites.play(u, "idle", true)
      u.animT = love.math.random() * 0.5
      u.facing = "E"
    end
  end
end

local function playHit(kind)
  if now() - Battle.lastHitSound < HIT_SOUND_GAP then return end
  Battle.lastHitSound = now()
  if kind == "base" then
    Audio.play("base")
  else
    Audio.play("hit", 0.92 + love.math.random() * 0.16)
  end
end

local function addFx(kind, x, y, color, text, extra)
  local fx = {
    kind = kind, x = x, y = y,
    color = color or {1, 1, 1, 1},
    text = text,
    age = 0,
    life = (kind == "dmg" and 0.55) or (kind == "skill" and 0.9) or (kind == "wave" and 0.28) or (kind == "ring" and 0.35) or (kind == "spark" and 0.28) or 0.28,
  }
  if extra then
    for k, v in pairs(extra) do fx[k] = v end
  end
  Battle.fx[#Battle.fx + 1] = fx
end

local function spellFx(x, y, spec, primary)
  if not spec then return end
  local sheet = primary or spec.sheet or spec.impact or spec.cast
  if not sheet then return end
  addFx("spell", x, y, nil, nil, {
    spell = sheet,
    sheet = sheet,
    layers = spec.layers,
    scale = spec.scale or 1,
    life = Pvfx.span(spec),
  })
end

local function partLife(unit, part, delay)
  local life = part.life
  local base
  if life == "dur" then
    local a = unit and unit.active
    base = (a and (a.dur or a.guard)) or Pvfx.duration(part.sheet)
  elseif type(life) == "number" then
    base = life
  else
    base = Pvfx.duration(part.sheet)
  end
  return (delay or 0) + base
end

local function anchorOf(body, target, part)
  local sheet = part.sheet
  local scale = part.scale or 1
  local clip = Pvfx.clips[sheet]
  local anchor = part.anchor or "feet"
  local x, y = body.x, body.y
  if anchor == "target" then
    local t = target or body
    x, y = t.x, t.y - 12
  elseif anchor == "body" then
    y = body.y - 18
  elseif anchor == "head" then
    y = body.y - 36
  elseif anchor == "shock" then
    local px = clip and clip.px or 0
    x = body.x + px * scale
    y = body.y - 14
  elseif anchor == "shock-end" then
    local length = (body.active and body.active.length) or 120
    x = body.x + length * 0.72
    y = body.y - 12
  end
  return x, y
end

local function paintPart(unit, body, target, part, tag)
  local repeats = part.repeats or 1
  local gap = part.gap or 0.14
  for i = 1, repeats do
    local delay = (part.delay or 0) + (i - 1) * (repeats > 1 and gap or 0)
    local x, y = anchorOf(body, target, part)
    local rot = 0
    if part.aim then
      local aim = target or body
      rot = math.atan2((aim.y or body.y) - body.y, (aim.x or body.x) - body.x) + (part.rotOff or 0)
    end
    addFx("spell", x, y, nil, nil, {
      spell = part.sheet,
      sheet = part.sheet,
      scale = part.scale or 1,
      rot = rot,
      delay = delay,
      life = partLife(unit, part, delay),
      tag = tag or "skill",
    })
  end
end

local function paintParts(unit, target, parts, tag, mendAlly)
  if not parts then return end
  for _, part in ipairs(parts) do
    local who = part.who or "self"
    if who == "allies" then
      local radius = (unit.active and unit.active.radius) or 160
      for _, ally in ipairs(Battle.units) do
        if ally.alive and U.dist(ally.x, ally.y, unit.x, unit.y) <= radius then
          paintPart(unit, ally, target, part, tag)
        end
      end
    elseif who == "target" then
      if target then paintPart(unit, target, target, part, tag) end
    elseif who == "mend" then
      paintPart(unit, mendAlly or unit, target, part, tag)
    else
      paintPart(unit, unit, target, part, tag)
    end
  end
end

local function paintBasic(unit, target)
  local spec = Pvfx.basicOf(unit)
  if not spec or not spec.sheet or not target then return end
  paintPart(unit, unit, target, spec, "basic")
  if spec.impact then
    paintPart(unit, target, target, {
      sheet = spec.impact, scale = 1, anchor = "target", who = "self",
    }, "basic")
  end
  if spec.dust then
    paintPart(unit, unit, target, {
      sheet = spec.dust, scale = 1, anchor = "feet",
    }, "basic")
  end
end

local function paintClassSkill(unit, target, mendAlly)
  local sk = unit and unit.classId and Pvfx.skills[unit.classId]
  if not sk then return false end
  paintParts(unit, target, sk.parts, "skill", mendAlly)
  return true
end

local function auraMultiplier(unit)
  local mul = 1
  for _, j in ipairs(Battle.units) do
    if j.alive and j.aura and j ~= unit and (j.auraMul or 0) > 0 then
      local r = j.auraRadius or 120
      if U.dist2(j.x, j.y, unit.x, unit.y) <= r * r then
        mul = mul + (j.auraMul or 0.25)
      end
    end
  end
  return mul
end

local function unitDamage(unit, target)
  local dmg = unit.atk * auraMultiplier(unit)
  if (unit.bannerT or 0) > 0 then
    dmg = dmg * (1 + (unit.bannerMul or 0))
  end
  local every = unit.chargeEvery or 0
  local charged = false
  if every > 0 and ((unit.hits or 0) + 1) % every == 0 then
    dmg = dmg * 1.8
    charged = true
  end
  if target and (unit.pierceMul or 1) > 1 then
    local heavy = (target.maxHp or 0) >= 70 or target.kind == "brute"
      or target.kind == "miniboss" or target.kind == "boss" or target.rank
    if heavy then
      dmg = dmg * unit.pierceMul
    end
  end
  return dmg, charged
end

local function livingEnemies()
  local t = {}
  for _, e in ipairs(Battle.enemies) do
    if e.alive then t[#t + 1] = e end
  end
  return t
end

local function livingUnits()
  local t = {}
  for _, u in ipairs(Battle.units) do
    if u.alive then t[#t + 1] = u end
  end
  return t
end

local function hurtEnemy(e, dmg, src)
  if not e or not e.alive then return end
  e.hp = e.hp - dmg
  e.flash = 0.16
  e.kbX = (e.kbX or 0) + 6
  addFx("dmg", e.x, e.y - 28, {1, 0.85, 0.4, 1}, "-" .. tostring(math.floor(dmg + 0.5)))
  addFx("spark", e.x, e.y - 10, {1, 1, 0.7, 1})
  playHit("enemy")
  if src and (src.lifesteal or 0) > 0 and src.alive then
    local heal = dmg * src.lifesteal
    src.hp = math.min(src.maxHp, src.hp + heal)
    addFx("dmg", src.x, src.y - 40, {0.45, 1, 0.55, 1}, "+" .. tostring(math.floor(heal + 0.5)))
  end
  if src and src.alive and (src.healAlly or 0) > 0 then
    local ally, lowest = nil, 1
    for _, u in ipairs(Battle.units) do
      if u.alive and u ~= src and u.maxHp and u.maxHp > 0 then
        local ratio = u.hp / u.maxHp
        if ratio < lowest and U.dist(src.x, src.y, u.x, u.y) <= 180 then
          ally, lowest = u, ratio
        end
      end
    end
    if ally and lowest < 1 then
      local heal = dmg * src.healAlly
      ally.hp = math.min(ally.maxHp, ally.hp + heal)
      addFx("dmg", ally.x, ally.y - 36, {0.45, 1, 0.55, 1}, "+" .. tostring(math.floor(heal + 0.5)))
    end
  end
  if src and (src.slowTime or 0) > 0 then
    e.slowT = math.max(e.slowT or 0, src.slowTime)
    e.slowMul = src.slowMul or 0.55
  end
  if src and src.imprint and src.imprint.id == "joker" then
    local weak = Imprints.tryWeaken(src.imprint, love.math.random())
    if weak and e.alive then
      e.weakT = math.max(e.weakT or 0, weak.dur)
      e.weakAtk = weak.atk
      e.weakSpd = weak.spd
      addFx("skill", e.x, e.y - 46, {0.75, 0.45, 1, 1}, "削弱")
      paintPart(src, e, e, { sheet = "status/slowed", scale = 1, anchor = "feet", life = 0.8 }, "imprint")
    end
  end
  if e.hp <= 0 then
    e.alive = false
    e.hp = 0
    e.dying = true
    e.pending = nil
    Sprites.play(e, "death", true)
    addFx("burst", e.x, e.y, e.color)
    if src and src.alive and src.imprint and src.imprint.id == "cavalry" then
      src.imprintArm = "cavalry"
      addFx("skill", src.x, src.y - 48, {1, 0.72, 0.28, 1}, "追猎")
    end
  elseif not e.pending then
    Sprites.play(e, "hurt", true)
  end
end

local function guardFactor(unit)
  local best = 1
  for _, j in ipairs(Battle.units) do
    if j.alive and j ~= unit and (j.guardRadius or 0) > 0 then
      local r = j.guardRadius
      if U.dist2(j.x, j.y, unit.x, unit.y) <= r * r then
        local m = j.guardMul or 0.8
        if m < best then best = m end
      end
    end
  end
  return best
end

local function hurtUnit(u, dmg, src)
  if not u or not u.alive then return end
  if (u.guardT or 0) > 0 then
    local raw = dmg
    dmg = dmg * (u.guardBlock or 0.35)
    addFx("skill", u.x, u.y - 52, {0.55, 0.8, 1, 1}, "格挡")
    local guardSheet = "impacts/block-guard"
    if u.classId == "thorn" or u.classId == "briar" then guardSheet = "impacts/parry" end
    if u.classId then
      paintPart(u, u, src, { sheet = guardSheet, scale = 1, anchor = "body", life = 0.5 }, "imprint")
    end
    if src and src.alive and (u.guardReflect or 0) > 0 and not src.reflecting then
      src.reflecting = true
      hurtEnemy(src, raw * u.guardReflect, nil)
      src.reflecting = nil
    end
  end
  if src and src.x and src.x >= (u.x or 0) - 8 then
    dmg = dmg * Imprints.frontFactor(u)
  end
  dmg = dmg * guardFactor(u)
  u.hp = u.hp - dmg
  if dmg > 0 and Imprints.boonValue(u, "riposte") > 0 then
    u.riposteArmed = true
  end
  u.flash = 0.18
  u.kbX = (u.kbX or 0) - 5
  addFx("dmg", u.x, u.y - 36, {1, 0.45, 0.4, 1}, "-" .. tostring(math.floor(dmg + 0.5)))
  addFx("spark", u.x, u.y - 14, {1, 0.8, 0.5, 1})
  playHit("unit")
  if u.hp <= 0 then
    u.hp = 0
    u.alive = false
    u.dying = true
    u.pending = nil
    Sprites.play(u, "death", true)
    addFx("burst", u.x, u.y, u.color)
  elseif not u.pending then
    Sprites.play(u, "hurt", true)
  end
  if src and src.alive and (u.reflect or 0) > 0 and not src.reflecting then
    src.reflecting = true
    hurtEnemy(src, dmg * u.reflect, nil)
    src.reflecting = nil
  end
end

local function spawnYFor(slot)
  local a = T.arena
  local slots = 5
  slot = ((slot or 1) - 1) % slots
  return a.y + 24 + (slot + 0.5) / slots * (a.h - 48)
end

local function spawnOne()
  if #Battle.queue == 0 then return end
  local spec = table.remove(Battle.queue, 1)
  local e = {
    kind = spec.kind,
    name = spec.name,
    slot = spec.slot or 1,
    x = T.spawnX,
    y = spawnYFor(spec.slot),
    hp = spec.hp,
    maxHp = spec.hp,
    atk = spec.atk,
    speed = spec.speed,
    period = spec.period,
    cd = 0.2,
    leak = spec.leak,
    color = spec.color,
    alive = true,
    flash = 0,
    locked = nil,
    bob = love.math.random() * math.pi * 2,
    anim = "walk",
    animT = love.math.random() * 0.3,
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
    range = ENGAGE,
    sprite = spec.sprite or ((spec.kind == "brute" and "brute") or spec.kind),
    visualScale = spec.scale or 1,
    rank = spec.rank,
    splash = spec.splash or 0,
  }
  Battle.enemies[#Battle.enemies + 1] = e
  Battle.spawned = Battle.spawned + 1
end

local function inRange(u, e)
  if not u or not e then return false end
  return U.dist(u.x, u.y, e.x, e.y) <= (u.range or 60) + 4
end

local function assignTargets()
  local enemies = livingEnemies()
  local units = livingUnits()
  for _, u in ipairs(units) do u.target = nil end
  if #enemies == 0 or #units == 0 then return end

  table.sort(enemies, function(a, b)
    if math.abs(a.x - b.x) > 18 then return a.x < b.x end
    return (a.hp or 0) < (b.hp or 0)
  end)

  local assigned = {}
  -- First pass: one interceptor per enemy (spread / peel leaks).
  for _, e in ipairs(enemies) do
    local best, bestScore = nil, 1e12
    for _, u in ipairs(units) do
      if not u.target then
        local d = U.dist(u.x, u.y, e.x, e.y)
        local score = d + math.abs(u.y - e.y) * 0.35
        if u.melee then score = score - 50 end
        -- Ranged that already have this enemy in range are cheap to assign.
        if (not u.melee) and d <= (u.range or 0) then score = score - 80 end
        if score < bestScore then best, bestScore = u, score end
      end
    end
    if best then
      best.target = e
      assigned[e] = (assigned[e] or 0) + 1
    end
  end

  -- Second pass: leftover units focus-fire the top threat, peeling if a second
  -- enemy is leaking with fewer attackers.
  for _, u in ipairs(units) do
    if not u.target then
      local focus = enemies[1]
      if #enemies >= 2 then
        local e1, e2 = enemies[1], enemies[2]
        local n1, n2 = assigned[e1] or 0, assigned[e2] or 0
        if (e2.x < e1.x - 16 and n2 < n1) or (n1 >= 3 and n2 == 0) then
          focus = e2
        end
      end
      if not u.melee then
        for _, e in ipairs(enemies) do
          if inRange(u, e) then
            focus = e
            break
          end
        end
      end
      u.target = focus
      if focus then assigned[focus] = (assigned[focus] or 0) + 1 end
    end
  end
end

local function meleeFrontX()
  local best = nil
  for _, u in ipairs(Battle.units) do
    if u.alive and u.melee then
      if (not best) or u.x > best then best = u.x end
    end
  end
  return best
end

local function spawnProjectile(unit, target, dmg, extra)
  local muzzleX, muzzleY = 16, -22
  if unit.symbol == "mage" then muzzleY = -26 end
  if unit.symbol == "joker" then muzzleY = -20 end
  local dir = (target.x >= unit.x) and 1 or -1
  local proj = {
    x = unit.x + muzzleX * dir,
    y = unit.y + muzzleY,
    target = target,
    speed = (unit.symbol == "mage") and 320 or 460,
    damage = dmg,
    aoe = unit.aoe or 0,
    color = unit.color,
    symbol = unit.symbol,
    src = unit,
    style = (unit.symbol == "mage") and "orb" or nil,
    slowMul = unit.slowMul,
    slowTime = unit.slowTime,
    alive = true,
    age = 0,
  }
  if extra then
    if extra.splashR then proj.imprintSplashR = extra.splashR end
    if extra.splashRatio then proj.imprintSplashRatio = extra.splashRatio end
    if extra.slowMul then proj.slowMul = extra.slowMul end
    if extra.slowTime then proj.slowTime = extra.slowTime end
    if extra.aoe then proj.aoe = extra.aoe end
    if extra.style then proj.style = extra.style end
    if extra.delay then proj.delay = extra.delay end
  end
  if unit.symbol == "mage" then
    local spec = Pvfx.mage.basic
    if proj.style == "frostlance" then spec = Pvfx.mage.lance
    elseif proj.style == "cinder" then spec = Pvfx.mage.cinder end
    proj.sheet = spec.flight
    proj.vfxScale = spec.scale or 1
  elseif unit.symbol == "bow" then
    local spec = Pvfx.basics.bow
    if proj.style == "holylance" then spec = Pvfx.shots.lance end
    proj.sheet = spec.flight
    proj.impactSheet = spec.impact
    proj.vfxScale = spec.scale or 1
    if extra and extra.oy then proj.y = proj.y + extra.oy end
  elseif unit.symbol == "joker" then
    local spec = Pvfx.basics.joker
    proj.sheet = spec.flight
    proj.impactSheet = spec.impact
    proj.vfxScale = spec.scale or 1
  end
  Battle.projectiles[#Battle.projectiles + 1] = proj
end

local extraMeleeHits

local function deliverStrike(unit)
  local p = unit.pending
  if not p then return end
  unit.pending = nil
  unit.struck = true
  local target, dmg, charged = p.target, p.dmg, p.charged
  if unit.melee then
    if charged then
      unit.dash = 0.12
    end
    if target and target.alive then
      -- Short lunge toward the target.
      local nx, ny, d = U.norm(target.x - unit.x, target.y - unit.y)
      if d > 4 then
        unit.x = unit.x + nx * (charged and 16 or 8)
        unit.y = unit.y + ny * (charged and 6 or 3)
      end
      hurtEnemy(target, dmg, unit)
      extraMeleeHits(unit, target, dmg)
      paintBasic(unit, target)
    end
    if (unit.aoe or 0) > 0 or ((unit.slamEvery or 0) > 0 and (unit.hits or 0) % unit.slamEvery == 0) then
      local radius = unit.aoe or 0
      if (unit.slamEvery or 0) > 0 and (unit.hits or 0) % unit.slamEvery == 0 then
        radius = math.max(radius, 52)
      end
      if radius > 0 and target then
        for _, e in ipairs(Battle.enemies) do
          if e.alive and e ~= target then
            if U.dist2(e.x, e.y, target.x, target.y) <= radius * radius then
              hurtEnemy(e, dmg * 0.55, unit)
            end
          end
        end
      end
    end
  else
    if unit.symbol == "mage" then
      local dir = (target and target.x and target.x < unit.x) and -1 or 1
      local castId = Pvfx.mage.basic.cast
      addFx("spell", unit.x + 8 * dir, unit.y - 18, nil, nil, {
        spell = "cast",
        sheet = castId,
        scale = 1,
        life = Pvfx.duration(castId),
      })
    end
    if target and target.alive then
      spawnProjectile(unit, target, dmg)
    end
    local extra = math.max(0, (unit.multiShot or 1) - 1)
    if extra > 0 then
      local used = { [target] = true }
      for _ = 1, extra do
        local second, secondD = nil, 1e12
        for _, e in ipairs(Battle.enemies) do
          if e.alive and not used[e] and inRange(unit, e) then
            local d = U.dist(unit.x, unit.y, e.x, e.y)
            if d < secondD then second, secondD = e, d end
          end
        end
        if second then
          used[second] = true
          spawnProjectile(unit, second, dmg * 0.85)
        elseif target and target.alive then
          spawnProjectile(unit, target, dmg * 0.55)
        end
      end
    end
  end
  local notes = p.notes
  if notes then
    if notes.consumed then
      addFx("skill", unit.x, unit.y - 58, {1, 0.86, 0.35, 1}, notes.consumed)
      if notes.consumed == "固壁" and target then
        paintPart(unit, target, target, { sheet = "impacts/block-guard", scale = 1, anchor = "target" }, "imprint")
      elseif notes.consumed == "追猎" and target then
        paintPart(unit, target, target, { sheet = "impacts/crit-hit", scale = 1, anchor = "target" }, "imprint")
      end
    end
    if notes.riposte then
      addFx("skill", unit.x, unit.y - 74, {1, 0.55, 0.32, 1}, "还击")
    end
    if notes.huntProc then
      addFx("skill", (target and target.x) or unit.x, ((target and target.y) or unit.y) - 30, {1, 0.35, 0.3, 1}, "猎血")
    end
    local function otherEnemy()
      local best, bestD = nil, 1e12
      for _, e in ipairs(Battle.enemies) do
        if e.alive and e ~= target and inRange(unit, e) then
          local d = U.dist(unit.x, unit.y, e.x, e.y)
          if d < bestD then best, bestD = e, d end
        end
      end
      return best
    end
    if notes.spear then
      local e = otherEnemy()
      local ratio = notes.spearRatio or 0.55
      if unit.melee then
        if e then hurtEnemy(e, dmg * ratio, unit)
        elseif target and target.alive then hurtEnemy(target, dmg * ratio, unit) end
      elseif e then
        spawnProjectile(unit, e, dmg * ratio)
      elseif target and target.alive then
        spawnProjectile(unit, target, dmg * ratio)
      end
      addFx("skill", unit.x, unit.y - 40, {1, 0.62, 0.25, 1}, "贯刺")
      local mark = e or target
      if mark then
        paintPart(unit, mark, mark, { sheet = "impacts/punch-hit", scale = 1, anchor = "target" }, "imprint")
      end
    end
    if notes.bow then
      local e = otherEnemy() or (target and target.alive and target or nil)
      local ratio = notes.bowRatio or 0.75
      if e then
        if unit.melee then hurtEnemy(e, dmg * ratio, unit) else spawnProjectile(unit, e, dmg * ratio) end
      end
      addFx("skill", unit.x, unit.y - 40, {0.55, 0.95, 0.45, 1}, "连珠")
      paintPart(unit, unit, target, { sheet = "status/haste", scale = 1, anchor = "feet", life = 0.55 }, "imprint")
    end
    if (notes.cleave or 0) > 0 then
      local e = otherEnemy()
      if e then
        local hit = dmg * notes.cleave
        if unit.melee then hurtEnemy(e, hit, unit) else spawnProjectile(unit, e, hit) end
        addFx("skill", e.x, e.y - 24, {0.95, 0.85, 0.4, 1}, "余波")
      end
    end
    if not unit.melee and target and (notes.splashR or 0) > 0 then
      local list = Battle.projectiles
      local last = list[#list]
      if last and last.src == unit and last.target == target then
        last.imprintSplashR = notes.splashR
        last.imprintSplashRatio = notes.splashRatio or 0.3
      end
    elseif unit.melee and target and (notes.splashR or 0) > 0 then
      local r = notes.splashR
      for _, e in ipairs(Battle.enemies) do
        if e.alive and e ~= target and U.dist2(e.x, e.y, target.x, target.y) <= r * r then
          hurtEnemy(e, dmg * (notes.splashRatio or 0.3), unit)
        end
      end
      addFx("ring", target.x, target.y, {0.7, 0.4, 1, 1}, nil, { r = 8, grow = r * 0.4 })
    end
    if notes.armShield then
      unit.imprintArm = "shield"
    end
  end
end

function extraMeleeHits(unit, target, dmg)
  local extra = math.max(0, (unit.multiShot or 1) - 1)
  if extra <= 0 then return end
  local used = { [target] = true }
  for _ = 1, extra do
    local second, secondD = nil, 1e12
    for _, e in ipairs(Battle.enemies) do
      if e.alive and not used[e] and inRange(unit, e) then
        local d = U.dist(unit.x, unit.y, e.x, e.y)
        if d < secondD then second, secondD = e, d end
      end
    end
    if second then
      used[second] = true
      hurtEnemy(second, dmg * 0.75, unit)
    elseif target and target.alive then
      hurtEnemy(target, dmg * 0.55, unit)
    end
  end
end

local function fireOrStrike(unit, target)
  unit.attackAnim = Sprites.animDuration(unit.sprite or unit.symbol, Sprites.attackName(unit.sprite or unit.symbol))
  unit.hits = (unit.hits or 0) + 1
  local notes = Imprints.prepareStrike(unit, love.math.random())
  local dmg, charged = unitDamage(unit, target)
  dmg = dmg * (notes.mul or 1)
  if (notes.hunt or 0) > 0 and target and target.maxHp and target.maxHp > 0
      and (target.hp / target.maxHp) <= 0.45 then
    dmg = dmg * (1 + notes.hunt)
    notes.huntProc = true
  end
  if notes.hasteMax then
    unit.hasteStacks = math.min(notes.hasteMax, (unit.hasteStacks or 0) + 1)
    unit.sinceHit = 0
    paintPart(unit, unit, target, { sheet = "status/haste", scale = 1, anchor = "feet", life = 0.5 }, "imprint")
  end
  unit.basicCount = (unit.basicCount or 0) + 1
  unit.pending = { target = target, dmg = dmg, charged = charged, notes = notes }
  unit.struck = false
  Sprites.play(unit, Sprites.attackName(unit.sprite or unit.symbol), true)
  local face = U.facing8(target.x - unit.x, target.y - unit.y)
  if face then unit.facing = face end
end

local function enemiesIn(x, y, radius)
  local t = {}
  local r2 = radius * radius
  for _, e in ipairs(Battle.enemies) do
    if e.alive and U.dist2(e.x, e.y, x, y) <= r2 then
      t[#t + 1] = e
    end
  end
  return t
end

local function castActive(unit)
  local a = unit and unit.active
  if not a or not unit.alive then return false end
  local target = (unit.target and unit.target.alive and inRange(unit, unit.target)) and unit.target or nil
  if not target then
    local best, bestD = nil, 1e12
    for _, e in ipairs(Battle.enemies) do
      if e.alive and inRange(unit, e) then
        local d = U.dist(unit.x, unit.y, e.x, e.y)
        if d < bestD then best, bestD = e, d end
      end
    end
    target = best
  end
  local kind = a.kind
  local needsTarget = kind == "heavy" or kind == "thrust" or kind == "snipe" or kind == "nova" or kind == "volley" or kind == "shock"
  if needsTarget and not target and kind ~= "shock" and kind ~= "slam" then
    if kind ~= "guard" and kind ~= "shelter" and kind ~= "banner" and kind ~= "mend" then
      return false
    end
  end
  if (kind == "heavy" or kind == "thrust" or kind == "snipe" or kind == "nova" or kind == "volley") and not target then
    return false
  end
  if kind == "shock" then
    local any = false
    for _, e in ipairs(Battle.enemies) do
      if e.alive and e.x >= unit.x - 20 then any = true break end
    end
    if not any then return false end
  end
  if kind == "slam" or kind == "guard" or kind == "shelter" then
    local any = false
    for _, e in ipairs(Battle.enemies) do
      if e.alive then any = true break end
    end
    if not any then return false end
  end

  local power = a.power or 1
  local color = unit.color or {1, 0.85, 0.3, 1}
  addFx("skill", unit.x, unit.y - 64, {1, 0.92, 0.45, 1}, a.name)
  unit.lastSkill = a.name
  if unit.symbol == "mage" then
    Sprites.play(unit, "staff", true)
    local ice = unit.classId == "frost" or unit.classId == "blizzard" or unit.classId == "frostgun"
    local castId = ice and Pvfx.mage.frost.cast or Pvfx.mage.blaze.cast
    local dir = (target and target.x and target.x < unit.x) and -1 or 1
    addFx("spell", unit.x + 8 * dir, unit.y - 18, nil, nil, {
      spell = "cast",
      sheet = castId,
      scale = 1,
      life = Pvfx.duration(castId),
    })
  end

  if kind == "guard" or kind == "shelter" then
    unit.guardT = a.dur or 2.2
    unit.guardBlock = a.block or 0.3
    unit.guardReflect = a.reflect or 0
    if not paintClassSkill(unit, target) then
      addFx("ring", unit.x, unit.y, {0.45, 0.75, 1, 1}, nil, { r = 10, grow = 28 })
    end
    if (a.slam or 0) > 0 then
      for _, e in ipairs(enemiesIn(unit.x, unit.y, a.slam)) do
        hurtEnemy(e, unit.atk * 0.6, unit)
      end
    end
    if kind == "shelter" then
      local radius = a.radius or 120
      for _, ally in ipairs(Battle.units) do
        if ally.alive and U.dist(ally.x, ally.y, unit.x, unit.y) <= radius then
          ally.guardT = math.max(ally.guardT or 0, a.dur or 2.2)
          ally.guardBlock = math.min(ally.guardBlock or 1, a.allyBlock or 0.6)
          ally.guardReflect = ally.guardReflect or 0
        end
      end
    end
    return true
  end

  if kind == "shock" then
    local length = a.length or 150
    local width = a.width or 36
    local dir = 1
    if not paintClassSkill(unit, target) then
      addFx("wave", unit.x, unit.y - 10, color, nil, { len = length, dir = dir, width = width })
    end
    for _, e in ipairs(Battle.enemies) do
      if e.alive and e.x >= unit.x - 12 and e.x <= unit.x + length and math.abs(e.y - unit.y) <= width then
        local dmg = unit.atk * power
        if a.pierce and ((e.maxHp or 0) >= 70 or e.kind == "brute" or e.kind == "boss" or e.kind == "miniboss" or e.rank) then
          dmg = dmg * 1.45
        end
        hurtEnemy(e, dmg, unit)
        e.kbX = (e.kbX or 0) + 18
      end
    end
    unit.dash = 0.1
    return true
  end

  if kind == "slam" then
    local radius = a.radius or 80
    if not paintClassSkill(unit, target) then
      addFx("ring", unit.x, unit.y, {0.85, 0.55, 0.2, 1}, nil, { r = 12, grow = radius * 0.7 })
    end
    for _, e in ipairs(enemiesIn(unit.x, unit.y, radius)) do
      hurtEnemy(e, unit.atk * power, unit)
      e.kbX = (e.kbX or 0) + 10
    end
    return true
  end

  if kind == "heavy" then
    local dmg = unit.atk * power
    if a.bonusHp and target.maxHp and target.maxHp > 0 and (target.hp / target.maxHp) >= (a.bonusHp) then
      dmg = dmg * 1.45
    end
    hurtEnemy(target, dmg, nil)
    if (a.lifesteal or 0) > 0 and unit.alive then
      local heal = dmg * a.lifesteal
      unit.hp = math.min(unit.maxHp, unit.hp + heal)
      addFx("dmg", unit.x, unit.y - 36, {0.45, 1, 0.55, 1}, "+" .. tostring(math.floor(heal + 0.5)))
    end
    if (a.bleed or 0) > 0 and target.alive then
      target.bleedT = 3.2
      target.bleedDps = unit.atk * a.bleed
      target.bleedSrc = unit
      addFx("skill", target.x, target.y - 20, {0.9, 0.2, 0.2, 1}, "流血")
    end
    if (a.guard or 0) > 0 then
      unit.guardT = a.guard
      unit.guardBlock = a.block or 0.5
      unit.guardReflect = unit.reflect or 0
    end
    paintClassSkill(unit, target)
    return true
  end

  if kind == "thrust" then
    local nx, ny, d = U.norm((target.x or unit.x) - unit.x, (target.y or unit.y) - unit.y)
    local dash = a.dash or 14
    if d > 4 then
      unit.x = unit.x + nx * dash
      unit.y = unit.y + ny * math.min(8, dash * 0.35)
    end
    local hits = a.count or 1
    for _ = 1, hits do
      if target.alive then
        hurtEnemy(target, unit.atk * power, unit)
      end
    end
    paintClassSkill(unit, target)
    return true
  end

  if kind == "volley" then
    local count = a.count or 3
    local used = {}
    local shots = 0
    local mageShot = unit.symbol == "mage"
    local function launch(e, ratio)
      if not e then return end
      local extra = nil
      if mageShot then
        extra = { style = "cinder", delay = shots * 0.28 }
      elseif unit.symbol == "bow" then
        local sk = Pvfx.skills[unit.classId]
        extra = { oy = (shots - (count - 1) * 0.5) * 8 }
        if sk and sk.flight == "lance" then extra.style = "holylance" end
      end
      spawnProjectile(unit, e, unit.atk * power * (ratio or 1), extra)
      shots = shots + 1
    end
    launch(target, 1)
    used[target] = true
    while shots < count do
      local e = nil
      local bestD = 1e12
      for _, cand in ipairs(Battle.enemies) do
        if cand.alive and not used[cand] and inRange(unit, cand) then
          local dist = U.dist(unit.x, unit.y, cand.x, cand.y)
          if dist < bestD then e, bestD = cand, dist end
        end
      end
      if e then
        used[e] = true
        launch(e, 0.9)
      elseif target and target.alive then
        launch(target, 0.7)
      else
        break
      end
    end
    if unit.symbol ~= "mage" then paintClassSkill(unit, target) end
    return shots > 0
  end

  if kind == "snipe" then
    local aim = target
    if a.low then
      local bestRatio = 2
      for _, e in ipairs(Battle.enemies) do
        if e.alive and inRange(unit, e) and e.maxHp and e.maxHp > 0 then
          local ratio = e.hp / e.maxHp
          if ratio < bestRatio then aim, bestRatio = e, ratio end
        end
      end
    end
    if not aim then return false end
    local dmg = unit.atk * power
    if a.low and aim.maxHp and aim.maxHp > 0 and (aim.hp / aim.maxHp) <= 0.5 then
      dmg = dmg * 1.35
    end
    if unit.melee then
      hurtEnemy(aim, dmg, unit)
    else
      local extra = { slowMul = a.slowMul, slowTime = a.slowTime }
      if unit.symbol == "mage" then
        extra.style = "frostlance"
      elseif unit.symbol == "bow" then
        local sk = Pvfx.skills[unit.classId]
        if sk and sk.flight == "lance" then extra.style = "holylance" end
      end
      spawnProjectile(unit, aim, dmg, extra)
    end
    return true
  end

  if kind == "nova" then
    local x, y = target.x, target.y
    local radius = a.radius or 90
    if unit.symbol == "mage" then
      local spec = Pvfx.mage.blaze
      if unit.classId == "frost" then spec = Pvfx.mage.frost
      elseif unit.classId == "blizzard" then spec = Pvfx.mage.blizzard
      elseif unit.classId == "core" then spec = Pvfx.mage.core end
      spellFx(x, y, spec)
    else
      if not paintClassSkill(unit, target) then
        addFx("ring", x, y, color, nil, { r = 8, grow = radius * 0.65 })
      end
    end
    for _, e in ipairs(enemiesIn(x, y, radius)) do
      hurtEnemy(e, unit.atk * power, unit)
      if a.slowTime then
        e.slowT = math.max(e.slowT or 0, a.slowTime)
        e.slowMul = a.slowMul or 0.55
      end
    end
    return true
  end

  if kind == "banner" then
    local radius = a.radius or 150
    local dur = a.dur or 4
    if not paintClassSkill(unit, target) then
      addFx("ring", unit.x, unit.y, {1, 0.8, 0.25, 1}, nil, { r = 16, grow = radius * 0.45 })
    end
    for _, ally in ipairs(Battle.units) do
      if ally.alive and U.dist(ally.x, ally.y, unit.x, unit.y) <= radius then
        ally.bannerT = math.max(ally.bannerT or 0, dur)
        ally.bannerMul = math.max(ally.bannerMul or 0, a.power or 0.3)
      end
    end
    if (a.slam or 0) > 0 then
      for _, e in ipairs(enemiesIn(unit.x, unit.y, a.slam)) do
        hurtEnemy(e, unit.atk * 0.5, unit)
      end
    end
    return true
  end

  if kind == "mend" then
    local ally, lowest = unit, (unit.maxHp and unit.maxHp > 0) and (unit.hp / unit.maxHp) or 1
    for _, u in ipairs(Battle.units) do
      if u.alive and u.maxHp and u.maxHp > 0 then
        local ratio = u.hp / u.maxHp
        if ratio < lowest then ally, lowest = u, ratio end
      end
    end
    local heal = unit.atk * (a.power or 2)
    ally.hp = math.min(ally.maxHp, (ally.hp or 0) + heal)
    addFx("dmg", ally.x, ally.y - 36, {0.45, 1, 0.55, 1}, "+" .. tostring(math.floor(heal + 0.5)))
    if not paintClassSkill(unit, target, ally) then
      addFx("ring", ally.x, ally.y, {0.4, 1, 0.55, 1}, nil, { r = 8, grow = 22 })
    end
    return true
  end

  return false
end

Battle.castActive = castActive

local function busyAnim(u)
  if not u.anim then return false end
  if u.anim == "hurt" or u.anim == "death" then return true end
  if u.pending then return true end
  local atk = Sprites.attackName(u.sprite or u.symbol or u.kind)
  return u.anim == atk or u.anim == "sword" or u.anim == "bow" or u.anim == "staff" or u.anim == "throw" or u.anim == "attack"
end

local function steerUnit(u, dt)
  if not u.alive or u.dying then return end
  if busyAnim(u) and (u.dash or 0) <= 0 then
    return
  end
  local a = T.arena
  local desiredX, desiredY = u.x, u.y
  local target = (u.target and u.target.alive) and u.target or nil
  local front = meleeFrontX()
  local holdFront = (T.deploy.x + T.deploy.w) + 36

  if u.melee then
    if target then
      local d = U.dist(u.x, u.y, target.x, target.y)
      if d > (u.range or 58) * 0.88 then
        local nx, ny = U.norm(target.x - u.x, target.y - u.y)
        desiredX = target.x - nx * (u.range or 58) * 0.62
        desiredY = target.y - ny * 6
      else
        desiredX, desiredY = u.x, u.y
      end
    else
      desiredX = holdFront
      desiredY = u.homeY or u.y
    end
  else
    local backLimit = holdFront
    if front then backLimit = front - T.backGap end
    if target then
      local d = U.dist(u.x, u.y, target.x, target.y)
      if d > (u.range or T.rangedRange) * 0.92 then
        local need = target.x - (u.range or T.rangedRange) * 0.82
        desiredX = math.min(need, backLimit)
        desiredY = target.y
      else
        desiredX = math.min(u.x, backLimit)
        desiredY = u.y
        -- Stay in range if a retreat would lose it.
        if U.dist(desiredX, desiredY, target.x, target.y) > (u.range or T.rangedRange) then
          desiredX = u.x
        end
      end
    else
      desiredX = math.min(u.homeX or u.x, backLimit)
      desiredY = u.homeY or u.y
    end
  end

  if (u.dash or 0) > 0 and target then
    desiredX, desiredY = target.x, target.y
  end

  desiredX, desiredY = Battle.clampTo(a, desiredX, desiredY, 10)
  -- Allies should not walk past the leak line or the spawn.
  desiredX = math.max(desiredX, T.baseHitX + 12)

  local dx, dy = desiredX - u.x, desiredY - u.y
  local dist = math.sqrt(dx * dx + dy * dy)
  local spd = u.speed or 80
  if (u.dash or 0) > 0 then spd = spd * 2.4 end
  local step = spd * dt
  local moving = dist > 3.5
  if moving then
    if step >= dist then
      u.x, u.y = desiredX, desiredY
    else
      u.x = u.x + dx / dist * step
      u.y = u.y + dy / dist * step
    end
    local face = U.facing8(dx, dy)
    if face and not busyAnim(u) then u.facing = face end
    if not busyAnim(u) and u.anim ~= "walk" then
      Sprites.play(u, "walk")
    end
  else
    if not busyAnim(u) and u.anim ~= "idle" then
      Sprites.play(u, "idle")
    end
  end
end

local function separateAllies(dt)
  local units = livingUnits()
  for i = 1, #units do
    for j = i + 1, #units do
      local a, b = units[i], units[j]
      local d = U.dist(a.x, a.y, b.x, b.y)
      if d < 0.001 then d = 0.001 end
      if d < SEPARATION then
        local push = (SEPARATION - d) * 0.5
        local nx, ny = (a.x - b.x) / d, (a.y - b.y) / d
        local k = math.min(1, dt * 10)
        a.x = a.x + nx * push * k
        a.y = a.y + ny * push * k
        b.x = b.x - nx * push * k
        b.y = b.y - ny * push * k
      end
    end
  end
  for _, u in ipairs(units) do
    u.x, u.y = Battle.clampTo(T.arena, u.x, u.y, 8)
    u.x = math.max(u.x, T.baseHitX + 12)
  end
end

local function pickEnemyTarget(e)
  local best, bestScore = nil, 1e12
  -- Taunt: 壁垒卫士 in radius become the preferred target.
  for _, u in ipairs(Battle.units) do
    if u.alive and (u.tauntRadius or 0) > 0 then
      if U.dist(e.x, e.y, u.x, u.y) <= u.tauntRadius then
        return u
      end
    end
  end
  for _, u in ipairs(Battle.units) do
    if u.alive then
      local d = U.dist(e.x, e.y, u.x, u.y)
      -- Prefer units that actually stand in the way of the leak line.
      local score = d
      if u.x < e.x then score = score - 20 end
      if u.melee then score = score - 10 end
      if d < bestScore and d < 140 then
        best, bestScore = u, score
      end
    end
  end
  return best
end

local function steerEnemy(e, dt)
  if not e.alive or e.dying then return end
  if e.locked and (not e.locked.alive) then
    e.locked = nil
  end
  if e.slowT and e.slowT > 0 then
    e.slowT = e.slowT - dt
    if e.slowT <= 0 then e.slowMul = 1 end
  end
  local spd = (e.speed or 50) * ((e.slowT and e.slowT > 0) and (e.slowMul or 1) or 1)
  if (e.weakT or 0) > 0 then spd = spd * (e.weakSpd or 1) end

  -- Engage a nearby unit, or walk toward the leak line (with a slip-around for runners).
  if not e.locked then
    local near = pickEnemyTarget(e)
    if near and U.dist(e.x, e.y, near.x, near.y) <= ENGAGE + 8 then
      e.locked = near
    end
  else
    if U.dist(e.x, e.y, e.locked.x, e.locked.y) > ENGAGE + 36 then
      e.locked = nil
    end
  end

  local blocker = e.locked
  if blocker and blocker.alive and U.dist(e.x, e.y, blocker.x, blocker.y) <= ENGAGE + 6 then
    -- Hold and attack.
    local face = U.facing8(blocker.x - e.x, blocker.y - e.y)
    if face then e.facing = face end
    e.cd = (e.cd or 0) - dt
    if e.cd <= 0 and not e.pending then
      e.cd = e.period
      e.pending = { target = blocker }
      e.struck = false
      Sprites.play(e, Sprites.attackName(e.sprite or e.kind), true)
    elseif not e.pending and e.anim ~= "hurt" then
      if e.anim ~= "idle" then Sprites.play(e, "idle") end
    end
  else
    -- Walk toward the leak line; runners try to slip past clumps.
    local goalX = T.baseHitX - 4
    local goalY = e.y
    if e.kind == "runner" then
      -- Aim at a Y with fewer allies.
      local bestY, bestBusy = e.y, 99
      for s = 1, 5 do
        local y = spawnYFor(s)
        local busy = 0
        for _, u in ipairs(Battle.units) do
          if u.alive and math.abs(u.y - y) < 36 and u.x < e.x then busy = busy + 1 end
        end
        if busy < bestBusy then bestY, bestBusy = y, busy end
      end
      goalY = bestY
    elseif blocker then
      goalY = blocker.y
      goalX = blocker.x
    else
      -- Slight steer toward the nearest unit's Y if they are ahead, else keep going.
      local ahead = pickEnemyTarget(e)
      if ahead and ahead.x < e.x + 40 then
        goalY = ahead.y
      end
    end
    local nx, ny, d = U.norm(goalX - e.x, goalY - e.y)
    if d > 1 then
      e.x = e.x + nx * spd * dt
      e.y = e.y + ny * spd * dt
    end
    -- Clamp Y to the arena, but allow X to reach the leak line so leaks can happen.
    e.y = U.clamp(e.y, T.arena.y + 6, T.arena.y + T.arena.h - 6)
    e.x = math.min(e.x, T.spawnX + 8)
    local face = U.facing8(nx, ny) or "W"
    if not busyAnim(e) then e.facing = face end
    if not e.pending and e.anim ~= "hurt" and e.anim ~= "death" then
      if e.anim ~= "walk" then Sprites.play(e, "walk") end
    end
  end
end

local function tickAnims(dt)
  for _, u in ipairs(Battle.units) do
    if u.flash and u.flash > 0 then u.flash = math.max(0, u.flash - dt) end
    if u.attackAnim and u.attackAnim > 0 then u.attackAnim = math.max(0, u.attackAnim - dt) end
    if u.dash and u.dash > 0 then u.dash = math.max(0, u.dash - dt) end
    Sprites.updateEntity(u, dt)
    if u.pending and Sprites.passedStrike(u) then
      deliverStrike(u)
    end
    if u.dying and u.animDone then
      u.gone = true
    elseif (not u.alive) and (not u.dying) then
      u.gone = true
    end
    if u.animDone and u.anim == "hurt" and u.alive then
      Sprites.play(u, "idle", true)
    end
    if u.animDone and u.anim == Sprites.attackName(u.sprite or u.symbol) and u.alive then
      Sprites.play(u, "idle", true)
    end
  end
  for _, e in ipairs(Battle.enemies) do
    if e.flash and e.flash > 0 then e.flash = math.max(0, e.flash - dt) end
    Sprites.updateEntity(e, dt)
    if e.pending and Sprites.passedStrike(e) then
      local t = e.pending.target
      e.pending = nil
      e.struck = true
      if t and t.alive then
        local atk = e.atk * (((e.weakT or 0) > 0) and (e.weakAtk or 1) or 1)
        hurtUnit(t, atk, e)
        if (e.splash or 0) > 0 then
          for _, u in ipairs(Battle.units) do
            if u.alive and u ~= t and U.dist(u.x, u.y, t.x, t.y) <= e.splash then
              hurtUnit(u, e.atk * 0.45, e)
            end
          end
        end
      end
    end
    if e.dying and e.animDone then
      e.gone = true
    end
    if e.animDone and e.anim == "hurt" and e.alive then
      Sprites.play(e, e.locked and "idle" or "walk", true)
    end
    if e.animDone and (e.anim == "sword" or e.anim == "attack") and e.alive then
      Sprites.play(e, e.locked and "idle" or "walk", true)
    end
  end
end

function Battle.update(dt)
  Battle.time = (Battle.time or 0) + dt

  for i = #Battle.fx, 1, -1 do
    local f = Battle.fx[i]
    f.age = f.age + dt
    if f.kind == "dmg" or f.kind == "skill" then f.y = f.y - 22 * dt end
    if f.age >= f.life then table.remove(Battle.fx, i) end
  end

  tickAnims(dt)

  if not Battle.running then
    -- Idle sway on the field during prep / after battle.
    for _, u in ipairs(Battle.units) do
      if u.alive and not u.removed then
        if u.anim ~= "idle" and u.anim ~= "death" then
          Sprites.play(u, "idle")
        end
      end
    end
    return
  end
  if Battle.outcome then return end

  if Battle.intro > 0 then
    Battle.intro = Battle.intro - dt
  end

  if #Battle.queue > 0 then
    Battle.spawnTimer = Battle.spawnTimer - dt
    if Battle.spawnTimer <= 0 then
      spawnOne()
      Battle.spawnTimer = 1.05
    end
  end

  Battle.assignTimer = (Battle.assignTimer or 0) - dt
  if Battle.assignTimer <= 0 then
    assignTargets()
    Battle.assignTimer = ASSIGN_GAP
  end

  for _, e in ipairs(Battle.enemies) do
    if e.alive then
      e.bob = (e.bob or 0) + dt * 6
      if (e.weakT or 0) > 0 then
        e.weakT = e.weakT - dt
        if e.weakT <= 0 then e.weakAtk, e.weakSpd = 1, 1 end
      end
      if (e.bleedT or 0) > 0 then
        e.bleedT = e.bleedT - dt
        hurtEnemy(e, (e.bleedDps or 0) * dt, e.bleedSrc)
      end
      if e.alive then
      steerEnemy(e, dt)
      if e.alive and e.x <= T.baseHitX then
        e.alive = false
        local loss = e.leak or 1
        Battle.baseHp = math.max(0, Battle.baseHp - loss)
        addFx("dmg", T.baseHitX + 18, e.y - 28, {1, 0.4, 0.3, 1}, "-" .. loss)
        playHit("base")
        local Game = require "src.game"
        Game.shake = math.max(Game.shake, 7)
        if Battle.baseHp <= 0 then
          Battle.baseHp = 0
          Battle.outcome = "lose"
          Battle.running = false
          Audio.play("lose")
          return
        end
      end
      end
    end
  end

  for _, u in ipairs(Battle.units) do
    if u.alive then
      steerUnit(u, dt)
      u.cd = (u.cd or 0) - dt
      u.sinceHit = (u.sinceHit or 0) + dt
      if (u.guardT or 0) > 0 then u.guardT = u.guardT - dt end
      if (u.bannerT or 0) > 0 then u.bannerT = u.bannerT - dt end
      if (u.hasteStacks or 0) > 0 and (u.sinceHit or 0) > 2.4 then
        u.hasteStacks = 0
      end
      if u.active then
        u.skillCd = (u.skillCd or 0) - dt
        if u.skillCd <= 0 and not u.pending then
          if castActive(u) then
            u.skillCd = u.active.cd or 8
          else
            u.skillCd = 0.3
          end
        end
      end
      if u.cd <= 0 and not u.pending then
        local t = (u.target and u.target.alive) and u.target or nil
        if t and inRange(u, t) then
          fireOrStrike(u, t)
          u.cd = (u.period or 1) * Imprints.hasteFactor(u)
        else
          u.cd = 0.08
        end
      end
    end
  end
  separateAllies(dt)

  -- Projectiles (ranged attacks only apply within attack range at fire time;
  -- splash still happens around the impact point).
  for i = #Battle.projectiles, 1, -1 do
    local p = Battle.projectiles[i]
    local t = p.target
    if (not p.alive) or (not t) or (not t.alive) then
      table.remove(Battle.projectiles, i)
    else
      local dx, dy = t.x - p.x, t.y - p.y
      local dist = math.sqrt(dx * dx + dy * dy)
      local step = p.speed * dt
      if (p.delay or 0) > 0 then
        p.delay = p.delay - dt
      elseif dist <= step + 6 then
        hurtEnemy(t, p.damage, p.src)
        if p.style == "frostlance" then
          spellFx(t.x, t.y - 10, Pvfx.mage.lance, Pvfx.mage.lance.impact)
        elseif p.style == "cinder" then
          spellFx(t.x, t.y - 10, Pvfx.mage.cinder, Pvfx.mage.cinder.impact)
        elseif p.style == "orb" then
          spellFx(t.x, t.y - 10, Pvfx.mage.basic, Pvfx.mage.basic.impact)
        elseif p.impactSheet then
          addFx("spell", t.x, t.y - 8, nil, nil, {
            spell = p.impactSheet,
            sheet = p.impactSheet,
            scale = p.vfxScale or 1,
            life = Pvfx.duration(p.impactSheet),
            tag = "impact",
          })
        end
        if p.aoe and p.aoe > 0 then
          for _, e in ipairs(Battle.enemies) do
            if e.alive and e ~= t then
              if U.dist2(e.x, e.y, t.x, t.y) <= p.aoe * p.aoe then
                hurtEnemy(e, p.damage * 0.6, p.src)
              end
            end
          end
        end
        if p.imprintSplashR and p.imprintSplashR > 0 then
          for _, e in ipairs(Battle.enemies) do
            if e.alive and e ~= t and U.dist2(e.x, e.y, t.x, t.y) <= p.imprintSplashR * p.imprintSplashR then
              hurtEnemy(e, p.damage * (p.imprintSplashRatio or 0.3), p.src)
            end
          end
          spellFx(t.x, t.y - 10, Pvfx.mage.splash)
        end
        table.remove(Battle.projectiles, i)
      else
        p.age = (p.age or 0) + dt
        p.x = p.x + dx / dist * step
        p.y = p.y + dy / dist * step
      end
    end
  end

  if #Battle.queue == 0 and Battle.spawned > 0 then
    local any = false
    for _, e in ipairs(Battle.enemies) do
      if e.alive then any = true break end
    end
    if not any then
      Battle.outcome = "win"
      Battle.running = false
      Audio.play("battlewin")
    end
  end
end

-- ---------------- drawing ----------------

local function hpBar(x, y, w, h, ratio, good, bad)
  ratio = U.clamp(ratio, 0, 1)
  love.graphics.setColor(0, 0, 0, 0.85)
  love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
  love.graphics.setColor(0.08, 0.08, 0.10, 1)
  love.graphics.rectangle("fill", x, y, w, h)
  if ratio > 0 then
    local c = (ratio > 0.5) and (good or {0.35, 0.88, 0.42, 1}) or (bad or {0.92, 0.28, 0.22, 1})
    if ratio > 0.5 and ratio <= 0.75 then c = {0.95, 0.80, 0.22, 1} end
    love.graphics.setColor(c)
    love.graphics.rectangle("fill", x, y, math.max(1, w * ratio), h)
  end
end

function Battle.drawLivesPips(x, y, pipW, pipH, gap)
  pipW = pipW or 12
  pipH = pipH or 10
  gap = gap or 4
  local n = Battle.baseMax or 7
  local hp = math.max(0, math.floor((Battle.baseHp or 0) + 0.5))
  local ratio = hp / math.max(1, n)
  local fill = {0.32, 0.82, 0.40, 1}
  if ratio <= 0.45 then
    fill = {0.90, 0.28, 0.22, 1}
  elseif ratio < 0.7 then
    fill = {0.92, 0.78, 0.25, 1}
  end
  for i = 1, n do
    local px = x + (i - 1) * (pipW + gap)
    love.graphics.setColor(0.06, 0.06, 0.08, 0.95)
    U.rr("fill", px, y, pipW, pipH, 2)
    if i <= hp then
      love.graphics.setColor(fill)
      U.rr("fill", px + 1, y + 1, pipW - 2, pipH - 2, 2)
    else
      love.graphics.setColor(0.32, 0.28, 0.26, 0.95)
      U.rr("line", px + 0.5, y + 0.5, pipW - 1, pipH - 1, 2)
    end
  end
  return n * pipW + math.max(0, n - 1) * gap
end

local function drawScenery(f)
  local pack = Sprites.parallax
  local day = pack and pack.day
  local sky = day and day.sky
  if not sky then return end
  local top = f.y + 3
  local left = f.x + 3
  local viewW = f.w - 6
  local viewH = math.max(0, T.road.y - top)
  if viewH < 1 or viewW < 1 then return end
  -- Clip to the panel above the road so the treeline cannot cover soldiers.
  love.graphics.stencil(function()
    love.graphics.rectangle("fill", left, top, viewW, viewH)
  end, "replace", 1)
  love.graphics.setStencilTest("greater", 0)
  local iw, ih = sky:getWidth(), sky:getHeight()
  local scale = viewH / ih
  local drawW = iw * scale
  local t = Battle.time or 0
  local baseY = T.road.y - ih * scale
  love.graphics.setColor(1, 1, 1, 1)
  for _, id in ipairs(pack.order) do
    local img = day[id]
    local speed = (pack.drift and pack.drift[id]) or 0
    local shift = (t * speed * scale) % drawW
    local x = left - shift - drawW
    while x < left + viewW do
      love.graphics.draw(img, x, baseY, 0, scale, scale)
      x = x + drawW
    end
  end
end

local function drawLeakLine()
  local x = T.baseHitX
  local y0 = T.road.y + 6
  local y1 = T.road.y + T.road.h - 8
  -- Soft warning wash to the left of the line, so the edge stays readable.
  love.graphics.setColor(0.72, 0.16, 0.14, 0.10)
  love.graphics.rectangle("fill", T.field.x + 4, y0, math.max(0, x - (T.field.x + 4)), y1 - y0)
  love.graphics.setLineWidth(4)
  love.graphics.setColor(0.70, 0.16, 0.14, 0.28)
  love.graphics.line(x + 2, y0, x + 2, y1)
  love.graphics.setLineWidth(2)
  love.graphics.setColor(0.95, 0.42, 0.32, 0.95)
  love.graphics.line(x, y0, x, y1)
  love.graphics.setLineWidth(1)
  for y = y0 + 10, y1 - 10, 14 do
    love.graphics.setColor(0.95, 0.48, 0.36, 0.75)
    love.graphics.line(x - 5, y, x + 5, y)
  end
  local label = "防线"
  love.graphics.setFont(Fonts.smallB)
  local tw = Fonts.smallB:getWidth(label)
  local lx, ly, lw, lh = x - tw * 0.5 - 6, y1 - 24, tw + 12, 18
  love.graphics.setColor(0.05, 0.03, 0.03, 0.78)
  U.rr("fill", lx, ly, lw, lh, 4)
  love.graphics.setColor(0.98, 0.72, 0.62, 1)
  love.graphics.printf(label, lx, ly + 2, lw, "center")
end

local function drawRangeCircle(x, y, range, strong)
  love.graphics.setLineWidth(1)
  if strong then
    love.graphics.setColor(0.55, 0.85, 1.0, 0.16)
    love.graphics.circle("fill", x, y, range)
    love.graphics.setColor(0.70, 0.90, 1.0, 0.55)
  else
    love.graphics.setColor(0.55, 0.85, 1.0, 0.08)
    love.graphics.circle("fill", x, y, range)
    love.graphics.setColor(0.70, 0.90, 1.0, 0.28)
  end
  love.graphics.circle("line", x, y, range)
end

function Battle.drawField()
  local f = T.field
  love.graphics.setColor(0, 0, 0, 0.35)
  U.rr("fill", f.x + 4, f.y + 6, f.w, f.h, 16)

  love.graphics.stencil(function()
    U.rr("fill", f.x + 3, f.y + 3, f.w - 6, f.h - 6, 13)
  end, "replace", 1)
  love.graphics.setStencilTest("greater", 0)

  drawScenery(f)
  love.graphics.stencil(function()
    U.rr("fill", f.x + 3, f.y + 3, f.w - 6, f.h - 6, 13)
  end, "replace", 1)
  love.graphics.setStencilTest("greater", 0)
  Sprites.drawDirtStrip(T.road.x, T.road.y, T.road.w, T.road.h)
  love.graphics.setColor(0.34, 0.26, 0.14, 1)
  love.graphics.rectangle("fill", T.road.x, T.road.y, T.road.w, 5)
  love.graphics.setColor(0.22, 0.16, 0.09, 0.55)
  love.graphics.rectangle("fill", T.road.x, T.road.y + T.road.h - 6, T.road.w, 6)

  local Game = require "src.game"
  local canEdit = (not Battle.running) and (Game.mode == "recruit")
  local mx, my = love.mouse.getPosition()

  drawLeakLine()

  -- Deployment zone (prep).
  if canEdit then
    local d = T.deploy
    local hoverZ = Battle.inDeploy(mx, my)
    love.graphics.setColor(0.95, 0.82, 0.30, hoverZ and 0.10 or 0.06)
    U.rr("fill", d.x, d.y, d.w, d.h, 10)
    love.graphics.setLineWidth(1.5)
    love.graphics.setColor(0.95, 0.82, 0.30, hoverZ and 0.55 or 0.32)
    U.rr("line", d.x + 0.5, d.y + 0.5, d.w - 1, d.h - 1, 10)
  end

  -- Range indicator for the selected ranged unit (or the unit being placed).
  if canEdit and Battle.selected and not Battle.selected.melee then
    local sx, sy = Battle.selected.x, Battle.selected.y
    local placing = true
    for _, u in ipairs(Battle.units) do
      if u == Battle.selected then placing = false break end
    end
    if placing and Battle.inDeploy(mx, my) then
      sx, sy = mx, my
    end
    if sx and sy then
      drawRangeCircle(sx, sy, Battle.selected.range or T.rangedRange, true)
    end
  end

  local actors = {}
  local hoverU = canEdit and Battle.unitAtPoint(mx, my, 34) or nil

  for _, u in ipairs(Battle.units) do
    if (u.alive or u.dying) and not u.gone and not u.removed then
      local uu = u
      actors[#actors + 1] = {
        y = uu.y,
        z = 2,
        draw = function()
          if canEdit and (Battle.selected == uu or hoverU == uu) then
            love.graphics.setColor(0.98, 0.90, 0.40, Battle.selected == uu and 0.55 or 0.30)
            love.graphics.ellipse("line", uu.x, uu.y + 2, 22, 8)
          end
          Sprites.drawEntity(uu, uu.x, uu.y, {
            aura = uu.aura and uu.alive,
            awakened = uu.awakened,
            time = Battle.time,
            alpha = 1,
          })
          local rid = uu.rarity or "common"
          if rid ~= "common" then
            local c = Rarity.color[rid] or Rarity.color.fine
            local top = select(1, Sprites.spriteTop(uu, uu.x, uu.y))
            love.graphics.setColor(c[1], c[2], c[3], 0.95)
            love.graphics.setLineWidth(rid == "legend" and 3 or 2)
            love.graphics.rectangle("line", math.floor(uu.x - 16), math.floor(top), 32, math.max(12, math.floor(uu.y - top)))
            love.graphics.setLineWidth(1)
          end
          if rid == "legend" and uu.alive then
            local pulse = 0.35 + 0.25 * math.sin((Battle.time or 0) * 4)
            love.graphics.setColor(1, 0.84, 0.28, pulse)
            love.graphics.ellipse("line", uu.x, uu.y + 2, 16, 6)
          end
        end,
        bar = (uu.alive or not Battle.running) and function()
          local top = select(1, Sprites.spriteTop(uu, uu.x, uu.y))
          hpBar(uu.x - 16, top - 10, 32, 4, uu.hp / uu.maxHp)
          Sprites.drawStars(uu.x, top - 18, uu.star or 1, uu.awakenTier or 0, uu.level)
        end or nil,
      }
    end
  end

  for _, e in ipairs(Battle.enemies) do
    if (e.alive or e.dying) and not e.gone then
      local ee = e
      actors[#actors + 1] = {
        y = ee.y,
        z = 2,
        draw = function()
          Sprites.drawEntity(ee, ee.x, ee.y, {})
        end,
        bar = ee.alive and function()
          local top = select(1, Sprites.spriteTop(ee, ee.x, ee.y))
          local bw = ee.rank and 48 or 24
          if ee.rank then
            local tag = (ee.rank == "boss") and "首领" or "精英"
            local label = tag .. " " .. (ee.name or "")
            love.graphics.setFont(Fonts.tiny)
            local tw = Fonts.tiny:getWidth(label)
            love.graphics.setColor(0.05, 0.02, 0.02, 0.85)
            U.rr("fill", ee.x - tw * 0.5 - 4, top - 22, tw + 8, 14, 3)
            if ee.rank == "boss" then
              love.graphics.setColor(1.0, 0.45, 0.28, 1)
            else
              love.graphics.setColor(1.0, 0.78, 0.32, 1)
            end
            love.graphics.print(label, ee.x - tw * 0.5, top - 21)
          end
          hpBar(ee.x - bw * 0.5, top - 8, bw, ee.rank and 5 or 4, ee.hp / math.max(1, ee.maxHp))
        end or nil,
      }
    end
  end

  table.sort(actors, function(a, b)
    if a.y == b.y then return (a.z or 0) < (b.z or 0) end
    return a.y < b.y
  end)
  for _, a in ipairs(actors) do a.draw() end
  for _, fx in ipairs(Battle.fx) do
    if fx.kind == "spell" and fx.life and fx.life > 0 then
      Sprites.drawSpell(fx, fx.age / fx.life)
    end
  end
  for _, a in ipairs(actors) do
    if a.bar then a.bar() end
  end

  for _, proj in ipairs(Battle.projectiles) do
    Sprites.drawProjectile(proj)
  end

  for _, fx in ipairs(Battle.fx) do
    local tt = fx.age / fx.life
    local a = 1 - tt
    if fx.kind == "dmg" and fx.text then
      love.graphics.setFont(Fonts.smallB)
      love.graphics.setColor(0, 0, 0, 0.5 * a)
      local tw = Fonts.smallB:getWidth(fx.text)
      love.graphics.print(fx.text, fx.x - tw * 0.5 + 1, fx.y + 1)
      love.graphics.setColor(fx.color[1], fx.color[2], fx.color[3], a)
      love.graphics.print(fx.text, fx.x - tw * 0.5, fx.y)
    elseif fx.kind == "spark" then
      Sprites.drawHitSpark(fx.x, fx.y, tt)
    elseif fx.kind == "burst" then
      love.graphics.setColor(fx.color[1], fx.color[2], fx.color[3], 0.45 * a)
      love.graphics.circle("fill", fx.x, fx.y, 6 + tt * 14)
    elseif fx.kind == "skill" and fx.text then
      love.graphics.setFont(Fonts.smallB)
      love.graphics.setColor(0, 0, 0, 0.55 * a)
      local tw = Fonts.smallB:getWidth(fx.text)
      love.graphics.print(fx.text, fx.x - tw * 0.5 + 1, fx.y + 1)
      love.graphics.setColor(fx.color[1], fx.color[2], fx.color[3], a)
      love.graphics.print(fx.text, fx.x - tw * 0.5, fx.y)
    elseif fx.kind == "ring" then
      love.graphics.setLineWidth(2)
      love.graphics.setColor(fx.color[1], fx.color[2], fx.color[3], 0.85 * a)
      love.graphics.circle("line", fx.x, fx.y, (fx.r or 12) + tt * (fx.grow or 24))
    elseif fx.kind == "spell" then
      -- Drawn under the health bars so a big ring does not hide them.
    elseif fx.kind == "wave" then
      local dir = fx.dir or 1
      local len = (fx.len or 120) * (0.35 + tt * 0.65)
      local w = fx.width or 28
      love.graphics.setColor(fx.color[1], fx.color[2], fx.color[3], 0.45 * a)
      if dir >= 0 then
        love.graphics.rectangle("fill", fx.x, fx.y - w * 0.5, len, w)
      else
        love.graphics.rectangle("fill", fx.x - len, fx.y - w * 0.5, len, w)
      end
    end
  end

  -- Ghost of a selected bench unit being placed.
  if canEdit and Battle.selected then
    local onField = false
    for _, u in ipairs(Battle.units) do
      if u == Battle.selected then onField = true break end
    end
    if (not onField) and Battle.inDeploy(mx, my) then
      Sprites.drawEntity({
        symbol = Battle.selected.symbol,
        sprite = Battle.selected.sprite or Battle.selected.symbol,
        visualScale = Battle.selected.visualScale,
        star = Battle.selected.star,
        awakened = Battle.selected.awakened,
        anim = "idle",
        animT = Battle.time or 0,
        facing = "E",
      }, mx, my, { alpha = 0.5, awakened = Battle.selected.awakened })
    end
  end

  -- Field HUD: title, this-wave enemy count, and base lives. No tutorial wall.
  do
    local hx, hy, hw, hh = f.x + 8, f.y + 6, f.w - 16, 34
    love.graphics.setColor(0.03, 0.04, 0.05, 0.78)
    U.rr("fill", hx, hy, hw, hh, 7)
    love.graphics.setColor(0.62, 0.50, 0.22, 0.40)
    love.graphics.setLineWidth(1)
    U.rr("line", hx, hy, hw, hh, 7)

    local function divider(x)
      love.graphics.setColor(0.70, 0.60, 0.30, 0.35)
      love.graphics.setLineWidth(1)
      love.graphics.line(x, hy + 7, x, hy + hh - 7)
    end

    -- Title badge
    love.graphics.setFont(Fonts.heading)
    local title = "守塔"
    local tw = Fonts.heading:getWidth(title)
    local bx, by, bw, bh = hx + 8, hy + 5, tw + 18, hh - 10
    love.graphics.setColor(0.18, 0.10, 0.08, 0.95)
    U.rr("fill", bx, by, bw, bh, 5)
    love.graphics.setColor(0.95, 0.70, 0.35, 0.85)
    U.rr("line", bx, by, bw, bh, 5)
    love.graphics.setColor(0, 0, 0, 0.45)
    love.graphics.print(title, bx + 10, by + 2)
    love.graphics.setColor(T.gold)
    love.graphics.print(title, bx + 9, by + 1)

    local x = bx + bw + 12
    divider(x)
    x = x + 12

    local GameNow = require("src.game")
    local plan = Battle.plan or Battle.wavePlan(GameNow.wave)
    local stageText = Stage.title(GameNow.wave or 1)
    local stageTag = Stage.tag(GameNow.wave or 1)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(T.goldLight)
    love.graphics.print(stageText, x, hy + 8)
    local stageW = Fonts.smallB:getWidth(stageText)
    if stageTag then
      love.graphics.setFont(Fonts.tiny)
      if stageTag == "首领" then
        love.graphics.setColor(1.0, 0.45, 0.30, 1)
      else
        love.graphics.setColor(1.0, 0.78, 0.32, 1)
      end
      love.graphics.print(stageTag, x + stageW + 8, hy + 10)
      stageW = stageW + 8 + Fonts.tiny:getWidth(stageTag)
    end
    x = x + stageW + 14
    divider(x)
    x = x + 12

    local livingE = 0
    for _, e in ipairs(Battle.enemies) do if e.alive then livingE = livingE + 1 end end
    local remain = (#(Battle.queue or {})) + livingE
    local countLabel, countValue
    if Battle.running or Battle.outcome then
      countLabel, countValue = "敌军剩余", remain .. " / " .. (plan.count or 0)
    else
      countLabel, countValue = "本波敌军", tostring(plan.count or 0) .. " 只"
    end
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.muted)
    love.graphics.print(countLabel, x, hy + 4)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(T.cream)
    love.graphics.print(countValue, x, hy + 16)
    x = x + math.max(Fonts.tiny:getWidth(countLabel), Fonts.smallB:getWidth(countValue)) + 16
    divider(x)
    x = x + 12

    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.muted)
    love.graphics.print("基地", x, hy + 4)
    local pipW = Battle.drawLivesPips(x, hy + 17, 11, 9, 3)
    local lives = math.floor((Battle.baseHp or 0) + 0.5) .. " / " .. (Battle.baseMax or 7)
    love.graphics.setFont(Fonts.smallB)
    local ratio = (Battle.baseHp or 0) / math.max(1, Battle.baseMax or 7)
    if ratio <= 0.45 then
      love.graphics.setColor(0.95, 0.45, 0.38, 1)
    elseif ratio < 0.7 then
      love.graphics.setColor(0.95, 0.82, 0.35, 1)
    else
      love.graphics.setColor(T.cream)
    end
    love.graphics.print(lives, x + pipW + 8, hy + 14)
  end

  love.graphics.setStencilTest()

  love.graphics.setLineWidth(2)
  love.graphics.setColor(0.62, 0.50, 0.22, 0.9)
  U.rr("line", f.x + 1, f.y + 1, f.w - 2, f.h - 2, 16)
  love.graphics.setLineWidth(1)
  love.graphics.setColor(0.95, 0.85, 0.45, 0.22)
  U.rr("line", f.x + 5, f.y + 5, f.w - 10, f.h - 10, 13)
end

return Battle
