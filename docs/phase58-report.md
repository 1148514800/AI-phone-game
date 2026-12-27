# 《山外旅人》Phase 5.8 交付报告

[手机安装与操作](quick58.md) · [设计说明](field58.md) · [问题清单与回归](quality58.md) · [真实模型与费用](ai58.md) · [连续试玩记录](../evidence/phase58/session/README.md)

从 [5.7.5 的 772281d](https://github.com/1148514800/AI-phone-game/commit/772281d) 开发，独立分支 [codex/phase-5.8](https://github.com/1148514800/AI-phone-game/tree/codex/phase-5.8)。两个 APK 均对应 [9a4366a5e0a0a681cd672806037ea2a86e44b2d3](https://github.com/1148514800/AI-phone-game/commit/9a4366a5e0a0a681cd672806037ea2a86e44b2d3)。本次保留 2D、原版地图、遗迹、主线，以及模型直连、游戏网关与离线规则。新的场景效果在运行时按水流、风脉和灯火绘制，沿用原素材，未增加第三方美术或音乐依赖。

## 先试玩哪一段

开新旅程可从折枝驿的信和铜管拓片开始。已有主线完成档更适合体会本阶段的改动。留意「寻迹」的亮点。第一次自己赶去处理，下一次让人物先走，看看谁到了现场、谁改变了主意，然后去公会问当事人。能否解锁术理，取决于你有没有实际参加。

| 下载 | SHA-256 |
|---|---|
| [独立版 · 山外旅人 直连](https://raw.githubusercontent.com/1148514800/AI-phone-game/627ac08d444613a160577ca32da775ec79debb98/MountainTraveler-Phase5.8-Standalone.apk) | `3fea6c72b8c2509104a1fefe2f4d7146be6bc37307f922a1bc64f21c6eab8f6f` |
| [常规版 · 山外旅人 2](https://raw.githubusercontent.com/1148514800/AI-phone-game/627ac08d444613a160577ca32da775ec79debb98/MountainTraveler-Phase5.8.apk) | `844c46b93d82d0007f89e4d17e7c2a860a8bdc50a612726773b1e6f9a9881c15` |
| [121 分钟连续录像 · 无声 MP4](https://raw.githubusercontent.com/1148514800/AI-phone-game/c9cc0726a5b423b76ebf9c9038267c192d91bd17/Traveler-5.8-Direct.mp4) | `6c7236765068bfc447c67ab3bbc84b83952351ab6518eb5bdb2e1c89aa4abb20` |

两包均为 Android 7.0 起，版本 0.5.8，版本号 27，每包 99,065,844 字节。证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。与 5.7.5 同签名，使用 v2 和 v3。已有旅程按原名称覆盖安装，保留旧数据。不要卸载后再装，不要降级覆盖压缩存档。详见[验签清单](../evidence/phase58/packages.json)、[APK 下载复核](../evidence/phase58/download-apk.txt)与[录像下载复核](../evidence/phase58/download-movie.txt)。

## 验收结果

| 问题 | 实际观察与边界 |
|---|---|
| 玩家不接手，谁会处理 | 三个独立世界各跑八游戏小时。九名人物的经济与社会活动继续。376 次异象有 95 次由两人协作，281 次由个人处置。48 次进程重启后世界摘要一致。[三世界](../evidence/phase58/worlds/README.md) |
| 做法能改变结果吗 | 三类压力，各取相同起点比较自行演化、玩家参加、婉拒和人物合勘，核对行粮、魔法、信任和区域余效。指定选项的分支与自然决策分开记录。[分岔实验](../evidence/phase58/branches/README.md) |
| 人物会一直来回改职业吗 | 旧版陶茵的 94 次定向登记包含一次同向、93 次切换。5.8 三局中陶茵各有一次长期转向。人物可改变手头工作。旧档中药柜收购用原有钱和货，解决了 192 株积压。[人物与旧库存](../evidence/phase58/life/frozen/README.md) |
| 初次上手与后日谈 | [画面盲玩](../evidence/phase58/blind/README.md)分别交付回水委托及解决异象。根据观察修订按钮、离队和手记入口，[164 条指令复验](../evidence/phase58/blind/replay/README.md)到达原结局。未用路线脚本替代盲玩 |
| 长时间实际玩 | 桌面单次 121 分钟，真人未参与，以自动触控完成。实际环境为 Windows 桌面。29 起异象中玩家参与 15 起，其他人处理 14 起。长期运行 29.95 FPS，目标 30，最长停顿约 2.63 秒。[录像时间轴与数据](../evidence/phase58/session/README.md) |
| 能否少写并防止重复收款 | 完整 5.8 规则配旧写法与新写法对照，累计 4.37 GB→531 MB，均为 12,822 代且 96 次摘要一致。仍有同步尖峰，跨版本慢写入步增加。[存储实验](../evidence/phase58/storage/README.md) |
| 模型是否真的参与 | 录制中有 29 次真实人物请求，25 条被采纳。实际出现主动协商、独行、共同冒险、玩家抢先、正确回忆及一次错误否认。错误被保留并用新版本真实复问。[直连分析](ai58.md) |
| 最终包 | [Android 模拟器记录](../evidence/phase58/android/final.md)。另见[最终 44 组游戏及 9 场首领战](../evidence/phase58/checks/peer-regression.txt)，[Windows 网络](../evidence/phase58/network/desktop.json)，[Linux 权限](../evidence/phase58/linux/README.md) |

## 版本界限

连续录像取自 `c8a0dda`。第 70 分钟石遥把与乌澈一起做的事说成从未发生。这是一次真实失败。最终 APK 的 `9a4366a` 只改动问话时的同行对象、授受方向及事实校验。对修订版重新运行相关测试、打包、安装及真实模型验证，未重录第二个两小时。视频保留发现错误的全过程，修订后结果见[同档对照](../evidence/phase58/peer/README.md)与[云端新回答](../evidence/phase58/peer/live.json)。

实体手机尚未验收。建议真机优先看横屏键盘与安全区、密集人物和战斗时的触控、断网后重新连接、跨区读盘停顿及发热。后期异象重复、自然失败偏少、夜潮掉落积压和内存缓慢上升均需继续观察。[详细限制与复现方式](quality58.md)。本轮没有申请或部署公网服务器。
