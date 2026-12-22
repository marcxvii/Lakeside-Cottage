# Unreal MCP 环境配置与验证记录

本文件记录 UE 5.9 官方 Unreal MCP 的启用方式、启动命令、Agent 接入方式和实测结果。后续 Agent 会话开始正式开发前先读本文件，不需要重新摸索。

## 结论摘要

官方 MCP 服务已在编辑器内实际运行并通过全部操作测试。服务地址为 http://127.0.0.1:8090/mcp（2026-12-22 由原 `8000` 统一迁移至空闲端口 `8090`，避开本机 `oa-web` Umi dev server 冲突），仅绑定本机回环。测试覆盖读取场景对象、创建测试地图、生成测试对象、修改材质参数、修改灯光属性、保存场景、运行 PIE、编辑器截图和测试清理。全部通过，测试地图和测试对象已删除。

当前会话通过本机 HTTP 直连执行了上述测试，因为 OpenCode 的全局 MCP 配置在会话启动时加载。新增配置对后续会话和重启后的 OpenCode 生效。这一点在 Agent 接入一节说明，不冒充当前会话已原生加载。

## 引擎与插件

- 引擎为 Unreal Engine 5.9.0 正式版，Changelist 61469031，安装目录在 D 盘 ue5.9 文件夹下的 UE_5.9 子目录。
- 编辑器程序为该目录 Engine 子目录下 Binaries 与 Win64 文件夹内的 UnrealEditor.exe。
- 工程文件 `LakesideCottageUE.uproject` 已启用以下官方插件：PythonScriptPlugin、ModelContextProtocol、ToolsetRegistry、AllToolsets、EditorScriptingUtilities、EnhancedInput、Water、PCG。标识均为引擎插件目录中实际存在的文件名，不含第三方 MCP 插件。
- ModelContextProtocol 即 Unreal MCP 本体，AllToolsets 是聚合插件，它依赖 EditorToolset、PCGToolset、PerfToolset、SceneCaptureToolset、InputToolset、BlueprintToolsets、FabToolset 等全部工具集插件。ToolsetRegistry 是工具注册中心，随依赖自动启用，工程里也显式启用了。
- 虚拟阴影贴图开关已关闭。第一次启动时开启该开关会弹出要求启用 SM6 着色器格式的模态对话框并遮挡视口。RTX 5060 Laptop 上先用级联阴影保证稳定性，启用 SM6 后再评估开启虚拟阴影。

## 启动与关闭

启动命令如下。在仓库根目录执行，先启动编辑器再连 Agent。编辑器窗口会在桌面打开，这是官方 MCP 必须运行在编辑器进程内的正常行为。

```powershell
& 'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe' 'D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject' -ModelContextProtocolPort=8090
```

服务随编辑器自动启动并绑定 8090 端口。编辑器冷启动阶段会运行一段慢任务，期间工具调用会返回等待提示，这是官方的流控行为，等任务结束重试即可，通常一分钟内恢复。

关闭编辑器优先用 MCP 的 ExitEditor 工具正常退出，不要直接结束进程，以免测试地图等资产来不及落盘。

## Agent 接入

当前使用的 Agent 是 OpenCode。它支持两种接入方式。编辑器内 Unreal Assistant 面板可以连接 OpenCode，终端方式则是把 MCP 服务地址写进 OpenCode 配置。本轮采用终端方式，因为它已实测连通，面板方式留作可选路径。

OpenCode 全局配置文件为用户目录下 .config 文件夹中的 opencode.json。本轮已备份原文件并新增 unreal-mcp 条目，类型为 remote，地址为 http://127.0.0.1:8090/mcp（2026-12-22 由 8000 迁移至 8090），关闭 OAuth，因为本机服务无鉴权。原有 chrome-devtools 和 browse 条目保持不变，JSON 校验通过。备份文件名为 opencode.json.bak-20261221-214348。

OpenCode 在会话启动时加载 MCP 配置。本轮新增条目需要重启 OpenCode 或在新会话中才会出现在原生工具列表中。重启前可用本工程的 `Tools/mcp_test.py` 通过同一地址直连，协议路径和原生接入完全相同。

Codex 也已在本机检测到并完成接入。配置文件为用户目录下 .codex 文件夹中的 config.toml。本轮已备份并追加 unreal-mcp 服务条目，指向同一地址，原有条目保持不变，TOML 校验通过。备份文件名为 config.toml.bak-20261221-214348。Codex 重启后可使用该服务。

