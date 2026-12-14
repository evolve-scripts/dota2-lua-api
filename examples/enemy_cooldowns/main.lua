-- enemy cooldowns under each visible enemy hero.
-- "12" comes from his cooldown field, "~12" is an estimate (the fog run-down or a seen cast),
-- "?" means no cast of it was seen yet: unknown, not ready.

local EC = require("lib/enemy_cast")
local font = renderer.load_font("Verdana", 13)
local white = color(255, 255, 255, 255)
local grey = color(170, 170, 170, 255)

-- abilities with a cooldown in the patch data, per hero, refreshed once a second
local kit, kit_t = {}, {}
local function abilities_of(h)
  local i, now = h:index(), globals.curtime()
  if kit[i] and now - kit_t[i] < 1 and now >= kit_t[i] then return kit[i] end
  local data, list = EC.facts() or {}, {}
  for _, ab in ipairs(h:abilities()) do
    local row = data[ab:class_name()]
    if row and row.cooldown and ab:ability_level() > 0 and not ab:is_hidden() then
      list[#list + 1] = ab
    end
  end
  kit[i], kit_t[i] = list, now
  return list
end

local s = {}

function s.on_draw()
  for _, h in ipairs(entities.heroes("enemy")) do
    if h:is_alive() and not h:is_dormant() then
      local x, y, on = renderer.world_to_screen(h:position())
      if on then
        local parts = {}
        for _, ab in ipairs(abilities_of(h)) do
          local left, src = EC.cooldown(h, ab)
          if left == nil then
            parts[#parts + 1] = "?"
          elseif left == 0 then
            parts[#parts + 1] = "0"
          else
            parts[#parts + 1] = (src == "field" and "" or "~") .. string.format("%.0f", math.ceil(left))
          end
        end
        renderer.text(font, x, y + 24, #parts > 0 and white or grey, table.concat(parts, "  "), "c", true)
      end
    end
  end
end

return s
