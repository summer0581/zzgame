local Symbols = require "src.symbols"
local T = require "src.theme"

local Units = {}

function Units.classDef(classId)
  return classId and Symbols.classes[classId] or nil
end

function Units.classForSymbol(symbol)
  return Symbols.classBySymbol[symbol]
end

function Units.spriteOf(u)
  if u.classId then
    local c = Symbols.classes[u.classId]
    if c and c.sprite then return c.sprite end
  end
  return u.symbol
end

function Units.baseName(u)
  if u.classId and Symbols.classes[u.classId] then
    return Symbols.classes[u.classId].name
  end
  local def = Symbols.byId[u.symbol]
  return def and def.name or "?"
end

function Units.displayName(u)
  local name = Units.baseName(u)
  local tier = u.awakenTier or 0
  if tier >= 3 then return "三觉·" .. name end
  if tier == 2 then return "二觉·" .. name end
  if tier >= 1 then return "觉醒·" .. name end
  return name
end

function Units.levelLabel(u)
  return tostring((u and u.level) or 1) .. " 级"
end

function Units.starText(star)
  star = star or 1
  if star <= 1 then return "1 星" end
  if star == 2 then return "2 星" end
  return "3 星"
end

function Units.roleText(u)
  if u.classId and Symbols.classes[u.classId] then
    return Symbols.classes[u.classId].role
  end
  local def = Symbols.byId[u.symbol]
  return def and def.role or ""
end

function Units.stackKey(u)
  return string.format("%s|%d|%d|%s|%d",
    u.symbol or "?",
    u.level or 1,
    u.classTier or 0,
    u.classId or "-",
    u.awakenTier or 0)
end

function Units.syncDerived(u)
  if not u then return u end
  local level = u.level or 1
  local gates = Symbols.gates
  if level >= gates.class2 then
    u.star = 3
  elseif level >= gates.class1 then
    u.star = 2
  else
    u.star = 1
  end
  u.awakened = (u.awakenTier or 0) >= 1
  return u
end

