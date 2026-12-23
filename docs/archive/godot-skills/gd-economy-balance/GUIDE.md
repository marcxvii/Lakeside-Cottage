> 历史原文，仅供查阅。下文中的任务、命令和路径已过期。请使用 [UE 当前交接](../../../../unreal-lakeside/HANDOFF.md)。

---
name: gd-economy-balance
description: >-
  建模与验算极简单货币经济（¥）、委托基础报酬与讲究奖金、家具价格梯度（¥160–¥1,600）、工具升级性价比与长期成长消耗曲线，附带 economy_sim.py 静态验算工具。
  适用于调整委托报酬、家具定价、工具升级回报，或排查“首单就能买空商店”“买不起心仪家具缺乏动力”“后期货币膨胀”等经济体验问题。
  不用于规划系统解锁先后顺序（用 gd-pacing-progression）或立项前功能审查（用 gd-design-review）。
---

# GD Economy & Balance（极简经济与成长曲线验算）

平衡的目标是**让每一笔收入都有明确期待、每一次购买都有取舍感**。本项目采用极简单货币（`¥`）闭环，前期不做复杂贷款、多货币或股票金融（见 [docs/REBOOT_BLUEPRINT.md](../../../docs/REBOOT_BLUEPRINT.md) §3.2、§4.2）。

## 1. 本项目经济设计基准

- **收入来源（Sources）**：委托基础报酬 + 满足客户偏好的讲究奖金（如首单老顾棚屋基础 `¥1,200` + 讲究奖金 `¥300` = 最高 `¥1,500` + 二级工具升级）。
- **主要消耗（Sinks）**：家具商店按品类分梯度定价（约 `¥160–¥1,600`），取消摆放/拆解全额退款（零误操作惩罚）；中长期由更大房型与高阶家装建立持续期待。
- **体验目标**：首单前逛商城能看到买不起的心仪大件（建立赚钱欲望）；完成首单后能立刻买下 4–6 件显著改变小屋氛围的家具，但仍买不空商城（留下下一单动力）。

## 2. 经济与阶梯曲线验算工具

本 Skill 附带纯 Python 标准库脚本（零外部依赖）：

```pwsh
# 检查阶梯定价/报酬增幅（参考 ×1.2 经验区间，避免无意义平缓或陡峭断层）
python -I .agents/skills/gd-economy-balance/scripts/economy_sim.py curve 160 240 360 540 850 1400

# 按真实代码数值运行多阶段来源-池-消耗模拟（Monte Carlo）
python -I .agents/skills/gd-economy-balance/scripts/economy_sim.py sim <model.json> --runs 2000

# 检查指数成长曲线是否后期爆炸
python -I .agents/skills/gd-economy-balance/scripts/economy_sim.py growth --base 160 --rate 1.25 --levels 10
```

更多公式（边际递减、软上限、来源/消耗比与通胀诊断）按需阅读 [references/balance-math.md](references/balance-math.md)。

## 3. 工作流

1. **明确要解的经济问题**：例如“完成首单后玩家能买到几件核心家具？剩余多少钱？是否还能保持第二单欲望？”。
2. **全部数值从真实代码取样**：从 `godot-lakeside/data/`、`craft_catalog.gd`、`commission_manager.gd` 提取真实报酬与价格（标注 `文件:行号`），严禁凭感觉拍脑袋。
3. **跑曲线/模拟验算**：检查是否存在必买支配项、无用鸡肋项、首单买空商店或两单后货币无处消耗的通胀问题。
4. **单变量调优与实机确认**：每次只调一组参数，输出 `参数 · 旧值 · 新值 · 文件 · 原因 · 模拟对比` 表；若改动影响旧存档 `funds`，同步验证 `save_store.gd` 兼容性。
5. **区分数值验算与真实感受**：脚本只能验证数学合理性，定价“值不值”最终以实机试玩为准。
