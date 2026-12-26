# 山外旅人 5.7.1 · 内部候选包验收

2026-12-26 · **可下载、可离线试玩。手机独立公网验收未通过交付门槛。** 暂无常驻主机、授权公网域名和证书。真实推理已跑通，测试网关均已关闭。实体机、运营商网络、公开 CA 和生产服务常驻待验证。[最小部署条件及开通步骤](gateway571.md) · [手机试玩指南](quick571.md)

## 交付物

- 基线 `codex/phase-5.7` 的 `52f60a7`。新分支 `codex/phase-5.7.1`。APK 对应[源码 f61aa54](https://github.com/1148514800/AI-phone-game/commit/f61aa54f5273891a59ae4fdbca8e6db68c24a2d0)，后续提交补交账号工具、测试、演示及文档。没有后续游戏或网关运行时代码变更。
- [直接下载 APK](https://raw.githubusercontent.com/1148514800/AI-phone-game/67a031ada3670e13aa0a15e2c0471446b830169c/MountainTraveler-Phase5.7.1.apk) · [GitHub 文件页](https://github.com/1148514800/AI-phone-game/blob/codex/phase-5.7.1-downloads/MountainTraveler-Phase5.7.1.apk) · [原件摘要](../evidence/phase571/original-sha256.txt) · [GitHub 下载件摘要](../evidence/phase571/github-sha256.txt)。[回下载](../evidence/phase571/verify-remote.txt) 96,131,017 字节，cmp 一致。APK SHA-256 为 `ee36c990d9c485d15b88a509c3eda40365ff3766e54092a02a7bc1f830e465d4`。
- 包 `org.mountaintraveler.snowgarden.phase2`，0.5.7.1，版本号 22，内部签名 SHA-256 为 `6b4440660401530ecf1a0df7dccf5a9672d29595c578ea453355153de0011283`。同 5.7。[安装记录](../evidence/phase571/install.txt)含 v2、v3、16K 对齐、API 24 至目标 35、ARM64/ARMv7/x86_64 和 INTERNET 权限。异签名不覆盖，不卸载换签。[安全迁移](android.md)
- [桌面连续录像](https://raw.githubusercontent.com/1148514800/AI-phone-game/d57a38c5aa8a724ab40c0d6e0ba6dfbde3410710/Traveler-Phase5.7.1-desktop.mp4) · [Android 实录](https://raw.githubusercontent.com/1148514800/AI-phone-game/d57a38c5aa8a724ab40c0d6e0ba6dfbde3410710/Traveler-Phase5.7.1-android.mp4) · [所有下载件](https://github.com/1148514800/AI-phone-game/tree/codex/phase-5.7.1-downloads)。GitHub 两份压缩版均为 12 fps，全长保留。Mac 的 dist/Phase5.7.1 另有原分辨率版本。已解码检查。

## 缺陷与修复

[5.7 客户端复现](../evidence/phase571/before-client.txt) · [5.7 服务复现](../evidence/phase571/before-gateway.txt) · [最终客户端](../evidence/phase571/client.txt) · [网关 69 项](../evidence/phase571/gateway.txt)。以下使用输入夹具、隔离 HTTP/TLS 或模拟返回，真实调用单列。

| 优先级 | 问题和复现 | 处理与结果 |
| --- | --- | --- |
| 高 | 先预留后结算，次数相同的回执乱序，或错误输出已经计费 | 返回同一账本快照的次数、金额和修订号。两条通道只取更新的结果。模拟失败与重复请求显示相同的结算，旧包头仍兼容 |
| 高 | 并列世界能超过账号并发，断线时重试可能多耗费 | 同一账号上限 2，每分钟 24 次已认证尝试。同一请求号只记一次。重启保留未决预留，重复请求拒绝。零次数阻断派发 |
| 高 | 返回前台、503 与断网后未正确恢复 | 空闲时复验，失败退避，重查免费状态，不自动重放旧行动。网关停机、模拟断网、应用重启均有实测 |
| 中 | 人物记录第二处遗迹后上下文缺少第一处 | 从已有调查等级逐项恢复亲见线索，保留共研与同路记录。用蓝沙脚印、沉船肋骨双断言验证，无存档变更 |
| 中 | 混淆不同遗迹、否认亲历、重复背景 | 补充亲见与共研指示，过滤有明确因果的串线、显式否认、去符号后原句复读。保留「见过 A、没见过 B」等有效表达。不替换成固定对白 |
| 中 | 请求途中人已离开或出现新发现，回复与当下冲突 | 交谈回包重新核对区域、危险、队伍、线索、信任、技能等。专项模拟新发现后旧回复失效。行动依旧受世界引擎复核 |

## 连续试玩与行为证据

桌面使用同一游戏提交和网关，真实 deepseek-flash，开发机回环接入。12:46:07 至 13:17:09（北京时间）。[自动驾驶](../tools/capture571.gd)读取场景并操作可见控件，规划节流约 60 秒，实际输入和世界推进均在运行。未进行真人盲测。[画面抽样](../evidence/phase571/desktop.jpg) · [逐帧记录](../evidence/phase571/desktop-play.txt) · [统计](../evidence/phase571/results.json) · [帧检查](../evidence/phase571/movie-check.txt)。

- 实时操作 1860.103 秒，取 55,800 帧，30 fps，场上约 1368 秒。历史旅程副本与岫同行，约 01:54、08:34、16:11 开始三场守护者战，三线均共研。岫参与后两场掩护。32 次云端请求，采纳 29，2 次现场变化及 1 次动作失效被拦截，未因客户端丢弃退款。
- 第 2474 帧晚禾规划休息后助织户，第 2554 帧休息后有 2 贝，第 2608 帧送米汤后 1 贝，目标只完成 1/2。第 44674 至 44766 帧砚灯休息后搬货，盐贝从 1 增至 2。[云端采纳](../evidence/phase571/desktop-cloud.txt)中的计划与执行记录可交叉核对。
- [复读](../evidence/phase571/reopen.txt)第 1302 代，世界总账 2622、盐贝 2416，岫 32 条记忆、信任 9、技能装备及共研状态保留。桌面自动操作未记到脚本异常和超时。[44 组回归](../evidence/phase571/godot.txt)另含[三世界](../evidence/phase571/world55-game.txt)各 3600 游戏秒、[对照](../evidence/phase571/twins55-game.txt)、存档、战斗、社会和网络。均为本地测试。修改范围在连接、请求和上下文核验，未改核心模拟、战斗、经济、存档结构。本次未另跑 60 分钟实时时钟。
- [独立复测](../evidence/phase571/retest.txt)另取 5.7 旅程存档副本，在测试夹具内将人物放到相同地点，4 次均为真实云端。岫列出银鱼、无声钟和浮灯，未把蓝沙强行指向盐封。记录中 scene 行是旧的现场摘要，实际发出前由 scene_facts 展开各级亲见记录。岫的两次回答仍都建议找夏芒，夏芒提及的回声碑也无法仅凭本次遗迹摘要证实。语义近似重复、非标准否认和其他自由表述仍可能误判，不能据台词认定世界事实。

## 最终 APK 专项

[升级前](../evidence/phase571/old.png) · [升级后](../evidence/phase571/upgrade.png) · [连接记录](../evidence/phase571/connection.txt) · [画面抽样](../evidence/phase571/android.jpg) · [分段时间](../evidence/phase571/android-segments.txt)。

- Android 11 ARM64 隔离模拟器，原地从 5.7 升级，保留第 122 代。通过触控注入和画面检查进行探索、战斗、复活、[取得信物](../evidence/phase571/relic.png)、[鸣铃林解谜](../evidence/phase571/bells.png)、[钟蛾战](../evidence/phase571/moth.png)和[个人研习](../evidence/phase571/moth-treasure.png)。ADB 仅做测试控制和采集，未配置 reverse。私有 HTTPS 测试证书加模拟器 NAT 访问本机测试网关。31:44 无声实录由 11 段拼接，切段可能有间隙，约第 17 分钟后停留在地图。未把静置计为有效操作或 30 分钟手机端云端试玩。进程重启和零额度另留截图。
- 停止并重新启动 HTTPS 网关，保留 SQLite。[断开](../evidence/phase571/offline.png)后[自动恢复](../evidence/phase571/back1.png)。另关闭模拟 Wi-Fi 和数据，默认网络消失，应用退后台再切回。[断网](../evidence/phase571/no-network.png)到[模拟数据恢复](../evidence/phase571/mobile.png)，再回 Wi-Fi，网络号 101 → 无 → 102 → 103。两次免费恢复期间账本均为 27 次，剩余 96 次。后续[现场变化](../evidence/phase571/reply2.png)拦下一条回复，重问时[夏芒回答风轮泵水路](../evidence/phase571/reply3.png)。
- [强停前](../evidence/phase571/before-stop.png)到[进程重建](../evidence/phase571/restore.png)，PID 2130 → 17021，恢复第 684 代并[自动验证](../evidence/phase571/remembered.png)，已用 42、余 81 次，预算余 $0.0507，未新增扣费。随后清除该设备的测试连接。
- **故障注入**。复制已用 42 次的账本，测试上限设为 42，用独立令牌、临时证书和无可调用上游的服务。APK 显示[额度用尽](../evidence/phase571/exhausted.png)，[继续移动](../evidence/phase571/offline-play.png)后仍为 42 条。未消耗用户预留账号。生产 systemd 自动拉起和真实供应商欠费未测试。

## 云端调用与成本

[逐次明细](../evidence/phase571/calls.csv)仅保留请求号、用量、返回状态与可对齐的客户端事件，不包含认证信息。[汇总脚本](../tools/report571.py)使用独立测试账本，时间列 UTC。账本完整性检查返回 ok，桌面请求号无遗漏，最终没有未结行。安卓按独立账号归因，无法从服务成功数推断游戏采纳总数。

| 来源 | 计费次数 | 网关合规 | P50 / P95 毫秒 | 人民币估算 |
| --- | ---: | ---: | ---: | ---: |
| 桌面 31 分钟 | 32 | 32 | 674 / 1024 | 0.03919348 |
| Android | 42 | 41 | 612 / 1771 | 0.05752284 |
| 同场景真实模型复测 | 4 | 4 | 500 / 579 | 0.00626760 |
| 合计 | 78 | 77 | 625 / 1069 | 0.10298392 |

Android 有 1 次模型格式无效，保留费用及错误状态，未执行。总输入 108226，缓存命中 16896，输出 2829。按周六空闲时段每百万未命中输入、缓存输入、输出 1、0.02、4 元折算。网关按峰时美元价 0.30、0.006、1.20 计预算，合计 $0.030895176。参见 [DeepSeek 人民币计价](https://api-docs.deepseek.com/zh-cn/quick_start/pricing/)和[美元计价](https://api-docs.deepseek.com/quick_start/pricing/)。授权账户查询首尾余额净减少约 0.10 元，可能包含同期账号其他活动，无法代替逐笔发票。测试额度为桌面 44 次 / $0.038，Android 123 次 / $0.068。新建私人账号 40 次 / $0.025 尚未联网启用。

## 结论

未在本次范围内复现阻塞离线游玩的故障。独立公网连接是剩余阻塞项。正式联网放行前仍需用受信域名和实机脱离开发机验证，特别是证书续签、跨运营商切换、生产重启与连续真实模型试玩。不要把临时地址配置到用户设备。
