local Fonts   = require "src.fonts"
local Audio   = require "src.audio"
local Game    = require "src.game"
local Reels   = require "src.reels"
local UI      = require "src.ui"
local Demo    = require "src.demo"
local T       = require "src.theme"
local Sprites = require "src.sprites"
local Updater = require "src.updater"
local Scale   = require "src.scale"

local scene = nil
local shakeX, shakeY = 0, 0

function love.errorhandler(msg)
  local trace = debug.traceback(tostring(msg), 2)
  print(trace)
  if io and io.stdout and io.stdout.flush then pcall(function() io.stdout:flush() end) end
  pcall(function()
    local f = io.open("/workspace/slot-prototype/screenshots/error.log", "w")
    if f then
      f:write(trace)
      f:write("\n")
      f:close()
    end
  end)
  -- Also try the save directory.
  pcall(function() love.filesystem.write("error.log", trace) end)
  return function()
    return 1
  end
end

local function argv()
  -- love 11: arg[1] is usually the source path; flags follow.
  return arg or {}
end

function love.load(args)
  if io and io.stdout and io.stdout.setvbuf then
    pcall(function() io.stdout:setvbuf("no") end)
  end
  love.graphics.setDefaultFilter("nearest", "nearest")
  do
    local seed = 1
    if os and os.time then
      local ok, v = pcall(os.time)
      if ok and type(v) == "number" then seed = v end
    elseif love.timer then
      seed = math.floor((love.timer.getTime() or 1) * 100000)
    end
    love.math.setRandomSeed(seed)
  end
  if love.keyboard and love.keyboard.setKeyRepeat then
    love.keyboard.setKeyRepeat(false)
  end

  Fonts.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  Sprites.load()
  Audio.load()
  Game.reset()
  Reels.reset()
  UI.load()
  Updater.load(args or argv())

  scene = love.graphics.newCanvas(T.W, T.H)
  scene:setFilter("nearest", "nearest")

  Scale.install()
  local argvNow = args or argv()
  if Demo.detect(argvNow) then
    -- Screenshots and selftest keep a 1400x800 window, except the
    -- dedicated fullscreen capture pass.
    if (not Demo.fullscreenShot) and Scale.fullscreen then
      Scale.setFullscreen(false)
    elseif Demo.fullscreenShot and not Scale.fullscreen then
      Scale.setFullscreen(true)
    else
      Scale.refresh()
    end
    Demo.start()
  else
    if Scale.shouldStartFullscreen(argvNow) and not Scale.fullscreen then
      Scale.setFullscreen(true)
    else
      Scale.refresh()
    end
  end
end

local function trySpin(opts)
  if Reels.isSpinning() then return end
  if Game.phase == "celebrating" then
    Game.endCelebrate()
  end
  local ok, result = Game.beginSpin(opts)
  if ok then
    Reels.start(result)
  end
end

function love.update(dt)
  if dt > 0.05 then dt = 0.05 end
  Game.update(dt)
  Reels.update(dt)
  if Reels.justFinished then
    Game.resolveSpin()
  end
  UI.update(dt)
  Updater.update(dt)
  Demo.update(dt)

  if Game.shake > 0 then
    shakeX = (love.math.random() * 2 - 1) * Game.shake
    shakeY = (love.math.random() * 2 - 1) * Game.shake
  else
    shakeX, shakeY = 0, 0
  end
end

function love.draw()
  love.graphics.setCanvas({scene, stencil = true})
  love.graphics.clear(T.bg[1], T.bg[2], T.bg[3], 1)
  UI.draw()
  love.graphics.setCanvas()

  love.graphics.origin()
  love.graphics.setColor(0, 0, 0, 1)
  love.graphics.rectangle("fill", 0, 0, Scale.ww, Scale.hh)
  love.graphics.setColor(1, 1, 1, 1)
  local s, ox, oy = Scale.s, Scale.ox, Scale.oy
  love.graphics.draw(scene, ox + shakeX * s, oy + shakeY * s, 0, s, s)
  Demo.onFrame(scene)
  Demo.onWindowFrame()
end

function love.resize()
  Scale.refresh()
end

function love.keypressed(key)
  if key == "f11" then
    Scale.toggle()
    return
  end
  local alt = love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt")
  if (key == "return" or key == "kpenter") and alt then
    Scale.toggle()
    return
  end
  if key == "escape" and not Demo.enabled then
    if Game.classOffer then
      Game.closeClassOffer()
      return
    end
    if Game.awakenOffer then
      Game.closeAwakenOffer()
      return
    end
    love.event.quit()
    return
  end
  if Game.awakenOffer and (key == "1" or key == "2" or key == "3") then
    local offer = Game.awakenOffer
    local c = offer.options and offer.options[tonumber(key)]
    if c then Game.pickAwaken(offer.unit, c.id) end
    return
  end
  if Game.classOffer and (key == "1" or key == "2" or key == "3") then
    local offer = Game.classOffer
    local c = offer.options and offer.options[tonumber(key)]
    if c then Game.tryClassChange(offer.unit, c.id) end
    return
  end
  if Game.mode == "corepick" and (key == "1" or key == "2" or key == "3") then
    local id = Game.coreOffer and Game.coreOffer[tonumber(key)]
    if id then Game.pickCore(id) end
    return
  end
  if PlayKeys.press(key) then return end
end

-- Game keys. Upward nudge is A / S / D, and only when 双向拨轮 is owned,
-- so E / F / W / N / Return / Space keep their old jobs.
PlayKeys = PlayKeys or {}

function PlayKeys.press(key)
  if key == "space" then
    trySpin()
    return "spin"
  end
  local nudgeCol = tonumber(key)
  if nudgeCol and nudgeCol >= 1 and nudgeCol <= 3 and Game.mode == "recruit" then
    Game.nudge(nudgeCol, 1)
    return "nudge-down"
  end
  local upCol = ({ a = 1, s = 2, d = 3 })[key]
  if upCol and Game.mode == "recruit" and Game.cores and Game.cores.bothway then
    Game.nudge(upCol, -1)
    return "nudge-up"
  end
  if key == "return" or key == "f" or key == "e" then
    if Game.mode == "victory" then
      Game.nextWave()
    elseif Game.mode == "defeat" then
      Game.restartRun()
    else
      Game.startFight()
    end
    return "fight"
  end
  if (key == "n" or key == "w") and not Demo.enabled then
    Game.nextWave()
    return "wave"
  end
  if key == "r" and not Demo.enabled then
    if Game.mode == "defeat" then
      Game.restartRun()
      return "restart"
    end
  end
  return nil
end

function love.mousepressed(x, y, button)
  if button ~= 1 then return end
  -- Convert from window pixels into the 1400x800 layout. Shake is only
  -- visual (canvas offset), so hit-testing uses un-shaken logical coords.
  x, y = Scale.toLogical(x, y)
  if UI.beginDrag(x, y) then
    UI.dragging = true
    return
  end
  UI.dragging = false
  local act = UI.click(x, y)
  if act == "spin" then
    trySpin()
  elseif act == "fight" then
    Game.startFight()
  elseif act == "wave" then
    Game.nextWave()
  elseif act == "restart" then
    Game.restartRun()
  end
end

function love.mousereleased(x, y, button)
  if button ~= 1 then return end
  if not UI.dragging then return end
  UI.dragging = false
  x, y = Scale.toLogical(x, y)
  UI.endDrag(x, y)
end

function love.mousemoved(x, y)
  if UI.dragging and x and y then
    x, y = Scale.toLogical(x, y)
    UI.pointerMove(x, y)
  end
  UI.cursor()
end
