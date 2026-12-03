-- Imprints and awaken picks for v0.7.0.
-- Names and numbers belong to this prototype. They follow the public
-- idea of a species seal and a skill choice, not an official table.

local Imprints = {}

Imprints.maxLevel = 5
Imprints.slotNote = "1 个栏。相同升级，最高 5 级；别的刻印折算为 1 级。"

local function lv(imprint)
  return math.max(1, math.min(Imprints.maxLevel, (imprint and imprint.level) or 1))
end

Imprints.bySymbol = {
  shield = {
    id = "shield", name = "固壁刻印",
    summary = "普攻之后，下一次普攻伤害提高",
    bonus = function(level) return 0.40 + 0.18 * level end,
  },
  spear = {
    id = "spear", name = "贯刺刻印",
    summary = "普攻有机会再命中一个目标",
    chance = function(level) return 0.28 + 0.12 * level end,
    ratio = 0.55,
  },
  bow = {
    id = "bow", name = "连珠刻印",
    summary = "每隔几次普攻再追加一击",
    every = function(level) return math.max(2, 6 - level) end,
    ratio = 0.75,
  },
  mage = {
    id = "mage", name = "泼溅刻印",
    summary = "伤害会泼到附近的敌人身上",
    radius = function(level) return 36 + 10 * level end,
    ratio = function(level) return 0.26 + 0.08 * level end,
  },
  cavalry = {
    id = "cavalry", name = "追猎刻印",
    summary = "击败敌人后，下一次普攻伤害提高",
    bonus = function(level) return 0.55 + 0.20 * level end,
  },
  duelist = {
    id = "duelist", name = "连势刻印",
    summary = "连续攻击时攻速不断提高",
    maxStacks = function(level) return 2 + level end,
    perStack = 0.08,
  },
  joker = {
    id = "joker", name = "戏法刻印",
    summary = "有概率削弱被命中的敌人",
    chance = function(level) return 0.22 + 0.10 * level end,
    atkCut = function(level) return 0.10 + 0.06 * level end,
    spdCut = function(level) return 0.08 + 0.04 * level end,
  },
}

function Imprints.def(id)
  return id and Imprints.bySymbol[id] or nil
end

function Imprints.effectText(imprint)
  if not imprint then return "无" end
  local d = Imprints.def(imprint.id)
  if not d then return "无" end
  local level = lv(imprint)
  if imprint.id == "shield" then
    return string.format("普攻后，下一次普攻伤害 +%d%%", math.floor(d.bonus(level) * 100 + 0.5))
  elseif imprint.id == "spear" then
    return string.format("普攻有 %d%% 概率再命中一个目标（%d%% 伤害）",
      math.floor(d.chance(level) * 100 + 0.5), math.floor(d.ratio * 100 + 0.5))
  elseif imprint.id == "bow" then
    return string.format("每 %d 次普攻追加一击（%d%% 伤害）", d.every(level), math.floor(d.ratio * 100 + 0.5))
  elseif imprint.id == "mage" then
    return string.format("泼溅附近敌人，范围 %d，伤害 %d%%",
      d.radius(level), math.floor(d.ratio(level) * 100 + 0.5))
  elseif imprint.id == "cavalry" then
    return string.format("击败敌人后，下一次普攻伤害 +%d%%", math.floor(d.bonus(level) * 100 + 0.5))
  elseif imprint.id == "duelist" then
    return string.format("连续攻击最多叠 %d 层，每层攻速 +%d%%",
      d.maxStacks(level), math.floor(d.perStack * 100 + 0.5))
  elseif imprint.id == "joker" then
    return string.format("命中时 %d%% 概率削弱敌人（攻击 -%d%%，移速 -%d%%）",
      math.floor(d.chance(level) * 100 + 0.5),
      math.floor(d.atkCut(level) * 100 + 0.5),
      math.floor(d.spdCut(level) * 100 + 0.5))
  end
  return d.summary
end

function Imprints.label(imprint)
  if not imprint then return nil end
  local d = Imprints.def(imprint.id)
  if not d then return nil end
  return string.format("%s %d 级", d.name, lv(imprint))
end

-- One species seal per absorb. Same seal upgrades. A different seal, when
-- the single slot is taken, becomes +1 level instead of replacing it.
function Imprints.absorb(keep, consumed)
  local d = consumed and Imprints.bySymbol[consumed.symbol]
  if not keep or not d then
    return { action = "none" }
  end
  local cur = keep.imprint
  if not cur then
    keep.imprint = { id = d.id, level = 1 }
    return { action = "gain", id = d.id, name = d.name, level = 1 }
  end
  if cur.id == d.id then
    if (cur.level or 1) >= Imprints.maxLevel then
      return { action = "capped", id = d.id, name = d.name, level = Imprints.maxLevel }
    end
    local from = cur.level or 1
    cur.level = from + 1
    return { action = "upgrade", id = d.id, name = d.name, from = from, level = cur.level }
  end
  keep.level = (keep.level or 1) + 1
  local kept = Imprints.def(cur.id)
  return {
    action = "convert",
    id = d.id,
    name = d.name,
    kept = kept and kept.name or "刻印",
    keptLevel = cur.level or 1,
    levels = 1,
  }
