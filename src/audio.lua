local Audio = {}

local sources = {}
local muted = false

local function env(i, n, attack, release)
  local a = math.max(1, math.floor(n * (attack or 0.01)))
  local r = math.max(1, math.floor(n * (release or 0.35)))
  if i < a then return i / a end
  if i > n - r then return math.max(0, (n - i) / r) end
  return 1
end

local function newData(duration)
  local sr = 44100
  local n = math.max(1, math.floor(sr * duration))
  return love.sound.newSoundData(n, sr, 16, 1), n, sr
end

local function tone(freq, duration, vol, kind, slide)
  local sd, n, sr = newData(duration)
  vol = vol or 0.25
  kind = kind or "sine"
  slide = slide or 0
  for i = 0, n - 1 do
    local t = i / sr
    local f = freq + slide * t
    local phase = 2 * math.pi * f * t
    local s
    if kind == "square" then
      s = (math.sin(phase) >= 0) and 1 or -1
    elseif kind == "triangle" then
      local p = (t * f) % 1
      s = 4 * math.abs(p - 0.5) - 1
    elseif kind == "noise" then
      s = love.math.random() * 2 - 1
    else
      s = math.sin(phase)
    end
    -- soft harmonics for richness
    if kind == "sine" then
      s = s + 0.22 * math.sin(2 * phase) + 0.08 * math.sin(3 * phase)
    end
    s = s * env(i, n, 0.012, 0.4) * vol
    if s > 1 then s = 1 elseif s < -1 then s = -1 end
    sd:setSample(i, s)
  end
  local src = love.audio.newSource(sd)
  src:setVolume(1)
  return src
end

local function mix(parts, duration, vol)
  -- parts: { {freq, kind, amp, slide}, ... }
  local sd, n, sr = newData(duration)
  vol = vol or 0.28
  for i = 0, n - 1 do
    local t = i / sr
    local s = 0
    for _, p in ipairs(parts) do
      local f = p[1] + (p[4] or 0) * t
      local phase = 2 * math.pi * f * t
      local w = p[2] or "sine"
      local o
      if w == "square" then
        o = (math.sin(phase) >= 0) and 1 or -1
      elseif w == "noise" then
        o = love.math.random() * 2 - 1
      else
        o = math.sin(phase)
      end
      s = s + o * (p[3] or 1)
    end
    s = s * env(i, n, 0.01, 0.45) * vol
    if s > 1 then s = 1 elseif s < -1 then s = -1 end
    sd:setSample(i, s)
  end
  return love.audio.newSource(sd)
end

function Audio.load()
  local ok, err = pcall(function()
    sources.tick = tone(1860, 0.028, 0.10, "sine", -400)
    sources.stop = mix({
      {180, "sine", 0.9, -80},
      {90, "sine", 0.5, 0},
      {400, "noise", 0.15, 0},
    }, 0.11, 0.28)
    sources.win = mix({
      {523.25, "sine", 0.7, 0},
      {659.25, "sine", 0.5, 0},
      {783.99, "sine", 0.5, 0},
    }, 0.32, 0.32)
    sources.bigwin = mix({
      {392.00, "sine", 0.5, 0},
      {523.25, "sine", 0.6, 0},
      {659.25, "sine", 0.55, 0},
      {783.99, "sine", 0.45, 40},
      {1046.5, "sine", 0.3, 0},
    }, 0.62, 0.34)
    sources.click = tone(880, 0.04, 0.12, "triangle", -200)
    sources.core = mix({
      {440, "sine", 0.6, 80},
      {660, "sine", 0.4, 120},
      {880, "sine", 0.3, 160},
    }, 0.40, 0.28)
    sources.error = tone(180, 0.12, 0.16, "square", -40)
    sources.wave = mix({
      {330, "sine", 0.5, 40},
      {495, "sine", 0.4, 60},
    }, 0.28, 0.24)
    sources.coin = tone(1200, 0.08, 0.14, "sine", 400)
    sources.place = mix({
      {660, "sine", 0.6, 80},
      {990, "triangle", 0.3, 0},
    }, 0.09, 0.22)
    sources.hit = mix({
      {240, "sine", 0.5, -80},
      {700, "noise", 0.35, 0},
    }, 0.05, 0.18)
    sources.base = mix({
      {140, "square", 0.6, -40},
      {90, "sine", 0.5, 0},
    }, 0.18, 0.28)
    sources.battlewin = mix({
      {523.25, "sine", 0.55, 0},
      {659.25, "sine", 0.5, 20},
      {783.99, "sine", 0.45, 40},
      {1046.5, "sine", 0.3, 0},
    }, 0.55, 0.32)
    sources.lose = mix({
      {330, "sine", 0.6, -80},
      {220, "sine", 0.5, -60},
      {110, "sine", 0.5, -20},
    }, 0.55, 0.30)
  end)
  if not ok then
    print("Audio.load failed: " .. tostring(err))
    sources = {}
  end
end

function Audio.play(name, pitch)
  if muted then return end
  local src = sources[name]
  if not src then return end
  local ok, clone = pcall(function() return src:clone() end)
  if not ok or not clone then
    pcall(function() src:stop(); src:play() end)
    return
  end
  if pitch then pcall(function() clone:setPitch(pitch) end) end
  pcall(function() clone:play() end)
end

function Audio.setMuted(v)
  muted = v and true or false
end

return Audio