Antigravity 已完成接入（2026-12-22）：核对官方 `agy-customizations/docs/mcp_servers.md` 的 Streamable HTTP 规范后，已在 `~/.gemini/config/mcp_config.json` 配置 `"unreal-mcp": { "url": "http://127.0.0.1:8090/mcp" }`（与 OpenCode、Codex 统一使用空闲端口 `8090`），原有 `browse` 与 `chrome-devtools` 保持不变，JSON 校验通过。同时在 `unreal-lakeside/AGENTS.md` 写入目录级 UE 5.9 开发与 MCP 规则；启动编辑器后在 Antigravity `... > MCP Servers` 刷新重连或新开会话即可原生加载。

## 工具面

服务默认开启工具搜索模式。tools/list 只返回四个发现工具：list_toolsets、describe_toolsets、describe_tools 和 call_tool。调用工具集内的工具时，必须同时给出工具集名称和工具名称，例如 EditorToolset.LevelToolset 加 GetCurrentLevel。只给全名会返回未找到。

注册工具集约 110 个。正式开发最常用的有：

- EditorToolset 系列。LevelToolset 负责创建和加载地图、保存场景、增删对象。ActorToolset 负责标签、变换和组件查询。EditorAppToolset 负责选中对象、视口相机、PIE 启停和编辑器截图。ObjectToolset 按属性路径读写对象属性。MaterialToolset 和 MaterialInstanceToolset 负责材质图与材质实例。
- PythonScriptingTools 的 execute_python。可以在编辑器内直接运行完整 Editor Python，适合批量建景和原生工具未覆盖的操作。官方建议优先用现成工具，Python 作为补充。
- PCGToolset 与 PCGEditor 系列。负责 PCG 图的创建、编辑、执行和诊断。
- SceneCaptureToolset。负责离屏截图和视口录制。正式验收截图优先用它，可以得到无编辑器界面的干净画面。
- PerfToolset 系列。包含 GPU 分析、 CSV 分析、内存和统计工具集。性能阶段用它做帧率和显存定位。
- InputToolset 与 ShellToolset。前者做输入模拟，后者通过 PowerShell 执行本机命令。
- FabToolset。预留给 Fab 搜索和下载流程，正式开发取用免费建筑包时验证。

官方 Agent Skills 通过 ToolsetRegistry.AgentSkillToolset 加载。建景前优先加载 PlacingActors、DefaultOutdoorLighting、MaterialBasics 三个技能。PCG 工作加载 PCG 的图生成和运行时设置技能。截图诊断加载 SceneCaptureDiagnostics 技能。引擎目录 Extras 的 AgentTools Skills 下还有构建诊断、无头运行、日志排查和性能修剪等 Markdown 技能，性能阶段按需读取。

## 烟测结果

| 步骤 | 工具 | 结果 |
| --- | --- | --- |
| 读取当前场景 | LevelToolset.GetCurrentLevel 与 EditorAppToolset.GetVisibleActors | 通过，正确返回地图路径和对象引用 |
| 创建测试地图 | LevelToolset.CreateLevel | 通过，生成 MCP_SmokeTest 地图 |
| 生成测试对象 | LevelToolset.AddToSceneFromClass 与 AddToSceneFromAsset | 通过，生成点光源和立方体并返回引用 |
| 修改材质 | MaterialInstanceToolset 创建实例并设置 Color 向量参数 | 通过，参数回读值正确 |
| 修改灯光 | ObjectToolset.SetProperties 设置强度与颜色 | 通过，返回成功 |
| 分配材质 | ObjectToolset.SetProperties 设置立方体材质覆盖 | 通过，返回成功 |
| 保存场景 | LevelToolset.SaveCurrentLevel | 通过，地图文件落盘 |
| 运行游戏 | EditorAppToolset.StartPIE 与 StopPIE | 通过，运行状态可查，启停正常 |
| 截图 | EditorAppToolset.CaptureEditorImage | 通过，编辑器和 PIE 画面均成功保存 |
| Python 通道 | PythonScriptingTools.read_me 与 execute_python | 通过，脚本通道可用 |
| 清理 | LevelToolset.RemoveFromScene 加 Python 删除资产 | 通过，测试地图和对象已删除，回到 Entry 地图 |