end

function Imprints.tryWeaken(imprint, roll)
  local d = imprint and imprint.id == "joker" and Imprints.bySymbol.joker or nil
  if not d then return nil end
  local level = lv(imprint)
  if (roll or 1) > d.chance(level) then return nil end
  return {
    atk = 1 - d.atkCut(level),
    spd = 1 - d.spdCut(level),
    dur = 3.2,
  }
end

-- Combat notes for one basic attack. Mutates the short-lived arm flags.
function Imprints.prepareStrike(unit, roll)
  local notes = { mul = 1, hunt = 0, cleave = 0 }
  if not unit then return notes end
  local imp = unit.imprint
  local id = imp and imp.id
  local level = lv(imp)
  if unit.imprintArm == "shield" and id == "shield" then
    notes.mul = notes.mul * (1 + Imprints.bySymbol.shield.bonus(level))
    notes.consumed = "固壁"
    unit.imprintArm = nil
  elseif unit.imprintArm == "cavalry" and id == "cavalry" then
    notes.mul = notes.mul * (1 + Imprints.bySymbol.cavalry.bonus(level))
    notes.consumed = "追猎"
    unit.imprintArm = nil
  end
  if unit.riposteArmed then
    local v = Imprints.boonValue(unit, "riposte")
    if v > 0 then
      notes.mul = notes.mul * (1 + v)
      notes.riposte = true
    end
    unit.riposteArmed = false
  end
  notes.hunt = Imprints.boonValue(unit, "hunt")
  notes.cleave = Imprints.boonValue(unit, "cleave")
  if id == "spear" then
    local d = Imprints.bySymbol.spear
    notes.spear = (roll or 1) <= d.chance(level)
    notes.spearRatio = d.ratio
  end
  if id == "bow" then
    local every = Imprints.bySymbol.bow.every(level)
    local n = (unit.basicCount or 0) + 1
    notes.bow = (n % every) == 0
    notes.bowRatio = Imprints.bySymbol.bow.ratio
  end
  if id == "mage" then
    local d = Imprints.bySymbol.mage
    notes.splashR = d.radius(level)
    notes.splashRatio = d.ratio(level)
  end
  if id == "shield" then notes.armShield = true end
  if id == "duelist" then
    notes.hasteMax = Imprints.bySymbol.duelist.maxStacks(level)
    notes.hasteStep = Imprints.bySymbol.duelist.perStack
  end
  return notes
end

function Imprints.hasteFactor(unit)
  local stacks = unit and unit.hasteStacks or 0
  if stacks <= 0 then return 1 end
  local step = Imprints.bySymbol.duelist.perStack
  return math.max(0.4, 1 - step * stacks)
end

Imprints.boons = {
  front = { name = "临壁" },
  riposte = { name = "还击" },
  hunt = { name = "猎血" },
  cleave = { name = "余波" },
}

-- Three skill picks per awaken tier. Values are this prototype's.
Imprints.awakenOffers = {
  [1] = {
    { id = "front", value = 0.22, text = "正面受到的伤害降低 22%" },
    { id = "riposte", value = 0.55, text = "受击后，下一次普攻伤害 +55%" },
    { id = "hunt", value = 0.40, text = "生命低于 45% 的敌人受到的伤害 +40%" },
  },
  [2] = {
    { id = "riposte", value = 0.70, text = "受击后，下一次普攻伤害 +70%" },
    { id = "hunt", value = 0.55, text = "生命低于 45% 的敌人受到的伤害 +55%" },
    { id = "cleave", value = 0.50, text = "普攻额外命中附近 1 个敌人，造成 50% 伤害" },
  },
  [3] = {
    { id = "front", value = 0.36, text = "正面受到的伤害降低 36%" },
    { id = "cleave", value = 0.70, text = "普攻额外命中附近 1 个敌人，造成 70% 伤害" },
    { id = "hunt", value = 0.75, text = "生命低于 45% 的敌人受到的伤害 +75%" },
  },
}

function Imprints.offerForTier(tier)
  return Imprints.awakenOffers[tier]
end

function Imprints.findOffer(tier, boonId)
  local list = Imprints.awakenOffers[tier]
  if not list or not boonId then return nil end
  for _, o in ipairs(list) do
    if o.id == boonId then return o end
  end
  return nil
end

function Imprints.boonValue(unit, id)
  local sum = 0
  local picks = unit and unit.awakenPicks
  if not picks then return 0 end
  for i = 1, 3 do
    local p = picks[i]
    if p and p.id == id then sum = sum + (p.value or 0) end
  end
  return sum
end

function Imprints.frontFactor(unit)
  local v = Imprints.boonValue(unit, "front")
  if v <= 0 then return 1 end
  return math.max(0.25, 1 - math.min(0.7, v))
end

return Imprints
