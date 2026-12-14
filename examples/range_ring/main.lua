-- a pack: your attack range as a ring, plus the reach of your longest ready spell.
-- the folder name is the pack name, so keep it "range_ring" or change the require

local reach = require("range_ring.lib.reach")

local attack = ui.checkbox("Draw.Range ring", "Attack range", true)
local spell = ui.checkbox("Draw.Range ring", "Spell range", true)

local s = {}

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid() and me:is_alive()) then return end

  local pos = me:position()
  if attack:get() then
    renderer.circle_3d(pos, me:attack_range(), color(120, 200, 255, 160))
  end

  local far = spell:get() and reach.spell(me) or 0
  if far > 0 then
    renderer.circle_3d(pos, far, color(255, 210, 90, 110))
  end
end

return s
