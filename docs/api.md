# evolve Lua API reference

English · [Русский](api.ru.md) · [中文](api.zh.md)

Every call listed on [evolve-scripts.online/en/docs](https://evolve-scripts.online/en/docs), in one file. If a function is not here, it is not part of the API.

**Sections:** [start](#start) · [packs](#packs) · [events](#events) · [entities](#entities) · [entity](#entity) · [abilities](#abilities) · [orders](#orders) · [renderer](#renderer) · [fx](#fx) · [ui](#ui) · [ml](#ml) · [data](#data)

## start

A script is a .lua file in the scripts folder: in the game menu, Settings › Scripts › «Open folder» opens it. It returns a table of callbacks and re-reads on save. Lua 5.4, one shared VM for every script, callbacks run one at a time.

Read first:

1. Draw in on_draw, play in on_update. renderer.* outside the frame draws nothing, and orders.* inside on_draw leave by the wrong path.
2. An entity from entities.* is good for one frame: check e:valid() first, and take the list itself from entities.* again.
3. The schema walk takes the first ~10 seconds after launch. Position, team and health read instantly; armor, abilities and gamerules answer 0 until it finishes.
4. While client.local_hero() is empty every team filter reads as enemy — get the hero first, target second.
5. Coordinates are Source world units: the map runs about -8288..8288 on X and Y, and a point is vec(x, y, z).

### `client.local_hero() -> Entity|nil`

The local player's hero. nil until you are in a match.

### `client.screen_size() -> number, number`

Window width and height in pixels.

### `client.cursor_world() -> Vector|nil`

The point under the cursor on the hero's z-plane.

### `globals.curtime() -> number`

Game time in seconds. The clock for any timer.

### `globals.tickcount() -> number`

The client's real 30 Hz tick, monotonic.

> Note: Keeps counting while game time is paused.

### `vec(x, y, z) -> Vector`

A point or a direction. vec2, angle and color(r, g, b, a) sit next to it — components are 0..255.

### `log.info(msg)`

A line in evolve.log. The first tool when a script goes quiet.

Example:

```lua
-- scripts/hello.lua
local s = {}

function s.on_update()                  -- game logic
  local me = client.local_hero()
  if not (me and me:valid()) then return end
end

function s.on_draw()                    -- renderer.* only
  local me = client.local_hero()
  if not (me and me:valid()) then return end
  local x, y, on = renderer.world_to_screen(me:position())
  if on then
    renderer.text(font_default, x, y - 40, color(255, 255, 255, 255), "hello")
  end
end

return s
```

## packs

A pack is a folder: pack.json, an entry, modules, images and data. The same folder runs dropped into scripts/, and it is what you upload to the store as a zip (Author dashboard › Versions).

Read first:

1. pack.json: version is required (like 1.2.0), entry is the file that starts it (main.lua by default), name is its name in the script list, evolve is the build it was written for.
2. The folder's name is the pack's name. Modules load from it: require("my_pack.lib.util") reads lib/util.lua. In the store the folder is named after the listing's slug.
3. A path starting with ./ is your pack's folder: renderer.load_image("./art/icon.png"), menu icons "./art/…", fs.read("./data/x.json"). You never need the folder's name.
4. A pack may hold .lua, images .png .jpg .bmp .tga .gif (up to 4096 px a side) and data .json .txt .md .csv. The zip is up to 16 MB, up to 1500 files.
5. On upload every .lua is compiled and every image and json is opened. The answer lists every problem at once, with the file and the line, and an admin reads the version after that.

### `renderer.load_image(path) -> number`

An image by path: "./art/x.png" from your own pack, "panorama/images/…" from the game. Returns a handle or -1; cached by path.

> Note: Load once when the script loads, not every frame. After a script reload a changed file is picked up on its own.

### `renderer.load_image_bytes(bytes [, key]) -> number`

An image from bytes the script already holds (fs.read, http). Cached by key, or by the content without one.

Example:

```lua
-- scripts/my_pack/pack.json : { "version": "1.0.0", "name": "My Pack" }
-- scripts/my_pack/main.lua
local util = require("my_pack.lib.util")         -- scripts/my_pack/lib/util.lua
local icon = renderer.load_image("./art/icon.png")
local cfg = json.decode(fs.read("./data/defaults.json") or "{}")

local s = {}
function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) or icon < 0 then return end
  local x, y, on = renderer.world_to_screen(me:position())
  if on then renderer.image(icon, x - 16, y - 80, 32, 32) end
end
return s
```

## events

Callbacks. Anything arriving from an engine thread is buffered and drained by the frame pump, so a handler runs alongside on_update and may call the whole API.

Read first:

1. Two ways to subscribe: return a { on_update = fn } table from the file, or call events.register. Both live until the script reloads.
2. Event payloads are valid only inside the callback — read them now, don't stash the table for later.
3. A handler that throws is detached with a traceback; diag.errors() shows it inside the client.

### `events.register(name, fn)`

Subscribe to a callback.

Parameters:

- `name` (string): The callback name, e.g. "on_update".
- `fn` (function): The handler. Its arguments depend on the event.

### `"on_update"  fn()`

A logic tick, every frame. Where orders.* and all game logic belong.

### `"on_draw"  fn()`

The frame. renderer.* works here and only here.

### `"on_game_event"  fn(name, data)`

Any native event: there is no per-name subscription, everything arrives.

Parameters:

- `name` (string): The engine event name, e.g. "dota_player_gained_level".
- `data` (table): Every field of the event by name, snapshotted when it fired.

> Note: Delivered by the frame pump, at most one frame after it fired, in fire order.

### `"on_key"  fn(vk, down)`

A raw key from wndproc.

Parameters:

- `vk` (number): The Windows virtual-key code.
- `down` (boolean): Press or release.

> Note: The return value is ignored: a script cannot swallow a key from the game.

### `"on_projectile"  fn(p)`

A tracking projectile was created.

Parameters:

- `p` (table): handle, source, target, ability, move_speed, is_attack, dodgeable, expire_time, max_impact_time.

> Note: The entity fields resolve at delivery: anything that died inside that frame arrives as nil.

### `"on_modifier_gained"  fn(npc, mod)`

A modifier appeared. Its pair is on_modifier_lost(npc, name).

Parameters:

- `npc` (Entity): Who got it.
- `mod` (table): name, stacks, duration and the rest of the modifier fields.

### `"on_prepare_unit_orders"  fn(o)`

An order is leaving for the server. Return false to block it; o.synthetic separates a script's order from a human click.

Parameters:

- `o` (table): order, target, position, ability, unit, queue, issuer, synthetic.

> Note: The only callback still run inline on the game thread. The engine waits 2 ms for the VM and, failing that, lets the order through unvetoed — count those in events.veto_timeouts().

### `timers.after(sec, fn) -> number`

A one-shot timer, returns its id. timers.every(sec, fn) and timers.clear(id) sit next to it.

Parameters:

- `sec` (number): How many seconds of game time from now.
- `fn` (function): What to run.

### `events.dropped() -> number`

How many events were lost to a full queue. Should stay 0.

Example:

```lua
local s = {}

function s.on_projectile(p)
  local me = client.local_hero()
  if not (me and me:valid()) then return end
  if p.target == me and p.dodgeable then
    log.info("incoming, impact in " ..
      string.format("%.2f", p.max_impact_time - globals.curtime()))
  end
end

return s
```

## entities

The entity lists. The snapshot refreshes about 20 times a second and userdata is interned, so an entity works as a table key.

Read first:

1. A filter is a plain table: { team = "enemy", alive = true, around = pos, radius = 600, class = "creep" }. class matches a substring of the class name.
2. team is the string "enemy" or "ally", not a number.
3. About half the live neutrals on the map are a camp's pre-spawned next wave: invulnerable, and filtered out with e:is_waiting_to_spawn().

### `entities.all() -> Entity[]`

Every entity in the client snapshot.

### `entities.heroes(team) -> Entity[]`

Heroes, optionally from one side only.

Parameters:

- `team` (string?): "enemy", "ally", or nothing for all of them.

### `entities.npcs(filter) -> Entity[]`

Units by filter: creeps, illusions, summons, towers.

Parameters:

- `filter` (table?): team / alive / around / radius / class.

### `entities.in_radius(pos, radius, filter) -> Entity[]`

Everything standing inside the circle.

Parameters:

- `pos` (Vector): The centre of the circle.
- `radius` (number): Radius in world units.
- `filter` (table?): The same filter npcs takes.

### `entities.closest(pos, filter) -> Entity|nil`

The nearest unit, excluding yourself.

Parameters:

- `pos` (Vector): Where to measure from.
- `filter` (table?): The same filter npcs takes.

### `entities.by_class(name) -> Entity[]`

Exact class identity plus everything derived from it — not a name guess.

Parameters:

- `name` (string): The C++ class, e.g. "C_DOTA_BaseNPC_Tower".

### `entities.trees() -> Entity[]`

Trees. entities.runes() and entities.physical_items() — items lying on the ground — sit next to it.

### `entities.get(index) -> Entity|nil`

An entity by index; entities.from_handle(h) takes a handle.

Parameters:

- `index` (number): The entity index.

Example:

```lua
local s = {}

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) then return end

  for _, h in ipairs(entities.heroes("enemy")) do
    if h:valid() and h:is_alive() and not h:is_dormant() then
      renderer.circle_3d(h:position(), h:attack_range(), color(255, 80, 80, 120))
    end
  end
end

return s
```

## entity

The entity object. One type for a hero, a creep, an ability and an item — which methods mean anything depends on what it is.

Read first:

1. e:valid() comes first. An entity that is gone answers with defaults, not an error.
2. An entity in fog (e:is_dormant()) is frozen at its last seen state: position, health and inventory are stale.
3. Key a table by e:handle() — an index gets reused, a handle carries a serial too.

### `e:valid() -> boolean`

The entity is still in the game.

### `e:position() -> Vector`

World position. e:origin() is the same call.

### `e:health() -> number`

Current health. max_health(), health_pct() (0..100), mana() and mana_pct() sit next to it.

### `e:is_alive() -> boolean`

Alive. is_enemy(), is_ally(), is_illusion(), is_hero() and is_dormant() sit next to it.

### `e:distance(target) -> number`

Distance in world units, in 3D (height counts). Flat: e:position():distance2d(p).

Parameters:

- `target` (Vector|Entity): A point or another entity.

### `e:ideal_speed() -> number`

Exact current move speed with every modifier folded in: boots, haste, slows, auras.

> Note: e:move_speed() is the networked base stat with no modifiers. Movement wants ideal_speed.

### `e:effective_bat() -> number`

Base attack time with modifiers folded in — what an attack timeline is built from. e:aps() and e:seconds_per_attack() sit next to it.

### `e:is_stunned() -> boolean`

A unit state bit. is_silenced, is_rooted, is_hexed, is_disarmed, is_magic_immune and is_invulnerable read the same way.

> Note: The bits answer yes or no and carry no clock. How long is left comes from the modifiers, not from the bit.

### `e:modifiers() -> table[]`

Every modifier: name, class, stacks, duration, creation_time, die_time, ability, caster, parent, is_aura.

> Note: parent is the buffed unit, and for a debuff that is not the caster.

### `e:has_modifier(name) -> boolean`

A quick check for one modifier; e:get_modifier(name) hands back its table.

Parameters:

- `name` (string): The internal name, e.g. "modifier_bloodseeker_thirst".

### `e:handle() -> number`

The full 32-bit handle: index plus serial. A safe key across frames.

### `e:visible_to_enemy() -> boolean`

Whether the enemy sees you. Reliable for your own units.

## abilities

Abilities and items are entities too, with their own methods: cooldown, mana, range, cast point and the KV data behind them.

Read first:

1. An enemy's ab:cooldown() arrives while he is visible and changes in 1 s steps. In the fog it keeps the last value seen, and the fog edge can give one false tick. ab:is_ready() reads the same field. ab:cooldown_length(), ab:cast_point() and ab:special() read 0 on someone else's ability. lib/enemy_cast cooldown(unit, ab) counts what is left through the fog and from seen casts.
2. e:get_ability(name) hands back an invalid entity on a miss, not nil, and scans the snapshot on every call. Resolve once and keep it in a local.
3. Whether a spell goes through BKB is ab:immunity_type() == 1, not a guess from the name.

### `hero:get_ability(name) -> Entity`

An ability by name.

Parameters:

- `name` (string): The internal name, e.g. "lion_impale".

### `hero:abilities() -> Entity[]`

Every ability on the hero, in slot order.

> Note: Scans the snapshot on every call — cache it instead of calling it inside a draw loop.

### `hero:get_item(slot) -> Entity`

The item in a slot; hero:items() gives the whole inventory.

Parameters:

- `slot` (number): Inventory slot, counted from zero: 0..5 is what the hero carries, backpack and stash follow.

### `ab:cooldown() -> number`

Remaining cooldown in seconds, 0 means ready.

### `ab:is_ready() -> boolean`

Level above zero and cooldown expired.

### `ab:mana_cost() -> number`

Cost at the current level; ab:ability_level() gives the level itself.

### `ab:cast_range() -> number`

Cast range with every bonus folded in.

### `ab:cast_point() -> number`

Cast point in seconds — the delay between the order and the effect.

### `ab:special(key, level) -> number`

Any number out of the ability data, with talents and aghanim's folded in.

Parameters:

- `key` (string): A key from AbilityValues, e.g. "duration" on lion_impale. The keys come from the ability data, not from a guess.
- `level` (number?): The level; -1 or nothing means the current one.

> Note: On an unleveled ability the current level answers 0 — pass the level explicitly: ab:special("duration", 0).

### `ab:immunity_type() -> number|nil`

0 none, 1 pierces on enemies, 2 does not, 3 and 4 are the same for allies.

> Note: nil means "could not read it", which is not the same as 0.

### `ab:dispellable_type() -> number|nil`

0 none, 1 strong dispel, 2 basic, 3 no.

### `it:item_charges() -> number`

Item charges: bottle, wand, urn. Ability charges are ab:charges() instead.

Example:

```lua
local s = {}
local hex

function s.on_update()
  local me = client.local_hero()
  if not (me and me:valid()) then return end

  hex = hex or me:get_ability("lion_voodoo")
  if not (hex and hex:valid() and hex:is_ready()) then return end
  if me:mana() < hex:mana_cost() then return end

  for _, h in ipairs(entities.heroes("enemy")) do
    if h:is_alive() and not h:is_magic_immune()
       and me:distance(h) < hex:cast_range() then
      orders.cast_target(hex, h)
      return
    end
  end
end

return s
```

## orders

Real engine orders, down the same path a mouse click takes. Send them from the frame, inside on_update.

Read first:

1. Every order takes an optional trailing queue argument: orders.move_to(pos, true) queues like a shift-click.
2. An order from another thread — a GC callback, a net hook, your own thread — must be buffered and leave from on_update. Calling the engine off-thread deadlocks the client on a mutex.
3. An order every frame is not faster, it is spam: the server acts on the last one, and the order stream is visible in a replay.

### `orders.move_to(pos, queue)`

A move order. attack_move(pos) and move_to_target(entity) sit next to it.

Parameters:

- `pos` (Vector): Where to walk.
- `queue` (boolean?): Queue instead of replacing.

### `orders.attack(target, queue)`

Attack a target.

Parameters:

- `target` (Entity): What to attack.
- `queue` (boolean?): Queue it.

### `orders.cast_target(ability, target, queue)`

Cast at a unit.

Parameters:

- `ability` (Entity): The ability or item.
- `target` (Entity): The cast target.
- `queue` (boolean?): Queue it.

### `orders.cast_position(ability, pos, queue)`

Cast at a position.

Parameters:

- `ability` (Entity): The ability or item.
- `pos` (Vector): The cast point.
- `queue` (boolean?): Queue it.

### `orders.cast_no_target(ability, queue)`

A no-target cast; cast_toggle(ability) flips a toggle.

Parameters:

- `ability` (Entity): The ability or item.
- `queue` (boolean?): Queue it.

### `orders.use_item(item, target)`

Use an item.

Parameters:

- `item` (Entity): An item from the inventory.
- `target` (Entity|Vector?): The target or point, if the item takes one.

### `orders.stop()`

Stop; orders.hold() holds position.

### `orders.unit_move_to(unit, pos, queue)`

An order for a controlled unit rather than your hero; unit_attack works the same.

Parameters:

- `unit` (Entity): Who acts: a summon, the courier, a second meepo.
- `pos` (Vector): Where to walk.
- `queue` (boolean?): Queue it.

### `orders.raw(type, opts)`

The full dotaUnitOrder_t set, for anything the named calls do not cover.

Parameters:

- `type` (number): The order code from orders.types.
- `opts` (table): target, position, ability, unit, queue, issuer, show_effects.

## renderer

An immediate d3d11 renderer. Anything drawn in on_draw lives one frame; a world primitive can instead be registered once and reprojected by C++.

Read first:

1. Colour is color(r, g, b, a), 0..255. Text and measurement take the font first; the global font_default is already there.
2. world_to_screen returns three values, and the third is "the point is on screen at all". Skip it and things behind you draw mirrored.
3. Pre-warm a font: metrics taken before the atlas rebuild hand back the 47px fallback, and a layout sized from them will be wrong.

### `renderer.world_to_screen(pos) -> number, number, boolean`

The projection: x, y and whether it is on screen.

Parameters:

- `pos` (Vector): A world point.

### `renderer.text(font, x, y, col, str, align, shadow)`

Text on screen; renderer.measure_text(font, str) gives its width and height.

Parameters:

- `font` (Font): The font; the global font_default will do.
- `x, y` (number): Screen coordinates.
- `col` (Color): The colour.
- `str` (string): The text.
- `align` (string?): A combination of "c" centre, "r" right, "v" vertical.
- `shadow` (boolean?): A shadow behind the text.

### `renderer.load_font(name, size, weight, flags) -> Font`

A font, cached by its parameters — calling it again is safe.

Parameters:

- `name` (string): A system font name.
- `size` (number): Size in pixels.
- `weight` (number?): Weight.
- `flags` (number?): Style flags.

### `renderer.line(x1, y1, x2, y2, col, thick)`

A line. rect, rect_outline, rounded_rect, triangle, poly and gradient sit next to it.

### `renderer.circle_filled(x, y, r, col, segs)`

A filled screen circle; renderer.circle draws the outline.

### `renderer.circle_3d(center, radius, col, segs, thick)`

A ring on the ground — a range indicator like the game's own.

Parameters:

- `center` (Vector): The centre in the world.
- `radius` (number): Radius in world units.

### `renderer.load_image(path) -> Image`

An image; renderer.image(handle, x, y, w, h, tint) draws it.

Parameters:

- `path` (string): A file on disk or a panorama resource from the game itself.

### `renderer.world_circle(id, center, radius, col, opts)`

A world shape C++ then carries: register it on the tick, it is reprojected every frame. world_line, world_poly, world_text, world_image and world_clear sit next to it.

Parameters:

- `id` (string): The shape's id: the same string replaces the previous one.
- `center` (Vector): The centre.
- `radius` (number): Radius in world units.
- `col` (Color): The colour.
- `opts` (table?): ttl (0.25 s by default), thickness, segments, filled, layer.

> Note: Registering is not drawing: call it from on_update, and it lands under whatever on_draw draws.

Example:

```lua
local s = {}
local font = renderer.load_font("Verdana", 13)

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) then return end

  for _, h in ipairs(entities.heroes("enemy")) do
    if h:is_alive() then
      local x, y, on = renderer.world_to_screen(h:position())
      if on then
        local w = renderer.measure_text(font, h:health() .. "")
        renderer.text(font, x - w / 2, y - 60, color(255, 90, 90, 255), h:health() .. "")
      end
    end
  end
end

return s
```

## fx

Shader zones and effects: a zone with a soft edge and a glow, a wave, an arc or cone, a ground marker, a line with a band at its front, and three effects on a screen rect. One call, one table; the lib/fx library ships with every client, require("lib/fx") pulls it in.

Read first:

1. World calls (zone, wave, arc, mark, line) are retained like renderer.world_circle: an id, alive for ttl seconds (0.25 by default). Send them every tick from on_update or give a ttl. The same id replaces the previous effect, so start ids with your script's name.
2. Screen calls (glow, wipe, spot) draw at once: call them from on_draw every frame.
3. Radius, line width and glow of world effects are world units, rim is pixels. Colour is color(r, g, b, a), 0..255; its alpha scales the whole effect.
4. A call returns true when the shader drew the effect and false when the same outline was drawn as plain strokes: the client has no shader, the frame passed the 3 Mpx budget or quality is down to 2. You don't need to branch on it.
5. Effects draw over units and the ground and fade out under dota's HUD and evolve's panels. They never go under units: particles do that.
6. Cost in game on an RTX 5070 at 1080p: 12 zones take 0.03 ms of GPU a frame, 20 mixed effects 0.08 ms. Your own numbers: renderer.fx_stats(). spot dims the whole screen and counts against the 3 Mpx budget in full: next to large zones it draws as an outline.

### `fx.zone(id, pos, radius, o) -> boolean`

A round zone: fill rising toward the edge, a thin rim, a glow outward. front = { from, to, dur } runs a front across it from share from of the radius to to over dur seconds.

Parameters:

- `id` (string): The effect's name; the same id replaces the previous one.
- `pos` (Vector): The centre in the world.
- `radius` (number): Radius in world units.
- `o` (table?): color, fill (0.12), edge (0.16), rim (1.5 px), glow (0), glow_a (0.45), add (0..1, light instead of fill), front, gradient, noise, ttl (0.25 s), layer, prio. A field set to nil is off: noise = near and {...} or nil.

> Note: The front starts when the id is first sent and does not restart while you keep sending the same id. A new cast wants a new id or front.t0 = globals.realtime().

![fx.zone](../img/zone-front.webp)

```lua
fx.zone("demo.zone", pos, 380, {
  color = color(255, 82, 64, 230), edge = 0.25, rim = 1.5, glow = 40,
  front = { from = 0.15, to = 1, dur = 1 },  -- from the centre out
  ttl = 1.5,
})
```

### `o.gradient = { c1, c2 [, c3, c4], axis }`

A gradient instead of one colour. Works in zone, line, arc, wave, mark and the screen effects.

Parameters:

- `c1..c4` (Color): 2 to 4 colours; c1 replaces color's rgb.
- `axis` (string?): "radial" from the centre out (default) or "around" round the circle and along a line.

![o.gradient = { c1, c2 [, c3, c4], axis }](../img/gradient.webp)

```lua
-- left: centre -> edge
fx.zone("demo.radial", left, 300, { fill = 0.2, glow = 40,
  gradient = { color(180, 76, 255), color(255, 90, 128) },
})
-- right: round the circle
fx.zone("demo.around", right, 300, { fill = 0.2, glow = 40,
  gradient = { color(50, 255, 150), color(50, 128, 255),
               color(255, 76, 76), axis = "around" },
})
```

### `o.noise = { scale, speed, amount }`

Noise over the fill and edge, to tell spell types apart by the look of the zone. Quality level 1 drops it.

Parameters:

- `scale` (number): Cell size in world units.
- `speed` (number): How fast it drifts.
- `amount` (number): Strength, 0..1.

![o.noise = { scale, speed, amount }](../img/noise.webp)

```lua
fx.zone("demo.noise", pos, 420, {
  color = color(190, 115, 255, 230), fill = 0.3, glow = 40,
  noise = { scale = 70, speed = 0.3, amount = 0.8 },
})
```

### `fx.wave(id, pos, radius, o) -> boolean`

Rings run out from the centre and fade: a hit or a cast you notice from the corner of your eye. Takes the zone fields (color, fill, rim, glow, gradient, noise).

Parameters:

- `o.n` (number?): Rings, 1..4.
- `o.dur` (number?): Seconds a ring takes from the centre to radius.
- `o.period` (number?): Repeat every period seconds, 0 once. A wave for one event: send it once, with ttl a bit over dur and a new id per event.
- `o.width` (number?): Ring width in world units; 0 is a share of the radius.

![fx.wave](../img/wave-repeat.webp)

```lua
fx.wave("demo.wave", pos, 450, {
  n = 3, dur = 1.2, period = 1.5,
  color = color(255, 204, 76, 230), fill = 0.1, glow = 40,
})
```

### `fx.arc(id, pos, radius, o) -> boolean`

A cone or an annular sector: a hit in front of a hero, a field of view, an ultimate's arc. Takes the zone fields and front.

Parameters:

- `o.dir` (number|Vector): Where it points: degrees or a direction Vector.
- `o.spread` (number?): Opening in degrees (90; 360 is a full turn).
- `o.inner` (number?): Inner radius: 0 is a pie, more is an annular sector.

> Note: Direction from a hero to a point: dir = target - me:position(). A second shape, inner = 330, spread = 206 with a gradient round it, is in the gallery.

![fx.arc](../img/arc-cone.webp)

```lua
fx.arc("demo.cone", pos, 700, {
  dir = 69, spread = 80,
  color = color(255, 115, 50, 230), glow = 40,
  front = { from = 0, to = 1, dur = 1 },
})
```

### `fx.mark(id, pos, radius, o) -> boolean`

A marker on the ground: a ward, a mine, a stack spot, a target.

Parameters:

- `o.style` (string?): "diamond", "cross", "ring" or "dot".
- `o.pulse` (number?): Seconds per ring running out to 2.3 radius; 0 none.
- `o.spin` (number?): Spin, degrees a second.

![fx.mark](../img/marks.webp)

```lua
local function mk(id, at, style, c, extra)
  local o = { style = style, color = c, fill = 0.5, edge = 0.3, glow = 20 }
  for k, v in pairs(extra or {}) do o[k] = v end
  fx.mark(id, at, 70, o)
end
mk("demo.m1", a, "diamond", color(255, 216, 76), { pulse = 1.2 })
mk("demo.m2", b, "cross", color(255, 76, 76), { spin = 34 })
mk("demo.m3", c, "ring", color(102, 204, 255))
mk("demo.m4", d, "dot", color(150, 255, 128), { pulse = 1.2 })
```

### `fx.line(id, from, to, o) -> boolean`

A line or a trapezoid: a projectile, a wave, a path. With front.band the front travels as a band, like the projectile in flight.

Parameters:

- `o.w0, o.w1` (number?): Width at the start and end, world units (100; w1 = w0). Different widths make a cone.
- `o.front` (table?): { from, to, dur, band, trail }: band is the width of a bright band at the front in world units, trail 0..1 a wake behind it.

![fx.line](../img/sonic-wave.webp)

```lua
fx.line("demo.line", from, to, {
  w0 = 200, w1 = 450, fill = 0.07, glow = 40,
  color = color(190, 100, 255, 230),
  front = { from = 0, to = 1, dur = 1.3, band = 110, trail = 0.1 },
})
```

### `fx.clear(id)`

Removes a world effect now, without waiting for its ttl.

### `fx.glow(x, y, w, h, o) -> boolean`

Light round a screen rect: an item that is ready, a dangerous buff, a button. On the left in the frame.

Parameters:

- `x, y, w, h` (number): The rect in screen pixels.
- `o` (table?): color, radius (corners, px), glow (px), glow_a, rim, fill, pulse (seconds a breath, 0 still), gradient.

![fx.glow](../img/screen-glow-wipe.webp)

```lua
function s.on_draw()
  fx.glow(x, y, 80, 80, { color = color(255, 204, 76), radius = 8,
    glow = 14, glow_a = 0.8, fill = 0.1, pulse = 1 })
end
```

### `fx.wipe(x, y, w, h, progress, o) -> boolean`

Dims the part of a cooldown still to go, clockwise from the top. On the right in the frame.

Parameters:

- `progress` (number): The part of the cooldown done, 0..1.
- `o` (table?): color (the hand on the edge), color2 (the dim, black), fill (0.55), radius.

![fx.wipe](../img/screen-glow-wipe.webp)

```lua
local cd = ab:cooldown()                  -- seconds left
local done = total > 0 and 1 - cd / total or 1
fx.wipe(x, y, 80, 80, done, { color = color(255, 255, 255), fill = 0.6 })
```

### `fx.spot(x, y, w, h, o) -> boolean`

Dims the whole screen around a rect: hints and tutorials.

Parameters:

- `o` (table?): color (the rim), color2 (the dim), fill (0.55), radius, feather (soft edge, px, 24), glow.

![fx.spot](../img/screen-spot.webp)

```lua
fx.spot(x, y, 520, 300, {
  color = color(128, 204, 255), radius = 12,
  feather = 30, fill = 0.55, glow = 10,
})
```

### `fx.on() -> boolean`

true while world effects go through the shader. false: the client has no renderer.world_fx or the call threw once (one warn line in the log), plain strokes until the session ends.

### `renderer.world_fx(id, kind, a, b, spec)`

The engine call under lib/fx. lib/fx adds the fallback strokes; without them a client with no shader draws nothing.

Parameters:

- `kind` (string): "circle", "ring", "line", "wave", "arc", "mark".
- `a, b` (Vector, number|Vector): Centre and radius; for line, start and end.
- `spec` (table?): The same fields as lib/fx; the fields of wave, arc and mark sit in a sub-table named after the kind: { arc = { dir, spread, inner } }.

> Note: An unknown field is logged once and the call does not throw. A typo in a field name quietly draws the default, so check the log.

### `renderer.fx(kind, x, y, w, h, spec)`

A screen effect, "glow", "wipe" or "spot", drawn in on_draw order with no HUD mask. An unknown kind throws.

### `renderer.fx_stats() -> table`

What the effects cost: gpu_ms (average), gpu_ms_max, px (shader pixels a frame), level (0 full, 1 no glow and noise, 2 plain strokes), drawn, fallback, over_budget, timer.

> Note: timer = false: the GPU gives no timestamps (some integrated ones), gpu_ms is 0 then and quality never steps down on its own; only the pixel budget holds.

### `renderer.fx_quality(level)`

"auto" (the default) or 0, 1, 2. Auto steps down when the 60-frame average passes 2 ms of GPU.

Example:

```lua
-- scripts/fx_zone/pack.json : { "version": "1.0.0", "name": "fx zone" }   (lib/fx ships with the client)
-- scripts/fx_zone/main.lua: a zone under every enemy hero within 1200, red when close
local fx = require("lib/fx")

local s = {}
function s.on_update()
  local me = client.local_hero()
  if not (me and me:valid()) then return end
  for _, h in ipairs(entities.heroes("enemy")) do
    if h:is_alive() and me:distance(h) < 1200 then
      local near = me:distance(h) < 600
      fx.zone("fx_zone." .. h:handle(), h:position(), 300, {
        color = near and color(255, 70, 60, 230) or color(255, 200, 60, 200),
        edge = 0.25, glow = 40,
        noise = near and { scale = 70, speed = 0.4, amount = 0.5 } or nil,
      })
    end
  end
end
return s
```

## ui

The menu. Controls are declared once at file scope, survive a hot reload, and give their value through :get().

Read first:

1. The first argument is "tab.group", split on the first dot; with no dot the control lands in the group named general.
2. A setting's key is "tab.group.label". Rename the label and every value saved under it is gone; for cosmetics there is c:caption().
3. For combo and listbox :get() answers a zero-based index: options[c:get() + 1].

### `ui.checkbox(group, label, default) -> Control`

A checkbox.

Parameters:

- `group` (string): "tab.group".
- `label` (string): The label, which is also part of the setting key.
- `default` (boolean): The value on a first run.

### `ui.slider_int(group, label, min, max, default, opts) -> Control`

An integer slider; ui.slider_float adds a decimals argument.

Parameters:

- `min, max` (number): The bounds.
- `opts` (table?): { unit = " ms", min_text = "Off", max_text = "Max" }.

### `ui.combo(group, label, items, default_index) -> Control`

A dropdown; ui.multiselect and ui.listbox work the same way.

Parameters:

- `items` (string[]): The options.
- `default_index` (number): A zero-based index.

### `ui.hotkey(group, label, key, mode) -> Control`

A key binding. :get() answers "held right now", :key() gives the code bound to it.

Parameters:

- `key` (number): The default virtual-key code.
- `mode` (string?): "hold", "toggle", "always" or "off".

### `ui.button(group, label, fn) -> Control`

A button. ui.color_picker, ui.textbox, ui.label and ui.separator sit next to it.

### `c:get()`

The current value; c:set(v) writes it.

### `c:on_change(fn) -> Control`

React to a change. Returns the control, so calls chain.

Parameters:

- `fn` (function): Called with no arguments — read the value with :get().

### `c:depend(other, expected, mode) -> Control`

Tie a control to another one.

Parameters:

- `other` (Control): The parent control.
- `expected` (number?): The value that keeps this one live, 1 by default.
- `mode` (string?): "grey" shows it greyed, "hide" takes it off the page.

### `ui.menu_open() -> boolean`

Whether the menu is open — what you gate your own overlay on.

Example:

```lua
local enabled = ui.checkbox("Draw.ESP", "Enemy circles", true)
local radius = ui.slider_int("Draw.ESP", "Radius", 100, 900, 400, { unit = " u" })

radius:depend(enabled)

local s = {}

function s.on_draw()
  if not enabled:get() then return end
  for _, h in ipairs(entities.heroes("enemy")) do
    if h:is_alive() then
      renderer.circle_3d(h:position(), radius:get(), color(255, 80, 80, 120))
    end
  end
end

return s
```

## ml

In-process ONNX, synchronous or on a worker thread. A model is an ordinary file next to the script; the core knows nothing about it.

Read first:

1. onnxruntime.dll has to sit next to evolve.dll. ml.available() says whether it does, ml.gpu_available() whether DirectML is there.
2. net:run is synchronous and costs 0.2-0.5 ms. Anything heavier goes to net:submit and comes back from net:poll a frame later.
3. history hands back raw world values. Normalising them is the script's job, not the buffer's.

### `ml.load(path, provider) -> Model|nil`

A model, cached by path and provider. nil on failure, with the reason in ml.last_error().

Parameters:

- `path` (string): The .onnx file.
- `provider` (string?): "cpu" by default, "gpu" or "auto".

### `net:run(input) -> Tensor|nil`

A synchronous run.

Parameters:

- `input` (Tensor|Tensor[]): One tensor, or a list matching the input count.

### `net:submit(input)`

An async run on a worker thread; net:poll() takes the result, net:busy() says it is still running.

### `ml.tensor(rows, cols) -> Tensor`

A zeroed tensor. Indices are 1-based: t:set(r, c, v), t:get(r, c), t:table().

Parameters:

- `rows` (number): Row count.
- `cols` (number?): Column count; without it you get a vector.

### `history.tensor(entity, frames) -> Tensor|nil`

A [frames, 11] motion buffer, zero-padded at the front. The channels are listed in history.CH.

Parameters:

- `entity` (Entity): Who to read.
- `frames` (number): How many frames of history, oldest first.

### `history.set_rate(hz)`

The rate of the shared buffer. history.track_all(true) widens it from heroes to every unit, which costs noticeably more.

Parameters:

- `hz` (number): The sampling rate, 20 by default.

## data

Files, settings, the log and JSON. What a script needs to survive a client restart.

Read first:

1. Keep your own files in fs.datadir() and find a package's siblings from fs.scriptdir(). Don't recover a path from the chunk name in an error: Lua truncates it at 60 characters.
2. For anything written all game long there is fs.append. A read-modify-write loop through fs.write is quadratic in the file size and loses everything if it dies mid-write.

### `log.info(msg)`

A line in evolve.log; log.warn and log.error sit next to it.

### `fs.read(name) -> string|nil`

Read a whole file; fs.exists and fs.listdir sit next to it.

Parameters:

- `name` (string): The file path.

### `fs.append(name, str)`

Append, creating the parent directory. How to keep a log across a match.

### `fs.datadir() -> string`

The client's data/ directory, already created. fs.scriptdir() gives the absolute path to scripts/.

### `config.write_int(key, value)`

The script's typed store: read_int, read_float, read_bool, read_string and their write pairs, plus config.has and config.delete.

Parameters:

- `key` (string): Your own key, unrelated to the menu.
- `value` (number): The value.

### `config.get(path)`

A menu control's value by path; config.set(path, v) writes it.

Parameters:

- `path` (string): "tab.group.label" — the same key config.export() uses.

> Note: It raises when the path names nothing, deliberately: otherwise a typo in the path silently looks like a setting that is off.

### `json.encode(value) -> string`

A table to a string; json.decode(str) goes back.

### `diag.errors() -> table[]`

Script errors, folded to one row per distinct failure: event, script, msg, traceback, count. diag.profile(), with the time each handler costs, sits next to it.
