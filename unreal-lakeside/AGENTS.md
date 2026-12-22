# Lakeside Cottage — UE 5.9 (`unreal-lakeside/`) 开发与 MCP 规则

本文件仅作用于 `unreal-lakeside/` 目录。产品方向与玩家文案红线仍以仓库根目录 [AGENTS.md](../AGENTS.md) 与 [docs/REBOOT_BLUEPRINT.md](../docs/REBOOT_BLUEPRINT.md) 为准。

## 1. 本机已就绪工具链（2026-12-22 核验）
- **引擎**：Unreal Engine `5.9.0`（Changelist `61469031`），路径 `D:\ue5.9\UE_5.9\`
- **C++ 编译环境**：VS 2022 Build Tools `17.14.38010.16`（MSVC `14.44.35230.0`，Windows 11 SDK `10.0.26100.0`，`.NET 4.8 Targeting Pack`），`UnrealBuildTool -Mode=ValidatePlatforms -Platforms=Win64` 已通过（`VALID`）
- **渲染管线**：默认 RHI `DirectX 12`，目标着色器格式 `SM6`（`PCD3D_SM6`）已启用，Nanite 与软件 Lumen 可用；硬件基准 **RTX 5060 Laptop 8GB**，纹理池预算 `2500MB`
- **架构路线**：新玩法优先走 **C++ 核心逻辑 + 蓝图/UMG 薄壳表现**，不要用纯蓝图堆积复杂状态机

## 2. 官方 Unreal MCP 启动与接入
- **服务地址**：`http://127.0.0.1:8090/mcp`（Streamable HTTP，仅本机回环；已写入 Antigravity 全局 `~/.gemini/config/mcp_config.json` 的 `unreal-mcp`）
- **必带工程参数启动**（禁止裸启动 `UnrealEditor.exe`，否则会落入 AppData 伪工程）：
  ```powershell
  & 'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe' 'D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject' -ModelContextProtocolPort=8090
  ```
- **启动后核查**：
  1. 确认端口 `8090` 未被其他本地服务占用（原默认 `8000` 与 `oa-web` 的 Umi dev server 冲突，现已统一切换至 `8090`）。
  2. 先通过 Python 复核 `unreal.Paths.project_dir()` 指向 `D:/Lakeside-Cottage/unreal-lakeside/`。
  3. 关闭编辑器优先调用 MCP 的 `ExitEditor`，不要直接强杀进程。
- **工具搜索模式约定**：
  - `tools/list` 默认只暴露 4 个发现工具：`list_toolsets`、`describe_toolsets`、`describe_tools`、`call_tool`。
  - 调用工具集内工具时必须**同时传入工具集名和工具名**（例如 `EditorToolset.LevelToolset` + `GetCurrentLevel`）。
  - 建景前优先加载官方 Agent Skills：`PlacingActors`、`DefaultOutdoorLighting`、`MaterialBasics`。
  - 正式操作优先级：MCP 原生工具 > `execute_python` 批量补充 > 命令行无头构建。

## 3. 已踩坑红线（禁止重犯）
1. **旋转参数顺序**：UE Python `unreal.Rotator(a, b, c)` 是 `(roll, pitch, yaw)`，一律改用关键字参数 `unreal.Rotator(roll=, pitch=, yaw=)`。
2. **开关碰撞**：`PrimitiveComponent` 无 `collision_enabled` 属性，`SetVisibility` 不关碰撞；必须调用 `set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)`。
3. **曝光黑屏**：`PostProcessVolume` 使用 `AEM_MANUAL` + bias 会导致编辑器/PIE 视口近黑（离屏截图却正常）；视口曝光默认保持自动直方图，调整前必须在视口客户端核验。
4. **验收截图口径**：`EditorAppToolset.CaptureEditorImage` 含编辑器 UI，正式视觉验收优先用 `SceneCaptureToolset.Capture` 离屏 Lit 模式截图（并核查前台 PIE 真实 FPS）。
5. **属性设置格式**：`ObjectToolset.SetProperties` 的 `values` 参数必须是 JSON 字符串，属性名使用反射原文（如 `Intensity`、`LightColor`、`OverrideMaterials`）；材质父级路径须带同名对象后缀。
6. **资产授权与 Git 边界**：第三方 Fab 内容（如 `Content/Modular_Rural_Cabin/`）和可再生导入缓存（`Content/CC0Import/`）保持 `.gitignore` 排除，不得提交；接受 Fab EULA 必须由制作人本人点击。
7. **删除已加载地图**：先卸载回 `Entry`，再删除资产并核对磁盘文件。
