-- Other classes' PVFX Foundry 1.3.0 strict/grid sheets.
-- VFX from PVFX Foundry by Pixel VFX Studio.
-- https://nerijs.itch.io/pvfx-foundry
-- Mage sheets stay in src/pvfx.lua and are not retuned here.
local Kit = {}
Kit.clips = {
  ["melee/shield-bash"] = { file = "assets/vfx/pvfx/shield-bash.png", w = 72, h = 52, px = 14, py = 28, n = 16, ms = 60, loop = false },
  ["melee/spear-thrust"] = { file = "assets/vfx/pvfx/spear-thrust.png", w = 72, h = 32, px = 12, py = 16, n = 10, ms = 60, loop = false },
  ["melee/hammer-smash"] = { file = "assets/vfx/pvfx/hammer-smash.png", w = 84, h = 56, px = 44, py = 44, n = 15, ms = 60, loop = false },
  ["melee/quickdraw-slash"] = { file = "assets/vfx/pvfx/quickdraw-slash.png", w = 104, h = 64, px = 52, py = 32, n = 11, ms = 70, loop = false },
  ["melee/dagger-slash"] = { file = "assets/vfx/pvfx/dagger-slash.png", w = 48, h = 40, px = 22, py = 20, n = 7, ms = 60, loop = false },
  ["melee/rapier-flurry"] = { file = "assets/vfx/pvfx/rapier-flurry.png", w = 64, h = 48, px = 6, py = 24, n = 16, ms = 60, loop = false },
  ["melee/greatsword-sweep"] = { file = "assets/vfx/pvfx/greatsword-sweep.png", w = 104, h = 64, px = 52, py = 34, n = 15, ms = 70, loop = false },
  ["impacts/hit-spark"] = { file = "assets/vfx/pvfx/hit-spark.png", w = 64, h = 64, px = 32, py = 32, n = 8, ms = 80, loop = false },
  ["impacts/punch-hit"] = { file = "assets/vfx/pvfx/punch-hit.png", w = 48, h = 40, px = 17, py = 21, n = 11, ms = 60, loop = false },
  ["impacts/ground-slam"] = { file = "assets/vfx/pvfx/ground-slam.png", w = 128, h = 64, px = 64, py = 44, n = 19, ms = 70, loop = false },
  ["impacts/crit-hit"] = { file = "assets/vfx/pvfx/crit-hit.png", w = 96, h = 80, px = 48, py = 40, n = 11, ms = 70, loop = false },
  ["impacts/crater-impact"] = { file = "assets/vfx/pvfx/crater-impact.png", w = 96, h = 64, px = 48, py = 40, n = 17, ms = 70, loop = false },
  ["impacts/parry"] = { file = "assets/vfx/pvfx/parry.png", w = 96, h = 80, px = 48, py = 38, n = 13, ms = 60, loop = false },
  ["impacts/block-guard"] = { file = "assets/vfx/pvfx/block-guard.png", w = 48, h = 60, px = 22, py = 26, n = 10, ms = 60, loop = false },
  ["holy/shield-bubble"] = { file = "assets/vfx/pvfx/shield-bubble.png", w = 72, h = 88, px = 36, py = 84, n = 16, ms = 75, loop = true },
  ["holy/regen-aura"] = { file = "assets/vfx/pvfx/regen-aura.png", w = 48, h = 64, px = 24, py = 57, n = 16, ms = 80, loop = true },
  ["holy/holy-heal"] = { file = "assets/vfx/pvfx/holy-heal.png", w = 64, h = 96, px = 32, py = 86, n = 21, ms = 80, loop = false },
  ["nature/thorn-wall"] = { file = "assets/vfx/pvfx/thorn-wall.png", w = 128, h = 70, px = 64, py = 60, n = 27, ms = 70, loop = false },
  ["nature/earth-spike"] = { file = "assets/vfx/pvfx/earth-spike.png", w = 128, h = 64, px = 62, py = 54, n = 22, ms = 70, loop = false },
  ["wind/shock-cone"] = { file = "assets/vfx/pvfx/shock-cone.png", w = 84, h = 68, px = 12, py = 34, n = 13, ms = 60, loop = false },
  ["wind/wind-slash-wave"] = { file = "assets/vfx/pvfx/wind-slash-wave.png", w = 84, h = 64, px = 14, py = 32, n = 14, ms = 60, loop = false },
  ["wind/gale-tunnel"] = { file = "assets/vfx/pvfx/gale-tunnel.png", w = 128, h = 48, px = 64, py = 24, n = 24, ms = 60, loop = true },
  ["status/bleeding"] = { file = "assets/vfx/pvfx/bleeding.png", w = 40, h = 56, px = 20, py = 49, n = 20, ms = 80, loop = true },
  ["status/blessed"] = { file = "assets/vfx/pvfx/blessed.png", w = 48, h = 64, px = 24, py = 58, n = 16, ms = 80, loop = true },
  ["status/power-up-aura"] = { file = "assets/vfx/pvfx/power-up-aura.png", w = 56, h = 56, px = 28, py = 50, n = 14, ms = 70, loop = true },
  ["status/slowed"] = { file = "assets/vfx/pvfx/slowed.png", w = 48, h = 56, px = 24, py = 50, n = 16, ms = 80, loop = true },
  ["status/haste"] = { file = "assets/vfx/pvfx/haste.png", w = 72, h = 52, px = 48, py = 47, n = 16, ms = 60, loop = true },
  ["projectiles/arrow-flight"] = { file = "assets/vfx/pvfx/arrow-flight.png", w = 51, h = 15, px = 45, py = 7, n = 8, ms = 60, loop = true },
  ["projectiles/arrow-impact"] = { file = "assets/vfx/pvfx/arrow-impact.png", w = 64, h = 32, px = 50, py = 17, n = 17, ms = 60, loop = false },
  ["projectiles/holy-lance-flight"] = { file = "assets/vfx/pvfx/holy-lance-flight.png", w = 72, h = 28, px = 64, py = 14, n = 8, ms = 70, loop = true },
  ["projectiles/holy-lance-impact"] = { file = "assets/vfx/pvfx/holy-lance-impact.png", w = 72, h = 72, px = 46, py = 34, n = 17, ms = 70, loop = false },
  ["projectiles/shuriken-flight"] = { file = "assets/vfx/pvfx/shuriken-flight.png", w = 36, h = 24, px = 22, py = 12, n = 8, ms = 60, loop = true },
  ["projectiles/shuriken-impact"] = { file = "assets/vfx/pvfx/shuriken-impact.png", w = 46, h = 48, px = 34, py = 18, n = 12, ms = 60, loop = false },
  ["explosions/small-explosion"] = { file = "assets/vfx/pvfx/small-explosion.png", w = 64, h = 64, px = 32, py = 57, n = 14, ms = 60, loop = false },
  ["explosions/firework-burst"] = { file = "assets/vfx/pvfx/firework-burst.png", w = 64, h = 80, px = 32, py = 30, n = 23, ms = 65, loop = false },
  ["shadow/blood-slash"] = { file = "assets/vfx/pvfx/blood-slash.png", w = 80, h = 80, px = 40, py = 42, n = 15, ms = 65, loop = false },
  ["shadow/shadow-step"] = { file = "assets/vfx/pvfx/shadow-step.png", w = 96, h = 60, px = 48, py = 50, n = 22, ms = 70, loop = false },
  ["shadow/shadow-burst"] = { file = "assets/vfx/pvfx/shadow-burst.png", w = 112, h = 108, px = 56, py = 54, n = 14, ms = 70, loop = false },
  ["shadow/hex-sigil"] = { file = "assets/vfx/pvfx/hex-sigil.png", w = 64, h = 66, px = 32, py = 36, n = 22, ms = 70, loop = false },
  ["ui/heal-plus"] = { file = "assets/vfx/pvfx/heal-plus.png", w = 46, h = 48, px = 23, py = 38, n = 13, ms = 70, loop = false },
  ["smoke/dash-dust"] = { file = "assets/vfx/pvfx/dash-dust.png", w = 68, h = 32, px = 24, py = 28, n = 13, ms = 60, loop = false },
}

