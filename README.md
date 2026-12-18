# Black Echo

Black Echo 是一款基于 Godot 4 的 2D 横版矿道解谜游戏。矿道坍塌后，矿工带着火把，用投石和回声调查环境，再利用重力、机械装置与黑暗中的线索寻找出路。

游戏强调观察和物理因果：

- 石头是调查工具，也是触发机关的手段；
- 回声揭示远处结构，实心地形会裁切传播；
- 错误可以观察和重试，不依赖读档；
- 第二关主要通过木、铁、链条、轮子和轨道的材质与回响来讲述因果。

## 运行

开发环境为 Godot 4.7.2。

```sh
# 从主菜单开始
godot --path .

# 直接进入第二关
godot --path . -- --second
```

操作：

- `A` / `D` 或左右方向键：移动
- 空格 / `W` / 上方向键：跳跃
- 鼠标左键：轻投；按住蓄力，松开投出
- 鼠标右键：取消瞄准
- `E`：通过矿门或乘升降机
- `R`：回到最近检查点
- `Esc`：暂停

## 内容结构

当前流程为：主菜单 → 坍塌矿道 → 废弃矿场 → 井下试验段 → 试玩结局。

主要源码：

| 文件 | 作用 |
| --- | --- |
| `mine.gd` / `miner.gd` / `throws.gd` | 场景、角色、投掷与弹道 |
| `echo.gdshader` / `charcoal.gdshaderinc` | 炭纹回声与画面材质 |
| `machinery.gd` | 第二关机关共用的碰撞、声音和回声辅助 |
| `haulage.gd` | 第二关前期地形、木梁、吊桥与延迟回应 |
| `rail_room.gd` | 两间矿车室、岔轨、回位与锁桥 |
| `gate.gd` / `gate_fade.gdshader` | 章节矿门与第二关封门 |
| `depths.gd` / `strata.gd` | 井下试验段与场景装饰 |

## 测试

在仓库根目录执行。无窗口测试应检查日志中的通过标记和 `SCRIPT ERROR`：

```sh
godot --headless --fixed-fps 60 --quit-after 16000 --log-file /tmp/be-route.log --script haulage_test.gd
godot --headless --fixed-fps 60 --quit-after 900 --log-file /tmp/be-echo.log --script echo_test.gd
godot --headless --fixed-fps 60 --quit-after 6000 --log-file /tmp/be-throw.log --script throw_test.gd
```

- 路线测试应输出 `Route failures: 0`；
- 回声测试应输出 `Echo checks passed`；
- 投石测试应输出 `input checks: true`。

## 设计文档

- [AGENTS.md](AGENTS.md)：当前设计取向、关卡解法、视觉与回声约定、工程注意点和验收流程。
- [试玩观察](docs/试玩观察.md)：首次试玩的观察记录方案。
- [版本说明](docs/版本说明/)：0.1.0 至 0.2.1 的试玩包说明。

## 版本库范围

仓库只追踪源码、测试、美术资源和设计文档。`.godot/` 编辑器缓存、`dist/` 里的导出包和历史构建产物、`.DS_Store` 不纳入版本库；其中的文本文档已整理到 `docs/`。
