# 外部 3D 模型资源目录（res://assets/models/）

将免费开源（CC0 等协议）的 `.glb` 或 `.gltf` 家具/装饰模型放入本目录（例如来自 Poly Pizza、Kenney、Quaternius 或 Sketchfab CC0）。

当任意 `CraftBlueprint` 蓝图 JSON 包含 `"modelPath": "res://assets/models/你的模型.glb"` 时，`MeshBuilder` 会自动加载并实例化该 `.glb` 场景替代基础几何体拼装，同时自动完成底部 `y = 0` 贴地对齐、挂载 `OmniLight3D` 光源与生成碰撞盒。