-- Basics stay smaller than the class skill. flight/impact are projectiles.
Kit.basics = {
  shield = { sheet = "melee/shield-bash", scale = 1, anchor = "body", aim = true, impact = "impacts/hit-spark" },
  spear = { sheet = "melee/spear-thrust", scale = 1, anchor = "body", aim = true, impact = "impacts/hit-spark" },
  cavalry = { sheet = "melee/spear-thrust", scale = 1, anchor = "body", aim = true, impact = "impacts/punch-hit", dust = "smoke/dash-dust" },
  cavalryHammer = { sheet = "melee/hammer-smash", scale = 1, anchor = "body", aim = true, impact = "impacts/punch-hit", dust = "smoke/dash-dust" },
  duelist = { sheet = "melee/quickdraw-slash", scale = 1, anchor = "body", aim = true, impact = "impacts/hit-spark" },
  bow = { flight = "projectiles/arrow-flight", impact = "projectiles/arrow-impact", scale = 1 },
  joker = { flight = "projectiles/shuriken-flight", impact = "projectiles/shuriken-impact", scale = 1 },
}

Kit.shots = {
  lance = { flight = "projectiles/holy-lance-flight", impact = "projectiles/holy-lance-impact", scale = 1 },
}

-- parts: sheet, scale, anchor (feet/body/head/shock/shock-end/target), who (self/target/allies),
-- aim, rotOff, repeats, gap, delay, life ("dur" or seconds).
-- flight: "arrow" or "lance" selects the projectile sheet and does not change damage.
Kit.skills = {
  bastion = { parts = { { sheet = "holy/shield-bubble", scale = 1, anchor = "feet", life = "dur" } } },
  thorn = { parts = { { sheet = "nature/thorn-wall", scale = 1, anchor = "feet", life = "dur" } } },
  gate = { parts = { { sheet = "holy/shield-bubble", scale = 2, anchor = "feet", life = "dur" } } },
  bulwark = { parts = { { sheet = "holy/regen-aura", scale = 1, anchor = "feet", who = "allies", life = "dur" } } },
  briar = { parts = {
    { sheet = "nature/thorn-wall", scale = 1, anchor = "feet", life = "dur" },
    { sheet = "impacts/ground-slam", scale = 1, anchor = "feet" },
  } },
  pike = { parts = {
    { sheet = "melee/spear-thrust", scale = 2, anchor = "body", aim = true },
    { sheet = "status/bleeding", scale = 1, anchor = "target", who = "target" },
    { sheet = "holy/shield-bubble", scale = 1, anchor = "feet", life = "dur" },
  } },

  breaker = { parts = {
    { sheet = "melee/spear-thrust", scale = 2, anchor = "body", aim = true },
    { sheet = "impacts/hit-spark", scale = 1, anchor = "target", who = "target" },
  } },
  sunpierce = { parts = {
    { sheet = "melee/spear-thrust", scale = 2, anchor = "body", aim = true },
    { sheet = "impacts/crit-hit", scale = 2, anchor = "target", who = "target" },
  } },
  lancer = { parts = { { sheet = "wind/shock-cone", scale = 1, anchor = "shock", life = 0.78 } } },
  rush = { parts = { { sheet = "wind/wind-slash-wave", scale = 2, anchor = "shock", life = 0.84 } } },
  quake = { parts = {
    { sheet = "impacts/ground-slam", scale = 1, anchor = "feet" },
    { sheet = "nature/earth-spike", scale = 1, anchor = "feet" },
  } },
  flurry = { parts = { { sheet = "melee/spear-thrust", scale = 1, anchor = "body", aim = true, repeats = 3, gap = 0.16 } } },

  volley = { flight = "arrow" },
  hawk = { flight = "lance" },
  cloud = { flight = "lance" },
  squad = { flight = "arrow" },
  rapid = { flight = "arrow", parts = { { sheet = "status/haste", scale = 1, anchor = "feet", life = 0.7 } } },
  burst = { parts = {
    { sheet = "explosions/small-explosion", scale = 1, anchor = "feet", who = "target" },
    { sheet = "projectiles/arrow-impact", scale = 1, anchor = "target", who = "target" },
  } },

  vanguard = { parts = { { sheet = "wind/gale-tunnel", scale = 1, anchor = "shock", life = 0.72 } } },
  captain = { parts = { { sheet = "wind/gale-tunnel", scale = 2, anchor = "shock", life = 0.72 } } },
  breakcav = { parts = {
    { sheet = "wind/gale-tunnel", scale = 1, anchor = "shock", life = 0.72 },
    { sheet = "impacts/crit-hit", scale = 1, anchor = "shock-end" },
  } },
  hammer = { parts = {
    { sheet = "melee/hammer-smash", scale = 1, anchor = "body", aim = true },
    { sheet = "impacts/ground-slam", scale = 1, anchor = "feet" },
  } },
  siege = { parts = {
    { sheet = "melee/hammer-smash", scale = 2, anchor = "body", aim = true },
    { sheet = "impacts/crater-impact", scale = 1, anchor = "feet" },
  } },
  bannercav = { parts = {
    { sheet = "status/power-up-aura", scale = 1, anchor = "feet", who = "allies", life = "dur" },
    { sheet = "impacts/ground-slam", scale = 1, anchor = "feet" },
  } },

  saint = { parts = {
    { sheet = "shadow/blood-slash", scale = 1, anchor = "body", aim = true },
    { sheet = "ui/heal-plus", scale = 1, anchor = "head" },
  } },
  blood = { parts = {
    { sheet = "shadow/blood-slash", scale = 2, anchor = "body", aim = true },
    { sheet = "holy/holy-heal", scale = 1, anchor = "feet" },
  } },
  execute = { parts = {
    { sheet = "melee/greatsword-sweep", scale = 1, anchor = "body", aim = true },
    { sheet = "impacts/crit-hit", scale = 1, anchor = "target", who = "target" },
  } },
  shade = { parts = {
    { sheet = "shadow/shadow-step", scale = 1, anchor = "feet" },
    { sheet = "melee/dagger-slash", scale = 1, anchor = "body", aim = true },
  } },
  flash = { parts = {
    { sheet = "melee/rapier-flurry", scale = 1, anchor = "body", aim = true },
    { sheet = "shadow/shadow-step", scale = 1, anchor = "feet" },
  } },
  twin = { parts = {
    { sheet = "melee/dagger-slash", scale = 1, anchor = "body", aim = true, rotOff = -0.55 },
    { sheet = "melee/dagger-slash", scale = 1, anchor = "body", aim = true, rotOff = 0.55, delay = 0.12 },
  } },

  fate = { parts = { { sheet = "status/blessed", scale = 1, anchor = "feet", who = "allies", life = "dur" } } },
  weaver = { parts = { { sheet = "status/power-up-aura", scale = 2, anchor = "feet", who = "allies", life = "dur" } } },
  aid = { parts = {
    { sheet = "ui/heal-plus", scale = 1, anchor = "head", who = "mend" },
    { sheet = "holy/regen-aura", scale = 1, anchor = "feet", who = "mend", life = 0.9 },
  } },
  trick = { parts = { { sheet = "shadow/shadow-burst", scale = 1, anchor = "body", who = "target" } } },
  boom = { parts = { { sheet = "explosions/firework-burst", scale = 2, anchor = "body", who = "target" } } },
  hex = { parts = {
    { sheet = "shadow/hex-sigil", scale = 1, anchor = "feet", who = "target" },
    { sheet = "status/slowed", scale = 1, anchor = "feet", who = "target", life = 1.2 },
  } },
}

function Kit.basicOf(unit)
  if not unit then return nil end
  if unit.symbol == "cavalry" then
    local id = unit.classId
    if id == "hammer" or id == "siege" or id == "bannercav" then
      return Kit.basics.cavalryHammer
    end
    return Kit.basics.cavalry
  end
  return Kit.basics[unit.symbol]
end

return Kit
