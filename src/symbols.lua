local U = require "src.utils"

local Symbols = {}

-- Payout is gold awarded for one winning line of this symbol.
-- Weight is the relative chance to appear on a reel cell.
Symbols.list = {
  -- range for melee is short; ranged range is applied at runtime as 40% of the field width.
  { id = "shield",  name = "盾",     rarity = "common", rarityName = "普通", payout = 60,  weight = 28, color = {0.38, 0.64, 0.95}, role = "前排坦克", hp = 220, atk = 8,  period = 1.10, range = 58, aoe = 0,  melee = true,  speed = 72,  hint = "高生命，开战时会自动靠前挡伤害" },
  { id = "spear",   name = "矛",     rarity = "common", rarityName = "普通", payout = 60,  weight = 28, color = {0.95, 0.58, 0.26}, role = "近战输出", hp = 110, atk = 18, period = 0.85, range = 62, aoe = 0,  melee = true,  speed = 88,  hint = "前排近战，稳定输出" },
  { id = "bow",     name = "弓",     rarity = "common", rarityName = "普通", payout = 60,  weight = 26, color = {0.40, 0.80, 0.46}, role = "后排远程", hp = 70,  atk = 16, period = 0.90, range = 0,  aoe = 0,  melee = false, speed = 80,  hint = "后排远程，攻击范围为战场宽度的 40%" },
  { id = "mage",    name = "法师",   rarity = "medium", rarityName = "中等", payout = 140, weight = 12, color = {0.72, 0.46, 0.96}, role = "范围魔法", hp = 64,  atk = 15, period = 1.30, range = 0,  aoe = 58, melee = false, speed = 74,  hint = "后排施法，命中时溅射周围敌人" },
  { id = "cavalry", name = "骑兵",   rarity = "medium", rarityName = "中等", payout = 140, weight = 11, color = {0.90, 0.34, 0.36}, role = "快速突击", hp = 95,  atk = 20, period = 0.62, range = 64, aoe = 0,  melee = true,  speed = 128, hint = "攻速快，每三次攻击会冲锋暴击" },
  { id = "duelist", name = "决斗者", rarity = "rare",   rarityName = "稀有", payout = 320, weight = 5,  color = {0.96, 0.80, 0.28}, role = "高伤脆皮", hp = 72,  atk = 34, period = 0.72, range = 60, aoe = 0,  melee = true,  speed = 102, hint = "伤害很高，但比较怕挨打" },
  { id = "joker",   name = "小丑",   rarity = "wild",   rarityName = "百搭", payout = 800, weight = 4,  color = {0.95, 0.32, 0.68}, role = "光环支援", hp = 80,  atk = 9,  period = 1.00, range = 0,  aoe = 0,  melee = false, speed = 84,  hint = "为附近友军提升 25% 攻击；合成进其他兵种时，会把自身等级注入对方" },
}

Symbols.byId = {}
for _, s in ipairs(Symbols.list) do
  Symbols.byId[s.id] = s
end

