# Android 安装与连接实测

两份包同属游戏源码 [9c599e7](https://github.com/godblack3610/AI-phone-game/commit/9c599e71d9511320dc49a9fedd25350bf7a51fb8)，版本 0.5.12，版本号 32，最低 API 24。各 99,239,399 字节。Windows 指的是沿用旧的 Windows 试游证书，游戏运行在 Android 上。

| 下载 | 包名后缀 | SHA-256 |
| --- | --- | --- |
| [山外旅人 直连试游](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/MountainTraveler-5.12-Standalone-Windows.apk) | `personal.windows` | `f90aec79f826e8c921859b2355c4fc1e8d441967588ff590cab1dc7466e04218` |
| [山外旅人 试游](https://raw.githubusercontent.com/godblack3610/AI-phone-game/1a199719af0827143fe8eddb818b7d0b3109f616/MountainTraveler-5.12-Regular-Windows.apk) | `phase2.windows` | `60b85aea21ad06f8af61873d9e862065c347c2b8b283eb25e1d8bc4c989eac70` |

[签名、包名和构建验证](../evidence/phase512/packages.json)记录两包的 Android v2/v3 签名校验、Keystore 桥、游戏脚本与密钥模式扫描。证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`，与 5.11 两份旁装 APK 一致。证书在仓库外。没有使用或改动 Mac 正式签名。不能用旁装包接管 Mac 签名包的存档。

## 手机上怎么用

1. 第一次试玩建议选直连试游。已装 5.11 的用户按原名选同款，点击 APK，按系统提示允许本次安装。提示不兼容时保留旧应用，不清除数据。两个包的存档和账本相互独立，不要靠换包绕过费用限制。
2. 可直接离线开玩。要用云端，打开「暂停 → 伙伴连接」，选模型直连。Base URL 填 `https://api.deepseek.com`，模型名 `deepseek-flash`，在手机内填自己的密钥，先设置累计次数及金额，再点「测试并连接」。连接测试也计一次。使用历史游戏网关的人可选游戏网关并填该服务的授权信息。手机直连不要求另部署网关。
3. 检查暂停页的累计用量。末段额度会留给手动传话。本地金额按填写单价估算，不是供应商硬限额。连接中断先恢复网络，在「伙伴连接」点「恢复连接」，出现「请先手动传话」后再发一条新问题。上次中断的预扣不会清零。选择「忘记直连」可清掉此包内的连接资料，账本保留。

## 对照与边界

使用独立、无窗口的 Android 7.0 API 24 x86_64 软件模拟器，768 × 432 横屏。安装前从设备读回两份 [5.11 APK](../evidence/phase512/android/beforeapps.json) 的散列，与[当时发布记录](../evidence/phase511/packages.json)吻合。仅对两个已授权的试游包执行同签名覆盖安装，两次成功，没有卸载或清数据。[安装后读回](../evidence/phase512/android/appinfos.json)包散列逐项一致，首次安装时间未变。

- 常规试游从[第 45 代](../evidence/phase512/android/regularPause.png)到[第 46 代](../evidence/phase512/android/regularUp.png)，1 分 22 秒，递信目标不变。独立试游从[第 64 代](../evidence/phase512/android/from511.png)到[第 65 代](../evidence/phase512/android/personalUp.png)，1 分 25 秒，北门兽和 7 次历史用量均保留。
- 仅独立试游用了真实密钥。在受保护窗口输入，未截取设置页。Android 自己访问供应商，未搭建 HTTP 转发层。[探测通过](../evidence/phase512/android/cloud.png)后变为 8 次。一次[自动请求超时](../evidence/phase512/android/letter.png)，[强停重开](../evidence/phase512/android/cold.png)后维持 9 次和 0.012045 美元，回退本地规则。早先画面中的历史对话不计作本次答复。
- 只切换本轮模拟器的飞行模式。[断网与复网检测](../evidence/phase512/android/flight.json)确认 0 → 1 → 0，断网时服务域名解析失败，[恢复按钮不扣次](../evidence/phase512/android/disconnected.png)。重新联网后，直接点恢复仍有一次 [TLS 检查超时](../evidence/phase512/android/resume.png)。同一模拟器的匿名 HTTPS HEAD 记录到 DNS 用时约 10.8 秒，超出客户端 8 秒检查窗口。这是有力线索，未证明每次超时同因。
- 关键限制是模拟器内额外做了不带认证的 [HEAD 网络探测](../evidence/phase512/android/reach512.txt)预热解析，探测本身得到 HTTP 401，不能算作模型调用。首次连接和最后一次[手动传话前](../evidence/phase512/android/letterReach.txt)也有这样的辅助操作。恢复响应见[等待新问题](../evidence/phase512/android/warm.png)。问夏芒打算，收到[新云端回复](../evidence/phase512/android/sent.png)「回驿站报信，顺路再看风轮泵的水路。」[切后台再回](../evidence/phase512/android/returned.png)显示采纳 2/2，但只把画面实见的一条归给夏芒，不推断另一行动的结算。
- 停止进程再开，未再填写凭据，[恢复 direct 与 11 次账本](../evidence/phase512/android/reboot.png)，会话采纳数从零开始。最后只在隔离测试包中[忘记直连](../evidence/phase512/android/forgotten.png)，确认回到离线且历史金额未清。模拟器已退出。该流程验证了保密窗口、Keystore 桥存在、配置读回和应用表现，未检查真实设备安全硬件。
- 旧值 7 次 / 0.007172 美元，新值 11 次 / 0.014445 美元，增量 4 次 / 0.007273 美元，含超时预扣。加上[桌面](phase512-ai.md)共 **54 次 / 0.089302 美元**。授权上限 60 次 / 0.15 美元，剩余额度不继续使用。测试账本独立于玩家设置。截图摘要见[时间索引](../evidence/phase512/android/shots.json)。

仍待真机验证 ARM 性能、发热、电量、横屏安全区域、软键盘、移动网络与 Wi-Fi 间切换、供应商不同地区的 DNS 可用性，以及实体机同签名覆盖安装。未部署公网游戏网关，常规试游包未单独发起付费模型调用。
