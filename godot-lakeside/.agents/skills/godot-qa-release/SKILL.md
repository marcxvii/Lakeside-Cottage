---
name: godot-qa-release
description: >-
  Godot 4.8 实机运行、隔离桌面真实 GPU 截图对比、玩家文案门禁、存档/剧情自动化回归、交互路径实测与发布前检查。
  适用于画质/UI/场景/交互/存档改动后的验收、排查 SCRIPT ERROR/ERROR 报错、核查 version.json 与导出发布风险。
  不用于改动前的策划评审（用 gd-design-review）或纯美术方向探索（用 game-visuals）。
---

# Godot 4.8 实机验证、GPU 截图与发布验收

目标：**用真实 GPU 画面、真实输入路径与零报错日志证明改动可用，并诚实区分“技术验收通过”与“玩家主观体验待试玩”。**

## 1. 严守本项目验证红线（不可违背）

- **禁止前台启动游戏**：Windows 下所有图形运行、截图、存档与剧情回归**必须**通过 `tools/capture/capture.ps1` 在独立隔离 Win32 桌面运行，严禁直接执行 `godot --path godot-lakeside` 拉起前台窗口或抢占键鼠焦点。
- **禁止 `--headless` 截图**：`--headless` 仅可用于纯脚本语法/解析检查（`godot --path godot-lakeside --headless --quit`），绝不可替代真实 GPU 截图。
- **玩家文案为第一道硬门禁**：每次验收必跑 `python -B tools/capture/check_copy.py`，并逐张打开受影响的 PNG 原图人工审读全部可见 HUD/提示/工单/按钮文字。
- **严禁造假过检**：遇到报错、缺图或阈值失败必须先查日志修根因，禁止改名补图、放宽阈值或屏蔽新错误。

## 2. 标准验收命令矩阵

```pwsh
# 1. 玩家文案硬门禁
python -B tools/capture/check_copy.py

# 2. 存档与剧情自动化回归（全量，隔离桌面）
pwsh -NoProfile -File tools/capture/capture.ps1 -Regression all

# 3. 真实 GPU 截图（改前基线 → 改后同机位对比，-Output 必须是新目录）
.\tools\capture\capture.ps1 -Fixed -Scenario scenarios/biomes/lakeside.json -Output <基线目录>
.\tools\capture\capture.ps1 -Fixed -Scenario scenarios/biomes/lakeside.json -Output <改后目录> -Before <基线目录>

# 常用专项场景（按改动范围单选）
# 室内光照: scenarios/apartment.json   | 家装/蓝图: scenarios/decor.json
# 房屋环绕: scenarios/orbit.json       | UI/菜单:   scenarios/ui.json
# 交互链路: scenarios/interactions.json| 公共渲染:  -Suite world
# 跨系统全量: -Suite all -Fixed        | 性能采样:  -Scenario scenarios/motion.json -Samples 180 -AllQualities
```

完整视觉、交互、存档与发布核查清单按需阅读 [references/qa-checklists.md](references/qa-checklists.md)。

## 3. 执行与汇报步骤

1. **先查日志错误**：确认运行输出中零 `SCRIPT ERROR` / `ERROR:` / 缺失 `res://` 路径或资源加载失败。
2. **肉眼检查实际 PNG**：用图片读取工具打开关键原图与对比拼图，逐项核查遮挡、穿插、悬空、亮度、倒影、雾、文字裁切与翻新前后反差（统计指标不能替代肉眼检查）。
3. **核验交互路径**：涉及交互、手机/电脑或委托流程改动时，验证完整操作路径与存档读档自愈（含 `Horizon Beacon` 与 `funds` 持久化）。
4. **发布前核查（仅发布版本时）**：核对 `godot-lakeside/version.json`、`export_presets.cfg`、调试入口隔离及新增 `.import`/`.uid` 资产均已纳入 Git。
5. **清晰交付结论**：首行给出 `PASS / FAIL`，附上报告路径、测试机位与画质档位、文案/回归结果、发现与修复项，以及明确标注“自动化验证通过，主观手感/好玩度待制作人实机试玩确认”。
