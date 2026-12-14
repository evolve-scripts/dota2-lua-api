-- a pulsing marker on every rune lying on the map

local fx = require("lib/fx")

local show = ui.checkbox("Draw.Runes", "Mark runes", true)

local s = {}

function s.on_update()
  if not show:get() then return end

  for _, r in ipairs(entities.runes()) do
    if r:valid() then
      fx.mark("rune_marks." .. r:handle(), r:position(), 90, {
        style = "diamond", pulse = 1.2, color = color(90, 200, 255, 230), glow = 20,
      })
    end
  end
end

return s
