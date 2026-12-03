local T = require "src.theme"
local U = require "src.utils"
local Fonts = require "src.fonts"
local Symbols = require "src.symbols"
local Game = require "src.game"
local Reels = require "src.reels"
local Audio = require "src.audio"
local Battle = require "src.battle"
local Units = require "src.units"
local Sprites = require "src.sprites"
local Version = require "src.version"
local Stage   = require "src.stage"
local utf8    = require "utf8"
local Updater = require "src.updater"
local Scale = require "src.scale"
local Rarity = require "src.rarity"

local UI = {}

UI.hover = nil
UI.pressed = nil
UI.bgCanvas = nil
UI.dust = {}
UI.benchHits = {}
UI.actionHits = {}
UI.codexOpen = false
UI.codexBtn = nil
UI.codexClose = nil
UI.statPanel = nil
UI.statClose = nil
UI.classHits = {}
UI.awakenHits = {}
UI.classClose = nil
UI.coreHits = {}
UI.coreBar = nil
UI.coreDetailOpen = false
UI.coreDetail = nil
UI.coreDetailClose = nil
UI.drag = nil
UI.mergeHits = {}
UI.mergeCancel = nil

local function inBtn(name, mx, my)
  local b = T[name]
  return b and U.hit(mx, my, b)
end

function UI.load()
  UI.bgCanvas = love.graphics.newCanvas(T.W, T.H)
  love.graphics.setCanvas(UI.bgCanvas)
  love.graphics.clear(T.bg[1], T.bg[2], T.bg[3], 1)
  local cx, cy = T.field.x + T.field.w * 0.45, T.field.y + T.field.h * 0.5
  for i = 18, 1, -1 do
    love.graphics.setColor(0.35, 0.22, 0.08, 0.010 * i)
    love.graphics.circle("fill", cx, cy + 10, 80 + i * 28)
  end
  love.math.setRandomSeed(42)
  for i = 1, 240 do
    local x = love.math.random(0, T.W)
    local y = love.math.random(0, T.H)
    local a = 0.03 + love.math.random() * 0.06
    love.graphics.setColor(0.80, 0.75, 0.55, a)
    love.graphics.circle("fill", x, y, love.math.random() < 0.8 and 1 or 1.6)
  end
  for i = 0, 90 do
    local a = 0.55 * (i / 90) * (i / 90)
    love.graphics.setColor(0, 0, 0, a)
    love.graphics.rectangle("fill", 0, i, T.W, 1)
    love.graphics.rectangle("fill", 0, T.H - 1 - i, T.W, 1)
    love.graphics.rectangle("fill", i, 0, 1, T.H)
    love.graphics.rectangle("fill", T.W - 1 - i, 0, 1, T.H)
  end
  love.graphics.setCanvas()
  love.math.setRandomSeed((love.timer and love.timer.getTime() or 1) * 100000)

  UI.dust = {}
  for i = 1, 28 do
    UI.dust[i] = {
      x = love.math.random() * T.W,
      y = love.math.random() * T.H,
      s = 0.6 + love.math.random() * 1.4,
      sp = 6 + love.math.random() * 14,
      a = 0.08 + love.math.random() * 0.12,
      p = love.math.random() * math.pi * 2,
    }
  end
end

local function layoutActions()
  UI.actionHits = {}
  local x = T.field.x + T.field.w - 16
  local y = T.field.y + T.field.h - 40
  local sel = Battle.selected
  if not sel or Game.mode ~= "recruit" or Game.phase == "spinning" then
    return
  end
  local function add(id, label, w, kind)
    x = x - w - 8
    UI.actionHits[#UI.actionHits + 1] = {
      id = id, label = label, kind = kind,
      x = x, y = y, w = w, h = 28,
    }
  end
  if Units.canClassChange(sel) then
    local label = "选择转职"
    add("class", label, 22 + Fonts.smallB:getWidth(label), "ok")
  elseif Units.canSecondClass(sel) then
    local label = "选择二次转职"
    add("second", label, 22 + Fonts.smallB:getWidth(label), "ok")
  elseif Units.canAwaken(sel) then
    local names = { "觉醒", "二次觉醒", "三次觉醒" }
    local label = names[(sel.awakenTier or 0) + 1] or "觉醒"
    add("awaken", label, 22 + Fonts.smallB:getWidth(label), "ok")
  end
end

local function layoutBench()
  UI.benchHits = {}
  layoutActions()
end

function UI.update(dt)
  for _, d in ipairs(UI.dust) do
    d.y = d.y - d.sp * dt * 0.35
    d.x = d.x + math.sin((love.timer.getTime() or 0) * 0.6 + d.p) * 8 * dt
    if d.y < -8 then
      d.y = T.H + 8
      d.x = love.math.random() * T.W
    end
  end
  layoutBench()

  local mx, my = love.mouse.getPosition()
  UI.hover = nil
  local editable = (Game.mode == "recruit" and Game.phase ~= "spinning")
  if Game.mode == "defeat" and inBtn("restartBtn", mx, my) then
    UI.hover = "restartBtn"
  elseif Game.mode == "victory" and inBtn("nextBtn", mx, my) then
    UI.hover = "nextBtn"
  elseif Game.mode == "recruit" then
    if inBtn("spinBtn", mx, my) then UI.hover = "spinBtn" end
    if inBtn("fightBtn", mx, my) then UI.hover = "fightBtn" end
    if editable then
      for _, a in ipairs(UI.actionHits) do
        if U.hit(mx, my, a) then UI.hover = "action:" .. a.id end
      end
      for _, h in ipairs(UI.mergeHits) do
        if U.hit(mx, my, h) then UI.hover = "merge:" .. (h.id or "") end
      end
      if UI.mergeCancel and U.hit(mx, my, UI.mergeCancel) then
        UI.hover = "merge-cancel"
      end
      if Battle.unitAtPoint(mx, my, 34) then
        UI.hover = "field-unit"
      elseif Battle.inDeploy(mx, my) then
        UI.hover = "deploy"
      end
    end
  end
  do
    local mx, my = love.mouse.getPosition()
    if UI.codexBtn and U.hit(mx, my, UI.codexBtn) then
      UI.hover = "codex"
    elseif UI.codexClose and U.hit(mx, my, UI.codexClose) then
      UI.hover = "codex-close"
    elseif UI.classClose and U.hit(mx, my, UI.classClose) then
      UI.hover = "class-close"
    elseif UI.statClose and U.hit(mx, my, UI.statClose) then
      UI.hover = "stat-close"
    elseif UI.coreDetailClose and U.hit(mx, my, UI.coreDetailClose) then
      UI.hover = "core-detail-close"
    elseif UI.coreBar and U.hit(mx, my, UI.coreBar) then
      UI.hover = "core-bar"
    elseif UI.statPanel and U.hit(mx, my, UI.statPanel) then
      UI.hover = "stat-panel"
    elseif Updater.hits.check and U.hit(mx, my, Updater.hits.check) then
      UI.hover = "check-update"
    elseif Updater.hits.apply and U.hit(mx, my, Updater.hits.apply) then
      UI.hover = "apply-update"
    elseif Updater.hits.later and U.hit(mx, my, Updater.hits.later) then
      UI.hover = "later-update"
      elseif Updater.hits.banner and U.hit(mx, my, Updater.hits.banner) then
      UI.hover = "update-banner"
    end
    for _, h in ipairs(UI.classHits) do
      if U.hit(mx, my, h) then UI.hover = "class-card" end
    end
    for _, h in ipairs(UI.awakenHits) do
      if U.hit(mx, my, h) then UI.hover = "awaken-card" end
    end
    for _, h in ipairs(UI.coreHits) do
      if U.hit(mx, my, h) then UI.hover = "core-card" end
    end
  end
  if love.mouse.isDown(1) and UI.hover then
    UI.pressed = UI.hover
  elseif not love.mouse.isDown(1) then
    UI.pressed = nil
  end
end

local function px(x, y, w, h)
  love.graphics.rectangle("fill", math.floor(x), math.floor(y), math.floor(w), math.floor(h))
end