function Units.computeStats(u)
  local symbol = u and u.symbol
  local def = symbol and Symbols.byId[symbol]
  if not def then
    return { hp = 1, atk = 1, period = 1, range = 40, aoe = 0, melee = true, speed = 80, scale = 1, auraRadius = 0, auraMul = 0 }
  end
  local level = math.max(1, u.level or 1)
  local growth = Symbols.growth
  local g = 1 + (level - 1) * growth.perLevel
  local hp = def.hp * g
  local atk = def.atk * g
  local period = def.period
  local melee = def.melee and true or false
  local range
  if melee then
    range = def.range or T.meleeRange
  else
    range = T.rangedRange
  end
  local aoe = def.aoe or 0
  local scale = 1 + math.min(growth.scaleCap, (level - 1) * growth.scalePerLevel)
  local speed = def.speed or 80
  local auraRadius, auraMul = 0, 0
  if symbol == "joker" then
    auraRadius, auraMul = 120, 0.25
  end
  local tauntRadius, slamEvery, multiShot, pierceMul = 0, 0, 1, 1
  local slowMul, slowTime, chargeEvery, lifesteal = 1, 0, (symbol == "cavalry" and 3) or 0, 0
  local reflect, guardRadius, guardMul, healAlly = 0, 0, 1, 0

  local c = u.classId and Symbols.classes[u.classId]
  if c then
    hp = hp * (c.hpMul or 1)
    atk = atk * (c.atkMul or 1)
    if c.periodMul then period = def.period * c.periodMul end
    if c.rangeAdd then range = range + c.rangeAdd end
    if c.aoe then aoe = c.aoe end
    if c.speedMul then speed = (def.speed or 80) * c.speedMul end
    if c.auraRadius then auraRadius = c.auraRadius end
    if c.auraMul then auraMul = c.auraMul end
    if c.tauntRadius then tauntRadius = c.tauntRadius end
    if c.slamEvery then slamEvery = c.slamEvery end
    if c.multiShot then multiShot = c.multiShot end
    if c.pierceMul then pierceMul = c.pierceMul end
    if c.slowMul then slowMul = c.slowMul end
    if c.slowTime then slowTime = c.slowTime end
    if c.chargeEvery then chargeEvery = c.chargeEvery end
    if c.lifesteal then lifesteal = c.lifesteal end
    if c.reflect then reflect = c.reflect end
    if c.guardRadius then guardRadius = c.guardRadius end
    if c.guardMul then guardMul = c.guardMul end
    if c.healAlly then healAlly = c.healAlly end
  end

  local awakenTier = u.awakenTier or 0
  local am = Symbols.awakenTiers[awakenTier]
  if am then
    hp = hp * am.hp
    atk = atk * am.atk
    scale = scale * am.scale
    if auraRadius > 0 then
      auraRadius = auraRadius + 16 * awakenTier
      auraMul = auraMul + 0.05 * awakenTier
    end
    if tauntRadius > 0 then tauntRadius = tauntRadius + 12 * awakenTier end
    if slamEvery > 2 and awakenTier >= 2 then slamEvery = slamEvery - 1 end
    if pierceMul > 1 then pierceMul = pierceMul + 0.08 * awakenTier end
    if lifesteal > 0 then lifesteal = math.min(0.75, lifesteal + 0.04 * awakenTier) end
    if slowTime > 0 then slowTime = slowTime + 0.25 * awakenTier end
    speed = speed * (1 + 0.03 * awakenTier)
  end

  return {
    hp = math.max(1, math.floor(hp + 0.5)),
    atk = math.max(1, math.floor(atk + 0.5)),
    period = period,
    range = range,
    aoe = aoe,
    melee = melee,
    speed = speed,
    scale = scale,
    auraRadius = auraRadius,
    auraMul = auraMul,
    tauntRadius = tauntRadius,
    slamEvery = slamEvery,
    multiShot = multiShot,
    pierceMul = pierceMul,
    slowMul = slowMul,
    slowTime = slowTime,
    chargeEvery = chargeEvery,
    lifesteal = lifesteal,
    reflect = reflect,
    guardRadius = guardRadius,
    guardMul = guardMul,
    healAlly = healAlly,
    color = def.color,
  }
end

function Units.applyStats(u, opts)
  opts = opts or {}
  Units.syncDerived(u)
  local s = Units.computeStats(u)
  local ratio = 1
  if opts.keepRatio and u.maxHp and u.maxHp > 0 and u.hp then
    ratio = u.hp / u.maxHp
  end
  u.maxHp = s.hp
  if opts.fill or not u.hp then
    u.hp = s.hp
  else
    u.hp = math.max(1, math.floor(s.hp * ratio + 0.5))
    if u.hp > u.maxHp then u.hp = u.maxHp end
  end
  u.atk = s.atk
  u.period = s.period
  u.range = s.range
  u.aoe = s.aoe
  u.melee = s.melee
  u.speed = s.speed
  u.visualScale = s.scale
  u.auraRadius = s.auraRadius
  u.auraMul = s.auraMul
  u.aura = (s.auraRadius or 0) > 0
  u.tauntRadius = s.tauntRadius
  u.slamEvery = s.slamEvery
  u.multiShot = s.multiShot
  u.pierceMul = s.pierceMul
  u.slowMul = s.slowMul
  u.slowTime = s.slowTime
  u.chargeEvery = s.chargeEvery
  u.lifesteal = s.lifesteal
  u.reflect = s.reflect
  u.guardRadius = s.guardRadius
  u.guardMul = s.guardMul
  u.healAlly = s.healAlly
  u.color = s.color
  u.name = Units.displayName(u)
  u.sprite = Units.spriteOf(u)
  return u
end

