# evolve Lua API 参考

[English](api.md) · [Русский](api.ru.md) · 中文

[官网文档](https://evolve-scripts.online/zh/docs)里的全部接口，合在一个文件里。这里没列出的函数，API 里就没有。

**目录:** [start](#start) · [packs](#packs) · [events](#events) · [entities](#entities) · [entity](#entity) · [abilities](#abilities) · [orders](#orders) · [renderer](#renderer) · [fx](#fx) · [ui](#ui) · [ml](#ml) · [data](#data)

## start

脚本是 scripts 文件夹里的一个 .lua 文件：在游戏菜单中，“设置 › 脚本 › 打开文件夹”会打开这个文件夹。脚本返回一个回调表，保存后会重新读取。Lua 5.4，所有脚本共用一个 VM，回调逐个执行。

先看这几条:

1. 在 on_draw 里绘制，在 on_update 里执行游戏操作。renderer.* 在帧外什么也画不出来，orders.* 在 on_draw 里调用会走错误的路径。
2. 从 entities.* 取到的实体只在当前帧有效：先检查 e:valid()，列表本身也要重新从 entities.* 获取。
3. 启动后的前 ~10 秒在进行 schema 遍历。位置、队伍和生命值可以立即读取；护甲、技能和 gamerules 在遍历结束前都返回 0。
4. client.local_hero() 为空时，所有按队伍的过滤都会把所有人当作敌人：先拿到英雄，再选目标。
5. 坐标使用 Source 世界单位：地图在 X 和 Y 上大约从 -8288 到 8288，一个点就是 vec(x, y, z)。

### `client.local_hero() -> Entity|nil`

本地玩家的英雄。进入比赛前为 nil。

### `client.screen_size() -> number, number`

窗口的宽度和高度，单位为像素。

### `client.cursor_world() -> Vector|nil`

光标下方的点，位于英雄所在的 z 平面上。

### `globals.curtime() -> number`

游戏时间，单位为秒。所有计时器都用这个时钟。

### `globals.tickcount() -> number`

客户端真实的 tick，30 Hz，单调递增。

> 注意: 游戏时间暂停时仍会继续计数。

### `vec(x, y, z) -> Vector`

一个点或一个方向。相关的还有 vec2、angle 和 color(r, g, b, a)，分量取值 0..255。

### `log.info(msg)`

向 evolve.log 写一行。脚本没有反应时，首先用它排查。

示例:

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

脚本包就是一个文件夹：pack.json、入口、模块、图片和数据。同一个文件夹放进 scripts/ 就能运行，上传到商店时也是把它压缩成 zip（作者后台 › 版本）。

先看这几条:

1. pack.json：version 必填（格式如 1.2.0），entry 是启动文件（默认 main.lua），name 是脚本列表中的名称，evolve 是它适配的版本。
2. 文件夹名就是脚本包名。模块从它开始加载：require("my_pack.lib.util") 读取 lib/util.lua。在商店中，文件夹以作品的 slug 命名。
3. 以 ./ 开头的路径指向你的脚本包文件夹：renderer.load_image("./art/icon.png")、菜单图标 "./art/…"、fs.read("./data/x.json")。不需要知道文件夹名。
4. 脚本包里可以放 .lua、图片 .png .jpg .bmp .tga .gif（每边最大 4096 px）和数据 .json .txt .md .csv。zip 最大 16 MB，最多 1500 个文件。
5. 上传时每个 .lua 都会被编译，每张图片和每个 json 都会被打开。回复会一次列出所有问题，带文件和行号，之后由管理员审阅版本。

### `renderer.load_image(path) -> number`

按路径加载图片："./art/x.png" 来自你自己的脚本包，"panorama/images/…" 来自游戏。返回句柄或 -1；按路径缓存。

> 注意: 在脚本加载时加载一次，不要每帧加载。脚本重新加载后，修改过的文件会自动生效。

### `renderer.load_image_bytes(bytes [, key]) -> number`

用脚本已经拿到的字节（fs.read、http）创建图片。按 key 缓存，没有 key 时按内容缓存。

示例:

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

回调。来自引擎线程的一切都会先缓冲，再由帧循环统一取出处理，所以处理函数和 on_update 在同一处运行，可以调用任何 API。

先看这几条:

1. 订阅有两种方式：从文件返回一个 { on_update = fn } 表，或者调用 events.register。两者都一直有效，直到脚本重新加载。
2. 事件数据只在回调内部有效：当场读取，不要把这张表留到以后再用。
3. 抛出错误的处理函数会被移除，并记录堆栈回溯；diag.errors() 会在客户端里显示它。

### `events.register(name, fn)`

订阅一个回调。

参数:

- `name` (string): 回调名，例如 "on_update"。
- `fn` (function): 处理函数。参数取决于事件。

### `"on_update"  fn()`

逻辑 tick，每帧一次。orders.* 和所有游戏逻辑都放在这里。

### `"on_draw"  fn()`

帧。renderer.* 只能在这里使用。

### `"on_game_event"  fn(name, data)`

任何原生事件：不能按名称单独订阅，所有事件都会送达。

参数:

- `name` (string): 引擎事件名，例如 "dota_player_gained_level"。
- `data` (table): 按名称给出事件的全部字段，在触发时截取快照。

> 注意: 由帧循环投递，最迟在触发后一帧送达，按触发顺序排列。

### `"on_key"  fn(vk, down)`

来自 wndproc 的原始按键。

参数:

- `vk` (number): Windows 虚拟键码。
- `down` (boolean): 按下或松开。

> 注意: 返回值会被忽略：脚本无法拦截游戏的按键。

### `"on_projectile"  fn(p)`

创建了一个追踪弹道。

参数:

- `p` (table): handle, source, target, ability, move_speed, is_attack, dodgeable, expire_time, max_impact_time。

> 注意: 其中的实体字段在投递时解析：在同一帧内死亡的单位会以 nil 送达。

### `"on_modifier_gained"  fn(npc, mod)`

出现了一个修饰器。与之配对的是 on_modifier_lost(npc, name)。

参数:

- `npc` (Entity): 获得它的单位。
- `mod` (table): name、stacks、duration 以及修饰器的其余字段。

### `"on_prepare_unit_orders"  fn(o)`

指令即将发往服务器。返回 false 可拦截它；o.synthetic 用来区分脚本发出的指令和玩家的点击。

参数:

- `o` (table): order, target, position, ability, unit, queue, issuer, synthetic。

> 注意: 唯一仍直接在游戏线程上执行的回调。引擎会等待 VM 2 ms，等不到就不经否决直接放行指令；这类情况可以用 events.veto_timeouts() 统计。

### `timers.after(sec, fn) -> number`

一次性计时器，返回它的 id。相关的还有 timers.every(sec, fn) 和 timers.clear(id)。

参数:

- `sec` (number): 从现在起经过多少秒游戏时间。
- `fn` (function): 要执行的函数。

### `events.dropped() -> number`

因队列已满而丢失的事件数。应保持为 0。

示例:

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

实体列表。快照每秒刷新约 20 次，userdata 经过驻留处理，所以实体可以直接用作表的键。

先看这几条:

1. 过滤器就是一个普通表：{ team = "enemy", alive = true, around = pos, radius = 600, class = "creep" }。class 按类名的子串匹配。
2. team 是字符串 "enemy" 或 "ally"，不是数字。
3. 地图上存活的野怪中，大约一半是营地预先生成的下一波：它们处于无敌状态，可以用 e:is_waiting_to_spawn() 过滤掉。

### `entities.all() -> Entity[]`

客户端快照中的所有实体。

### `entities.heroes(team) -> Entity[]`

英雄，可选只取一方。

参数:

- `team` (string?): "enemy"、"ally"，不传则返回全部。

### `entities.npcs(filter) -> Entity[]`

按过滤器筛选的单位：小兵、幻象、召唤单位、防御塔。

参数:

- `filter` (table?): team / alive / around / radius / class。

### `entities.in_radius(pos, radius, filter) -> Entity[]`

圆内的全部实体。

参数:

- `pos` (Vector): 圆心。
- `radius` (number): 半径，单位为世界单位。
- `filter` (table?): 与 npcs 相同的过滤器。

### `entities.closest(pos, filter) -> Entity|nil`

最近的单位，不包括你自己。

参数:

- `pos` (Vector): 测量的起点。
- `filter` (table?): 与 npcs 相同的过滤器。

### `entities.by_class(name) -> Entity[]`

精确匹配该类及其所有派生类，而不是按名称猜测。

参数:

- `name` (string): C++ 类，例如 "C_DOTA_BaseNPC_Tower"。

### `entities.trees() -> Entity[]`

树木。相关的还有 entities.runes() 和 entities.physical_items()（地上的物品）。

### `entities.get(index) -> Entity|nil`

按索引获取实体；entities.from_handle(h) 按句柄获取。

参数:

- `index` (number): 实体索引。

示例:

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

实体对象。英雄、小兵、技能和物品都是同一个类型，哪些方法有意义取决于它具体是什么。

先看这几条:

1. 先调用 e:valid()。已消失的实体会返回默认值，而不是报错。
2. 处于战争迷雾中的实体（e:is_dormant()）停留在最后一次被看到时的状态：位置、生命值和物品栏都是旧数据。
3. 用 e:handle() 作为表的键：索引会被复用，而句柄还带有序列号。

### `e:valid() -> boolean`

实体仍在游戏中。

### `e:position() -> Vector`

世界坐标位置。e:origin() 是同一个调用。

### `e:health() -> number`

当前生命值。相关的还有 max_health()、health_pct()（0..100）、mana() 和 mana_pct()。

### `e:is_alive() -> boolean`

是否存活。相关的还有 is_enemy()、is_ally()、is_illusion()、is_hero() 和 is_dormant()。

### `e:distance(target) -> number`

Distance in world units, in 3D (height counts). Flat: e:position():distance2d(p).

参数:

- `target` (Vector|Entity): 一个点或另一个实体。

### `e:ideal_speed() -> number`

精确的当前移动速度，已计入所有修饰器：鞋子、极速、减速、光环。

> 注意: e:move_speed() 是网络同步的基础属性，不含修饰器。计算移动要用 ideal_speed。

### `e:effective_bat() -> number`

计入修饰器后的基础攻击间隔，攻击时间线就是据此计算的。相关的还有 e:aps() 和 e:seconds_per_attack()。

### `e:is_stunned() -> boolean`

单位状态位。is_silenced、is_rooted、is_hexed、is_disarmed、is_magic_immune 和 is_invulnerable 的读取方式相同。

> 注意: 状态位只回答是或否，不带时间。还剩多久要从修饰器得出，而不是从状态位。

### `e:modifiers() -> table[]`

所有修饰器：name、class、stacks、duration、creation_time、die_time、ability、caster、parent、is_aura。

> 注意: parent 是身上带着这个状态的单位；对减益状态来说，它不是施法者。

### `e:has_modifier(name) -> boolean`

快速检查单个修饰器；e:get_modifier(name) 返回它的表。

参数:

- `name` (string): 内部名称，例如 "modifier_bloodseeker_thirst"。

### `e:handle() -> number`

完整的 32 位句柄：索引加序列号。可以安全地跨帧用作键。

### `e:visible_to_enemy() -> boolean`

敌方是否能看到你。对你自己的单位是可靠的。

## abilities

技能和物品也是实体，有各自的方法：冷却、魔法消耗、施法距离、施法前摇，以及背后的 KV 数据。

先看这几条:

1. 敌人的 ab:cooldown() 在他可见时才会收到，以 1 秒为步长变化。进入迷雾后保持最后看到的值，迷雾边缘可能出现一次错误的读数。ab:is_ready() 读的是同一个字段。别人技能上的 ab:cooldown_length()、ab:cast_point() 和 ab:special() 返回 0。考虑迷雾和已看到施法的剩余冷却，由 lib/enemy_cast 的 cooldown(unit, ab) 计算。
2. e:get_ability(name) 找不到时返回无效实体而不是 nil，并且每次调用都会扫描快照。只解析一次，存进局部变量。
3. 技能能否穿透黑皇杖，看 ab:immunity_type() == 1，而不是按名称猜。

### `hero:get_ability(name) -> Entity`

按名称获取技能。

参数:

- `name` (string): 内部名称，例如 "lion_impale"。

### `hero:abilities() -> Entity[]`

英雄的所有技能，按槽位顺序排列。

> 注意: 每次调用都会扫描快照：请缓存结果，不要在绘制循环里调用。

### `hero:get_item(slot) -> Entity`

槽位中的物品；hero:items() 返回整个物品栏。

参数:

- `slot` (number): 物品栏槽位，从零开始计数：0..5 是英雄身上的物品，之后是背包和储藏处。

### `ab:cooldown() -> number`

剩余冷却时间，单位为秒，0 表示就绪。

### `ab:is_ready() -> boolean`

等级大于零且冷却已结束。

### `ab:mana_cost() -> number`

当前等级的魔法消耗；ab:ability_level() 返回等级本身。

### `ab:cast_range() -> number`

施法距离，已计入所有加成。

### `ab:cast_point() -> number`

施法前摇，单位为秒，即从下达指令到生效之间的延迟。

### `ab:special(key, level) -> number`

技能数据中的任意数值，已计入天赋和阿哈利姆神杖。

参数:

- `key` (string): AbilityValues 中的键，例如 lion_impale 的 "duration"。键名以技能数据为准，不要靠猜。
- `level` (number?): 等级；-1 或不传表示当前等级。

> 注意: 未学习的技能按当前等级会返回 0，请显式传入等级：ab:special("duration", 0)。

### `ab:immunity_type() -> number|nil`

0 无，1 对敌方穿透，2 不穿透，3 和 4 对友方同理。

> 注意: nil 表示“没能读取”，这和 0 不是一回事。

### `ab:dispellable_type() -> number|nil`

0 无，1 强驱散，2 基础驱散，3 否。

### `it:item_charges() -> number`

物品充能：魔瓶、魔杖、影之灵龛。技能的充能则用 ab:charges()。

示例:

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

真正的引擎指令，走的是和鼠标点击相同的路径。在帧内发送，放在 on_update 里。

先看这几条:

1. 每个指令都有一个可选的末尾参数 queue：orders.move_to(pos, true) 会像按住 Shift 点击一样加入队列。
2. 来自其他线程的指令（GC 回调、网络钩子、你自己的线程）必须先缓冲，再从 on_update 发出。在其他线程调用引擎会让客户端在互斥锁上死锁。
3. 每帧发一次指令并不会更快，只是在刷指令：服务器只执行最后一条，而且指令流在录像里看得见。

### `orders.move_to(pos, queue)`

移动指令。相关的还有 attack_move(pos) 和 move_to_target(entity)。

参数:

- `pos` (Vector): 要走到的位置。
- `queue` (boolean?): 排入队列，而不是替换。

### `orders.attack(target, queue)`

攻击一个目标。

参数:

- `target` (Entity): 要攻击的目标。
- `queue` (boolean?): 排入队列。

### `orders.cast_target(ability, target, queue)`

对单位施法。

参数:

- `ability` (Entity): 技能或物品。
- `target` (Entity): 施法目标。
- `queue` (boolean?): 排入队列。

### `orders.cast_position(ability, pos, queue)`

对地点施法。

参数:

- `ability` (Entity): 技能或物品。
- `pos` (Vector): 施法的目标点。
- `queue` (boolean?): 排入队列。

### `orders.cast_no_target(ability, queue)`

无目标施法；cast_toggle(ability) 切换开关类技能。

参数:

- `ability` (Entity): 技能或物品。
- `queue` (boolean?): 排入队列。

### `orders.use_item(item, target)`

使用物品。

参数:

- `item` (Entity): 物品栏中的物品。
- `target` (Entity|Vector?): 目标或地点，如果该物品需要的话。

### `orders.stop()`

停止；orders.hold() 为原地不动。

### `orders.unit_move_to(unit, pos, queue)`

给受控单位而不是你的英雄下达的指令；unit_attack 用法相同。

参数:

- `unit` (Entity): 执行指令的单位：召唤单位、信使、第二个米波。
- `pos` (Vector): 要走到的位置。
- `queue` (boolean?): 排入队列。

### `orders.raw(type, opts)`

完整的 dotaUnitOrder_t 指令集，用于具名调用覆盖不到的情况。

参数:

- `type` (number): orders.types 中的指令代码。
- `opts` (table): target, position, ability, unit, queue, issuer, show_effects。

## renderer

基于 d3d11 的即时模式渲染器。在 on_draw 中绘制的内容只存在一帧；世界图元也可以改为只注册一次，由 C++ 负责重新投影。

先看这几条:

1. 颜色为 color(r, g, b, a)，取值 0..255。文本绘制和测量的第一个参数是字体；全局的 font_default 已经准备好。
2. world_to_screen 返回三个值，第三个表示“这个点到底在不在屏幕上”。不检查它，你身后的东西会被镜像画出来。
3. 字体要提前预热：图集重建前取到的度量是 47px 的后备字体，据此计算的排版会出错。

### `renderer.world_to_screen(pos) -> number, number, boolean`

投影结果：x、y 以及是否在屏幕上。

参数:

- `pos` (Vector): 世界坐标中的点。

### `renderer.text(font, x, y, col, str, align, shadow)`

在屏幕上绘制文本；renderer.measure_text(font, str) 返回它的宽度和高度。

参数:

- `font` (Font): 字体；用全局的 font_default 即可。
- `x, y` (number): 屏幕坐标。
- `col` (Color): 颜色。
- `str` (string): 文本。
- `align` (string?): 由 "c"（居中）、"r"（靠右）、"v"（垂直）组合而成。
- `shadow` (boolean?): 在文本下方加阴影。

### `renderer.load_font(name, size, weight, flags) -> Font`

按参数缓存的字体，重复调用是安全的。

参数:

- `name` (string): 系统字体名称。
- `size` (number): 字号，单位为像素。
- `weight` (number?): 字重。
- `flags` (number?): 样式标志。

### `renderer.line(x1, y1, x2, y2, col, thick)`

线段。相关的还有 rect、rect_outline、rounded_rect、triangle、poly 和 gradient。

### `renderer.circle_filled(x, y, r, col, segs)`

屏幕上的实心圆；renderer.circle 绘制轮廓。

### `renderer.circle_3d(center, radius, col, segs, thick)`

地面上的圆环，和游戏自带的范围指示器一样。

参数:

- `center` (Vector): 世界坐标中的圆心。
- `radius` (number): 半径，单位为世界单位。

### `renderer.load_image(path) -> Image`

图片；用 renderer.image(handle, x, y, w, h, tint) 绘制。

参数:

- `path` (string): 磁盘上的文件，或游戏自带的 panorama 资源。

### `renderer.world_circle(id, center, radius, col, opts)`

注册后由 C++ 接管的世界图形：在 tick 中注册，之后每帧重新投影。相关的还有 world_line、world_poly、world_text、world_image 和 world_clear。

参数:

- `id` (string): 图形的 id：相同的字符串会替换之前的图形。
- `center` (Vector): 中心。
- `radius` (number): 半径，单位为世界单位。
- `col` (Color): 颜色。
- `opts` (table?): ttl（默认 0.25 s）、thickness、segments、filled、layer。

> 注意: 注册不等于绘制：在 on_update 中调用即可，它会显示在 on_draw 所画内容的下层。

示例:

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

先看这几条:

1. World calls (zone, wave, arc, mark, line) are retained like renderer.world_circle: an id, alive for ttl seconds (0.25 by default). Send them every tick from on_update or give a ttl. The same id replaces the previous effect, so start ids with your script's name.
2. Screen calls (glow, wipe, spot) draw at once: call them from on_draw every frame.
3. Radius, line width and glow of world effects are world units, rim is pixels. Colour is color(r, g, b, a), 0..255; its alpha scales the whole effect.
4. A call returns true when the shader drew the effect and false when the same outline was drawn as plain strokes: the client has no shader, the frame passed the 3 Mpx budget or quality is down to 2. You don't need to branch on it.
5. Effects draw over units and the ground and fade out under dota's HUD and evolve's panels. They never go under units: particles do that.
6. Cost in game on an RTX 5070 at 1080p: 12 zones take 0.03 ms of GPU a frame, 20 mixed effects 0.08 ms. Your own numbers: renderer.fx_stats(). spot dims the whole screen and counts against the 3 Mpx budget in full: next to large zones it draws as an outline.

### `fx.zone(id, pos, radius, o) -> boolean`

A round zone: fill rising toward the edge, a thin rim, a glow outward. front = { from, to, dur } runs a front across it from share from of the radius to to over dur seconds.

参数:

- `id` (string): The effect's name; the same id replaces the previous one.
- `pos` (Vector): 世界坐标中的圆心。
- `radius` (number): 半径，单位为世界单位。
- `o` (table?): color, fill (0.12), edge (0.16), rim (1.5 px), glow (0), glow_a (0.45), add (0..1, light instead of fill), front, gradient, noise, ttl (0.25 s), layer, prio. A field set to nil is off: noise = near and {...} or nil.

> 注意: The front starts when the id is first sent and does not restart while you keep sending the same id. A new cast wants a new id or front.t0 = globals.realtime().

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

参数:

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

参数:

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

参数:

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

参数:

- `o.dir` (number|Vector): Where it points: degrees or a direction Vector.
- `o.spread` (number?): Opening in degrees (90; 360 is a full turn).
- `o.inner` (number?): Inner radius: 0 is a pie, more is an annular sector.

> 注意: Direction from a hero to a point: dir = target - me:position(). A second shape, inner = 330, spread = 206 with a gradient round it, is in the gallery.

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

参数:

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

参数:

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

参数:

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

参数:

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

参数:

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

参数:

- `kind` (string): "circle", "ring", "line", "wave", "arc", "mark".
- `a, b` (Vector, number|Vector): Centre and radius; for line, start and end.
- `spec` (table?): The same fields as lib/fx; the fields of wave, arc and mark sit in a sub-table named after the kind: { arc = { dir, spread, inner } }.

> 注意: An unknown field is logged once and the call does not throw. A typo in a field name quietly draws the default, so check the log.

### `renderer.fx(kind, x, y, w, h, spec)`

A screen effect, "glow", "wipe" or "spot", drawn in on_draw order with no HUD mask. An unknown kind throws.

### `renderer.fx_stats() -> table`

What the effects cost: gpu_ms (average), gpu_ms_max, px (shader pixels a frame), level (0 full, 1 no glow and noise, 2 plain strokes), drawn, fallback, over_budget, timer.

> 注意: timer = false: the GPU gives no timestamps (some integrated ones), gpu_ms is 0 then and quality never steps down on its own; only the pixel budget holds.

### `renderer.fx_quality(level)`

"auto" (the default) or 0, 1, 2. Auto steps down when the 60-frame average passes 2 ms of GPU.

示例:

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

菜单。控件在文件顶层声明一次，热重载后依然保留，通过 :get() 读取值。

先看这几条:

1. 第一个参数是 "选项卡.分组"，按第一个点拆分；没有点时，控件会放进名为 general 的分组。
2. 设置的键是 "选项卡.分组.标签"。改了标签，保存在它下面的值就全部丢失；只改显示文字请用 c:caption()。
3. 对于 combo 和 listbox，:get() 返回从零开始的索引：options[c:get() + 1]。

### `ui.checkbox(group, label, default) -> Control`

复选框。

参数:

- `group` (string): "选项卡.分组"。
- `label` (string): 标签，同时也是设置键的一部分。
- `default` (boolean): 首次运行时的值。

### `ui.slider_int(group, label, min, max, default, opts) -> Control`

整数滑块；ui.slider_float 多一个小数位数参数。

参数:

- `min, max` (number): 上下限。
- `opts` (table?): { unit = " ms", min_text = "Off", max_text = "Max" }。

### `ui.combo(group, label, items, default_index) -> Control`

下拉列表；ui.multiselect 和 ui.listbox 用法相同。

参数:

- `items` (string[]): 选项。
- `default_index` (number): 从零开始的索引。

### `ui.hotkey(group, label, key, mode) -> Control`

按键绑定。:get() 表示“此刻是否按住”，:key() 返回绑定的键码。

参数:

- `key` (number): 默认的虚拟键码。
- `mode` (string?): "hold"、"toggle"、"always" 或 "off"。

### `ui.button(group, label, fn) -> Control`

按钮。相关的还有 ui.color_picker、ui.textbox、ui.label 和 ui.separator。

### `c:get()`

当前值；c:set(v) 用于写入。

### `c:on_change(fn) -> Control`

响应值的变化。返回控件本身，因此可以链式调用。

参数:

- `fn` (function): 调用时不带参数，值请用 :get() 读取。

### `c:depend(other, expected, mode) -> Control`

让一个控件依附于另一个控件。

参数:

- `other` (Control): 父控件。
- `expected` (number?): 使当前控件保持可用的值，默认为 1。
- `mode` (string?): "grey" 显示为灰色，"hide" 从页面上移除。

### `ui.menu_open() -> boolean`

菜单是否打开，可以据此隐藏你自己叠加绘制的内容。

示例:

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

在游戏进程内运行 ONNX，可同步执行，也可在工作线程上执行。模型就是脚本旁边的一个普通文件，核心对它一无所知。

先看这几条:

1. onnxruntime.dll 必须放在 evolve.dll 旁边。ml.available() 告诉你它是否存在，ml.gpu_available() 告诉你 DirectML 是否可用。
2. net:run 是同步的，耗时 0.2-0.5 ms。更重的模型交给 net:submit，下一帧再通过 net:poll 取回结果。
3. history 返回原始的世界数值。归一化由脚本负责，而不是缓冲区。

### `ml.load(path, provider) -> Model|nil`

按路径和 provider 缓存的模型。失败时返回 nil，原因见 ml.last_error()。

参数:

- `path` (string): .onnx 文件。
- `provider` (string?): 默认 "cpu"，也可以是 "gpu" 或 "auto"。

### `net:run(input) -> Tensor|nil`

同步运行。

参数:

- `input` (Tensor|Tensor[]): 一个张量，或与输入数量一致的列表。

### `net:submit(input)`

在工作线程上异步运行；net:poll() 取回结果，net:busy() 表示仍在计算。

### `ml.tensor(rows, cols) -> Tensor`

全零张量。索引从 1 开始：t:set(r, c, v)、t:get(r, c)、t:table()。

参数:

- `rows` (number): 行数。
- `cols` (number?): 列数；不传则得到一个向量。

### `history.tensor(entity, frames) -> Tensor|nil`

[frames, 11] 的运动缓冲区，前端用零填充。各通道列在 history.CH 中。

参数:

- `entity` (Entity): 要读取的单位。
- `frames` (number): 历史帧数，从旧到新排列。

### `history.set_rate(hz)`

共享缓冲区的采样频率。history.track_all(true) 会把范围从英雄扩大到所有单位，开销明显更高。

参数:

- `hz` (number): 采样频率，默认 20。

## data

文件、设置、日志和 JSON。脚本在客户端重启后延续状态所需的一切。

先看这几条:

1. 你自己的文件放在 fs.datadir()，同一个包里的其他文件从 fs.scriptdir() 查找。不要从报错里的 chunk 名还原路径：Lua 会把它截断到 60 个字符。
2. 整局都在写入的内容请用 fs.append。通过 fs.write 做“读取-修改-写入”循环，耗时随文件大小呈平方增长，写到一半出错还会丢失全部内容。

### `log.info(msg)`

向 evolve.log 写一行；相关的还有 log.warn 和 log.error。

### `fs.read(name) -> string|nil`

读取整个文件；相关的还有 fs.exists 和 fs.listdir。

参数:

- `name` (string): 文件路径。

### `fs.append(name, str)`

追加写入，会自动创建父目录。在比赛过程中持续记录日志就用它。

### `fs.datadir() -> string`

客户端的 data/ 目录，已经创建好。fs.scriptdir() 返回 scripts/ 的绝对路径。

### `config.write_int(key, value)`

脚本的类型化存储：read_int、read_float、read_bool、read_string 及对应的 write 方法，另有 config.has 和 config.delete。

参数:

- `key` (string): 你自己的键，与菜单无关。
- `value` (number): 值。

### `config.get(path)`

按路径读取菜单控件的值；config.set(path, v) 用于写入。

参数:

- `path` (string): "选项卡.分组.标签"，与 config.export() 使用的键相同。

> 注意: 路径不存在时会抛出错误，这是有意为之：否则路径里的拼写错误会悄无声息地表现为一个关闭的设置。

### `json.encode(value) -> string`

把表转成字符串；json.decode(str) 做反向转换。

### `diag.errors() -> table[]`

脚本错误，每种不同的故障合并为一行：event、script、msg、traceback、count。相关的还有 diag.profile()，它给出每个处理函数的耗时。