local function drawPixelButton(rect, label, kind, enabled, sub)
  local mx, my = love.mouse.getPosition()
  local hover = enabled and U.hit(mx, my, rect)
  local pressed = hover and love.mouse.isDown(1)
  local oy = pressed and 2 or 0
  local body, face, edge
  if kind == "fight" then
    body = enabled and {0.62, 0.16, 0.12, 1} or {0.28, 0.14, 0.12, 1}
    face = enabled and {0.86, 0.28, 0.18, 1} or {0.36, 0.18, 0.16, 1}
    edge = enabled and {1, 0.72, 0.32, 1} or {0.45, 0.32, 0.22, 1}
  else
    body = enabled and {0.72, 0.38, 0.08, 1} or {0.32, 0.22, 0.12, 1}
    face = enabled and {0.95, 0.68, 0.16, 1} or {0.42, 0.30, 0.16, 1}
    edge = enabled and {1, 0.9, 0.45, 1} or {0.5, 0.38, 0.2, 1}
  end
  if hover and enabled then
    face = {face[1] + 0.05, face[2] + 0.05, face[3], 1}
  end
  love.graphics.setColor(0, 0, 0, 0.4)
  px(rect.x + 4, rect.y + 4, rect.w, rect.h)
  love.graphics.setColor(edge)
  px(rect.x, rect.y + oy, rect.w, rect.h)
  love.graphics.setColor(body)
  px(rect.x + 4, rect.y + oy + 4, rect.w - 8, rect.h - 8)
  local labelH = Fonts.button:getHeight()
  local subH = (sub and sub ~= "") and Fonts.smallB:getHeight() or 0
  local labelY = rect.y + oy + 12
  local subY = labelY + labelH + 6
  love.graphics.setColor(face)
  px(rect.x + 8, labelY - 4, rect.w - 16, labelH + 4)
  local t = Game.time or 0
  local bulbY = rect.y + oy + rect.h - 12
  if subH > 0 and bulbY < subY + subH + 4 then
    bulbY = subY + subH + 4
  end
  for i = 0, 4 do
    local on = math.floor(t * 4 + i) % 3 == 0
    love.graphics.setColor(on and edge or body)
    px(rect.x + 10 + i * ((rect.w - 28) / 4), bulbY, 6, 6)
  end
  love.graphics.setFont(Fonts.button)
  love.graphics.setColor(enabled and {0.18, 0.07, 0.02, 1} or {0.4, 0.32, 0.24, 1})
  if kind == "fight" then
    love.graphics.setColor(enabled and {1, 0.95, 0.88, 1} or {0.55, 0.45, 0.4, 1})
  end
  love.graphics.printf(label, rect.x, labelY, rect.w, "center")
  if subH > 0 then
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(enabled and {0.22, 0.09, 0.02, 1} or {0.45, 0.38, 0.3, 1})
    if kind == "fight" then
      love.graphics.setColor(enabled and {1, 0.9, 0.75, 1} or {0.55, 0.45, 0.4, 1})
    end
    love.graphics.printf(sub, rect.x, subY, rect.w, "center")
  end
end

local function drawButton(rect, label, kind, enabled, sub)
  if kind == "spin" or kind == "fight" then
    drawPixelButton(rect, label, kind, enabled, sub)
    return
  end
  local mx, my = love.mouse.getPosition()
  local hover = enabled and U.hit(mx, my, rect)
  local pressed = hover and love.mouse.isDown(1)
  local ox, oy = 0, 0
  if pressed then ox, oy = 0, 2 end

  local bg, fg, rim
  if kind == "spin" then
    bg = enabled and {0.78, 0.52, 0.12, 1} or {0.28, 0.24, 0.18, 1}
    if hover and enabled then bg = {0.90, 0.64, 0.16, 1} end
    fg = enabled and {0.12, 0.07, 0.02, 1} or {0.45, 0.42, 0.38, 1}
    rim = enabled and {0.98, 0.86, 0.40, 1} or {0.40, 0.36, 0.28, 1}
  elseif kind == "fight" then
    bg = enabled and {0.62, 0.22, 0.20, 1} or {0.22, 0.16, 0.16, 1}
    if hover and enabled then bg = {0.78, 0.30, 0.24, 1} end
    fg = enabled and {0.99, 0.93, 0.88, 1} or T.dim
    rim = enabled and {0.95, 0.62, 0.40, 1} or {0.40, 0.30, 0.28, 1}
  elseif kind == "ok" then
    bg = enabled and {0.18, 0.46, 0.28, 1} or {0.16, 0.18, 0.22, 1}
    if hover and enabled then bg = {0.24, 0.58, 0.34, 1} end
    fg = enabled and T.cream or T.dim
    rim = enabled and {0.55, 0.90, 0.60, 0.95} or {0.30, 0.32, 0.36, 1}
  else
    bg = enabled and {0.18, 0.28, 0.36, 1} or {0.16, 0.18, 0.22, 1}
    if hover and enabled then bg = {0.24, 0.38, 0.48, 1} end
    fg = enabled and T.cream or T.dim
    rim = enabled and {0.50, 0.72, 0.85, 0.9} or {0.30, 0.32, 0.36, 1}
  end

  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", rect.x + 3, rect.y + 5, rect.w, rect.h, 12)
  love.graphics.setColor(bg)
  U.rr("fill", rect.x + ox, rect.y + oy, rect.w, rect.h, 12)
  if enabled then
    love.graphics.setColor(1, 1, 1, 0.10)
    U.rr("fill", rect.x + ox + 4, rect.y + oy + 3, rect.w - 8, rect.h * 0.42, 10)
  end
  love.graphics.setLineWidth(2)
  love.graphics.setColor(rim)
  U.rr("line", rect.x + ox + 1, rect.y + oy + 1, rect.w - 2, rect.h - 2, 12)

  love.graphics.setFont(Fonts.button)
  love.graphics.setColor(fg)
  local textY = rect.y + oy + (sub and 8 or (rect.h - Fonts.button:getHeight()) * 0.5)
  love.graphics.printf(label, rect.x + ox, textY, rect.w, "center")
  if sub then
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(fg[1], fg[2], fg[3], 0.85)
    love.graphics.printf(sub, rect.x + ox, rect.y + oy + rect.h - 22, rect.w, "center")
  end
end

local function hudChip(x, y, w, label, value, valueColor)
  love.graphics.setColor(0.10, 0.11, 0.16, 0.92)
  U.rr("fill", x, y, w, 40, 8)
  love.graphics.setColor(0.62, 0.50, 0.22, 0.55)
  love.graphics.setLineWidth(1)
  U.rr("line", x, y, w, 40, 8)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  love.graphics.print(label, x + 10, y + 4)
  love.graphics.setFont(Fonts.top)
  love.graphics.setColor(valueColor or T.cream)
  love.graphics.print(value, x + 10, y + 16)
end

