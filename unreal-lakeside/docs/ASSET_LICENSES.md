# 资产来源与授权

本工程只使用授权清楚的资产。付费资产未经制作人明确授权不得下载。第三方原始二进制文件（WAV/贴图源文件）只保存在本地，Git 只提交清单与脚本；自建材质与导入后的 CC0 音频 `Content/Audio/*.uasset`（非第三方打包资源）随工程提交，保证开箱可玩。

## 已核实 CC0 资产

下表资产已经确认授权并且脚本可以自动准备。清单文件为 `Assets/SourceCC0/manifest.json`，由 `Tools/fetch_cc0_assets.py` 生成。

| 资产 | 数量 | 来源 | 授权 |
| --- | --- | --- | --- |
| PBR 贴图组 | 16 组 | Poly Haven，经 Godot 本地缓存复制 | CC0 |
| 自然模型 | 8 个 | Poly Haven，经 Godot 本地缓存复制 | CC0 |
| HDRI 天空 | day 和 night 各一 | Poly Haven，经 Godot 本地缓存复制 | CC0 |
| 湖景木屋模型 Mint Lake House | 1 个 2.9MB GLB | mint.gg 免登录下载 | CC0 1.0 |

Poly Haven 贴图组包括 wood planks、parquet、rock、terrain grass、terrain dirt、bark、fabric、rough linen、plaster、roof 等。自然模型包括 boulder rock、bush shrub、fallen log、moss rocks、tree stump 等。

Mint 湖景木屋由 Mint 生成模型后以 CC0 1.0 发布。文件事实为 18876 个三角面，单网格单材质，交付尺寸需要均匀放大到住宅尺度。它是免登录阶段的外景候选模型。它的材质只有单材质通道，画面表现需要装机后截图判断，不能直接认定达到愿景图质量。

## CC0 自然声学与拟音音效（M5，2026-12-23 核验）

38 条 WAV（统一 32kHz 单声道 16-bit PCM，共约 7.6MB；首轮的 2 条未接线循环床 `S_Tool_PaintLoop`/`S_Tool_ScrubLoop` 已删除且脚本不再生成）全部由 `Tools/fetch_cc0_audio.py` 自动下载、转码并登记到 `Assets/SourceCC0/audio_manifest.json`（含来源页 URL、下载 URL、每条 SHA256，以及每个来源的许可证证据：包内自带许可证/Readme 文件的记文件名与 SHA256 并引原句行，只有单文件来源的记 OpenGameArt 来源页许可证字段为 CC0、核验于 2026-12-23）。原始 WAV 留在本地不进 Git，导入 UE 后的 `Content/Audio/*.uasset` 随工程提交；换机可重跑 `python Tools/fetch_cc0_audio.py` 与 `python Tools/mcp_py.py Tools/import_cc0_audio.py` 恢复。

| 来源包 | 来源页面 | 用途 | 授权 |
| --- | --- | --- | --- |
| AustralWaves CC0 Nature Rain Water Ambiences | https://opengameart.org/content/cc0-nature-rain-water-ambiences-11-long-field-recordings-%C2%B7-52-min | 林风、湖浪拍岸、海浪、溪流循环 | CC0 |
| Fireplace Sound Loop (`fire.wav`) | https://opengameart.org/content/fireplace-sound-loop | 室内炉火噼啪循环 | CC0 |
| Crickets Ambient Noise loopable | https://opengameart.org/content/crickets-ambient-noise-loopable | 夜间虫鸣循环 | CC0 |
| 100 CC0 wood metal SFX | https://opengameart.org/content/100-cc0-metal-and-wood-sfx | 木地板/木栈道脚步、木梁轻响、开关门、锤子敲击 | CC0 |
| Various Sound Effects (`sounds_8`) | https://opengameart.org/content/various-sound-effects | 擦洗摩擦一次性音效、灯具开关脆响 | CC0 |
| Kenney Impact Sounds | https://kenney.nl/assets/impact-sounds | 擦洗、刷漆、搬放重物、碰撞拟音 | CC0 |
| Kenney RPG Audio | https://kenney.nl/assets/rpg-audio | 金币结算、布料/物件拾取、UI 点击 | CC0 |

粒子软雾与柔光贴图（`T_M5_SoftPuff` / `T_M5_SoftGlow`）及材质 `M_M5_PuffSoft` / `M_M5_GlowAdd` 为项目脚本程序化自绘生成，无第三方授权限制，生成脚本见 `Tools/build_m5_particle_materials.py`。

自绘程序化翻新道具 `Content/Meshes/SM_TrashBag_Tied.uasset` 与材质实例 `Content/Materials/MI_TrashBag_Dark.uasset`（扎口哑光废料袋）由 `Tools/build_trash_bag.py` 生成，无第三方授权限制；`Cardboard_Box_Open_1`、`Wooden_Crate_1`、`Plastic_Trash_Bin_Bin` 复用已登记的本地 Fab 免费包 `Modular Rural Cabins`（不入 Git，C++ 运行时软加载并保留基础形状兜底）。

## Fab 候选资产

Fab 免费资产也必须登录 Epic 账户后才能下载。登录完成后按授权状态确认价格再下载：

| 资产 | 状态 | 说明 |
| --- | --- | --- |
| Modular Rural Cabins | Free Forever（已核价 $0 并下载） | 156 个模块化网格，官方说明已支持 Lumen 和 Nanite。本轮首选建筑来源。下载链接为 fab.com/listings/508fe84a-4976-4cfe-9a40-c2b9533da601 。2026-12-21 经 FabToolset 确认 Personal/Professional 两档 license 均为 free（价格 0），制作人将商品加入库后完成下载并导入工程 `Content/Modular_Rural_Cabin/`（582 个资产，约 1.58GB）。该目录为 Fab 标准许可内容，只保存在本地，不进 Git（见 `.gitignore`）。 |
| Nordic Fishing Hut Coastal Lakeside Cabin | 限时免费已结束 | 569 个网格 1.67GB。免费期在 2026 年 8 月 25 日结束，现在的价格必须在下载前确认，价格不是零时需要制作人授权。 |

Fab 资产的价格和授权以登录后的商品页为准。本文件记录的是 2026 年 12 月 21 日的公开页面信息。下载前必须重新核对商品页的免费状态。

## 授权未确认资产

Godot 工程中的家具 GLB 模型和建筑 cabin.glb 暂未确认来源授权。本轮不复制这些文件到 UE 工程，也不通过 Git 分发。如果后续确认它们来自 CC0 来源，再补登记后使用。

## 使用规则

- Poly Haven 法线贴图只使用 nor_gl 通道，禁止 nor_dx。
- 模型导入 UE 时保留嵌入贴图，建筑硬表面模型要有倒角和正确法线。
- 每新增一套资产，先在本文件登记来源、授权和用途，再运行准备脚本。
- 第三方二进制资产默认不进 Git。CC0 资产虽然允许再分发，本工程仍保持二进制本地存放和清单提交的规则，方便换机恢复。
