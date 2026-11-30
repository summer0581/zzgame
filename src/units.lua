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
  if u.awakened then
    return "觉醒·" .. name
  end
  return name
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
  return string.format("%s|%d|%s|%s",
    u.symbol or "?",
    u.star or 1,
    u.classId or "-",
    u.awakened and "a" or "n")
end

function Units.computeStats(symbol, star, classId, awakened)
  local def = Symbols.byId[symbol]
  if not def then
    return { hp = 1, atk = 1, period = 1, range = 40, aoe = 0, melee = true, speed = 80, scale = 1, auraRadius = 0, auraMul = 0 }
  end
  local sm = Symbols.starMul[star or 1] or Symbols.starMul[1]
  local hp = def.hp * sm.hp
  local atk = def.atk * sm.atk
  local period = def.period
  local melee = def.melee and true or false
  local range
  if melee then
    range = def.range or T.meleeRange
  else
    range = T.rangedRange
  end
  local aoe = def.aoe or 0
  local scale = sm.scale
  local speed = def.speed or 80
  local auraRadius, auraMul = 0, 0
  if symbol == "joker" then
    auraRadius, auraMul = 120, 0.25
  end
  local tauntRadius, slamEvery, multiShot, pierceMul = 0, 0, 1, 1
  local slowMul, slowTime, chargeEvery, lifesteal = 1, 0, (symbol == "cavalry" and 3) or 0, 0

  local c = classId and Symbols.classes[classId]
  if c then
    hp = hp * (c.hpMul or 1)
    atk = atk * (c.atkMul or 1)
    if c.periodMul then period = period * c.periodMul end
    if c.rangeAdd then range = range + c.rangeAdd end
    if c.aoe then aoe = c.aoe end
    if c.speedMul then speed = speed * c.speedMul end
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
  end

  if awakened then
    local am = Symbols.awakenMul
    hp = hp * am.hp
    atk = atk * am.atk
    scale = scale * am.scale
    if auraRadius > 0 then
      auraRadius = auraRadius + 40
      auraMul = auraMul + 0.10
    end
    speed = speed * 1.06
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
    color = def.color,
  }
end

function Units.applyStats(u, opts)
  opts = opts or {}
  local s = Units.computeStats(u.symbol, u.star or 1, u.classId, u.awakened)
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
  u.color = s.color
  u.name = Units.displayName(u)
  u.sprite = Units.spriteOf(u)
  return u
end

function Units.newRecord(symbol, opts)
  opts = opts or {}
  local u = {
    symbol = symbol,
    star = opts.star or 1,
    classId = opts.classId,
    awakened = opts.awakened and true or false,
  }
  Units.applyStats(u, { fill = true })
  if opts.hp then
    u.hp = math.max(1, math.min(u.maxHp, opts.hp))
  end
  return u
end

function Units.copyRecord(u)
  return Units.newRecord(u.symbol, {
    star = u.star,
    classId = u.classId,
    awakened = u.awakened,
    hp = u.hp,
  })
end

function Units.identical(a, b)
  if not a or not b then return false end
  return a.symbol == b.symbol
    and (a.star or 1) == (b.star or 1)
    and (a.classId or false) == (b.classId or false)
    and (not a.awakened)
    and (not b.awakened)
end

function Units.canMerge(a, b)
  if not a or not b or a == b then
    return false, "无法合成"
  end
  if a.awakened or b.awakened then
    return false, "已觉醒的单位不能再合成"
  end
  local function isJoker(u)
    return u.symbol == "joker"
  end
  local function classed3(u)
    return (u.star or 1) == 3 and u.classId
  end
  -- 3-star class-changed unit + a joker → awaken the class-changed unit.
  if (isJoker(a) and classed3(b)) or (isJoker(b) and classed3(a)) then
    -- If they are also identical 3-star jokers, the pair rule also applies;
    -- either way the result is an awakened joker / fate-fool.
    return true, "awaken_joker"
  end
  if Units.identical(a, b) then
    if (a.star or 1) < 3 then
      return true, "upgrade"
    end
    return true, "awaken_pair"
  end
  return false, "需要两名相同星级的相同单位，或把小丑与转职后的 3 星合成"
