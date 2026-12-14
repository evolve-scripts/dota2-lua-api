-- hp of enemy heroes above their heads, only once they drop below the slider

local enabled = ui.checkbox("Draw.Low HP", "Show enemy hp", true)
local limit = ui.slider_int("Draw.Low HP", "Below", 10, 100, 40, { unit = " %" })
limit:depend(enabled)

local font = renderer.load_font("Verdana", 15)
local red = color(255, 90, 90, 255)

local s = {}

function s.on_draw()
  if not enabled:get() then return end

  local me = client.local_hero()
  if not (me and me:valid()) then return end

  for _, h in ipairs(entities.heroes("enemy")) do
    -- a hero in fog keeps the hp it had when you last saw it
    if h:is_alive() and not h:is_dormant() and h:health_pct() <= limit:get() then
      local x, y, on = renderer.world_to_screen(h:position())
      if on then
        renderer.text(font, x, y - 60, red, tostring(h:health()), "c", true)
      end
    end
  end
end

return s
