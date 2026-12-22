# 第三方资产授权记录

本文件汇总随仓库分发的第三方与自制资产来源。条目按「已核实」与「待补考」分开记录，未核实的资产不宣称具体协议，对外发布前需逐项回源站复核。

## 已核实

### Poly Haven（CC0）

来源清单：`godot-lakeside/assets/polyhaven_manifest.json`（`source: Poly Haven (CC0)`）。全部法线贴图为 OpenGL 格式 `nor_gl`。

PBR 材质 20 组（本地目录 → Poly Haven 资产 ID）：

- `wood_planks` → `wood_planks`，`roof` → `roof_slates_03`，`ground_grass` → `forest_ground_04`，`rock` → `rock_wall_02`，`bark` → `bark_brown_01`
- `asphalt` → `asphalt_02`，`concrete` → `concrete_wall_008`，`brick` → `red_brick_03`，`snow` → `snow_02`，`marble` → `marble_01`
- `parquet` → `herringbone_parquet`，`plaster` → `plaster_grey_04`，`tiles` → `floor_tiles_06`，`fabric` → `fabric_pattern_05`
- `terrain_grass` → `grass_ground`，`terrain_dirt` → `brown_mud`，`terrain_sand` → `coast_sand_01`，`terrain_leaves` → `forest_leaves_04`
- `rough_linen` → `rough_linen`，`wood_table_001` → `wood_table_001`

HDRI 2 个：`day.hdr` → `kloofendal_43d_clear_puresky`，`night.hdr` → `dikhololo_night`。

模型 9 个（`assets/models/nature/`）：`boulder_rock_1.glb` → `boulder_01`，`boulder_rock_2.glb` → `rock_07`，`bush_shrub.glb` → `fern_02`，`fallen_log.glb` → `dead_tree_trunk`，`moss_rocks.glb` → `rock_moss_set_01`，`tree_stump.glb` → `tree_stump_01`，`dry_branches.glb` → `dry_branches_medium_01`，`seashell.glb` → `lambis_shell`，`shrub_meadow.glb` → `shrub_03`。

### v0.10 清单资产（`assets/v10_assets_manifest.json`，清单原文记录，授权待复核）

本节只转录清单里写明的 ID 与授权说法。清单没有写来源站点，下面的条目不计入已核实结论，发布前回源站逐项复核。

家具模型 11 个（`assets/models/furniture/`）：`sofa_modern.glb` → `Sofa_01`，`lounge_chair.glb` → `mid_century_lounge_chair`，`modern_armchair.glb` → `modern_arm_chair_01`，`coffee_table_round.glb` → `coffee_table_round_01`，`coffee_table_modern.glb` → `modern_coffee_table_01`，`desk_lamp_arm.glb` → `desk_lamp_arm_01`，`ceiling_lamp_modern.glb` → `modern_ceiling_lamp_01`，`potted_plant_tall.glb` → `potted_plant_01`，`potted_plant_monstera.glb` → `potted_plant_02`，`modern_cabinet.glb` → `modern_wooden_cabinet`，`ottoman_cozy.glb` → `Ottoman_01`。该清单未写明来源站点，发布前回源站按 ID 复核授权。

额外材质：`brushed_metal` → `corrugated_iron_02`，`woven_rug` → `knitted_fleece`。

环境音 4 个（`assets/audio/`）：`rain_drizzle.mp3`，`rain_heavy.mp3`，`rain_drops.mp3`（清单题名 Listening to Raindrops 系列），`rain_window.ogg`。清单记录为 Public Domain，未记录原作者与来源页，待补考。

### Cosmo Tree Gen 插件（MIT）

`godot-lakeside/addons/cosmo_tree_gen/`，许可证全文见该目录 `LICENSE.md`，版权所有者 CosmonautFrog（2026）。

### 字体 Noto Sans SC（SIL Open Font License 1.1）

`godot-lakeside/assets/fonts/NotoSansSC-UI.ttf`。字体内嵌名称表（nameID 13）声明 SIL Open Font License Version 1.1，字体名 Noto Sans SC Thin。

### 项目自制

- `assets/models/furniture/workshop/` 88 个 `.glb`（计数为该目录下 `.glb` 文件数）与 `assets/architecture/cabin.glb`：按提交记录（v0.29 模块化建筑、v0.30 Blender 家具图鉴）为项目内 Blender 制作。
- 程序化贴图（`procedural_textures.gd`）、全部脚本与着色器：项目自制。

## 待补考（来源未记录，发布前需核实）

- `assets/models/characters/`：`cat.glb`、`fp_arm.glb`、`traveler.glb`
- `assets/models/tools/`：`axe.glb`、`crowbar.glb`、`flashlight.glb`、`pickaxe.glb` 及同目录材质图（文件名疑似 Poly Haven 资产 ID，但未登记进清单，不作宣称）
- `assets/icons/icon_144.png`、`icon_180.png`、`icon_512.png`
- 仓库根下 `tools/throw_pillows_01.glb`：游戏工程外文件，未打入游戏包，来源待补考

补考结论确认后，把对应条目移到「已核实」并写明协议与来源。
