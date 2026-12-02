-- Pixel characters, terrain, and projectiles.
-- Art: Shade's Puny Characters + Puny World (CC0), LuizMelo infantry (CC0),
-- and Admurin riders. See assets/licenses/.

local T = require "src.theme"

local Sprites = {}

local SCALE = 4
local FW, FH = 32, 32

local DIRS = { S = 0, SE = 1, E = 2, NE = 3, N = 4, NW = 5, W = 6, SW = 7 }

local ANIMS = {
  idle  = { cols = {0, 1},             fps = 3.4, loop = true },
  walk  = { cols = {2, 3, 4, 5},       fps = 8,   loop = true },
  sword = { cols = {6, 7, 8},          fps = 11,  loop = false, strike = 0 },
  bow   = { cols = {9, 10, 11, 12},    fps = 10,  loop = false, strike = 2 },
  staff = { cols = {13, 14, 15},       fps = 9,   loop = false, strike = 1 },
  throw = { cols = {16, 17, 18},       fps = 10,  loop = false, strike = 1 },
  hurt  = { cols = {19, 20},           fps = 10,  loop = false },
  death = { cols = {21, 22, 23},       fps = 7,   loop = false },
}

-- Admurin Horse Rider, packed as full 64x64 cells.
-- East row is the official frame. West row is a mirror of that whole frame.
local HORSE_ANIMS = {
  idle  = { cols = {0, 1, 2},       fps = 4,  loop = true },
  walk  = { cols = {3, 4, 5},       fps = 8,  loop = true },
  sword = { cols = {6, 7, 8, 9},    fps = 9,  loop = false, strike = 2 },
  hurt  = { cols = {10, 11},        fps = 8,  loop = false },
  death = { cols = {12, 13, 14},    fps = 6,  loop = false },
}

local SLIME_ANIMS = {
  idle   = { cols = {0, 7},                 fps = 3.2, loop = true },
  walk   = { cols = {1, 2, 3, 4, 5},        fps = 8,   loop = true },
  attack = { cols = {1, 3, 4, 5},           fps = 9,   loop = false, strike = 2 },
  sword  = { cols = {1, 3, 4, 5},           fps = 9,   loop = false, strike = 2 },
  hurt   = { cols = {6, 8},                 fps = 8,   loop = false },
  death  = { cols = {9, 10, 11, 12, 13, 14}, fps = 10, loop = false },
}

local DEFS = {
  shield  = { file = "assets/characters/soldier_blue.png",    attack = "sword", facing = "E", footY = 23 },
  spear   = { file = "assets/characters/warrior_red.png",     attack = "sword", facing = "E", footY = 23 },
  bow     = { file = "assets/characters/archer_green.png",    attack = "bow",   facing = "E", footY = 23 },
  mage    = { file = "assets/characters/mage_red.png",        attack = "staff", facing = "E", footY = 23 },
  cavalry = { file = "assets/characters/cavalry.png",         attack = "sword", facing = "E", footY = 63, topY = 6, fw = 64, fh = 64, layout = "horse", drawScale = 2, portrait = { 32, 40, 58, 52 } },
  duelist = { file = "assets/characters/warrior_blue.png",    attack = "sword", facing = "E", footY = 23 },
  joker   = { file = "assets/characters/jester.png",          attack = "throw", facing = "E", footY = 23 },
  shield_c  = { file = "assets/characters/soldier_yellow.png",    attack = "sword", facing = "E", footY = 23 },
  spear_c   = { file = "assets/characters/human_soldier_red.png", attack = "sword", facing = "E", footY = 23 },
  bow_c     = { file = "assets/characters/archer_purple.png",     attack = "bow",   facing = "E", footY = 23 },
  mage_c    = { file = "assets/characters/mage_cyan.png",         attack = "staff", facing = "E", footY = 23 },
  cavalry_c = { file = "assets/characters/cavalry_crimson.png",   attack = "sword", facing = "E", footY = 63, topY = 6, fw = 64, fh = 64, layout = "horse", drawScale = 2, portrait = { 32, 40, 58, 52 } },
  duelist_c = { file = "assets/characters/warrior_silver.png",    attack = "sword", facing = "E", footY = 23 },
  joker_c   = { file = "assets/characters/jester_violet.png",     attack = "throw", facing = "E", footY = 23 },
  creep   = { file = "assets/characters/slime.png",           attack = "attack", facing = "W", footY = 20, layout = "slime" },
  runner  = { file = "assets/characters/orc_peon_cyan.png",   attack = "sword", facing = "W", footY = 23 },
  brute   = { file = "assets/characters/orc_soldier_red.png", attack = "sword", facing = "W", footY = 23 },
  brute2  = { file = "assets/characters/orc_grunt.png",       attack = "sword", facing = "W", footY = 23 },
}

