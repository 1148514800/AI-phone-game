# Android 模拟器验证

本页针对 2026-12-19 内部试玩包 `MountainTraveler-Phase1.apk`。测试时文件名为 `candidate.apk`，分发时按字节复制。SHA-256 为 `514cad4f064c6e7ed2635c14b816670af5ccce8b8aeb682df8463bcde6e765bf`。使用官方 Android Emulator 32.1.15，x86_64，无 CPU 硬件加速。ADB 端口 5047 仅供本项目测试。

## Android 9 · API 28 · 960 × 540

使用宿主显卡的 OpenGL ES 转译。安装成功，进程启动，首屏正确。通过 ADB 注入触摸点击「走进折枝驿」，滑动后主角向右转身，地面与夏芒相对镜头左移。返回键打开暂停，点「保存并退出」后进程结束。模拟器运行很慢，截图前经历了系统界面等待和引擎启动画面。

[安装与启动](api28-install.txt) · [触控日志](api28-input.txt) · [标题](api28-title.png) · [折枝驿](api28-inn.png) · [移动后](api28-move.png) · [暂停](api28-back.png)

## Android 7 · API 24 · 854 × 480

SwiftShader 4.0.0.1 软件渲染。通过 `adb -P 5047 -s emulator-5576 push candidate.apk /data/local/tmp/Render3.apk` 传入，`shell pm install -r /data/local/tmp/Render3.apk` 返回 Success。使用测试初期已创建的存档，从暂停页选继续。滑动后场景偏移并改变朝向，返回键打开暂停。恢复后按 Home 再回到应用，保持暂停。相隔约七秒的两次截屏以及随后执行 am force-stop、重新启动后的截图都显示行程 15 秒、快照 5，三个 PNG 的 SHA-256 一致，为 `396a932375c1dbfe71ee7457ca33fd40f318e6841df3b73bef8405b3084cbc10`。

[输入与重启日志](api24-input.txt) · [驿站](api24-inn.png) · [移动](api24-walk.png) · [返回键](api24-back.png) · [回前台](api24-return.png) · [继续等待](api24-still.png) · [强停后重启](api24-restart.png)

## 失败记录和验证边界

初版在两台模拟器上运行游戏逻辑后，仍交替显示引擎启动图和黑屏。独立[诊断包日志](early-diagnostic.txt)还显示旧版 SwiftShader 的片元着色器超出 uniform 限额。缩小着色器声明后链接错误消失，但显示仍异常。直接绘制后画面出现且上下颠倒。最终在 Android x86_64 采用直接绘制、仅作用于显示的 Y 轴补偿和较小的着色器数组。ARM 库保持官方版本，采用常规绘制。Android 11 无硬件加速的模拟器反复遇到系统服务启动超时，未在该镜像验证最终版本。

模拟器检查覆盖安装、开场、基础操作与生命周期。没有在模拟器跑完整远征，也没有实体设备、ARM 芯片、输入法、手机双指手感或长时间帧率结果。此处的图均取自模拟器屏幕。完整远征录像和另一组十张截图来自 Windows 自动试玩。