function Units.levelFromLegacyStar(star)
  star = star or 1
  if star >= 3 then return Symbols.gates.class2 end
  if star >= 2 then return Symbols.gates.class1 end
  return 1
end

function Units.newRecord(symbol, opts)
  opts = opts or {}
  local level = opts.level or Units.levelFromLegacyStar(opts.star)
  local classTier = opts.classTier
  if classTier == nil then
    classTier = opts.classId and 1 or 0
  end
  local awakenTier = opts.awakenTier
  if awakenTier == nil then
    awakenTier = opts.awakened and 1 or 0
  end
  local classId = opts.classId
  if classId and Symbols.classes[classId] and opts.classTier == nil then
    classTier = Symbols.classes[classId].tier or 1
  elseif (classTier or 0) >= 1 and not classId then
    local c = Symbols.classBySymbol[symbol]
    if c then classId = c.id end
  end
  local u = {
    symbol = symbol,
    level = level,
    classTier = classTier or 0,
    classId = classId,
    awakenTier = awakenTier or 0,
  }
  Units.applyStats(u, { fill = true })
  if opts.hp then
    u.hp = math.max(1, math.min(u.maxHp, opts.hp))
  end
  return u
end

function Units.copyRecord(u)
  return Units.newRecord(u.symbol, {
    level = u.level,
    classTier = u.classTier,
    classId = u.classId,
    awakenTier = u.awakenTier,
    hp = u.hp,
  })
end

function Units.canMerge(a, b)
  if not a or not b or a == b then
    return false, "无法合成"
  end
  if a.symbol == b.symbol then
    return true, "absorb"
  end
  if a.symbol == "joker" or b.symbol == "joker" then
    return true, "absorb_joker"
  end
  return false, "需要两名相同兵种，或用小丑把等级注入其他兵种"
end

function Units.pickKeep(a, b, kind)
  if kind == "absorb_joker" then
    if a.symbol == "joker" and b.symbol ~= "joker" then return b, a end
    if b.symbol == "joker" and a.symbol ~= "joker" then return a, b end
  end
  -- Click-source then click-target: the target (b) remains.
  return b, a
end

function Units.mergeInto(keep, consumed, _kind)
  local add = math.max(1, (consumed and consumed.level) or 1)
  keep.level = (keep.level or 1) + add
  Units.applyStats(keep, { fill = true })
  keep.name = Units.displayName(keep)
  keep.sprite = Units.spriteOf(keep)
  return keep
end

function Units.canClassChange(u)
  return u
    and (u.level or 1) >= Symbols.gates.class1
    and (u.classTier or 0) < 1
    and Symbols.tier1BySymbol[u.symbol] ~= nil
end

function Units.canSecondClass(u)
  if not u or (u.level or 1) < Symbols.gates.class2 then return false end
  if (u.classTier or 0) ~= 1 or not u.classId then return false end
  local kids = Symbols.tier2ByParent[u.classId]
  return kids ~= nil and #kids > 0
end

function Units.classOptions(u)
  if Units.canClassChange(u) then
    return Symbols.tier1BySymbol[u.symbol] or {}
  end
  if Units.canSecondClass(u) then
    return Symbols.tier2ByParent[u.classId] or {}
  end
  return {}
end

function Units.nextAwakenLevel(u)
  local tier = (u and u.awakenTier) or 0
  return Symbols.gates.awaken[tier + 1]
end

function Units.canAwaken(u)
  local need = Units.nextAwakenLevel(u)
  return need ~= nil and u and (u.level or 1) >= need
end