local function loadImage(path)
  local info = love.filesystem.getInfo(path)
  if not info then
    error("missing asset: " .. path)
  end
  local img = love.graphics.newImage(path)
  img:setFilter("nearest", "nearest")
  return img
end

local function makeQuads(img, fw, fh, cols, rows)
  local quads = {}
  local iw, ih = img:getWidth(), img:getHeight()
  for r = 0, rows - 1 do
    quads[r] = {}
    for c = 0, cols - 1 do
      if (c + 1) * fw <= iw and (r + 1) * fh <= ih then
        quads[r][c] = love.graphics.newQuad(c * fw, r * fh, fw, fh, iw, ih)
      end
    end
  end
  return quads
end

local function animsFromClips(clips)
  local anims = {}
  for name, clip in pairs(clips or {}) do
    local cols = {}
    local n = clip.count or 1
    local start = clip.start or 0
    for i = 0, n - 1 do
      cols[#cols + 1] = start + i
    end
    anims[name] = {
      cols = cols,
      fps = clip.fps or 8,
      loop = clip.loop and true or false,
      strike = clip.strike,
    }
  end
  return anims
end

local function addPromotionSprites()
  local okL, LM = pcall(require, "src.luizmelo_defs")
  if okL and LM and LM.base then
    for id, spec in pairs(LM.base) do
      DEFS[id] = spec
    end
  end
  local ok, Symbols = pcall(require, "src.symbols")
  if not ok or not Symbols or not Symbols.classList then return end
  for _, c in ipairs(Symbols.classList) do
    local lm = okL and LM and LM.classes and LM.classes[c.id]
    if lm then
      lm.attack = c.attack or lm.attack or "sword"
      DEFS[c.id] = lm
    else
      local cav = c.symbol == "cavalry"
      DEFS[c.id] = {
        file = "assets/characters/cls_" .. c.id .. ".png",
        attack = c.attack or "sword",
        facing = "E",
        footY = cav and 63 or 35,
        topY = cav and 6 or nil,
        fw = cav and 64 or 56,
        fh = cav and 64 or 48,
        layout = cav and "horse" or nil,
        drawScale = cav and 2 or nil,
        portrait = cav and { 32, 40, 58, 52 } or { 28, 16, 22, 22 },
      }
    end
  end
  DEFS.miniboss = {
    file = "assets/characters/boss_mini.png",
    attack = "sword", facing = "W", footY = 44,
    fw = 56, fh = 48, layout = "ew",
    portrait = { 28, 14, 24, 22 },
  }
  DEFS.boss = {
    file = "assets/characters/boss_big.png",
    attack = "sword", facing = "W", footY = 52,
    fw = 72, fh = 56, layout = "ew",
    portrait = { 24, 22, 28, 24 },
  }
end

function Sprites.load()
  addPromotionSprites()
  Sprites.scale = SCALE
  Sprites.defs = DEFS
  Sprites.anims = ANIMS
  Sprites.ready = true

  for id, def in pairs(DEFS) do
    def.img = loadImage(def.file)
    def.fw = def.fw or FW
    def.fh = def.fh or FH
    if def.layout == "slime" then
      local cols = math.floor(def.img:getWidth() / def.fw)
      def.quads = makeQuads(def.img, def.fw, def.fh, cols, 1)
      def.rows = 1
      def.anims = SLIME_ANIMS
    elseif def.layout == "horse" then
      local cols = math.floor(def.img:getWidth() / def.fw)
      def.quads = makeQuads(def.img, def.fw, def.fh, cols, 2)
      def.rows = 2
      def.anims = HORSE_ANIMS
    elseif def.layout == "lm" then
      local cols = math.floor(def.img:getWidth() / def.fw)
      def.quads = makeQuads(def.img, def.fw, def.fh, cols, 2)
      def.rows = 2
      def.anims = animsFromClips(def.clips)
    elseif def.layout == "ew" then
      def.quads = makeQuads(def.img, def.fw, def.fh, 24, 2)
      def.rows = 2
      def.anims = ANIMS
    else
      def.quads = makeQuads(def.img, def.fw, def.fh, 24, 8)
      def.rows = 8
      def.anims = ANIMS
    end
  end

  Sprites.grass1 = loadImage("assets/terrain/Grass1.png")
  Sprites.grass2 = loadImage("assets/terrain/Grass2.png")
  Sprites.dirt   = loadImage("assets/terrain/Dirt.png")
  Sprites.keep   = loadImage("assets/terrain/keep.png")
  Sprites.treeA  = loadImage("assets/terrain/tree_a.png")
  Sprites.treeB  = loadImage("assets/terrain/tree_b.png")
  Sprites.treeC  = loadImage("assets/terrain/tree_c.png")
  Sprites.treeS  = loadImage("assets/terrain/tree_small.png")
  Sprites.arrow  = loadImage("assets/projectiles/arrow.png")
  if love.filesystem.getInfo("assets/projectiles/lm_arrow.png") then
    Sprites.lmArrow = loadImage("assets/projectiles/lm_arrow.png")
  end
  -- Original pixel icons drawn for this prototype. Not from another game.
  Sprites.coreIcons = {}
  for _, id in ipairs({
    "goldtooth", "clock", "wildeye", "purse", "extras",
    "magnet", "stipend", "charm", "goldbag",
  }) do
    local path = "assets/ui/cores/" .. id .. ".png"
    if love.filesystem.getInfo(path) then
      Sprites.coreIcons[id] = loadImage(path)
    end
  end
  Sprites.orb    = loadImage("assets/projectiles/orb.png")
  Sprites.star   = loadImage("assets/projectiles/spark.png")
  Sprites.hit    = loadImage("assets/projectiles/hit.png")

  -- Portrait quads: crop the upper body of idle south (or east for cavalry).
  Sprites.portraits = {}
  for id, def in pairs(DEFS) do
    local col, row = 0, 0
    if def.layout == "ew" then
      row = 0
    elseif def.layout == "slime" then
      row = 0
    else
      row = DIRS.S
    end
    local quadRow = def.quads[row]
    if quadRow and quadRow[col] then
      -- A tighter bust crop around the head.
      local fw, fh = def.fw, def.fh
      local cx, cy = fw * 0.5, math.max(2, (def.footY or 23) - 16)
      local pw, ph = 16, 16
      if def.portrait then
        cx, cy, pw, ph = def.portrait[1], def.portrait[2], def.portrait[3], def.portrait[4]
      elseif def.layout == "ew" then
        pw, ph = 20, 18
        cx, cy = 22, 10
      end
      if def.layout == "slime" then
        pw, ph = 16, 16
        cx, cy = 16, 16
      end
      local x = math.max(0, math.floor(cx - pw * 0.5))
      local y = math.max(0, math.floor(cy - ph * 0.5))
      if x + pw > fw then x = fw - pw end
      if y + ph > fh then y = fh - ph end
      local iw, ih = def.img:getWidth(), def.img:getHeight()
      Sprites.portraits[id] = {
        img = def.img,
        quad = love.graphics.newQuad(row and (col * fw) + x or x, row * fh + y, pw, ph, iw, ih),
        pw = pw, ph = ph,
      }
    end
  end
end

local function defFor(kind)
  return DEFS[kind] or DEFS.shield
end

function Sprites.attackName(kind)
  local d = defFor(kind)
  return d.attack or "sword"
end

function Sprites.animSpec(kind, anim)
  local d = defFor(kind)
  local tab = d.anims or ANIMS
  return tab[anim] or tab.idle
end

function Sprites.animDuration(kind, anim)
  local spec = Sprites.animSpec(kind, anim)
  if not spec then return 0.2 end
  return #spec.cols / math.max(1, spec.fps)
end

function Sprites.strikeTime(kind, anim)
  local spec = Sprites.animSpec(kind, anim)
  if not spec or not spec.strike then
    return Sprites.animDuration(kind, anim) * 0.45
  end
  return (spec.strike + 0.45) / math.max(1, spec.fps)
end

function Sprites.play(entity, anim, restart)
  if not entity then return end
  if entity.anim == anim and not restart then return end
  entity.anim = anim
  entity.animT = 0
  entity.animDone = false
  entity.struck = false
end

function Sprites.updateEntity(entity, dt)
  if not entity then return end
  local kind = entity.sprite or entity.symbol or entity.kind
  local anim = entity.anim or "idle"
  local spec = Sprites.animSpec(kind, anim)
  entity.animT = (entity.animT or 0) + dt
  local dur = #spec.cols / math.max(1, spec.fps)
  if spec.loop then
    entity.animDone = false
    if entity.animT >= dur then
      entity.animT = entity.animT % dur
    end
  else
    if entity.animT >= dur then
      entity.animT = dur
      entity.animDone = true
    end
  end
  if entity.kbX then
    entity.kbX = entity.kbX * math.max(0, 1 - dt * 12)
    if math.abs(entity.kbX) < 0.2 then entity.kbX = 0 end
  end
  if entity.kbY then
    entity.kbY = entity.kbY * math.max(0, 1 - dt * 12)
    if math.abs(entity.kbY) < 0.2 then entity.kbY = 0 end
  end
end

function Sprites.passedStrike(entity)
  if not entity or entity.struck then return false end
  local kind = entity.sprite or entity.symbol or entity.kind
  local anim = entity.anim or "idle"
  local t = Sprites.strikeTime(kind, anim)
  return (entity.animT or 0) >= t
end

local function dirRow(def, facing)
  if def.layout == "slime" then
    return 0
  end
  if def.layout == "ew" or def.layout == "horse" or def.layout == "lm" then
    if facing == "W" or facing == "NW" or facing == "SW" then
      return 1
    end
    return 0
  end
  return DIRS[facing] or DIRS.E
end

local function currentQuad(kind, anim, animT, facing)
  local def = defFor(kind)
  local spec = Sprites.animSpec(kind, anim)
  local idx
  if spec.loop then
    idx = math.floor((animT or 0) * spec.fps) % #spec.cols
  else
    idx = math.min(#spec.cols - 1, math.floor((animT or 0) * spec.fps))
  end
  local col = spec.cols[idx + 1]
  local row = dirRow(def, facing or def.facing or "E")
  local qrow = def.quads[row]
  local quad = qrow and qrow[col]
  return def, quad, col, row
end

function Sprites.drawShadow(x, y, w)
  w = w or 22
  love.graphics.setColor(0, 0, 0, 0.32)
  love.graphics.ellipse("fill", x, y, w, w * 0.32)
end

function Sprites.drawEntity(entity, x, y, opts)
  opts = opts or {}
  if not Sprites.ready then return end
  local kind = entity.sprite or entity.symbol or entity.kind
  local anim = entity.anim or "idle"
  local facing = entity.facing or defFor(kind).facing or "E"
  local def, quad = currentQuad(kind, anim, entity.animT or 0, facing)
  if not quad then return end

  local scale = opts.scale or ((entity.visualScale or 1) * (def.drawScale or SCALE))
  local ox = def.originX or (def.fw * 0.5)
  local oy = def.footY or 23
  local dx = math.floor((x + (entity.kbX or 0)) + 0.5)
  local dy = math.floor((y + (entity.kbY or 0)) + 0.5)
  local alpha = opts.alpha or 1
  local sx = scale
  -- Slimes have no west row; flip when facing west.
  if def.layout == "slime" and (facing == "W" or facing == "NW" or facing == "SW") then
    sx = -scale
  end

  if not opts.noShadow then
    local sw = (def.fw * 0.28) * scale
    if def.layout == "horse" then sw = scale * 22
    elseif def.layout == "lm" then sw = (def.bodyHalf or 14) * scale * 0.72
    elseif def.layout == "ew" then sw = scale * 16 end
    love.graphics.setColor(0, 0, 0, 0.30 * alpha)
    love.graphics.ellipse("fill", dx, dy, sw, sw * 0.32)
  end

  if opts.awakened or entity.awakened then
    local pulse = 0.20 + 0.10 * math.sin((opts.time or 0) * 5)
    love.graphics.setColor(1.0, 0.86, 0.30, pulse * alpha)
    love.graphics.ellipse("fill", dx, dy - 6, def.fw * 0.52 * scale, def.fh * 0.30 * scale)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(1.0, 0.95, 0.55, (0.35 + pulse) * alpha)
    love.graphics.ellipse("line", dx, dy - 4, def.fw * 0.42 * scale, def.fh * 0.18 * scale)
  elseif opts.aura then
    local pulse = 0.16 + 0.08 * math.sin((opts.time or 0) * 4)
    love.graphics.setColor(0.95, 0.32, 0.68, pulse * alpha)
    love.graphics.ellipse("fill", dx, dy - 8, def.fw * 0.45 * scale, def.fh * 0.28 * scale)
  end

  -- Hurt flash: if using the white hurt frame already, just draw it;
  -- otherwise tint briefly when flash>0 and still in another anim.
  if entity.flash and entity.flash > 0 and anim ~= "hurt" and anim ~= "death" then
    love.graphics.setColor(1, 1, 1, alpha)
    -- Draw a slightly brighter sprite; LÖVE has no easy flash without a shader,
    -- so we also stamp the white hurt frame at low alpha.
    love.graphics.setColor(1, 0.85, 0.85, alpha)
    love.graphics.draw(def.img, quad, dx, dy, 0, sx, scale, ox, oy)
  else
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.draw(def.img, quad, dx, dy, 0, sx, scale, ox, oy)
  end

  if opts.ghost then
    -- already drawn with alpha
  end
end

function Sprites.spriteTop(entity, x, y)
  local kind = entity.sprite or entity.symbol or entity.kind
  local def = defFor(kind)
  local scale = (entity.visualScale or 1) * (def.drawScale or SCALE)
  -- topY is the first pixel of the art. Without it, the bar assumes the
  -- frame is full, which floats the bar above a smaller horse.
  local foot = def.footY or 23
  local body = foot - (def.topY or 0)
  local top = y - body * scale + 2 * scale
  return math.floor(top + 0.5), (def.fw * scale)
end

function Sprites.drawCoreIcon(id, x, y, size)
  local img = Sprites.coreIcons and Sprites.coreIcons[id]
  if not img then return false end
  size = size or img:getWidth()
  local s = size / img:getWidth()
  local nearest = math.max(1, math.floor(s + 0.2))
  if math.abs(nearest - s) < 0.35 then s = nearest end
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5), 0, s, s)
  return true
