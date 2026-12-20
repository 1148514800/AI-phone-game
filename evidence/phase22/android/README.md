# 最终 APK 的 Android 7 实包验证

使用独立的 Sorrel 模拟器，系统 Android 7 API 24，x86_64，768 × 432，单核全软件模拟，SwiftShader。ADB 使用隔离的 5063 端口，模拟器为 emulator-5594。测试对象是普通玩家 APK，未向应用中加入测试入口。仅在此模拟器清理上一轮创建的临时应用数据。真实手机、ARM 性能和公网模型均未由本组测试覆盖。

## 设备与版本

重用专用的 Sorrel 系统镜像。2.1 与 2.2 共用包名 org.mountaintraveler.snowgarden.phase2。先安装 2.1，开始旅程、短划、暂停，返回 Android 主屏随后重新进入游戏。见 `baseline/06-return.png` 的折枝驿 1 秒、存档 2。日志记录了模拟器安装和系统事件时间，主机 UTC+8，Android 系统 UTC。屏幕截图中省略 Android 桌面与引擎加载页。

直接通过 `pm install -r` 从 2.1 升级至 SHA-256 为 `cf3daa73a331f546d07a968888c6ba90270c1f42099ab98dcd1fb9676f4065d8` 的 2.2。安装前后分别用 versionCode、firstInstallTime 及 lastUpdateTime 核对版本与覆盖情况。所有截图的 SHA-256 来自各目录中的 comparison.txt。

升级成功，版本号从 4 变为 5，firstInstallTime 均为 2026-12-20 03:22:55。首次打开保存页 `release/01-launch-5.png` 与 2.1 保存页 `baseline/06-return.png` 逐字节一致，哈希 e7286067dbedfe819216305f781355efebb5e33b64ac39d394447284c8fb1fd3。

## 连接

网络仅通过 adb reverse 将设备 127.0.0.1 端口 8787 转发至电脑回环接口 19822，运行 Mock。模拟服务进程不接收真实密钥。详见 `mock.txt`、`connection/actions.txt` 与 `connection/` 中的截图。勾选记住、本机模拟、连接验证保存见 20 至 24。初始进程 2748 在暂停页通过握手后被强制结束。冷启动至进程 2853，游戏仍在暂停页，已自动发送第二次 GET /v1/status 并收到 200。连接页显示“已恢复设备连接”。请参阅 `26-restored.png` 与 `20-connection-2.png`。

恢复游戏后，模拟服务收到一次 POST /v1/plan，状态 200。`31-final.png` 可见石遥“模拟 / 勘查北门水槽”现场提示。点击“忘记已存连接”后，`28-forgot.png` 显示“已清除设备上的连接”。

第二次强制结束，冷启动至新进程 2967，`26-restored-2.png`、`20-connection-4.png` 显示本地规则，未恢复原有地址，“记住连接”未选中。直至后续触控测试，模拟服务累计只有两次 GET 与一次 POST，请见 mock.txt。

## 触控与复核

`release/05-resume.png` 为离线进入地图后的画面，`08-quick.png` 为一次控制台命令下发触摸、左滑、松手后的画面。随后由系统多点触摸协议发起两个并存的触点，触点 0 持续推摇杆时用触点 1 点按火球，松开后截图间隔约 4 秒。布景位移使用排除部分 HUD 的画面边缘相关性估计，不能直接代表引擎内部位置。详细测量和哈希见 `release/comparison.txt`。脚本使用专用 AVD，boot.ps1 在 tmp/mobile22 内，复测脚本和输出在 tmp/mobile22b 内，触点换算仅适用于此设备几何参数。

短划后背景向右移动 10 像素。双触测试的 `07-held.png` 显示摇杆偏移、火球生效和精力 100 → 74。双触移动时背景约向左 24、向下 113 像素，松手后两幅截图布景位移 0。
