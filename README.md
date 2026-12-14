# evolve Lua API for Dota 2

English · [Русский](README.ru.md) · [中文](README.zh.md)

This is the public Lua API of [evolve](https://evolve-scripts.online/en), together with a couple of example scripts which I hope will be useful to anyone who wants to write their own. Please note that evolve itself is a paid product. You will need to install it with the loader from the website, otherwise there is nothing here that you can actually run.

## How to install a script

In the game menu go to Settings › Scripts › Open folder. Copy your .lua file into the folder that opens. If you change the file later there's no need to restart anything, as the client will notice and load it again by itself.

Here is about the smallest script that does something visible. It draws a circle around your hero with the radius of your attack range.

```lua
local s = {}

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) then return end
  renderer.circle_3d(me:position(), me:attack_range(), color(120, 200, 255, 160))
end

return s
```

A script is just a file which returns a table, and the client calls the functions it finds in that table. One thing which trips people up: all drawing must be done in on_draw, and everything else (orders, game logic and so on) in on_update. If you mix them up, orders are sent the wrong way or your drawing simply does not appear.

## Where to look next

Function list: [docs/api.md](docs/api.md). It is generated from the [website documentation](https://evolve-scripts.online/en/docs), so if something looks odd there, it looks odd here too.

As for examples, I would start from [enemy_hp.lua](examples/enemy_hp.lua) in the examples folder, because it is short and uses a menu slider. After that have a look at [incoming.lua](examples/incoming.lua) (it warns you about projectiles which you are able to dodge), at [my_cooldowns.lua](examples/my_cooldowns.lua) and at [rune_marks.lua](examples/rune_marks.lua). [enemy_cooldowns](examples/enemy_cooldowns) writes the cooldowns of each visible enemy under his hero, using the enemy_cast library (in beta for now, scripts 0.10.304 and later; stable gets it with the next update). The [range_ring](examples/range_ring) folder is for the case when one file is not enough for you anymore.

## FAQ

Q: Why does my saved hero variable stop working?
A: Because an entity is valid for one frame only. Get it again each time.

Q: Can I read an enemy's cooldowns?
A: Partly. ab:cooldown() on an enemy ability arrives only while the hero is visible, and it changes in 1 s steps. In the fog it keeps the last value seen, and the fog edge can give one false read. is_ready() reads the same field. ab:cooldown_length(), ab:cast_point() and ab:special() read 0 on an enemy ability. The enemy_cast library counts the time left through the fog and from the casts it saw: cooldown(unit, ab) returns the seconds and where they came from, and nil for a spell whose cast it has not seen yet. The library is in beta for now (scripts 0.10.304 and later) and comes to stable with the next update.

Q: Armor shows 0, is it broken?
A: No, give it some ten seconds after launch.

Q: Can I try it without the game?
A: Partly. There is a [sandbox](https://evolve-scripts.online/en/sandbox) on the website.

## Sharing

To share a script with other people you have to zip its folder (there must be a pack.json inside) and upload the archive under Versions in the Author dashboard. It shows up in the [store](https://evolve-scripts.online/en/market) after an admin has looked through it. If you have questions, ask us on [Discord](https://discord.gg/V5cRvPNqd3), [Telegram](https://t.me/evolve_scripts) or the [forum](https://evolve-scripts.online/en/forum).
