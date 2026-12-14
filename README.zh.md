# Dota 2 脚本接口（evolve Lua API）

[English](README.md) · [Русский](README.ru.md) · 中文

这里放了接口文档和几个能直接抄的小例子。想跑起来得有 [evolve](https://evolve-scripts.online/zh)，是收费的，启动器去官网下。咱们自己写的脚本，跟官方脚本走的是一个客户端。

## 怎么装脚本

进游戏开菜单，点“设置 › 脚本 › 打开文件夹”，.lua 丢进去就完事了。改完存盘，客户端会自己重读，游戏不用关。

最简单的例子（显示自己血量）：

```lua
local s = {}

function s.on_draw()
  local me = client.local_hero()
  if not (me and me:valid()) then return end
  local x, y, on = renderer.world_to_screen(me:position())
  if on then
    renderer.text(font_default, x, y - 40, color(255, 255, 255, 255), me:health() .. "")
  end
end

return s
```

脚本就是一个返回 table 的文件。on_draw 每帧调用，只放绘制代码；逻辑和指令写在 on_update（on_draw 里下指令会走错通道，帧外调 renderer 什么也画不出来）。

## 目录

- [docs/api.zh.md](docs/api.zh.md)：全部接口，与[官网文档](https://evolve-scripts.online/zh/docs)一致（fx 部分目前只有英文）
- [examples/enemy_hp.lua](examples/enemy_hp.lua)：敌人血量低于设定值时显示数字
- [examples/incoming.lua](examples/incoming.lua)：可躲避弹道的命中倒计时
- [examples/my_cooldowns.lua](examples/my_cooldowns.lua)：脚下显示自己冷却中的技能
- [examples/enemy_cooldowns](examples/enemy_cooldowns)：用 enemy_cast 库在每个可见敌人脚下显示其技能冷却，“?”表示还没看到施法。目前只在测试版（scripts 0.10.304 及以上），稳定版下次更新后提供
- [examples/rune_marks.lua](examples/rune_marks.lua)：神符标记
- [examples/range_ring](examples/range_ring)：脚本包示例（pack.json、main.lua、lib/），画攻击距离和最远可用技能距离

## 注意事项

- 实体对象只在当前帧有效，不要缓存，用前先 e:valid()
- 敌方技能的 ab:cooldown() 只在该英雄可见时收到，以 1 秒为步长变化。进入迷雾后保持最后看到的值，迷雾边缘可能出现一次错误的读数。is_ready() 读的是同一个字段。敌方技能上的 ab:cooldown_length()、ab:cast_point() 和 ab:special() 返回 0。考虑迷雾和已看到施法的剩余冷却由 enemy_cast 库计算：cooldown(unit, ab) 返回秒数和估算来源，还没看到过施法的技能返回 nil。该库目前只在测试版（scripts 0.10.304 及以上），稳定版下次更新后提供
- 启动后约 10 秒内护甲、技能、gamerules 读出来是 0（血量和坐标正常）

## 不开游戏调试

[沙盒](https://evolve-scripts.online/zh/sandbox)：浏览器内编辑运行 Lua，仅支持部分接口。

## 发布脚本

脚本包文件夹（含 pack.json）打成 zip → 作者后台 › 版本 → 上传。管理员审核后上架[商店](https://evolve-scripts.online/zh/market)。官方脚本包用的也是这套接口。

问题反馈：[Discord](https://discord.gg/V5cRvPNqd3) / [Telegram](https://t.me/evolve_scripts) / [论坛](https://evolve-scripts.online/zh/forum)
