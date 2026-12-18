# Lakeside Cottage 自动截图验证工具

基于 Godot 4.8 Forward+ 实际 GPU 渲染的截图工具（**禁止 `--headless` 截图**；`Dummy` 只用于音频）。脚本继承 `res://scripts/main.gd`，覆盖存档读写/重置方法，因此不会覆盖玩家的 `user://save_data.json`。

## 快速开始

在仓库根目录或任意目录执行（PowerShell）：

```powershell
.\tools\capture\capture.ps1 -Output "$env:TEMP\Lakeside-run1"
```

- 默认输出到系统临时目录下独立的 `Lakeside-<guid>` 目录，最后一行打印截图路径。
- 默认生成 4 张：`01-apartment`（公寓内看港）、`02-quay-day`（岸边白天）、`03-quay-night`（岸边夜晚）、`04-quay-rain`（岸边雨夜）。
- `-Scenario <json>`：使用自定义机位/场景。直接写相对 `tools/capture/` 的路径即可，例如 `-Scenario scenarios/biomes/lakeside.json`。
- `-Resolution 960x540`：快速预览用低分辨率（默认 `1280x720`）；`-Quality low|balanced|high`：覆盖 Scenario 里的画质档位，迭代时可先 `-Resolution 960x540 -Quality balanced` 快速看效果，定稿再用默认 720p/high 复拍。
- `-Hud` 显示游戏 HUD；`-Output <绝对路径>` 指定全新输出目录（已存在会报错）；`-Project` 可覆盖工程路径；`-Frames` 可覆盖 `--quit-after` 帧数预算。
- 校验规则：Godot 退出码为 0、所有 PNG 非空、`CAPTURE` 行数与镜头数一致、日志无 `SCRIPT ERROR` / `Parse Error` / `Shader compilation failed` / `ERROR:`，否则脚本直接抛错。日志副本保存在输出目录的 `capture.log`。
- 已知无害噪声会被自动折叠（加 `-ShowKnownWarnings` 可看原样）：`addons/cosmo_tree_gen` 的 `invalid UID ... using text path instead` 警告块、退出时的 `ObjectDB instances were leaked` 警告，以及退出时的 `ERROR: N resources still in use at exit`。

## 固定机位库（`scenarios/`）

改公共材质、灯光、天气、着色器时，用同一套机位跑前后对比，一条命令回归多个生态：

| Scenario | 内容 |
| --- | --- |
| `scenarios/biomes/lakeside.json` | 晴雨湖畔：白天晴朗 / 黄昏 / 夜晚 / 白天细雨 |
| `scenarios/biomes/snowy_mountain.json` | 雪山溪畔：白天飘雪 / 黄昏飘雪 / 夜晚晴 / 雨天 |
| `scenarios/biomes/autumn_valley.json` | 秋日枫谷：白天暖雾 / 黄昏晴 / 夜晚晴 / 雨天 |
| `scenarios/biomes/coastal_lighthouse.json` | 海崖灯塔：白天 / 黄昏 / 夜晚 / 雨天 |
| `scenarios/biomes/bamboo_valley.json` | 雾竹山谷：白天薄雾 / 黄昏晴 / 夜晚晴 / 雨天 |
| `scenarios/biomes/rainy_rooftop.json` | 雨夜老城：公寓白天 / 岸边白天 / 黄昏 / 夜晚 / 雨夜 |
| `scenarios/apartment.json` | 摩天大平层内景：白天 / 黄昏 / 雨夜 + 岸边雨夜 |
| `scenarios/house-styles.json` | 湖畔原木屋外立面：经典原木 / 北欧玻璃 / 侘寂茶寮 / 现代别墅 / 欧式庄园 |

自然生态的场景机位统一在木屋正前方朝湖/溪方向，用 `"pos": [x, 离地高度偏移, z]` + `"ground": true` 自动贴地，切生态无需改坐标。示例：

```powershell
.\tools\capture\capture.ps1 -Scenario scenarios/biomes/lakeside.json -Output "$env:TEMP\before"
# 修改画面后
.\tools\capture\capture.ps1 -Scenario scenarios/biomes/lakeside.json -Output "$env:TEMP\after"
.\tools\capture\compare.ps1 -Before "$env:TEMP\before" -After "$env:TEMP\after"
```

## 前后对比与差异摘要（`compare.ps1`）

```powershell
.\tools\capture\compare.ps1 -Before <基线截图目录> -After <新截图目录> [-Output <对比图.png>] [-CellWidth 512]
```