end

function Sprites.drawPortrait(id, x, y, size)
  size = size or 32
  local p = Sprites.portraits and Sprites.portraits[id]
  if not p then return false end
  -- Integer nearest scale: draw into a square, pixels stay crisp.
  local s = size / math.max(p.pw, p.ph)
  -- Prefer integer scale when the requested size is close to one.
  local nearest = math.max(1, math.floor(s + 0.2))
  if math.abs(nearest - s) < 0.35 then s = nearest end
  love.graphics.setColor(1, 1, 1, 1)
  local ox = p.pw * 0.5
  local oy = p.ph * 0.5
  love.graphics.draw(p.img, p.quad, x + size * 0.5, y + size * 0.5, 0, s, s, ox, oy)
  return true
end

function Sprites.drawProjectile(p)
  if p.style == "orb" or p.style == "frostlance" or p.style == "fireball" or p.style == "cinder"
      or (p.symbol == "mage" and not p.style) then
    local x = math.floor(p.x + 0.5)
    local y = math.floor(p.y + 0.5)
    local ang = 0
    if p.target and p.target.x and p.target.y then
      ang = math.atan2(p.target.y - p.y, p.target.x - p.x)
    end
    local dx, dy = math.cos(ang), math.sin(ang)
    local style = p.style or "orb"
    if style == "frostlance" then
      love.graphics.setColor(0.55, 0.9, 1, 1)
      for i = 0, 6 do
        local w = 6 - i
        love.graphics.rectangle("fill", math.floor(x - dx * i * 3), math.floor(y - dy * i * 3) - 1, math.max(2, w), 2)
      end
      love.graphics.setColor(0.95, 1, 1, 1)
      love.graphics.rectangle("fill", x - 1, y - 2, 3, 4)
    elseif style == "fireball" or style == "cinder" then
      local big = style == "fireball"
      local s = big and 8 or 5
      love.graphics.setColor(0.85, 0.2, 0.02, 0.9)
      love.graphics.rectangle("fill", x - s, y - s, s * 2, s * 2)
      love.graphics.setColor(1, 0.62, 0.12, 1)
      love.graphics.rectangle("fill", x - s + 2, y - s + 2, s * 2 - 4, s * 2 - 4)
      love.graphics.setColor(1, 0.95, 0.7, 1)
      love.graphics.rectangle("fill", x - 1, y - 1, 3, 3)
      love.graphics.setColor(1, 0.35, 0.05, 0.75)
      for i = 1, 3 do
        love.graphics.rectangle("fill", math.floor(x - dx * i * 5), math.floor(y - dy * i * 5), 2, 2)
      end
    else
      love.graphics.setColor(0.45, 0.28, 0.85, 0.9)
      love.graphics.rectangle("fill", x - 3, y - 3, 6, 6)
      love.graphics.setColor(0.82, 0.72, 1, 1)
      love.graphics.rectangle("fill", x - 1, y - 1, 2, 2)
      love.graphics.setColor(0.55, 0.35, 1, 0.45)
      love.graphics.rectangle("fill", math.floor(x - dx * 6), math.floor(y - dy * 6), 2, 2)
    end
    return
  end
  local img = Sprites.arrow
  if p.symbol == "mage" then
    img = Sprites.orb
  elseif p.symbol == "joker" then
    img = Sprites.star
  elseif p.symbol == "bow" and Sprites.lmArrow then
    img = Sprites.lmArrow
  end
  local x = math.floor(p.x + 0.5)
  local y = math.floor(p.y + 0.5)
  local ang = 0
  if p.symbol ~= "mage" and p.symbol ~= "joker" then
    if p.target and p.target.y and p.target.x then
      ang = math.atan2(p.target.y - p.y, p.target.x - p.x)
    else
      ang = 0
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
  local s = 2
  if p.symbol == "mage" then s = 2 end
  if p.symbol == "joker" then s = 2 end
  love.graphics.draw(img, x, y, ang, s, s, img:getWidth() * 0.5, img:getHeight() * 0.5)
