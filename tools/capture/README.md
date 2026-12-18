# Lakeside Cottage 画面与交互回归指南

在 Windows 图形桌面运行，使用 PowerShell 5.1 或 7、Python 3.10+ 标准库和 Godot 4.8 stable 标准版。首次克隆先用编辑器导入资源。命令均从仓库根目录执行。找不到引擎时用 `-Godot 'D:\...\Godot_v4.8-stable_win64_console.exe'` 指定控制台版。需要其他工程副本时传 `-Project`。PNG 对比使用系统自带的 Windows PowerShell 5.1 子进程和 System.Drawing，兼容 PowerShell 7 调用，未移植到 macOS。

## 后台桌面

存档和剧情从仓库根目录运行 `powershell -NoProfile -File tools/capture/capture.ps1 -Regression all`，单独运行可改为 `save` 或 `story`。默认在临时目录生成 save.log 和 story.log，可用 -Output 指定新目录。它们也会创建图形窗口，禁止直接用引擎执行脚本。脚本测试仅模拟锁定状态，系统鼠标保持可见。Claude Code 项目钩子检查常见的直接启动命令，不能替代隔离入口。

Windows 下 `capture.ps1` 和 `review.py run` 默认把每个 Godot 进程放在独立的 Win32 桌面，不切换用户桌面。原有命令、画质、真实 GPU 渲染和存档隔离保持不变。直接运行 `capture.gd` 或编辑器 F5 不经过此入口。指定官方 `_console.exe` 时会直接启动同目录的同名引擎 `.exe`，请保留两个文件。

桌面创建或启动失败会报错退出。检查当前 Windows 图形会话、权限、引擎路径和输出旁的日志，不要自动改用前台。后台仍占用显卡，性能对比应避开重负载。交互场景使用游戏内部事件，无法验证操作系统级焦点、真实鼠标锁定和全局按键。报告可用后台 Chrome 读取，无需自动打开前台窗口。

## 一次修改怎么验证

```powershell
$run = Join-Path $env:TEMP ("LC-" + [guid]::NewGuid())
$scene = 'scenarios/biomes/lakeside.json'
.\tools\capture\capture.ps1 -Fixed -Scenario $scene -Resolution 960x540 -Output "$run\before"
# 修改画面后，保持机位、分辨率和画质一致
.\tools\capture\capture.ps1 -Fixed -Scenario $scene -Resolution 960x540 -Output "$run\after" -Before "$run\before"
```

打开 `$run\after-comparison.html` 拖动滑块，单击图片全屏，查看原图和放大四倍的 RGB 差异拼图。单次运行也会生成 `index.html`。报告使用本地链接，保留前后目录与报告的相对位置。报告位于本机临时目录，长期保留时请指定自己的新目录。截图后请用图片工具实际查看，尤其要检查树枝挡镜头、暗部、反射、字体裁切和弹窗。统计值无法判断美术是否合格。

| 改动 | 追加参数 | 验证内容 |
|---|---|---|
| 单个场景 | `-Scenario scenarios/biomes/rainy_rooftop.json` | 公寓、江边、黄昏、夜晚、雨夜 |
| 局部迭代 | `-Suite quick -Resolution 960x540 -Quality balanced` | 湖畔和城市夜景，共 5 张 |
| 公共材质和天气 | `-Suite world` | 六个生态，共 25 张 |
| 房屋 | `-Scenario scenarios/house-styles.json` 或 `-Scenario scenarios/orbit.json` | 五种房型或八个外观角度 |
| 室内光照 | `-Scenario scenarios/apartment.json` | 公寓日暮、雨夜与岸边 |
| 界面 | `-Scenario scenarios/ui.json` | 设置、任务 HUD、手册、背包、装修图鉴 |
| 操作逻辑 | `-Scenario scenarios/interactions.json` | 门与碰撞、拾荒入包、家具放置、电梯往返 |
| 装修与许愿 | `-Scenario scenarios/decor.json` | 墙面/地板材质切换、家具换色、「我的许愿」与蓝图码界面 |
| 阿远来信 | `-Scenario scenarios/letters/flower-mail.json` | 采花、插瓶、晚间手记、门前信箱与压花画。单独运行此专项。 |
| 跨系统验收 | `-Suite all -Fixed` | 当前 17 组 81 张，包含默认四张和动态场景的静帧 |

不指定场景时运行 `scenarios/default.json`。场景与套件二选一，批量串行运行，每组使用独立 Godot 进程。任一组失败会继续其他组，最终返回失败。每个场景等待 12 帧后截图。`-Frames` 指定整个场景的退出帧数上限，太小会导致截图缺失。默认输出到新建的临时目录，`-Output` 拒绝已有目录。

