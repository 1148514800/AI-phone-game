# 山外旅人 5.7.2 · 手机直连交付

[安装与配置](quick572.md) · [两份 APK 回下载校验](../evidence/phase572/verify.txt) · [真实模型和费用](models572.md) · [证据目录](../evidence/phase572/)

## 交付基线

2026-12-26。从 GitHub 的 `codex/phase-5.7.1` 提交 `0fd2e48` 建立 `codex/phase-5.7.2`。运行时代码和签名构建脚本见 [30d2677](https://github.com/1148514800/AI-phone-game/commit/30d267736e36799f75b96dad20a945fda6eb46f4)。后续提交仅补文档、证据和录制工具。APK 已在提交源码前用相同工作树完成导出，未在包内嵌入提交号。没有新地图、3D、本地语言模型、存档格式或新增网关服务。

| 构件 | 包名 | SHA-256 |
| --- | --- | --- |
| [常规版](https://raw.githubusercontent.com/1148514800/AI-phone-game/82f3b292afa222921273bba5175af5d4c400b65a/MountainTraveler-Phase5.7.2.apk) | org.mountaintraveler.snowgarden.phase2 | `dfd4d709274a5ac42b3e27665c800b15f7c68c3ebdb6bbca53bfcdd8c1ba87eb` |
| [并排独立版](https://raw.githubusercontent.com/1148514800/AI-phone-game/82f3b292afa222921273bba5175af5d4c400b65a/MountainTraveler-Phase5.7.2-Standalone.apk) | org.mountaintraveler.snowgarden.personal | `1327a8e03150f05a239949b0abd53b2e0e66d6bbd01fc4dfc6a64fb73dfe4152` |

两包均为 Godot 4.5.1 优化发布模板、工作站内部试玩签名、版本 0.5.7.2 / 23、最低 API 24、目标 35、ARM64 / ARMv7 / x86_64。签名证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。v2/v3 验签和 16 KB zipalign 校验通过，allowBackup 关闭。两包各 96,176,649 字节。[常规版检查](../evidence/phase572/release.txt) · [并排版检查](../evidence/phase572/parallel.txt)。在已准备好本机 Android 工具链的 PowerShell 运行 `./tools/build.ps1`，并排包增加 `-Personal`。首次搭建见 [Android 说明](android.md)。私钥不分发，其他构建机的签名不会自动相同。

## 设计与修复

- 伙伴连接先显示直连，保留游戏网关入口和离线规则。直连密钥仅用于当前 HTTPS 地址的 Authorization。禁用重定向，保持默认 TLS 证书和主机名校验。网关的局部测试证书不能传给直连。模型与网关的记录按别名、文件分别隔离。无效配置不得激活。调用次数、价格和预算保持在独立的设备账中。
- Android 使用 Keystore AES-256-GCM、随机 IV、应用与记录类型绑定的认证数据、私有 noBackupFilesDir、AtomicFile 和写后校验。密钥输入页使用隐藏框、防录屏和显式粘贴。切页与后台清空草稿。桌面仅保存计数。读取用量失败时拒绝新付费请求，原网关仍可临时连接。凭据保护不覆盖恶意输入法、已失陷系统或用户自己的剪贴板历史。
- 直连将模型建议装回本地请求的世界、计划、版本、有效期和请求号，沿用双通道、现场重判、事实复核、目标契约和行动执行流程。模型不能直接写游戏存档。九名人物的社会关系、场景、近期对话、长期目的和行动选项按原规则裁剪。没有新增轮询或二次推理。
- 已修复首轮连接探测返回多余文本、额度耗尽时无法本地传话、在途进程被杀后继续发起请求、非 sk 前缀误填、地址变化沿用旧密钥、缓存用量字段差异、限流按钮误跳页、重启后 JSON 数值类型差异及不一致的入口。网络失败暂停直连，恢复不重放原请求。连续三次模型格式或语义错误也暂停。原有现场已变化的行动继续拒绝。
- 先记账再调用。两个通道同享累计上限，预扣按序列化消息 UTF-8 字节数加 512 和最大输出计算。真实 usage 可核验时按输入、输出估价向上取整到微美元，缓存按普通输入估算。无回执、取消和中断保留预扣。此估算不是供应商账单，上限无法约束其他设备、税费、供应商单价调整、额外计费项或超出预估的服务端用量。

## 回归与边界

| 检查 | 结果 |
| --- | --- |
| [旧玩法与存档](../evidence/phase572/regression.txt) | 40 组桌面测试通过，另跑 world55、bridge51、agent53、goals54 均通过。三世界长测总耗时超过原 240 秒外层看门狗，直接重跑未改动的 long 场景，3 个种子均无断言失败。 |
| [直连专项](../evidence/phase572/unit.txt) | 39 项通过，包含共享额度、并发结算、后台、恢复、地址绑定和断开。 |
| [提示词单测 78 项](../evidence/phase572/prompt.txt) · [离线对照](../evidence/phase572/prompt-comparison.txt) | 24 组提示词与 1,198 条合成回复按协议归一化后匹配。 |
| [本机合成 TLS](../evidence/phase572/transport-test.txt) | 21 项通过，含无效证书、302、401、429、断连、超时、预算、迟到回复、非法数据及无重发。 |
| [旧客户端](../evidence/phase572/rc571.txt) · [慢网关](../evidence/phase572/slow2.txt) | 原 5.7.1 六项回归通过。高磁盘负载下慢速 Mock 首跑失败，握手没有完成时旧测例直接取空请求号，停止挂起的测试进程。以相同 1,040 ms 延迟和原超时重跑通过，首轮偶发失败原因没有完全隔离。 |
| [网关 Python](../evidence/phase572/gateway.txt) | Windows 69 项中 66 通过。test_private_pair 期望 Unix 0600，Windows 返回 0666。test_owner_files 和 test_owner_credential_loading 因父目录权限校验被拒。三项待 POSIX 主机复验。未削弱原权限要求。 |
| Android 模拟器 | 仅 API 24 x86_64 软件模拟，不能推断实体手机帧率、IME、厂商密钥库、移动网络、发热和耗电。测试期间首次横屏曾有 Android 系统无响应，等待后恢复。 |

## 安装及隐私

在测试副本，5.7.1 官方签名 `6b444066…` 与 Windows 旧签名不同，系统拒绝覆盖 4.1，原应用安装时间和版本未变。[系统记录](../evidence/phase572/android/preflight.txt)。相同签名的 5.7.2 常规包覆盖 4.1，旅程二、灯河镇、存档 111 和归灯台目标保留。[旧界面](../evidence/phase572/android/before-4.1.png) · [恢复界面](../evidence/phase572/android/frame-landing.png)。没有验证从 5.7.1 的原签名覆盖，不能直接迁移其私有目录。另一台模拟器装独立包，4.1 仍在。[并排安装](../evidence/phase572/android/personal-preflight.txt) · [独立首页](../evidence/phase572/android/personal-first.png)。

两份解包文件和源代码增量检查均无本轮真实凭据。没有提交模拟器磁盘、普通游戏存档、测试证书、连接码、私有输入工具或录制前的密钥输入画面。使用主开发者和四名辅助代理分别负责提示词、存储与长测、模拟器以及独立复核。研发工具本身的模型 Token 账单不可见。供应商游戏调用单列。
