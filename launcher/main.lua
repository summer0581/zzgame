-- Fused into Slot.exe. Applies a dropped update, then mounts adjacent slot.love
-- and hands control to the game. When started with --wait-pid <n>, waits for
-- that process to exit first so slot.love is no longer locked, then continues
-- in this same process (one game window).

local bootError = nil
local payloadRoot = nil  -- FileData kept alive so the root mount stays valid
local payloadPrefixed = nil

local function setError(msg)
  bootError = msg
end

local function exists(path)
  local f = io.open(path, "rb")
  if f then f:close() return true end
  return false
end

local function boot(args)
  local Updater = require "bootutil"
  args = args or {}
  local waitPid = Updater.parseWaitPid(args)
  if waitPid then
    print("[launcher] waiting for pid " .. tostring(waitPid))
    local ok, reason = Updater.waitForPid(waitPid)
    print("[launcher] wait " .. tostring(reason) .. (ok and "" or " (continuing anyway)"))
    -- Open the real game window only after the old process is gone, so we
    -- never leave two fullscreen windows up during the swap.
    local wOk, wReason = Updater.openGameWindow(args)
    print("[launcher] window " .. tostring(wReason or wOk))
  end
  Updater.load(args)

  local dir = Updater.installDir
  if dir then
    local applied, reason = Updater.applyPending(dir)
    if applied then
      print("[launcher] applied pending update")
    elseif reason and reason ~= "none" then
      print("[launcher] pending not applied: " .. tostring(reason))
    end
  end

  local gamePath
  if dir then
    gamePath = Updater.join(dir, "slot.love")
  end
  if (not gamePath or not Updater.exists(gamePath)) and love.filesystem.getSourceBaseDirectory then
    local base = love.filesystem.getSourceBaseDirectory()
    if base then
      local fallback = Updater.join(base, "slot.love")
      if Updater.exists(fallback) or exists(fallback) then
        gamePath = fallback
      end
    end
  end

  if not gamePath or not (Updater.exists(gamePath) or exists(gamePath)) then
    setError("没有 slot.love。\n请把它放到和 Slot.exe 同一个文件夹里。")
    return false
  end

  local bytes = Updater.readBytes(gamePath)
  if not bytes or #bytes < 4 then
    setError("无法打开 slot.love 文件。")
    return false
  end

  -- Two FileData objects are required: a single FileData can only be mounted
  -- at one point. Root mount exposes assets as the game expects them;
  -- the __game prefix lets us load the game's main.lua (not this launcher's).
  local fdRoot, errRoot = love.filesystem.newFileData(bytes, "slot.love")
  local fdGame, errGame = love.filesystem.newFileData(bytes, "slot-game.love")
  if not fdRoot or not fdGame then
    setError("无法加载 slot.love 文件。\n" .. tostring(errRoot or errGame or "未知"))
    return false
  end
  payloadRoot = fdRoot
  payloadPrefixed = fdGame

  local ok, err = love.filesystem.mount(fdRoot, "", false)
  if not ok then
    setError("无法加载 slot.love 文件。\n" .. tostring(err or "未知"))
    return false
  end
  ok, err = love.filesystem.mount(fdGame, "__game", false)
  if not ok then
    setError("无法加载 slot.love 文件。\n" .. tostring(err or "未知"))
    return false
  end

  local chunk, loadErr = love.filesystem.load("__game/main.lua")
  if not chunk then
    setError("无法载入入口。\n" .. tostring(loadErr or ""))
    return false
  end

  local saved = {
    load = love.load,
    update = love.update,
    draw = love.draw,
    keypressed = love.keypressed,
    mousepressed = love.mousepressed,
    mousemoved = love.mousemoved,
  }
  chunk()
  if love.load == saved.load then
    setError("未能载入程序入口。")
    return false
  end
  local okLoad, loadRunErr = pcall(love.load, args or {})
  if not okLoad then
    love.load = saved.load
    love.update = saved.update
    love.draw = saved.draw
    love.keypressed = saved.keypressed
    love.mousepressed = saved.mousepressed
    love.mousemoved = saved.mousemoved
    setError("启动失败：\n" .. tostring(loadRunErr))
    return false
  end
  return true
end

function love.load(args)
  if io and io.stdout and io.stdout.setvbuf then
    pcall(function() io.stdout:setvbuf("no") end)
  end
  local ok, err = pcall(boot, args)
  if not ok then
    setError("启动失败：\n" .. tostring(err))
  end
end

local errTitleFont, errBodyFont

local function ensureErrorFonts()
  if errBodyFont then return end
  local ok, font = pcall(love.graphics.newFont, "fonts/PrototypeCJK-Regular.ttf", 22)
  errBodyFont = (ok and font) or love.graphics.newFont(20)
  ok, font = pcall(love.graphics.newFont, "fonts/PrototypeCJK-Regular.ttf", 32)
  errTitleFont = (ok and font) or love.graphics.newFont(28)
end

function love.draw()
  if not bootError then return end
  ensureErrorFonts()
  love.graphics.clear(0.06, 0.07, 0.10, 1)
  love.graphics.setFont(errTitleFont)
  love.graphics.setColor(0.99, 0.92, 0.62, 1)
  love.graphics.printf("转运试作", 40, 80, love.graphics.getWidth() - 80, "center")
  love.graphics.setFont(errBodyFont)
  love.graphics.setColor(0.94, 0.91, 0.84, 1)
  love.graphics.printf(bootError, 80, 160, love.graphics.getWidth() - 160, "center")
  love.graphics.setColor(0.62, 0.64, 0.70, 1)
  love.graphics.printf("按 Esc 退出", 40, love.graphics.getHeight() - 80, love.graphics.getWidth() - 80, "center")
end

function love.keypressed(key)
  if key == "escape" then
    love.event.quit()
  end
end
