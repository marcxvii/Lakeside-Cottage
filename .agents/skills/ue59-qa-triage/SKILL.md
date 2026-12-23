---
name: ue59-qa-triage
description: UE 5.9 自动化验收、-AgentMode 无头运行、官方日志/崩溃分诊脚本、SceneCaptureToolset 离屏 GPU 截图与 Git/Fab 资产边界核查。在完成功能模块、排查崩溃/黑屏/报错或收尾提交推送前使用。
---

# UE 5.9 自动化验收、日志分诊与交付门禁

结合 UE 5.9 官方 `D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\` 工具套件（优先直接调用，不重复造轮子）。

## 1. 无头运行与 `-AgentMode` 规范
- 所有无人值守命令行运行必须加 **`-AgentMode -ExitTimeout=120 -NoProgressTimeout=60`**（防弹窗卡死，崩溃转为明确退出码）：
  - `0` 正常、`1` 错误、`3` 致命/崩溃、`124` 超时、`125` 无进展、`126` 挂起、`130` 被杀。
  - **退出码 0 不代表完全成功**：必查 `Saved/Logs/*.result.json` 中的 `reason` 与错误计数。
- 深度用法见引擎内置技能：
  - `D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\Skills\unreal-headless-run\SKILL.md`
  - `D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\Skills\unreal-log-triage\SKILL.md`

## 2. 一键日志与崩溃分诊
```powershell
# 日志摘要与报错定位
python 'D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\ue_log_digest.py' 'D:\Lakeside-Cottage\unreal-lakeside\Saved\Logs\LakesideCottageUE.log'

# 崩溃转储快速分析（若出现 Crash）
python 'D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\ue_crash_triage.py' 'D:\Lakeside-Cottage\unreal-lakeside\Saved\Crashes'

# Unreal Insights / Trace 热点排行（性能深挖阶段）
python 'D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\ue_trace_top.py' <trace.utrace>
```

## 3. 真实 GPU 截图与性能口径（分开记录）
- **视觉验收图**：优先用 MCP `SceneCaptureToolset.Capture`（Lit 模式，1920×1080 离屏干净图）；禁止用带工具栏的 `CaptureEditorImage` 冒充验收图。每次截完必须**实际打开 PNG 用肉眼检查**穿模、悬浮、漏光、边缘、倒影与全部可见文字。
- **性能数据与热点定位**：`PerfToolset`（`GpuProfilerToolset`、`CsvProfilerToolset`、`StatsToolset`、`MemoryToolset`，已通过 `AllToolsets` 启用）用于抓取 GPU Pass 帧树、帧耗时与进程内存；要定位到**具体重资产/重材质/DrawCall** 时，配合控制台统计（`stat scenerendering` / `memreport`）与 `Unreal Insights` `.utrace` + `ue_trace_top.py` 交叉分析。明确区分「后台节流估算 FPS」和「前台 PIE 实测绝对 FPS」，不混淆口径。

## 4. 交付与 Git 边界检查
1. 核查 `git status`：第三方 Fab 包（如 `Content/Modular_Rural_Cabin/`）、`Content/CC0Import/`、`Intermediate/`、`Saved/`、`Binaries/`、`DerivedDataCache/` 必须被 `.gitignore` 排除，不得进 Git。
2. 涉及 3 个及以上代码文件（`.h`/`.cpp`/`.py`）或核心底层修改时，先做只读 `git diff` 审查（修完 `Critical/High`，上限 1 轮）。
3. 同步更新 [HANDOFF.md](../../../unreal-lakeside/HANDOFF.md) 与 [ROADMAP.md](../../../unreal-lakeside/docs/ROADMAP.md)，再执行 `git add -- <本次文件>`、`git commit`、`git push` 并核对远程已同步。

涉及 UI 或文字先运行 python -B unreal-lakeside/Tools/check_copy.py。离屏场景截图不包含完整 HUD，需另验实际 UI。禁止抢占用户桌面。
