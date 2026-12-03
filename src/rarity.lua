-- Soldier rarity for this prototype. Weights are original, not taken from another game.
local Rarity = {}

Rarity.order = { "common", "fine", "rare", "legend" }
Rarity.name = {
  common = "普通",
  fine = "高级",
  rare = "稀有",
  legend = "传说",
}
-- Fresh unit level. Legend stays under the level-6 class-change prompt.
Rarity.level = { common = 1, fine = 2, rare = 3, legend = 5 }
-- Extra multiplier on top of the level curve.
Rarity.stat = { common = 1, fine = 1.08, rare = 1.18, legend = 1.35 }
Rarity.pity = 24
Rarity.color = {
  common = { 0.62, 0.54, 0.36 },
  fine = { 0.35, 0.66, 1.00 },
  rare = { 0.74, 0.40, 0.98 },
  legend = { 1.00, 0.82, 0.28 },
}

function Rarity.weights(cores)
  cores = cores or {}
  local w = { common = 72, fine = 20, rare = 7, legend = 1 }
  if cores.finedrum then
    w.fine = w.fine + 12
    w.common = w.common - 12
  end
  if cores.purple then
    w.rare = w.rare + 6
    w.common = w.common - 6
  end
  if w.common < 1 then w.common = 1 end
  return w
end

function Rarity.total(cores)
  local w = Rarity.weights(cores)
  return w.common + w.fine + w.rare + w.legend, w
end

function Rarity.rateLines(cores)
  local total, w = Rarity.total(cores)
  local lines = {}
  for _, id in ipairs(Rarity.order) do
    local pct = math.floor(w[id] / total * 100 + 0.5)
    lines[#lines + 1] = Rarity.name[id] .. "  " .. pct .. "%"
  end
  return lines
end

function Rarity.roll(cores, rng)
  rng = rng or love.math.random
  local total, w = Rarity.total(cores)
  local r = rng() * total
  local acc = 0
  for _, id in ipairs(Rarity.order) do
    acc = acc + w[id]
    if r <= acc then return id end
  end
  return "common"
end

function Rarity.rank(id)
  for i, v in ipairs(Rarity.order) do
    if v == id then return i end
  end
  return 1
end

function Rarity.higher(a, b)
  if Rarity.rank(b) > Rarity.rank(a) then return b end
  return a or "common"
end

function Rarity.bump(id)
  local i = Rarity.rank(id)
  return Rarity.order[math.min(#Rarity.order, i + 1)]
end

return Rarity
