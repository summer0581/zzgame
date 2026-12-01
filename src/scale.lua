-- Desktop/borderless fullscreen + letterboxed integer-biased nearest scaling.
-- Logical layout stays T.W x T.H (1400x800). Aspect is never stretched.
local T = require "src.theme"

local Scale = {
  s = 1,
  ox = 0,
  oy = 0,
  ww = T.W,
  hh = T.H,
  fullscreen = false,
  _wrapped = false,
}

local function env(k)
  if not os or not os.getenv then return nil end
  local ok, v = pcall(os.getenv, k)
  if ok and type(v) == "string" then return v end
  return nil
end

local WINDOWED_FLAGS = {
  ["--windowed"] = true,
  ["--selftest"] = true,
  ["--demo"] = true,
  ["--demo-screenshots"] = true,
  ["--shots-v060"] = true,
  ["--shots-v070"] = true,
  ["--shots-v071"] = true,
  ["--shots-v072"] = true,
  ["--shots-v080"] = true,
}

function Scale.shouldStartFullscreen(args)
  if env("SLOT_WINDOWED") == "1" or env("SLOT_DEMO") == "1" or env("SLOT_SELFTEST") == "1" then
    return false
  end
  args = args or arg or {}
  -- pairs(): LÖVE also stashes the binary / source path at negative indices.
  for _, a in pairs(args) do
    if WINDOWED_FLAGS[tostring(a)] then return false end
  end
  return true
end

function Scale.refresh()
  local ww, hh = T.W, T.H
  if love and love.graphics and love.graphics.getDimensions then
    local ok, w, h = pcall(love.graphics.getDimensions)
    if ok and type(w) == "number" and w >= 1 then ww = w end
    if ok and type(h) == "number" and h >= 1 then hh = h end
  end
  Scale.ww, Scale.hh = ww, hh
  local fit = math.min(ww / T.W, hh / T.H)
  local integer = math.floor(fit + 1e-6)
  local scale
  -- Prefer a crisp integer scale when it already nearly fills the screen.
  -- Otherwise use the maximum uniform scale so 1080p/1200p is not stuck
  -- at 1x with huge black bars. Never stretch (no non-uniform scale).
  if integer >= 1 and (fit - integer) <= 0.08 then
    scale = integer
  else
    scale = fit
  end
  if not scale or scale <= 0 then scale = 1 end
  Scale.s = scale
  Scale.ox = math.floor((ww - T.W * scale) * 0.5 + 0.5)
  Scale.oy = math.floor((hh - T.H * scale) * 0.5 + 0.5)
  local fs = false
  if love and love.window and love.window.getFullscreen then
    local ok, v = pcall(love.window.getFullscreen)
    if ok then fs = not not v end
  end
  Scale.fullscreen = fs
end

function Scale.toLogical(x, y)
  x = x or 0
  y = y or 0
  local s = Scale.s
  if not s or s == 0 then return x, y end
  return (x - Scale.ox) / s, (y - Scale.oy) / s
end

function Scale.toWindow(x, y)
  x = x or 0
  y = y or 0
  return x * Scale.s + Scale.ox, y * Scale.s + Scale.oy
end

function Scale.getMouse()
  local x, y = 0, 0
  if Scale._rawGetPosition then
    x, y = Scale._rawGetPosition()
  elseif love and love.mouse and love.mouse.getPosition then
    x, y = love.mouse.getPosition()
    -- If already wrapped, these are logical already.
    if Scale._wrapped then return x, y end
  end
  return Scale.toLogical(x, y)
end

function Scale.setFullscreen(on)
  if not (love and love.window and love.window.setFullscreen) then
    Scale.refresh()
    return
  end
  if on then
    pcall(love.window.setFullscreen, true, "desktop")
  else
    pcall(love.window.setFullscreen, false)
    pcall(function()
      love.window.setMode(T.W, T.H, {
        fullscreen = false,
        fullscreentype = "desktop",
        vsync = 1,
        msaa = 0,
        resizable = false,
        borderless = false,
        minwidth = T.W,
        minheight = T.H,
        centered = true,
      })
    end)
  end
  Scale.refresh()
end

function Scale.toggle()
  local on = false
  if love and love.window and love.window.getFullscreen then
    local ok, v = pcall(love.window.getFullscreen)
    if ok then on = not not v end
  end
  Scale.setFullscreen(not on)
end

function Scale.install()
  Scale.refresh()
  if Scale._wrapped then return end
  if not (love and love.mouse and love.mouse.getPosition) then return end
  Scale._rawGetPosition = love.mouse.getPosition
  function love.mouse.getPosition()
    local x, y = Scale._rawGetPosition()
    return Scale.toLogical(x, y)
  end
  if love.mouse.setPosition then
    Scale._rawSetPosition = love.mouse.setPosition
    function love.mouse.setPosition(x, y)
      local wx, wy = Scale.toWindow(x, y)
      Scale._rawSetPosition(wx, wy)
    end
  end
  Scale._wrapped = true
end

return Scale
