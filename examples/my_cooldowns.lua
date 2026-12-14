-- your own abilities that are on cooldown, as a row of squares under the hero.
-- only your hero: an enemy's cooldown arrives only while he is visible, in 1 s steps

local fx = require("lib/fx")
local font = renderer.load_font("Verdana", 14)

local size = 36
local longest = {}   -- handle -> cooldown when it started, for the sweep

local s = {}

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) then return end

  local x, y, on = renderer.world_to_screen(me:position())
  if not on then return end

  local busy = {}
  for _, ab in ipairs(me:abilities()) do
    local cd = ab:cooldown()
    local id = ab:handle()
    if cd > 0 then
      longest[id] = math.max(longest[id] or cd, cd)
      busy[#busy + 1] = { cd = cd, total = longest[id] }
    else
      longest[id] = nil
    end
  end

  local left = x - #busy * (size + 4) / 2
  for i, b in ipairs(busy) do
    local bx = left + (i - 1) * (size + 4)
    fx.wipe(bx, y + 30, size, size, 1 - b.cd / b.total, { color = color(255, 255, 255, 255), fill = 0.6, radius = 6 })
    renderer.text(font, bx + size / 2, y + 30 + size / 2, color(255, 255, 255, 255),
      string.format("%.0f", math.ceil(b.cd)), "cv", true)
  end
end

return s