## 对比、性能和录像

```powershell
# 已有目录可直接对比，支持单场景及同一套件
.\tools\capture\compare.ps1 -Before "$run\before" -After "$run\after" -CellWidth 480

# 真实时间采样，单独运行，避免其他 GPU 任务竞争
.\tools\capture\capture.ps1 -Scenario scenarios/motion.json -Samples 180 -AllQualities

# Godot 原生 AVI，30 FPS，每个镜头在预热帧后额外保留 4 秒
.\tools\capture\capture.ps1 -Scenario scenarios/motion.json -VideoSeconds 4
```

- `-Fixed` 固定模拟步长、日时、随机种子、粒子种子和港湾动画起点。相同机器同配置复拍时能减少噪声。水波、粒子、着色器时间仍按帧演进，跨设备或更换场景顺序不保证逐像素相同。录像输出 `motion.avi`，包含预热及切镜头过程。
- `-Samples N` 关闭垂直同步，在读回 PNG 前采集 N 个渲染帧间隔，记录平均 FPS、均值和 P95 毫秒、平均绘制调用数和末帧 Godot 报告的显存 MiB。测试禁用玩家物理移动和音频输出，数据适合同机同场景对照，不能代表完整游玩帧率。禁止同时指定固定步长或录像。`-AllQualities` 依次跑流畅、均衡、精致，不能与 `-Quality` 合用。
- 默认按镜头集合、尺寸、机位、视角、房型、生态、画质、HUD、天气、时间及动作核对。旧版纯 PNG 目录只能核对文件和尺寸。刻意比较不同画质时在 `compare.ps1` 加 `-AllowSettingsChange`，仍不允许缺图或尺寸不一致。`-Output` 指定新拼图 PNG 路径，放在截图目录之外。批量模式按组输出拼图，另有 HTML、TXT 和逐行 RMSE 数据。
- 需要硬阈值时，根据同机重复采样确定 `-MaxRmse`（亮度差，0–255）或 `-MinFps`。超标返回非零。默认不设通用阈值。查看 `run.json` 的版本、工作区状态、渲染器及告警，`shots.json` 的实际参数、`scenario.json` 的输入及 `capture.log` 的完整日志。`-ShowKnownWarnings` 展开全部日志。树木插件 UID 回退和退出清理消息默认折叠，退出告警单独列在报告中。脚本、着色器和其他错误不会放行。

## 自定义镜头

复制最接近的 JSON。`-Scenario` 支持绝对路径、当前目录或 `tools/capture` 下的相对路径。每份文件都需要非空 `shots`。命令行 `-Hud` 强制显示 HUD，`-Quality high|balanced|low` 覆盖所有镜头。默认分辨率 1280×720。

```json
{
  "biome": "lakeside", "houseStyle": "classic_log", "gameMode": "free_build",
  "cabinStage": 2, "graphicsQuality": "balanced", "hud": false,
  "weather": "clear", "timeOfDay": 0.5,
  "shots": [
    {"name": "day", "pos": [0, 0.05, 9.5], "ground": true, "yaw": 0, "pitch": 0.02},
    {"name": "rain", "weather": "rain", "time": 0.92, "rainIntensity": 0.72}
  ]
}
```

- 名称只允许 1–80 个英文字母、数字、下划线或短横线，忽略大小写后必须唯一。`pos` 是脚底世界坐标，`ground` 会叠加地形高度。朝向使用弧度，`yaw=0` 朝 -Z。可只修改朝向。`time` 为小时除以 24。`rainIntensity` 是起始湿度，后续仍按天气插值。单镜头可覆盖 `biome`、`houseStyle`、`hud`、`quality`、`weather`，未覆盖时延续前一个镜头。完整值域见 `review.py` 的 `ENUMS`。
- UI 和交互的 `action` 示例见 `ui.json`、`interactions.json`。脚本使用临时游戏数据、预设站位及游戏输入处理，家具通过目录信号和摆放确认接口执行。动作断言失败会终止该组。它不验证实际鼠标命中、操作系统焦点或玩家能否完整走到目标，相关改动须补测真实操作。
- 测试入口继承主游戏，屏蔽主存档读取、持久化和重置。其他系统仍会初始化。禁止把 `capture.gd` 设成发布入口，禁止用 `--headless` 截图。`--audio-driver Dummy` 只关闭音频。

维护脚本后先运行 `python -B tools/capture/test_review.py`，再跑有关 GPU 场景。存档测试只比较运行前后文件哈希，不打印用户存档内容。
