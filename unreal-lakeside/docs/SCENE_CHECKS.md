# 场景测量与复核

从仓库根目录用 PowerShell 执行。先检查当前地图。地图快照只含已加载 Actor，不能代表运行时生成物、未加载分区或未保存的其他会话。输出 0 表示该项初筛未报警，1 表示需复核，2 表示输入或依赖有问题。

## 读场景

编辑器已打开正确地图且 MCP 在线时执行以下命令。不要在交互编辑器里设置命令行专用环境变量。

~~~powershell
python -B -X utf8 unreal-lakeside/Tools/mcp_py.py unreal-lakeside/Tools/inspect_scene.py
~~~

没有编辑器进程时也可以用下面的后台命令读取磁盘上的主地图。只做数据检查，不渲染、不保存、不接管桌面。需要可用的本机 UE 与项目 DLL。

~~~powershell
python -B unreal-lakeside/Tools/read_map.py
~~~

将 LAKESIDE_SNAPSHOT 后的 scene.json 完整路径赋给 $scene。快照保存在系统临时目录 Lakeside-Cottage 下的独立子目录，包含本地 Actor 信息，仅供本次比对，不提交。改动后重新采集。

~~~powershell
$tool = 'unreal-lakeside/Tools/scene_review.py'
$scene = '将这里替换为本次输出的完整路径'
python -B $tool find $scene Study_Desk
python -B $tool place $scene Study_Desk_Fab Lodge_Floor Study_Chair_Fab
~~~

Agent 直接将输出路径写入变量，勿向用户索要。find 按名称、ID 或类名片段查找。rotation_deg 是世界角度，scale 是世界缩放，parent_component 是根组件的直接附着对象。可用 find 搜 Seat 再核对交互实现。place 依次指定物体、支撑面和零至多个要排查的邻居。重复标签用 id。只检查列出的对象。默认容差 1 cm 可用 --tol 调整。间隙为正表示底面在上，为负表示底面低于支撑面顶部。世界轴对齐包围盒包含非碰撞组件，旋转后可能偏大。XY 相交不保证受力稳定，桌下空隙等必须看实际形状。

## 走路线

~~~powershell
python -B $tool route --point 0 0 0 --point 2800 0 0 --width 60 --height 210
~~~

这是故意过窄的算例。沿脚下路线重复传入世界 XYZ，单位厘米。width、height 是实测最小净宽净高。当前 C++ 默认半径 34、半高 88、步速 280，示例宽度差 8 cm，28 米按匀速约 10 秒。运行时胶囊缩放、加速、转向、负重、台阶与碰撞响应另测。不要把直线距离当作真实路线。

## 看画面

~~~powershell
python -B $tool frame unreal-lakeside/docs/verification/m5_ambience/hearth_flames_indoor.png
~~~

frame 需要系统 Python 的 Pillow。报告亮度 0 至 5 和 250 至 255 的像素占比，单端超过 95% 提醒检查空帧。夜景或转场可能误报。实际打开原图，复核火焰、周边石面与窗外层次。对照图记录机位、时间、视场、分辨率与曝光。没有匹配条件就说明差异，不能直接归因。

## 校准案例

2026-12-23 用磁盘主地图读出 592 个 Actor。以下仅示范如何判断，重拍或改图后重新测量。

| 证据 | 合理结论 | 不足以证明 |
|---|---|---|
| Study_Desk_Fab 与 Lodge_Floor 间隙 0 cm，椅子包围盒有交叠 | 桌底高度吻合，检查扶手与桌板下方的空隙 | 必须把椅子移走 |
| Liv_Sofa_PH 与同一地板间隙 0 cm，指定邻居 Liv_CoffeeTable_PH 未报警 | 这两个外框没有明显穿插 | 站起后能顺利转身走到窗边 |
| [蓝调湖岸](verification/m5_ambience/bluehour_fireflies.png) 94.8% 的像素处在最低亮度区间，仍能看见萤火虫和树梢 | 有发光点，暗部轮廓需按用途复核 | 夜路足够亮，或者整图必须提亮 |
| [壁炉近景](verification/m5_ambience/hearth_flames_indoor.png) 亮端仅占 0.4%，炉膛中心仍有亮团 | 检查局部火焰形状、木柴接触与相邻石面受光 | 全图亮度正常就代表火焰真实 |

复测命令为 `python -B unreal-lakeside/Tools/test_scene_review.py`。离线单测覆盖几何与路线算法，不能替代重新采集。
