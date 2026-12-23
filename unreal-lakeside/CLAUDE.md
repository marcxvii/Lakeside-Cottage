# CLAUDE.md — UE 5.9 (`unreal-lakeside/`)

本目录是《Lakeside Cottage》当前**唯一主开发工程**（Unreal Engine 5.9，C++ Core + Blueprint/UMG 薄壳）。

## 新会话自动接力（必读顺序）
1. [HANDOFF.md](./HANDOFF.md) — **唯一入口**（用户说「继续」/「接着做」时直接执行其中「一、下一条任务」）。
2. [AGENTS.md](./AGENTS.md) — UE 5.9 工具链、MCP `8090` 端口、Skill 路由表、已踩坑红线、提交与文案门禁。
3. [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) — v3.0 唯一权威产品与技术蓝图（徒步 + 装修）。
4. [docs/ROADMAP.md](./docs/ROADMAP.md) — M0–M6 可勾选里程碑。

## 快速命令（从仓库根目录执行，打开前台编辑器须获得授权）
```powershell
# 1. 环境自检（UE / VS BuildTools / SDK / MCP 8090 / Git）
python unreal-lakeside/Tools/check_env.py

# 2. 启动带 MCP 8090 的编辑器（也可双击根目录 Open-UE-Editor.cmd）
& 'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe' 'D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject' -ModelContextProtocolPort=8090

# 3. 完整编译（先关编辑器或使用 Live Coding）
& 'D:\ue5.9\UE_5.9\Engine\Build\BatchFiles\Build.bat' LakesideCottageUEEditor Win64 Development -Project="D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject"

# 4. 日志快速分诊
python 'D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\ue_log_digest.py' 'D:\Lakeside-Cottage\unreal-lakeside\Saved\Logs\LakesideCottageUE.log'
```
