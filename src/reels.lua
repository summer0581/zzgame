local T = require "src.theme"
local U = require "src.utils"
local Symbols = require "src.symbols"
local Audio = require "src.audio"
local Game = require "src.game"

local Reels = {}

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

function Reels.draw()
  local st = stride()
  -- Machine well / felt behind the grid
  local pad = 22
  local fx = T.gridX - pad
  local fy = T.gridY - pad
  local fw = T.gridW + pad * 2
  local fh = T.gridH + pad * 2

  -- Outer shadow
  love.graphics.setColor(0, 0, 0, 0.45)
  U.rr("fill", fx + 6, fy + 8, fw, fh, 22)

  -- Dark metal / wood frame
  love.graphics.setColor(0.12, 0.10, 0.13, 1)
  U.rr("fill", fx, fy, fw, fh, 22)

  -- Gold rim
  love.graphics.setLineWidth(4)
  love.graphics.setColor(0.78, 0.62, 0.28, 1)
  U.rr("line", fx + 3, fy + 3, fw - 6, fh - 6, 20)
  love.graphics.setLineWidth(1.4)
  love.graphics.setColor(0.98, 0.90, 0.55, 0.55)
  U.rr("line", fx + 8, fy + 8, fw - 16, fh - 16, 16)

  -- Inner well
  love.graphics.setColor(0.035, 0.04, 0.06, 1)
  U.rr("fill", T.gridX - 8, T.gridY - 8, T.gridW + 16, T.gridH + 16, 12)

  -- Corner studs
  local studs = {
    {fx + 16, fy + 16}, {fx + fw - 16, fy + 16},
    {fx + 16, fy + fh - 16}, {fx + fw - 16, fy + fh - 16},
  }
  for _, s in ipairs(studs) do
    love.graphics.setColor(0.85, 0.68, 0.28, 1)
    love.graphics.circle("fill", s[1], s[2], 5)
    love.graphics.setColor(0.98, 0.90, 0.55, 0.8)
    love.graphics.circle("fill", s[1] - 1, s[2] - 1, 2)
  end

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
