-- PVFX Foundry 1.3.0 strict/grid sheets used by the mage.
-- VFX from PVFX Foundry by Pixel VFX Studio.
-- https://nerijs.itch.io/pvfx-foundry
-- CC0 1.0. Only the sheets this game draws are embedded.
local Pvfx = {}

Pvfx.clips = {
  ["arcane/arcane-cast"] = { file = "assets/vfx/pvfx/arcane-cast.png", w = 64, h = 64, px = 32, py = 34, n = 13, ms = 70, loop = false },
  ["explosions/arcane-burst"] = { file = "assets/vfx/pvfx/arcane-burst.png", w = 72, h = 72, px = 36, py = 38, n = 20, ms = 65, loop = false },
  ["fire/fire-cast"] = { file = "assets/vfx/pvfx/fire-cast.png", w = 64, h = 64, px = 32, py = 38, n = 15, ms = 60, loop = false },
  ["fire/flame-ring"] = { file = "assets/vfx/pvfx/flame-ring.png", w = 112, h = 80, px = 56, py = 60, n = 17, ms = 70, loop = false },
  ["fire/phoenix-burst"] = { file = "assets/vfx/pvfx/phoenix-burst.png", w = 128, h = 112, px = 64, py = 84, n = 22, ms = 70, loop = false },
  ["ice/blizzard"] = { file = "assets/vfx/pvfx/blizzard.png", w = 80, h = 56, px = 40, py = 50, n = 16, ms = 70, loop = true },
  ["ice/frost-nova"] = { file = "assets/vfx/pvfx/frost-nova.png", w = 120, h = 76, px = 60, py = 50, n = 18, ms = 80, loop = false },
  ["ice/ice-cast"] = { file = "assets/vfx/pvfx/ice-cast.png", w = 64, h = 64, px = 32, py = 28, n = 16, ms = 60, loop = false },
  ["ice/ice-shatter"] = { file = "assets/vfx/pvfx/ice-shatter.png", w = 100, h = 64, px = 50, py = 54, n = 23, ms = 70, loop = false },
  ["ice/ice-spike"] = { file = "assets/vfx/pvfx/ice-spike.png", w = 96, h = 80, px = 46, py = 68, n = 26, ms = 70, loop = false },
  ["ice/icicle-rain"] = { file = "assets/vfx/pvfx/icicle-rain.png", w = 160, h = 104, px = 80, py = 92, n = 25, ms = 70, loop = false },
  ["projectiles/arcane-bolt-flight"] = { file = "assets/vfx/pvfx/arcane-bolt-flight.png", w = 68, h = 32, px = 50, py = 16, n = 8, ms = 60, loop = true },
  ["projectiles/arcane-bolt-impact"] = { file = "assets/vfx/pvfx/arcane-bolt-impact.png", w = 66, h = 64, px = 40, py = 32, n = 15, ms = 60, loop = false },
  ["projectiles/fireball-flight"] = { file = "assets/vfx/pvfx/fireball-flight.png", w = 72, h = 32, px = 58, py = 16, n = 6, ms = 70, loop = true },
  ["projectiles/fireball-impact"] = { file = "assets/vfx/pvfx/fireball-impact.png", w = 64, h = 56, px = 42, py = 32, n = 13, ms = 70, loop = false },
  ["projectiles/ice-shard-flight"] = { file = "assets/vfx/pvfx/ice-shard-flight.png", w = 68, h = 32, px = 50, py = 16, n = 6, ms = 70, loop = true },
  ["projectiles/ice-shard-impact"] = { file = "assets/vfx/pvfx/ice-shard-impact.png", w = 70, h = 66, px = 48, py = 31, n = 14, ms = 70, loop = false },
}

function Pvfx.duration(id)
  local c = Pvfx.clips[id]
  if not c then return 0.4 end
  local ms
  if type(c.ms) == "number" then
    ms = c.ms * c.n
  else
    ms = 0
    for _, d in ipairs(c.ms) do ms = ms + d end
  end
  if ms < 1 then ms = 400 end
  return ms / 1000
end

-- Visual scale is an integer. Gameplay radii are not derived from it.
Pvfx.mage = {
  basic = { flight = "projectiles/arcane-bolt-flight", impact = "projectiles/arcane-bolt-impact", cast = "arcane/arcane-cast", scale = 1 },
  frost = { sheet = "ice/frost-nova", scale = 1, layers = { { id = "ice/ice-spike", scale = 1 } }, cast = "ice/ice-cast" },
  blizzard = { sheet = "ice/blizzard", scale = 2, layers = { { id = "ice/icicle-rain", scale = 1 } }, cast = "ice/ice-cast" },
  lance = { flight = "projectiles/ice-shard-flight", impact = "projectiles/ice-shard-impact", scale = 1, layers = { { id = "ice/ice-shatter", scale = 1 } }, cast = "ice/ice-cast" },
  blaze = { sheet = "fire/flame-ring", scale = 1, cast = "fire/fire-cast" },
  core = { sheet = "fire/phoenix-burst", scale = 2, cast = "fire/fire-cast" },
  cinder = { flight = "projectiles/fireball-flight", impact = "projectiles/fireball-impact", scale = 1, cast = "fire/fire-cast" },
  splash = { sheet = "explosions/arcane-burst", scale = 1 },
}

function Pvfx.span(spec)
  local life = 0.4
  if not spec then return life end
  local ids = {}
  if spec.sheet then ids[#ids + 1] = spec.sheet end
  if spec.flight then ids[#ids + 1] = spec.flight end
  if spec.impact then ids[#ids + 1] = spec.impact end
  if spec.cast then ids[#ids + 1] = spec.cast end
  if spec.layers then
    for _, layer in ipairs(spec.layers) do
      ids[#ids + 1] = layer.id or layer
    end
  end
  for _, id in ipairs(ids) do
    life = math.max(life, Pvfx.duration(id))
  end
  return life
end

local Kit = require "src.pvfx_kit"
for id, clip in pairs(Kit.clips) do
  Pvfx.clips[id] = clip
end
Pvfx.basics = Kit.basics
Pvfx.skills = Kit.skills
Pvfx.shots = Kit.shots
Pvfx.basicOf = Kit.basicOf

return Pvfx
