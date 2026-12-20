# Phase 2.2 验证索引

## 最终包

最终 APK 的 SHA-256 以 `cf3daa73` 开头。只实装于隔离的 Android 7 软件模拟器。没有把桌面资源回放视为在手机运行。

| 记录 | 如何核对 |
| --- | --- |
| [build.txt](build.txt)、[inputs.sha256](inputs.sha256)、[checks.txt](checks.txt) | Android 包信息、源输入摘要和 25 组回归，包括 3 种地图分辨率 |
| [android](android/README.md) | 2.1 直接覆盖、系统级多点触控、Mock 握手与两次冷启动 |
| [keystore.txt](keystore.txt)、[https.txt](https.txt) | Android 存储探针、本机临时证书和独立 HTTPS 入口。均未向供应商发请求 |
| [replay.txt](replay.txt)、[Playthrough.txt](Playthrough.txt) | 分别为 APK 资源完整回放和桌面源项目录屏日志，分辨率不同 |
| [balance](balance/)、[Bosses.txt](Bosses.txt)、[Guild.txt](Guild.txt) | 2.1 和 2.2 的相同输入对比，双首领战及五人对话演示。三段视频的媒体信息见同名 JSON |
| [mock](mock/) | 最终包游戏资源加载到桌面后的五人模拟验收。合成决策，不计为真实模型 |
| [cards.txt](cards.txt)、[outcomes.txt](outcomes.txt)、[latency.txt](latency.txt) | 原始时间点的卡片展示、预置条件下的动作复现、只回 HTTP 204 的延迟测试。全部离线 |

## 首轮真实请求

- `first/model/ledger.json` 记录临时网关的上游结果、用量和文件摘要。对应 APK 的 SHA-256 以 `10bd6ab9` 开头。仅供核对，发行目录只放修正后的 APK。
- `first/model/engine.txt` 的 request 是发起，accepted 是游戏采纳，sample 是同帧双世界状态，end 包含重载结果。按请求 ID 关联，不按日志行号推断。模型原文与实际被执行的动作可能不同。首轮同时收发时 wait_frames 可能为零，核对耗时请用相同请求 ID 的 wall_ms。
- `first/changed/` 保存首轮中与最终包不同的游戏脚本，`first/valley22.gd` 和 `first/valley22.py` 是当时的测试入口归档。只读复核不需要运行联网入口。
- 从完整源码根目录运行 `python evidence/phase22/model/review.py` 可以离线重新生成对照页。源码根目录运行 `python evidence/phase22/card_replay.py`、`python evidence/phase22/outcomes.py`、`python evidence/phase22/latency.py` 可复核最终包三项离线测试。需要本地 Godot 工具链和放入交付路径的 APK。对照 2.1 需另有该版的源码归档。
- `tools/valley22.py` 默认用独立回环 Mock。真实模式仅在模型账户获授权并设定费用限额后使用，需网关虚拟环境，联网入口为 `--live`，会重写输出。每轮最多 20 次，脚本的示例价格只用于测试限额，不能替代供应商账单。
