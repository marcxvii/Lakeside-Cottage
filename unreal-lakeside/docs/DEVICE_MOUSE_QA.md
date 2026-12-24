# 设备鼠标交互与焦点复核

2026-12-24。承接 [设备复核](DEVICE_QA.md) 留下的两项：鼠标点击后的 Slate 焦点分发未实测、电脑打开时底部仍保留擦洗提示。范围仅限既有手机、电脑、任务追踪器与 HUD 提示层，不新增地图、委托、资产或存档字段。

## 问题根因

1. **点击按钮后快捷键失效**：`BuildActionButton` 使用默认 `SButton`（默认可聚焦）。玩家鼠标点按钮后键盘焦点落在按钮上，焦点路径从 `SWindow` 进入 HUD 控件而不再经过 `SViewport`：
   - `Tab` 被 `SWidget::OnKeyDown` 识别为 Slate 焦点导航（`bTabNavigation` 默认开启）直接吞掉，走不到角色的换页绑定；
   - `Enter` 与空格被映射为 Slate `Accept`，`SButton` 直接消费并重新触发该按钮，邮件页回车接单/交房失效；
   - `Esc`、`M`、`F` 冒泡到 `SWindow` 后无控件处理；非编辑器游戏运行未绑定 `UnhandledKeyDownEventHandler`，事件不再进入 `FSceneViewport::OnKeyDown` 与角色输入。
   - 旧 `check_device.py` 直接调用 `PC->InputKey` 发键，绕过了 Slate 焦点路由，因此此前未暴露。
2. **不适用提示残留**：打开设备只切换了设备遮罩与任务追踪器可见性，中心交互提示 `PromptPill`、底部工具提示 `ToolPill` 与准星仍按原状态显示。电脑窗高 640，底部工具提示露出在电脑窗外的半透明暗色背景上。
3. **背景点击穿透与输入冗余**：非按钮区域点击原先未被设备遮罩消费，可能落回底层视口；角色 `HandleMove`、`HandleLook` 与持续擦洗的 `UpdateToolAction` 只靠 `SetIgnoreMoveInput/LookInput` 与开关前手动松键，缺少自身设备状态守卫。

## 改动

- `BuildActionButton` 设 `.IsFocusable(false)`，点击回调结束后若设备仍开着立即归还游戏视口焦点；`DeviceOverlay` 背景 `OnMouseButtonDown` 返回 `FReply::Handled()` 吞掉点击（点暗色背景不关闭设备，与原有按键说明一致）。
- 设备打开时、按钮点击后以及 `ALakesideHUD::Tick`（仅在 `bDeviceOpen` 且 Actor 未销毁时）将键盘焦点保持在游戏 `SViewport`。鼠标点击与所有快捷键因此同时可用，不再需要靠 Tab 在按钮间移动焦点。
- 新增 `RefreshHudChromeVisibility` 并缓存 `bHasContextPrompt`、`bShowToolPrompt`：设备打开时隐藏准星、交互提示与工具提示（任务追踪器原有隐藏保留）；设备打开期间目标变化仍更新缓存，关闭设备后按最新状态恢复或保持隐藏。
- 角色 `HandleMove`、`HandleLook`、`UpdateToolAction` 在 `DeviceOpen()` 时直接返回（后者同时清 `bPrimaryHeld` 停止擦洗/刷漆）。`EndPlay` 在原有输入恢复后复位 `bDeviceOpen` 并停用 Tick，避免销毁尾帧钉焦点。

## 验证方法与结果

从仓库根目录运行 `python -B unreal-lakeside/Tools/check_device_mouse.py`。沿用隔离 Win32 桌面、独立 UserDir 与 `DisplayTrial` 测试槽，带 `-AgentMode` 与槽位双重守卫。QA 通过 `FSlateApplication::ProcessMouseMoveEvent`、`ProcessMouseButtonDownEvent/UpEvent` 与 `ProcessKeyDownEvent/UpEvent` 注入事件，完整走 Slate 命中测试、鼠标捕获与焦点路径，而非直接向角色 `PC->InputKey` 发快捷键。

单进程共 15 个检查阶段（0–14）加收尾断言全部通过，完成时游戏内时间 8.18 秒（早于抵岛来电最早 25 秒门槛，全程未触发来电抢 M 键）：

