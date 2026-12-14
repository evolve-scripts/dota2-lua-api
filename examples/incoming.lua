-- rings under your hero and a countdown while a dodgeable projectile is flying at you

local fx = require("lib/fx")
local font = renderer.load_font("Verdana", 18)

local hit_at = 0

local s = {}

function s.on_projectile(p)
  local me = client.local_hero()
  if not (me and me:valid()) then return end
  if p.target ~= me or not p.dodgeable then return end

  hit_at = p.max_impact_time
  -- a fresh id per projectile, otherwise the wave would not restart
  fx.wave("incoming." .. p.handle, me:position(), 350, {
    n = 2, dur = 0.5, color = color(255, 80, 60, 230), glow = 40, ttl = 0.6,
  })
end

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) then return end

  local left = hit_at - globals.curtime()
  if left <= 0 then return end

  local x, y, on = renderer.world_to_screen(me:position())
  if on then
    renderer.text(font, x, y - 90, color(255, 220, 90, 255), string.format("%.1f", left), "c", true)
  end
end

return s
