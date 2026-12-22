---
name: ue59-mcp-workflow
description: UE 5.9 官方 Unreal MCP（端口 8090）与编辑器 Python 安全操作规范。在通过 MCP 连接运行中的编辑器、操控地图/Actor/材质/灯光/PCG、下载 Fab 资产或执行 execute_python 时使用。
---

# UE 5.9 官方 Unreal MCP 与编辑器 Python 工作流

本项目官方 MCP 服务固定监听 **`http://127.0.0.1:8090/mcp`**（避开 `8000` 端口冲突，Antigravity / OpenCode / Codex 全对齐）。

## 1. 启动与会话自检（每次操作前必做）
1. 运行 `python unreal-lakeside/Tools/check_env.py`；若 `MCP :8090` 离线，使用根目录 `Open-UE-Editor.cmd` 或带工程参数的命令启动：
   ```powershell
   & 'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe' 'D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject' -ModelContextProtocolPort=8090
   ```
2. **严禁裸启动 `UnrealEditor.exe`**（不带 `.uproject` 会指向 AppData 伪工程，资产不落仓库）。
3. 首次连接后先复核 `unreal.Paths.project_dir()` 指向 `D:/Lakeside-Cottage/unreal-lakeside/`。
4. 退出编辑器优先调 MCP `ExitEditor`，不要强杀进程导致 `.umap` / `.uasset` 丢失。

## 2. 工具调用优先级与搜索模式
- **优先级**：MCP 原生工具（EditorToolset / ActorToolset / MaterialInstanceToolset / PCGToolset / SceneCaptureToolset） > `PythonScriptingTools.execute_python`（批量建景补充） > 命令行无头脚本。
- **工具搜索模式**：`tools/list` 只返回 4 个发现工具；调用时**必须同时传 `toolset_name` 和 `tool_name`**（如 `EditorToolset.LevelToolset` + `GetCurrentLevel`）。
- 若 `list_toolsets` 返回被截断，请求一个不存在的工具集名即可从报错里拿到完整清单。
- 建景前通过 `ToolsetRegistry.AgentSkillToolset` 加载官方技能：`PlacingActors`、`DefaultOutdoorLighting`、`MaterialBasics`；做 PCG 或截图排查时加载对应 PCG / `SceneCaptureDiagnostics` 技能。

## 3. UE 5.9 已实测踩坑红线（禁止重犯）
1. **Rotator 顺序**：`unreal.Rotator(a, b, c)` 位置参数是 `(roll, pitch, yaw)`，**一律写关键字参数** `unreal.Rotator(roll=0, pitch=0, yaw=...)`。
2. **关闭碰撞**：`PrimitiveComponent` 无 `collision_enabled` 属性，`SetVisibility` 也不关碰撞；必须调用 `set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)`。
3. **`ObjectToolset.SetProperties`**：`values` 必须是 **JSON 字符串**，属性名用反射原文（`Intensity`、`LightColor`、`OverrideMaterials`）。
4. **资产引用路径**：材质父级等需完整对象路径（带同名对象后缀，如 `/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial`）。
5. **删除已加载地图**：先卸载切回 `Entry`，再删除资产并核查磁盘文件。
6. **Fab 许可边界**：Agent 不得代点 Fab EULA；遇到未加入库/未同意许可时清楚提示制作人本人在编辑器 Fab 页签点一下，再续接下载。
7. **Binary 资产纪律**：`.uasset` / `.umap` 是二进制，严禁用文本工具直接编辑。
