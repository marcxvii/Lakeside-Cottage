# Godot 4.8 QA & Release Checklists（Lakeside Cottage）

## 1. 视觉截图核查（打开实际 PNG 逐张目视）

- [ ] 通过 `tools/capture/capture.ps1 -Fixed` 在隔离桌面真实 GPU 拍摄（非 `--headless`）
- [ ] 修改前后使用同一场景与机位（`-Before <基线目录>` 对比）
- [ ] 无黑屏、白屏、纯色帧或相机穿墙/陷入地面
- [ ] 家具、门窗、装饰物贴地（`y = 0`）无悬空、无穿模、无接缝漏光
- [ ] 昼夜与天气切换下亮度、水面反射、雾效与对岸 Horizon Beacon 清晰可读
- [ ] 所有可见 HUD、工单牌、手机/电脑界面文字无裁切、无重叠、无溢出

## 2. 玩家文案核查（硬门禁）

- [ ] `python -B tools/capture/check_copy.py` 返回零违规
- [ ] 逐张人工审读截图中的可见文字：无间隔号（`·`）、无竖线/斜杠/破折号拼接、短提示不加句号
- [ ] 任务指引直白写清眼下动作，人物对白自然不哄玩家、不替玩家解说感受
- [ ] 无残留的旧版 v2.0 废土/惊悚/对讲机/灯油惩罚文案

## 3. 交互与回归核查

- [ ] `pwsh -NoProfile -File tools/capture/capture.ps1 -Regression all` 全部通过（存档 + 剧情）
- [ ] 引擎日志无新增 `SCRIPT ERROR`、`ERROR:` 或无效 `res://` 路径警告
- [ ] 涉及交互改动时，已核验实际操作路径（如接单 → 施工 → 验收 → 领酬 → 买家具摆放 → 归家）
- [ ] 存档向后兼容：`save_store.gd` 原子写入、旧档缺失字段自动补默认值、读档后 `funds` 与 `horizon_lights` 完整自愈

## 4. 发布前核查（仅发版时执行）

- [ ] `godot-lakeside/version.json` 版本号、buildNumber 与更新说明已同步更新
- [ ] `export_presets.cfg` 与调试开关检查完毕（不在发布包暴露开发调试快捷键或残留测试存档）
- [ ] 所有新增贴图、模型、`.import` / `.uid` 文件已纳入 `git status` 并准备随提交推送
- [ ] 汇报中明确区分“自动化技术验收通过”与“主观体验待制作人实机试玩确认”