function Units.applyClass(u, classId)
  local c = classId and Symbols.classes[classId]
  if not u or not c or c.symbol ~= u.symbol then
    return nil, "无法转职"
  end
  if c.tier == 1 then
    if not Units.canClassChange(u) then
      if (u.classTier or 0) >= 1 then return nil, "已经转职" end
      return nil, "需要 " .. Symbols.gates.class1 .. " 级才能转职"
    end
  elseif c.tier == 2 then
    if not Units.canSecondClass(u) then
      if (u.classTier or 0) >= 2 then return nil, "已经二次转职" end
      if (u.classTier or 0) < 1 then return nil, "需要先完成第一次转职" end
      return nil, "需要 " .. Symbols.gates.class2 .. " 级才能二次转职"
    end
    if c.parent ~= u.classId then
      return nil, "这个进阶不属于当前职业"
    end
  else
    return nil, "无法转职"
  end
  u.classId = c.id
  u.classTier = c.tier
  Units.applyStats(u, { fill = true })
  return c
end

function Units.classChange(u, classId)
  local c = classId and Symbols.classes[classId]
  if not c or c.tier ~= 1 then
    return nil, "请选择第一次转职"
  end
  return Units.applyClass(u, classId)
end

function Units.secondClass(u, classId)
  local c = classId and Symbols.classes[classId]
  if not c or c.tier ~= 2 then
    return nil, "请选择二次转职"
  end
  return Units.applyClass(u, classId)
end

function Units.awaken(u)
  if not u then return nil, "无法觉醒" end
  local need = Units.nextAwakenLevel(u)
  if not need then return nil, "已经完成三次觉醒" end
  if (u.level or 1) < need then
    return nil, "需要 " .. need .. " 级才能觉醒"
  end
  u.awakenTier = (u.awakenTier or 0) + 1
  Units.applyStats(u, { fill = true })
  return u.awakenTier
end

function Units.isMelee(u)
  return u and u.melee
end

function Units.roleKindText(u)
  if not u then return "" end
  if u.melee then return "近战" end
  return "远程"
end

function Units.speedText(u)
  return tostring(math.floor((u and u.speed or 0) + 0.5))
end