- 泥渍旁持拖把初始同时确认工具提示、中心交互提示与准星可见；M 开手机后三者与任务追踪器全部隐藏，鼠标显示且移动/视角输入锁定。
- 真实鼠标点击手机底栏「任务」、点击「棚屋清单」「小屋清单」切换清单；点击后 Tab 换页正常，焦点始终在游戏视口。
- 点击手机外暗色背景：断言鼠标按下事件已被 Slate 处理，手机未关闭、污渍进度为 0。再点击「收起」关闭手机：提示与准星恢复，D 平移位移超过 10 cm。
- M 重开手机点「家具」页，设备打开期间转头离开泥渍，再按 M 关闭：工具提示恢复，中心交互提示按新目标正确保持隐藏（不残留旧提示）。
- 书桌旁按 F 开电脑（仍持拖把）：底部擦洗提示、交互提示、准星与任务卡均隐藏。
- 点击「委托」后 Tab 连翻两页到「财务」；点击「邮件」后按回车成功接单（状态 Accepted、余额 ¥160）；再点「财务」后按回车未误交房、余额仍 ¥160。
- 点击「委托」后按 F 关电脑；F 重开点标题栏「关闭」后回开阔位置 D 移动恢复；再 F 开点「家居商城」后按 Esc 关闭。
- 回泥渍处持拖把左键擦洗进度增长，截图中中心提示「按住左键继续擦洗 已擦净 40%」与底部工具提示均恢复。

门禁与审查：

- 完整 Editor 目标编译链接通过。注：本机环境拦截了 UBT 派生的子进程（UBA/cl/link/dotnet 报退出码 5），故三个改动编译单元、lib 与 Editor DLL 链接及 `WriteMetadata` 均按 UBT 生成的原始 `.rsp` 与参数直接调用 MSVC `cl`/`link` 和 `dotnet` 执行，退出码全为 0，生成的 `UnrealEditor-LakesideCottageUE.dll` 已加载实测。
- `check_copy.py` 通过（53 文件、240 条中文，无禁用字符）；`check_routes.py` 通过；回归 `check_device.py` 4 进程 48 阶段全部通过；真实存档哈希前后完全未变。
- 官方 `ue_log_digest.py` 检查日志 0 Error（警告为既有插件/配置优先级与编辑器工厂类）。独立只读差异审查无 Critical/High；初审指出的遮罩测试假阳性风险（Medium）与上下文提示覆盖、EndPlay 状态（Low）三项均已修复并复测通过。

五张最终 1600×900 含 UI 实拍均已逐张打开审读，所有可见文字无间隔号、竖线、斜杠、破折号等禁用分隔符，短提示无句号：

- [手机打开无世界提示](verification/device_mouse/devmouse_01_phone_no_world_prompts.png)：底部干净无擦洗提示、无准星。
- [点击棚屋清单后](verification/device_mouse/devmouse_02_phone_shed_list_clicked.png)：「棚屋清单」薄荷绿选中，列出两件棚屋事项。
- [电脑打开无底部擦洗提示](verification/device_mouse/devmouse_07_desktop_no_tool_prompt.png)：窗外底部不再显示拖把操作条，邮件页为待接单。
- [点击邮件后回车接单](verification/device_mouse/devmouse_09_mail_enter_after_click.png)：角标变「进行中」，追加接单正文，余额 ¥160。
- [关闭设备后擦洗恢复](verification/device_mouse/devmouse_14_scrub_after_devices.png)：中心进度提示与底部工具提示恢复，实际擦到 40%。

状态与日志摘要见 [result.json](verification/device_mouse/result.json)。

## 验证边界

- 鼠标与键盘事件在 `FSlateApplication` 事件入口注入，未在 Windows 层移动真实系统鼠标（未调用 `SetCursorPos` 或 `SendInput`），完全不触碰用户桌面键鼠。
- 未覆盖 Alt+Tab 切出后再点回的 OS 激活流程、手柄导航、滚动条拖拽、手机长列表滚到底，以及开场来电响铃期间同时点击设备的组合。来电期间按 M 优先接听电话为既定设计。
- 鼠标点选与提示切换的观感、快捷键顺手程度仍待制作人自然试玩反馈，不代签主观体验或 M6。
