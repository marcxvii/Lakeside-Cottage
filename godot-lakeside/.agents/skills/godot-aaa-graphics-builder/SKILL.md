---
name: godot-aaa-graphics-builder
description: >-
  基于实机截图的 Godot 4.8 写实画质分级打磨与视觉评分卡（Visual Scorecard）。
  适用于样板间视觉基准建设、整体画质升级、室内外光影/材质/构图重构、翻新前后反差强化，或画面显得粗糙/像原型时的系统性美术提升。
  不用于单纯的交互手感（用 game-feel）或纯回归测试与发布检查（用 godot-qa-release）。
---

# Godot 4.8 写实画质打磨与视觉评分卡

**铁律**：绝不靠加 Glow、浓雾或暗角让简陋几何“看起来高级”。必须严格按顺序推进：**空间尺度与形体 → PBR 材质与接缝 → 自然与室内层次光影 → 克制后处理与事件粒子**。

## 1. 阶段入口与项目红线

- **视觉基准**：对照 [docs/references/interior_vision/README.md](../../../docs/references/interior_vision/README.md) 的 6 张参考图与 [docs/REBOOT_BLUEPRINT.md](../../../docs/REBOOT_BLUEPRINT.md) §4.1–§4.2（P6 垂直切片验收前**冻结新增地图与扩充家具数量**，优先从现有 99 件家具中精选 15–20 件打磨样板间基准）。
- **免鉴权资产途径**：若确需替换破损/低质贴图或道具，仅使用 `AGENTS.md` 规定的免鉴权 CC0 途径（Poly Haven `nor_gl`、ambientCG `NormalGL`、Quaternius / Kenney / Poly Pizza `.glb` + `Cosmo Tree Gen`），**不需要**付费第三方 AI 生成器凭据。
- **性能红线（Mac M 系列 & Windows 集显）**：Godot 4.8 Forward+，启用 ACES Filmic + SSAO + 节制 Glow（`≥ 1.2`），默认关闭 SDFGI/SSIL；森林与草海必须 `MultiMeshInstance3D` 合批并启用 Limited Mipmaps + 距离缩隐。

## 2. 按需加载的参考文档

- 评分或判定画质达标前，读取 [references/visual-scorecard.md](references/visual-scorecard.md)。
- 调整渲染管线、光照、阴影、材质、雾效或后处理前，读取 [references/render-recipes.md](references/render-recipes.md)。

## 3. 标准打磨流程

1. **基线实机截图**：运行 `.\tools\capture\capture.ps1 -Fixed -Scenario <受影响场景> -Output <基线目录>`（室内用 `scenarios/apartment.json` 或 `scenarios/decor.json`，室外用 `scenarios/biomes/lakeside.json` / `scenarios/orbit.json`），直接打开 PNG 逐张审视。
2. **现状打分**：按 `references/visual-scorecard.md` 逐项打分（0–3 分），列出所有触发 Automatic Failure 的致命项（穿插、悬空、塑胶感、死黑/过曝、翻新前后反差不足、文字裁切等）。
3. **逐层修复弱项**：
   - 先修空间比例、家具贴地（`y = 0`）、墙体/门窗接缝与穿模。
   - 再修 PBR 材质对比（粗糙度、法线 `nor_gl`、材质角色区分、翻新前后的脏旧/洁净反差）。
   - 再调自然天光、室内暖光层次、接触阴影与湖面/对岸 Horizon Beacon 远景反光。
   - 最后补克制后处理与轻量事件粒子（木屑、清洁泡沫、壁炉火星、雨雪遮罩）。
4. **复拍对比与性能核验**：用 `-Before <基线目录>` 复拍到新目录，目视对比每一张 PNG；涉及性能敏感改动时单独跑 `-Scenario scenarios/motion.json -Samples 180 -AllQualities`。
5. **输出报告**：汇报改前/改后评分卡、每项实机截图证据、修改文件、性能变化及仍未达标的明确下一步。
