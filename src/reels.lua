local T = require "src.theme"
local U = require "src.utils"
local Symbols = require "src.symbols"
local Audio = require "src.audio"
local Game = require "src.game"
local Fonts = require "src.fonts"
local Rarity = require "src.rarity"

local Reels = {}
Reels.cabinet = "gold-orange"
Reels.hits = {}

local COLS = 3
local ROWS = 3
local STRIP_LEN = 22 -- random symbols preceding the 3 landing ones

local function stride()
  return T.cell + T.gap
end

function Reels.reset()
  Reels.cols = {}
  for c = 1, COLS do
    local symbols = {}
    for r = 1, ROWS do
      symbols[r] = Game.grid[r][c]
    end
    Reels.cols[c] = {
      symbols = symbols,
      scroll = 0,
      target = 0,
      t = 0,
      duration = 0,
      state = "idle", -- idle | spinning | stopped
      tickAcc = 0,
    }
  end
  Reels.active = false
  Reels.allStopped = true
  Reels.justFinished = false
end

function Reels.start(resultGrid)
  local st = stride()
  for c = 1, COLS do
    local strip = {}
    -- Start from the currently visible 3, then a run of random, then the 3 results.
    for r = 1, ROWS do
      strip[#strip + 1] = Game.grid[r][c]
    end
    for i = 1, STRIP_LEN do
      strip[#strip + 1] = Symbols.randomId()
    end
    for r = 1, ROWS do
      strip[#strip + 1] = resultGrid[r][c]
    end
    -- We draw with scroll=0 showing symbols 1..3. Target scroll shows the last 3.
    local target = (#strip - ROWS) * st
    Reels.cols[c] = {
      symbols = strip,
      scroll = 0,
      target = target,
      t = 0,
      delay = 0.12 * (c - 1),
      duration = 0.85 + 0.38 * (c - 1),
      state = "spinning",
      tickAcc = 0,
      lastSlot = 0,
      stoppedPlayed = false,
    }
  end
  Reels.active = true
  Reels.allStopped = false
  Reels.justFinished = false
end

function Reels.update(dt)
  Reels.justFinished = false
  if not Reels.active then return end
  local st = stride()
  local anySpinning = false
  for c = 1, COLS do
    local col = Reels.cols[c]
    if col.state == "spinning" then
      col.t = col.t + dt
      local localT = col.t - (col.delay or 0)
      if localT < 0 then
        -- Still waiting: creep slowly so the later reels don't look frozen.
        col.scroll = col.scroll + dt * 980
        anySpinning = true
      else
        local p = U.clamp(localT / col.duration, 0, 1)
        -- Fast start, strong ease-out, tiny back overshoot on the last column.
        local eased
        if c == COLS then
          eased = U.easeOutBack(p)
        else
          eased = U.easeOutQuart(p)
        end
        col.scroll = col.target * eased
        -- Tick when crossing a symbol boundary, more frequent while fast.
        local slot = math.floor(col.scroll / st)
        if slot > (col.lastSlot or 0) then
          col.lastSlot = slot
          local speed = 1 - p
          if speed > 0.08 then
            Audio.play("tick", 0.92 + 0.18 * speed)
          end
        end
        if p >= 1 then
          col.scroll = col.target
          col.state = "stopped"
          if not col.stoppedPlayed then
            col.stoppedPlayed = true
            Audio.play("stop", 0.94 + 0.04 * c)
          end
        else
          anySpinning = true
        end
      end
    end
  end
  if Reels.active and not anySpinning and not Reels.allStopped then
    Reels.allStopped = true
    Reels.active = false
    Reels.justFinished = true
    -- Snap visible grid to the result (already in Game.upcomingGrid)
  end
end

function Reels.isSpinning()
  return Reels.active
end

function Reels.speed(col)
  local c = Reels.cols[col]
  if not c or c.state ~= "spinning" then return 0 end
  local localT = c.t - (c.delay or 0)
  if localT < 0 then return 0.55 end
  local p = U.clamp(localT / c.duration, 0, 1)
  return 1 - p
end

local function drawOneTile(id, x, y, size, alpha, highlight, blur)
  if blur and blur > 0.25 then
    local spread = 10 + blur * 22
    Symbols.drawTile(id, x, y - spread, size, {alpha = alpha * 0.25, highlight = 0, flat = true})
    Symbols.drawTile(id, x, y + spread * 0.6, size, {alpha = alpha * 0.22, highlight = 0, flat = true})
  end
  Symbols.drawTile(id, x, y, size, {alpha = alpha, highlight = highlight or 0})
end

local function px(x, y, w, h)
  love.graphics.rectangle("fill", math.floor(x), math.floor(y), math.floor(w), math.floor(h))
end

local function bulb(x, y, i, boost)
  local t = Game.time or 0
  local on = boost and (math.floor(t * 14 + i) % 2 == 0) or (math.floor(t * 5 + i) % 4 == 0)
  local tier = Game.prizeTier
  if on and boost and tier == "rare" then
    love.graphics.setColor(0.78, 0.45, 1, 1)
  elseif on and boost and tier == "legend" then
    love.graphics.setColor(1, 0.95, 0.72, 1)
  elseif on then
    love.graphics.setColor(1, 0.86, 0.32, 1)
  else
    love.graphics.setColor(0.28, 0.12, 0.05, 1)
  end
  px(x, y, 8, 8)
  if on then
    love.graphics.setColor(1, 1, 0.85, 0.95)
    px(x + 2, y + 2, 3, 3)
  end
end

function Reels.drawCabinet()
  local x = T.left.x + 8
  local y = T.cabinetTop or 72
  local w = T.left.w - 16
  local h = (T.cabinetBottom or (T.gridY + T.gridH + 48)) - y
  love.graphics.setColor(0, 0, 0, 0.45)
  px(x + 8, y + 8, w, h)
  love.graphics.setColor(0.78, 0.36, 0.08, 1)
  px(x, y, w, h)
  love.graphics.setColor(0.96, 0.74, 0.24, 1)
  px(x + 6, y + 6, w - 12, h - 12)
  love.graphics.setColor(0.46, 0.20, 0.05, 1)
  px(x + 12, y + 12, w - 24, h - 24)

  love.graphics.setColor(0.40, 0.14, 0.04, 1)
  px(x + 28, y + 2, w - 56, 16)
  love.graphics.setColor(1, 0.78, 0.18, 1)
  px(x + 32, y + 4, w - 64, 12)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(0.28, 0.10, 0.02, 1)
  love.graphics.printf("转运", x, y + 4, w, "center")

  local boost = (Game.winFx or 0) > 0.05 or Game.phase == "celebrating"
  local topBulbY = y + 20
  if not T.arrowUp or topBulbY + 8 <= T.arrowUp.y - 2 then
    for i = 0, 8 do
      local bx = x + 22 + i * ((w - 52) / 8)
      bulb(bx, topBulbY, i, boost)
    end
  end
  local sideTop = (T.arrowUp and (T.arrowUp.y + T.arrowUp.h + 6)) or (T.gridY + 8)
  local sideBot = T.gridY + T.gridH - 8
  for i = 0, 4 do
    local by = sideTop + i * math.max(8, (sideBot - sideTop) / 4)
    bulb(x + 16, by, i + 1, boost)
    bulb(x + w - 24, by, i + 4, boost)
  end

  love.graphics.setColor(0.04, 0.03, 0.05, 1)
  px(T.gridX - 8, T.gridY - 8, T.gridW + 16, T.gridH + 16)
  love.graphics.setColor(0.95, 0.72, 0.22, 1)
  px(T.gridX - 8, T.gridY - 8, T.gridW + 16, 4)
  px(T.gridX - 8, T.gridY + T.gridH + 4, T.gridW + 16, 4)
  px(T.gridX - 8, T.gridY - 8, 4, T.gridH + 16)
  px(T.gridX + T.gridW + 4, T.gridY - 8, 4, T.gridH + 16)
end

function Reels.drawRarityFrame(x, y, size, id)
  id = id or "common"
  local c = Rarity.color[id] or Rarity.color.common
  if id == "common" then
    love.graphics.setColor(0.55, 0.40, 0.16, 0.85)
    love.graphics.setLineWidth(2)
  else
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.setLineWidth(id == "legend" and 4 or 3)
  end
  love.graphics.rectangle("line", math.floor(x) + 1, math.floor(y) + 1, size - 2, size - 2)
  if id == "legend" then
    local a = 0.35 + 0.35 * math.sin((Game.time or 0) * 5)
    love.graphics.setColor(1, 0.92, 0.45, a)
    love.graphics.rectangle("line", math.floor(x) + 6, math.floor(y) + 6, size - 12, size - 12)
  end
  love.graphics.setLineWidth(1)
end

function Reels.rebuildHits()
  Reels.hits = {}
  local can = Game.canNudge()
  local both = Game.cores and Game.cores.bothway
  local lock = Game.cores and Game.cores.lockcol and Game.mode == "recruit" and Game.phase ~= "spinning"
  for c = 1, 3 do
    local x = T.cellRect(c, 1)
    local cx = x + T.cell * 0.5
    if can then
      local dw, dh = 58, T.arrowDown.h
      Reels.hits[#Reels.hits + 1] = {
        x = cx - dw * 0.5, y = T.arrowDown.y, w = dw, h = dh,
        col = c, dir = 1, kind = "nudge",
      }
      if both then
        local uw, uh = 58, T.arrowUp.h
        Reels.hits[#Reels.hits + 1] = {
          x = cx - uw * 0.5, y = T.arrowUp.y, w = uw, h = uh,
          col = c, dir = -1, kind = "nudge",
        }
      end
    end
    if lock then
      Reels.hits[#Reels.hits + 1] = {
        x = x + 2, y = T.gridY + 2, w = 18, h = 16,
        col = c, kind = "lock",
      }
    end
  end
end

function Reels.hitAt(px, py)
  Reels.rebuildHits()
  for _, h in ipairs(Reels.hits) do
    if px >= h.x and py >= h.y and px <= h.x + h.w and py <= h.y + h.h then
      return h
    end
  end
  return nil
end

local function arrowPlate(x, y, w, h, edge)
  love.graphics.setColor(0.05, 0.04, 0.03, 1)
  px(x, y, w, h)
  love.graphics.setColor(edge[1], edge[2], edge[3], 1)
  px(x, y, w, 3)
  px(x, y + h - 3, w, 3)
  px(x, y, 3, h)
  px(x + w - 3, y, 3, h)
end

-- Glyph rects are local, y growing downward. The down tip is the lowest
-- narrow rect; the up tip is the highest narrow rect.
Reels.arrowGlyph = {
  down = {
    {16, 0, 12, 6},
    {4, 6, 36, 4},
    {8, 10, 28, 4},
    {12, 14, 20, 4},
    {16, 18, 12, 3},
    {20, 21, 4, 4},
  },
  up = {
    {20, 0, 4, 4},
    {16, 4, 12, 3},
    {12, 7, 20, 3},
    {8, 10, 28, 3},
    {4, 13, 36, 4},
    {16, 17, 12, 5},
  },
}

local function glyphSize(rects)
  local gw, gh = 0, 0
  for _, r in ipairs(rects) do
    gw = math.max(gw, r[1] + r[3])
    gh = math.max(gh, r[2] + r[4])
  end
  return gw, gh
end

local function drawGlyph(rects, x, y, w, h)
  local gw, gh = glyphSize(rects)
  local ox = x + math.floor((w - gw) * 0.5)
  local oy = y + math.floor((h - gh) * 0.5)
  for _, r in ipairs(rects) do
    px(ox + r[1], oy + r[2], r[3], r[4])
  end
end

local function arrowDown(x, y, w, h, hot)
  arrowPlate(x, y, w, h, hot and {1, 1, 0.55} or {1, 0.96, 0.75})
  love.graphics.setColor(1, 0.98, 0.86, 1)
  drawGlyph(Reels.arrowGlyph.down, x, y, w, h)
end

local function arrowUp(x, y, w, h, hot)
  arrowPlate(x, y, w, h, hot and {0.75, 0.95, 1} or {0.9, 0.97, 1})
  love.graphics.setColor(0.75, 0.96, 1, 1)
  drawGlyph(Reels.arrowGlyph.up, x, y, w, h)
end

function Reels.drawNudgeChrome()
  Reels.rebuildHits()
  local preview = Game.cores and Game.cores.preview and Game.canNudge()
  for _, h in ipairs(Reels.hits) do
    if h.kind == "nudge" and h.dir > 0 then
      arrowDown(h.x, h.y, h.w, h.h, preview and Game.previewNudge(h.col, 1))
    elseif h.kind == "nudge" then
      arrowUp(h.x, h.y, h.w, h.h, preview and Game.previewNudge(h.col, -1))
    elseif h.kind == "lock" then
      local on = Game.lockedCol == h.col
      love.graphics.setColor(on and {1, 0.86, 0.3, 1} or {0.35, 0.22, 0.1, 0.9})
      px(h.x, h.y, h.w, h.h)
      love.graphics.setColor(on and {0.3, 0.12, 0.02, 1} or {0.95, 0.8, 0.4, 1})
      love.graphics.setFont(Fonts.tiny)
      love.graphics.print(on and "锁" or "开", h.x + 1, h.y)
    end
  end
  love.graphics.setFont(Fonts.smallB)
  love.graphics.setColor(1, 0.94, 0.72, 1)
  local label = "本波剩余微调 " .. tostring(Game.nudges or 0) .. " 次   1/2/3 向下"
  if Game.cores and Game.cores.bothway then
    label = label .. "   A/S/D 向上"
  end
  if Game.forceWinNudge then label = label .. "  终拨" end
  love.graphics.printf(label, T.left.x + 8, T.nudgeCaptionY, T.left.w - 16, "center")
end

function Reels.drawSparks()
  local life = Game.winFx or 0
  if life <= 0.05 then return end
  local tier = Game.prizeTier or "common"
  local n = (tier == "legend" and 18) or (tier == "rare" and 12) or (tier == "fine" and 8) or 6
  local cx, cy = T.gridX + T.gridW * 0.5, T.gridY + T.gridH * 0.5
  local t = Game.time or 0
  for i = 1, n do
    local ang = t * 2.2 + i * 0.7
    local rad = 28 + (i % 5) * 16 + math.sin(t * 6 + i) * 6
    local x = cx + math.cos(ang) * rad
    local y = cy + math.sin(ang) * rad * 0.72
    local s = (tier == "legend" and 7 or 5) - (i % 3)
    if tier == "rare" then
      love.graphics.setColor(0.75, 0.4, 1, 0.9)
    elseif tier == "legend" then
      love.graphics.setColor(1, 0.9, 0.4, 0.95)
    else
      love.graphics.setColor(1, 0.8, 0.3, 0.9)
    end
    px(x, y, s, s)
  end
  if Game.prizeText and (Game.prizeLife or 0) > 0 then
    love.graphics.setFont(tier == "legend" and Fonts.title or Fonts.heading)
    local a = math.min(1, Game.prizeLife)
    love.graphics.setColor(0.15, 0.06, 0.02, 0.75 * a)
    local bw = 160
    px(cx - bw * 0.5, cy - 22, bw, 40)
    if tier == "legend" then
      love.graphics.setColor(1, 0.9, 0.45, a)
    elseif tier == "rare" then
      love.graphics.setColor(0.9, 0.7, 1, a)
    else
      love.graphics.setColor(1, 0.95, 0.8, a)
    end
    love.graphics.printf(Game.prizeText, cx - bw * 0.5, cy - 16, bw, "center")
  end
end

function Reels.draw()
  local st = stride()
  Reels.drawCabinet()

  -- Columns
  for c = 1, COLS do
    local col = Reels.cols[c]
    local x, y0 = T.cellRect(c, 1)
    -- Clip to the 3-row well for this column (including gaps)
    local clipX = x - 1
    local clipY = T.gridY - 2
    local clipW = T.cell + 2
    local clipH = T.gridH + 4
    love.graphics.setScissor(clipX, clipY, clipW, clipH)

    local blur = Reels.speed(c)
    local symbols = col.symbols
    local scroll = col.scroll or 0
    for i = 1, #symbols do
      local y = T.gridY + (i - 1) * st - scroll
      if y + T.cell >= clipY - 8 and y <= clipY + clipH + 8 then
        -- Highlight only the landed, visible result cells (last 3, when stopped).
        local highlight = 0
        if col.state == "stopped" or not Reels.active then
          local row = i - (#symbols - ROWS)
          if row >= 1 and row <= 3 then
            highlight = Game.cellHighlighted(c, row)
          end
        end
        drawOneTile(symbols[i], x, y, T.cell, 1, highlight, blur)
        if (col.state == "stopped" or not Reels.active) and blur < 0.2 then
          local row = i - (#symbols - ROWS)
          if row >= 1 and row <= 3 then
            local rid = Game.cellRarity and Game.cellRarity[row] and Game.cellRarity[row][c]
            Reels.drawRarityFrame(x, y, T.cell, rid or "common")
          end
        end
      end
    end
    love.graphics.setScissor()

    -- Column separators (subtle)
    if c < COLS then
      local sx = x + T.cell + T.gap * 0.5
      love.graphics.setColor(0.78, 0.62, 0.28, 0.18)
      love.graphics.setLineWidth(1)
      love.graphics.line(sx, T.gridY, sx, T.gridY + T.gridH)
    end
  end

  -- Winning lines on top of tiles
  Reels.drawWinLines()
  Reels.drawSparks()
  Reels.drawNudgeChrome()
end

function Reels.drawWinLines()
  local amt = Game.flashAmount()
  if amt <= 0 or not Game.lastWins or #Game.lastWins == 0 then return end
  love.graphics.setLineJoin("bevel")
  love.graphics.setLineStyle("smooth")
  for _, w in ipairs(Game.lastWins) do
    local pts = {}
    for _, cell in ipairs(w.cells) do
      local cx, cy = T.cellCenter(cell[1], cell[2])
      pts[#pts + 1] = cx
      pts[#pts + 1] = cy
    end
    -- Glow
    love.graphics.setLineWidth(14)
    love.graphics.setColor(1, 0.85, 0.25, 0.22 * amt)
    love.graphics.line(pts)
    love.graphics.setLineWidth(6)
    love.graphics.setColor(1, 0.92, 0.40, 0.85 * amt)
    love.graphics.line(pts)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(1, 1, 0.85, 0.95 * amt)
    love.graphics.line(pts)
    -- End caps
    love.graphics.setColor(1, 0.95, 0.5, amt)
    love.graphics.circle("fill", pts[1], pts[2], 5)
    love.graphics.circle("fill", pts[#pts - 1], pts[#pts], 5)
  end
  love.graphics.setLineWidth(1)
end

return Reels
