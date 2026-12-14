# Справочник Lua API evolve

[English](api.md) · Русский · [中文](api.zh.md)

Все вызовы из [документации на сайте](https://evolve-scripts.online/ru/docs) одним файлом. Чего здесь нет, того в API нет.

**Разделы:** [start](#start) · [packs](#packs) · [events](#events) · [entities](#entities) · [entity](#entity) · [abilities](#abilities) · [orders](#orders) · [renderer](#renderer) · [fx](#fx) · [ui](#ui) · [ml](#ml) · [data](#data)

## start

Скрипт — это файл .lua в папке scripts: в меню игры её открывает Настройки › Скрипты › «Открыть папку». Он возвращает таблицу колбэков и перечитывается при сохранении. Lua 5.4, одна общая VM на все скрипты, колбэки вызываются по очереди.

Сначала прочитай:

1. Рисуй в on_draw, играй в on_update. renderer.* вне кадра ничего не нарисует, orders.* внутри on_draw уйдут не тем путём.
2. Сущность из entities.* годится на один кадр: сначала e:valid(), а сам список бери заново через entities.*.
3. Первые ~10 секунд после запуска идёт обход схемы. Позиция, команда и здоровье читаются сразу, броня, способности и gamerules до конца обхода отдают 0.
4. Пока client.local_hero() пустой, фильтры по команде считают врагом всех подряд — сначала герой, потом таргетинг.
5. Координаты — мировые юниты Source: карта примерно от -8288 до 8288 по X и Y, точка это vec(x, y, z).

### `client.local_hero() -> Entity|nil`

Герой локального игрока. nil, пока ты не в матче.

### `client.screen_size() -> number, number`

Ширина и высота окна в пикселях.

### `client.cursor_world() -> Vector|nil`

Точка под курсором на z-плоскости героя.

### `globals.curtime() -> number`

Игровое время в секундах. Часы для любых таймеров.

### `globals.tickcount() -> number`

Настоящий тик клиента, 30 Гц, монотонный.

> Учти: Продолжает идти, когда игровое время на паузе.

### `vec(x, y, z) -> Vector`

Точка или направление. Рядом vec2, angle и color(r, g, b, a) — все компоненты 0..255.

### `log.info(msg)`

Строка в evolve.log. Первый инструмент, когда скрипт молчит.

Пример:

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

Пак — это папка: pack.json, точка входа, модули, картинки и данные. Одна и та же папка работает брошенной в scripts/ и её же вы загружаете в магазин zip-архивом (Кабинет автора › Версии).

Сначала прочитай:

1. pack.json: version обязательна (вида 1.2.0), entry — файл входа (по умолчанию main.lua), name — имя в списке скриптов, evolve — сборка, под которую написан пак.
2. Имя папки — имя пака. Модули грузятся от него: require("my_pack.lib.util") читает lib/util.lua. В магазине папка называется по слагу листинга.
3. Путь с ./ — это папка вашего пака: renderer.load_image("./art/icon.png"), иконки меню "./art/…", fs.read("./data/x.json"). Имя папки знать не нужно.
4. В паке можно .lua, картинки .png .jpg .bmp .tga .gif (до 4096 px по стороне) и данные .json .txt .md .csv. Zip до 16 МБ, до 1500 файлов.
5. При загрузке каждый .lua компилируется, каждая картинка и json открываются. Ответ перечисляет все ошибки сразу, с файлом и строкой, а версию потом читает админ.

### `renderer.load_image(path) -> number`

Картинка по пути: "./art/x.png" из своего пака, "panorama/images/…" из игры. Возвращает хэндл или -1; кэшируется по пути.

> Учти: Грузите один раз при загрузке скрипта, не каждый кадр. После перезагрузки скриптов изменённый файл подхватывается сам.

### `renderer.load_image_bytes(bytes [, key]) -> number`

Картинка из байтов, которые скрипт уже держит (fs.read, http). Кэш по key, без него по содержимому.

Пример:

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

Колбэки. Всё, что приходит из потоков движка, буферизуется и разбирается с пампа кадра — обработчик выполняется рядом с on_update, поэтому в нём можно звать любой вызов API.

Сначала прочитай:

1. Два способа подписаться: вернуть из файла таблицу { on_update = fn } или позвать events.register. Оба живут до перезагрузки скрипта.
2. Данные события валидны только внутри колбэка — разбирай сразу, не складывай таблицу «на потом».
3. Обработчик, который бросил, отцепляется и пишет трейс; diag.errors() показывает его в клиенте.

### `events.register(name, fn)`

Подписка на колбэк.

Параметры:

- `name` (string): Имя колбэка, например "on_update".
- `fn` (function): Обработчик. Аргументы зависят от события.

### `"on_update"  fn()`

Логический тик, каждый кадр. Место для orders.* и всей игровой логики.

### `"on_draw"  fn()`

Кадр. renderer.* работает здесь и только здесь.

### `"on_game_event"  fn(name, data)`

Любое нативное событие: подписки на конкретные имена нет, приходит всё.

Параметры:

- `name` (string): Имя события движка, например "dota_player_gained_level".
- `data` (table): Все поля события по именам, снятые в момент срабатывания.

> Учти: Приезжает с пампа кадра, не позже чем через кадр после срабатывания, в порядке возникновения.

### `"on_key"  fn(vk, down)`

Сырая клавиша из wndproc.

Параметры:

- `vk` (number): Код клавиши Windows.
- `down` (boolean): Нажатие или отпускание.

> Учти: Возврат игнорируется: скрипт не может съесть клавишу у игры.

### `"on_projectile"  fn(p)`

Создан tracking-снаряд.

Параметры:

- `p` (table): handle, source, target, ability, move_speed, is_attack, dodgeable, expire_time, max_impact_time.

> Учти: Сущности внутри резолвятся в момент доставки: тот, кто умер в этом же кадре, придёт как nil.

### `"on_modifier_gained"  fn(npc, mod)`

Появился модификатор. Пара к нему — on_modifier_lost(npc, name).

Параметры:

- `npc` (Entity): Кому повесили.
- `mod` (table): name, stacks, duration и остальные поля модификатора.

### `"on_prepare_unit_orders"  fn(o)`

Приказ уходит на сервер. Верни false, чтобы отменить его; o.synthetic отделяет приказ скрипта от клика человека.

Параметры:

- `o` (table): order, target, position, ability, unit, queue, issuer, synthetic.

> Учти: Единственный колбэк, который выполняется прямо на игровом потоке. Движок ждёт VM 2 мс и, не дождавшись, пропускает приказ без вето — считай это в events.veto_timeouts().

### `timers.after(sec, fn) -> number`

Одноразовый таймер, возвращает id. Рядом timers.every(sec, fn) и timers.clear(id).

Параметры:

- `sec` (number): Через сколько секунд игрового времени.
- `fn` (function): Что выполнить.

### `events.dropped() -> number`

Сколько событий потеряно из-за переполненной очереди. Должно быть 0.

Пример:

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

Списки сущностей. Снимок обновляется примерно 20 раз в секунду, userdata интернируется — сущность можно класть ключом в таблицу.

Сначала прочитай:

1. Фильтр — обычная таблица: { team = "enemy", alive = true, around = pos, radius = 600, class = "creep" }. Поле class сравнивается подстрокой имени класса.
2. team — строка "enemy" или "ally", не число.
3. Половина живых нейтралов на карте — это заранее заспавненная следующая волна лагеря: она неуязвима и отсеивается через e:is_waiting_to_spawn().

### `entities.all() -> Entity[]`

Все сущности из снимка клиента.

### `entities.heroes(team) -> Entity[]`

Герои, при желании только одной стороны.

Параметры:

- `team` (string?): "enemy", "ally" или ничего — тогда все.

### `entities.npcs(filter) -> Entity[]`

Юниты по фильтру: крипы, иллюзии, саммоны, вышки.

Параметры:

- `filter` (table?): team / alive / around / radius / class.

### `entities.in_radius(pos, radius, filter) -> Entity[]`

Всё, что стоит в круге.

Параметры:

- `pos` (Vector): Центр круга.
- `radius` (number): Радиус в мировых юнитах.
- `filter` (table?): Тот же фильтр, что у npcs.

### `entities.closest(pos, filter) -> Entity|nil`

Ближайший юнит, себя не считает.

Параметры:

- `pos` (Vector): Откуда мерить.
- `filter` (table?): Тот же фильтр, что у npcs.

### `entities.by_class(name) -> Entity[]`

Точное совпадение класса и всех наследников — не угадывание по имени.

Параметры:

- `name` (string): Класс C++, например "C_DOTA_BaseNPC_Tower".

### `entities.trees() -> Entity[]`

Деревья. Рядом entities.runes() и entities.physical_items() — предметы, лежащие на земле.

### `entities.get(index) -> Entity|nil`

Сущность по индексу; entities.from_handle(h) — по хэндлу.

Параметры:

- `index` (number): Индекс сущности.

Пример:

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

Объект сущности. Один и тот же тип для героя, крипа, способности и предмета — набор осмысленных методов зависит от того, что это.

Сначала прочитай:

1. Первым делом e:valid(). Исчезнувшая сущность отвечает дефолтами, а не ошибкой.
2. Сущность в тумане (e:is_dormant()) заморожена на последнем виденном состоянии: позиция, здоровье и инвентарь у неё старые.
3. Ключом в таблице держи e:handle() — индекс переиспользуется, хэндл несёт ещё и серийный номер.

### `e:valid() -> boolean`

Сущность ещё есть в игре.

### `e:position() -> Vector`

Мировая позиция. Синоним e:origin().

### `e:health() -> number`

Текущее здоровье. Рядом max_health(), health_pct() (0..100), mana(), mana_pct().

### `e:is_alive() -> boolean`

Жив. Рядом is_enemy(), is_ally(), is_illusion(), is_hero(), is_dormant().

### `e:distance(target) -> number`

Расстояние в мировых юнитах, в 3D (с высотой). На плоскости: e:position():distance2d(p).

Параметры:

- `target` (Vector|Entity): Точка или другая сущность.

### `e:ideal_speed() -> number`

Точная текущая скорость со всеми модификаторами: ботинки, хаст, слоу, ауры.

> Учти: e:move_speed() — это базовая характеристика из сети, без модификаторов. Для движения нужен ideal_speed.

### `e:effective_bat() -> number`

Базовое время атаки с учётом модификаторов — то, из чего считается таймлайн атаки. Рядом e:aps() и e:seconds_per_attack().

### `e:is_stunned() -> boolean`

Бит состояния юнита. Тем же способом читаются is_silenced, is_rooted, is_hexed, is_disarmed, is_magic_immune, is_invulnerable.

> Учти: Биты отвечают «да или нет» и не несут часов. Сколько осталось — считается по модификаторам, не по биту.

### `e:modifiers() -> table[]`

Все модификаторы: name, class, stacks, duration, creation_time, die_time, ability, caster, parent, is_aura.

> Учти: parent — тот, на ком висит бафф, и для дебаффа это не кастер.

### `e:has_modifier(name) -> boolean`

Быстрая проверка одного модификатора; e:get_modifier(name) вернёт его таблицу.

Параметры:

- `name` (string): Внутреннее имя, например "modifier_bloodseeker_thirst".

### `e:handle() -> number`

Полный 32-битный хэндл: индекс и серийный номер. Безопасный ключ между кадрами.

### `e:visible_to_enemy() -> boolean`

Видит ли тебя противник. Надёжно для своих же юнитов.

## abilities

Способности и предметы — тоже сущности, со своими методами: кулдаун, мана, дальность, каст-пойнт и данные из KV.

Сначала прочитай:

1. У врага ab:cooldown() приходит, пока он виден, и меняется шагом в 1 с. В тумане остаётся последнее увиденное значение, на границе тумана бывает один ложный тик. ab:is_ready() читает то же поле. ab:cooldown_length(), ab:cast_point() и ab:special() на чужой способности дают 0. Остаток с учётом тумана и увиденных кастов считает lib/enemy_cast: cooldown(unit, ab).
2. e:get_ability(name) при промахе возвращает невалидную сущность, а не nil, и каждый вызов сканирует снимок. Резолвь один раз и держи в локальной переменной.
3. Пробивает ли спелл BKB, решает ab:immunity_type() == 1, а не догадка по названию.

### `hero:get_ability(name) -> Entity`

Способность по имени.

Параметры:

- `name` (string): Внутреннее имя, например "lion_impale".

### `hero:abilities() -> Entity[]`

Все способности героя в порядке слотов.

> Учти: Сканирует снимок на каждый вызов — кэшируй, а не зови в цикле отрисовки.

### `hero:get_item(slot) -> Entity`

Предмет в слоте; hero:items() отдаёт весь инвентарь.

Параметры:

- `slot` (number): Слот инвентаря, считая с нуля: 0..5 — то, что на герое, дальше рюкзак и стэш.

### `ab:cooldown() -> number`

Остаток кулдауна в секундах, 0 — готово.

### `ab:is_ready() -> boolean`

Уровень выше нуля и кулдаун истёк.

### `ab:mana_cost() -> number`

Стоимость на текущем уровне; ab:ability_level() — сам уровень.

### `ab:cast_range() -> number`

Дальность каста со всеми бонусами.

### `ab:cast_point() -> number`

Каст-пойнт в секундах — задержка между приказом и срабатыванием.

### `ab:special(key, level) -> number`

Любое число из данных способности, с талантами и аганимом.

Параметры:

- `key` (string): Ключ из AbilityValues, например "duration" у lion_impale. Список ключей — в данных способности, не на глаз.
- `level` (number?): Уровень; -1 или ничего — текущий.

> Учти: У неизученной способности текущий уровень даёт 0 — передавай уровень явно: ab:special("duration", 0).

### `ab:immunity_type() -> number|nil`

0 никак, 1 пробивает по врагам, 2 не пробивает, 3 и 4 — то же для союзников.

> Учти: nil означает «не смогли прочитать», и это не то же самое, что 0.

### `ab:dispellable_type() -> number|nil`

0 не диспеллится, 1 сильный диспелл, 2 обычный, 3 нет.

### `it:item_charges() -> number`

Заряды предмета: бутылка, вэнд, урна. У способностей заряды считает ab:charges().

Пример:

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

Настоящие приказы движка — тот же путь, которым идёт клик мышью. Отправляй их с кадра, из on_update.

Сначала прочитай:

1. У каждого приказа есть необязательный последний аргумент queue: orders.move_to(pos, true) встанет в очередь как шифт-клик.
2. Приказ из чужого потока (колбэк GC, сетевой хук, свой поток) обязан лечь в буфер и уйти уже из on_update. Вызов движка из чужого потока вешает клиент на мьютексе.
3. Приказ каждый кадр — это не «быстрее», а спам: сервер обрабатывает последний, а поток приказов виден в реплее.

### `orders.move_to(pos, queue)`

Приказ на движение. Рядом attack_move(pos) и move_to_target(entity).

Параметры:

- `pos` (Vector): Куда идти.
- `queue` (boolean?): Поставить в очередь вместо замены.

### `orders.attack(target, queue)`

Атака по цели.

Параметры:

- `target` (Entity): Кого атаковать.
- `queue` (boolean?): Поставить в очередь.

### `orders.cast_target(ability, target, queue)`

Каст по юниту.

Параметры:

- `ability` (Entity): Способность или предмет.
- `target` (Entity): Цель каста.
- `queue` (boolean?): Поставить в очередь.

### `orders.cast_position(ability, pos, queue)`

Каст по точке.

Параметры:

- `ability` (Entity): Способность или предмет.
- `pos` (Vector): Точка каста.
- `queue` (boolean?): Поставить в очередь.

### `orders.cast_no_target(ability, queue)`

Каст без цели; cast_toggle(ability) переключает тогл.

Параметры:

- `ability` (Entity): Способность или предмет.
- `queue` (boolean?): Поставить в очередь.

### `orders.use_item(item, target)`

Применить предмет.

Параметры:

- `item` (Entity): Предмет из инвентаря.
- `target` (Entity|Vector?): Цель или точка, если предмет их требует.

### `orders.stop()`

Остановка; orders.hold() — держать позицию.

### `orders.unit_move_to(unit, pos, queue)`

Приказ не своему герою, а подконтрольному юниту; так же устроен unit_attack.

Параметры:

- `unit` (Entity): Кем приказываем: саммон, курьер, второй мипо.
- `pos` (Vector): Куда идти.
- `queue` (boolean?): Поставить в очередь.

### `orders.raw(type, opts)`

Полный набор dotaUnitOrder_t, если нужного именованного вызова нет.

Параметры:

- `type` (number): Код приказа из orders.types.
- `opts` (table): target, position, ability, unit, queue, issuer, show_effects.

## renderer

Immediate-рендер на d3d11. Всё, что нарисовано в on_draw, живёт один кадр; мировые примитивы можно вместо этого зарегистрировать один раз, и их перепроецирует C++.

Сначала прочитай:

1. Цвет — color(r, g, b, a), 0..255. Текст и измерение принимают шрифт первым аргументом, глобальный font_default уже готов.
2. world_to_screen возвращает три значения, и третье — «точка вообще на экране». Без этой проверки объекты за спиной рисуются зеркально.
3. Шрифт грей заранее: метрики до перестройки атласа отдают фолбэк на 47 пикселей, и вёрстка по ним разъедется.

### `renderer.world_to_screen(pos) -> number, number, boolean`

Проекция точки: x, y и признак того, что она на экране.

Параметры:

- `pos` (Vector): Мировая точка.

### `renderer.text(font, x, y, col, str, align, shadow)`

Текст на экране; renderer.measure_text(font, str) вернёт его ширину и высоту.

Параметры:

- `font` (Font): Шрифт; годится глобальный font_default.
- `x, y` (number): Экранные координаты.
- `col` (Color): Цвет.
- `str` (string): Текст.
- `align` (string?): Комбинация из "c" — по центру и "r" — вправо, "v" — по вертикали.
- `shadow` (boolean?): Тень под текстом.

### `renderer.load_font(name, size, weight, flags) -> Font`

Шрифт, закэшированный по параметрам — звать повторно безопасно.

Параметры:

- `name` (string): Имя системного шрифта.
- `size` (number): Размер в пикселях.
- `weight` (number?): Насыщенность.
- `flags` (number?): Флаги начертания.

### `renderer.line(x1, y1, x2, y2, col, thick)`

Линия. Рядом rect, rect_outline, rounded_rect, triangle, poly и gradient.

### `renderer.circle_filled(x, y, r, col, segs)`

Залитый круг на экране; renderer.circle рисует контур.

### `renderer.circle_3d(center, radius, col, segs, thick)`

Кольцо на земле — индикатор дальности как в самой игре.

Параметры:

- `center` (Vector): Центр в мире.
- `radius` (number): Радиус в мировых юнитах.

### `renderer.load_image(path) -> Image`

Картинка; renderer.image(handle, x, y, w, h, tint) её рисует.

Параметры:

- `path` (string): Файл на диске или ресурс panorama из самой игры.

### `renderer.world_circle(id, center, radius, col, opts)`

Мировая фигура, которую дальше ведёт C++: регистрируешь на тике, а перепроецируется она каждый кадр. Рядом world_line, world_poly, world_text, world_image и world_clear.

Параметры:

- `id` (string): Идентификатор фигуры: та же строка заменяет прошлую.
- `center` (Vector): Центр.
- `radius` (number): Радиус в мировых юнитах.
- `col` (Color): Цвет.
- `opts` (table?): ttl (по умолчанию 0.25 с), thickness, segments, filled, layer.

> Учти: Регистрация — не отрисовка: звать её можно из on_update, и рисуется она под тем, что рисует on_draw.

Пример:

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

Зоны и эффекты на шейдерах: зона с мягким краем и свечением, волна, дуга и конус, метка на земле, линия с полосой на фронте, и три эффекта на прямоугольнике экрана. Один вызов, одна таблица; библиотека lib/fx идёт в каждом клиенте, подключение — require("lib/fx").

Сначала прочитай:

1. Мировые вызовы (zone, wave, arc, mark, line) сохраняются, как renderer.world_circle: id, живёт ttl секунд (0.25 по умолчанию). Шли их каждый тик из on_update или дай ttl. Тот же id заменяет прошлый эффект, поэтому начинай id с имени своего скрипта.
2. Экранные вызовы (glow, wipe, spot) рисуют сразу: зови их из on_draw каждый кадр.
3. Радиус, ширина линии и glow мировых эффектов — в мировых юнитах, rim — в пикселях. Цвет color(r, g, b, a), 0..255; альфа гасит весь эффект.
4. Вызов возвращает true, если эффект нарисовал шейдер, и false, если тот же контур нарисован простыми линиями: у клиента нет шейдера, кадр вышел за бюджет 3 Мпкс или качество снижено до 2. Ветвиться на это не нужно.
5. Эффекты рисуются поверх юнитов и земли и гаснут под HUD доты и панелями evolve. Под юнитов не ложатся: для этого частицы.
6. Цена в игре на RTX 5070 при 1080p: 12 зон 0.03 мс GPU за кадр, 20 разных эффектов 0.08 мс. Свои цифры: renderer.fx_stats(). spot затемняет весь экран и считается в бюджет 3 Мпкс целиком: рядом с крупными зонами он рисуется рамкой.

### `fx.zone(id, pos, radius, o) -> boolean`

Круглая зона: заливка растёт к краю, тонкий обод, свечение наружу. front = { from, to, dur } ведёт по зоне фронт от доли радиуса from до to за dur секунд.

Параметры:

- `id` (string): Имя эффекта, тот же id заменяет прошлый.
- `pos` (Vector): Центр в мире.
- `radius` (number): Радиус в мировых юнитах.
- `o` (table?): color, fill (0.12), edge (0.16), rim (1.5 px), glow (0), glow_a (0.45), add (0..1, свет вместо заливки), front, gradient, noise, ttl (0.25 с), layer, prio. Поле, равное nil, выключено: noise = near and {...} or nil.

> Учти: Фронт стартует, когда id прислан впервые, и не перезапускается, пока ты шлёшь тот же id. Новый каст — новый id или front.t0 = globals.realtime().

![fx.zone](../img/zone-front.webp)

```lua
fx.zone("demo.zone", pos, 380, {
  color = color(255, 82, 64, 230), edge = 0.25, rim = 1.5, glow = 40,
  front = { from = 0.15, to = 1, dur = 1 },  -- from the centre out
  ttl = 1.5,
})
```

### `o.gradient = { c1, c2 [, c3, c4], axis }`

Градиент вместо одного цвета. Работает в zone, line, arc, wave, mark и в экранных эффектах.

Параметры:

- `c1..c4` (Color): 2–4 цвета; c1 заменяет rgb из color.
- `axis` (string?): "radial" от центра к краю (по умолчанию) или "around" по кругу и вдоль линии.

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

Шум по заливке и краю: отличить тип заклинания по виду зоны. На качестве 1 отключается.

Параметры:

- `scale` (number): Размер ячейки в мировых юнитах.
- `speed` (number): Скорость дрейфа.
- `amount` (number): Сила, 0..1.

![o.noise = { scale, speed, amount }](../img/noise.webp)

```lua
fx.zone("demo.noise", pos, 420, {
  color = color(190, 115, 255, 230), fill = 0.3, glow = 40,
  noise = { scale = 70, speed = 0.3, amount = 0.8 },
})
```

### `fx.wave(id, pos, radius, o) -> boolean`

Кольца бегут от центра и гаснут: удар или каст, заметный боковым зрением. Принимает поля зоны (color, fill, rim, glow, gradient, noise).

Параметры:

- `o.n` (number?): Колец, 1..4.
- `o.dur` (number?): Секунд на путь кольца от центра до radius.
- `o.period` (number?): Повтор каждые period секунд, 0 — один раз. Волну на одно событие шлите один раз с ttl чуть больше dur и новым id на каждое событие.
- `o.width` (number?): Ширина кольца в мире; 0 — доля радиуса.

![fx.wave](../img/wave-repeat.webp)

```lua
fx.wave("demo.wave", pos, 450, {
  n = 3, dur = 1.2, period = 1.5,
  color = color(255, 204, 76, 230), fill = 0.1, glow = 40,
})
```

### `fx.arc(id, pos, radius, o) -> boolean`

Конус или кольцевой сектор: удар перед героем, сектор обзора, дуга ульты. Принимает поля зоны и front.

Параметры:

- `o.dir` (number|Vector): Куда смотрит: градусы или вектор направления.
- `o.spread` (number?): Раствор в градусах (90; 360 — полный круг).
- `o.inner` (number?): Внутренний радиус: 0 — сектор, больше — кольцевой сектор.

> Учти: Направление от героя к точке: dir = target - me:position(). В кадре ниже второй вариант — inner = 330, spread = 206, градиент по кругу.

![fx.arc](../img/arc-cone.webp)

```lua
fx.arc("demo.cone", pos, 700, {
  dir = 69, spread = 80,
  color = color(255, 115, 50, 230), glow = 40,
  front = { from = 0, to = 1, dur = 1 },
})
```

### `fx.mark(id, pos, radius, o) -> boolean`

Метка на земле: вард, мина, точка стака, цель.

Параметры:

- `o.style` (string?): "diamond", "cross", "ring" или "dot".
- `o.pulse` (number?): Секунд на кольцо, бегущее до 2.3 радиуса; 0 — без него.
- `o.spin` (number?): Вращение, градусов в секунду.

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

Линия или трапеция: снаряд, волна, путь. С front.band фронт идёт полосой, как летящий снаряд.

Параметры:

- `o.w0, o.w1` (number?): Ширина в начале и в конце, в мире (100; w1 = w0). Разные — получится конус.
- `o.front` (table?): { from, to, dur, band, trail }: band — ширина яркой полосы на фронте в единицах мира, trail 0..1 — след за ней.

![fx.line](../img/sonic-wave.webp)

```lua
fx.line("demo.line", from, to, {
  w0 = 200, w1 = 450, fill = 0.07, glow = 40,
  color = color(190, 100, 255, 230),
  front = { from = 0, to = 1, dur = 1.3, band = 110, trail = 0.1 },
})
```

### `fx.clear(id)`

Убирает мировой эффект сразу, не дожидаясь ttl.

### `fx.glow(x, y, w, h, o) -> boolean`

Подсветка прямоугольника на экране: готовый предмет, опасный бафф, кнопка. Слева в кадре.

Параметры:

- `x, y, w, h` (number): Прямоугольник в пикселях экрана.
- `o` (table?): color, radius (скругление, px), glow (px), glow_a, rim, fill, pulse (секунд на вдох, 0 — без него), gradient.

![fx.glow](../img/screen-glow-wipe.webp)

```lua
function s.on_draw()
  fx.glow(x, y, 80, 80, { color = color(255, 204, 76), radius = 8,
    glow = 14, glow_a = 0.8, fill = 0.1, pulse = 1 })
end
```

### `fx.wipe(x, y, w, h, progress, o) -> boolean`

Затемняет ещё не прошедшую часть кулдауна по часовой стрелке от верха. Справа в кадре.

Параметры:

- `progress` (number): Пройденная доля кулдауна, 0..1.
- `o` (table?): color (стрелка на краю), color2 (затемнение, чёрный), fill (0.55), radius.

![fx.wipe](../img/screen-glow-wipe.webp)

```lua
local cd = ab:cooldown()                  -- seconds left
local done = total > 0 and 1 - cd / total or 1
fx.wipe(x, y, 80, 80, done, { color = color(255, 255, 255), fill = 0.6 })
```

### `fx.spot(x, y, w, h, o) -> boolean`

Затемняет весь экран вокруг прямоугольника: подсказки и обучение.

Параметры:

- `o` (table?): color (обод), color2 (затемнение), fill (0.55), radius, feather (мягкий край, px, 24), glow.

![fx.spot](../img/screen-spot.webp)

```lua
fx.spot(x, y, 520, 300, {
  color = color(128, 204, 255), radius = 12,
  feather = 30, fill = 0.55, glow = 10,
})
```

### `fx.on() -> boolean`

true, пока мировые эффекты идут через шейдер. false — у клиента нет renderer.world_fx или вызов один раз упал (одна строка warn в логе), дальше до конца сессии простые линии.

### `renderer.world_fx(id, kind, a, b, spec)`

Вызов движка под lib/fx. lib/fx добавляет запасные линии; без них на клиенте без шейдера ничего не нарисуется.

Параметры:

- `kind` (string): "circle", "ring", "line", "wave", "arc", "mark".
- `a, b` (Vector, number|Vector): Центр и радиус, у line — начало и конец.
- `spec` (table?): Те же поля, что в lib/fx; поля wave, arc и mark лежат в подтаблице с именем вида: { arc = { dir, spread, inner } }.

> Учти: Неизвестное поле пишется в лог один раз, вызов не падает. Опечатка в имени поля молча даёт значение по умолчанию на экране, проверяй лог.

### `renderer.fx(kind, x, y, w, h, spec)`

Экранный эффект "glow", "wipe" или "spot", рисуется в порядке on_draw, без маски HUD. Неизвестный kind бросает ошибку.

### `renderer.fx_stats() -> table`

Цена эффектов: gpu_ms (среднее), gpu_ms_max, px (пикселей шейдера за кадр), level (0 полное, 1 без свечения и шума, 2 простые линии), drawn, fallback, over_budget, timer.

> Учти: timer = false: видеокарта не отдаёт метки времени (бывает на встроенной), gpu_ms тогда 0 и качество само не снижается, держит только бюджет пикселей.

### `renderer.fx_quality(level)`

"auto" (по умолчанию) или 0, 1, 2. Auto снижает уровень, когда среднее за 60 кадров больше 2 мс GPU.

Пример:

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

Меню. Контролы объявляются один раз на уровне файла и переживают хот-релоад; значение читается через :get().

Сначала прочитай:

1. Первый аргумент — "вкладка.группа", разбивается по первой точке; без точки контрол уедет в группу general.
2. Ключ настройки — это "вкладка.группа.подпись". Переименовал подпись — потерял всё, что под ней сохранено; для косметики есть c:caption().
3. У combo и listbox :get() отдаёт индекс с нуля: options[c:get() + 1].

### `ui.checkbox(group, label, default) -> Control`

Галочка.

Параметры:

- `group` (string): "вкладка.группа".
- `label` (string): Подпись, она же часть ключа настройки.
- `default` (boolean): Значение при первом запуске.

### `ui.slider_int(group, label, min, max, default, opts) -> Control`

Целочисленный слайдер; ui.slider_float добавляет число знаков после запятой.

Параметры:

- `min, max` (number): Границы.
- `opts` (table?): { unit = " ms", min_text = "Off", max_text = "Max" }.

### `ui.combo(group, label, items, default_index) -> Control`

Выпадающий список; ui.multiselect и ui.listbox устроены так же.

Параметры:

- `items` (string[]): Варианты.
- `default_index` (number): Индекс с нуля.

### `ui.hotkey(group, label, key, mode) -> Control`

Клавиша. :get() отвечает «зажата прямо сейчас», :key() — какой код на неё назначен.

Параметры:

- `key` (number): Код клавиши по умолчанию.
- `mode` (string?): "hold", "toggle", "always" или "off".

### `ui.button(group, label, fn) -> Control`

Кнопка. Рядом ui.color_picker, ui.textbox, ui.label и ui.separator.

### `c:get()`

Текущее значение; c:set(v) его пишет.

### `c:on_change(fn) -> Control`

Реакция на изменение. Возвращает сам контрол, вызовы можно цеплять.

Параметры:

- `fn` (function): Вызывается без аргументов — значение читай через :get().

### `c:depend(other, expected, mode) -> Control`

Подчинить контрол другому.

Параметры:

- `other` (Control): Контрол-родитель.
- `expected` (number?): Значение, при котором этот активен, по умолчанию 1.
- `mode` (string?): "grey" — показать серым, "hide" — убрать со страницы.

### `ui.menu_open() -> boolean`

Открыто ли меню — по нему гасят собственную отрисовку поверх.

Пример:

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

ONNX в процессе игры, синхронно или на рабочем потоке. Модель — обычный файл рядом со скриптом, ядро о ней ничего не знает.

Сначала прочитай:

1. Нужен onnxruntime.dll рядом с evolve.dll. ml.available() отвечает, есть ли он, ml.gpu_available() — доступен ли DirectML.
2. net:run синхронный и стоит 0.2–0.5 мс. Если модель тяжелее, отдавай её в net:submit и забирай через net:poll в следующем кадре.
3. history отдаёт сырые мировые значения. Нормализация — задача скрипта, а не буфера.

### `ml.load(path, provider) -> Model|nil`

Модель, закэшированная по пути и провайдеру. nil при ошибке, причина в ml.last_error().

Параметры:

- `path` (string): Файл .onnx.
- `provider` (string?): "cpu" по умолчанию, "gpu" или "auto".

### `net:run(input) -> Tensor|nil`

Синхронный прогон.

Параметры:

- `input` (Tensor|Tensor[]): Один тензор или список по числу входов.

### `net:submit(input)`

Асинхронный прогон на рабочем потоке; net:poll() забирает результат, net:busy() говорит, что он ещё считается.

### `ml.tensor(rows, cols) -> Tensor`

Обнулённый тензор. Индексы с единицы: t:set(r, c, v), t:get(r, c), t:table().

Параметры:

- `rows` (number): Число строк.
- `cols` (number?): Число столбцов; без него получится вектор.

### `history.tensor(entity, frames) -> Tensor|nil`

Буфер движения [frames, 11], спереди дополненный нулями. Каналы перечислены в history.CH.

Параметры:

- `entity` (Entity): За кем следим.
- `frames` (number): Сколько кадров истории, от старых к новым.

### `history.set_rate(hz)`

Частота общего буфера. history.track_all(true) расширит его со всех героев на всех юнитов — это заметно дороже.

Параметры:

- `hz` (number): Частота записи, по умолчанию 20.

## data

Файлы, настройки, лог и JSON. Всё, что скрипту нужно, чтобы пережить перезапуск клиента.

Сначала прочитай:

1. Свои файлы держи в fs.datadir(), а соседние файлы пакета ищи от fs.scriptdir(). Путь из имени чанка в ошибке доставать нельзя: Lua обрезает его на 60 символах.
2. Для того, что пишется всю игру, есть fs.append. Цикл read-modify-write через fs.write квадратичен по размеру файла и теряет всё при падении на середине.

### `log.info(msg)`

Строка в evolve.log; рядом log.warn и log.error.

### `fs.read(name) -> string|nil`

Прочитать файл целиком; fs.exists и fs.listdir рядом.

Параметры:

- `name` (string): Путь к файлу.

### `fs.append(name, str)`

Дописать в конец, создав родительскую папку. Способ вести журнал по ходу матча.

### `fs.datadir() -> string`

Папка data/ клиента, уже созданная. fs.scriptdir() отдаёт абсолютный путь к scripts/.

### `config.write_int(key, value)`

Типизированное хранилище скрипта: read_int, read_float, read_bool, read_string и их write-пары, плюс config.has и config.delete.

Параметры:

- `key` (string): Свой ключ, не связанный с меню.
- `value` (number): Значение.

### `config.get(path)`

Значение контрола меню по его пути; config.set(path, v) его пишет.

Параметры:

- `path` (string): "вкладка.группа.подпись" — тот же ключ, что в config.export().

> Учти: Бросает, если такого пути нет, — и это нарочно: иначе опечатка в пути молча выглядит как выключенная настройка.

### `json.encode(value) -> string`

Таблица в строку; json.decode(str) — обратно.

### `diag.errors() -> table[]`

Ошибки скриптов, свёрнутые по одной строке на уникальный сбой: event, script, msg, traceback, count. Рядом diag.profile() со временем каждого обработчика.
