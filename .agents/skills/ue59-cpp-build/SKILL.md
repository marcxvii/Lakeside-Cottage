---
name: ue59-cpp-build
description: UE 5.9 C++ 核心架构、UHT 反射内存安全规范与分级编译验证（Build.bat -JsonExport / -SingleFile / -Module / 全量编译）。在新增/修改 Source/ 下的 C++ 类、.Build.cs、.Target.cs 或 .uproject 模块时使用。
---

# UE 5.9 C++ 核心开发与分级编译

适用于 `unreal-lakeside/` 主工程（本机已安装 VS 2022 Build Tools `17.14.38010.16` / MSVC `14.44.35230.0` / Windows 11 SDK `10.0.26100.0`）。

## 1. 架构分工（最稳妥、AI 效率最高）
- **C++（`Source/LakesideCottageUE/`）**：核心状态机、角色徒步、交互射线、翻新六动词逻辑、经济钱包、委托系统、原子 `SaveGame`、UI 数据 ViewModel。
- **Blueprint / UMG 薄壳**：仅挂网格、材质实例、粒子、动画曲线、UI 布局与字体；**禁止**在蓝图 `Tick` 里写业务轮询。
- 保持**单一主模块**（`LakesideCottageUE`），未通过 M6 垂直切片前不拆多 Module，降低编译与依赖开销。

## 2. UE 5.9 C++ 编码红线
1. **GC 与指针安全**：
   - 所有持有 `UObject*` 的成员必须标 `UPROPERTY()`（或使用 `TObjectPtr<T>` + `UPROPERTY()`）防止被垃圾回收。
   - 非 UObject 内存结构用 `TSharedPtr` / `TUniquePtr`；跨对象读取前先判 `IsValid(Ptr)`。
   - 大型静态资产（家具网格/贴图/音效）优先用 `TSoftObjectPtr<T>`，避免硬引用循环依赖与冷启动卡顿。
2. **头文件瘦身（加速 UBT 编译）**：
   - `.h` 中优先使用前向声明（`class UStaticMeshComponent;`），把具体 `#include` 放在 `.cpp`。
   - `.generated.h` 必须是头文件中最后一个 `#include`。
3. **反射与蓝图暴露**：
   - 数据资产用 `UDataAsset` + `UPROPERTY(EditDefaultsOnly, BlueprintReadOnly)`；供 UMG 绑定优先用 `DECLARE_DYNAMIC_MULTICAST_DELEGATE` 事件通知，不让 UI 每帧轮询。

## 3. 分级编译阶梯（源自 UE 5.9 官方 `ProjectTemplate/AGENTS.md`）
不要每次改一行就全量重编。在 PowerShell 中用 & 调用引擎 Engine\Build\BatchFiles 下的 Build.bat，按改动范围选最轻一级（`<Engine>=D:\ue5.9\UE_5.9`，`<Proj>=D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject`）：

| 改动范围 | 首选验证命令 |
|---|---|
| `.Build.cs` / `.Target.cs` / `.uproject` 插件 | `Build.bat LakesideCottageUEEditor Win64 Development -Project=<Proj> -Mode=JsonExport -OutputFile=<tmp.json>` |
| 单个 `.cpp` | `Build.bat LakesideCottageUEEditor Win64 Development -Project=<Proj> -SingleFile=<abs.cpp>`（首次全量编译后可用） |
| 单个模块语法/编译 | `Build.bat LakesideCottageUEEditor Win64 Development -Project=<Proj> -Module=LakesideCottageUE -NoLink` |
| 头文件签名变更 / 首次编译 / 最终交付 | `Build.bat LakesideCottageUEEditor Win64 Development -Project=<Proj>` |

- **并发红线**：同一引擎树同一时间只能跑一个 `UnrealBuildTool`；重新链接编辑器 DLL 前必须先通过 MCP `ExitEditor` 关编辑器（纯 `.cpp` 小改可用 Live Coding）。
- **深度排查**：编译失败时同步阅读官方引擎内置技能：`D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\Skills\unreal-build-diagnosis\SKILL.md`。