end

function Sprites.drawSpell(fx, tt)
  tt = math.max(0, math.min(1, tt or 0))
  local a = 1 - tt
  local spell = fx.spell
  local R = fx.radius or 48
  local x, y = math.floor(fx.x + 0.5), math.floor(fx.y + 0.5)
  if spell == "frostnova" then
    local rad = 12 + tt * R
    for i = 0, 17 do
      local ang = i / 18 * math.pi * 2
      love.graphics.setColor(0.62, 0.92, 1, a)
      love.graphics.rectangle("fill", math.floor(x + math.cos(ang) * rad), math.floor(y + math.sin(ang) * rad * 0.5), 3, 3)
    end
    for i = 0, 5 do
      local ang = i / 6 * math.pi * 2
      local px = math.floor(x + math.cos(ang) * rad * 0.65)
      local py = math.floor(y + math.sin(ang) * rad * 0.32)
      love.graphics.setColor(0.9, 1, 1, a)
      love.graphics.rectangle("fill", px, py - 8, 2, 8)
    end
  elseif spell == "blizzard" then
    local rad = R * (0.7 + 0.15 * math.sin(tt * 8))
    for ring = 1, 3 do
      local rr = rad * ring / 3
      for i = 0, 13 do
        local ang = i / 14 * math.pi * 2 + tt * (ring == 2 and -3 or 2)
        local px = math.floor(x + math.cos(ang) * rr)
        local py = math.floor(y + math.sin(ang) * rr * 0.48 + ((tt * 20 + ring * 4) % 12))
        love.graphics.setColor(0.75, 0.88, 1, a * 0.85)
        love.graphics.rectangle("fill", px, py, 2, 2)
      end
    end
  elseif spell == "blaze" then
    local rad = 10 + tt * R
    for i = 0, 13 do
      local ang = i / 14 * math.pi * 2
      local px = math.floor(x + math.cos(ang) * rad)
      local py = math.floor(y + math.sin(ang) * rad * 0.5)
      local h = 5 + (i % 3) * 4
      love.graphics.setColor(1, 0.28 + (i % 2) * 0.35, 0.04, a)
      love.graphics.rectangle("fill", px, py - h, 3, h)
    end
    love.graphics.setColor(1, 0.85, 0.3, a)
    love.graphics.rectangle("fill", x - 3, y - 3, 6, 6)
  elseif spell == "core" then
    local rad = 14 + tt * R
    love.graphics.setColor(1, 0.9, 0.45, a)
    love.graphics.rectangle("fill", x - 5, y - 5, 10, 10)
    for i = 0, 15 do
      local ang = i / 16 * math.pi * 2
      local px = math.floor(x + math.cos(ang) * rad)
      local py = math.floor(y + math.sin(ang) * rad * 0.5)
      love.graphics.setColor(1, 0.22, 0.04, a)
      love.graphics.rectangle("fill", px, py, 4, 4)
      love.graphics.setColor(1, 0.55, 0.08, a * 0.9)
      love.graphics.rectangle("fill", math.floor(x + math.cos(ang) * rad * 0.45), math.floor(y + math.sin(ang) * rad * 0.22), 2, 2)
    end
  elseif spell == "orbhit" then
    local rad = 3 + tt * 8
    love.graphics.setColor(0.7, 0.5, 1, a)
    love.graphics.rectangle("fill", x - rad, y - 1, rad * 2, 2)
    love.graphics.rectangle("fill", x - 1, y - rad, 2, rad * 2)
  elseif spell == "icehit" then
    for i = 0, 5 do
      local ang = i / 6 * math.pi * 2
      local len = 5 + tt * 16
      love.graphics.setColor(0.75, 0.98, 1, a)
      love.graphics.rectangle("fill", math.floor(x + math.cos(ang) * len), math.floor(y + math.sin(ang) * len), 3, 3)
    end
  elseif spell == "firehit" then
    local rad = (fx.small and 5 or 9) + tt * (fx.small and 10 or 20)
    for i = 0, 7 do
      local ang = i / 8 * math.pi * 2 + tt
      love.graphics.setColor(1, 0.38, 0.05, a)
      love.graphics.rectangle("fill", math.floor(x + math.cos(ang) * rad), math.floor(y + math.sin(ang) * rad), 3, 3)
    end
    love.graphics.setColor(1, 0.92, 0.5, a)
    love.graphics.rectangle("fill", x - 2, y - 2, 4, 4)
  elseif spell == "splash" then
    local rad = 8 + tt * R
    for i = 0, 7 do
      local ang = i / 8 * math.pi * 2
      love.graphics.setColor(0.62, 0.32, 1, a)
      love.graphics.rectangle("fill", math.floor(x + math.cos(ang) * rad), math.floor(y + math.sin(ang) * rad * 0.55), 3, 3)
    end
  elseif spell == "cast" then
    local ice = fx.tint == "ice"
    for i = 0, 4 do
      love.graphics.setColor(ice and 0.65 or 1, ice and 0.95 or 0.45, ice and 1 or 0.08, a)
      love.graphics.rectangle("fill", x - 8 + i * 4, math.floor(y - tt * 20 - i * 3), 2, 2)
    end
  end
