-- Stage layout for v0.6.0. Each 关卡 is 10 waves:
-- 1–5 normal, 6 elite, 7–9 normal, 10 boss, then the next 关卡.
local Stage = {}

Stage.LENGTH = 10

function Stage.number(wave)
  wave = math.max(1, tonumber(wave) or 1)
  return math.floor((wave - 1) / Stage.LENGTH) + 1
end

function Stage.wave(wave)
  wave = math.max(1, tonumber(wave) or 1)
  return ((wave - 1) % Stage.LENGTH) + 1
end

function Stage.kind(wave)
  local sw = Stage.wave(wave)
  if sw == 10 then return "boss" end
  if sw == 6 then return "mini" end
  return "normal"
end

function Stage.title(wave)
  return "第 " .. Stage.number(wave) .. " 关 · 第 " .. Stage.wave(wave) .. " 波"
end

function Stage.tag(wave)
  local kind = Stage.kind(wave)
  if kind == "boss" then return "首领" end
  if kind == "mini" then return "精英" end
  return nil
end

-- Core picks happen after these waves inside a stage.
function Stage.coreWave(wave)
  local sw = Stage.wave(wave)
  return sw == 3 or sw == 6 or sw == 9
end

return Stage
