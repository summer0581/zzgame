function love.conf(t)
  t.identity = "slot-prototype"
  t.version = "11.4"
  t.console = false
  t.accelerometerjoystick = false
  t.gammacorrect = false

  t.window.title = "转运试作 — 老虎机守塔"
  t.window.icon = nil
  t.window.width = 1400
  t.window.height = 800
  t.window.borderless = false
  t.window.resizable = false
  t.window.minwidth = 1400
  t.window.minheight = 800
  -- Desktop (borderless) fullscreen keeps Alt-Tab sane. Demo / selftest /
  -- --windowed stay in a 1400x800 window so screenshots and tests stay stable.
  do
    local windowed = false
    local function env(k)
      if not os or not os.getenv then return nil end
      local ok, v = pcall(os.getenv, k)
      if ok then return v end
      return nil
    end
    if env("SLOT_WINDOWED") == "1" or env("SLOT_DEMO") == "1" or env("SLOT_SELFTEST") == "1" then
      windowed = true
    end
    if type(arg) == "table" then
      for _, a in pairs(arg) do
        a = tostring(a)
        if a == "--windowed" or a == "--selftest" or a == "--demo" or a == "--demo-screenshots" or a == "--shots-v060" or a == "--shots-v070" or a == "--shots-v071" or a == "--shots-v072" or a == "--shots-v080" then
          windowed = true
        end
      end
    end
    t.window.fullscreen = not windowed
  end
  t.window.fullscreentype = "desktop"
  t.window.vsync = 1
  t.window.msaa = 0
  t.window.depth = 0
  t.window.stencil = 0
  t.window.display = 1
  t.window.highdpi = false
  t.window.usedpiscale = false
  t.window.x = nil
  t.window.y = nil

  -- A --wait-pid relaunch must not open a window (or go fullscreen) until
  -- the previous Slot.exe has fully exited. The launcher creates the window
  -- after the wait, using the same flags as a normal launch.
  if type(arg) == "table" then
    for _, a in pairs(arg) do
      a = tostring(a)
      if a == "--wait-pid" or a:match("^%-%-wait%-pid=") then
        t.window = false
        break
      end
    end
  end

  t.modules.audio = true
  t.modules.data = true
  t.modules.event = true
  t.modules.font = true
  t.modules.graphics = true
  t.modules.image = true
  t.modules.keyboard = true
  t.modules.math = true
  t.modules.mouse = true
  t.modules.physics = false
  t.modules.sound = true
  t.modules.system = true
  t.modules.thread = false
  t.modules.timer = true
  t.modules.touch = false
  t.modules.video = false
  t.modules.joystick = false
end
