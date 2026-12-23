# 《山外旅人》Phase 5.1 开发与验收

**交付建议：2D 用于继续试玩，3D 用于验证一段共享冒险。** 两包均为内部签名的 Android 0.5.1，版本号 15。2D 维持原包名，3D 使用隔离包名与独立存档。没有扩展地图或切换正式版渲染方式。

[人物架构与模型记录](architecture51.md) · [3D 规则与性能对照](fusion51.md) · [签名与迁移](android.md) · [原始证据](../evidence/phase51/)

## 版本与入口

| 交付 | 分支与基础 | 本地文件 |
| --- | --- | --- |
| 2D | codex/phase-5.1 从 257b400 继续 | MountainTraveler-Phase5.1.apk、AI-phone-game-phase-5.1-source.zip、Valley-2D.mp4 |
| 3D | codex/phase-5.1-3d 从 b9ad6f6 继续并合入共享代码 | WhiteSail-3D-5.1.apk、WhiteSail-Fusion-5.1-source.zip、Shore-3D.mp4 |

交付目录为 dist/Phase5.1。源码包各自包含所需游戏代码、许可和测试材料。2D 用 Godot 4.5.1 打开 game/project.godot。3D 在解压根目录执行 `python3 sky/prepare.py`，再打开 tmp/white51/project.godot。权重、工具链、个人凭据和签名私钥均不随包提供。

2D 新旅程继续从送信和应急井开始。完成首次委托后，在公会翻页找岫、涟青、砚灯或晚禾。海岛剧情结束后可追踪沉书礁，在书房取信后按提示回月盐田寄信。3D 从同一条支线前开始，用涟青的记忆和队伍行为串起战斗、交付与读档。

## 改动与试玩发现

- 原五人和四位岛民共用注册、计划、职业、协作、学习、组队和交易机制。保留十二户居民低频模拟。修正货运期间被其他队伍招走、早期陶茵行程冲突和读档重置关系的问题。
- 初次进入检查了开场和任务，继续从玩家界面翻页、询问涟青的计划并查看地图。发现版本标题过期、岛民头像难区分和盐田角色自称在折枝驿。改为 5.1 标识、不同配色的织帽头像与按位置描述行踪。修正刺鳗战斗记忆误称棘藤。
- 在 3D 模拟器候选包遇到蓝灯前交互提示提前出现。最终版本让提示与执行使用同一距离判定。交付后核对干粮、灯铢和队友记忆。镜头能回正，取信后自动转向回程，避免初次过桥后迷路。
- 两段视频为 AI 查看实际渲染画面、分段给出触控，再以固定每秒 30 帧重放录制。2D 约 118 秒，前约 94 秒复用既有新旅程触控，较快点过阅读段，后段检查新增角色。3D 约 34 秒，从交谈到读档。录像不代表真人初玩时长或设备帧率。模拟器另用 ADB 点击、滑动并查看截图。

## 验收范围

| 检查 | 结果与证据 |
| --- | --- |
| 2D 回归 | [34 组回归](../evidence/phase51/regression.txt)通过，含旧五人、公会、队伍、战斗、研习、经济、章节、初次引导与岛屿。部分历史断言改为按名册计数，两个原有单人场景限制岛民干扰。未逐条人工通关所有支线。 |
| 扩展性 | [第十人测试](../evidence/phase51/extra.txt)在临时工程仅追加角色资料，完成勘察及存取。 |
| 模型 | 本机 MLX 真推理在缺药时四人都完成采药。药草充足时三人采纳模型的北门勘察计划，一次格式错误被拒收并由本地规则完成。详见[两组记录](architecture51.md)。 |
| 多人、异步与世界 | [网关 46 项](../evidence/phase51/gateway.txt)、[异步](../evidence/phase51/roster.txt)和[网络回归](../evidence/phase51/network.txt)通过。网络异常使用 Mock。三个世界各推进一小时游戏时间，36 次重载通过。多人覆盖游戏内队伍与多 AI 并发。 |
| 2D 安卓升级 | 在模拟器上从本机 5.0 覆盖升级到最终包，第一旅程、位置与井边目标保留，继续触发路铃。[升级前](../evidence/phase51/android/before.png) · [升级后](../evidence/phase51/android/after.png) · [继续交互](../evidence/phase51/android/water.png) · [安装文件摘要](../evidence/phase51/android/upgrade.txt) |
| 3D 安卓流程 | 候选包完成交付后结束进程，[重启恢复](../evidence/phase51/android/restart.png)。[最终包保留进度](../evidence/phase51/android/final3d.png)，重温完成[战斗](../evidence/phase51/android/fight.png)、[取信](../evidence/phase51/android/letter.png)、[寄送](../evidence/phase51/android/post.png)和[读档](../evidence/phase51/android/readback.png)。[安装文件摘要](../evidence/phase51/android/fusion.txt)与交付 APK 一致。 |
| 规则与存档 | 由 5.0 正式格式测试快照升级为独立副本。[两端结算](fusion51.md)一致，包括持久化失败回滚和防重复领奖。 |
| 构建 | 两个 APK 的 v2、v3 签名和 16 KiB 对齐检查通过。macOS 复构建测试通过，错误指纹发布检查被拦截。Windows 脚本已改，未在 Windows 实机执行。 |

## 仍有边界

连接的实体手机在尝试安装独立 3D 候选包时返回 INSTALL_FAILED_USER_RESTRICTED，系统提示安装被取消。没有绕过设备限制或卸载应用。未在实体手机验收本次版本，也未测试公网供应商、长时间温升或多设备真人联机。早期 Windows 签名与本机不同，没有拿到旧签名私钥，不能承诺跨证书覆盖。请保留原应用与数据，详见[迁移方案](android.md)。

本阶段只验证沉书礁这一段 3D 流程。模型在相同资源条件下决策趋同，三个世界的岛民组织也趋向相同。下一轮优先验证更丰富的资源冲突、关系差异与移动设备上的持续战斗。