Symbols.order = {}
for _, s in ipairs(Symbols.list) do
  Symbols.order[#Symbols.order + 1] = s.id
end

local totalWeight = 0
for _, s in ipairs(Symbols.list) do
  totalWeight = totalWeight + s.weight
end

function Symbols.randomId()
  local r = love.math.random() * totalWeight
  local acc = 0
  for _, s in ipairs(Symbols.list) do
    acc = acc + s.weight
    if r <= acc then return s.id end
  end
  return Symbols.list[1].id
end

function Symbols.isWild(id)
  return id == "joker"
end

-- Returns the winning symbol id for a 3-cell line, or nil.
function Symbols.lineWinner(a, b, c)
  local cells = {a, b, c}
  local base = nil
  for i = 1, 3 do
    if not Symbols.isWild(cells[i]) then
      if base == nil then
        base = cells[i]
      elseif cells[i] ~= base then
        return nil
      end
    end
  end
  if base == nil then
    return "joker"
  end
  return base
end

local function poly(mode, pts)
  love.graphics.polygon(mode, pts)
end

-- Icons are designed in a 64x64 space, then scaled into the tile.
local ICONS = {}

function ICONS.shield()
  local pts = {32, 6, 54, 14, 54, 34, 32, 58, 10, 34, 10, 14}
  love.graphics.setColor(0.18, 0.32, 0.55, 1)
  love.graphics.polygon("fill", 32, 9, 52, 16, 52, 34, 32, 55, 12, 34, 12, 16)
  love.graphics.setColor(0.62, 0.82, 1.0, 1)
  love.graphics.polygon("fill", pts)
  love.graphics.setColor(0.22, 0.40, 0.70, 1)
  love.graphics.setLineWidth(2.2)
  love.graphics.polygon("line", pts)
  love.graphics.setColor(0.95, 0.97, 1, 0.95)
  love.graphics.setLineWidth(2.4)
  love.graphics.line(32, 16, 32, 46)
  love.graphics.line(20, 28, 44, 28)
end

function ICONS.spear()
  love.graphics.setColor(0.55, 0.32, 0.12, 1)
  love.graphics.setLineWidth(4.2)
  love.graphics.line(32, 18, 32, 56)
  love.graphics.setColor(0.98, 0.86, 0.45, 1)
  love.graphics.polygon("fill", 32, 4, 40, 20, 32, 17, 24, 20)
  love.graphics.setColor(0.85, 0.55, 0.18, 1)
  love.graphics.setLineWidth(2)
  love.graphics.polygon("line", 32, 4, 40, 20, 32, 17, 24, 20)
  love.graphics.setColor(0.75, 0.75, 0.80, 1)
  love.graphics.setLineWidth(3)
  love.graphics.line(24, 22, 40, 22)
  love.graphics.setColor(0.95, 0.70, 0.30, 1)
  love.graphics.circle("fill", 32, 56, 3.2)
end

function ICONS.bow()
  love.graphics.setLineWidth(3.2)
  love.graphics.setColor(0.30, 0.55, 0.28, 1)
  love.graphics.arc("line", "open", 28, 32, 22, -1.15, 1.15)
  love.graphics.setColor(0.55, 0.95, 0.55, 1)
  love.graphics.arc("line", "open", 28, 32, 20, -1.15, 1.15)
  love.graphics.setColor(0.92, 0.95, 0.85, 0.9)
  love.graphics.setLineWidth(1.6)
  love.graphics.line(28 + math.cos(-1.15) * 20, 32 + math.sin(-1.15) * 20,
                     28 + math.cos(1.15) * 20, 32 + math.sin(1.15) * 20)
  love.graphics.setColor(0.95, 0.90, 0.55, 1)
  love.graphics.setLineWidth(2)
  love.graphics.line(16, 32, 58, 32)
  love.graphics.polygon("fill", 58, 32, 50, 28, 50, 36)
end

function ICONS.mage()
  love.graphics.setColor(0.35, 0.18, 0.48, 1)
  love.graphics.polygon("fill", 32, 6, 54, 34, 10, 34)
  love.graphics.setColor(0.82, 0.58, 1.0, 1)
  love.graphics.polygon("fill", 32, 8, 50, 32, 14, 32)
  love.graphics.setColor(0.55, 0.30, 0.70, 1)
  love.graphics.setLineWidth(2)
  love.graphics.polygon("line", 32, 8, 50, 32, 14, 32)
  love.graphics.setColor(0.98, 0.85, 0.40, 1)
  love.graphics.circle("fill", 32, 8, 3.4)
  love.graphics.setColor(0.98, 0.75, 1.0, 1)
  love.graphics.circle("fill", 32, 46, 9)
  love.graphics.setColor(0.70, 0.35, 0.95, 0.55)
  love.graphics.circle("line", 32, 46, 13)
  love.graphics.setColor(1, 1, 1, 0.85)
  love.graphics.circle("fill", 29, 43, 2.2)
end

function ICONS.cavalry()
  -- Gold horseshoe: instantly readable at both tile and paytable sizes.
  local function shoe(ox, oy, radius, width, color)
    love.graphics.setColor(color)
    love.graphics.setLineWidth(width)
    love.graphics.setLineJoin("bevel")
    love.graphics.setLineStyle("smooth")
    love.graphics.arc("line", "open", 32 + ox, 28 + oy, radius, math.rad(45), math.rad(315))
  end
  shoe(1, 2, 16, 9.5, {0.45, 0.22, 0.06, 1})
  shoe(0, 0, 16, 8, {0.98, 0.82, 0.28, 1})
  -- Open ends (the two prongs)
  love.graphics.setColor(0.98, 0.82, 0.28, 1)
  love.graphics.circle("fill", 32 + 16 * math.cos(math.rad(45)), 28 + 16 * math.sin(math.rad(45)), 4)
  love.graphics.circle("fill", 32 + 16 * math.cos(math.rad(315)), 28 + 16 * math.sin(math.rad(315)), 4)
  -- Nail holes
  love.graphics.setColor(0.40, 0.20, 0.05, 1)
  for a = 70, 290, 40 do
    local rad = math.rad(a)
    love.graphics.circle("fill", 32 + math.cos(rad) * 16, 28 + math.sin(rad) * 16, 1.7)
  end
  love.graphics.setLineWidth(1)
end

function ICONS.duelist()
  local function sword(ang, x, y)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.rotate(ang)
    love.graphics.setColor(0.75, 0.58, 0.16, 1)
    love.graphics.rectangle("fill", -2.2, 10, 4.4, 16, 1, 1)
    love.graphics.setColor(0.95, 0.88, 0.55, 1)
    love.graphics.polygon("fill", 0, -28, 5, 10, -5, 10)
    love.graphics.setColor(0.85, 0.70, 0.25, 1)
    love.graphics.setLineWidth(2.6)
    love.graphics.line(-9, 10, 9, 10)
    love.graphics.setColor(0.95, 0.80, 0.30, 1)
    love.graphics.circle("fill", 0, 26, 3)
    love.graphics.pop()
  end
  sword(-0.7, 32, 36)
  sword(0.7, 32, 36)
  love.graphics.setColor(1, 0.95, 0.6, 0.9)
  love.graphics.circle("fill", 32, 20, 2.2)
end

function ICONS.joker()
  -- Jester hat + diamond face.
  love.graphics.setColor(0.45, 0.12, 0.40, 1)
  love.graphics.polygon("fill", 32, 28, 10, 12, 18, 30)
  love.graphics.polygon("fill", 32, 28, 54, 12, 46, 30)
  love.graphics.setColor(0.95, 0.30, 0.55, 1)
  love.graphics.polygon("fill", 32, 26, 12, 10, 20, 28)
  love.graphics.setColor(0.40, 0.75, 1.0, 1)
  love.graphics.polygon("fill", 32, 26, 52, 10, 44, 28)
  love.graphics.setColor(0.98, 0.82, 0.20, 1)
  love.graphics.circle("fill", 12, 10, 3.4)
  love.graphics.circle("fill", 52, 10, 3.4)
  love.graphics.circle("fill", 32, 6, 3.4)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.circle("fill", 32, 40, 14)
  love.graphics.setColor(0.20, 0.10, 0.18, 1)
  love.graphics.circle("fill", 27, 37, 2.1)
  love.graphics.circle("fill", 37, 37, 2.1)
  love.graphics.setLineWidth(1.8)
  love.graphics.arc("line", "open", 32, 42, 6, 0.3, math.pi - 0.3)
end

local function drawIconInBox(id, x, y, w, h, alpha)
  local fn = ICONS[id]
  if not fn then return end
  local s = math.min(w, h) / 64
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.scale(s, s)
  -- Slightly fade by multiplying current? We set colors inside. Use a canvas? Too heavy.
  -- Instead wrap with a multiply via setColor after is hard. Draw opaque; caller handles overall tile alpha.
  love.graphics.setBlendMode("alpha")
  fn()
  love.graphics.pop()
  love.graphics.setLineWidth(1)
end

function Symbols.drawTile(id, x, y, size, opts)
  opts = opts or {}
  local def = Symbols.byId[id]
  if not def then return end
  local alpha = opts.alpha or 1
  local highlight = opts.highlight or 0
  local r = math.max(8, size * 0.10)

  -- Drop shadow
  if not opts.flat then
    love.graphics.setColor(0, 0, 0, 0.35 * alpha)
    U.rr("fill", x + 3, y + 4, size, size, r)
  end

  -- Tile body
  local c = def.color
  local dim = opts.dim or 0.22
  love.graphics.setColor(c[1] * dim, c[2] * dim, c[3] * dim, 0.96 * alpha)
  U.rr("fill", x, y, size, size, r)

  -- Soft vertical sheen
  love.graphics.setColor(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 0.35 * alpha)
  U.rr("fill", x + 3, y + 3, size - 6, size * 0.42, r)

  -- Highlight pulse
  if highlight > 0 then
    love.graphics.setColor(T_gold(highlight * 0.55 * alpha))
    U.rr("fill", x, y, size, size, r)
  end

  -- Icon area (use the full tile when the label is hidden)
  local labelH = opts.noLabel and 0 or math.max(18, size * 0.22)
  local iconPad = size * 0.08
  local iconY = y + iconPad
  local iconH = size - labelH - iconPad * (opts.noLabel and 2 or 1.2)
  love.graphics.push("all")
  -- scissor around icon? not necessary
  -- Because icon functions set their own RGB, we draw onto a canvas when alpha < 1 or just accept it.
  if alpha < 0.99 then
    -- draw slightly faded by overlaying the tile color after? We'll use a simple approach:
    -- skip special case; blur copies already pass lower visual weight via smaller size/offset.
  end
  drawIconInBox(id, x + iconPad, iconY, size - iconPad * 2, iconH, alpha)
  love.graphics.pop()

  -- Label bar
  if not opts.noLabel then
    love.graphics.setColor(0, 0, 0, 0.40 * alpha)
    U.rr("fill", x + 4, y + size - labelH - 2, size - 8, labelH, 6)
    local Fonts = require "src.fonts"
    local font = (size >= 90) and Fonts.label or Fonts.smallB
    love.graphics.setFont(font)
    love.graphics.setColor(0.97, 0.95, 0.88, alpha)
    love.graphics.printf(def.name, x, y + size - labelH - 2 + (labelH - font:getHeight()) * 0.5, size, "center")
  end

  -- Rim
  love.graphics.setLineWidth(opts.rim or 2)
  love.graphics.setColor(c[1], c[2], c[3], 0.85 * alpha)
  U.rr("line", x + 1, y + 1, size - 2, size - 2, r)
  if highlight > 0 then
    love.graphics.setLineWidth(3)
    love.graphics.setColor(1, 0.92, 0.45, highlight * alpha)
    U.rr("line", x + 2, y + 2, size - 4, size - 4, r)
  end
  love.graphics.setLineWidth(1)
end

function T_gold(a)
  return 0.93, 0.76, 0.30, a or 1
end

function Symbols.drawMini(id, x, y, size)
  local ok, Sprites = pcall(require, "src.sprites")
  if ok and Sprites and Sprites.ready and Sprites.drawPortrait(id, x, y, size) then
    return
  end
  Symbols.drawTile(id, x, y, size, {flat = true, noLabel = true, rim = 1.5})
end

-- Level is the power axis. Stars are only a display band derived from level
-- (1–5 one star, 6–13 two stars, 14+ three stars). These gates are the
-- thresholds Remi asked for. The public Slotbound 100 third-awaken figure
-- is not used.
Symbols.growth = {
  perLevel = 0.08,
  scalePerLevel = 0.012,
  scaleCap = 0.28,
}
-- A small body bump only. The real awaken reward is the skill picked in
-- src/imprints.lua, not this multiplier.
Symbols.awakenTiers = {
  [1] = { hp = 1.08, atk = 1.06, scale = 1.03 },
  [2] = { hp = 1.14, atk = 1.10, scale = 1.05 },
  [3] = { hp = 1.20, atk = 1.14, scale = 1.07 },
}
Symbols.gates = {
  class1 = 6,
  class2 = 14,
  awaken = { 30, 60, 90 },
}

-- Two tier-1 jobs per species, and two tier-2 jobs under each.
-- See src/classes.lua. These names are the prototype's own.
local ClassData = require "src.classes"
Symbols.classes = ClassData.byId
Symbols.classList = ClassData.list
Symbols.classBySymbol = {}
Symbols.tier1BySymbol = {}
Symbols.tier2ByParent = {}
for _, c in ipairs(Symbols.classList) do
  if c.tier == 1 then
    local bucket = Symbols.tier1BySymbol[c.symbol]
    if not bucket then
      bucket = {}
      Symbols.tier1BySymbol[c.symbol] = bucket
    end
    bucket[#bucket + 1] = c
    if not Symbols.classBySymbol[c.symbol] then
      Symbols.classBySymbol[c.symbol] = c
    end
  elseif c.tier == 2 and c.parent then
    local bucket = Symbols.tier2ByParent[c.parent]
    if not bucket then
      bucket = {}
      Symbols.tier2ByParent[c.parent] = bucket
    end
    bucket[#bucket + 1] = c
  end
end

return Symbols
