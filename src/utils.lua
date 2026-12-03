local U = {}

function U.clamp(x, a, b)
  if x < a then return a end
  if x > b then return b end
  return x
end

function U.lerp(a, b, t)
  return a + (b - a) * t
end

function U.smoothstep(t)
  t = U.clamp(t, 0, 1)
  return t * t * (3 - 2 * t)
end

function U.easeOutCubic(t)
  t = U.clamp(t, 0, 1)
  local i = 1 - t
  return 1 - i * i * i
end

function U.easeOutBack(t)
  t = U.clamp(t, 0, 1)
  local c1 = 1.70158
  local c3 = c1 + 1
  local u = t - 1
  return 1 + c3 * u * u * u + c1 * u * u
end

function U.easeOutQuart(t)
  t = U.clamp(t, 0, 1)
  local i = 1 - t
  return 1 - i * i * i * i
end

function U.round(x)
  if x >= 0 then return math.floor(x + 0.5) end
  return math.ceil(x - 0.5)
end

function U.hit(x, y, r)
  return x >= r.x and y >= r.y and x <= r.x + r.w and y <= r.y + r.h
end

function U.copyColor(c, a)
  return {c[1], c[2], c[3], a or c[4] or 1}
end

function U.setColor(c, a)
  love.graphics.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

function U.rr(mode, x, y, w, h, r)
  r = r or 8
  if w < 0 then x = x + w; w = -w end
  if h < 0 then y = y + h; h = -h end
  r = math.min(r, w * 0.5, h * 0.5)
  love.graphics.rectangle(mode, x, y, w, h, r, r)
end

function U.centeredText(font, text, x, y, alignW)
  love.graphics.setFont(font)
  if alignW then
    love.graphics.printf(text, x, y - font:getHeight() * 0.5, alignW, "center")
  else
    local w = font:getWidth(text)
    love.graphics.print(text, x - w * 0.5, y - font:getHeight() * 0.5)
  end
end

function U.formatNum(n)
  n = math.floor(n + 0.0001)
  local s = tostring(math.abs(n))
  local k
  while true do
    s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    if k == 0 then break end
  end
  if n < 0 then return "-" .. s end
  return s
end

function U.shuffle(t)
  for i = #t, 2, -1 do
    local j = love.math.random(1, i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

function U.deepCopy(t)
  if type(t) ~= "table" then return t end
  local r = {}
  for k, v in pairs(t) do
    r[k] = U.deepCopy(v)
  end
  return r
end


function U.dist2(ax, ay, bx, by)
  local dx, dy = ax - bx, ay - by
  return dx * dx + dy * dy
end

function U.dist(ax, ay, bx, by)
  return math.sqrt(U.dist2(ax, ay, bx, by))
end

function U.norm(dx, dy)
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 1e-4 then return 0, 0, 0 end
  return dx / d, dy / d, d
end

function U.facing8(dx, dy)
  if math.abs(dx) < 0.01 and math.abs(dy) < 0.01 then
    return nil
  end
  -- Screen y grows downward, so +y is south.
  local ang = math.atan2(dy, dx)
  local deg = (math.deg(ang) + 360) % 360
  local idx = math.floor((deg + 22.5) / 45) % 8
  local names = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }
  return names[idx + 1]
end

return U
