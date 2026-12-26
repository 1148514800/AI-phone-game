# 山外旅人 · Phase 5.7.4 试玩交付

[手机安装与模型设置](quick574.md) · [APK 哈希、签名和升级结果](android574.md) · [20 秒画面对照](https://raw.githubusercontent.com/1148514800/AI-phone-game/codex/phase-5.7.4/evidence/phase574/visual/mountain-traveler-574.mp4) · [61 分钟连续试玩](https://raw.githubusercontent.com/1148514800/AI-phone-game/8e64fa64ce47254df26daff71f20a5c05d166b60/Traveler-5.7.4-Direct.mp4)

基线 [d2521e9](https://github.com/1148514800/AI-phone-game/commit/d2521e9fe035d5f38087f71670119587f8ce3bf7)，最终游戏 [c2ee50f](https://github.com/1148514800/AI-phone-game/commit/c2ee50f147ef059c23e9373a185b421c3acbc81a)。独立分支 `codex/phase-5.7.4`。后续提交仅收录测试工具、证据与文档。安装包和长录像单独存放在[下载分支](https://github.com/1148514800/AI-phone-game/tree/codex/phase-5.7.4-downloads)。本轮保留原有地图、剧情、战斗及三种连接，未新增游戏系统。

## 画面和操作

[折枝驿](../evidence/phase574/visual/01-valley.png) · [灯河公会](../evidence/phase574/visual/02-hall.png) · [鸣铃林](../evidence/phase574/visual/03-forest.png) · [白帆渡](../evidence/phase574/visual/04-sea.png) · [暂停](../evidence/phase574/visual/05-pause.png)

同一成熟存档、镜头和操作下截取游戏原图，左右对照的标题和数据位于画面之外。新增图形来自项目原有像素资产、[按钮绘制脚本](../tools/controls574.py)及[运行时绘制](../game/reach_sprites.gd)。没有引入新的第三方图片、音乐或模型。延续原有素材许可。

- 探索入口合并为带短标签的单排，常用操作仍直接点按。右上导航集中，摇杆空闲时淡化，保留血量、精力、消耗、冷却和战斗预警。
- 统一树冠、灯绳、桥栏和水面层次，增加角色衣饰区分、收刀、受击与闪避动态。贴图打包并减少不必要的离屏绘制。
- [4:3 公会](../evidence/phase574/800_guild.jpg)、[16:9 战斗区与导航](../evidence/phase574/960_.jpg)、[宽屏](../evidence/phase574/1200_.jpg)及[模拟器地图](../evidence/phase574/android/frame-574map.png)可供比对。连接页图片仅来自无密钥桌面回归，未拍摄真实凭据。

## 主要结果

| 验收点 | 结果 | 证据 |
| --- | --- | --- |
| 绘制和操作 | 三景绘制调用下降约 54%–68%。低干扰时公会 P99 有回退，合成集市并行录制时也存在回退 | [性能与边界](performance574.md)、[高负载](../evidence/phase574/land/README.md) |
| 存档 | 61 游戏分钟、三轮对照，每分钟完整状态哈希相同，代数减少 39.6%，单次写入 P95 仍上升 | [原因与故障恢复](../evidence/phase574/saves.md) |
| 全新旅程 | 连续 3,660.005 秒真实模型直连，完成首章结算、跨区、海上探索、战斗与交流，结束后重新载入核对 | [时间线](../evidence/phase574/session/events.jsonl)、[视频核验](../evidence/phase574/session/movie.json) |
| 云端人物 | 9 人，57/64 条人物请求采纳，P95 为 3.05 秒。Android 独立版在 20 秒延迟后完成手动恢复和新消息，随后自动规划恢复 | [模型与费用](models574.md)、[模拟器](android574.md) |
| 历史内容 | 44 组游戏回归及九组首领交战通过。触摸、极低帧率、120 次反复切页等 236 项通过。Linux 网关 69/69，Windows 66/69 | [问题与回归索引](bugs574.md)、[平台权限](../evidence/phase574/ai-gateway.txt) |

## 复测与交付边界

1. 首个候选 a553238 的延迟回环测试发现取消阻塞，首次长测提前停止。修复后从最终归档重新构建两包，重新启动完整 61 分钟桌面流程，另行测试 Android、存档、性能和网络。对比录像和基础回归均对应冻结后的游戏。
2. [连续采样](../tools/capture574.gd)与[等速编码](../tools/movie573.py)使用独立存档和账本。每秒 6 张，21,960 帧，H.264，静音，逐帧解码。未以录制帧率代表游戏实际帧率。
3. [渲染复测](../tools/profile574.py)、[帧率档位](../tools/pace574.gd)、[压力脚本](../tools/land574.py)、[定步模拟](../tools/save_compare574.py)与[存档注入](../tools/save_fault574.py)独立于实际游戏。模拟数据不并入云端采纳统计。用 Godot 4.5.1 分别导入两次归档的 game 文件夹后运行，测试产物放在空白目录。
4. 实体手机暂不可用，未验证蜂窝移动、硬件功耗、散热、厂商安全区、输入法和实体触屏。未部署公网网关。未测物理满盘或突然断电。未发现仍可复现的阻塞性或严重问题，保留[已知局限及复现条件](bugs574.md)。

开发在此版本暂停，等待真机体验反馈。
