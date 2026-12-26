# 5.7.3 Android 验收

[下载指南](quick573.md) · [签名与包体](../evidence/phase573/packages.json) · [回下载哈希](../evidence/phase573/download.txt) · [设备操作、版本和网络记录](../evidence/phase573/android/handset.txt)

两份 APK 均从 `0d5501eb1d2cea84abe26131a94a9b5f39cc8551` 归档的游戏构建。Godot 4.5.1 release，versionCode 24，Android API 24+，横屏，ARM64、ARMv7、x86_64。保留既有 x86_64 低 uniform 着色器变体。均以同一把个人试玩开发密钥签名，未使用商店发行凭据。

签名证书 SHA-256 为 `eb1602c2b1236c71efdce94d3b869b8bc0de6a6acff7bf5444fb244b8a2fc9b1`。

| 包 | 包名 | APK SHA-256 |
|---|---|---|
| 独立 | org.mountaintraveler.snowgarden.personal | `409ddd37fb28497f9c1d1157baf0922f35de4f6289cd2901ca542888ae20d786` |
| 常规 | org.mountaintraveler.snowgarden.phase2 | `5ec24ea3d38eb96921a05112e87e26d9fe21ae0357cb5896b72ea77b5c384388` |

每包 98,626,402 字节。两次 GitHub 回下载与本地文件 SHA-256 一致。两个包各扫描 340 个归档项目，未命中长 sk 前缀密钥模式。模式扫描不能证明任意格式的敏感数据都不存在。用量账本与加密凭据不进入游戏存档。包内包含 Android Keystore 桥，禁用系统备份。

## 独立版与真实 DeepSeek

隔离 Android 7.0 x86_64 模拟器，单核 TCG、SwiftShader、横屏 768×432，无硬件加速。安装和触控由测试机驱动。无手机端游戏网关、端口转发或电脑端模型代理。专用模拟器无 HTTP 代理，Android 解析及模拟器进程的对外连接见时间线。观察范围为 22:32:34 至 22:42:50，记录到 9 个目的地为当时官方域名 A 记录集合内的 TCP 443 连接。连接数不等同于计费次数。受保护窗口由临时测试键盘通过匿名管道输入凭据，没有命令行明文、剪贴板录制或连接页截图。

1. [5.7.2 独立版](../evidence/phase573/android/frame-prior.png)取基准后原位覆盖，首次安装时间不变，[5.7.3 读回折枝驿](../evidence/phase573/android/frame-up-standalone.png)。
2. 测试连接后首次进入旅途，看见[砚灯自主计划](../evidence/phase573/android/frame-world573.png)。[3 次累计调用](../evidence/phase573/android/frame-charge573.png)含 1 次探测，2 次自主决策均采纳。估算 0.002228 美元。
3. 强制停止，PID 2721 → 2973。[冷启动](../evidence/phase573/android/frame-recover573.png)仍是直连、存档 28、3 次及原费用，当前进程的采纳窗口重新统计。后来两个请求中断，游戏[退回规则并保留预扣](../evidence/phase573/android/frame-pauseB573.png)，没有把它们记为成功。
4. 手动恢复后进入公会。对比[在驿站](../evidence/phase573/android/frame-folk573.png)与[东行山道](../evidence/phase573/android/frame-folkB573.png)，夏芒的研究计划实际推进。询问去向时[地图收到云端答复](../evidence/phase573/android/frame-answer573.png)。[再次打开传话](../evidence/phase573/android/frame-follow573.png)可同时查看研究计划和谈话记录。[累计 7 次](../evidence/phase573/android/frame-cost573.png)，估算含预扣 0.012708 美元。
5. 对专用模拟器注入 20,000 ms 网络延迟，追问未被采纳，[9 次时的状态](../evidence/phase573/android/frame-delayedcost573.png)显示规则与预扣。恢复默认网络后主动恢复，观察到新的 HTTPS 连接，但[第 10 次仍中断](../evidence/phase573/android/frame-restored573.png)，累计估算含预扣 **0.024624 美元**。未能确认该次响应，不能断定是上游服务、电信链路还是模拟器处理耗时。此前同一轮普通中断后手动恢复并收到对话已验证。上述为客户端累计估算，不能按前后两个采纳窗口相减推算全程采纳率或实际账单。
6. [忘记直连](../evidence/phase573/android/frame-clear573.png)，[HOME 后回到横屏暂停页](../evidence/phase573/android/frame-back573.png)，[强停重启仍为离线](../evidence/phase573/android/frame-final573.png)。测试使用的凭据没有留在模拟器的活动配置中。

## 常规版与两包并存

同一台测试模拟器保留有 4.1 常规版。未清数据，按 4.1 → 5.7.2 → 5.7.3 顺序覆盖，三次版本查询首次安装时间均为 2026-12-20 03:22:55。对照[更新前](../evidence/phase573/android/frame-old-regular.png)和[更新后](../evidence/phase573/android/frame-up-regular.png)，均为旅程二、灯河镇、2 分 24 秒、存档 111、目标归灯台。两包最终共存且均报告 0.5.7.3。

实际点按切换[均衡 30](../evidence/phase573/android/frame-30fps.png)、[省电 30](../evidence/phase573/android/frame-low.png)，继续后[点目标栏](../evidence/phase573/android/frame-trip.png)打开[行旅图](../evidence/phase573/android/frame-map573.png)，按返回键退出。HOME 后[恢复横屏](../evidence/phase573/android/frame-regular-back.png)，[再冷启动](../evidence/phase573/android/frame-low-cold.png)仍为省电档和旅程二，存档进至 120。这里确认的是设置与输入生效，设备实际渲染速率见[性能报告](performance573.md)。

## 验证边界

常规包本轮测历史进度、界面和生命周期，真实模型实测用独立包。未连接实体手机，未验证不同厂商 Keystore、真机第三方键盘、刘海和系统手势区、音频设备、弱蜂窝网络恢复、触控延迟、实际功耗与温度。没有本轮公网网关部署或收费网关复验。