end

function Sprites.drawHitSpark(x, y, t)
  -- t is 0..1 age ratio
  local img = Sprites.hit
  local a = 1 - t
  local s = 2 + t * 1.4
  love.graphics.setColor(1, 1, 1, a)
  love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5), 0, s, s, 8, 8)
end

local function tileDraw(img, x, y, scale)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5), 0, scale, scale)
end

function Sprites.keepSize()
  return Sprites.keep:getWidth() * SCALE, Sprites.keep:getHeight() * SCALE
end

function Sprites.drawKeep(x, y)
  -- (x, y) is the top-left of the keep at screen scale.
  tileDraw(Sprites.keep, x, y, SCALE)
end

function Sprites.drawTree(which, x, y)
  local img = Sprites.treeS
  if which == "a" then img = Sprites.treeA
  elseif which == "b" then img = Sprites.treeB
  elseif which == "c" then img = Sprites.treeC
  end
  -- Anchor at the bottom-center of the tree (the trunk).
  local w, h = img:getWidth() * SCALE, img:getHeight() * SCALE
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(img, math.floor(x - w * 0.5 + 0.5), math.floor(y - h + 0.5), 0, SCALE, SCALE)
  return y
end

function Sprites.drawGrassFill(x, y, w, h)
  local tw = 16 * SCALE
  local c0 = math.floor(x / tw)
  local r0 = math.floor(y / tw)
  local c1 = math.floor((x + w) / tw)
  local r1 = math.floor((y + h) / tw)
  for r = r0, r1 do
    for c = c0, c1 do
      local img = (((c * 3 + r * 5) % 5) == 0) and Sprites.grass2 or Sprites.grass1
      tileDraw(img, c * tw, r * tw, SCALE)
    end
  end