function UI.drawTopBar()
  love.graphics.setColor(0.08, 0.09, 0.13, 0.96)
  love.graphics.rectangle("fill", 0, 0, T.W, T.topH)
  love.graphics.setColor(0.62, 0.50, 0.22, 0.7)
  love.graphics.setLineWidth(2)
  love.graphics.line(0, T.topH, T.W, T.topH)

  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.print("转运试作", 20, 12)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  love.graphics.print("老虎机 · 守塔  ·  v" .. Version.string, 22, 42)

  local check = {x = 20 + Fonts.plaque:getWidth("转运试作") + 14, y = 14, w = 84, h = 24}
  Updater.hits.check = check
  local mx, my = love.mouse.getPosition()
  local ch = U.hit(mx, my, check)
  love.graphics.setColor(ch and 0.28 or 0.16, ch and 0.24 or 0.16, ch and 0.10 or 0.12, 0.95)
  U.rr("fill", check.x, check.y, check.w, check.h, 6)
  love.graphics.setLineWidth(1)
  love.graphics.setColor(ch and T.goldLight or {0.62, 0.50, 0.22, 0.8})
  U.rr("line", check.x, check.y, check.w, check.h, 6)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(ch and T.goldLight or T.cream)
  love.graphics.printf("试试更新", check.x, check.y + 5, check.w, "center")

  local codex = {x = check.x + check.w + 8, y = 14, w = 56, h = 24}
  UI.codexBtn = codex
  local cxh = U.hit(mx, my, codex)
  love.graphics.setColor(cxh and 0.28 or 0.16, cxh and 0.24 or 0.16, cxh and 0.10 or 0.12, 0.95)
  U.rr("fill", codex.x, codex.y, codex.w, codex.h, 6)
  love.graphics.setLineWidth(1)
  love.graphics.setColor(cxh and T.goldLight or {0.62, 0.50, 0.22, 0.8})
  U.rr("line", codex.x, codex.y, codex.w, codex.h, 6)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(cxh and T.goldLight or T.cream)
  love.graphics.printf("图鉴", codex.x, codex.y + 5, codex.w, "center")

  local phaseName, phaseCol = "招募", T.gold
  if Game.mode == "battle" then phaseName, phaseCol = "守塔", {0.95, 0.45, 0.35, 1} end
  if Game.mode == "victory" then phaseName, phaseCol = "胜利", T.success end
  if Game.mode == "defeat" then phaseName, phaseCol = "失败", T.danger end
  local stageValue = "第 " .. Stage.number(Game.wave) .. " 关  第 " .. Stage.wave(Game.wave) .. " 波"
  local stageTag = Stage.tag(Game.wave)
  if stageTag then stageValue = stageValue .. "  " .. stageTag end
  hudChip(300, 11, 210, "关卡 · " .. phaseName, stageValue, phaseCol)

  hudChip(T.goldAnchor.x, T.goldAnchor.y, 140, "金币", U.formatNum(Game.gold), T.goldLight)

  local cost = Game.currentCost()
  local costText = (Game.freeSpins > 0) and "免费" or (U.formatNum(cost) .. " 金币")
  hudChip(668, 11, 158, "本波转动  " .. Game.spinIndex .. " / " .. Game.maxSpins, "下次消耗  " .. costText, (Game.freeSpins > 0) and T.success or T.cream)

  -- Base lives (7 max). Same pip language as the battlefield header.
  local bx, by, bw = T.hpAnchor.x, 11, 210
  love.graphics.setColor(0.10, 0.11, 0.16, 0.92)
  U.rr("fill", bx, by, bw, 40, 8)
  love.graphics.setColor(0.62, 0.50, 0.22, 0.55)
  U.rr("line", bx, by, bw, 40, 8)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  love.graphics.print("基地生命", bx + 10, by + 3)
  local lives = math.floor((Battle.baseHp or 0) + 0.5) .. " / " .. (Battle.baseMax or 7)
  local ratio = (Battle.baseHp or 0) / math.max(1, Battle.baseMax or 7)
  love.graphics.setFont(Fonts.smallB)
  if ratio <= 0.45 then
    love.graphics.setColor(0.95, 0.45, 0.38, 1)
  elseif ratio < 0.7 then
    love.graphics.setColor(0.95, 0.82, 0.35, 1)
  else
    love.graphics.setColor(T.cream)
  end
  local lw = Fonts.smallB:getWidth(lives)
  love.graphics.print(lives, bx + bw - 10 - lw, by + 2)
  Battle.drawLivesPips(bx + 10, by + 22, 16, 10, 4)

  -- Pity + cores. 保底 still counts paid spins.
  local px, pw = 1054, 332
  love.graphics.setColor(0.10, 0.11, 0.16, 0.92)
  U.rr("fill", px, 11, pw, 40, 8)
  love.graphics.setColor(0.62, 0.50, 0.22, 0.55)
  U.rr("line", px, 11, pw, 40, 8)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  love.graphics.print("保底 " .. Game.pity .. " 次", px + 8, 15)
  love.graphics.setColor(0.08, 0.08, 0.10, 1)
  U.rr("fill", px + 8, 32, 70, 8, 3)
  love.graphics.setColor(0.78, 0.55, 0.22, 1)
  local pityRatio = 1 - (Game.pity / math.max(1, Game.pityMax))
  U.rr("fill", px + 9, 33, 68 * math.max(0, math.min(1, pityRatio)), 6, 2)
  local cx = px + 86
  UI.coreBar = { x = px, y = 11, w = pw, h = 40 }
  local owned = {}
  for _, id in ipairs(Game.CORE_ORDER) do
    if Game.cores[id] then owned[#owned + 1] = id end
  end
  if #owned == 0 then
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.dim)
    love.graphics.print("尚未获得核心", cx, 16)
  else
    local gap = 3
    local size = 26
    local avail = pw - (cx - px) - 8
    local need = #owned * size + (#owned - 1) * gap
    if need > avail then
      gap = 2
      size = math.max(16, math.floor((avail - (#owned - 1) * gap) / #owned))
    end
    local ix = cx
    local iy = 11 + math.floor((40 - size) * 0.5)
    for _, id in ipairs(owned) do
      Sprites.drawCoreIcon(id, ix, iy, size)
      ix = ix + size + gap
    end
  end
  if U.hit(mx, my, UI.coreBar) then
    love.graphics.setLineWidth(2)
    love.graphics.setColor(0.98, 0.90, 0.45, 0.95)
    U.rr("line", px + 1, 12, pw - 2, 38, 8)
  end
end

function UI.drawButtons()
  local canSpin, spinWhy = Game.canSpin()
  local cost = Game.currentCost()
  local sub = (Game.freeSpins > 0) and "免费转动" or (U.formatNum(cost) .. " 金币")
  if not canSpin and spinWhy == "阵地已满，请先合成" then
    sub = "请先合成"
  end
  drawButton(T.spinBtn, "转  动", "spin", canSpin, sub)
  local canFight = Game.canFight()
  local fsub
  if Game.mode == "battle" then
    fsub = "战斗中"
  elseif Game.mode == "victory" then
    fsub = "已获胜"
  elseif Game.mode == "defeat" then
    fsub = "已结束"
  elseif Battle.boardCount() <= 0 then
    fsub = "先转动招募"
  else
    fsub = "上场 " .. Battle.boardCount() .. " 人"
  end
  drawButton(T.fightBtn, "迎  战", "fight", canFight, fsub)
  love.graphics.setFont(Fonts.hint)
  love.graphics.setColor(T.muted)
  love.graphics.printf(Game.message or "", T.left.x + 8, T.H - 28, T.left.w - 16, "center")
end

function UI.drawBench()
  local mx, my = love.mouse.getPosition()
  local sel = Battle.selected
  if sel and Game.mode == "recruit" and Game.phase ~= "spinning" and #UI.actionHits > 0 then
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(0.05, 0.05, 0.08, 0.72)
    local label = "已选中「" .. Units.displayName(sel) .. "」 " .. Units.levelLabel(sel)
    local lw = Fonts.smallB:getWidth(label)
    love.graphics.rectangle("fill", T.field.x + 12, T.field.y + T.field.h - 40, lw + 16, 28)
    love.graphics.setColor(T.goldLight)
    love.graphics.print(label, T.field.x + 20, T.field.y + T.field.h - 34)
  end

  for _, act in ipairs(UI.actionHits) do
    local hover = U.hit(mx, my, act)
    if act.kind == "ok" then
      love.graphics.setColor(hover and 0.24 or 0.16, hover and 0.50 or 0.38, hover and 0.30 or 0.24, 1)
    else
      love.graphics.setColor(hover and 0.46 or 0.32, hover and 0.26 or 0.20, hover and 0.18 or 0.16, 1)
    end
    U.rr("fill", act.x, act.y, act.w, act.h, 6)
    love.graphics.setLineWidth(1)
    if hover then love.graphics.setColor(T.goldLight)
    else love.graphics.setColor(0.70, 0.58, 0.30, 0.9) end
    U.rr("line", act.x, act.y, act.w, act.h, 6)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(T.cream)
    love.graphics.printf(act.label, act.x, act.y + 6, act.w, "center")
  end
end

function UI.drawFloaters()
  for _, f in ipairs(Game.floaters) do
    local t = f.age / f.life
    local a = 1
    if t < 0.1 then a = t / 0.1
    elseif t > 0.65 then a = 1 - (t - 0.65) / 0.35 end
    love.graphics.setFont(Fonts.floater)
    local col = f.color
    love.graphics.setColor(0, 0, 0, 0.55 * a)
    local w = Fonts.floater:getWidth(f.text)
    love.graphics.print(f.text, f.x - w * 0.5 + 1, f.y + 2)
    love.graphics.setColor(col[1], col[2], col[3], a)
    love.graphics.print(f.text, f.x - w * 0.5, f.y)
  end
end

function UI.drawBanners()
  local y = 112
  for i, b in ipairs(Game.banners) do
    local t = b.age / b.life
    local a = 1
    if t < 0.08 then a = t / 0.08
    elseif t > 0.8 then a = 1 - (t - 0.8) / 0.2 end
    local font = Fonts.banner
    love.graphics.setFont(font)
    local tw = font:getWidth(b.text) + 40
    local th = 36
    local x = (T.W - tw) * 0.5
    local yy = y + (i - 1) * 44
    local bg = {0.10, 0.10, 0.14, 0.88 * a}
    local fg = {T.cream[1], T.cream[2], T.cream[3], a}
    if b.kind == "gold" then
      bg = {0.28, 0.18, 0.04, 0.92 * a}
      fg = {1, 0.93, 0.5, a}
    elseif b.kind == "core" then
      bg = {0.20, 0.10, 0.22, 0.92 * a}
      fg = {0.98, 0.75, 1.0, a}
    elseif b.kind == "warn" then
      bg = {0.28, 0.10, 0.10, 0.92 * a}
      fg = {1, 0.70, 0.65, a}
    elseif b.kind == "ok" then
      bg = {0.08, 0.20, 0.12, 0.92 * a}
      fg = {0.70, 1.0, 0.75, a}
    end
    love.graphics.setColor(bg)
    U.rr("fill", x, yy, tw, th, 8)
    love.graphics.setColor(fg[1], fg[2], fg[3], 0.7 * a)
    U.rr("line", x, yy, tw, th, 8)
    love.graphics.setColor(fg)
    love.graphics.printf(b.text, x, yy + (th - font:getHeight()) * 0.5, tw, "center")
  end
end

function UI.drawOverlay()
  if Game.mode ~= "victory" and Game.mode ~= "defeat" then return end
  love.graphics.setColor(0, 0, 0, 0.45)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)
  local w, h = 520, 250
  local x, y = (T.W - w) * 0.5, (T.H - h) * 0.5 - 10
  -- Keep overlay buttons aligned with this card.
  T.nextBtn.x, T.nextBtn.y = x + (w - 220) * 0.5, y + 168
  T.restartBtn.x, T.restartBtn.y = T.nextBtn.x, T.nextBtn.y
  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", x + 5, y + 8, w, h, 16)
  love.graphics.setColor(0.10, 0.11, 0.16, 0.98)
  U.rr("fill", x, y, w, h, 16)
  love.graphics.setLineWidth(2.4)
  if Game.mode == "victory" then
    love.graphics.setColor(0.55, 0.82, 0.45, 1)
  else
    love.graphics.setColor(0.90, 0.35, 0.30, 1)
  end
  U.rr("line", x + 2, y + 2, w - 4, h - 4, 15)
  love.graphics.setFont(Fonts.plaque)
  if Game.mode == "victory" then
    love.graphics.setColor(T.goldLight)
    love.graphics.printf("防守成功！", x, y + 24, w, "center")
    love.graphics.setFont(Fonts.bodyB)
    love.graphics.setColor(T.goldLight)
    love.graphics.printf("获得 " .. U.formatNum(Game.lastBattleReward or 0) .. " 金币", x + 24, y + 74, w - 48, "center")
    love.graphics.setFont(Fonts.body)
    love.graphics.setColor(T.cream)
    love.graphics.printf("全体士兵已回满血，倒下的也已复活，并保留等级、转职与觉醒。", x + 24, y + 104, w - 48, "center")
    drawButton(T.nextBtn, "下 一 波", "ok", true)
  else
    love.graphics.setColor(T.danger)
    love.graphics.printf("基地被攻破", x, y + 24, w, "center")
    love.graphics.setFont(Fonts.body)
    love.graphics.setColor(T.cream)
    love.graphics.printf("本局结束。请点击「重新开始」。", x + 24, y + 86, w - 48, "center")
    drawButton(T.restartBtn, "重新开始", "fight", true)
  end
end

function UI.drawBackground()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(UI.bgCanvas, 0, 0)
  for _, d in ipairs(UI.dust) do
    love.graphics.setColor(0.95, 0.88, 0.55, d.a)
    love.graphics.circle("fill", d.x, d.y, d.s)
  end
end

function UI.drawUpdate()
  Updater.hits.apply = nil
  Updater.hits.later = nil
  Updater.hits.banner = nil
  local mx, my = love.mouse.getPosition()

  -- Slim persistent banner when an update is waiting and the dialog is closed.
  if Updater.available and Updater.banner and not Updater.prompt then
    local text = "发现新版本，点击后重启即可"
    if Updater.pendingVersion then
      text = "发现新版本 v" .. Updater.pendingVersion .. "，点击后重启即可"
    end
    love.graphics.setFont(Fonts.bodyB)
    local tw = Fonts.bodyB:getWidth(text) + 48
    local x, y, w, h = (T.W - tw) * 0.5, T.topH + 8, tw, 36
    Updater.hits.banner = {x = x, y = y, w = w, h = h}
    local hover = U.hit(mx, my, Updater.hits.banner)
    love.graphics.setColor(0, 0, 0, 0.4)
    U.rr("fill", x + 3, y + 4, w, h, 8)
    love.graphics.setColor(0.28, 0.18, 0.05, 0.96)
    U.rr("fill", x, y, w, h, 8)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(hover and T.goldLight or T.gold)
    U.rr("line", x, y, w, h, 8)
    love.graphics.setColor(T.goldLight)
    love.graphics.printf(text, x, y + 8, w, "center")
  end

  -- Short status after 「试试更新」 when nothing is waiting.
  if Updater.status and not Updater.prompt then
    love.graphics.setFont(Fonts.bodyB)
    local text = Updater.status
    local tw = Fonts.bodyB:getWidth(text) + 40
    local x, y, w, h = (T.W - tw) * 0.5, T.topH + 8, tw, 34
    local a = 1
    if Updater.statusAge < 0.4 then a = Updater.statusAge / 0.4 end
    love.graphics.setColor(0.08, 0.16, 0.12, 0.94 * a)
    U.rr("fill", x, y, w, h, 8)
    love.graphics.setColor(0.70, 1.0, 0.75, a)
    U.rr("line", x, y, w, h, 8)
    love.graphics.setColor(0.85, 1.0, 0.88, a)
    love.graphics.printf(text, x, y + 7, w, "center")
  end

  if not Updater.prompt then return end

  love.graphics.setColor(0, 0, 0, 0.55)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)
  local w, h = 520, 260
  local x, y = (T.W - w) * 0.5, (T.H - h) * 0.5 - 10
  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", x + 5, y + 8, w, h, 16)
  love.graphics.setColor(0.10, 0.11, 0.16, 0.98)
  U.rr("fill", x, y, w, h, 16)
  love.graphics.setLineWidth(2.4)
  love.graphics.setColor(T.gold)
  U.rr("line", x + 2, y + 2, w - 4, h - 4, 15)

  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf("发现新版本", x, y + 22, w, "center")

  love.graphics.setFont(Fonts.body)
  love.graphics.setColor(T.cream)
  local pending = Updater.pendingVersion
  local body
  if pending then
    body = "发现新版本 v" .. pending .. "，点击后重启即可。" .. "\n" .. "现在版本 v" .. Version.string .. "。"
  else
    body = "发现新版本，点击后重启即可。" .. "\n" .. "现在版本 v" .. Version.string .. "。"
  end
  love.graphics.printf(body, x + 36, y + 78, w - 72, "center")

  local apply = {x = x + 40, y = y + 170, w = 250, h = 52}
  local later = {x = x + 306, y = y + 170, w = 174, h = 52}
  Updater.hits.apply = apply
  Updater.hits.later = later
  drawButton(apply, "重启并更新", "spin", true)
  drawButton(later, "先  玩", "ok", true)
end

local function wrapLines(font, text, width)
  local lines, acc = {}, ""
  if not text or text == "" then return lines end
  local function flush()
    if acc ~= "" then lines[#lines + 1] = acc acc = "" end
  end
  for _, cp in utf8.codes(text) do
    local ch = utf8.char(cp)
    local trial = acc .. ch
    if font:getWidth(trial) > width and acc ~= "" then
      flush()
      acc = ch
    else
      acc = trial
    end
  end
  flush()
  return lines
end

function UI.drawStatPanel()
  UI.statPanel = nil
  UI.statClose = nil
  local u = Battle.selected
  if not u or UI.codexOpen or Game.classOffer or Game.awakenOffer or Game.mode == "corepick" then return end
  -- Don't cover the victory / defeat card.
  if Game.mode == "victory" or Game.mode == "defeat" then return end

  local w, h = 360, 292
  local x = T.field.x + T.field.w - w - 10
  local y = T.field.y + 8
  local blocks = {
    { title = "刻印", lines = Units.imprintLines(u) },
    { title = "主动技能", lines = Units.activeLines(u) },
    { title = "觉醒", lines = Units.awakenLines(u) },
  }
  local drawn = {}
  love.graphics.setFont(Fonts.tiny)
  local textRows = 0
  for _, block in ipairs(blocks) do
    local rows = { { head = true, text = block.title } }
    for _, line in ipairs(block.lines) do
      local wrapped = wrapLines(Fonts.tiny, line, w - 28)
      if #wrapped == 0 then wrapped = { "" } end
      for _, wl in ipairs(wrapped) do rows[#rows + 1] = { text = wl } end
    end
    drawn[#drawn + 1] = rows
    textRows = textRows + #rows
  end
  h = math.max(h, 176 + textRows * 16 + 16)
  if y + h > T.field.y + T.field.h - 48 then
    h = T.field.y + T.field.h - 48 - y
  end
  UI.statPanel = {x = x, y = y, w = w, h = h}

  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", x + 3, y + 5, w, h, 12)
  love.graphics.setColor(0.09, 0.10, 0.14, 0.97)
  U.rr("fill", x, y, w, h, 12)
  love.graphics.setLineWidth(2)
  love.graphics.setColor(0.78, 0.62, 0.28, 0.95)
  U.rr("line", x + 1, y + 1, w - 2, h - 2, 12)

  -- Close
  local cb = {x = x + w - 70, y = y + 10, w = 56, h = 24}
  UI.statClose = cb
  local mx, my = love.mouse.getPosition()
  local hover = U.hit(mx, my, cb)
  love.graphics.setColor(hover and 0.40 or 0.26, hover and 0.24 or 0.16, hover and 0.16 or 0.12, 1)
  U.rr("fill", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setColor(hover and T.goldLight or {0.70, 0.58, 0.30, 1})
  U.rr("line", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.cream)
  love.graphics.printf("关闭", cb.x, cb.y + 5, cb.w, "center")

  Sprites.drawPortraitUnit(u, x + 14, y + 14, 44)
  love.graphics.setFont(Fonts.heading)
  love.graphics.setColor(T.goldLight)
  love.graphics.print(Units.displayName(u), x + 68, y + 12)
  Sprites.drawStars(x + 80, y + 42, u.star or 1, u.awakenTier or 0)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  local sub = Units.roleText(u)
  if sub and sub ~= "" then
    love.graphics.print(sub, x + 108, y + 36)
  end

  local hp = math.max(0, math.floor((u.hp or 0) + 0.5))
  local maxHp = math.max(1, math.floor((u.maxHp or 1) + 0.5))
  local rows = {
    {"稀有", (require "src.rarity").name[u.rarity or "common"] or "普通"},
    {"等级", Units.levelLabel(u) .. "    " .. Units.starText(u.star)},
    {"生命", hp .. " / " .. maxHp},
    {"攻击", tostring(math.floor((u.atk or 0) + 0.5))},
    {"速度", Units.speedText(u)},
    {"定位", Units.roleKindText(u) .. "    射程 " .. tostring(math.floor((u.range or 0) + 0.5))},
  }
  local ry = y + 64
  for _, row in ipairs(rows) do
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.muted)
    love.graphics.print(row[1], x + 16, ry)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(T.cream)
    love.graphics.print(row[2], x + 64, ry - 1)
    ry = ry + 20
  end

  -- HP bar
  local ratio = hp / maxHp
  love.graphics.setColor(0.08, 0.08, 0.10, 1)
  U.rr("fill", x + 16, ry + 2, w - 32, 8, 3)
  if ratio > 0 then
    local hc = (ratio > 0.45) and {0.32, 0.82, 0.40, 1} or {0.9, 0.28, 0.22, 1}
    if ratio > 0.45 and ratio < 0.7 then hc = {0.92, 0.78, 0.25, 1} end
    love.graphics.setColor(hc)
    U.rr("fill", x + 17, ry + 3, (w - 34) * ratio, 6, 2)
  end
  ry = ry + 18

  local maxY = y + h - 8
  for _, rows in ipairs(drawn) do
    for _, row in ipairs(rows) do
      if ry + 14 > maxY then break end
      if row.head then
        love.graphics.setFont(Fonts.smallB)
        love.graphics.setColor(T.gold)
        love.graphics.print(row.text, x + 16, ry)
        ry = ry + 18
      else
        love.graphics.setFont(Fonts.tiny)
        love.graphics.setColor(T.cream)
        love.graphics.print(row.text, x + 16, ry)
        ry = ry + 16
      end
    end
  end
end

function UI.drawCodex()
  UI.codexClose = nil
  if not UI.codexOpen then return end
  love.graphics.setColor(0, 0, 0, 0.62)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)

  local w, h = 1080, 720
  local x, y = (T.W - w) * 0.5, (T.H - h) * 0.5 - 6
  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", x + 6, y + 8, w, h, 16)
  love.graphics.setColor(0.09, 0.10, 0.15, 0.98)
  U.rr("fill", x, y, w, h, 16)
  love.graphics.setLineWidth(2.4)
  love.graphics.setColor(T.gold)
  U.rr("line", x + 2, y + 2, w - 4, h - 4, 15)

  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf("图  鉴", x, y + 16, w, "center")
  love.graphics.setFont(Fonts.body)
  love.graphics.setColor(T.cream)
  love.graphics.printf("先点被吸收的单位，再点留下的单位，任何兵种都能这样升级。6 / 14 级转职，觉醒 30 / 60 / 90 三选一。", x + 28, y + 52, w - 56, "center")

  local cb = {x = x + w - 96, y = y + 16, w = 72, h = 32}
  UI.codexClose = cb
  local mx, my = love.mouse.getPosition()
  local hover = U.hit(mx, my, cb)
  love.graphics.setColor(hover and 0.40 or 0.26, hover and 0.24 or 0.16, hover and 0.16 or 0.12, 1)
  U.rr("fill", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setColor(hover and T.goldLight or {0.70, 0.58, 0.30, 1})
  U.rr("line", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setFont(Fonts.smallB)
  love.graphics.setColor(T.cream)
  love.graphics.printf("关闭", cb.x, cb.y + 8, cb.w, "center")

  local entries = Units.codexEntries()
  local rowH = 86
  local listY = y + 92
  local listX = x + 24
  local listW = w - 48
  for i, e in ipairs(entries) do
    local ry = listY + (i - 1) * rowH
    love.graphics.setColor(0.07, 0.08, 0.12, 0.95)
    U.rr("fill", listX, ry, listW, rowH - 6, 8)
    love.graphics.setColor(0.45, 0.38, 0.22, 0.7)
    love.graphics.setLineWidth(1)
    U.rr("line", listX, ry, listW, rowH - 6, 8)
    Sprites.drawPortrait(e.sprite, listX + 8, ry + 6, 32)
    local t1a = (e.tier1Sprites and e.tier1Sprites[1]) or e.classSprite
    local t1b = (e.tier1Sprites and e.tier1Sprites[2]) or e.classSprite2
    if t1a and t1a ~= e.sprite then
      Sprites.drawPortrait(t1a, listX + 44, ry + 8, 28)
    end
    if t1b then
      Sprites.drawPortrait(t1b, listX + 76, ry + 8, 28)
    end
    for ti, tid in ipairs(e.tier2Sprites or {}) do
      Sprites.drawPortrait(tid, listX + 8 + (ti - 1) * 26, ry + 42, 22)
    end
    love.graphics.setFont(Fonts.bodyB)
    love.graphics.setColor(T.goldLight)
    love.graphics.print(e.name, listX + 120, ry + 6)
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.muted)
    local role = (e.rarityName or "") .. "  ·  " .. (e.role or "")
    if e.className then
      role = role .. "  到  " .. e.className
    end
    love.graphics.print(role, listX + 180, ry + 9)
    love.graphics.setColor(T.cream)
    love.graphics.printf(e.classPath or "", listX + 120, ry + 28, listW - 138, "left")
    love.graphics.setColor(0.78, 0.86, 0.95, 1)
    love.graphics.printf(e.imprintText or "", listX + 120, ry + 44, listW - 138, "left")
    love.graphics.setColor(T.gold)
    love.graphics.printf(e.awakenPath or "", listX + 120, ry + 60, listW - 138, "left")
  end
end

local function cardBodyScale(spriteId, maxPx)
  local def = Sprites.defs and Sprites.defs[spriteId]
  if not def then return 2 end
  local native = def.drawScale or 4
  local body = math.max(8, (def.footY or 23) - (def.topY or 0))
  if body * native > maxPx then return maxPx / body end
  return native
end

local function drawChoiceCard(card, title, lines, spriteId, hovered, accent, coreId)
  love.graphics.setColor(0, 0, 0, 0.35)
  U.rr("fill", card.x + 3, card.y + 4, card.w, card.h, 12)
  love.graphics.setColor(hovered and 0.16 or 0.10, hovered and 0.14 or 0.11, hovered and 0.10 or 0.16, 0.98)
  U.rr("fill", card.x, card.y, card.w, card.h, 12)
  love.graphics.setLineWidth(hovered and 3 or 2)
  love.graphics.setColor(accent or T.gold)
  U.rr("line", card.x + 1, card.y + 1, card.w - 2, card.h - 2, 12)

  local well = { x = card.x + 18, y = card.y + 16, w = card.w - 36, h = 132 }
  love.graphics.setColor(0.05, 0.06, 0.09, 1)
  U.rr("fill", well.x, well.y, well.w, well.h, 8)
  love.graphics.setLineWidth(1)
  love.graphics.setColor(0.45, 0.38, 0.22, 0.85)
  U.rr("line", well.x + 0.5, well.y + 0.5, well.w - 1, well.h - 1, 8)
  if coreId then
    local size = 72
    Sprites.drawCoreIcon(coreId, well.x + (well.w - size) * 0.5, well.y + (well.h - size) * 0.5, size)
  elseif spriteId then
    Sprites.drawEntity({
      sprite = spriteId,
      anim = "idle",
      animT = Game.time or 0,
      facing = "E",
    }, well.x + well.w * 0.5, well.y + well.h - 8, {
      scale = cardBodyScale(spriteId, 112),
      noShadow = false,
    })
  end

  love.graphics.setFont(Fonts.heading)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf(title or "", card.x + 12, well.y + well.h + 8, card.w - 24, "center")
  love.graphics.setFont(Fonts.small)
  love.graphics.setColor(T.cream)
  local y = well.y + well.h + 36
  for _, line in ipairs(lines or {}) do
    local wrapped = wrapLines(Fonts.small, line, card.w - 28)
    for _, wl in ipairs(wrapped) do
      if y > card.y + card.h - 18 then break end
      love.graphics.printf(wl, card.x + 14, y, card.w - 28, "center")
      y = y + 18
    end
  end
end

function UI.drawClassOffer()
  UI.classHits = {}
  UI.classClose = nil
  local offer = Game.classOffer
  if not offer or not offer.unit or not offer.options or #offer.options == 0 then return end
  love.graphics.setColor(0, 0, 0, 0.62)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)
  local n = #offer.options
  local cardW = (n >= 3) and 300 or 430
  local cardH = 340
  local gap = 18
  local total = n * cardW + (n - 1) * gap
  local x0 = (T.W - total) * 0.5
  local y0 = 150
  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  local title = (offer.tier == 2) and "选择二次转职" or "选择转职"
  love.graphics.printf(title, 0, 78, T.W, "center")
  love.graphics.setFont(Fonts.body)
  love.graphics.setColor(T.cream)
  local who = Units.displayName(offer.unit) .. "  " .. Units.levelLabel(offer.unit) .. "    按 1 或 2 选择"
  love.graphics.printf(who, 80, 116, T.W - 160, "center")
  local mx, my = love.mouse.getPosition()
  for i, c in ipairs(offer.options) do
    local card = { x = x0 + (i - 1) * (cardW + gap), y = y0, w = cardW, h = cardH, index = i, id = c.id }
    local hover = U.hit(mx, my, card)
    local lines = { c.role or "", c.hint or "" }
    drawChoiceCard(card, c.name, lines, c.sprite or c.id, hover, hover and T.goldLight or T.gold)
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.muted)
    love.graphics.printf("按 " .. i, card.x, card.y + card.h - 22, card.w, "center")
    UI.classHits[#UI.classHits + 1] = card
  end
  local cb = { x = T.W * 0.5 - 46, y = y0 + cardH + 16, w = 92, h = 32 }
  UI.classClose = cb
  local hover = U.hit(mx, my, cb)
  love.graphics.setColor(hover and 0.40 or 0.22, hover and 0.24 or 0.16, hover and 0.16 or 0.12, 1)
  U.rr("fill", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setColor(hover and T.goldLight or T.gold)
  U.rr("line", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setFont(Fonts.smallB)
  love.graphics.setColor(T.cream)
  love.graphics.printf("关闭", cb.x, cb.y + 8, cb.w, "center")
end

function UI.drawAwakenOffer()
  UI.awakenHits = {}
  local offer = Game.awakenOffer
  if not offer or not offer.unit or not offer.options or #offer.options == 0 then return end
  love.graphics.setColor(0, 0, 0, 0.62)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)
  local n = #offer.options
  local cardW = 340
  local cardH = 280
  local gap = 18
  local total = n * cardW + (n - 1) * gap
  local x0 = (T.W - total) * 0.5
  local y0 = 168
  local tierName = ({ "第一次觉醒", "第二次觉醒", "第三次觉醒" })[offer.tier or 1] or "觉醒"
  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf("选择" .. tierName, 0, 78, T.W, "center")
  love.graphics.setFont(Fonts.body)
  love.graphics.setColor(T.cream)
  local who = Units.displayName(offer.unit) .. "  " .. Units.levelLabel(offer.unit)
    .. "    从三个技能里选 1 个，按 1 / 2 / 3"
  love.graphics.printf(who, 60, 122, T.W - 120, "center")
  local mx, my = love.mouse.getPosition()
  for i, c in ipairs(offer.options) do
    local card = { x = x0 + (i - 1) * (cardW + gap), y = y0, w = cardW, h = cardH, index = i, id = c.id }
    local hover = U.hit(mx, my, card)
    local boon = require("src.imprints").boons[c.id]
    local title = (boon and boon.name) or c.id
    drawChoiceCard(card, title, { c.text or "" }, offer.unit.sprite or offer.unit.symbol, hover, hover and T.goldLight or T.gold)
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(T.muted)
    love.graphics.printf("按 " .. i .. "  ·  占第 " .. tostring(offer.tier or 1) .. " 阶", card.x, card.y + card.h - 22, card.w, "center")
    UI.awakenHits[#UI.awakenHits + 1] = card
  end
  local cb = { x = T.W * 0.5 - 46, y = y0 + cardH + 14, w = 92, h = 32 }
  UI.classClose = cb
  local hover = U.hit(mx, my, cb)
  love.graphics.setColor(hover and 0.40 or 0.22, hover and 0.24 or 0.16, hover and 0.16 or 0.12, 1)
  U.rr("fill", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setColor(hover and T.goldLight or T.gold)
  U.rr("line", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setFont(Fonts.smallB)
  love.graphics.setColor(T.cream)
  love.graphics.printf("关闭", cb.x, cb.y + 8, cb.w, "center")
end

function UI.drawCoreOffer()
  UI.coreHits = {}
  if Game.mode ~= "corepick" or not Game.coreOffer then return end
  love.graphics.setColor(0, 0, 0, 0.66)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)
  local n = #Game.coreOffer
  local cardW = 340
  local cardH = 280
  local gap = 18
  local total = n * cardW + (n - 1) * gap
  local x0 = (T.W - total) * 0.5
  local y0 = 200
  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf("选择核心", 0, 96, T.W, "center")
  love.graphics.setFont(Fonts.body)
  love.graphics.setColor(T.cream)
  local sub = Stage.title(math.max(1, (Game.wave or 1) - 1)) .. " 已结束。选一个核心，它会改变转盘或金币。"
  love.graphics.printf(sub, 60, 140, T.W - 120, "center")
  local mx, my = love.mouse.getPosition()
  for i, id in ipairs(Game.coreOffer) do
    local def = Game.coreDef(id) or { name = id, desc = "" }
    local card = { x = x0 + (i - 1) * (cardW + gap), y = y0, w = cardW, h = cardH, id = id }
    local hover = U.hit(mx, my, card)
    drawChoiceCard(card, def.name, { def.desc or "" }, nil, hover, hover and T.goldLight or {0.72, 0.55, 0.95, 1}, id)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(T.goldLight)
    love.graphics.print(tostring(i), card.x + 26, card.y + 22)
    UI.coreHits[#UI.coreHits + 1] = card
  end
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  love.graphics.printf("按 1 或 2 或 3", 0, y0 + cardH + 16, T.W, "center")
end

function UI.drawCoreDetail()
  UI.coreDetail = nil
  UI.coreDetailClose = nil
  if not UI.coreDetailOpen then return end
  if UI.codexOpen or Game.classOffer or Game.awakenOffer or Game.mode == "corepick" then
    UI.coreDetailOpen = false
    return
  end

  local owned = {}
  for _, id in ipairs(Game.CORE_ORDER) do
    if Game.cores[id] then owned[id] = true end
  end
  local list = Game.CORE_ORDER

  love.graphics.setColor(0, 0, 0, 0.62)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)

  local cols = 3
  local rows = math.max(1, math.ceil(#list / cols))
  local cellW, cellH = 420, 78
  local w = cols * cellW + 36
  local h = 96 + rows * cellH
  if h > T.H - 24 then h = T.H - 24 end
  local x = math.floor((T.W - w) * 0.5)
  local y = math.floor((T.H - h) * 0.5)
  UI.coreDetail = { x = x, y = y, w = w, h = h }

  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", x + 5, y + 6, w, h, 14)
  love.graphics.setColor(0.09, 0.10, 0.15, 0.98)
  U.rr("fill", x, y, w, h, 14)
  love.graphics.setLineWidth(2)
  love.graphics.setColor(T.gold)
  U.rr("line", x + 2, y + 2, w - 4, h - 4, 12)

  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf("核心", x, y + 16, w, "center")

  local cb = { x = x + w - 88, y = y + 16, w = 68, h = 30 }
  UI.coreDetailClose = cb
  local mx, my = love.mouse.getPosition()
  local hover = U.hit(mx, my, cb)
  love.graphics.setColor(hover and 0.40 or 0.22, hover and 0.24 or 0.16, hover and 0.16 or 0.12, 1)
  U.rr("fill", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setColor(hover and T.goldLight or T.gold)
  U.rr("line", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setFont(Fonts.smallB)
  love.graphics.setColor(T.cream)
  love.graphics.printf("关闭", cb.x, cb.y + 7, cb.w, "center")

  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(T.muted)
  local hint = "每关打完第 3、第 6、第 9 波，从三个里选一个。点空白处或「关闭」收起。"
  if not next(owned) then
    hint = "尚未获得核心。" .. hint
  end
  love.graphics.printf(hint, x + 24, y + 58, w - 120, "left")

  for i, id in ipairs(list) do
    local def = Game.coreDef(id) or { name = id, desc = "" }
    local col = (i - 1) % cols
    local row = math.floor((i - 1) / cols)
    local cx = x + 16 + col * cellW
    local cy = y + 84 + row * cellH
    if cy + cellH > y + h - 8 then break end
    local have = owned[id]
    love.graphics.setColor(have and {0.16, 0.12, 0.05, 1} or {0.06, 0.07, 0.10, 1})
    U.rr("fill", cx, cy, cellW - 12, cellH - 8, 8)
    Sprites.drawCoreIcon(id, cx + 8, cy + 12, 32)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(have and T.goldLight or T.muted)
    love.graphics.print((def.name or id) .. (have and "" or "  未获得"), cx + 48, cy + 8)
    love.graphics.setFont(Fonts.tiny)
    love.graphics.setColor(have and T.cream or T.dim)
    local wrapped = wrapLines(Fonts.tiny, def.desc or "", cellW - 72)
    local ty = cy + 28
    for _, line in ipairs(wrapped) do
      if ty > cy + cellH - 16 then break end
      love.graphics.print(line, cx + 48, ty)
      ty = ty + 14
    end
  end
end

function UI.blocksArmyDrag()
  return UI.codexOpen or UI.coreDetailOpen or Game.mergeOffer
    or Game.classOffer or Game.awakenOffer or Game.mode == "corepick"
end

function UI.beginDrag(x, y)
  if not Game.armyEditable() or UI.blocksArmyDrag() then return false end
  local u = Battle.unitAtPoint(x, y, 34)
  if not u or not Game.isOnField(u) then return false end
  UI.drag = {
    unit = u,
    sx = x, sy = y,
    x = x, y = y,
    moved = false,
    wasSelected = Battle.selected == u,
  }
  Battle.select(u)
  return true
end

function UI.pointerMove(x, y)
  if not UI.drag then return end
  UI.drag.x, UI.drag.y = x, y
  local dx, dy = x - UI.drag.sx, y - UI.drag.sy
  if dx * dx + dy * dy > 36 then UI.drag.moved = true end
end

function UI.endDrag(x, y)
  local drag = UI.drag
  UI.drag = nil
  if not drag or not drag.unit then return nil end
  local u = drag.unit
  if not Game.armyEditable() or UI.blocksArmyDrag() then return nil end
  local dx, dy = x - drag.sx, y - drag.sy
  if not drag.moved and (dx * dx + dy * dy) < 64 then
    if drag.wasSelected then Battle.clearSelect() end
    return nil
  end
  local other = Battle.unitAtPoint(x, y, 34)
  if other and other ~= u and Game.isOnField(other) then
    Game.openMergeOffer(u, other)
    return "merge"
  end
  if Battle.inDeploy(x, y) then
    Battle.moveUnit(u, x, y)
  end
  return nil
end

function UI.drawDragGhost()
  local drag = UI.drag
  if not drag or not drag.moved or not drag.unit then return end
  Sprites.drawEntity(drag.unit, drag.x, drag.y, { alpha = 0.72, noShadow = true })
end

function UI.drawMergeOffer()
  UI.mergeHits = {}
  UI.mergeCancel = nil
  UI.mergePanel = nil
  local offer = Game.mergeOffer
  if not offer or not offer.keep or not offer.consumed then return end
  local a, b = offer.consumed, offer.keep
  love.graphics.setColor(0, 0, 0, 0.62)
  love.graphics.rectangle("fill", 0, 0, T.W, T.H)
  local w, h = 920, 460
  local x = math.floor((T.W - w) * 0.5)
  local y = math.floor((T.H - h) * 0.5)
  UI.mergePanel = { x = x, y = y, w = w, h = h }
  love.graphics.setColor(0, 0, 0, 0.4)
  U.rr("fill", x + 6, y + 8, w, h, 16)
  love.graphics.setColor(0.09, 0.10, 0.15, 0.98)
  U.rr("fill", x, y, w, h, 16)
  love.graphics.setLineWidth(2.2)
  love.graphics.setColor(T.gold)
  U.rr("line", x + 2, y + 2, w - 4, h - 4, 14)
  love.graphics.setFont(Fonts.plaque)
  love.graphics.setColor(T.goldLight)
  love.graphics.printf("选择合成", x, y + 16, w, "center")
  love.graphics.setFont(Fonts.body)
  love.graphics.setColor(T.cream)
  local who = "拖过来的「" .. Units.displayName(a) .. "」会被吸收。「"
    .. Units.displayName(b) .. "」留下，保留兵种、转职和造型。"
  love.graphics.printf(who, x + 40, y + 58, w - 80, "center")

  local function bust(unit, px, py)
    Sprites.drawPortraitUnit(unit, px, py, 48)
    love.graphics.setFont(Fonts.smallB)
    love.graphics.setColor(T.goldLight)
    love.graphics.printf(Units.displayName(unit) .. "  " .. Units.levelLabel(unit), px - 20, py + 52, 88, "center")
  end
  bust(a, x + 70, y + 100)
  love.graphics.setFont(Fonts.bodyB)
  love.graphics.setColor(T.muted)
  love.graphics.print("被吸收", x + 130, y + 112)
  bust(b, x + w - 150, y + 100)
  love.graphics.setFont(Fonts.bodyB)
  love.graphics.setColor(T.goldLight)
  love.graphics.print("留下", x + w - 230, y + 112)

  local mx, my = love.mouse.getPosition()
  local cards = {
    {
      id = "skill",
      title = "技能合并",
      lines = {
        "把被吸收者的刻印交给留下的人。",
        "不加对方的全部等级。",
        "相同刻印升级，最高 5 级。栏里已有别的刻印时，折算为 1 级。",
      },
    },
    {
      id = "level",
      title = "等级升级",
      lines = {
        "留下的人加上被吸收者的全部等级。",
        "这次不加新刻印。",
        "升到 6、14 级会选转职，30、60、90 级会选觉醒。",
      },
    },
  }
  local cardW, cardH = 400, 168
  local gap = 24
  local x0 = x + (w - (cardW * 2 + gap)) * 0.5
  local y0 = y + 190
  for i, card in ipairs(cards) do
    local r = { x = x0 + (i - 1) * (cardW + gap), y = y0, w = cardW, h = cardH, id = card.id }
    local hover = U.hit(mx, my, r)
    love.graphics.setColor(hover and 0.16 or 0.08, hover and 0.14 or 0.09, hover and 0.10 or 0.13, 1)
    U.rr("fill", r.x, r.y, r.w, r.h, 10)
    love.graphics.setLineWidth(hover and 3 or 2)
    love.graphics.setColor(hover and T.goldLight or T.gold)
    U.rr("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 10)
    love.graphics.setFont(Fonts.heading)
    love.graphics.setColor(T.goldLight)
    love.graphics.printf(card.title, r.x + 16, r.y + 14, r.w - 32, "center")
    love.graphics.setFont(Fonts.small)
    love.graphics.setColor(T.cream)
    local ty = r.y + 52
    for _, line in ipairs(card.lines) do
      love.graphics.printf(line, r.x + 18, ty, r.w - 36, "center")
      ty = ty + 32
    end
    UI.mergeHits[#UI.mergeHits + 1] = r
  end
  local cb = { x = x + w * 0.5 - 50, y = y + h - 52, w = 100, h = 32 }
  UI.mergeCancel = cb
  local hover = U.hit(mx, my, cb)
  love.graphics.setColor(hover and 0.40 or 0.22, hover and 0.24 or 0.16, hover and 0.16 or 0.12, 1)
  U.rr("fill", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setColor(hover and T.goldLight or T.gold)
  U.rr("line", cb.x, cb.y, cb.w, cb.h, 6)
  love.graphics.setFont(Fonts.smallB)
  love.graphics.setColor(T.cream)
  love.graphics.printf("取消", cb.x, cb.y + 8, cb.w, "center")
end

function UI.drawRateTip()
  local book = Reels.book
  if not book then return end
  local mx, my = Scale.toLogical(love.mouse.getPosition())
  local over = UI.forceRateBook or (mx >= book.x and my >= book.y and mx <= book.x + book.w and my <= book.y + book.h)
  if not over then return end
  local lines = Rarity.rateLines(Game.cores)
  local w, h = 168, 28 + #lines * 22
  local x = book.x + book.w + 8
  local y = book.y
  if x + w > T.W - 8 then x = book.x - w - 8 end
  love.graphics.setColor(0.08, 0.06, 0.04, 0.96)
  love.graphics.rectangle("fill", x, y, w, h)
  love.graphics.setColor(1, 0.82, 0.28, 1)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", x, y, w, h)
  love.graphics.setFont(Fonts.tiny)
  love.graphics.setColor(1, 0.9, 0.55, 1)
  love.graphics.print("抽奖比率", x + 10, y + 6)
  love.graphics.setFont(Fonts.smallB)
  local ty = y + 24
  for _, line in ipairs(lines) do
    love.graphics.setColor(0.96, 0.93, 0.84, 1)
    love.graphics.print(line, x + 12, ty)
    ty = ty + 22
  end
end

function UI.draw()
  UI.drawBackground()
  UI.drawTopBar()
  Reels.draw()
  UI.drawButtons()
  Battle.drawField()
  UI.drawDragGhost()
  UI.drawBench()
  UI.drawStatPanel()
  UI.drawFloaters()
  UI.drawBanners()
  UI.drawOverlay()
  UI.drawClassOffer()
  UI.drawAwakenOffer()
  UI.drawCoreOffer()
  UI.drawMergeOffer()
  UI.drawCodex()
  UI.drawCoreDetail()
  UI.drawUpdate()
  UI.drawRateTip()
end

function UI.cursor()
  if not (love.mouse and love.mouse.getSystemCursor and love.mouse.setCursor) then
    return
  end
  pcall(function()
    if UI.hover then
      love.mouse.setCursor(love.mouse.getSystemCursor("hand"))
    else
      love.mouse.setCursor()
    end
  end)
end

function UI.clickUpdate(x, y)
  if Updater.prompt then
    if Updater.hits.apply and U.hit(x, y, Updater.hits.apply) then
      Audio.play("click")
      Updater.requestRestart()
      return "update-restart"
    end
    if Updater.hits.later and U.hit(x, y, Updater.hits.later) then
      Audio.play("click")
      Updater.prompt = false
      Updater.banner = true
      return "update-later"
    end
    -- Swallow other clicks while the dialog is open.
    return "consume"
  end
  if Updater.hits.banner and U.hit(x, y, Updater.hits.banner) then
    Audio.play("click")
    Updater.prompt = true
    return "update-open"
  end
  if Updater.hits.check and U.hit(x, y, Updater.hits.check) then
    Audio.play("click")
    Updater.checkNow()
    return "update-check"
  end
  return nil
end

function UI.click(x, y)
  local upd = UI.clickUpdate(x, y)
  if upd then return upd end

  if UI.codexOpen or Game.classOffer or Game.awakenOffer or Game.mode == "corepick" then
    UI.coreDetailOpen = false
  end
  if UI.coreDetailOpen then
    if UI.coreDetailClose and U.hit(x, y, UI.coreDetailClose) then
      Audio.play("click")
      UI.coreDetailOpen = false
      return "consume"
    end
    if UI.coreBar and U.hit(x, y, UI.coreBar) then
      Audio.play("click")
      UI.coreDetailOpen = false
      return "consume"
    end
    if not (UI.coreDetail and U.hit(x, y, UI.coreDetail)) then
      Audio.play("click")
      UI.coreDetailOpen = false
    end
    return "consume"
  end

  if UI.codexOpen then
    if UI.codexClose and U.hit(x, y, UI.codexClose) then
      Audio.play("click")
      UI.codexOpen = false
    end
    -- Swallow other clicks while the 图鉴 is open.
    return "consume"
  end
  if UI.codexBtn and U.hit(x, y, UI.codexBtn) then
    Audio.play("click")
    UI.codexOpen = true
    return "consume"
  end

  if Game.mode == "corepick" then
    for _, h in ipairs(UI.coreHits) do
      if U.hit(x, y, h) then
        Audio.play("click")
        Game.pickCore(h.id)
        return "consume"
      end
    end
    return "consume"
  end

  if Game.mergeOffer then
    if UI.mergeCancel and U.hit(x, y, UI.mergeCancel) then
      Audio.play("click")
      Game.closeMergeOffer()
      return "consume"
    end
    for _, h in ipairs(UI.mergeHits) do
      if U.hit(x, y, h) then
        Audio.play("click")
        Game.confirmMerge(h.id)
        return "consume"
      end
    end
    if not (UI.mergePanel and U.hit(x, y, UI.mergePanel)) then
      Audio.play("click")
      Game.closeMergeOffer()
    end
    return "consume"
  end

  if Game.classOffer then
    if UI.classClose and U.hit(x, y, UI.classClose) then
      Audio.play("click")
      Game.closeClassOffer()
      return "consume"
    end
    for _, h in ipairs(UI.classHits) do
      if U.hit(x, y, h) then
        Audio.play("click")
        local unit = Game.classOffer.unit
        Game.tryClassChange(unit, h.id)
        return "consume"
      end
    end
    return "consume"
  end
  if Game.awakenOffer then
    if UI.classClose and U.hit(x, y, UI.classClose) then
      Audio.play("click")
      Game.closeAwakenOffer()
      return "consume"
    end
    for _, h in ipairs(UI.awakenHits) do
      if U.hit(x, y, h) then
        Audio.play("click")
        Game.pickAwaken(Game.awakenOffer.unit, h.id)
        return "consume"
      end
    end
    return "consume"
  end
  if UI.coreBar and U.hit(x, y, UI.coreBar)
      and Game.mode ~= "corepick" and not Game.classOffer and not Game.awakenOffer and not UI.codexOpen then
    Audio.play("click")
    UI.coreDetailOpen = true
    return "consume"
  end

  if UI.statClose and U.hit(x, y, UI.statClose) then
    Audio.play("click")
    Battle.clearSelect()
    return "consume"
  end
  if UI.statPanel and U.hit(x, y, UI.statPanel) then
    -- Clicking the panel itself should not place or deselect.
    return "consume"
  end

  if Game.mode == "defeat" then
    if U.hit(x, y, T.restartBtn) then
      Audio.play("click")
      return "restart"
    end
    return "consume"
  end
  if Game.mode == "victory" then
    if U.hit(x, y, T.nextBtn) then
      Audio.play("click")
      return "wave"
    end
    return "consume"
  end
  if Game.mode == "battle" then
    return "consume"
  end
  local reelHit = Reels.hitAt(x, y)
  if reelHit and Game.mode == "recruit" and Game.phase ~= "spinning" then
    if reelHit.kind == "nudge" then
      Game.nudge(reelHit.col, reelHit.dir)
      return "consume"
    elseif reelHit.kind == "lock" then
      Game.toggleLock(reelHit.col)
      return "consume"
    end
  end
  if Game.phase == "celebrating" then
    Game.endCelebrate()
    return "consume"
  end
  if Game.phase == "spinning" then return nil end
  if Game.mode ~= "recruit" then return nil end

  if U.hit(x, y, T.spinBtn) then
    Audio.play("click")
    return "spin"
  end
  if U.hit(x, y, T.fightBtn) then
    Audio.play("click")
    return "fight"
  end

  for _, act in ipairs(UI.actionHits) do
    if U.hit(x, y, act) then
      if act.id == "class" and Battle.selected then
        Game.openClassOffer(Battle.selected)
        Audio.play("click")
      elseif act.id == "second" and Battle.selected then
        Game.openClassOffer(Battle.selected)
        Audio.play("click")
      elseif act.id == "awaken" and Battle.selected then
        Game.tryAwaken(Battle.selected)
      end
      return "consume"
    end
  end

  if Battle.inDeploy(x, y) and not Battle.unitAtPoint(x, y, 34) then
    if Battle.selected then Battle.clearSelect() end
    return "consume"
  end

  -- Click empty space deselects.
  if Battle.selected then
    Battle.clearSelect()
    return "consume"
  end
  return nil
end

return UI
