local T = {}

T.W = 1400
T.H = 800

T.bg         = {0.045, 0.055, 0.085}
T.bgLift     = {0.07, 0.09, 0.13}
T.panel      = {0.10, 0.12, 0.18, 0.96}
T.panelInner = {0.07, 0.085, 0.125, 0.95}
T.panelEdge  = {0.28, 0.24, 0.16, 1}
T.gold       = {0.93, 0.76, 0.30}
T.goldLight  = {0.99, 0.92, 0.62}
T.goldDim    = {0.55, 0.42, 0.16}
T.cream      = {0.94, 0.91, 0.84}
T.muted      = {0.62, 0.64, 0.70}
T.dim        = {0.40, 0.42, 0.48}
T.line       = {0.22, 0.24, 0.32}
T.felt       = {0.06, 0.16, 0.12}
T.machine    = {0.11, 0.10, 0.14}
T.machineRim = {0.78, 0.62, 0.28}
T.cellBg     = {0.04, 0.045, 0.07}
T.danger     = {0.90, 0.32, 0.30}
T.success    = {0.42, 0.82, 0.52}
T.accent     = {0.45, 0.78, 0.95}
T.shadow     = {0, 0, 0, 0.45}
T.path       = {0.16, 0.13, 0.09}
T.grass      = {0.07, 0.14, 0.09}

T.cell = 90
T.gap  = 10
T.boardRows = 2
T.boardCols = 4
T.tile = 84
T.tileGapX = 18
T.fieldCap = 8
T.meleeRange = 58
T.backGap = 80
T.unitRadius = 18

-- Computed in T.compute() so we can keep a single source of truth.
function T.compute()
  T.topH = 62

  T.left = {x = 16, y = 70, w = 424, h = T.H - 86}

  local gridW = 3 * T.cell + 2 * T.gap
  local gridH = gridW
  T.gridW = gridW
  T.gridH = gridH
  T.gridX = T.left.x + (T.left.w - gridW) * 0.5
  -- Room above the window for an up-arrow band, and room below for
  -- down arrows, a caption, and two-line buttons. The class legend is gone.
  T.gridY = 136
  T.arrowUp = { y = T.gridY - 38, h = 30 }
  T.arrowDown = { y = T.gridY + T.gridH + 12, h = 40 }
  T.nudgeCaptionY = T.arrowDown.y + T.arrowDown.h + 14
  T.cabinetTop = 72
  T.cabinetBottom = T.arrowDown.y + T.arrowDown.h + 6

  local btnH = 92
  local btnY = T.nudgeCaptionY + 28
  T.spinBtn  = {x = T.left.x + 14,  y = btnY, w = 196, h = btnH}
  T.fightBtn = {x = T.left.x + 218, y = btnY, w = 192, h = btnH}
  -- 下一波 / 重新开始 sit in the same slot as 迎战 during those modes,
  -- and also as large overlay buttons.
  T.waveBtn    = {x = T.left.x + 218, y = btnY, w = 192, h = btnH}
  T.restartBtn = {x = T.W * 0.5 - 110, y = T.H * 0.5 + 48, w = 220, h = 56}
  T.nextBtn    = {x = T.W * 0.5 - 110, y = T.H * 0.5 + 48, w = 220, h = 56}

  -- The old recruit tray is gone. The field uses that space.
  T.field = {x = 452, y = 70, w = 932, h = 710}
  T.bench = {x = 452, y = 780, w = 932, h = 0}

  -- Leftmost leak line: enemies that cross it deduct one life. No building sits here.
  T.baseHitX = T.field.x + 22
  T.spawnX = T.field.x + T.field.w - 36

  -- The battle panel's lower band is the only walkable road. About 30% of that
  -- panel, not of the whole window. Everything above it is scenery.
  local roadH = math.floor(T.field.h * 0.30)
  T.road = {
    x = T.field.x + 6,
    y = T.field.y + T.field.h - roadH - 8,
    w = T.field.w - 12,
    h = roadH,
  }

  local boardW = T.boardCols * T.tile + (T.boardCols - 1) * T.tileGapX
  T.boardX = T.baseHitX + 14
  T.boardW = boardW
  T.pathX0 = T.boardX + boardW + 8

  -- Ranged attack range is 40% of the battlefield width (a consistent, visible limit).
  T.rangedRange = math.floor(T.field.w * 0.40)

  -- Deployment is the left part of the road, not a tall rectangle.
  -- Wide enough for two ground lines and several columns, so 8–10 still spread.
  local deployLeft = T.baseHitX + 14
  local deployRightLimit = T.field.x + T.field.w - 8
  local playW = deployRightLimit - deployLeft
  T.deploy = {
    x = deployLeft,
    y = T.road.y + 4,
    w = math.floor(playW * 0.86),
    h = T.road.h - 8,
  }

  -- Walkable combat road, from just right of the leak line to the enemy entrance.
  T.arena = {
    x = T.baseHitX + 8,
    y = T.road.y + 16,
    w = T.spawnX - (T.baseHitX + 8) - 4,
    h = T.road.h - 28,
  }

  local laneGap = math.max(36, math.floor(T.road.h * 0.18))
  local footY = T.road.y + T.road.h * 0.72
  T.laneY = {
    footY - T.tile - laneGap * 0.5,
    footY - laneGap * 0.15,
  }
  T.laneCenterY = {
    T.road.y + T.road.h * 0.38,
    T.road.y + T.road.h * 0.72,
  }

  T.spriteScale = 4

  -- Top-bar anchors for floaters / HUD
  T.goldAnchor = {x = 520, y = 11}
  T.hpAnchor   = {x = 836, y = 11}
end

function T.tileRect(col, row)
  -- col 1 = front (right, closer to the path); col 4 = back (left, by the base)
  local x = T.boardX + (T.boardCols - col) * (T.tile + T.tileGapX)
  local y = T.laneY[row]
  return x, y, T.tile, T.tile
end

function T.tileCenter(col, row)
  local x, y, w, h = T.tileRect(col, row)
  return x + w * 0.5, T.laneCenterY[row]
end

function T.cellRect(col, row)
  local x = T.gridX + (col - 1) * (T.cell + T.gap)
  local y = T.gridY + (row - 1) * (T.cell + T.gap)
  return x, y, T.cell, T.cell
end

function T.cellCenter(col, row)
  local x, y, w, h = T.cellRect(col, row)
  return x + w * 0.5, y + h * 0.5
end

T.compute()

return T
