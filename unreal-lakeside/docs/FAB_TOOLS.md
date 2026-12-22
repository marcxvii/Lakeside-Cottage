# 第一人称工具来源

- [Claw Hammer Low-poly](https://www.fab.com/listings/4a44667e-574f-4cd9-bd56-d3834eb89733)，Max3d。
- [Paint Roller](https://www.fab.com/listings/c10588cc-4a23-4994-9eb6-4b9641b63d33)，dimension Dazzle，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。由 GLB 转为 UE 静态网格，调整游戏中的比例和朝向。发布时将本条署名一并放入制作人员名单。
- [Pair of mops](https://www.fab.com/listings/4204bb19-44ef-459b-a3f1-94600773400c)，Sousinho Games。仅使用干净的一把。

锤子和拖把按 Fab 账户适用许可使用。第三方文件留在本机。新机器用 Fab 下载对应的 converted-files GLB，运行 python Tools/import_fab_tools.py，再在本工程的 UE Python 中运行同一脚本。后者生成 Content/Fab/LakeTools，已有资产无需重复导入。脚本仅适配上面三个版本的 GLB 节点和材质结构。打包须包含这个目录。
