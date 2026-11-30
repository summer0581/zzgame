local Fonts = {}

local function load(path, size)
  local ok, font = pcall(love.graphics.newFont, path, size)
  if ok and font then
    font:setFilter("linear", "linear", 2)
    return font
  end
  return love.graphics.newFont(size)
end

function Fonts.load()
  local regular = "fonts/PrototypeCJK-Regular.ttf"
  local bold    = "fonts/PrototypeCJK-Bold.ttf"
  Fonts.title   = load(bold, 40)
  Fonts.plaque  = load(bold, 28)
  Fonts.heading = load(bold, 20)
  Fonts.button  = load(bold, 24)
  Fonts.body    = load(regular, 16)
  Fonts.bodyB   = load(bold, 16)
  Fonts.small   = load(regular, 13)
  Fonts.smallB  = load(bold, 13)
  Fonts.gold    = load(bold, 30)
  Fonts.floater = load(bold, 22)
  Fonts.label   = load(bold, 15)
  Fonts.banner  = load(bold, 20)
  Fonts.hint    = load(regular, 14)
  Fonts.tiny    = load(bold, 11)
  Fonts.top     = load(bold, 18)
end

return Fonts
