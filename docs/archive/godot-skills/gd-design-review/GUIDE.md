> 历史原文，仅供查阅。下文中的任务、命令和路径已过期。请使用 [UE 当前交接](../../../../unreal-lakeside/HANDOFF.md)。

---
name: gd-design-review
description: >-
  在编写任何新玩法、剧情机制、UI 流程或系统改动代码之前，进行魔鬼代言人式设计审查（影响面、共享状态冲突、支柱与冻结红线核查），输出 Go / Go with changes / Park / Reject 结论。
  适用于“我想加一个 X”“要不要把 Y 改成 Z”或改动涉及核心状态机/存档/跨模块信号时。
  不用于纯数值微调（用 gd-economy-balance）或纯渲染美化（用 game-visuals）。
---

# GD Design Review（改动前设计审查与影响面分析）

职责：**在写代码前拦截会破坏现有体验、违反蓝图支柱或扩大范围的设计，用代码与文档证据说话。** 没问题就直接说“无阻塞项”，不为了反对而反对。

## 1. 先读本项目权威依据

- [docs/REBOOT_BLUEPRINT.md](../../../docs/REBOOT_BLUEPRINT.md)（v3.0 唯一玩法权威文档：核心支柱、冻结红线、P5 八条原则、P6 验收标准）
- [VISION.md](../../../VISION.md) 与 [ROADMAP.md](../../../ROADMAP.md)（当前阶段与冻结范围）
- [docs/HANDOFF.md](../../../docs/HANDOFF.md)（当前接力任务与最新状态）

## 2. 静态依赖与共享状态影响面工具

本 Skill 附带纯 Python 标准库静态分析脚本（零外部依赖），可在改动前扫描 GDScript 状态读写热点：

```pwsh
python -I .agents/skills/gd-design-review/scripts/system_map.py godot-lakeside --impact <变量或系统名>
python -I .agents/skills/gd-design-review/scripts/system_map.py godot-lakeside --snapshot <临时路径>/before.json
python -I .agents/skills/gd-design-review/scripts/system_map.py godot-lakeside --diff <临时路径>/before.json
```

标记 `⚠`（被 ≥4 个系统写入）的变量为高危共享状态，任何新增写入方必须核对所有读取方的假设。注意：本项目状态主要保存在 `scripts/main.gd` 等场景脚本而非 Godot Autoload，直接运行 `system_map.py` 前需按 [references/system-map.md](references/system-map.md) 配置 `gd.config.json` 的 `state_owners`，或直接用 `rg` 手动核查关键状态读写方。

## 3. 审查六步法（动手前）

1. **一句话复述与痛点检验**：用一句话说清方案解决的**真实玩家痛点**。如果说不清解决什么玩家问题，这就是第一条反对意见。
2. **先立最佳版本（Steelman）**：说明这个想法最好的一面在哪里。
3. **影响面核查**：列出触及的状态变量、存档字段（`save_store.gd` 旧档兼容性）、信号与读取方（必要时跑 `--impact`）。
4. **冲突逐项核对（只记录有问题项）**：
   - **支柱与冻结红线**：是否违反 `REBOOT_BLUEPRINT.md` v3.0（如引入废土/限时/惊悚、在 P6 前扩新地图/家具/复杂金融、把自愿休闲变成强制任务）？
   - **重复与成本**：现有模块（手机、家用电脑、工单牌、图鉴商店、翻新动词）是否已覆盖类似功能？扩展旧模块是否更便宜？
   - **体验与认知负荷**：是否破坏慢节奏沉浸、增加无意义弹窗、削弱玩家创造自由或造成支配策略？
   - **技术与验证**：是否破坏极简 `main.tscn` 约定、v3 存档向后兼容或 `-Regression all`？
5. **分级列出反对意见（最多 5 条）**：

   | 严重度 | 问题 | 证据（文件:行号 / 蓝图条款） | 可行解法 |
   |---|---|---|---|
   | 🔴 Blocker | 违背蓝图支柱/冻结红线或破坏既有逻辑 | | |
   | 🟠 Risk | 体验隐患或高返工风险，需补设计 | | |
   | 🟡 Question | 意图不明确，需向用户确认 | | |

6. **给出明确结论**：**Go / Go with changes / Park（延后到 P6 后）/ Reject**，并给出成本最低的具体建议。用户拥有最终决定权：清晰提出一次证据后，尊重用户决策并执行，不反复争辩。
