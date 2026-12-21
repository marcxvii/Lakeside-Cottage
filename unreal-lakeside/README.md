# Lakeside Cottage UE 验证工程

本目录是独立的 Unreal Engine 5.9 画质验证工程，用于回答一个问题：UE5 在本机 RTX 5060 Laptop 8GB 上能否做出明显优于当前 Godot 样板间的湖景住宅，并以可接受的帧率运行。

本工程与 `godot-lakeside/` 完全独立。本轮不修改 Godot 的代码、资源、存档和构建流程。

## 范围

本轮只验证画质、沉浸感、运行性能和 Agent 自主开发效率。任务、剧情、经济、手机、电脑、家具摆放、房产交易、存档等业务系统不在本轮范围内。

第一人称行走、坐下观景、白天与黄昏切换属于沉浸验证的一部分，会做最小实现。不要在本工程里提前开发玩法系统。

## 当前状态

工程骨架、渲染配置、自动化脚本和 CC0 资产清单已经备好。本机尚未安装 Unreal Engine 5.9，这是进入场景搭建前的唯一硬阻塞，原因和处理步骤记录在 `docs/VERIFICATION.md`。引擎安装需要登录 Epic 账户，这一步只能由制作人完成。

## 制作人需要完成的一次性安装

1. 打开已安装的 Epic Games Launcher，登录 Epic 账户。Launcher 位于 `D:\Epic Games\Launcher`，也可以从桌面快捷方式启动。
2. 在 Launcher 的 Unreal Engine 页面安装 Unreal Engine 5.9 正式版。不要选 Preview 版本。本机 D 盘剩余约 348GB，足够预留安装空间，具体下载和安装体积以 Launcher 界面显示为准。
3. 本工程是纯蓝图工程，不需要先装 Visual Studio。打开工程和运行 PIE 都不需要编译 C++。后续如果引入 C++ 插件，再按 UE 5.9 官方要求安装 Visual Studio 2022 17.14 或更新版本。
4. 如果后续要从 Fab 下载免费资产，同样需要上面的登录状态。Fab 官方文档说明，即使是免费产品也必须登录后才能下载。

安装完成后告诉 Agent 继续即可。后续的场景搭建、脚本运行、截图、性能测试和优化都由 Agent 自主完成。

## 打开工程

双击 `LakesideCottageUE.uproject`，选择 UE 5.9 打开。首次打开后按下面步骤启用插件：

1. 打开 Edit 菜单的 Plugins 窗口，启用 Water、Procedural Content Generation（PCG）和 Enhanced Input，重启编辑器。
2. 在 Project Settings 中确认文本渲染和输入设置正常。默认启动地图当前指向引擎自带的 Entry 地图，运行构建脚本后会生成正式的湖景地图。

## 运行自动化构建

本机 UE 安装路径以实际安装位置为准。示例命令如下，把路径换成实际的 `UnrealEditor-Cmd.exe` 位置：

```powershell
& '<UE>\Engine\Binaries\Win64\UnrealEditor-Cmd.exe' LakesideCottageUE.uproject -ExecutePythonScript="Tools/build_scene.py" -- --capture
```

参数说明如下：

- 默认运行会创建湖景地图、大气与光照、地面和湖面、住宅模型、岸边布景和验证机位。
- `--dusk` 生成黄昏状态，`--night` 生成夜间状态。
- `--blockout` 只在没有住宅模型时临时用灰盒确认构图。灰盒不是交付质量，只能用于检查机位和光照。
- `--capture` 输出高分辨率截图到 Saved/Screenshots。

## UE 5.9 自动化能力

UE 5.9 内置了 Unreal MCP 服务，编辑器启动后会自动运行，Agent 可以通过它检查视口、生成和修改 Actor、编辑材质、截图和分析性能。Unreal Assistant 支持通过 ACP 接入外部 Agent，本项目使用的 OpenCode 可以按编辑器内提示接入。Fab 也提供了 Agent API，登录状态下可以直接搜索和下载免费资产到工程中。

这些能力的实机可用性需要在引擎安装后逐项验证，验证结果会记录在 `docs/VERIFICATION.md`。不要在未验证前把文档能力当成已交付能力。

## 资产准备

运行下面的脚本可以把已确认授权的 CC0 资源准备到 `Assets/SourceCC0/`。脚本只复制不移动 Godot 现有文件，Godot 工程不会受影响。

```powershell
python Tools/fetch_cc0_assets.py
```

二进制源文件不提交到 Git，清单会提交。换一台机器时重新运行脚本即可恢复。资产授权明细见 `docs/ASSET_LICENSES.md`。

## 目录说明

- `Config/` 渲染和输入配置，已经按 RTX 5060 Laptop 8GB 调好 Lumen、Nanite、TSR 和纹理池预算。
- `Tools/build_scene.py` 编辑器内场景构建脚本。
- `Tools/fetch_cc0_assets.py` 系统 Python 资产准备脚本。
- `docs/SCENE_DESIGN.md` 愿景图拆解和场景设计目标。
- `docs/ASSET_LICENSES.md` 全部外部资产来源和授权。
- `docs/VERIFICATION.md` 验证记录、性能数据和引擎选型结论。