截图证据文件为 Tools/smoke_clean1.png 与 Tools/smoke_cleanpie.png。完整工具模式快照保存在 Tools/mcp_tools.json。

## 已知坑

- list_toolsets 返回文本会被截断。需要完整工具集清单时，调用一个不存在的工具集名称，错误信息会列出全部可用工具集。
- 材质父级等资产引用需要完整对象路径，例如 BasicShapeMaterial 后面要带同名对象后缀，只写包路径会报无效对象路径。
- ObjectToolset.SetProperties 的 values 参数是 JSON 字符串，不是对象。属性名用反射原文，例如 Intensity、LightColor、OverrideMaterials。
- 删除已加载的地图资产时文件会残留到编辑器退出。清理顺序是先卸载回 Entry，再删除资产，最后核对磁盘文件。
- Entry 模板没有地面和灯光，PIE 视角全黑是模板本身的现象，不是运行失败。
- 编辑器必须带工程文件启动。裸启动 `UnrealEditor.exe`（不带 `.uproject` 参数）时 project_dir 指向 AppData 伪工程（`C:/Users/markx/AppData/Local/UnrealEngine/5.9/`），MCP 能连通但导入与地图不落仓库。冷启动前先确认命令行包含 `LakesideCottageUE.uproject`，并用 `unreal.Paths.project_dir()` 复核（2026-12-21 正式开发时实测踩过一次，退出重走正确命令后在仓库工程内重跑导入/建景脚本恢复）。
- UE Python `unreal.Rotator(a, b, c)` 的位置参数顺序是 roll、pitch、yaw。写旋转一律用关键字参数 `Rotator(roll=, pitch=, yaw=)`，否则 yaw 会误设到 pitch 把模型翻转。
- CaptureEditorImage 截的是整个编辑器界面，带工具栏。验收画面用 SceneCaptureToolset 离屏捕获。
- PostProcessVolume 用 AEM_MANUAL + bias 会让编辑器/PIE 视口近黑（离屏 SceneCapture 却正常，极易误判为场景损坏）。视口曝光用默认自动直方图；需要锁定曝光时先在视口客户端验证再定。另：PrimitiveComponent 没有 `collision_enabled` 属性，关碰撞要用方法 `set_collision_enabled(CollisionEnabled.NO_COLLISION)`；`SetVisibility` 不关碰撞。

## 正式开发默认路径

后续建景按以下顺序执行：优先用 MCP 原生工具操作编辑器，其次用 execute_python 做批量和原生未覆盖的步骤，再次用命令行无头脚本完成可重复的构建与截图，全部以实机截图和性能数据收尾。不要只用纯代码生成场景。

性能优化阶段用 PerfToolset 做 GPU 与 CPU 定位，结合 Unreal Insights 的追踪文件交叉验证。Insights 的 MCP 服务属于独立入口，性能阶段实测后补记到本文件。

## 本轮新增实测（2026-12-21 正式开发）

- FabToolset 的搜索与下载流程已实测通过：SearchFabListings 与 GetFabListingDetails 确认 Modular Rural Cabins 为 free（两档 license 均为 $0）；未接受 EULA 时 InstallFabListing 会被拒（提示用户在 Fab 页签接受，Agent 不能代点）；商品加入库后 SearchFabMyLibrary 返回 installable，InstallFabListing 以 handed-to-editor 方式启动下载导入，582 个资产落入 `Content/Modular_Rural_Cabin/`。详见 docs/VERIFICATION.md 的 Fab 核价与下载一节。
- 1920×1080 截图已实测通过：SceneCaptureToolset.Capture（Lit 模式）经 `Tools/capture_shots.py` 落盘 6 张验收图到 `docs/verification/`。
- 官方 Agent Skills 已实测加载：AgentSkillToolset.ListSkills/GetSkills 可取 PlacingActors、DefaultOutdoorLighting、MaterialBasics 正文。
- PerfToolset 已实测：GpuProfilerToolset.TriggerGPUProfile 取回 GPU 帧树，StatsToolset.GetFrameTimings 与 MemoryToolset.GetProcessMemory 均返回真实数值（见 VERIFICATION.md 性能数据）。

## 尚未验证项

- Unreal Assistant 面板接入 OpenCode 尚未实测。终端直连路径已满足开发需要，面板方式后续可选验证。
- Unreal Insights MCP 的启停追踪尚未实测。性能阶段验证。