end

function Sprites.drawDirtStrip(x, y, w, h)
  local tw = 16 * SCALE
  local c0 = math.floor(x / tw)
  local r0 = math.floor(y / tw)
  local c1 = math.floor((x + w - 1) / tw)
  local r1 = math.floor((y + h - 1) / tw)
  for r = r0, r1 do
    for c = c0, c1 do
      tileDraw(Sprites.dirt, c * tw, r * tw, SCALE)
    end
  end
end

function Sprites.drawPad(x, y, w, h, hovered, occupied, selected)
  -- A subtle dirt/stone footprint, not a UI card.
  local tw = 16 * SCALE
  -- Align pad to the tile grid loosely, but keep it under the character feet.
  love.graphics.setColor(0, 0, 0, 0.18)
  love.graphics.ellipse("fill", x + w * 0.5, y + h * 0.72, w * 0.42, h * 0.16)
  if occupied then
    love.graphics.setColor(0.18, 0.14, 0.08, 0.35)
  else
    love.graphics.setColor(0.20, 0.22, 0.12, 0.28)
  end
  love.graphics.rectangle("fill", math.floor(x + 8), math.floor(y + h * 0.55), w - 16, math.floor(h * 0.28))
  if hovered or selected then
    love.graphics.setLineWidth(2)
    love.graphics.setColor(0.98, 0.90, 0.45, hovered and 0.95 or 0.55)
    love.graphics.rectangle("line", math.floor(x + 7) + 0.5, math.floor(y + h * 0.52) + 0.5, w - 15, math.floor(h * 0.32))
  elseif not occupied then
    love.graphics.setLineWidth(1)
    love.graphics.setColor(0.45, 0.50, 0.28, 0.4)
    love.graphics.rectangle("line", math.floor(x + 8) + 0.5, math.floor(y + h * 0.55) + 0.5, w - 16, math.floor(h * 0.28))
  end
