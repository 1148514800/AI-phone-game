# 5.7.4 Android 最终包验证

[下载及配置](quick574.md) · [构建和签名核对](../evidence/phase574/packages.json) · [远端回下载](../evidence/phase574/download.txt) · [模拟器操作及出站记录](../evidence/phase574/android/handset.txt)

两份 APK 使用 [c2ee50f](https://github.com/1148514800/AI-phone-game/commit/c2ee50f147ef059c23e9373a185b421c3acbc81a) 的 game 归档和同提交构建工具，由 Godot 4.5.1 release 模板导出。版本 0.5.7.4，versionCode 25，minSdk 24，targetSdk 35，ARM64、ARMv7、x86_64。均沿用 5.7.3 个人试玩签名，通过 APK v2 和 v3 验签。签名证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。未使用商店发行签名。

| 版本 | 应用包名 | 文件 SHA-256 |
| --- | --- | --- |
| 独立 | org.mountaintraveler.snowgarden.personal | `6517350a56c52ef8e0cb99bff0c440f03f21a32f61f35381163e084186bb01e3` |
| 常规 | org.mountaintraveler.snowgarden.phase2 | `68d1674bacc3ca3dd51edd25ff355e71b20837e89a5eaa2045643e1df2622159` |

各 98,954,285 字节。逐一解压 342 个包内文件检查，未发现长 sk 前缀密钥模式、普通存档或测试目录。模式扫描覆盖范围有限。Android Keystore 桥和安全连接脚本已打入包，应用备份关闭。下载分支与源码分开。

## 安装与进度

Android 7.0，API 24，768×432 横屏，单核 TCG + SwiftShader，无硬件加速。只操作本次专用模拟器，未卸载、清数据或改用户手机。

- 独立版由 [5.7.3](../evidence/phase574/android/frame-prior574.png) 升至 [a553238 候选](../evidence/phase574/android/frame-574up-standalone.png)。发现主循环阻塞后又以相同包名、签名和版本号覆盖至 [c2ee50f 最终版](../evidence/phase574/android/frame-574final-standalone.png)。安装记录以哈希区分。保留折枝驿旅程、目标和计量，首次安装时间不变。独立版经过两次更新，未另建空设备跳过中间包。后文全部联网操作使用最终 APK。
- 常规版从 [5.7.3 旅程二](../evidence/phase574/android/frame-regbefore574-resume.png) **直接升级至最终版**。对比[读回](../evidence/phase574/android/frame-574final-regular.png)，灯河镇、2 分 46 秒、存档 139、归灯台、省电档一致。首次安装时间仍为 2026-12-20 03:22:55。两应用最后均报告 0.5.7.4。
- 实际点按[流畅 60](../evidence/phase574/android/frame-574sixty.png)、[均衡 30](../evidence/phase574/android/frame-574thirty.png)、[省电 30](../evidence/phase574/android/frame-574low.png)。在[灯河镇](../evidence/phase574/android/frame-574normal.png)点目标栏打开[行旅图](../evidence/phase574/android/frame-574map.png)，BACK、HOME 后[恢复为横屏暂停](../evidence/phase574/android/frame-574regularback.png)。帧率实测见[性能报告](performance574.md)。

## 独立版真实直连

直连 `api.deepseek.com` 的 `deepseek-flash`。Android 无 HTTP 代理，未使用游戏网关或模型转发。测试机用 ADB 安装、点按和观察，凭据经临时测试输入工具传入受保护窗口，未录制该页面。00:06:58 至 00:26:15 记录到专用模拟器进程 9 条至当时域名解析地址的 443 连接。包含仅建立 TLS 的可能，连接条数不能用来代替供应商账单。

| 操作 | 留存证据 |
| --- | --- |
| 第一轮手动测试 | [等待超时并回到规则](../evidence/phase574/android/frame-574charge.png)。该时间点未观察到已建立的目标连接，无法确认具体原因或是否计费 |
| 再次手动测试、返回场景 | [累计 13 次，0.026896 美元，采纳 1/1](../evidence/phase574/android/frame-574check2.png) |
| 强制停止并重新启动 | 进程 2950 → 3459。[存档 121、直连、13 次及估算保留](../evidence/phase574/android/frame-574recover.png)，会话采纳计数回到 0/0 |
| 主动询问夏芒 | [17 次，采纳 4/4](../evidence/phase574/android/frame-574cost.png)。[口信记录](../evidence/phase574/android/frame-574follow.png)中有云端对话和研究计划 |
| 注入 20,000 ms 网络延迟，再追问 | [超时后](../evidence/phase574/android/frame-delaycost574.png)切回本地，18 次，0.039227 美元，采纳 4/5。已保留预扣，随后移除延迟 |
| 主动恢复 | [需先手动传话](../evidence/phase574/android/frame-probe574.png)。TLS 检查前后都是 18 次、0.039227 美元 |
| 向另一名人物石遥发新消息 | [出发前人物卡](../evidence/phase574/android/frame-574shi.png)已有送行粮到灯河铁铺的目标。[画面答复](../evidence/phase574/android/frame-574answer.png)与[完整口信](../evidence/phase574/android/frame-574dialog.png)对应。[19 次、采纳 1/1](../evidence/phase574/android/frame-574resumecost.png) |
| 回到场景并查看记录，未再发送消息 | [20 次、采纳 2/2，0.042399 美元](../evidence/phase574/android/frame-574endcost.png)，自动决策恢复 |
| 忘记直连，切后台再冷启动 | [恢复](../evidence/phase574/android/frame-back574.png)和[强停后重开](../evidence/phase574/android/frame-final574.png)均为本地规则，存档 172。测试配置已清除 |

[上轮累计](../evidence/phase573/android/frame-restored573.png) 10 次、0.024624 美元。本轮独立版新增 10 次，含预扣的估算增量 **0.017775 美元**。采纳窗口会重置，不能将不同窗口相减。模拟器验证能恢复，一次成功不能保证不同移动网络下每次成功。合成测试另行验证了服务端收到的请求次序。

## 待实体手机验收

常规包验证了升级、显示档、导航和生命周期，供应商实测使用独立包。尚需检查厂商设备 Keystore、真实键盘、刘海与手势区、音频输出、触控延迟、发热和持续帧率、Wi-Fi 与蜂窝切换。无本轮公网网关部署或公网网关付费调用。