end

function Units.pickKeep(a, b, kind)
  if kind == "awaken_joker" then
    -- Prefer the 3-star class-changed non-joker; otherwise the 3-star classed one.
    if (a.star or 1) == 3 and a.classId and a.symbol ~= "joker" then return a, b end
    if (b.star or 1) == 3 and b.classId and b.symbol ~= "joker" then return b, a end
    if (a.star or 1) == 3 and a.classId then return a, b end
    if (b.star or 1) == 3 and b.classId then return b, a end
    return b, a
  end
  -- Click-source then click-target: the target (b) remains.
  return b, a
end

function Units.mergeInto(keep, _consumed, kind)
  if kind == "upgrade" then
    keep.star = (keep.star or 1) + 1
    Units.applyStats(keep, { fill = true })
  elseif kind == "awaken_pair" or kind == "awaken_joker" then
    keep.awakened = true
    -- If a 3-star unclassed pair awakens, they stay unclassed (can still class-change later).
    Units.applyStats(keep, { fill = true })
  end
  keep.name = Units.displayName(keep)
  keep.sprite = Units.spriteOf(keep)
  return keep
end

function Units.canClassChange(u)
  return u and (u.star or 1) >= 3 and not u.classId and Symbols.classBySymbol[u.symbol] ~= nil
end

function Units.classChange(u)
  local c = Symbols.classBySymbol[u.symbol]
  if not c then return nil, "该单位无法转职" end
  if not Units.canClassChange(u) then
    if u.classId then return nil, "已经转职" end
    return nil, "需要 3 星才能转职"
  end
  u.classId = c.id
  Units.applyStats(u, { fill = true })
  return c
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
  local star = u.star or 1
  if star == 2 then
    lines[#lines + 1] = "2 星：生命和攻击提升，体型更大"
  elseif star >= 3 then
    lines[#lines + 1] = "3 星：生命和攻击再次提升，体型更大"
  end
  if u.classId and Symbols.classes[u.classId] then
    local c = Symbols.classes[u.classId]
    lines[#lines + 1] = "转职「" .. c.name .. "」：" .. (c.hint or c.role or "")
  elseif Units.canClassChange(u) then
    local c = Units.classForSymbol(u.symbol)
    if c then
      lines[#lines + 1] = "可转职为「" .. c.name .. "」"
    end
  elseif (u.star or 1) < 3 then
    local c = Units.classForSymbol(u.symbol)
    if c then
      lines[#lines + 1] = "升到 3 星后可转职为「" .. c.name .. "」"
    end
  end
  if u.awakened then
    lines[#lines + 1] = "觉醒：生命和攻击大幅提升，带有金色光环，体型更大"
  elseif u.classId then
    lines[#lines + 1] = "与小丑合成，或与另一名相同的 3 星合成，即可觉醒"
  elseif (u.star or 1) == 3 then
    lines[#lines + 1] = "两名相同 3 星合成可觉醒；转职后再与小丑合成也可觉醒"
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
    local c = Symbols.classBySymbol[def.id]
    local e = {
      id = def.id,
      name = def.name,
      role = def.role,
      hint = def.hint,
      rarityName = def.rarityName,
      className = c and c.name or nil,
      classRole = c and c.role or nil,
      classHint = c and c.hint or nil,
      sprite = def.id,
      classSprite = c and c.sprite or def.id,
    }
    e.star1 = "1 星：基础形态。 " .. (def.hint or def.role)
    e.star2 = "2 星：生命和攻击提升，体型更大。"
    e.star3 = "3 星：生命和攻击再次提升，体型更大。到达 3 星后可以转职。"
    if c then
      e.classPath = "转职为「" .. c.name .. "」：" .. (c.hint or c.role)
    else
      e.classPath = "该兵种没有转职。"
    end
    e.awakenPath = "觉醒：把转职后的 3 星与小丑合成，或把两名相同的 3 星合成。觉醒后生命和攻击大幅提升，带有金色光环，体型更大。"
    entries[#entries + 1] = e
  end
  return entries
end

return Units