-- Plain-language skill / passive lines for the stat panel and 图鉴.
function Units.skillLines(u)
  local lines = {}
  if not u then return lines end
  local def = Symbols.byId[u.symbol]
  if def and def.hint then
    lines[#lines + 1] = def.hint
  end
  lines[#lines + 1] = string.format(
    "%d 级：每升 1 级，生命和攻击提高。合成会把被吃掉单位的等级加进来。",
    u.level or 1
  )
  local gates = Symbols.gates
  local c = u.classId and Symbols.classes[u.classId]
  if (u.classTier or 0) >= 2 and c then
    lines[#lines + 1] = "二次转职「" .. c.name .. "」：" .. (c.hint or c.role or "")
  elseif (u.classTier or 0) >= 1 and c then
    lines[#lines + 1] = "转职「" .. c.name .. "」：" .. (c.hint or c.role or "")
    if Units.canSecondClass(u) then
      lines[#lines + 1] = "已到 " .. gates.class2 .. " 级，请选择二次转职"
    else
      lines[#lines + 1] = gates.class2 .. " 级可再选择一次转职"
    end
  elseif Units.canClassChange(u) then
    lines[#lines + 1] = "已到 " .. gates.class1 .. " 级，请选择转职"
  else
    lines[#lines + 1] = gates.class1 .. " 级可选一次转职，" .. gates.class2 .. " 级再选一次"
  end
  local awakenTier = u.awakenTier or 0
  if awakenTier >= 3 then
    lines[#lines + 1] = "三次觉醒：生命、攻击和技能都已到当前上限，带有金色光环"
  elseif awakenTier >= 1 then
    lines[#lines + 1] = "觉醒 " .. awakenTier .. " 次：生命、攻击和技能已强化，带有金色光环"
  end
  local nextAwaken = Units.nextAwakenLevel(u)
  if nextAwaken then
    if (u.level or 1) >= nextAwaken then
      lines[#lines + 1] = "已到 " .. nextAwaken .. " 级，可以觉醒"
    else
      lines[#lines + 1] = nextAwaken .. " 级可进行下一次觉醒（30 / 60 / 90）"
    end
  end
  if (u.auraRadius or 0) > 0 then
    lines[#lines + 1] = string.format(
      "光环：附近友军攻击 +%d%%，范围 %d",
      math.floor((u.auraMul or 0) * 100 + 0.5),
      math.floor(u.auraRadius + 0.5)
    )
  end
  if (u.tauntRadius or 0) > 0 then
    lines[#lines + 1] = "嘲讽附近敌人，迫使他们先攻击自己"
  end
  if (u.slamEvery or 0) > 0 then
    lines[#lines + 1] = "每 " .. tostring(u.slamEvery) .. " 次攻击震地溅射"
  end
  if (u.multiShot or 1) > 1 then
    lines[#lines + 1] = "攻击时会向第二个目标再射一箭"
  end
  if (u.pierceMul or 1) > 1 then
    lines[#lines + 1] = string.format("对高生命敌人额外伤害（×%.2f）", u.pierceMul)
  end
  if (u.slowTime or 0) > 0 then
    lines[#lines + 1] = "命中时减速敌人"
  end
  if (u.chargeEvery or 0) > 0 then
    lines[#lines + 1] = "每 " .. tostring(u.chargeEvery) .. " 次攻击冲锋"
  end
  if (u.lifesteal or 0) > 0 then
    lines[#lines + 1] = string.format("攻击吸取生命（%d%%）", math.floor(u.lifesteal * 100 + 0.5))
  end
  if (u.reflect or 0) > 0 then
    lines[#lines + 1] = string.format("受击反伤（%d%%）", math.floor(u.reflect * 100 + 0.5))
  end
  if (u.guardRadius or 0) > 0 then
    lines[#lines + 1] = string.format(
      "护卫：附近友军受到的伤害降到 %d%%",
      math.floor((u.guardMul or 1) * 100 + 0.5)
    )
  end
  if (u.healAlly or 0) > 0 then
    lines[#lines + 1] = "攻击时治疗附近受伤最重的友军"
  end
  -- Deduplicate identical lines (hint may already mention a skill).
  local seen, out = {}, {}
  for _, line in ipairs(lines) do
    if line ~= "" and not seen[line] then
      seen[line] = true
      out[#out + 1] = line
    end
  end
  return out
end

function Units.codexEntries()
  local entries = {}
  for _, def in ipairs(Symbols.list) do
    local t1 = Symbols.tier1BySymbol[def.id] or {}
    local names = {}
    for _, c in ipairs(t1) do
      names[#names + 1] = c.name
    end
    local e = {
      id = def.id,
      name = def.name,
      role = def.role,
      hint = def.hint,
      rarityName = def.rarityName,
      className = (#names > 0) and table.concat(names, " / ") or nil,
      classRole = t1[1] and t1[1].role or nil,
      classHint = t1[1] and t1[1].hint or nil,
      sprite = def.id,
      classSprite = t1[1] and t1[1].sprite or def.id,
      classSprite2 = t1[2] and t1[2].sprite or nil,
      options = t1,
    }
    e.star1 = "吸收相同单位或小丑来升级。" .. (def.hint or def.role)
    e.star2 = Symbols.gates.class1 .. " 级：从两个职业里选一个。"
    e.star3 = Symbols.gates.class2 .. " 级：按所选职业再选一次进阶。"
    if #names > 0 then
      e.classPath = Symbols.gates.class1 .. " 级可选「" .. table.concat(names, "」或「") .. "」。"
        .. Symbols.gates.class2 .. " 级按所选职业再选一次进阶。"
    else
      e.classPath = "该兵种没有转职。"
    end
    e.awakenPath = "觉醒门槛 " .. table.concat(Symbols.gates.awaken, " / ")
      .. " 级。每次觉醒强化生命、攻击和技能，并带有金色光环。合成本身不会直接觉醒。"
    entries[#entries + 1] = e
  end
  return entries
end

return Units