- 按同名 PNG 配对，输出一张拼图：每行 `BEFORE | AFTER | DIFF x4`（三列并排，带镜头名、平均亮度变化与 RMSE 标题），用图片读取工具直接看这一张即可。
- 同时打印/保存同名 `.txt` 报告：每个镜头的平均亮度、RGB 均值、亮度标准差、亮度 RMSE。
- 默认输出到 `%TEMP%\Lakeside-compare-<guid>.png` + `.txt`。
- 注意：水波、船只、粒子、昼夜时间在推进，动态元素会产生像素差，RMSE 与 DIFF 图只做定位参考，**以实际肉眼检查拼图为准**。

## 自定义镜头（Scenario JSON）

顶层字段（都可省略，默认值即默认 4 镜头）：

| 字段 | 说明 |
| --- | --- |
| `biome` | `lakeside` / `snowy_mountain` / `autumn_valley` / `coastal_lighthouse` / `bamboo_valley` / `rainy_rooftop` |
| `houseStyle` | `classic_log`、`nordic_glass`、`wabi_tea`、`modern_villa`、`nyc_penthouse`、`sky_loft`、`sky_attic`、`european_manor` |
| `cabinStage` | `0` 骨架 / `1` 外墙屋顶 / `2` 完整 |
| `weather` | `clear` / `rain` / `heavy_rain` / `snow` / `mist` |
| `timeOfDay` | `0.0–1.0`（小时 / 24），`0.42` 上午，`0.5` 正午，`0.76` 黄昏，`0.92` 夜晚 |
| `gameMode` | `decorate`（默认截图模式）或 `free_build` / `story` |
| `graphicsQuality` | `high` / `balanced` / `low` |
| `hud` | 顶层或单镜头 `true` 显示 HUD |
| `shots` | 镜头数组，见下 |

每个镜头 `shots[]` 字段：

- `name`（必填）：英文唯一名，输出 `<name>.png`。
- `pos`: `[x, y, z]` 玩家**脚底**世界坐标（相机会自动加眼高）；省略则沿用上一镜头机位。
- `ground`: `true` 时 `pos[1]` 视为离地高度偏移，自动叠加 `terrain.get_height_at(x, z)`（跨生态复用机位）。
- `yaw` / `pitch`：弧度；`yaw=0` 朝 `-Z`（朝湖）。
- `time` / `weather` / `rainIntensity` / `hud` / `quality` / `biome` / `houseStyle`：单镜头覆盖，不写则沿用上一个镜头状态（**后续镜头会继承前一个镜头的覆盖值**）。
- 每个镜头等待 `RenderingServer.frame_post_draw` 12 帧后调用 `root.get_texture().get_image().save_png()`。

```json
{
  "biome": "lakeside", "houseStyle": "classic_log", "cabinStage": 2,
  "weather": "clear", "timeOfDay": 0.42, "gameMode": "free_build", "graphicsQuality": "high",
  "shots": [
    {"name": "01-cabin-day", "pos": [0.0, 0.05, 9.5], "ground": true, "yaw": 0.0, "pitch": 0.02},
    {"name": "02-cabin-dusk", "time": 0.76}
  ]
}
```

日志会打印 `CAPTURE <path> (w, h) camera=(...) biome=... weather=... time=...`，记录引擎版本、渲染器、画质与机位。

## Agent 强制验证流程（画质 / 模型 / 材质 / 灯光 / 天气 / 场景 / UI 改动）

1. 修改前先用相同 Scenario/机位跑一次留作基线；修改后用同一机位再跑，保存到不同输出目录。
2. 用图片读取工具逐张查看 PNG（或直接用 `compare.ps1` 生成拼图一眼看前后差异），主动检查遮挡、穿插、亮度、边缘、倒影、雾效、UI 与文字溢出。
3. 发现问题 → 修改 → 重新截图，循环直到画面符合预期；不要只看日志就宣布完成。
4. 涉及操作交互（按键、拾荒、摆放、菜单、门、NPC 等）时，另跑真实交互测试，不能只靠静态截图。
5. 交付时展示实际渲染截图/拼图路径、机位与验证结论。
6. 需要调整临时镜头时优先改/新增 Scenario JSON；只有新增能力时才改 `capture.gd` 并同步 `capture.ps1` 的校验逻辑。
7. 新克隆工程需先用编辑器打开一次等待资源导入完成。
8. 注意：`gameMode: "free_build"` 时开局会弹出地形/天气/画质面板，`-Hud` 截图会包含该面板；想拍纯场景请去掉 `hud`，想看该面板则保留。
