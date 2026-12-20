# 自动接力棒（HANDOFF · v3.0）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + [docs/REBOOT_BLUEPRINT.md](./REBOOT_BLUEPRINT.md)（v3.0）+ [室内视觉参考图库](./references/interior_vision/README.md) 后，直接执行下方「下一条提示词」即可。
> **维护规则**：每轮完成并验收后更新本文件与 [ROADMAP.md](../ROADMAP.md)，并按门禁自动 `git add -A` / `git commit` / `git push`。旧版 v2.0（M0–M5）详细历史记录已归档至 [docs/HISTORY.md](./HISTORY.md)。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage v3.0（P5 体验打磨与 P6 垂直切片验收）。先读 docs/REBOOT_BLUEPRINT.md（v3.0）、docs/references/interior_vision/README.md 与 ROADMAP.md。
1. 区分技术验收与体验验收：先查看制作人通过普通入口或 Play-V3.cmd 试玩后的最新反馈及 tools/capture/output/trials/*v3loop-* 中的记录（timing.json / feedback.txt / game.log）。在缺少制作人体验反馈时，不得大规模扩展新功能、新地图或新家具数量。
2. 结合 P5 八条设计原则按真实体验反馈逐项打磨：
   - 装修是创造而非机械清单（放宽客户自由搭配空间）
   - 先建立欲望再劳动（首单前即可逛商店看到心仪高价家具，保持合理成长梯度）
   - 建立家装审美基准（从现有 99 件家具筛选 15–20 件高质量协调资产，对照 docs/references/interior_vision/ 6 张参考图用现有宽敞房型做样板间视觉基准）
   - 休闲体验自愿、不设强制卡点；首单后强化下一单与未购家具/风景的期待
3. 验证走 tools/capture/capture.ps1 隔离桌面真实 GPU（同机位基线与 -Before 复拍、-Regression all；改 capture 工具另跑 test_review.py），同步 HANDOFF/ROADMAP，按门禁审查并提交推送。
```

---

## 二、当前状态（v3.0 路线 P0–P6）

| 阶段 | 状态 | 说明 |
|---|---|---|
| **P0 审计与蓝图锁版** | **已完成**（v0.39.0） | 完成代码/资产审计；`REBOOT_BLUEPRINT.md` 更新为 v3.0，同步 `VISION.md` / `ROADMAP.md` / `CLAUDE.md` / `AGENTS.md`；冻结废土生存、惊悚夜晚与施工限时；旧 v2.0 历史日志归档至 `docs/HISTORY.md` |
| **P1 核心翻新手感基线** | **已具备基线** | 复用清理垃圾抛投、Decal 污渍扫擦（含末 5 块金色微光引导）、修补锤、竖条滚刷、重物搬运、家具摆放与 ASMR 随机音高音效 |
| **P2–P4 最小可玩闭环** | **技术验收已完成，待制作人试玩**（v0.39.1） | 普通新开主线入口与 `Play-V3.cmd` 统一运行 v3.0 核心玩法（`v3_lifestyle` 持久化，旧 v1/v2 存档与历史回归兼容）；首单前即可按 `Tab` 浏览全家具商店建立欲望（价格梯度 ¥160–¥1,600，避免首单买空）；老顾栈桥棚屋交房结算 ¥1,200 + 讲究奖金 ¥300 并弹出游戏内 Before/After 对比面板；归家观景/看对岸 Horizon Beacon 亮灯/坐下/撸猫全为自愿体验，不再强制卡点或提示「试玩结束」，改为展示下一单委托与未购家具期待；6 张建筑与室内美学参考图已收入 `docs/references/interior_vision/` |
| **P5 体验与美学打磨** | **待制作人首轮试玩反馈** | 优先等制作人实机体验并反馈，随后制作 15–20 件精选资产的样板间视觉基准并逐项打磨 |
| **P6 30 分钟垂直切片验收** | 待 P5 完成 | 制作人通过蓝图 §5 七项最终验收问题后，再启动多委托、大空间房型升级与多风景区域扩展 |
