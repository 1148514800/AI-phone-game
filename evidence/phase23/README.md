# Phase 2.3 验证索引

以 [release.txt](release.txt) 和 [build.txt](build.txt) 核对最终 APK、版本及签名，以 [inputs.sha256](inputs.sha256) 核对工程文件。所有复现命令均从完整源码根目录执行。Android 安装包及工具链需按仓库说明放入本地。

## 回归和差异

- [checks.txt](checks.txt) 是最终串行运行 `python tools/verify.py` 的原始检查记录，29 组通过。TLS 身份验证负例预期返回 401，模型越权动作负例预期返回 502，日志保留这两项警告。其余脚本错误和意外警告视为失败。
- 一次早期并行录屏使公会测试进入暂停页，分开运行通过。加入可选网关参数后，[一次重跑](checks-before-rerun.txt) 中 1600 宽地图及传话测试虽然完成断言，但退出时出现 Godot 对象和资源未释放警告。两个用例分别用详细日志再跑未复现，之后同一输入清单串行重跑全部通过。未确定警告根因，不据此断言不存在长期内存问题。
- Windows 桌面渲染采样 900 帧，60 fps 上限，P95 为 16.70 毫秒，最慢 21.07 毫秒。图形证据另有 [三种尺寸地图](atlas/)、[完整旅程](Playthrough.txt)、[首领战](Bosses.txt)、[公会](Guild.txt)、[邀约及会合](Team.txt)。运行 `python evidence/phase23/record.py` 重录，避免与其他前台窗口争夺焦点。Team 中玩家主动发出「来找我」，使用离线规则。
- [replay.txt](replay.txt) 在桌面用最终 APK 资源执行完整旅程。复现入口为 `python evidence/phase23/replay.py`。Windows 试玩包另有 [启动检查](windows.txt)。
- [Android](android/README.md) 是 x86_64 软件模拟器的实包安装、触控与回环 Mock 验证。49 张截屏与配套日志。模拟器控制脚本只供该隔离环境复查，请勿对私人设备使用。

## 网络与模型

- [模型记录](model/) 经 `tools/valley23.py` 在桌面加载 APK 内的游戏资源。本地网关经 HTTPS 请求供应商。前 107 秒无玩家传话，后续每人一个问题。脚本末尾 PASS 仅检验请求回执匹配、五人覆盖、状态差异和存档。自主邀约成功必须另有 invitation、join、return 及交差记录。本轮没有。离线核对用 `python evidence/phase23/model/review.py`，输出 by-request.json、review.json 和交互页。交互页按请求 ID 汇总客户端失败原因。
- [原始网关对照](model/baseline/) 保存首轮服务逻辑、回归与首次 HTTPS 测试入口。最终服务额外支持通过服务器配置显式选用 reasoning_effort。默认不启用，未更改游戏 APK。[https](https/) 是增加该选项前的 32 项离线记录。最终回归的网关各组共 33 项，含新参数检查。
- [TLS 出发测试](tls/) 在测试进程中临时信任回环证书，保留主机名校验，未改动系统信任库。cloud 中 4 份完整超时记录，外加 1 次中止时可能在途的请求。fast 中 5 份超时记录。未成功验证上游邀约。两份 summary.json 与主样本分别计数。
- `tls/mock` 和 `tls/invite-fixture` 都没有连接供应商。前者走默认 Mock，后者用脚本指定邀约选择。TLS、到场、入队、移动、交付与落盘受实际游戏逻辑约束。使用网关的虚拟环境运行 `python evidence/phase23/tls/probe.py` 或加 `--fixture-invite` 可复验。不要加 `--live`，除非已获得新授权并接受计费。
- 本机 TLS 成功不能证明公网部署或真实手机链路。部署条件与系统服务安装见 [网关手册](../../gateway/README.md)。