end

function Sprites.drawStars(x, y, star, awakened, level)
  star = star or 1
  local tier = 0
  if type(awakened) == "number" then
    tier = awakened
  elseif awakened then
    tier = 1
  end
  local n = math.max(1, math.min(3, star))
  local gap = 8
  local total = (n - 1) * gap
  local x0 = x - total * 0.5
  for i = 1, n do
    local sx = x0 + (i - 1) * gap
    local sy = y
    if tier >= 1 then
      love.graphics.setColor(1.0, 0.86, 0.25, 1)
    else
      love.graphics.setColor(1.0, 0.82, 0.28, 1)
    end
    -- Tiny 4-point star (diamond + cross), readable at HUD size.
    love.graphics.polygon("fill", sx, sy - 4, sx + 2.4, sy, sx, sy + 4, sx - 2.4, sy)
    love.graphics.setColor(1, 1, 0.85, 0.95)
    love.graphics.polygon("fill", sx, sy - 2.2, sx + 1.2, sy, sx, sy + 2.2, sx - 1.2, sy)
  end
  if tier >= 1 then
    love.graphics.setColor(1.0, 0.92, 0.45, 0.95)
    love.graphics.circle("line", x, y, 7 + tier)
  end
  local prevFont = love.graphics.getFont()
  if level and level > 0 then
    local Fonts = require "src.fonts"
    if Fonts.tiny then
      love.graphics.setFont(Fonts.tiny)
      love.graphics.setColor(1, 0.93, 0.62, 1)
      love.graphics.print(tostring(level), x0 + total + 8, y - 7)
    end
  end
  if prevFont then love.graphics.setFont(prevFont) end
end

function Sprites.drawPortraitUnit(u, x, y, size)
  if not u then return false end
  local id = u.sprite
  if not id then
    local ok, Units = pcall(require, "src.units")
    if ok and Units then
      id = Units.spriteOf(u)
    else
      id = u.symbol
    end
  end
  return Sprites.drawPortrait(id, x, y, size)
end


return Sprites
