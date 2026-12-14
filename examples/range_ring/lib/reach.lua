local reach = {}

-- longest cast range among the abilities you can press right now, 0 if none
function reach.spell(hero)
  local best = 0
  for _, ab in ipairs(hero:abilities()) do
    if ab:is_ready() and ab:mana_cost() <= hero:mana() then
      best = math.max(best, ab:cast_range())
    end
  end
  return best
end

return reach
