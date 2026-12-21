# UE 5.9 验证记录

本文件记录环境事实、阻塞处理、交付状态和实测数据。没有装机实测的内容标为待验证，不用文档描述代替运行结果。

## 环境事实

- 工作站显卡为 NVIDIA GeForce RTX 5060 Laptop GPU，显存 8151MiB，驱动版本 616.56。
- 处理器为 Intel Core Ultra 9 285H，内存约 31.4GB。
- D 盘剩余约 348GB，C 盘剩余约 262GB。
- Epic Games Launcher 已安装，位置在 `D:\Epic Games\Launcher`。
- Unreal Engine 5.9 尚未安装。本机没有找到 UnrealEditor.exe，注册表和常见安装目录均无 UE 记录。
- Visual Studio 未安装。本工程是纯蓝图工程，不需要 VS 才能打开和运行。
- UE 5.9 正式版于 2026 年 12 月 10 日发布，内置 Unreal MCP、Unreal Assistant、Fab Agent API 和 Unreal Insights MCP 入口。降级到旧版本不符合本轮要求，不做降级。

## 阻塞记录与处理

阻塞一：引擎缺失。安装 UE 5.9 需要在 Launcher 中登录 Epic 账户后下载。这一步只能由制作人完成，Agent 无法代替登录。处理方式是先完成全部可自主推进的工程骨架、配置、脚本和 CC0 资产准备，安装完成后在同一工程继续场景搭建和实测。

阻塞二：Fab 登录门槛。Fab 官方文档确认即使免费资产也必须登录后才能下载。处理方式是先用免登录的 CC0 资产搭建环境和外景候选，登录后优先取 Modular Rural Cabins 免费包补齐建筑质量。

阻塞三：Visual Studio 缺失。只影响 C++ 扩展。本轮保持纯蓝图加 Python 自动化，不需要为此阻塞验收。

## 七项交付状态

| 交付项 | 状态 | 说明 |
| --- | --- | --- |
| 可运行的湖景住宅试玩版本 | 待装机 | 工程骨架和构建脚本已备好，等待 UE 5.9 安装后生成地图并运行 PIE |
| 多角度真实 GPU 截图 | 待装机 | 机位已在脚本中定义，等待引擎生成实机截图 |
| 与 Godot 样板间的同类对比 | 待装机 | 对比维度为外景全貌、室内客厅、湖面黄昏三个机位 |
| 帧率和显存数据 | 待装机 | 目标硬件 RTX 5060 Laptop 8GB，测量方法见 Tools/build_scene.py 的 benchmark 提示 |
| 耗时和成本记录 | 进行中 | 资产费用目前为 0。人工介入 1 次，即本次引擎安装登录 |
| 自动化工具可用性 | 待装机验证 | 文档已确认 MCP、Assistant、Insights MCP 和 Fab Agent API 存在，运行时表现需要装机后逐项验证 |
| 是否迁移引擎的建议 | 待实测后给出 | 需要画质对比图和帧率数据支撑，不提前下结论 |

## 性能数据

以下数据必须在 UE 5.9 安装后实测填写。

| 场景 | 平均帧率 | 帧时间 | 显存占用 | 内存占用 | 测量方式 |
| --- | --- | --- | --- | --- | --- |
| 白天外景 | 待测 | 待测 | 待测 | 待测 | PIE 加 stat fps，显存用 nvidia-smi |
| 白天室内 | 待测 | 待测 | 待测 | 待测 | PIE 加 stat fps，显存用 nvidia-smi |
| 黄昏湖面 | 待测 | 待测 | 待测 | 待测 | PIE 加 stat fps，显存用 nvidia-smi |

## 自动化工作流测试清单

装机后按顺序验证并打勾：

- 编辑器 Python 脚本能否无报错创建地图并保存。
- Unreal MCP 能否连接并执行 Spawn Actor 和截图。
- Unreal Assistant 能否接入外部 Agent。
- Fab Agent API 能否在登录后搜索并下载免费资产。
- Unreal Insights MCP 能否启停抓取并读回性能数据。
- HighResShot 能否输出 1920×1080 实机截图。

## 成本记录

- 资产费用：0 元。本轮只使用 CC0 和明确免费资产。
- 人工介入：1 次。制作人登录并安装 UE 5.9。
- Token 消耗：由会话平台统计，本文件不估算。
